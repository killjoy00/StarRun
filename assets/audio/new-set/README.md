# New sound set

Seven music loops and 21 effects, first made for the Roblox version of Star/Run. All of it is original and generated from code, with no samples.

**The game does not use these yet.** `.gdignore` keeps Godot from importing this folder, so it adds nothing to the app. To use a sound, copy it into `assets/audio/` and load it in `scripts/sound.gd`.

## Music

48 kHz stereo Ogg Vorbis. Each file is one exact loop: set `loop = true` on the stream.

| File | Made for | BPM | Length |
| --- | --- | --- | --- |
| `cruise.ogg` | World 1, Debris Belt | 140 | 54.9 s |
| `ion.ogg` | World 2, Ion Storm | 128 | 52.5 s |
| `foundry.ogg` | World 3, Solar Foundry | 112 | 51.4 s |
| `citadel.ogg` | World 4, Void Citadel | 152 | 50.5 s |
| `boss.ogg` | Boss fights | 140 | 54.9 s |
| `archive.ogg` | Silent Archive | 92 | 52.2 s |
| `starport.ogg` | Menus and Hangar | 98 | 58.8 s |

`cruise` and `boss` have the same tempo and length. Start them together and a crossfade stays on the beat.

## Effects

48 kHz stereo 16-bit WAV.

| New file | Replaces in `assets/audio/` |
| --- | --- |
| `pulse`, `seeker`, `explosion`, `hit`, `nova`, `barrage`, `overdrive`, `chrono`, `mend`, `card`, `start`, `warning`, `victory`, `defeat` | The file with the same name |
| `bossexplosion` | `boss-explosion` |
| `lowhull` | `low-hull` |
| `shield` | `aegis` |
| `impact` | `shield-break` |
| `ready` | The six `ready-*` files (one cue for every ability) |
| `arc` | New: lightning weapon shots |
| `beamfire` | New: a charged beam going off |

There is no new engine loop. Keep `engine.ogg`.

## Source

The generators are `games/star-run/audio/music.py` and `games/star-run/audio/synth.py` in [killjoy00/robloxdev](https://github.com/killjoy00/robloxdev). They write 48 kHz WAV files; the music here is those files encoded to Ogg Vorbis.
