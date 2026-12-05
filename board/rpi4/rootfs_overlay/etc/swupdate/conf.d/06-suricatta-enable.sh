# Start suricatta, SWUpdate's hawkBit client.
#
# swupdate.sh only passes -u (which starts suricatta) when
# SWUPDATE_SURICATTA_ARGS is non-empty, and nothing sets it by default. A
# single space is enough to start it without overriding anything, so every
# real setting (url, tenant, id, token, poll delay) stays in
# /etc/swupdate/swupdate.cfg.
SWUPDATE_SURICATTA_ARGS=" "
