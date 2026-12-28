#!/usr/bin/env python3
"""Summarise balance_matrix --trace --density logs against the difficulty targets.

Targets (Normal, full campaign):
  no Hangar   never finishes the campaign
  mid Hangar  wins 40-60% (p32: what a player owns about halfway through
              progression, 32% of the full Hangar cost)
  max Hangar  wins most runs (70%+)

Usage: difficulty_summary.py <log> [<log> ...]
Log names must end in -<hangar>-<ship>[-<chunk>].log. Logs named tech-* come
from the bot that also accepts flight tech. Both bots must meet the targets.
"""
import collections
import json
import os
import re
import sys

# "p32" is the Hangar a player owns at the midpoint of progression (about
# run 50 of 100; see tools/progression_model.py): 32% of the full cost.
TARGETS = {"none": (0.0, 0.0), "p32": (0.40, 0.60), "max": (0.70, 1.0)}


def report(paths: list) -> bool:
    wins = collections.Counter()
    runs = collections.Counter()
    per_ship = collections.defaultdict(lambda: [0, 0])
    density = collections.defaultdict(lambda: collections.defaultdict(lambda: [0.0, 0.0]))
    tuning = ""
    cores = collections.defaultdict(list)
    minutes = collections.defaultdict(list)
    # Per world: runs that entered it and runs that cleared it, per Hangar level.
    entered = collections.defaultdict(lambda: [0, 0, 0, 0])
    cleared = collections.defaultdict(lambda: [0, 0, 0, 0])
    ship_cleared = collections.defaultdict(lambda: [0, 0, 0, 0])
    difficulty = "normal"
    start = "1"
    installed = collections.defaultdict(list)
    for path in paths:
        match = re.search(r"-(none|half|max|mid|p\d+)-([a-z]+)(?:-\d+)?\.log$", path)
        if not match:
            continue
        hangar, ship = match.group(1), match.group(2)
        for line in open(path, errors="replace"):
            if line.startswith("BALANCE_MATRIX ") and '"difficulty"' in line:
                difficulty = json.loads(line.split(" ", 1)[1]).get("difficulty", difficulty)
            if line.startswith("START_WORLD "):
                start = line.split(" ", 1)[1].strip()
            if line.startswith("WORLD_TUNING "):
                tuning = line.split(" ", 1)[1].strip()
            elif line.startswith("CAMPAIGN_TRACE "):
                trace = json.loads(line.split(" ", 1)[1])
                stages = trace["stages"]
                final = trace.get("final", {})
                won = final.get("status") == "won" if "status" in final else (len(stages) == 4 and all(s["status"] == "cleared" for s in stages))
                if "cores" in final:
                    cores[hangar].append(final["cores"])
                    minutes[hangar].append(final.get("seconds", 0) / 60.0)
                for stage in stages:
                    index = int(stage.get("stage", 1)) - 1
                    if not 0 <= index < 4:
                        continue
                    entered[hangar][index] += 1
                    cleared[hangar][index] += int(stage["status"] == "cleared")
                    ship_cleared[(hangar, ship)][index] += int(stage["status"] == "cleared")
                installed[hangar].append(len(trace.get("tech", [])))
                wins[hangar] += int(won)
                runs[hangar] += 1
                per_ship[(hangar, ship)][0] += int(won)
                per_ship[(hangar, ship)][1] += 1
            elif line.startswith("DENSITY_TRACE "):
                trace = json.loads(line.split(" ", 1)[1])
                for phase, stats in trace["phases"].items():
                    world, _, part = phase.partition("/")
                    if part in ("waves", "mid", "opening"):
                        density[hangar][world][0] += stats["enemy_sum"]
                        density[hangar][world][1] += stats["samples"]
    print(f"Difficulty: {difficulty}. Start world: {start}. World tuning: {tuning or 'none (current game values)'}\n")
    print("| Hangar | Wins | Target | Per ship | Enemies on screen (W1/W2/W3/W4) |")
    print("|---|---|---|---|---|")
    ok = True
    for hangar in ["none"] + sorted((h for h in runs if h.startswith("p")), key=lambda h: int(h[1:])) + ["half", "max", "mid"]:
        if not runs[hangar]:
            continue
        rate = wins[hangar] / runs[hangar]
        low, high = TARGETS.get(hangar, (0.0, 1.0))
        hit = low <= rate <= high
        ok = ok and hit
        ships = ", ".join(f"{ship} {w}/{n}" for (h, ship), (w, n) in sorted(per_ship.items()) if h == hangar)
        worlds = " / ".join(
            f"{density[hangar][w][0] / density[hangar][w][1]:.1f}" if density[hangar][w][1] else "-"
            for w in ("W1", "W2", "W3", "W4")
        )
        target = "never" if hangar == "none" else (f"{low:.0%}-{high:.0%}" if hangar in TARGETS else "-")
        print(f"| {hangar} | {wins[hangar]}/{runs[hangar]} ({rate:.0%}) {'OK' if hit else 'MISS'} | {target} | {ships} | {worlds} |")
    print("\nWorld completion: share of all runs that cleared each world (W4 = campaign win).")
    print("Per ship: worlds cleared out of its runs, W1/W2/W3/W4.\n")
    print("| Hangar | W1 | W2 | W3 | W4 | Per ship (W1/W2/W3/W4 of runs) |")
    print("|---|---|---|---|---|---|")
    for hangar in ["none"] + sorted((h for h in runs if h.startswith("p")), key=lambda h: int(h[1:])) + ["half", "max", "mid"]:
        if not runs[hangar]:
            continue
        total = runs[hangar]
        cells = [
            f"{cleared[hangar][index]}/{total} ({cleared[hangar][index] / total:.0%})" if entered[hangar][index] else "-"
            for index in range(4)
        ]
        ships = ", ".join(
            f"{ship} {'/'.join(str(c) for c in ship_cleared[(h, ship)])} of {n}"
            for (h, ship), (_, n) in sorted(per_ship.items()) if h == hangar
        )
        print(f"| {hangar} | " + " | ".join(cells) + f" | {ships} |")
    print("\nDeaths per world: share of runs that reached a world and died in it.")
    print("Even progression means similar numbers in each world.\n")
    print("| Hangar | W1 | W2 | W3 | W4 |")
    print("|---|---|---|---|---|")
    for hangar in ["none"] + sorted((h for h in runs if h.startswith("p")), key=lambda h: int(h[1:])) + ["half", "max", "mid"]:
        if not runs[hangar]:
            continue
        cells = []
        for index in range(4):
            n_in = entered[hangar][index]
            cells.append(f"{(n_in - cleared[hangar][index]) / n_in:.0%} of {n_in}" if n_in else "-")
        print(f"| {hangar} | " + " | ".join(cells) + " |")
    if cores:
        print("\nCores paid per run (bot) and run length:\n")
        for hangar in ["none"] + sorted((h for h in runs if h.startswith("p")), key=lambda h: int(h[1:])) + ["half", "max", "mid"]:
            if cores[hangar]:
                print(f"- {hangar}: {sum(cores[hangar]) / len(cores[hangar]):.0f} Cores, {sum(minutes[hangar]) / len(minutes[hangar]):.1f} min")
    if any(sum(counts) for counts in installed.values()):
        print("\nFlight tech installed per run: " + ", ".join(f"{h} {sum(c) / len(c):.1f}" for h, c in installed.items()))
    return ok


def main() -> int:
    paths = sys.argv[1:]
    tech = [path for path in paths if os.path.basename(path).startswith("tech-")]
    regular = [path for path in paths if path not in tech]
    ok = True
    for title, group in (("Regular picks only", regular), ("With flight tech", tech)):
        if group:
            print(f"## {title}\n")
            ok = report(group) and ok
            print()
    print("All targets met." if ok else "Targets missed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
