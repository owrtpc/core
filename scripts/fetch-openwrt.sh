#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Use only the checksums pinned in this repository, regardless of the server.
set -eu
dest=$1
sha256=$2
path=releases/25.12.5/targets/mediatek/filogic
partial=$(mktemp "$dest.part.XXXXXX")
trap 'rm -f "$partial"' EXIT
trap 'exit 1' INT TERM
for base in https://downloads.openwrt.org https://mirror.math.princeton.edu/pub/openwrt; do
	echo "Fetching ${dest##*/} from $base"
	if curl --fail --silent --show-error --location --proto '=https' --http1.1 \
		--connect-timeout 15 --speed-limit 262144 --speed-time 60 --max-time 1000 \
		-o "$partial" "$base/$path/${dest##*/}"; then
		printf '%s  %s\n' "$sha256" "$partial" | shasum -a 256 -c -
		mv "$partial" "$dest"
		exit 0
	fi
done
echo "Could not download ${dest##*/} from either server" >&2
exit 1
