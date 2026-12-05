#!/bin/bash
# Upload an update file to hawkBit and send it to the device.
#
# Usage: swu/deploy.sh <file.swu> <name> <version>
#   e.g. swu/deploy.sh out/ford-1.0.1.swu Ford 1.0.1
#
# Reads the device name from device.env. Asks for the hawkBit admin password,
# or takes it from HAWKBIT_PASSWORD. Needs curl and jq.
set -euo pipefail

[ $# -eq 3 ] || { echo "usage: $0 <file.swu> <name> <version>" >&2; exit 1; }
FILE=$1 NAME=$2 VERSION=$3
[ -f "$FILE" ] || { echo "no such file: $FILE" >&2; exit 1; }

cd "$(dirname "$0")/.."
. ./device.env
# The management API runs on port 8082 (device polling is on 8081).
MGMT_URL=${HAWKBIT_MGMT_URL:-${HAWKBIT_URL%:*}:8082}
HAWKBIT_USER=${HAWKBIT_USER:-admin}
if [ -z "${HAWKBIT_PASSWORD:-}" ]; then
	read -rsp "hawkBit password for $HAWKBIT_USER: " HAWKBIT_PASSWORD
	echo
fi

# api <method> <path> [curl args...]: call the API and print the JSON reply.
api() {
	local method=$1 path=$2
	shift 2
	curl -sS --fail-with-body -u "$HAWKBIT_USER:$HAWKBIT_PASSWORD" \
		-X "$method" "$MGMT_URL/rest/v1$path" "$@"
}
json() { api "$1" "$2" -H 'Content-Type: application/json' -d "$3"; }

echo "Creating software module $NAME $VERSION"
module=$(json POST /softwaremodules \
	"[{\"name\":\"$NAME\",\"version\":\"$VERSION\",\"type\":\"os\"}]" | jq -r '.[0].id')

echo "Uploading $FILE"
api POST "/softwaremodules/$module/artifacts" -F "file=@$FILE" > /dev/null

echo "Creating distribution set $NAME $VERSION"
set_id=$(json POST /distributionsets \
	"[{\"name\":\"$NAME\",\"version\":\"$VERSION\",\"type\":\"os\",\"modules\":[{\"id\":$module}]}]" |
	jq -r '.[0].id')

echo "Assigning it to $HAWKBIT_DEVICE_ID"
json POST "/distributionsets/$set_id/assignedTargets" \
	"[{\"id\":\"$HAWKBIT_DEVICE_ID\",\"type\":\"forced\"}]" | jq -c .
