#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
set -eu
[ -f /.dockerenv ] || exit 1
reader=$1
/usr/sbin/uhttpd -f -h /www -u /ubus -p 127.0.0.1:18080 &
server=$!
trap 'kill "$server"; wait "$server" || true' EXIT
sleep 1
post() {
    wget -q -O - --header='Content-Type: application/json' --post-data="$1" http://127.0.0.1:18080/ubus
}
call_object() {
    post "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"call\",\"params\":[\"$1\",\"$2\",\"$3\",$4]}"
}
call() {
    call_object "$1" owrtpc "$2" "$3"
}
denied() {
    [ "$(printf '%s' "$1" | jsonfilter -e '@.error.code')" = -32002 ] || {
        echo "FAIL: HTTP access was not denied: $2" >&2; exit 1;
    }
}
# Exercise reads too: a connected LAN client must not obtain profile/device data.
no_access=$(ubus call session login '{"username":"owrtpc-no-access","password":"owrtpc"}' |
    jsonfilter -e '@.ubus_rpc_session')
[ -n "$no_access" ]
expired=$(ubus call session create '{}' | jsonfilter -e '@.ubus_rpc_session')
[ -n "$expired" ]
ubus call session destroy "{\"ubus_rpc_session\":\"$expired\"}"
for operation in owrtpc:capabilities owrtpc:status owrtpc:edit_snapshot owrtpc:validate luci-rpc:getHostHints luci-rpc:getDHCPLeases uci:get; do
    object=${operation%:*}
    method=${operation#*:}
    arguments='{}'
    [ "$object" != uci ] || arguments='{"config":"owrtpc"}'
    allowed=$(call_object "$reader" "$object" "$method" "$arguments")
    [ "$(printf '%s' "$allowed" | jsonfilter -e '@.result[0]')" = 0 ] || {
        echo "FAIL: HTTP reader cannot call $method" >&2; exit 1;
    }
    for session in 00000000000000000000000000000000 11111111111111111111111111111111 "$expired" "$no_access"; do
        denied "$(call_object "$session" "$object" "$method" "$arguments")" "read $object.$method"
    done
done
for session in 00000000000000000000000000000000 11111111111111111111111111111111 "$reader" "$expired" "$no_access"; do
    for method in profile_apply profile_create profile_delete profiles_reorder set_enabled set_block add_time refresh reset; do
        denied "$(call "$session" "$method" '{"confirmation":"RESET OWRTPC"}')" "write $method"
    done
done
writer=$(ubus call session login '{"username":"owrtpc-test","password":"owrtpc"}' |
    jsonfilter -e '@.ubus_rpc_session')
[ -n "$writer" ]
allowed=$(call "$writer" refresh '{}')
[ "$(printf '%s' "$allowed" | jsonfilter -e '@.result[0]')" = 0 ] &&
    [ "$(printf '%s' "$allowed" | jsonfilter -e '@.result[1].success')" = true ] || {
        echo 'FAIL: HTTP authorized refresh did not succeed' >&2; exit 1;
    }
# UCI method access must still honor the per-configuration read allowlist.
for session in "$reader" "$writer"; do
    result=$(call_object "$session" uci get '{"config":"rpcd"}')
    [ "$(printf '%s' "$result" | jsonfilter -e '@.result[0]')" = 6 ] || {
        echo 'FAIL: HTTP ProfileTime role may read login configuration' >&2; exit 1;
    }
done
# A ProfileTime writer must not gain generic router/firewall administration.
# The extracted firmware lacks netifd's first-boot network configuration. A
# fixture makes this a real existing-config permission check, not a missing-file
# result. No netifd is running and this script is container-only.
if [ ! -e /etc/config/network ]; then
    printf "config interface 'loopback'\n\toption proto 'static'\n" > /etc/config/network
fi
for config in firewall network; do
    before=$(uci -q changes "$config")
    result=$(call_object "$writer" uci add "{\"config\":\"$config\",\"type\":\"rule\"}")
    [ "$(printf '%s' "$result" | jsonfilter -e '@.result[0]')" = 6 ] || {
        echo "FAIL: HTTP writer may modify $config" >&2; exit 1;
    }
    [ "$(uci -q changes "$config")" = "$before" ]
done
echo 'PASS: HTTP reads/writes require valid sessions and the appropriate grant; invalid/expired/unprivileged sessions denied'
