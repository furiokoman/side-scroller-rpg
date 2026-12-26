#!/usr/bin/env bash
# Lets an older PC build update itself to the new one, from a local server:
# it has to load the new build, replace itself, start again and clean up.
#
#   tests/run_update.sh <older game> <folder with the new zips> <commit> <build number>
set -u
OLD="$1"; ZIPS="$2"; SHA="$3"; BUILD="$4"
cd "$(dirname "$0")/.."
PY="$(command -v python3 || command -v python)"
PORT=8765
URL="http://127.0.0.1:$PORT"

"$PY" tools/pc_version.py "$ZIPS" "$URL" "$SHA" "$BUILD" || exit 1
"$PY" -m http.server "$PORT" --bind 127.0.0.1 --directory "$ZIPS" > /dev/null 2>&1 &
SERVER=$!
trap 'kill $SERVER; rm -f "$ZIPS/version.json"' EXIT
sleep 2

DIR="$(mktemp -d)"
GAME="$DIR/$(basename "$OLD")"
cp "$OLD" "$GAME"
[ "$(uname -s)" = Linux ] && export XDG_DATA_HOME="$DIR/data" && mkdir -p "$XDG_DATA_HOME"
WANT="$("$PY" -c 'import json,sys; d=json.load(open(sys.argv[1])); print([v["file_sha256"] for v in d.values() if isinstance(v, dict) and v["file"] == sys.argv[2]][0])' "$ZIPS/version.json" "$(basename "$OLD")")"

AUREM_UPDATE_URL="$URL/version.json" timeout 120 "$GAME" --headless
echo "The old build closed with exit code $?."
# The new one started by itself and deletes the old file.
for _ in $(seq 1 30); do
	[ ! -e "$GAME.old" ] && break
	sleep 1
done
ls -la "$DIR"
if [ "$(sha256sum "$GAME" | cut -d' ' -f1 | tr -d '\\')" != "$WANT" ]; then
	echo "The game did not replace itself with the new build."
	exit 1
fi
for ENDING in old new download; do
	if [ -e "$GAME.$ENDING" ]; then
		echo "Left behind: $GAME.$ENDING (did the new build start?)"
		exit 1
	fi
done
echo "The update works."
