#!/usr/bin/env python3
"""Sums up the output of tests/run_playtest.sh, one row per stage.

    python3 tests/playtest_report.py run.jsonl [other.jsonl ...]
"""
import json
import sys
from collections import Counter, defaultdict
from statistics import mean, median


def table(rows, title):
    print(f"\n{title}")
    print("stage runs tries  1st% level  time  boss held  taken%  early/boss deaths  killers")
    stages = defaultdict(list)
    for r in rows:
        stages[r["stage"]].append(r)
    for stage in sorted(stages):
        rs = stages[stage]
        plays = [r for r in rs if r["end"] != "wall"]
        runs = len({(r["build"], r["skill"], r["seed"]) for r in plays})
        wins = [r for r in plays if r["end"] == "win"]
        dead = [r for r in plays if r["end"] == "dead"]
        first = sum(r["try"] == 1 for r in wins)
        in_boss = sum(r["bars"] > 0 for r in dead)
        killers = Counter(r["killer"] for r in dead).most_common(3)
        walls = sum(r["end"] == "wall" for r in rs)
        stuck = sum(r["end"] == "stuck" for r in plays)
        print(f"{stage:5} {runs:4} {len(plays) / runs:5.1f} {100 * first / runs:4.0f}% "
              f"{mean(r['level_in'] for r in plays if r['try'] == 1):5.0f} "
              f"{median([r['time'] for r in wins] or [0]):5.0f} {median([r['boss_time'] for r in wins] or [0]):5.0f} "
              f"{100 * mean([r['held'] for r in wins] or [0]):3.0f}% {100 * mean([r['taken'] / r['max_hp'] for r in wins] or [0]):6.0f}%  "
              f"{len(dead) - in_boss:5}/{in_boss:<5}        "
              + " ".join(f"{k}:{n}" for k, n in killers)
              + (f"  WALL x{walls}" if walls else "") + (f"  STUCK x{stuck}" if stuck else ""))


def builds(rows):
    print("\nbuild  skill  last stage  deaths  hours  level at the end")
    groups = defaultdict(list)
    for r in rows:
        if r["end"] != "wall":
            groups[r["build"], r["skill"], r["seed"]].append(r)
    for (build, skill, seed), rs in sorted(groups.items()):
        deaths = sum(r["end"] == "dead" for r in rs)
        print(f"{build:6} {skill:5}  {max(r['stage'] for r in rs):10}  {deaths:6}  "
              f"{sum(r['time'] for r in rs) / 3600:5.1f}  {rs[-1]['level']:5}  {rs[-1]['prof']}")


for path in sys.argv[1:]:
    with open(path) as f:
        data = [json.loads(line) for line in f if line.strip()]
    table(data, path)
    for skill in sorted({r["skill"] for r in data}):
        table([r for r in data if r["skill"] == skill], f"skill {skill}")
    builds(data)
