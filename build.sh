#!/bin/sh
# Build a Raspberry Pi 4 image and a matching hawkBit update (.swu).
#
# Usage: ./build.sh <demo name> <version> [--broken]
#   ./build.sh Zaphod 1.0.0            first image, to flash to the SD card
#   ./build.sh Ford 1.0.1              an update to upload to hawkBit
#   ./build.sh Trillian 1.0.2 --broken an update that fails its health check,
#                                      to test automatic rollback
#
# Outputs:
#   output/images/sdcard.img (+ .bmap)  full SD card image
#   out/<name>-<version>.swu            update for hawkBit

set -eu

BUILDROOT_VERSION=2026.05.1
BUILDROOT_URL="${BUILDROOT_URL:-https://gitlab.com/buildroot.org/buildroot.git}"

if [ $# -lt 2 ]; then
	sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'
	exit 1
fi
NAME="$1"
VERSION="$2"
BROKEN=0
[ "${3:-}" = --broken ] && BROKEN=1

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$REPO_DIR"

if [ ! -d buildroot ]; then
	git clone --depth 1 --branch "$BUILDROOT_VERSION" "$BUILDROOT_URL" buildroot
fi
if [ ! -f output/.config ]; then
	make -C buildroot BR2_EXTERNAL="$REPO_DIR" O="$REPO_DIR/output" rpi4_hawkbit_ota_defconfig
fi

DEMO_NAME="$NAME" IMAGE_VERSION="$VERSION" BREAK_HEALTH="$BROKEN" \
	make -C output

slug="$(echo "$NAME" | tr '[:upper:]' '[:lower:]')"
[ "$BROKEN" = 1 ] && slug="$slug-broken"
swu/build-swu.sh output/images/rootfs.ext4 "out/$slug-$VERSION.swu" "$VERSION"
