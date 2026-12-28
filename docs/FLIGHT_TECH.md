# Flight tech

On a new campaign flight, look for the first flight-tech option on the third eligible draft. The next one arrives three to six eligible drafts later. Pilots with less than 7% of a full Hangar see no draft or elite offers in World 1, where they still need guns and defenses. Their first World 2 draft includes one. Pick it for that level or take a normal card. Rerolls and removals leave the featured choice alone. Auto-rank pauses for these hands. A flight holds up to eight pieces. The tutorial, Daily, Weekly, Gauntlet and Drone Armada use their own rules. Suspended flights retain their existing offers.

## Discovery

- The first eligible elite leader kill each world brings the next offer forward to the next eligible level-up. The choice is marked Elite Salvage. A warp clears unclaimed salvage.
- A trader can offer tech as the visit’s one deal. No Cores, hull or shield are charged for the tech. The usual trades still have their own terms.
- An intermission can add a blueprint alongside the three prototype choices. Choose the blueprint, one prototype, or the existing skip payout. Each consumes the entire choice.
- The offer draw has its own seed, excludes owned parts and the last three offers, and favors compatible gear two times in three when possible. The Mutation Lab retains one mutation per run. The Hangar and permanent prices are unchanged.

## Combat

Blackout jams for two seconds, then recharges for six seconds from the jam. Kills during the recharge do not count, so enemy guns are back online for most of a fight.

Afterimage copies the actual Pulse and Seeker volleys and echoes Arc and Lance on their firing cycles at reduced strength. Only the primary fire pass can be copied. Reverse Engineering preserves the fallen leader’s pattern, including guard screens, bomber pairs, mines, carrier sorties and lance beams.

Boarding Party captures up to two eligible fighters, with up to three more via Hijacker. A capture awards the target’s XP once and does not count as a kill. Captured fire feeds Drone Uplink. Carrier Link permits twelve temporary allies. Rapid Assembly replaces expired independent wings and lost captures. A replacement can leave a mine but never replace itself. Recycling Plant with Rapid Assembly allows fourteen mines.

A Foundry can bank 36 missiles, or 96 with Broadside. Clearing at least twelve projectiles together triples production with Broadside. Salvos fire up to twelve at a time. Interception, missile kills and shield overflow can feed other effects. The simulation resolves one generation of secondary bursts per tick, with at most 32 queued positions. Generated missiles and temporary ships expire at warp. Build and debrief report activations and direct damage where attributable. The weapon totals already include that damage.

## Combinations to discover

These are examples of event interactions. None is a required recipe or an extra set bonus.

| Equipment | What the player can do |
| --- | --- |
| Boarding Party + Carrier Link | Turn each successful boarding into a captured ship and two fighters. |
| Blackout + Dead Signal | Trigger blasts from gun hits during jamming windows. |
| Repair Relay + Resonance | Fire piercing beams with excess healing. |
| Broadside + Missile Foundry | Clear a dense barrage to bank a large return volley. |
| Flak + Missile Foundry + Hydra Warheads | Save Flak for a barrage and turn it into splitting missiles. |
| Guard Drones + Dynamo + Overcharged Shields | Keep shield topped off and turn further defense into lightning. |
| Repair Relay + Mend + Overcharged Shields | Cast at full hull to send an arc through a group. |
| Battery Rounds + Overcharged Shields | Sustain shield charge by landing Pulse shots. |
| Backlash + Dynamo | Return absorbed damage while interceptions refill the shield. |
| Drone Bay + Point Defense | Cover a broken shield with a defensive wing. |
| Blackout + Parasite | Jam the next wave and turn disabled kills into allies. |
| Afterimage + Induction Coil | Use Arc chains to cast more often and sustain a squadron. |
| Afterimage + Recycling Plant | Time casts so their echoes leave mines for the next wave. |
| Rapid Assembly + Drone Uplink | Convert a cluster of kills into missile support. |
| Drone Pods + Drone Uplink | Send Seekers to launch temporary escorts that can feed the next salvo. |
| Singularity Rounds + Chain Reaction | Pull scattered enemies together before a kill. |
| Vacuum Arc + Volatile Payload | Cluster enemies for missile splash damage. |
| Reverse Engineering + Recycling Plant | Copy an elite weapon class, then reclaim its ship as a mine. |
| Unstable Reactor + Aegis | Block hull hits to keep weapon power at its peak. |
| Starlight + Missile Foundry | Time the third cast to intercept nearby fire and load Seekers. |

## Verification

Run `godot --headless --script tests/flight_tech.gd` and `godot --headless --script tests/ui_smoke.gd` after import. Run `godot --headless --script tests/tech_sweep.gd -- 0 1 4` for four pairs. The manual Matched flight tech campaigns workflow runs 1,000 pairs across seven ships, four Hangar levels and three casting policies.

Each pair shares a seed, ship, Hangar, casting policy and route preference. The ordinary pilot prioritizes guns and existing systems. The adaptive pilot evaluates the current hand, hull, arsenal and synergies, can refuse tech and considers all acquisition channels. That comparison measures the entire policy. It cannot isolate the effect of any one upgrade.

`tools/tech_study.py` validates outcomes and reports wins, boss fight durations for cleared worlds, peaks, adoption and direct damage. A direction change means accepting an offer with no listed affinity to any previously installed tech. It may still fit a weapon. The strategy checks require repeated effects or substantial output and may overlap. A single run can satisfy several. The Difficulty experiment plays every seed twice, on regular picks and with this adaptive pilot, and gates both.
