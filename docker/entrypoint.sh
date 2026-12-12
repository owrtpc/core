#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later

set -eu

UBUS_SOCKET=/var/run/ubus/ubus.sock
UBUSD_PID=''
PROCD_PID=''
RPCD_PID=''

cleanup() {
	/etc/init.d/profiletime stop 2>/dev/null || true
	[ -z "$RPCD_PID" ] || kill "$RPCD_PID" 2>/dev/null || true
	[ -z "$PROCD_PID" ] || kill "$PROCD_PID" 2>/dev/null || true
	[ -z "$UBUSD_PID" ] || kill "$UBUSD_PID" 2>/dev/null || true
}
trap cleanup EXIT INT TERM

mkdir -p /tmp/lock /tmp/log /var/run/ubus /etc/profiletime/state

# Test-only credential: root / profiletime
sed -i 's|^root:[^:]*:|root:$6$profiletime-test$0dhAFg5n8BhvKx.oaNzSNa4.WuDia1S4G8fVw0EXunBR6RKOgM5fZ6LjFQkk5i9JRxuVfznVCSRU7kbpz8tEn/:|' /etc/shadow

if [ -x /etc/uci-defaults/90-profiletime ]; then
	/etc/uci-defaults/90-profiletime
fi

# netifd is intentionally not started in Docker. Use the container interface
# directly while keeping wan/wan6 as the defaults in the distributable package.
uci -q delete profiletime.main.monitored_network || true
uci -q delete profiletime.main.monitored_device || true
uci add_list profiletime.main.monitored_device='eth0'
uci commit profiletime

/sbin/ubusd -s "$UBUS_SOCKET" &
UBUSD_PID=$!
attempt=0
while [ ! -S "$UBUS_SOCKET" ]; do
	attempt=$((attempt + 1))
	[ "$attempt" -lt 10 ] || { echo 'ubusd did not create its socket' >&2; exit 1; }
	sleep 1
done

mkdir -p /tmp/profiletime-empty-init
/sbin/procd -s "$UBUS_SOCKET" \
	-I /tmp/profiletime-empty-init \
	-R /tmp/profiletime-empty-init \
	-S &
PROCD_PID=$!

attempt=0
while ! ubus -s "$UBUS_SOCKET" list system >/dev/null 2>&1; do
	attempt=$((attempt + 1))
	[ "$attempt" -lt 10 ] || { echo 'procd did not register the system object' >&2; exit 1; }
	sleep 1
done

/sbin/rpcd -s "$UBUS_SOCKET" &
RPCD_PID=$!

ubus -s "$UBUS_SOCKET" -t 30 wait_for service
/etc/init.d/profiletime start

echo 'OWRTPC test router ready at http://localhost:8080/ (root / profiletime)'
exec /usr/sbin/uhttpd -f \
	-h /www \
	-r 'OWRTPC Docker' \
	-x /cgi-bin \
	-u /ubus \
	-t 60 \
	-T 30 \
	-p 0.0.0.0:80
