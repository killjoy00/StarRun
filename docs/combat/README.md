# Combat upgrade acceptance record

Mobile baseline [85d3ebb](https://github.com/killjoy00/StarRun/commit/85d3ebbd2980703576a9af33093dc8fb8a234c6e) → [PR 109](https://github.com/killjoy00/StarRun/pull/109). Godot 4.6.3. All observations come from scripted inputs, simulation, rendered pixels and CI. No hardware or human performance claims.

## Roblox review

Read-only comparison through [f333ebe](https://github.com/killjoy00/robloxdev/tree/f333ebe36241fa43e92fb31ea9587f281397289b/games/star-run), including the original branches and later mainline changes.

| Roblox PR | Mobile starting point | Adaptation | Left out or retained |
|---|---|---|---|
| [54](https://github.com/killjoy00/robloxdev/pull/54) merged | Local profiles, quieter visuals, boss ceremonies | Per-hull paints, engine trails and victory flourishes with stable receipts. Reduce one detail step after 2 sustained seconds slower than 33 FPS and recover one after 6 seconds faster than 48 FPS. | No paid cosmetics or walkable lobby. Keep the ceremony clock. |
| [72](https://github.com/killjoy00/robloxdev/pull/72) merged | Four individually rechargeable slots, automatic movement | Solo timing opportunities, three seconds of +15% damage to boss targets, module alternatives and explicit cast cues | No required roles, parties or shared resource. |
| [162](https://github.com/killjoy00/robloxdev/pull/162) merged | First Flight, one-time Aegis lesson, Archive speed control | Project path at impact, distinguish block, hit, interruption and safe pass. Mark only ready responses. | Keep scripted ejection, manual drafting and optional catch-up. No analytics. |
| [163](https://github.com/killjoy00/robloxdev/pull/163) merged | Existing four-world difficulty settings and Hangar targets | Compare matched seeds, identical strategy, per-world pressure and boss times | Keep mobile difficulty choices and progression. Career tuning belongs in issue 108. |
| [164](https://github.com/killjoy00/robloxdev/pull/164) merged | Illustrated sprites and theme art | Hull-specific external contours, enemy details, parallax, environmental light, bounded return lightning | Preserve 2D transforms, collision radii and automatic flight. |
| [165](https://github.com/killjoy00/robloxdev/pull/165) merged | Per-rank weapon stats, existing fusion art | Tier geometry, accelerating exhaust, damage and debris, shield feedback, Wraith locks | Keep missile nose on its simulation position. Acceleration is visual to preserve interception timing. |
| [166](https://github.com/killjoy00/robloxdev/pull/166) closed unmerged | Persistent Launch button | Verify access and show the saved hull and pilot on Resume | No duplicate start prompt. |
| [167](https://github.com/killjoy00/robloxdev/pull/167) merged | Fixed portrait field, four ability positions | Edge scenery, short header, compact controls, empty positions hidden, simpler labels, distinctive environments | Retain existing formation spacing. Roblox's 3D separation solver would move emitters and collision geometry. |
| [168](https://github.com/killjoy00/robloxdev/pull/168) merged | Vector upgrade icons, Fly again, atomic local storage | Successful saves reset periodic work. Delay automatic writes during threatening beams and Archive prompts. | Explicit saves remain immediate. No server save queue or remote dependency. |

Weekly challenges, career tuning, extended mastery and gauntlet remain in [108](https://github.com/killjoy00/StarRun/issues/108).

## Render evidence

The Combat acceptance workflow uploads `combat-acceptance` with raw PNG pairs, masks, boss scenes and test logs. It checks out the original source separately and runs the identical flight capture script at seed 450. Logical pixels equal viewport pixels. The edge scenery contributes zero to the following areas.

| At 390 × 844, insets 14 / 14 | Original | Upgraded |
|---|---:|---:|
| Origin | 29.344, 113 | 12.188, 92 |
| Field width × height | 331.3125 × 589 | 365.625 × 650 |
| Area in square points | 195,143.06 | 237,656.25 |
| Field fraction | 59.285% | 72.201% |
| Points per world unit | 0.61354 | 0.67708 |
| Hull texture width, world units | 80 | 92 |
| Hull texture width, points | 49.08 | 62.29 |

The entire 540 × 960 field is present. Primary controls stay outside it during ordinary flight. Excluding even the four-world-unit XP strip leaves 71.90%. The temporary signal button and boss panel are tested separately. The camera transform projects future flight into the same field. Both coral boundaries were detected at the projected ±33 units in all five environments.

| Render sample | Original → upgraded |
|---|---|
| Pixels above 0.65 value in an 80-point square centered on each hull | Vanguard 206 → 266, Kestrel 397 → 610, Bulwark 511 → 769, Wraith 682 → 1,034, Arcwing 661 → 1,033, Haven 801 → 1,224, Lancer 252 → 490 |
| Mean brightness of a fixed central sample, worlds 1–4 and Archive | .042 → .050, .205 → .187, .165 → .151, .092 → .093, .114 → .103 |

Each weapon comparison uses one round or one discharge against an empty frame with identical clock and camera. Counts are changed pixels in the weapon region, excluding numbers. Larger masks measure shape growth independently of tint.

| Weapon | Full 1 / 5 / 10 | Reduced 1 / 5 / 10 | Geometry |
|---|---:|---:|---|
| Pulse | 200 / 390 / 616 | 114 / 278 / 400 | Core, twin rails, moving ring |
| Seeker | 316 / 540 / 814 | 142 / 310 / 490 | Fins, side boosters, swept tips |
| Arc | 1,116 / 1,945 / 2,224 | 1,111 / 1,869 / 2,168 | Bolt, forks, secondary branches |
| Lance | 3,040 / 3,648 / 4,424 | 912 / 2,432 / 3,104 | Charged core, rails, moving crossbars |

The immediate-mode decoration budget per frame is 180 impact particles, 36 fragments, 64 shot trails and 3 local flashes. Medium uses half with one flash. Low and reduced use 36 particles and zero of the other three. Telegraphs and live projectile cores are independent of that budget. The density fixture overlaps 100 Seekers and 100 explosions with a live lane and chaff. The endurance fixture steps a high-health Regent for 3,600 ticks per mode, adds 18 explosions each second and compares complete snapshots including RNG.

## Tactical checks

The [red test](https://github.com/killjoy00/StarRun/commit/fc46ee84f15251e8da99c6d5c7f85d59645b91a5) exercised the original attack cycle. Projected x 135.963 fell between 67.963 and 203.963 on Normal, Hard and Insane. The new lead lane is 135.963 and the secondary is 253.963. Each pylon owns its lane. A surviving flank stays safe until the next attack. A lone pylon or exposed core retargets on the next cycle.

| Selected speed | Old nominal 1.8-second warning | Scripted time from rendered cue to impact |
|---|---:|---:|
| 0.5× | 3.60 s | 3.60 s |
| 1× | 1.80 s | 1.80 s |
| 2× | 0.90 s | 1.80 s |
| 3× | 0.60 s | 1.80 s |

These are 60 Hz frame counts with a 200 ms entry backlog, not measured human reaction times. The controller retains the selected rate, drops fast-forward debt on entry and returns after the last threat. Safe lanes alone never slow flight.

| Boss | Tested response | Additional outcome |
|---|---|---|
| Harvester | EMP or block on impact | Interrupt overload or prevent damage |
| Storm Carrier | Barrage or destroy a launch bay | Clear shield suppression |
| Crucible Engine | Repair or destroy a vent | Clear heat and cool for 2.5 seconds |
| Void Regent | Chrono or defensive block | Clear gravity |

Each also tests Nova, a missed cast, an unavailable cooldown, recovery and stable payouts. Enhanced counters affect ordinary v4 campaigns only. The scripted intro, Daily rules and Archive precision system remain separate. New signature state travels with a suspended campaign and resets between worlds. Legacy versions retain their prior simulation rules.

## Acceptance index

Numbers refer to the four sets of completion criteria. Test names refer to scripts under `tests/` unless otherwise indicated.

| Criterion | Automated evidence |
|---|---|
| 1.1 | `flight_frames.gd` asserts field area ≥70% at 390 × 844 with 14-point insets. |
| 1.2 | `controls()` excludes ordinary controls by rectangle intersection. The table excludes scenery and separately deducts the XP strip. |
| 1.3 | `flight_frames.gd` aspect and transform checks, dimensions above. |
| 1.4 | All six requested canvases at top/bottom 14/14 and 59/34 in `flight_frames.gd`. |
| 1.5 | `controls()`, `check_page()`, `layout_fuzz.gd`, `ui_smoke.gd` and `touch_and_safe_area.gd` check fit, reachability, scrolling and collisions. |
| 1.6 | Active control and page button bounds ≥44 points on each axis. |
| 1.7 | Slot counts 1–4, anchor stability, cooldown, Shieldstorm, pause, tutorial, signal, merchant, boss, menu, saved portrait, launch, resume and styles in `flight_frames.gd`. |
| 1.8 | `base/` and `current/` artifacts each contain seven hulls and five world captures. |
| 1.9 | `render()` checks corners and projected coordinates. `compare_flight.gd` checks on-screen boundaries and brightness. `regent_resolution.gd` resolves collisions. |
| 1.10 | `arsenal_frames.gd` slow and fast sequences, same inputs and complete snapshots with RNG in four modes. |
| 2.1 | `weapons()` renders fixed-position ranks 1, 5 and 10 for all four guns. |
| 2.2 | Full and reduced mask series above. |
| 2.3 | `mask()` subtracts the empty scene at equal shot counts, requiring strictly increasing geometry. |
| 2.4 | `choose_card()` from rank 4 must land above 5 and select tier 2. |
| 2.5 | `weapons()` iterates eight evolutions, eight mutations and twelve fusions. Marks change pixels and real fusion casts emit mapped effects. See also `fusion_visuals.gd`. |
| 2.6 | `bosses()` captures intact, damaged, critical and destroyed scenes for every boss. |
| 2.7 | Real module kills reduce live counts before the damage frames. |
| 2.8 | All 48 boss frames cover full, low and reduced modes. |
| 2.9 | `saturation()` compares identical projectile core, boundary and countdown regions under heavy decoration, plus `visual_readability.gd`. |
| 2.10 | `playfield.gd` CAPS and exact saturation counts for full, reduced and low detail. |
| 2.11 | `stress()` checks 60 seconds per mode, live event bound and expiry. |
| 2.12 | `flight_frames.gd` checks zero shake with reduced effects. `saturation()` requires zero flashes. |
| 2.13 | `stress()` compares complete states and RNG to full effects, including disabled mode. |
| 2.14 | `bosses()` checks queued transition, unmodified snapshot, restoration and payout. `meta_progress.gd` checks settlement receipts. |
| 3.1 | Seven distinct signatures in `simulation.gd`, exercised by `ship_signatures.gd`. |
| 3.2 | Per-hull trigger, cap or cadence, upgrade input and signature event checks plus `arsenal_art.gd` SIGNS. |
| 3.3 | The same ability fixtures run across all seven hulls and require hull-exclusive outcomes. |
| 3.4 | Swarm, single target, death, checkpoint and module tests span `ship_signatures.gd`, `regent_resolution.gd`, `arsenal_frames.gd` and natural campaigns. |
| 3.5 | Four unique locks before and after emitter and ordnance loss. `run.gd` retains the legacy single-tube assertion. |
| 3.6 | Rank 10 Arc checks both evolutions crossed with both mutations and one bounded non-Arc return. |
| 3.7 | `tools/matched_flights.py` requires offsets 20–39 for all 21 ship/budget cells. |
| 3.8 | 420 distinct primary pairs. Follow-up samples are separated in the CSV files. |
| 3.9 | `campaigns.csv` records world clears, campaign wins (W4) and mean seconds per defeated boss. `damage.csv` records dealt and taken totals by source. |
| 3.10 | Parser checks Normal, Standard artifact, Rookie, adaptive routing, baseline drafts, timed casts, unique seeds and identical pair keys. |
| 3.11 | `review_worlds` flags shifts ≥10 percentage points in either direction, with independent follow-up results and analysis below. |
| 3.12 | Repository Difficulty experiment, unchanged config and targets. |
| 3.13 | `tactical_windows.gd` collection fixture earns, equips, removes, re-equips and reloads each style. |
| 3.14 | Duplicate receipts, legacy purchases and unlocks in `collection()`. `liveries()` compares images and simulates identical inputs for each hull. |
| 3.15 | `catalog.gd` descriptions feed Loadout and Codex. `ui_smoke.gd` and `flight_frames.gd` navigate the UI. |
| 4.1 | Red test commit linked above precedes the v4 implementation. |
| 4.2 | `regent_resolution.gd` drives the actual attack index with two, one and zero pylons. |
| 4.3 | Both orders, destruction during charge, restored projectiles and EMP interruption. |
| 4.4 | Left, center and right course samples on Normal, Hard and Insane. |
| 4.5 | `resolve()` measures hull plus shield loss, Aegis prevention and source cancellation. |
| 4.6 | `threatens()`, `counter_ready()`, `tactical_windows.gd` and `warning_window_audit.gd` distinguish actual danger, safe passes and unavailable responses. |
| 4.7 | `REAL_WINDOW` logs four speeds for each campaign boss, sniper and Void Lancer. |
| 4.8 | Render fence before timing, ≥48 frames at 60 Hz, uncapped comparison and all-difficulty audit. |
| 4.9 | Overlapping offset impacts, remaining safe flank, interruption, pause, restore and speed selection in `tactical_windows.gd`. |
| 4.10 | Effective rate ≤ selected speed including 0.5×. |
| 4.11 | `intro_scripted` exclusion and `first_flight.gd` scripted encounter branches. |
| 4.12 | `counters()` exercises five scenarios for each of four bosses. |
| 4.13 | Payout and recovery assertions, phase and campaign checks, independent checkpoint branches. |
| 4.14 | `first_flight.gd`, `meta_progress.gd`, Archive frozen gates and natural Archive runs. |

Additional guards include `run.gd` for replay, persistence and Daily fairness, `expedition_endless.gd` for Endless, and the platform build and reliability checks. These checks do not establish performance on physical devices.

## Build interactions and style rewards

| Hull | Trigger and limit | Cue | Earnable style |
|---|---|---|---|
| Vanguard | Prevent positive damage within 48 ticks of Aegis to arm the next Pulse or Seeker volley once. The multiplier starts at 1.5 plus 0.05 per Aegis rank. | Riposte | Polar ice paint |
| Kestrel | Every sixth Pulse or Seeker volley during Overdrive bursts for 1.30 plus 0.03 per Overdrive rank. A new activation resets the streak. | Burst | Comet tail trail |
| Bulwark | One homing retaliation from Deflector. Damage is twice absorbed damage, capped at 45 plus 5 per Deflector rank. | Return fire | Burnished bronze paint |
| Wraith | One extra Seeker per volley. Reserve emitters, then dangerous ordnance, then distinct live ships. Reacquire free targets first. | Split lock | Ember wake trail |
| Arcwing | Fold unused jumps into one return on a surviving target, 20% per spare jump up to 60% of a base bolt. A separate damage source prevents recursive Arc triggers. | Arc return | Aurora crown victory |
| Haven | Two to four drones coordinate to stop one small shot within 145 units every 4 to 2 seconds. | Intercept | Jade bloom victory |
| Lancer | Prism must actually turn projectiles. One piercing lance scales with Lance rank and at most five reflections. | Reversal | Sun dog trail |

Wraith already reloads in 0.62 seconds (0.56 with Hunter), versus 0.70 (0.62 with Hunter) on other hulls. The old 1.35 per missile would double starting damage with the extra tube. Instead, the volley shares 1.55 times the original unmodified tube budget, about 14.8% more total damage than the previous Wraith before hit and targeting effects. Keeping the faster cadence preserves Hunter's advantage and limits stacked scaling.

Styles unlock at settlement after clearing World 1 on a regular run from the beginning. Loadout → Style previews all seven, including locked ones. Award records carry a stable key, schema version, hull and run receipt. Unlocking or toggling a style never changes the simulation loadout.

## Research protocol

Use Godot 4.6.3 and the repository's `tests/balance_matrix.gd` with `--difficulty=normal --strategy=timed --trace --density`, specifying the ship, Hangar, seed offset and count. Each primary cell combines offsets 20 and 30 with 10 attempts each. Follow-ups use 40 and 50. The seed formula is 810000 + (offset + index + 1) × 7919. The routing and draft policies match. Changed combat can change the offers, choices and later RNG draws.

| Study | Scope |
|---|---|
| [Unmodified simulation](https://github.com/killjoy00/StarRun/actions/runs/51196204844) | All 420 primary controls. A duplicate control launch was excluded. |
| [Initial candidate](https://github.com/killjoy00/StarRun/actions/runs/51197069550) | Retain Vanguard, Bulwark, Haven and Lancer. |
| [Wraith rerun](https://github.com/killjoy00/StarRun/actions/runs/51200619537) | Replace Wraith after lock reacquisition changed. Repeat all six destination cells and three Archive loadouts. |
| [Follow-up and Kestrel comparison](https://github.com/killjoy00/StarRun/actions/runs/51243781839) | New controls and unchanged hulls. At p32, eight-seed burst comparisons gave 6, 5 and 7 wins at base multipliers 1.20, 1.30 and 1.40. These probes are excluded from the matched ledger. |
| [Final Arcwing and Kestrel](https://github.com/killjoy00/StarRun/actions/runs/51245266374) | Replace both hulls at all three budgets, including follow-ups. Repeat 12 route cells, four applicable Archive checkpoint cells and six natural loadouts. |
| [Full checkpoint study](https://github.com/killjoy00/StarRun/actions/runs/51197069561) | 42 destination and 16 Archive cohorts with eight seeds each, plus report. Use the later affected-cell reruns above. |
| [Cross-ship Archive study](https://github.com/killjoy00/StarRun/actions/runs/51197513206) | Four real starts at each of 21 hull/difficulty combinations. Use the later affected-cell reruns above. A fixture is distinct from a naturally qualified flight. |

To regenerate the tables, place nonoverlapping control and selected candidate campaign logs in two directories. Run `python3 tools/matched_flights.py CONTROL CANDIDATE OUTPUT`. Each damage row sums the final cumulative counters across that sample. Never sum cumulative snapshots across worlds. A blank boss time means no clear in that sample.

## Matched outcomes and review

[World clears and mean boss times](campaigns.csv) · [Damage by source](damage.csv). Primary observations use 20 matched starts per cell and 140 per budget. The separate 16-cell follow-up adds 320 pairs, for 740 pairs in the tables. The aggregate below always uses the original equally weighted 420 pairs.

| Hangar | World 1 | World 2 | World 3 | Campaign win |
|---|---:|---:|---:|---:|
| Empty | 83 → 93 | 1 → 1 | 0 → 0 | 0 → 0 (0%) |
| p32 | 140 → 140 | 119 → 122 | 91 → 94 | 72 → 77 (55.0%) |
| Maximum | 140 → 140 | 139 → 140 | 129 → 130 | 111 → 115 (82.1%) |

| Ship | Empty wins | p32 wins | Maximum wins |
|---|---:|---:|---:|
| Vanguard | 0 → 0 | 12 → 12 | 15 → 19 |
| Kestrel | 0 → 0 | 13 → 13 | 19 → 19 |
| Bulwark | 0 → 0 | 8 → 10 | 15 → 16 |
| Wraith | 0 → 0 | 8 → 11 | 17 → 14 |
| Arcwing | 0 → 0 | 8 → 9 | 15 → 15 |
| Haven | 0 → 0 | 9 → 9 | 11 → 13 |
| Lancer | 0 → 0 | 14 → 13 | 19 → 19 |

### Changes of at least ten percentage points

At 20 starts a two-flight difference is ten points. The following pooled counts use 40 pairs for each expanded cell. These are deterministic bot results. They cannot establish human win rates or prove that an individual mechanic caused a change.

- **Vanguard.** Mid-budget World 2 changed from −2 to +1 net across 40. At maximum, the gain persists at 29 → 36 campaign wins. Riposte consumes one volley, so multiple pellets do not stack additional charges.
- **Kestrel.** Empty World 1 moved from 19 → 22. The first high bonus produced 18/20 p32 wins. Tuning the sixth volley restored the primary 13/20. Pooled mid-budget World 3 moved from 30 → 34 and wins from 26 → 30. Maximum wins were 39 → 36, with four newly lost runs all ending before a boss.
- **Bulwark.** The initial three-flight empty deficit reversed in the follow-up, yielding 37 → 37 World 1 clears. Two original control attempts (1158436 and 1237626) hit the 540-second Harvester limit. They count as uncleared, are identified separately from deaths and remain in the denominator. No upgraded attempt timed out. Pooled p32 clears were 26 → 27, 24 → 23 and 17 → 17 in Worlds 2–4. Maximum World 3 rose 36 → 40 and campaign wins moved 33 → 31.
- **Wraith.** Empty World 1 increased 12 → 32. Split targeting improves swarm coverage without empty campaign wins. Mid-budget World 2 moved 36 → 39 and campaign wins 20 → 21. The primary maximum deficits of four World 3 clears and three wins narrowed to three clears and one win over 40. All eight newly lost paired wins ended in waves before boss arrival, with seven compensating wins. The follow-up did not reproduce the original campaign decline.
- **Arcwing.** The original return setting failed the existing required Archive route on seed 825838 before reaching World 4. The 20% / 60% revision cleared all four worlds and won both Archive branches without changing the test. Maximum wins were unchanged in the first 20 but fell 35 → 31 across 40. Six newly lost paired wins ended during waves, five in World 4 and one in World 3. Two earlier losses turned into wins. Treat this as a balance uncertainty. See the PR for the additional independent sample.
- **Haven.** Maximum World 3 moved from 33 → 35 and wins from 24 → 27. Interception is restricted to small shots, with a drone-count cooldown.
- **Lancer.** The two-flight empty World 1 increase reversed in the next 20. The pooled result was 22 → 21, with no empty campaign wins.

The selected natural Archive cohorts produced 62 qualifying gates in 84 starts. All 62 won under both tested policies, with 84 successful phase/restore fixtures, zero faults and zero timeouts. The other 22 starts did not reach the gate. The separate frozen-gate smoke suite tests known checkpoints independently of qualification.

## Integration

No analytics, release request, signing, store, monetization or purchase path changes are part of this upgrade. The separate [flight metrics PR](https://github.com/killjoy00/StarRun/pull/107) at f32c9c1 merged cleanly into a temporary combined tree with 795 UI checks, three reporting tests and First Flight passing. Its changes remain independent. See [PR 109](https://github.com/killjoy00/StarRun/pull/109) for final CI records and merge status.
