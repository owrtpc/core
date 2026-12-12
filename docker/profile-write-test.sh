#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# jshn uses unset variables while implementing its dynamic JSON namespace.
set -e
[ -f /.dockerenv ] || exit 1
. /usr/share/libubox/jshn.sh
work=$(mktemp -d /tmp/profiletime-write-check.XXXXXX)
trap 'rm -rf "$work"' EXIT
cp /etc/config/profiletime "$work/config"
revision=$(ubus call profiletime edit_snapshot | jsonfilter -e '@.revision')
request() {
    json_init
    json_add_string expected_revision "$revision"
    json_add_string section docker_test
    json_add_string name "$1"
    json_add_boolean enabled 1
    case "${2:-}" in
        0|1) json_add_boolean downtime_enabled "$2" ;;
        invalid) json_add_string downtime_enabled false ;;
    esac
    json_add_int mon_thu_daily_minutes 30
    json_add_int fri_sun_daily_minutes 30
    json_add_string sun_thu_bedtime_start "${3:-}"
    json_add_string sun_thu_bedtime_end "${4:-}"
    json_add_string fri_sat_bedtime_start ''
    json_add_string fri_sat_bedtime_end ''
    json_add_int activity_threshold_bytes 0
    json_add_array devices; json_close_array
    json_dump
}
for operation in profile_apply profile_create; do
    # Control characters must not create extra rows in CLI/RPC status output.
    for name in "$(printf 'line\nbreak')" "$(printf 'tab\tbreak')"; do
        ubus call profiletime "$operation" "$(request "$name")" | grep -q '"code": "validation_failed"'
        cmp /etc/config/profiletime "$work/config"
    done
    uci set profiletime.main.activity_threshold_bytes=987
    ubus call profiletime "$operation" "$(request 'Pending edit')" | grep -q '"code": "conflicting_edit"'
    uci changes profiletime | grep -q 987
    uci revert profiletime
    cmp /etc/config/profiletime "$work/config"
done
# Fail real UCI commits only: no staged fields may leak into the global savedir.
real_uci=$(command -v uci)
mkdir "$work/bin"
cat > "$work/bin/uci" <<'EOF'
#!/bin/sh
for value in "$@"; do [ "$value" != commit ] || exit 1; done
exec "$REAL_UCI" "$@"
EOF
chmod 0755 "$work/bin/uci"
for operation in set_enabled set_block; do
    [ "$operation" != set_enabled ] || field=enabled
    [ "$operation" != set_block ] || field=blocked
    payload="{\"profile\":\"docker_test\",\"$field\":true}"
    uci set profiletime.main.activity_threshold_bytes=987
    ubus call profiletime "$operation" "$payload" | grep -q '"success": false'
    uci changes profiletime | grep -q 987
    uci revert profiletime
    cmp /etc/config/profiletime "$work/config"
    printf '%s\n' "$payload" | REAL_UCI="$real_uci" PATH="$work/bin:$PATH" \
        sh /usr/libexec/rpcd/profiletime call "$operation" | grep -q '"success": false'
    cmp /etc/config/profiletime "$work/config"
    [ -z "$(uci changes profiletime)" ]
done
for operation in profile_apply profile_create; do
    request 'Commit failure' | REAL_UCI="$real_uci" PATH="$work/bin:$PATH" \
        sh /usr/libexec/rpcd/profiletime call "$operation" | grep -q '"code": "apply_failed"'
    cmp /etc/config/profiletime "$work/config"
    [ -z "$(uci changes profiletime)" ]
done
# A failed restore is reported as unknown, never as a successful rollback.
cat > "$work/engine" <<'EOF'
#!/bin/sh
[ "$1" != apply ] || exit 1
exec /usr/sbin/profiletimectl "$@"
EOF
chmod 0755 "$work/engine"
sed "s|^PROFILETIME_CTL=.*|PROFILETIME_CTL=$work/engine|" /usr/libexec/rpcd/profiletime > "$work/rpc"
request 'Failed policy restore' | sh "$work/rpc" call profile_apply | grep -q '"code": "outcome_unknown"'
cmp /etc/config/profiletime "$work/config"
profiletimectl apply >/dev/null
echo 'PASS: profile input, pending edits, isolated UCI failure and unknown rollback'

# Exercise the advertised write path against real rpcd, UCI and the engine.
request 'Invalid down time' invalid | sh /usr/libexec/rpcd/profiletime call profile_apply |
    grep -q '"code": "validation_failed"'
cmp /etc/config/profiletime "$work/config"
for flag in 0 '' 1; do
    revision=$(ubus call profiletime edit_snapshot | jsonfilter -e '@.revision')
    ubus call profiletime profile_apply "$(request 'Down time test' "$flag" 21:30 07:00)" |
        grep -q '"success": true'
    [ "$(uci get profiletime.docker_test.downtime_enabled)" = "${flag:-0}" ]
    [ "$(uci get profiletime.docker_test.sun_thu_bedtime_start)" = 21:30 ]
    [ "$(uci get profiletime.docker_test.sun_thu_bedtime_end)" = 07:00 ]
    [ "$(uci get profiletime.docker_test.mon_thu_daily_minutes)" = 30 ]
done
cp "$work/config" /etc/config/profiletime
profiletimectl apply >/dev/null
echo 'PASS: down-time toggle saves atomically, preserves hours and supports older clients'
