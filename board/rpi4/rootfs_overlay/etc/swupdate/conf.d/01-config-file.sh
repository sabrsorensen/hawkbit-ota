# swupdate's compiled-in default config path is /etc/swupdate.cfg, but ours
# lives at /etc/swupdate/swupdate.cfg. Without an explicit -f, swupdate.sh's
# exec never loads any config file at all ("No config settings found for
# module X" for every module), which is why tenant/url/id appeared to be
# "missing" - the mandatory-argument check merges CLI args with config-file
# settings, and no config was ever being read.
SWUPDATE_ARGS="$SWUPDATE_ARGS -f /etc/swupdate/swupdate.cfg"
