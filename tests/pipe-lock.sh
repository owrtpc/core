#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
set -eu
PROJECT_DIR=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
CTL_SOURCE=${OWRTPC_TEST_CTL_SOURCE:-$PROJECT_DIR/profiletime/files/usr/sbin/profiletimectl}
work=$(mktemp -d /tmp/profiletime-pipe-lock.XXXXXX)
trap 'rm -rf "$work"' EXIT
# Run the actual CLI with isolated OpenWrt dependencies and a large response.
sed "s|^\. /usr/share/profiletime/lock.sh$|. $PROJECT_DIR/profiletime/files/usr/share/profiletime/lock.sh|" \
    "$CTL_SOURCE" > "$work/ctl"
cat > "$work/functions.sh" <<'EOF'
config_load() { :; }
config_foreach() {
    i=0
    while [ "$i" -lt 10000 ]; do
        printf 'diagnostic fixture row %s\n' "$i"
        i=$((i + 1))
    done
}
EOF
PROFILETIME_TEST_MODE=0 PROFILETIME_FUNCTIONS_LIB="$work/functions.sh" \
PROFILETIME_STATE_DIR="$work/state" PROFILETIME_PERSIST_DIR="$work/persist" \
PROFILETIME_LOCK_DIR="$work/locks" sh "$work/ctl" diagnostics 2> "$work/stderr" |
    head -n 1 > /dev/null
if [ -d "$work/locks/profiletime-engine.lock" ]; then
    echo 'FAIL: interrupted diagnostic output left the engine locked'
    exit 1
fi
# A later CLI read must still acquire the same lock successfully.
PROFILETIME_TEST_MODE=0 PROFILETIME_FUNCTIONS_LIB="$work/functions.sh" \
PROFILETIME_STATE_DIR="$work/state" PROFILETIME_PERSIST_DIR="$work/persist" \
PROFILETIME_LOCK_DIR="$work/locks" sh "$work/ctl" diagnostics > /dev/null
echo 'PASS: interrupted diagnostics release the engine lock; subsequent reads succeed'
