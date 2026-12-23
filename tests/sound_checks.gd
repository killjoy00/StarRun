extends RefCounted
## Sound routing and playback, run by ui_smoke.gd. Uses the real mixer on
## Godot's dummy audio driver, so nothing here depends on a sound card.
const Sound = preload("res://scripts/sound.gd")
const Sim = preload("res://scripts/simulation.gd")

static func run(tree: SceneTree, check: Callable) -> void:
	var sound: Node = Sound.new()
	sound.silent = false
	tree.root.add_child(sound)
	for track in Sound.WORLD_TRACKS + ["boss", "archive", "starport"]:
		check.call(ResourceLoader.exists("res://assets/audio/score-%s.ogg" % track), "music file is present: " + track)
		check.call(Sound.LEVELS.has("score-" + track), "music level is set: " + track)
	for id in Sound.EFFECTS:
		check.call(sound.sounds.get(id) is AudioStreamWAV, "effect is present: " + id)
		check.call(Sound.LEVELS.has(id), "effect level is set: " + id)
	for id in Sound.Catalog.ABILITIES:
		check.call(sound.sounds.get(id) is AudioStreamWAV, "ability has a cast cue: " + str(id))

	var sim: RefCounted = Sim.new(4419)
	check.call(sound.track_for(sim, true) == "starport", "menus play the starport track")
	for world in range(1, 9):
		sim.stage = world
		check.call(sound.track_for(sim, false) == Sound.WORLD_TRACKS[(world - 1) % 4], "world %d has its own track" % world)
	sim.boss_spawned = true
	check.call(sound.track_for(sim, false) == "boss", "bosses play the boss track")
	sim.boss_spawned = false
	sim.secret_entered = true
	check.call(sound.track_for(sim, false) == "archive", "Silent Archive has its own track")
	sim.secret_entered = false
	sim.stage = 1

	check.call(await _settle(tree, sound, sim, "menu", true, "starport"), "starport starts on the title screen")
	check.call(await _settle(tree, sound, sim, "playing", false, "cruise"), "a flight crossfades to its world track and frees the last one")
	await tree.create_timer(0.3).timeout
	sim.boss_spawned = true
	var gap := 99.0
	for i in range(200):
		sound.update(sim, "playing", 0.02, false)
		if sound.deck_track.has("boss") and sound.deck_track.has("cruise"):
			gap = absf(sound.decks[0].get_playback_position() - sound.decks[1].get_playback_position())
			break
		await tree.process_frame
	check.call(gap < 0.03, "boss joins cruise in step (gap %.3f s)" % gap)
	check.call(await _settle(tree, sound, sim, "playing", false, "boss"), "boss track takes over")
	sound.music_enabled = false
	check.call(await _settle(tree, sound, sim, "playing", false, ""), "music switch stops and frees the music")
	sound.play("hit")
	check.call(_playing(sound, "hit") == 1, "effects still play with music off")
	sound.enabled = false
	sound.play("nova")
	check.call(sound.players.all(func(p): return not p.playing), "effects switch silences effects at once")
	sound.enabled = true

	# A threatening beam that fires, then one that is interrupted.
	for fires in [true, false]:
		sim.charges = [{"source":1, "x":sim.ship_position(sim.time + 1.0).x, "remaining":1.0, "duration":1.9, "damage":1.0}]
		check.call(sim.beam_danger(), "fixture beam threatens the ship")
		sound.play("beam-warning")
		sound.play("warning")
		sound.update(sim, "playing", 0.02)
		check.call(_playing(sound, "beam-warning") == 1, "charge-up plays while the beam charges")
		sim.charges = []
		sim.beams_fired += 1 if fires else 0
		sound.update(sim, "playing", 0.02)
		check.call(_playing(sound, "beam-warning") == 0, "charge-up stops with its beam")
		check.call(_playing(sound, "warning") == 1, "other alerts keep playing")
		check.call(_playing(sound, "beamfire") == (1 if fires else 0), "beam fire is heard only when it goes off")
		for id in ["warning", "beamfire"]:
			sound.stop(id)
	sim.time += 0.1
	sim.arc_timer = 1.7
	sound.update(sim, "playing", 0.02)
	check.call(_playing(sound, "arc") == 1, "lightning shots are heard")

	# Heavy fire keeps free voices, and an alert can always be heard.
	for i in range(12):
		for id in Sound.CHATTER:
			sound.play(id)
	check.call(_playing(sound, "explosion") <= Sound.CHATTER_VOICES, "repeated explosions share a few voices")
	check.call(sound.players.all(func(p): return p.playing), "fixture fills every voice")
	sound.play("warning")
	check.call(_playing(sound, "warning") == 1, "an alert takes a voice from combat noise")
	sound.free()
	# Let the mixer release those voices before the suite quits.
	await tree.create_timer(0.2).timeout

static func _playing(sound: Node, id: String) -> int:
	return sound.players.filter(func(p): return p.playing and p.get_meta("cue", "") == id).size()

## Runs the mixer until only the wanted track is left; also bounds loaded tracks.
static func _settle(tree: SceneTree, sound: Node, sim: RefCounted, mode: String, in_port: bool, want: String) -> bool:
	for i in range(400):
		sound.update(sim, mode, 0.05, in_port)
		var active: Array = sound.deck_track.filter(func(t): return t != "")
		var index: int = sound.deck_track.find(want)
		if want.is_empty():
			if active.is_empty() and sound.decks.all(func(d): return d.stream == null and not d.playing):
				return true
		elif active == [want] and is_equal_approx(sound.deck_mix[index], 1.0):
			return sound.decks[index].playing and sound.decks[1 - index].stream == null
		await tree.process_frame
	return false
