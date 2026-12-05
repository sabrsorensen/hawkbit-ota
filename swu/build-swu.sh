#!/bin/sh
# Package sw-description + a rootfs.ext4 image into a .swu artifact.
#
# Usage: build-swu.sh <rootfs.ext4 path> <output.swu> [version]
#
# The sw-description template always references "rootfs.ext4" by filename
# (matching what genimage/Buildroot produces), so the source image is staged
# under that name regardless of its original filename.

set -e

ROOTFS_IMG="$1"
OUTPUT_SWU="$2"
VERSION="${3:-1.0.0}"

if [ -z "$ROOTFS_IMG" ] || [ -z "$OUTPUT_SWU" ]; then
    echo "Usage: $0 <rootfs.ext4 path> <output.swu> [version]" >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOTFS_IMG="$(cd "$(dirname "$ROOTFS_IMG")" && pwd)/$(basename "$ROOTFS_IMG")"
mkdir -p "$(dirname "$OUTPUT_SWU")"
OUTPUT_SWU="$(cd "$(dirname "$OUTPUT_SWU")" && pwd)/$(basename "$OUTPUT_SWU")"

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

sed "s/version = \"[^\"]*\"/version = \"$VERSION\"/" \
    "$SCRIPT_DIR/sw-description" > "$WORK_DIR/sw-description"
cp "$ROOTFS_IMG" "$WORK_DIR/rootfs.ext4"

(
    cd "$WORK_DIR"
    printf '%s\n%s\n' "sw-description" "rootfs.ext4" | cpio -ov -H crc > "$OUTPUT_SWU"
)

echo "Built: $OUTPUT_SWU (version $VERSION, from $ROOTFS_IMG)"
