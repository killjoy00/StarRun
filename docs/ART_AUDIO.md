# Art, audio and flight pass — 2026-11-12

The user rejected the mechanical side-to-side movement and requested richer graphics and audio. They approved the new illustrated art and authorized publishing and merging the implementation.

## Flight

New flights use a seed-derived course, separate from combat/draft randomness. Variable 3.8–7.5 second legs include steady stretches and modest changes of course. Time-aware cubic Hermite interpolation keeps positions and velocity continuous. The ship banks into turns, with animated exhaust and persistent trails; the star field and foreground debris add forward motion. The existing two-second preview evaluates the exact same course used for collision and beam scheduling. Old suspended flights retain their old movement version rather than silently changing an imminent collision after resume.

## Art assets and final prompt set

The six files in `assets/art/` are original generated raster assets; transparent sprites preserve their alpha. They replace the prototype's geometric ship placeholders. Generated source images are copied directly into the project; no externally hosted image is needed at runtime.

Shared sprite prompt: one production spaceship sprite for a premium top-down arcade shooter, exactly top-down, centered and fully isolated with true transparency and margin. Layered metallic hard-surface construction, bevelled charcoal titanium, crisp readable silhouette, pre-rendered 3D game rendering, strong edge highlights. No text, no symbols, no UI, no background, no ground shadow or external exhaust.

- `vanguard.png`: nose points up; tapered interceptor with swept wings, long armored nose, two separated rear nacelles, cyan cockpit and running lights, copper nozzles, subtle wear.
- `harvester.png`: weapons point down; wide industrial mining dreadnought, central molten amber reactor, massive side pods, cutters, laser emitters, battered titanium, copper machinery and orange lights.
- `drone.png`: points down; compact swept-wing attack drone, claw-like wings, narrow spine, red sensor and two rear thrusters; industrial mining fleet materials.
- `gunship.png`: points down; broad squat armored hull, cylindrical missile pods, four armored wings, copper plates and red-orange lights.
- `sniper.png`: points down; long narrow frigate, needle laser barrel, triangular rear fins and an amber charging crystal.
- `debris-belt.png`: portrait 9:16 background painting, very dark deep space, fragmented burnt-copper planet curving beyond the right edge, rust dust and indigo gas, distant asteroids, broad nearly-black central flight corridor; no ships, UI, lettering or central bright source.

The material illustrations are combined with programmatic parallax, asteroids, engine exhaust, muzzle flashes, shield rings, impacts, debris sparks, shockwaves and layered beams. Reduced-glow mode also reduces particles and camera shake. The ship's collision radius is unchanged; decorative wings and exhaust do not enlarge it.

## Original audio

Seven music loops and 21 effects, first made for the Roblox version of Star/Run. They are generated from code, with no recorded samples or third-party music. The generators are `games/star-run/audio/music.py` and `games/star-run/audio/synth.py` in [killjoy00/robloxdev](https://github.com/killjoy00/robloxdev). They write 48 kHz WAV files; the music here is those files encoded to Ogg Vorbis.

`engine.ogg` is still the original loop from `tools/compose_audio.py`. Do not run that script or `tools/ability_audio.py` in place: they write the previous set over the new files.

### Music

| File | Plays in | BPM | Length |
| --- | --- | --- | --- |
| `score-starport.ogg` | Title screen, Hangar and the other menus | 98 | 58.8 s |
| `score-cruise.ogg` | World 1, Debris Belt | 140 | 54.9 s |
| `score-ion.ogg` | World 2, Ion Storm | 128 | 52.5 s |
| `score-foundry.ogg` | World 3, Solar Foundry | 112 | 51.4 s |
| `score-citadel.ogg` | World 4, Void Citadel | 152 | 50.5 s |
| `score-boss.ogg` | Every boss, including the Last Custodian | 140 | 54.9 s |
| `score-archive.ogg` | Silent Archive | 92 | 52.2 s |

- Endless repeats the four world tracks in order, like its backdrops.
- Tracks crossfade over 1.5 seconds. `cruise` and `boss` share a tempo and length, so either one picks up at the other's position.
- Two players share all seven tracks. A track loads in the background when it is needed and is released once it has faded out, so at most two are in memory.
- Music drops 6 dB while a beam charges, and sits lower on draft, pause and result screens.

### Effects

Files keep the names the game already used. Four have a different name in the generators: `aegis` is `shield`, `shield-break` is `impact`, `boss-explosion` is `bossexplosion` and `low-hull` is `lowhull`.

- `ready` is one cue for every ability. Abilities that recharge together play it once.
- `arc` plays for lightning weapon shots.
- `beamfire` plays when a charged beam goes off, quieter when the beam was never aimed at the ship.
- The beam charge-up stops when its beam fires, is interrupted or no longer points at the ship.
- Abilities without a recording keep their synthesized cast cues. The short Silent Archive cues are also still synthesized.
- Pulse, seeker, lightning, explosion and hit sounds use at most four voices each. When all 14 voices are busy, an alert or ability takes one from them.

### Levels

`LEVELS` in `scripts/sound.gd` holds one correction per file, measured as the loudness difference between the new file and the one it replaced. The dB values at each call are unchanged. These were chosen instead, because there was no useful match:

- `barrage` follows the other ability cues. The old recording was about 7 dB quieter than the rest.
- `arc` sits level with seeker shots, and `beamfire` level with the charge-up.
- Menu music plays at -24 dB. The old value of -28 dB was for battle music reused behind menus.

### Checks

`tests/sound_checks.gd` runs inside the UI suite, using the real mixer on Godot's dummy audio driver. It covers track choice, crossfades, the cruise and boss position match, releasing old tracks, both sound switches, the beam charge-up and voice limits.

Use listening, performance and mobile interruption checks as applicable. Report real-device frame time, heat and memory only when measured; they are not a separate release sign-off. The source retains the automated simulation, course continuity, checkpoint and responsive-layout checks.

## Combat readability — November 13, 2026 Central

Enemy attacks share a dark rim and a coral danger edge in every stage. Small
shots are round, status rounds are diamonds with their original effect colors
inside, missiles have pointed bodies and tails, and mines/bombs have fuse rings.
The same shapes and outlines remain in reduced-effects mode. Friendly shots,
explosions, Nova and lightning render before live hostile projectiles. Beam
warnings render above friendly effects too; their dashed lane uses the existing
33-pixel collision half-width. No damage, hitboxes, trajectories or timing changed.

Shield depletion emits a distinct break event. A short fractured ring follows
the ship for 0.75 real seconds, including at faster play speeds. The empty shield
bar becomes segmented and says **SHIELD DOWN** until shield returns. Reduced
effects keeps the ring stationary, with no screen flash or extra camera shake.
An instant Emergency Safeguard repair still shows the break but does not leave
an empty-shield warning. A new stage clears the previous break animation.

The draft highlights cards that immediately fuse or cross rank 5/10 with a thin
accent border. Milestone text says **Now** only when that pick grants the bonus;
ordinary phone cards avoid extra future-bonus paragraphs. An affordable next
Hangar rank has a hollow amber pip beside the existing price button. No recipe
pinning, new encounter objectives, or new death-report flow was added.

### Reroll correction

**Hangar → Tactics → Reroll uplinks** already existed, but its uses were granted
once per flight. It now provides one reroll per purchased rank **each stage**;
unused stage uses do not accumulate. Nyx's separate bonus remains one extra
reroll per flight, held in reserve until the stage allowance is spent. Resuming
preserves remaining uses; older checkpoints are not refilled mid-stage. New
checkpoints also explicitly retain the chosen ship and pilot.

### Verification

- Simulation/save suite: 584 assertions passed, including stage refills,
  exhausted/resumed hands, the one-off pilot reserve, shield breaks and Aegis.
- Existing responsive UI suite: 209 checks at 375×667, 390×844 and 1280×800.
- `tests/visual_readability.gd`: rendered overlap comparisons for all ten enemy
  projectile types on all four backgrounds, normal/reduced effects, shield cue
  duration/reset, and phone draft/Hangar captures. Run with an X11 display:
  `godot --path . --audio-driver Dummy --script tests/visual_readability.gd`.
  Captures default to `/tmp/starrun-visuals`; use `-- --output=PATH` to change it.
- Phone-sized renders have been inspected. Physical iPhone performance and
  readability remain a device check; no TestFlight release is implied by these tests.

## Fusion artwork — v0.8.1

All ten fused abilities now use distinct vector insignia and cast effects. Shared
hexagonal frames, restrained two-tone palettes and white cores fit the existing
menu art. A short converging-emblem cue identifies the ability when its rank-5
pair combines. Fusion effects and projectiles stay below hostile rounds and beam
warnings; reduced effects preserves their recognizable shapes. See
[GAMEPLAY_V081.md](GAMEPLAY_V081.md) for formation rules and verification.

The same beta adds six painted pilot faces and a Storm Carrier insignia, escort drones and ion mines. See [pilot asset paths and generation prompts](PILOT_ART.md) and [Hangar expansion](HANGAR_EXPANSION.md).
