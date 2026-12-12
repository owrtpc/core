#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Invoked from the Docker policy suite with its temporary created profile.
set -eu
[ -f /.dockerenv ] || exit 1
section=$1
snapshot=$(ubus call profiletime edit_snapshot)
revision=$(printf '%s\n' "$snapshot" | jsonfilter -e '@.revision')
request="{\"expected_revision\":\"$revision\",\"section\":\"$section\"}"
cp /etc/config/profiletime /tmp/profiletime-delete-before.config
nft -s list table inet profiletime > /tmp/profiletime-delete-before.nft

# Reject stale revisions, invalid sections and another client's staged edits.
stale=$(printf '%064d' 0)
ubus call profiletime profile_delete "{\"expected_revision\":\"$stale\",\"section\":\"$section\"}" | grep -q '"code": "conflicting_edit"'
ubus call profiletime profile_delete "{\"expected_revision\":\"$revision\",\"section\":\"main\"}" | grep -q '"code": "not_found"'
ubus call profiletime profile_delete "{\"expected_revision\":\"$revision\",\"section\":\"../config\"}" | grep -q '"code": "not_found"'
ubus call profiletime profile_delete "{\"expected_revision\":\"invalid\",\"section\":\"$section\"}" | grep -q '"code": "invalid_request"'
uci set profiletime.docker_test.name='Pending unrelated edit'
ubus call profiletime profile_delete "$request" | grep -q '"code": "conflicting_edit"'
uci changes profiletime | grep -q 'Pending unrelated edit'
uci revert profiletime
cmp /etc/config/profiletime /tmp/profiletime-delete-before.config

# Real UCI and nftables, with only the first engine apply made to fail.
cat > /tmp/profiletime-delete-engine <<'EOF'
#!/bin/sh
if [ "$1" = apply ] && [ ! -f /tmp/profiletime-delete-failed-once ]; then
    touch /tmp/profiletime-delete-failed-once
    exit 1
fi
exec /usr/sbin/profiletimectl "$@"
EOF
chmod 0755 /tmp/profiletime-delete-engine
sed 's|^PROFILETIME_CTL=.*|PROFILETIME_CTL=/tmp/profiletime-delete-engine|' /usr/libexec/rpcd/profiletime > /tmp/profiletime-delete-rpc
printf '123\n' > "/tmp/profiletime/profile-$section.used"
printf '3600\n' > "/tmp/profiletime/profile-$section.bonus"
printf '1\n' > "/tmp/profiletime/profile-$section.all_day"
profiletimectl checkpoint
printf '%s\n' "$request" | sh /tmp/profiletime-delete-rpc call profile_delete | grep -q '"code": "apply_failed"'
cmp /etc/config/profiletime /tmp/profiletime-delete-before.config
nft -s list table inet profiletime > /tmp/profiletime-delete-after.nft
cmp /tmp/profiletime-delete-before.nft /tmp/profiletime-delete-after.nft
[ "$(cat "/tmp/profiletime/profile-$section.used")" = 123 ]
[ "$(uci get "profiletime.$section")" = profile ]

# Successful deletion removes policy and profile state, preserving other data.
printf '77\n' > /tmp/profiletime/profile-docker_test.used
printf '42\n' > /tmp/profiletime/device-0242AC110003.used
profiletimectl checkpoint
result=$(ubus call profiletime profile_delete "$request")
printf '%s\n' "$result" | grep -q '"success": true'
[ "$(printf '%s\n' "$result" | jsonfilter -e '@.section')" = "$section" ]
! uci -q get "profiletime.$section"
! ubus call profiletime status | grep -q "\"section\": \"$section\""
! ubus call profiletime edit_snapshot | grep -q "\"section\": \"$section\""
! nft list table inet profiletime | grep -q '02:42:AC:11:00:03'
for directory in /tmp/profiletime /etc/profiletime/state; do
    for suffix in used bonus all_day; do
        [ ! -e "$directory/profile-$section.$suffix" ]
    done
done
[ "$(cat /tmp/profiletime/profile-docker_test.used)" = 77 ]
[ "$(cat /tmp/profiletime/device-0242AC110003.used)" = 42 ]
if profiletimectl forget-profile docker_test; then
    echo 'FAIL: active profile state was removed' >&2; exit 1
fi
ubus call profiletime profile_delete "$request" | grep -q '"code": "conflicting_edit"'
rm -f /tmp/profiletime-delete-engine /tmp/profiletime-delete-rpc /tmp/profiletime-delete-failed-once
echo 'PASS: profile deletion, conflict, rollback and state preservation'
