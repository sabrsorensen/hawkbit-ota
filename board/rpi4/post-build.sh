#!/bin/sh
# Runs on every `make`, after packages are installed into TARGET_DIR.
#
# Fills in this device's hawkBit settings, writes the demo web page and
# moves SWUpdate to start after the boot health check.
#
# Reads settings from device.env at the top of this repo (not tracked by Git;
# copy device.env.example to start). These may also be set in the environment:
#   DEMO_NAME     name shown on the demo web page (default: Zaphod)
#   IMAGE_VERSION version shown on the demo web page (default: dev)
#   BREAK_HEALTH  set to 1 to build an image that fails its health check,
#                 to test automatic rollback

set -eu

BOARD_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_DIR="$(cd "$BOARD_DIR/../.." && pwd)"

if [ ! -f "$REPO_DIR/device.env" ]; then
	echo "post-build: missing $REPO_DIR/device.env (copy device.env.example)" >&2
	exit 1
fi
# shellcheck source=/dev/null
. "$REPO_DIR/device.env"

: "${HAWKBIT_URL:?set HAWKBIT_URL in device.env}"
: "${HAWKBIT_TENANT:=default}"
: "${HAWKBIT_DEVICE_ID:?set HAWKBIT_DEVICE_ID in device.env}"
: "${HAWKBIT_TARGET_TOKEN:?set HAWKBIT_TARGET_TOKEN in device.env}"
DEMO_NAME="${DEMO_NAME:-Zaphod}"
IMAGE_VERSION="${IMAGE_VERSION:-dev}"

# fstab mounts the boot partition at /boot, where the U-Boot settings file
# (uboot.env) lives. Git cannot store an empty folder, so create it here.
mkdir -p "$TARGET_DIR/boot"

# Console login on the HDMI screen as well as the serial port.
grep -qE '^tty1::' "$TARGET_DIR/etc/inittab" ||
	sed -i '/GENERIC_SERIAL/a\
tty1::respawn:/sbin/getty -L  tty1 0 vt100 # HDMI console' "$TARGET_DIR/etc/inittab"

# hawkBit settings. "|" is the sed separator, so it can't appear in values.
sed -e "s|@HAWKBIT_URL@|$HAWKBIT_URL|" \
	-e "s|@HAWKBIT_TENANT@|$HAWKBIT_TENANT|" \
	-e "s|@HAWKBIT_DEVICE_ID@|$HAWKBIT_DEVICE_ID|" \
	-e "s|@HAWKBIT_TARGET_TOKEN@|$HAWKBIT_TARGET_TOKEN|" \
	"$BOARD_DIR/swupdate.cfg.in" > "$TARGET_DIR/etc/swupdate/swupdate.cfg"
chmod 600 "$TARGET_DIR/etc/swupdate/swupdate.cfg"

# Optional SSH keys for root (Dropbear refuses empty passwords).
if [ -n "${SSH_AUTHORIZED_KEYS:-}" ]; then
	install -d -m 700 "$TARGET_DIR/root/.ssh"
	install -m 600 "$SSH_AUTHORIZED_KEYS" "$TARGET_DIR/root/.ssh/authorized_keys"
fi

# Demo page. The boot health check looks for this page, so leaving it out
# makes a deliberately broken image.
mkdir -p "$TARGET_DIR/var/www/data"
rm -f "$TARGET_DIR/var/www/data/index.html"
if [ "${BREAK_HEALTH:-0}" != 1 ]; then
	cat > "$TARGET_DIR/var/www/data/index.html" <<HTML
<!DOCTYPE html>
<html>
<head><title>hawkBit OTA demo</title></head>
<body>
<h1>Hello from $DEMO_NAME</h1>
<p>Image version $IMAGE_VERSION</p>
</body>
</html>
HTML
fi

# SWUpdate reports an update's result to hawkBit as soon as it starts, so it
# must start after S95ab-health has judged the update.
if [ -e "$TARGET_DIR/etc/init.d/S80swupdate" ]; then
	mv "$TARGET_DIR/etc/init.d/S80swupdate" "$TARGET_DIR/etc/init.d/S98swupdate"
fi
