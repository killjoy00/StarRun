"""Compare two directories of disjoint balance_matrix --trace campaign logs."""
import argparse
import csv
import json
import statistics
from collections import Counter
from pathlib import Path

SHIPS = "vanguard kestrel bulwark wraith arcwing haven lancer".split()
BUDGETS = ("none", "p32", "max")


def load(folder, *, historical=False):
    data = {}
    for path in sorted(folder.rglob("*.log")):
        for line in path.read_text().splitlines():
            if "CAMPAIGN_TRACE {" not in line:
                continue
            r = json.loads(line.split("CAMPAIGN_TRACE ", 1)[1])
            assert (r["difficulty"], r["artifact"], r["pilot"], r["route"], r["build"],
                    r["strategy"]) == ("normal", "standard", "rookie", "adaptive", "baseline", "timed")
            key = r["ship"], r["hangar"], r["seed"]
            assert key not in data, ("duplicate", key)
            stages = r["stages"]
            status = r["final"]["status"]
            assert status in ("won", "dead") or (historical and status == "timeout"), key
            data[key] = (r["final"]["status"], [(s["status"], s["boss_seconds"]) for s in stages],
                         stages[-1]["damage_dealt"], stages[-1]["damage_taken"])
    return data


def summarize(rows):
    times = [[] for _ in range(4)]
    dealt, taken = Counter(), Counter()
    wins = 0
    for status, stages, outgoing, incoming in rows:
        wins += status == "won"
        for i, (outcome, seconds) in enumerate(stages):
            if outcome == "cleared":
                times[i].append(seconds)
        dealt.update(outgoing)
        taken.update(incoming)
    assert len(times[3]) == wins
    return [len(t) for t in times], [round(statistics.mean(t), 2) if t else "" for t in times], dealt, taken


def report(before, after, folder):
    assert before.keys() == after.keys(), "Unpaired campaigns"
    folder.mkdir(exist_ok=True, parents=True)
    cells, damage = [], []
    primary = {810000 + (i+1)*7919 for i in range(20, 40)}
    for ship in SHIPS:
        for hangar in BUDGETS:
            seeds = {k[2] for k in before if k[:2] == (ship, hangar)}
            assert primary <= seeds, (ship, hangar, "missing primary seeds")
            for group, sample in [("primary", primary), ("follow-up", seeds-primary)]:
                if not sample:
                    continue
                keys = [(ship, hangar, seed) for seed in sorted(sample)]
                base = [group, ship, hangar, len(sample)]
                old, new = [summarize([source[k] for k in keys]) for source in (before, after)]
                delta = [round(100 * (b-a)/len(sample), 2) for a, b in zip(old[0], new[0])]
                flags = " ".join(f"W{i+1}" for i, d in enumerate(delta) if abs(d) >= 10)
                limits = [sum(d[k][0] == "timeout" for k in keys) for d in (before, after)]
                assert limits[1] == 0, ("unresolved candidate", ship, hangar)
                cells.append(base + old[0] + new[0] + delta + old[1] + new[1] + [flags] + limits)
                for j, direction in [(2, "dealt"), (3, "taken")]:
                    for src in sorted(set(old[j]) | set(new[j])):
                        damage.append(base + [direction, src, round(old[j][src], 2), round(new[j][src], 2)])
    shared = ["sample", "ship", "hangar", "pairs"]
    cols = [f"{prefix}_w{i}" for prefix in ("control_clears", "candidate_clears", "delta_pp",
                                           "control_boss_mean_s", "candidate_boss_mean_s") for i in range(1, 5)]
    for filename, header, records in [
        ("campaigns", shared + cols + ["review_worlds", "control_timeouts", "candidate_timeouts"], cells),
        ("damage", shared + ["direction", "source", "control_total", "candidate_total"], damage)
    ]:
        with (folder / (filename + ".csv")).open("w", newline="") as stream:
            writer = csv.writer(stream, lineterminator="\n")
            writer.writerow(header)
            writer.writerows(records)
    print(f"{len(before)} matched pairs across {len(cells)} samples")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ["control", "candidate", "output"]:
        parser.add_argument(name, type=Path)
    args = parser.parse_args()
    report(load(args.control, historical=True), load(args.candidate), args.output)
