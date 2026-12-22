#!/usr/bin/env bash
# Runs the smoke test (tests/smoke.gd) and fails if it fails or if Godot
# prints any error while it runs.
#
#   tests/run_smoke.sh [path to the Godot binary] [number of parallel parts]
#
# Every part gets its own throwaway save folder, so a real save is never
# touched.
set -u
GODOT="${1:-${GODOT:-godot}}"
PARTS="${2:-$(nproc)}"
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"

# The build writes build_info.gd (see the workflows); a local run has none.
MADE_INFO=0
if [ ! -f build_info.gd ]; then
	printf 'extends RefCounted\nconst SHA := "test"\nconst BUILD := 0\nconst VERSION := "test"\n' > build_info.gd
	MADE_INFO=1
fi
# Always: a new class_name is only known after an import.
"$GODOT" --headless --import > /dev/null 2>&1

for i in $(seq 1 "$PARTS"); do
	mkdir -p "$TMP/data$i"
	XDG_DATA_HOME="$TMP/data$i" SMOKE_SHARD="$i/$PARTS" \
		"$GODOT" --headless --fixed-fps 60 --script res://tests/smoke.gd > "$TMP/part$i.log" 2>&1 &
done
wait
[ "$MADE_INFO" = 1 ] && rm -f build_info.gd build_info.gd.uid

FAILED=0
for i in $(seq 1 "$PARTS"); do
	LOG="$TMP/part$i.log"
	grep -E "^SMOKE" "$LOG"
	# (Quitting from a script leaves the test itself loaded: not an error of the game.)
	if grep -vE "still in use at exit" "$LOG" | grep -qE "SCRIPT ERROR|^ERROR|SMOKE FAIL"; then
		echo "Smoke test part $i: errors found (full log: $LOG)"
		grep -vE "still in use at exit" "$LOG" | grep -E -A5 "SCRIPT ERROR|^ERROR" | head -60
		FAILED=1
	elif ! grep -q "^SMOKE: .* 0 failed" "$LOG"; then
		echo "Smoke test part $i: did not finish (full log: $LOG)"
		tail -20 "$LOG"
		FAILED=1
	fi
done
[ "$FAILED" = 0 ] && echo "Smoke test passed." 
exit "$FAILED"
