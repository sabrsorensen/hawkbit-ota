# swupdate.sh hardcodes -v (loglevel=DEBUGLEVEL, the maximum) into
# SWUPDATE_ARGS by default. At that verbosity, process_notification_thread()
# batches every internal log line - including TRACE-level logging of
# swupdate's own outgoing HTTP feedback POSTs - into the next feedback
# POST's "details" array. Since each POST's body is itself logged at TRACE,
# it becomes raw material for the *next* batch, snowballing payload size
# with every progress update until hawkBit's rate limiter (429) rejects it.
#
# getopt processes -v and -l in argument order and both just assign the
# same loglevel variable, so appending -l here (after swupdate.sh's -v)
# overrides it: INFOLEVEL keeps genuinely useful INFO/WARN/ERROR messages
# without the TRACE/DEBUG noise that causes the snowball.
SWUPDATE_ARGS="$SWUPDATE_ARGS -l 2"
