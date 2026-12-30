#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Container-only test. /project is mounted read-only; never run on a router.
set -eu
mode=$1
version=$(sed -n 's/^PKG_VERSION:=//p' /project/profiletime/Makefile)
release=$(sed -n 's/^PKG_RELEASE:=//p' /project/profiletime/Makefile)
package_version=$version${release:+-r$release}
backend=/packages/profiletime-$package_version.apk
frontend=/packages/luci-app-profiletime-$package_version.apk
case "$mode" in
	clean|headless) upgrade=0 ;;
	upgrade|disabled-upgrade)
		upgrade=1
		previous_version=${2:?Set OWRTPC_PREVIOUS_VERSION to the previous signed release}
		;;
	*) echo "Unsupported lifecycle test: $mode" >&2; exit 2 ;;
esac
[ -f /.dockerenv ] || { echo 'Docker only' >&2; exit 1; }
if [ "$mode" = clean ]; then
	# Exercise session accounting and interrupted CLI output in BusyBox ash,
	# whose signal/EXIT behavior differs from host-side shells.
	sh /project/tests/run.sh
fi
# Fail early if the host cannot exercise the real firewall (e.g. QEMU user mode).
nft list tables >/dev/null
mkdir -p /tmp/lock /tmp/log /var/run/ubus
# No external repositories. Normal dependency solving stays enabled.
: > /etc/apk/repositories
/sbin/ubusd &
for attempt in 1 2 3 4 5; do
	[ ! -S /var/run/ubus/ubus.sock ] || break
	sleep 1
done
mkdir -p /tmp/empty-init
/sbin/procd -s /var/run/ubus/ubus.sock -I /tmp/empty-init -R /tmp/empty-init -S &
ubus -t 30 wait_for service
/etc/init.d/rpcd start
ubus -t 30 wait_for session
if [ "$mode" = headless ]; then
	# Pin actual backend dependencies, then remove all of LuCI.
	apk add rpcd firewall4 nftables-json jshn jsonfilter uci ubus ucode ucode-mod-fs ucode-mod-uci
	apk del --rdepends luci-base
	if apk info -e rpcd-mod-luci; then apk del --rdepends rpcd-mod-luci; fi
	if apk info -e rpcd-mod-luci || apk info -e luci-base; then
		echo "FAIL: headless fixture still has a LuCI package" >&2
		exit 1
	fi
	[ ! -e /www/luci-static/resources/luci.js ]
fi
if [ "$upgrade" -eq 1 ]; then
	previous_backend=/previous/profiletime-$previous_version.apk
	previous_frontend=/previous/luci-app-profiletime-$previous_version.apk
	apk --keys-dir /project/keys verify "$previous_backend" "$previous_frontend"
	apk --allow-untrusted add "$previous_backend" "$previous_frontend"
	/etc/init.d/profiletime enabled
	/etc/init.d/profiletime running

	uci set profiletime.main.sample_interval=3600
	uci set profiletime.main.activity_threshold_bytes=262144
	uci set profiletime.preserved=profile
	uci set profiletime.preserved.name='Preserved profile'
	uci set profiletime.preserved.mon_thu_daily_minutes=60
	uci set profiletime.preserved.fri_sun_daily_minutes=120
	uci add_list profiletime.preserved.device=02:11:22:33:44:55
	uci commit profiletime
	/etc/init.d/profiletime restart
	sleep 1
	mkdir -p /tmp/profiletime /etc/profiletime/state
	date +%F > /tmp/profiletime/date
	printf '321\n' > /tmp/profiletime/profile-preserved.used
	printf '3600\n' > /tmp/profiletime/profile-preserved.bonus
	printf '123\n' > /tmp/profiletime/device-02_11_22_33_44_55.used
	profiletimectl checkpoint
	cp /etc/config/profiletime /tmp/expected-config
	uci -X show firewall | grep -F "path='/usr/share/profiletime/firewall.include'" > /tmp/expected-profiletime-include

	if [ "$mode" = disabled-upgrade ]; then
		/etc/init.d/profiletime disable
		/etc/init.d/profiletime stop
		for attempt in 1 2 3 4 5; do
			/etc/init.d/profiletime running || break
			sleep 1
		done
		if /etc/init.d/profiletime enabled || /etc/init.d/profiletime running; then
			echo 'FAIL: could not disable and stop the test service' >&2
			exit 1
		fi
	fi
else
	if apk --allow-untrusted add "$frontend"; then
		echo 'FAIL: frontend installed without backend' >&2; exit 1
	fi
fi
snapshot_exposure() {
	netstat -lntu | awk 'NR > 2 { print $1, $4 }' | LC_ALL=C sort > "$1.listeners"
	{
		for config in uhttpd rpcd network; do
			if [ -e "/etc/config/$config" ]; then
				sha256sum "/etc/config/$config"
			else
				printf 'absent /etc/config/%s\n' "$config"
			fi
		done
	} > "$1.configs"
}
if [ "$mode" = clean ] || [ "$mode" = headless ]; then
	snapshot_exposure /tmp/profiletime-exposure-before
fi
if [ "$upgrade" -eq 1 ]; then
	apk --allow-untrusted --simulate add "$backend" "$frontend"
	apk --allow-untrusted add "$backend" "$frontend"
	apk info -e "luci-app-profiletime=$package_version"
else
	apk --allow-untrusted add "$backend"
fi
apk info -e "profiletime=$package_version"
if [ "$mode" = clean ]; then
	OWRTPC_TEST_CTL_SOURCE=/usr/sbin/profiletimectl sh /project/tests/pipe-lock.sh
fi
apk info --who-owns /usr/sbin/profiletimectl | grep -q 'profiletime-'
apk info --who-owns /usr/libexec/rpcd/profiletime | grep -q 'profiletime-'
apk info --who-owns /usr/share/rpcd/acl.d/profiletime.json | grep -q 'profiletime-'
cmp /usr/share/licenses/profiletime/LICENSE /project/LICENSE
grep -qx '/etc/config/profiletime' /lib/apk/packages/profiletime.conffiles
if [ -f /lib/upgrade/keep.d/profiletime ]; then
	! grep -qx '/etc/profiletime/state/' /lib/upgrade/keep.d/profiletime
fi
if [ "$upgrade" -eq 1 ]; then
	cmp /etc/config/profiletime /tmp/expected-config
	uci -X show firewall | grep -F "path='/usr/share/profiletime/firewall.include'" > /tmp/actual-profiletime-include
	cmp /tmp/expected-profiletime-include /tmp/actual-profiletime-include
	[ "$(cat /tmp/profiletime/profile-preserved.used)" = 321 ]
	[ "$(cat /etc/profiletime/state/profile-preserved.used)" = 321 ]
	[ "$(cat /tmp/profiletime/profile-preserved.bonus)" = 3600 ]
	[ "$(cat /tmp/profiletime/device-02_11_22_33_44_55.used)" = 123 ]
fi
if [ "$mode" = disabled-upgrade ]; then
	if /etc/init.d/profiletime enabled || /etc/init.d/profiletime running; then
		echo 'FAIL: package upgrade reactivated a disabled service' >&2
		exit 1
	fi
	if nft list table inet profiletime >/dev/null 2>&1; then
		echo 'FAIL: package upgrade left a stopped service enforcing policy' >&2
		exit 1
	fi
	/etc/init.d/profiletime start
	/etc/init.d/profiletime running
	if /etc/init.d/profiletime enabled; then
		echo 'FAIL: manual start changed the service startup setting' >&2
		exit 1
	fi
	echo 'PASS: package lifecycle disabled-upgrade'
	exit 0
fi
/etc/init.d/profiletime enabled
/etc/init.d/profiletime running
uci -q delete profiletime.main.monitored_network || true
uci add_list profiletime.main.monitored_device=eth0
uci set profiletime.main.sample_interval=3600
uci set profiletime.package_details=profile
uci set profiletime.package_details.name='Package details fixture'
uci set profiletime.package_details.enabled=1
uci set profiletime.package_details.mon_thu_daily_minutes=60
uci add_list profiletime.package_details.device=02:AA:BB:CC:DD:EF
uci commit profiletime
/etc/init.d/profiletime restart
/etc/init.d/rpcd restart
ubus -t 30 wait_for profiletime session
profiletimectl validate | grep -qx OK
[ -x /usr/share/profiletime/firewall.include ]
nft delete table inet profiletime
/usr/share/profiletime/firewall.include
nft list table inet profiletime >/dev/null
if [ "$mode" = clean ] || [ "$mode" = headless ]; then
	snapshot_exposure /tmp/profiletime-exposure-after
	cmp /tmp/profiletime-exposure-before.listeners /tmp/profiletime-exposure-after.listeners
	cmp /tmp/profiletime-exposure-before.configs /tmp/profiletime-exposure-after.configs
	echo 'PASS: backend installation/start adds no TCP/UDP listener or web/login/network configuration changes'
fi
profiletimectl checkpoint
printf '123\n' > /tmp/profiletime/profile-package_details.used
profiletimectl sample
test ! -e /etc/profiletime/state/profile-package_details.used
/etc/init.d/profiletime stop
for attempt in 1 2 3 4 5; do
	[ ! -s /etc/profiletime/state/profile-package_details.used ] || break
	sleep 1
done
grep -qx '123' /etc/profiletime/state/profile-package_details.used
rm /tmp/profiletime/profile-package_details.used
/etc/init.d/profiletime start
for attempt in 1 2 3 4 5; do
	[ ! -s /tmp/profiletime/profile-package_details.used ] || break
	sleep 1
done
grep -qx '123' /tmp/profiletime/profile-package_details.used
echo 'PASS: usage stays in RAM during sampling and is restored after an orderly stop'
printf '456\n' > /tmp/profiletime/device-02AABBCCDDEF.used
status=$(ubus call profiletime status)
printf '%s\n' "$status" | grep -q profiles
printf '%s\n' "$status" | grep -q '02:AA:BB:CC:DD:EF'
printf '%s\n' "$status" | grep -q '"used_seconds": 456'
capabilities=$(ubus call profiletime capabilities)
printf '%s\n' "$capabilities" | jsonfilter -e '@.api' | grep -qx profiletime-mobile
printf '%s\n' "$capabilities" | jsonfilter -e '@.major' | grep -qx 1
printf '%s\n' "$capabilities" | jsonfilter -e '@.minor' | grep -qx 8
[ "$(printf '%s\n' "$capabilities" | jsonfilter -e '@.backend_version')" = "$package_version" ]
printf '%s\n' "$capabilities" | jsonfilter -e '@.features[*]' | grep -qx profiles.read
printf '%s\n' "$capabilities" | jsonfilter -e '@.features[*]' | grep -qx profiles.write
printf '%s\n' "$capabilities" | jsonfilter -e '@.features[*]' | grep -qx quick-actions
printf '%s\n' "$capabilities" | jsonfilter -e '@.features[*]' | grep -qx device-discovery
printf '%s\n' "$capabilities" | jsonfilter -e '@.features[*]' | grep -qx uci-apply-confirm
printf '%s\n' "$capabilities" | jsonfilter -e '@.features[*]' | grep -qx schedule-periods
printf '%s\n' "$capabilities" | jsonfilter -e '@.features[*]' | grep -qx device-usage
printf '%s\n' "$capabilities" | jsonfilter -e '@.features[*]' | grep -qx profile-edit-transaction
printf '%s\n' "$capabilities" | jsonfilter -e '@.features[*]' | grep -qx profile-create-transaction
printf '%s\n' "$capabilities" | jsonfilter -e '@.router_date' | grep -Eq '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
printf '%s\n' "$capabilities" | jsonfilter -e '@.router_timezone' | grep -q .
# Discovery must return data, not merely a registered empty object.
uci set dhcp.package_test=host
uci set dhcp.package_test.name=profiletime-discovery-test
uci set dhcp.package_test.mac=02:AA:BB:CC:DD:EE
uci set dhcp.package_test.ip=192.168.1.99
uci set dhcp.profiletime_test_dns=dnsmasq
uci set dhcp.profiletime_test_dns.leasefile=/tmp/profiletime-test.leases
uci commit dhcp
cat > /tmp/profiletime-test.leases <<'EOF'
0 02:AA:BB:CC:DD:EE 192.168.1.98 ignored-client-name *
0 02:aa:bb:cc:dd:ed 192.168.1.97 client-name *
0 02:aa:bb:cc:dd:ec 192.168.1.96 * *
1 02:aa:bb:cc:dd:eb 192.168.1.95 expired-client *
EOF
# Simulate a bound IPv6 lease in the standard odhcpd response format.
# This container does not start odhcpd or connect to a real LAN.
cat > /usr/libexec/rpcd/dhcp <<'EOF'
#!/bin/sh
case "$1:$2" in
    list:) echo '{"ipv4leases":{},"ipv6leases":{}}' ;;
    call:ipv4leases) echo '{"interface":{}}' ;;
    call:ipv6leases) echo '{"interface":{"lan":{"device":"eth0","leases":[{"duid":"0003000102aabbccdde9","flags":["bound"],"hostname":"ipv6-client","ipv6-addr":[{"address":"fd00::9"}]},{"duid":"0004000102aabbccdde8","flags":["bound"],"hostname":"no-known-mac","ipv6-addr":[{"address":"fd00::8"}]}]}}}' ;;
esac
EOF
chmod 0755 /usr/libexec/rpcd/dhcp
/etc/init.d/rpcd restart
ubus -t 30 wait_for profiletime dhcp session

discovery=$(ubus call profiletime devices)
device_field() {
	printf '%s\n' "$discovery" | jsonfilter -e "@.devices['$1'].$2"
}
[ "$(device_field 02:AA:BB:CC:DD:EE mac)" = 02:AA:BB:CC:DD:EE ]
[ "$(device_field 02:AA:BB:CC:DD:EE name)" = profiletime-discovery-test ]
[ "$(device_field 02:AA:BB:CC:DD:EE 'ipaddrs[1]')" = 192.168.1.98 ]
[ "$(device_field 02:AA:BB:CC:DD:ED name)" = client-name ]
[ "$(device_field 02:AA:BB:CC:DD:EC mac)" = 02:AA:BB:CC:DD:EC ]
[ -z "$(device_field 02:AA:BB:CC:DD:EC name)" ]
[ -z "$(device_field 02:AA:BB:CC:DD:EB mac)" ]
[ "$(device_field 02:AA:BB:CC:DD:EF mac)" = 02:AA:BB:CC:DD:EF ]
[ "$(device_field 02:AA:BB:CC:DD:E9 name)" = ipv6-client ]
[ "$(device_field 02:AA:BB:CC:DD:E9 'ip6addrs[0]')" = fd00::9 ]
if printf '%s\n' "$discovery" | grep -q no-known-mac; then
	echo "FAIL: discovery returned a device without a known MAC" >&2
	exit 1
fi
profiletimectl devices | grep -q profiletime-discovery-test
if [ "$mode" = headless ]; then
	# One stalled neighbour dump must not hide the other family or DHCP.
	probe=$(mktemp -d)
	cat > "$probe/ip" <<'EOF'
#!/bin/sh
if [ "$1" = "$STALLED_FAMILY" ]; then
	echo "$$" > "$PROBE_PID"
	exec sleep 10
fi
case "$*" in
	"-4 neigh show") echo '192.0.2.4 dev eth0 lladdr 02:00:00:00:00:04 REACHABLE' ;;
	"-6 neigh show") echo '2001:db8::6 dev eth0 lladdr 02:00:00:00:00:06 STALE' ;;
	*) exit 1 ;;
esac
EOF
	chmod 0755 "$probe/ip"
	for family in -4 -6; do
		started=$(date +%s)
		discovery=$(STALLED_FAMILY="$family" PROBE_PID="$probe/$family" PATH="$probe:$PATH" profiletimectl devices)
		[ "$(( $(date +%s) - started ))" -lt 8 ]
		[ -s "$probe/$family" ]
		if kill -0 "$(cat "$probe/$family")" 2>/dev/null; then
			echo "FAIL: stalled ip $family process survived discovery" >&2
			exit 1
		fi
		[ "$(device_field 02:AA:BB:CC:DD:ED name)" = client-name ]
		[ "$(device_field 02:AA:BB:CC:DD:EF mac)" = 02:AA:BB:CC:DD:EF ]
		case "$family" in
			-4) [ "$(device_field 02:00:00:00:00:06 'ip6addrs[0]')" = 2001:db8::6 ] ;;
			-6) [ "$(device_field 02:00:00:00:00:04 'ipaddrs[0]')" = 192.0.2.4 ] ;;
		esac
	done
	rm -rf "$probe"
	echo 'PASS: stalled IPv4 or IPv6 lookup leaves DHCP, assignments and the other family available'
	if apk info -e rpcd-mod-luci || ubus -S list luci-rpc | grep -qx luci-rpc; then
		echo "FAIL: discovery required the legacy LuCI RPC module" >&2
		exit 1
	fi
fi
echo 'PASS: device discovery returns static and DHCPv4/v6 names and MACs; expired or unidentifiable leases ignored'
# Authenticate a restricted client with only the backend grant.
uci set rpcd.package_test=login
uci set rpcd.package_test.username=profiletime-test
sed -i 's|^root:[^:]*:|root:$6$profiletime-test$0dhAFg5n8BhvKx.oaNzSNa4.WuDia1S4G8fVw0EXunBR6RKOgM5fZ6LjFQkk5i9JRxuVfznVCSRU7kbpz8tEn/:|' /etc/shadow
uci set rpcd.package_test.password='$p$root'
uci add_list rpcd.package_test.read=profiletime
uci add_list rpcd.package_test.write=profiletime
uci commit rpcd
/etc/init.d/rpcd restart
ubus -t 30 wait_for profiletime session
session=$(ubus call session login '{"username":"profiletime-test","password":"profiletime"}' | jsonfilter -e '@.ubus_rpc_session')
[ -n "$session" ]
check_access() {
	ubus call session access "{\"ubus_rpc_session\":\"$session\",\"scope\":\"$1\",\"object\":\"$2\",\"function\":\"$3\"}" |
		jsonfilter -e '@.access' | grep -qx true
}
check_access ubus profiletime status
check_access ubus profiletime capabilities
check_access ubus profiletime edit_snapshot
check_access ubus profiletime profile_apply
check_access ubus profiletime profile_create
check_access ubus profiletime profiles_reorder
check_access ubus profiletime profile_delete
check_access ubus profiletime set_block
check_access ubus profiletime reset
check_access ubus profiletime devices
check_access uci profiletime read
if check_access uci profiletime write || check_access uci firewall read || check_access ubus luci-rpc getHostHints; then
	echo 'FAIL: backend ACL grants extra LuCI permissions' >&2; exit 1
fi
sh /project/docker/policy-test.sh
if [ "$mode" != headless ]; then
	if ! apk info -e luci-app-profiletime; then
		apk --allow-untrusted add "$frontend"
	fi
	ubus -t 30 wait_for session profiletime
	apk info --who-owns /www/luci-static/resources/view/profiletime/profiles-v2.js | grep -q luci-app-profiletime
	cmp /usr/share/licenses/luci-app-profiletime/LICENSE /project/LICENSE
	/usr/sbin/uhttpd -f -h /www -x /cgi-bin -u /ubus -p 127.0.0.1:80 &
	sleep 1
	# LuCI correctly returns 403 with a login page for anonymous requests.
	# Authenticate and check that its dispatcher serves the ProfileTime view.
	ui_session=$(ubus call session login '{"username":"root","password":"profiletime"}' | jsonfilter -e '@.ubus_rpc_session')
	# Match LuCI session_setup(): authenticated sessions carry a CSRF token.
	ubus call session set "{\"ubus_rpc_session\":\"$ui_session\",\"values\":{\"token\":\"profiletime-package-test\"}}"
	wget -q --header="Cookie: sysauth_http=$ui_session" -O /tmp/luci.html http://127.0.0.1/cgi-bin/luci/admin/services/profiletime
	grep -q 'profiletime/profiles-v2' /tmp/luci.html
	wget -q -O - http://127.0.0.1/luci-static/resources/view/profiletime/profiles-v2.js | grep -q 'callStatus'
	pid_before=$(pidof profiletimed)
	[ -n "$pid_before" ]
	apk del luci-app-profiletime
	[ "$(pidof profiletimed)" = "$pid_before" ]
	[ ! -e /www/luci-static/resources/view/profiletime/profiles-v2.js ]
	apk info -e profiletime
	/etc/init.d/rpcd restart
	ubus -t 30 wait_for profiletime session
	ubus call profiletime status | grep -q profiles
	ubus call profiletime devices | grep -q profiletime-discovery-test
	# A fresh login, after rpcd reload, must still receive backend permissions.
	session=$(ubus call session login '{"username":"profiletime-test","password":"profiletime"}' | jsonfilter -e '@.ubus_rpc_session')
	check_access ubus profiletime set_block
	check_access ubus profiletime devices
	check_access uci profiletime read
	if check_access uci profiletime write || check_access uci firewall read; then
		echo 'FAIL: LuCI-specific permissions remain available after removal' >&2; exit 1
	fi
	sh /project/docker/policy-test.sh
fi

# Reset is a backend operation, tested after removing the UI and on a fully
# headless system as well. Keep identifiers/MACs unchanged to catch resurrection.
uci set profiletime.reset_test=profile
uci set profiletime.reset_test.name='Reset fixture'
uci set profiletime.reset_test.enabled=1
uci set profiletime.reset_test.blocked=1
uci set profiletime.reset_test.daily_minutes=60
uci add_list profiletime.reset_test.device=02:11:22:33:44:56
uci commit profiletime
/etc/init.d/profiletime restart
profiletimectl init
printf '321\n' > /tmp/profiletime/profile-reset_test.used
printf '3600\n' > /tmp/profiletime/profile-reset_test.bonus
printf '1\n' > /tmp/profiletime/profile-reset_test.all_day
printf '123\n' > /tmp/profiletime/device-02_11_22_33_44_56.used
printf '1\n' > /tmp/profiletime/device-02_11_22_33_44_56.activity-active
profiletimectl checkpoint
nft list table inet profiletime | grep -q profiletime-block:manual
cp /etc/config/profiletime /tmp/reset-before-config
if profiletimectl reset; then
	echo 'FAIL: CLI reset accepted missing confirmation' >&2; exit 1
fi
for request in '{}' '{"confirmation":"RESET"}' '{"confirmation":true}'; do
	ubus call profiletime reset "$request" | jsonfilter -e '@.success' | grep -qx false
done
cmp /etc/config/profiletime /tmp/reset-before-config
[ "$(cat /tmp/profiletime/profile-reset_test.used)" = 321 ]
mkdir /var/lock/profiletime-action.lock
ubus call profiletime reset '{"confirmation":"RESET PROFILETIME"}' | jsonfilter -e '@.error' | grep -q 'ProfileTime is busy'
rmdir /var/lock/profiletime-action.lock
cmp /etc/config/profiletime /tmp/reset-before-config
mv /etc/profiletime/state /etc/profiletime/state.saved
ln -s /etc/profiletime/state.saved /etc/profiletime/state
ubus call profiletime reset '{"confirmation":"RESET PROFILETIME"}' | jsonfilter -e '@.error' | grep -q 'symlinked'
rm /etc/profiletime/state
mv /etc/profiletime/state.saved /etc/profiletime/state
cmp /etc/config/profiletime /tmp/reset-before-config

# A read-only login must not acquire the destructive method.
uci set rpcd.reset_reader=login
uci set rpcd.reset_reader.username=profiletime-reader
uci set rpcd.reset_reader.password='$p$root'
uci add_list rpcd.reset_reader.read=profiletime
uci set rpcd.audit_denied=login
uci set rpcd.audit_denied.username=profiletime-no-access
uci set rpcd.audit_denied.password='$p$root'
uci add_list rpcd.audit_denied.read=unauthenticated
uci commit rpcd
/etc/init.d/rpcd restart
ubus -t 30 wait_for session profiletime
session=$(ubus call session login '{"username":"profiletime-reader","password":"profiletime"}' | jsonfilter -e '@.ubus_rpc_session')
check_access ubus profiletime status
sh /project/docker/http-acl-test.sh "$session"
if check_access ubus profiletime reset; then
	echo 'FAIL: read-only user may reset' >&2; exit 1
fi
if check_access ubus profiletime profiles_reorder; then
	echo 'FAIL: read-only user may reorder profiles' >&2; exit 1
fi
if check_access ubus profiletime profile_delete; then
	echo 'FAIL: read-only user may delete profiles' >&2; exit 1
fi
session=$(ubus call session login '{"username":"profiletime-test","password":"profiletime"}' | jsonfilter -e '@.ubus_rpc_session')
check_access ubus profiletime reset
# Simulate a pending LuCI edit after the UI has been removed. The core-only
# role cannot create these edits through the generic UCI API.
mkdir -p "/var/run/rpcd/uci-$session"
uci -P "/var/run/rpcd/uci-$session" set profiletime.main.enabled=0
ubus call profiletime reset '{"confirmation":"RESET PROFILETIME"}' | jsonfilter -e '@.error' | grep -q 'pending ProfileTime changes'
cmp /etc/config/profiletime /tmp/reset-before-config
/etc/init.d/profiletime running
uci -P "/var/run/rpcd/uci-$session" revert profiletime
[ ! -s "/var/run/rpcd/uci-$session/profiletime" ]
mkdir -p /var/run/rpcd/snapshot-files
cp /etc/config/profiletime /var/run/rpcd/snapshot-files/profiletime
ubus call profiletime reset '{"confirmation":"RESET PROFILETIME"}' | jsonfilter -e '@.error' | grep -q 'pending ProfileTime changes'
rm /var/run/rpcd/snapshot-files/profiletime
# Missing packaged defaults must fail without stopping or deleting anything.
mv /usr/share/profiletime/defaults/profiletime /usr/share/profiletime/defaults/profiletime.saved
ubus call profiletime reset '{"confirmation":"RESET PROFILETIME"}' | jsonfilter -e '@.success' | grep -qx false
mv /usr/share/profiletime/defaults/profiletime.saved /usr/share/profiletime/defaults/profiletime
cmp /etc/config/profiletime /tmp/reset-before-config
/etc/init.d/profiletime running

# Preserve router settings, discoveries, signing keys and explicit backups.
mkdir -p /root/profiletime-migration-test
printf 'keep backup\n' > /root/profiletime-migration-test/config
printf 'config client preserved\n' > /etc/config/gl-client
if [ ! -e /etc/config/network ]; then printf 'config interface preserved\n' > /etc/config/network; fi
if [ ! -e /etc/config/wireless ]; then printf 'config wifi-device preserved\n' > /etc/config/wireless; fi
sha256sum /etc/config/firewall /etc/config/network /etc/config/wireless /etc/config/dhcp \
	/etc/config/rpcd /etc/config/gl-client /etc/shadow /etc/apk/keys/* \
	/root/profiletime-migration-test/config > /tmp/reset-unrelated.sha256
nft add table inet reset_unrelated
nft add chain inet reset_unrelated preserved
ubus call profiletime reset '{"confirmation":"RESET PROFILETIME"}' | jsonfilter -e '@.success' | grep -qx true
cmp /etc/config/profiletime /usr/share/profiletime/defaults/profiletime
sha256sum -c /tmp/reset-unrelated.sha256
nft list chain inet reset_unrelated preserved >/dev/null
nft list table inet profiletime > /tmp/reset-rules
if grep -q 'profiletime-block:\|profiletime-device:' /tmp/reset-rules; then
	echo 'FAIL: old reset rules remain' >&2; exit 1
fi
/etc/init.d/profiletime running
profiletimectl validate | grep -qx OK
! uci show profiletime | grep -q '=profile'
for dir in /tmp/profiletime /etc/profiletime/state; do
	[ ! -e "$dir/profile-reset_test.used" ]
	[ ! -e "$dir/profile-reset_test.bonus" ]
	[ ! -e "$dir/profile-reset_test.all_day" ]
	[ ! -e "$dir/device-02_11_22_33_44_56.used" ]
	[ ! -e "$dir/device-02_11_22_33_44_56.activity-active" ]
done
# Reusing the exact section/MAC and restarting must not revive today's data.
uci set profiletime.reset_test=profile
uci set profiletime.reset_test.name='New profile'
uci set profiletime.reset_test.daily_minutes=60
uci add_list profiletime.reset_test.device=02:11:22:33:44:56
uci commit profiletime
/etc/init.d/profiletime restart
profiletimectl init
ubus call profiletime status | jsonfilter -e '@.profiles[0].used_seconds' | grep -qx 0
ubus call profiletime status | jsonfilter -e '@.profiles[0].bonus_seconds' | grep -qx 0
profiletimectl diagnostics | grep -q '02:11:22:33:44:56.*0'
if [ "$mode" = clean ]; then
	# A post-deletion error must report partial failure, never false success.
	mkdir /tmp/reset-failbin
	printf '#!/bin/sh\nexit 1\n' > /tmp/reset-failbin/nft
	chmod 0755 /tmp/reset-failbin/nft
	if PATH="/tmp/reset-failbin:$PATH" profiletimectl reset --confirm > /tmp/reset-failure 2>&1; then
		echo 'FAIL: reset succeeded despite failed firewall initialization' >&2; exit 1
	fi
	grep -q 'Data was reset, but ProfileTime firewall cleanup failed' /tmp/reset-failure
	! /etc/init.d/profiletime running
	cmp /etc/config/profiletime /usr/share/profiletime/defaults/profiletime
fi
# Reset must also recover missing/broken active configuration, via CLI.
printf 'invalid UCI input\n' > /etc/config/profiletime
profiletimectl reset --confirm
cmp /etc/config/profiletime /usr/share/profiletime/defaults/profiletime
/etc/init.d/profiletime running
echo 'PASS: full reset, confirmation, ACLs, staged changes, preserved router data and restart'
sh /project/docker/firewall-lifecycle-test.sh
echo "PASS: package lifecycle $mode"
