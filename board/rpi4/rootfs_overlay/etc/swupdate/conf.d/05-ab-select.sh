# Select the currently-inactive rootfs slot as the OTA install target.
# swupdate.sh assigns SWUPDATE_ARGS before sourcing conf.d/*, so this must
# append directly to SWUPDATE_ARGS rather than SWUPDATE_EXTRA_ARGS.
ACTIVE_SLOT="$(fw_printenv -n active_slot 2>/dev/null)"
case "$ACTIVE_SLOT" in
	b) TARGET_SELECT="stable,copy2" ;;
	*) TARGET_SELECT="stable,copy3" ;;
esac
SWUPDATE_ARGS="$SWUPDATE_ARGS -e $TARGET_SELECT"
