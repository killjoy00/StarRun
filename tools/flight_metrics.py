"""Aggregate one voluntary Settings > Flight stats JSON export per installation."""
import argparse
import datetime
import json
from collections import defaultdict
from pathlib import Path

MILESTONES = (
    "FirstFlightSkipped", "FirstFlightCompleted", "FirstAbilityActivated",
    "FirstBossReached", "FirstBossDefeated", "FirstPermanentUpgrade",
    "FirstRunStarted", "SecondRunStarted",
)
RETURNS = {"ReturnedD1": 1, "ReturnedD7": 7}
NUMBERS = {"schema", "cohort_day", "observed_day", "session_seconds", "sessions", "foreground_seconds"}
FLAGS = set(MILESTONES) | set(RETURNS)


def validate(row):
    if not isinstance(row, dict) or set(row) != NUMBERS | FLAGS | {"platform"}:
        raise ValueError("unexpected report fields")
    if any(type(row[k]) is not bool for k in FLAGS):
        raise ValueError("expected boolean milestones")
    if any(type(row[k]) is not int or not 0 <= row[k] < 10**14 for k in NUMBERS):
        raise ValueError("invalid count or time")
    if row["schema"] != 1 or not 0 < row["cohort_day"] <= row["observed_day"] < 100000:
        raise ValueError("invalid version or UTC days")
    if row["platform"] not in ("Android", "iOS", "Windows", "Linux", "macOS", "Web", "BSD"):
        raise ValueError("unknown platform")
    if not row["sessions"] or row["foreground_seconds"] < row["session_seconds"]:
        raise ValueError("invalid session totals")
    if row["SecondRunStarted"] and not row["FirstRunStarted"]:
        raise ValueError("second run without a first run")
    if row["FirstBossDefeated"] and not row["FirstBossReached"]:
        raise ValueError("boss defeat without arrival")
    for name, age in RETURNS.items():
        if row[name] and row["observed_day"] - row["cohort_day"] < age:
            raise ValueError("return reported too early")


def aggregate(rows):
    groups = defaultdict(list)
    for row in rows:
        validate(row)
        groups[row["platform"], row["cohort_day"]].append(row)
    result = []
    for (platform, day), sample in sorted(groups.items()):
        sessions = sum(r["sessions"] for r in sample)
        cohort = datetime.date(1970, 1, 1) + datetime.timedelta(days=day)
        summary = dict(platform=platform, cohort_utc=cohort.isoformat(), reports=len(sample),
                       sessions=sessions, mean_session_seconds=round(
                           sum(r["foreground_seconds"] for r in sample) / sessions, 1),
                       milestones={k: sum(r[k] for r in sample) for k in MILESTONES})
        for name, age in RETURNS.items():
            # Compare only testers observed AFTER the entire target day.
            # Same-day reporting could selectively include positive outcomes.
            followed = [r for r in sample if r["observed_day"] > day + age]
            summary[name] = dict(returned=sum(r[name] for r in followed),
                                 followed=len(followed), unknown=len(sample) - len(followed))
        result.append(summary)
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reports", type=Path, nargs="+")
    args = parser.parse_args()
    try:
        files = {p.resolve() for p in args.reports}
        print(json.dumps(aggregate(json.loads(p.read_text(encoding="utf-8")) for p in files), indent=2))
    except (OSError, ValueError) as error:
        parser.error(str(error))
