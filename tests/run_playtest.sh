#!/usr/bin/env bash
# Lets bots play the game from a fresh save and sums up how it went
# (tests/playtest.gd). For balancing, not for CI: 20 campaigns take a while.
#
#   tests/run_playtest.sh [Godot binary] [output file]
#
# Settings (environment): BUILDS, SKILLS, SEEDS (lists), BOT_FROM, BOT_TO,
# BOT_TRIES, BOT_DIFFICULTY, JOBS. Compare two versions with
#   python3 tests/playtest_report.py old.jsonl new.jsonl
set -u
GODOT="${1:-${GODOT:-godot}}"
OUT="$(realpath -m "${2:-/tmp/playtest.jsonl}")"
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"
MADE_INFO=0
if [ ! -f build_info.gd ]; then
	printf 'extends RefCounted\nconst SHA := "test"\nconst BUILD := 0\nconst VERSION := "test"\n' > build_info.gd
	MADE_INFO=1
fi
"$GODOT" --headless --import > /dev/null 2>&1

export GODOT TMP
one() {
	mkdir -p "$TMP/$1-$2-$3"
	XDG_DATA_HOME="$TMP/$1-$2-$3" BOT_BUILD="$1" BOT_SKILL="$2" BOT_SEED="$3" \
		"$GODOT" --headless --fixed-fps 60 --script res://tests/playtest.gd > "$TMP/$1-$2-$3.log" 2>&1
}
export -f one
for seed in ${SEEDS:-1 2}; do for skill in ${SKILLS:-0.3 0.7}; do for build in ${BUILDS:-sword fist energy mixed solo}; do
	echo "$build $skill $seed"
done; done; done | xargs -P "${JOBS:-$(nproc)}" -L 1 bash -c 'one $0 $1 $2'
[ "$MADE_INFO" = 1 ] && rm -f build_info.gd build_info.gd.uid

grep -h "SCRIPT ERROR" "$TMP"/*.log | sort | uniq -c | head
grep -h "^PLAY " "$TMP"/*.log | sed 's/^PLAY //' > "$OUT"
python3 tests/playtest_report.py "$OUT"
