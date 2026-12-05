#!/bin/bash

set -e

BOARD_DIR="$(dirname $0)"
GENIMAGE_TMP="${BUILD_DIR}/genimage.tmp"

# The RPi-firmware-supplied bcm2711-rpi-4-b.dtb has chosen/stdout-path
# pointing at serial0 (the mini-UART), but dtoverlay=miniuart-bt repurposes
# that for Bluetooth and gives GPIO14/15 to the PL011 (serial1) instead.
# Without this fixup, U-Boot's serial_check_stdout() tries to bind the
# mini-UART node as console and crashes.
mkdir -p "${BINARIES_DIR}/rpi-firmware/overlays"
"${HOST_DIR}/bin/dtc" -@ -I dts -O dtb \
	-o "${BINARIES_DIR}/rpi-firmware/overlays/fix-stdout.dtbo" \
	"${BOARD_DIR}/fix-stdout.dts"

# U-Boot only creates uboot.env (its CONFIG_ENV_IS_IN_FAT env file) on its
# first saveenv, which may never happen. But libubootenv's config parser
# stat()s the configured env file before it even attempts a read, so
# fw_printenv/fw_setenv (and SWUpdate's bootloader handler) hard-fail with
# "Cannot initialize environment" if it doesn't exist yet - the DEFAULT_ENV
# fallback never gets a chance to run. Pre-seed a valid env image at build
# time so a fresh card always has one.
"${HOST_DIR}/bin/mkenvimage" -s 0x4000 \
	-o "${BINARIES_DIR}/uboot.env" \
	"${TARGET_DIR}/etc/u-boot-initial-env"

# Build genimage.cfg from the template, listing every boot partition file.
GENIMAGE_CFG="${BINARIES_DIR}/genimage.cfg"
FILES=()

for i in "${BINARIES_DIR}"/*.dtb "${BINARIES_DIR}"/rpi-firmware/*; do
	FILES+=( "${i#${BINARIES_DIR}/}" )
done

# U-Boot is launched by the Raspberry Pi firmware via kernel= in config.txt.
# The Linux kernel is loaded by U-Boot from extlinux.conf.
FILES+=( "Image" "u-boot.bin" "uboot.env" )

EXTLINUX_DIR="${BINARIES_DIR}/extlinux"
mkdir -p "${EXTLINUX_DIR}"
cp "${BOARD_DIR}/extlinux.conf" "${EXTLINUX_DIR}/extlinux.conf"

BOOT_FILES=$(printf '\\t\\t\\t"%s",\\n' "${FILES[@]}")
sed "s|#BOOT_FILES#|${BOOT_FILES}|" "${BOARD_DIR}/genimage.cfg.in" \
	> "${GENIMAGE_CFG}"

# Pass an empty rootpath. genimage makes a full copy of the given rootpath to
# ${GENIMAGE_TMP}/root so passing TARGET_DIR would be a waste of time and disk
# space. We don't rely on genimage to build the rootfs image, just to insert a
# pre-built one in the disk image.

trap 'rm -rf "${ROOTPATH_TMP}"' EXIT
ROOTPATH_TMP="$(mktemp -d)"

rm -rf "${GENIMAGE_TMP}"

genimage \
	--rootpath "${ROOTPATH_TMP}"   \
	--tmppath "${GENIMAGE_TMP}"    \
	--inputpath "${BINARIES_DIR}"  \
	--outputpath "${BINARIES_DIR}" \
	--config "${GENIMAGE_CFG}"

# sdcard.img reserves 10GiB per rootfs slot but only ships a few hundred MB
# of actual content; generate a .bmap so bmaptool can flash it to a real SD
# card without physically writing the empty reserved space.
"${HOST_DIR}/bin/bmaptool" create "${BINARIES_DIR}/sdcard.img" \
	-o "${BINARIES_DIR}/sdcard.img.bmap"

exit $?
