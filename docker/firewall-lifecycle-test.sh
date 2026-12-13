#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
set -eu
[ -f /.dockerenv ] || exit 1

assert_policy() {
	nft list table inet profiletime | grep -F 'profiletime-block:manual:02:11:22:33:44:55'
}

assert_cleanup() {
	if nft list table inet profiletime >/dev/null 2>&1; then
		echo 'FAIL: ProfileTime table remains active' >&2
		exit 1
	fi
	nft list chain inet unrelated_filter preserved >/dev/null
}

uci set profiletime.lifecycle_test=profile
uci set profiletime.lifecycle_test.name='Firewall lifecycle fixture'
uci set profiletime.lifecycle_test.enabled=1
uci set profiletime.lifecycle_test.blocked=1
uci add_list profiletime.lifecycle_test.device=02:11:22:33:44:55
uci -q delete profiletime.main.monitored_device || true
uci add_list profiletime.main.monitored_device=eth0
uci commit profiletime

nft add table inet unrelated_filter
nft add chain inet unrelated_filter preserved
profiletimectl apply
assert_policy
/etc/init.d/profiletime stop
assert_cleanup

# Firewall reloads and queued engine/RPC work must not restore a stopped policy.
/usr/share/profiletime/firewall.include
profiletimectl sample
ubus call profiletime refresh | jsonfilter -e '@.success' | grep -x true
assert_cleanup

/etc/init.d/profiletime start
profiletimectl apply
assert_policy

uci set firewall.unrelated_lifecycle_test=include
uci set firewall.unrelated_lifecycle_test.type=script
uci set firewall.unrelated_lifecycle_test.path=/usr/share/profiletime-other/firewall.include
uci set firewall.unrelated_lifecycle_test.enabled=1
uci commit firewall
uci show firewall | grep -F "path='/usr/share/profiletime/firewall.include'"
uci set firewall.unrelated_lifecycle_test.enabled=0

apk del profiletime
! apk info -e profiletime
assert_cleanup
if uci show firewall | grep -F "path='/usr/share/profiletime/firewall.include'"; then
	echo 'FAIL: ProfileTime firewall include remains configured' >&2
	exit 1
fi
uci get firewall.unrelated_lifecycle_test.path | grep -Fx /usr/share/profiletime-other/firewall.include
uci changes firewall | grep -Fx "firewall.unrelated_lifecycle_test.enabled='0'"
# Inspect the committed include separately from the unrelated staged change.
ucode -e '
	import { cursor } from "uci";
	let config = cursor();
	if (!config.load("/etc/config/firewall") ||
	    config.get("firewall", "unrelated_lifecycle_test", "enabled") != "1")
		exit(1);
'
echo 'PASS: stop and removal clean up only the ProfileTime rules and include'
