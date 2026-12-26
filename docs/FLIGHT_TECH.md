# Flight tech

For a fresh campaign, the third and seventh eligible drafts, then the twelfth and every sixth thereafter, include one optional flight upgrade. Picking it spends that level. A pilot can decline, keep every ordinary option, and pivot later. Rerolling or removing a regular card leaves the featured choice alone. Auto-rank pauses on these hands. Six installations per run is the ceiling.

A separate seeded draw favors related equipment two times in three when available. It excludes owned pieces and the last three offers. The Mutation Lab uses one of its existing slots to show a new variant for a gun on board. It retains the one-mutation limit. Neither feature changes the trader, the Hangar, or permanent prices.

## Combinations to discover

These are examples of event interactions. None is a required recipe or an extra set bonus.

| Equipment | What the player can do |
| --- | --- |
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

Run `godot --headless --script tests/flight_tech.gd` and `godot --headless --script tests/ui_smoke.gd` after importing. The manual Matched flight tech campaigns workflow runs 1,000 pairs across seven ships, four Hangar levels and three cast policies. Each pair uses the same seed, route preference and ordinary card policy. One pilot takes the first lab option and ordinary cards. The other always takes offered tech and the new lab option if available. The pilots may diverge in combat and later offers. This measures the effect of consistently favoring tech. Use the separate Difficulty experiment for the standard campaign targets.
