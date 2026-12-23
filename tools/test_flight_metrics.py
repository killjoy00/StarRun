import unittest

from flight_metrics import FLAGS, aggregate


def report(**overrides):
    return {**dict.fromkeys(FLAGS, False), "schema": 1, "platform": "iOS",
            "cohort_day": 20000, "observed_day": 20008, "sessions": 3,
            "session_seconds": 10, "foreground_seconds": 300, **overrides}


class PlaytestSummary(unittest.TestCase):
    def test_exact_days_and_incomplete_followup(self):
        rows = [report(ReturnedD1=True), report(ReturnedD7=True),
                report(observed_day=20001, ReturnedD1=True, FirstFlightSkipped=True),
                report(observed_day=20007, FirstFlightCompleted=True)]
        summary, = aggregate(rows)
        self.assertEqual(summary["ReturnedD1"], dict(returned=1, followed=3, unknown=1))
        self.assertEqual(summary["ReturnedD7"], dict(returned=1, followed=2, unknown=2))
        self.assertEqual(summary["milestones"]["FirstFlightSkipped"], 1)
        self.assertEqual(summary["milestones"]["FirstFlightCompleted"], 1)

    def test_grouping_and_weighted_duration(self):
        rows = [report(), report(sessions=1, foreground_seconds=20),
                report(platform="Android"), report(cohort_day=20001)]
        self.assertEqual(len(aggregate(rows)), 3)
        self.assertEqual(aggregate(rows[:2])[0]["mean_session_seconds"], 80)

    def test_reject_malformed(self):
        for row in [report(extra="unexpected"), report(FirstBossDefeated=True),
                    report(sessions=True), report(ReturnedD7=True, observed_day=20001)]:
            with self.assertRaises(ValueError):
                aggregate([row])


if __name__ == "__main__":
    unittest.main()
