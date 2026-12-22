# First-session playtest measurements

Settings → Flight stats shows progress on this installation. Copy report puts a fixed JSON summary on the clipboard only when selected. There is no analytics SDK, network submission, persistent identifier or account linkage. Existing installs start on their first observed session with this version. A reinstall or deleted ledger starts a new observation. The game save and the statistics file are independent.

## Reviewing a playtest

Save one latest voluntary report per installation as a JSON file outside the repository. Run the following command with Python 3.

```sh
python3 tools/flight_metrics.py /path/to/flight-reports/*.json
```

The script groups counts by platform and first UTC day. Repeated paths count once. Two files from one device cannot be distinguished automatically. Use the same testers for follow-up after day eight. The tool reports returns among testers followed beyond each target day, with earlier reports marked unknown. Testers who send a report are self-selected. Do not use this sample to estimate store-wide retention. The current foreground session is included in the mean and may still be in progress.

## Shared definitions with Roblox

- FirstFlightSkipped records a saved skip. FirstFlightCompleted records a saved successful finish or scripted ejection. A player can skip then complete a replay. Never add these two counts to infer unique players.
- FirstAbilityActivated requires a successful activation including guided Aegis. Rejected inputs do not count.
- FirstBossReached and FirstBossDefeated measure the actual world one boss. Training, later-world starts, Archive and Endless are excluded.
- FirstPermanentUpgrade requires a persisted Hangar rank purchase, including the first plating. Temporary cards and refunded failures do not count.
- FirstRunStarted and SecondRunStarted count newly saved non-training launches including Daily. Restores are excluded.
- ReturnedD1 and ReturnedD7 require a new session exactly one or seven UTC calendar days after the first observed session. A session spanning midnight alone does not qualify.

Mobile sessions measure foreground intervals, including menus and in-game pauses. Roblox measures connected time from profile readiness. Mobile uses the device clock for UTC dates and monotonic time for duration. An interrupted process can lose time since the last checkpoint. The file is saved at session boundaries, every 30 seconds and shortly after a milestone. Save failures are retried independently of progression.
