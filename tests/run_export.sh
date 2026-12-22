#!/usr/bin/env bash
# Starts an exported PC build without a window for a few seconds and fails if
# it doesn't come up, prints an error, or keeps its saves in the wrong folder
# (Steam Cloud syncs that folder, see docs/STEAM.md).
#
#   tests/run_export.sh <path to the exported game> [demo]
#
# With "demo" the build has to be the demo, without it the full version.
set -u
GAME="$1"
WANT="${2:-full}"
LOG="$(mktemp)"
FOLDER="Wardens of Aurem"

# Where the operating system keeps application data.
case "$(uname -s)" in
	Linux) export XDG_DATA_HOME="$(mktemp -d)"; DATA="$XDG_DATA_HOME" ;;
	*) DATA="$(cygpath -u "$APPDATA")" ;;
esac

"$GAME" --headless --quit-after 300 > "$LOG" 2>&1
CODE=$?
cat "$LOG"
if [ "$CODE" != 0 ]; then
	echo "The build stopped with exit code $CODE."
	exit 1
fi
# (Stopping from outside leaves the running scene loaded: not an error of the game.)
if grep -v "still in use at exit" "$LOG" | grep -qE "SCRIPT ERROR|^ERROR"; then
	echo "The build printed errors."
	exit 1
fi
IS=full
grep -q "^Demo version" "$LOG" && IS=demo
if [ "$IS" != "$WANT" ]; then
	echo "This should be the $WANT version, but it is the $IS version."
	exit 1
fi
if [ ! -d "$DATA/$FOLDER" ]; then
	echo "No save folder at $DATA/$FOLDER. Found:"
	ls "$DATA"
	exit 1
fi
echo "The build starts, save folder: $DATA/$FOLDER"
