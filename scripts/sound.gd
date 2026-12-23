extends Node
## Original, pre-rendered stereo score and effects; presentation observes simulation only.
const Catalog = preload("res://scripts/catalog.gd")
const CUE_GROUPS := {
	"aegis":"shield", "deflector":"shield", "barrier":"shield", "capacitor":"shield", "mend":"shield",
	"barrage":"missile", "strike":"missile", "prism":"energy", "focus":"energy", "siphon":"energy",
	"flak":"mine", "ion_mine":"mine", "wing_drones":"drone", "guard_drones":"drone", "decoy":"drone",
	"emp":"pulse", "jammer":"pulse", "nova":"pulse", "overload":"pulse",
	"overdrive":"engine", "chrono":"energy", "reboot":"engine", "salvage":"drone"
}
const EFFECTS := ["pulse", "seeker", "arc", "explosion", "boss-explosion", "hit", "shield-break", "low-hull", "warning", "beamfire", "aegis", "nova", "barrage", "overdrive", "chrono", "mend", "ready", "card", "start", "victory", "defeat"]
const WORLD_TRACKS := ["cruise", "ion", "foundry", "citadel"]
## Same tempo and length, so one can take over from the other mid-bar.
const IN_STEP := ["cruise", "boss"]
const CROSSFADE_SECONDS := 1.5
## Measured loudness of each new file against the one it replaced. Callers and
## the music gains below keep the dB values they had before the new set.
const LEVELS := {
	"score-cruise":-10.6, "score-ion":-11.0, "score-foundry":-10.2, "score-citadel":-10.4,
	"score-boss":-8.2, "score-archive":-11.2, "score-starport":-11.2,
	"pulse":-7.8, "seeker":-4.6, "arc":-3.8, "explosion":-4.7, "boss-explosion":-4.4,
	"hit":-5.5, "shield-break":-3.6, "low-hull":-7.7, "warning":-6.1, "beam-warning":-6.1,
	"beamfire":-5.5, "aegis":-5.4, "nova":-4.8, "barrage":-7.8, "overdrive":-16.2,
	"chrono":-6.2, "mend":-6.4, "ready":-6.9, "card":-3.9, "start":-7.5,
	"victory":-7.4, "defeat":-6.4,
}
## Frequent combat sounds. They never take a voice from anything else.
const CHATTER := ["pulse", "seeker", "arc", "explosion", "hit"]
const CHATTER_VOICES := 4
const SINGLE_VOICE := ["beam-warning", "ready"]
var enabled := true:
	set(value):
		enabled = value
		if not value:
			for player in players:
				player.stop()
var music_enabled := true
var silent := DisplayServer.get_name() == "headless"
var players: Array[AudioStreamPlayer] = []
var sounds: Dictionary = {}
var engine: AudioStreamPlayer
## Two music players: the current track, and the one fading out behind it.
var decks: Array[AudioStreamPlayer] = []
var deck_track: Array[String] = ["", ""]
var deck_mix: Array[float] = [0.0, 0.0]
var loading_track := ""
var music_gain := -80.0
var previous_sim: RefCounted
var previous_danger := false
var previous_beams := 0
var previous_time := -1.0
var previous_pulse := 0.0
var previous_seeker := 0.0
var previous_arc := 0.0
var previous_kills := 0
var previous_hull := 100.0
var previous_shield := 50.0
var low_hull_timer := 0.0
var explosion_timer := 0.0
var last_mode := "menu"

func _ready() -> void:
	for i in range(14):
		var player := AudioStreamPlayer.new()
		add_child(player)
		players.append(player)
	for id in EFFECTS:
		sounds[id] = load("res://assets/audio/" + id + ".wav")
	# The charge-up has its own id so it can be cut off without silencing
	# the other alerts that share the recording.
	sounds["beam-warning"] = sounds["warning"]
	for id in Catalog.ABILITIES:
		if not sounds.has(id):
			sounds[id] = _synthesize_cue(id)
	sounds["archive-signal"] = _archive_tone([330.0, 440.0, 660.0], 0.92)
	sounds["archive-boss"] = _archive_tone([164.8, 174.6, 110.0], 0.69)
	sounds["archive-release"] = _archive_tone([220.0, 329.6, 440.0, 659.3], 1.45)
	sounds["archive-phase-0"] = _archive_tone([164.8,220.0],0.46)
	sounds["archive-phase-1"] = _archive_tone([220.0,329.6,196.0],0.56)
	sounds["archive-phase-2"] = _archive_tone([110.0,138.6,82.4],0.62)
	sounds["archive-counter-ready"] = _archive_tone([440.0,660.0],0.22)
	sounds["custodian-unlock"] = _archive_tone([261.6,392.0,523.2,784.0],0.94)
	sounds["custodian-shield"] = _archive_tone([392.0,523.2],0.24)
	for i in range(2):
		var deck := AudioStreamPlayer.new()
		add_child(deck)
		decks.append(deck)
	engine = AudioStreamPlayer.new()
	engine.stream = load("res://assets/audio/engine.ogg")
	engine.stream.loop = true
	engine.volume_db = -80.0
	add_child(engine)
	if not silent:
		engine.play()

func _archive_tone(notes: Array, length: float) -> AudioStreamWAV:
	const RATE := 24000
	var pcm := PackedByteArray()
	pcm.resize(roundi(length * RATE) * 2)
	for i in range(pcm.size() / 2):
		var t := float(i) / RATE
		var mix := 0.0
		for n in range(notes.size()):
			var age := t - n * length * 0.14
			var f: float = notes[n]
			if age > 0.0:
				var envelope := minf(1.0, age * 75.0) * exp(-age * 5.0) * minf(1.0, (length - t) * 24.0)
				mix += envelope * (sin(TAU * f * age) + 0.19 * sin(TAU * f * 3.0 * age))
		pcm.encode_s16(i * 2, clampi(roundi(mix * 9000), -32767, 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = pcm
	return stream

## Cast cues for actives with no recording, grouped into recognizable timbres.
## Runtime synthesis avoids loading dozens of large WAV files on phones.
func _synthesize_cue(id: String) -> AudioStreamWAV:
	var kind: String = str(CUE_GROUPS.get(id, "fusion"))
	var seed_value := absi(id.hash() % 233)
	var rate := 24000
	var length := 0.48 if kind in ["shield", "fusion"] else 0.34
	var samples := int(rate * length)
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	var base := 260.0 + float(seed_value) * 1.4
	match kind:
		"shield": base = 190.0 + float(seed_value) * 0.5
		"missile": base = 120.0 + float(seed_value) * 0.4
		"mine": base = 95.0 + float(seed_value) * 0.2
		"drone": base = 600.0 + float(seed_value) * 0.8
		"pulse": base = 285.0 + float(seed_value) * 0.7
		"engine": base = 145.0 + float(seed_value) * 0.5
		"fusion": base = 420.0 + float(seed_value) * 0.5
	for i in range(samples):
		var t := float(i) / float(rate)
		var phase := t / length
		var gain := minf(1.0, t * 170.0) * pow(1.0 - phase, 1.65)
		var sweep := -0.52 if kind in ["mine", "missile", "engine"] else 0.28
		var pitch := base * (1.0 + sweep * phase)
		var note := sin(TAU * (base * t + base * sweep * t * t / (2.0 * length)))
		if kind == "drone":
			note = sin(TAU * (base * t + 24.0 * t * t)) * (0.3 + 0.7 * absf(sin(TAU * 10.0 * t)))
		elif kind == "mine":
			note = sin(TAU * pitch * t) * (0.35 + 0.65 * absf(sin(TAU * 7.0 * t)))
		elif kind == "shield":
			note = 0.60 * note + 0.40 * sin(TAU * base * 1.5 * t)
		elif kind == "fusion":
			note = 0.5 * note + 0.3 * sin(TAU * pitch * 1.5 * t) + 0.2 * sin(TAU * pitch * 2.0 * t)
		else:
			note = 0.75 * note + 0.25 * sin(TAU * (base * 2.0) * t)
		pcm.encode_s16(i * 2, clampi(roundi(note * gain * 21500.0), -32767, 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = pcm
	return stream

func play_ability(id: String) -> void:
	if not sounds.has(id):
		sounds[id] = _synthesize_cue(id)
	play(id, -8.0)

func play(id: String, gain_db: float = -10.0) -> void:
	if not enabled or not sounds.has(id) or silent:
		return
	var player := _voice(id)
	if player == null:
		return
	player.set_meta("cue", id)
	player.stream = sounds[id]
	player.volume_db = gain_db + float(LEVELS.get(id, 0.0))
	player.pitch_scale = randf_range(0.94, 1.06) if id in CHATTER else 1.0
	player.play()

func stop(id: String) -> void:
	for player in players:
		if player.playing and player.get_meta("cue", "") == id:
			player.stop()

## A free player, or the oldest combat sound when a more important one needs it.
func _voice(id: String) -> AudioStreamPlayer:
	var free: AudioStreamPlayer
	var oldest_same: AudioStreamPlayer
	var oldest_chatter: AudioStreamPlayer
	var same := 0
	for player in players:
		if not player.playing:
			free = player
			continue
		var cue: String = player.get_meta("cue", "")
		if cue == id:
			same += 1
			oldest_same = _older(oldest_same, player)
		if cue in CHATTER:
			oldest_chatter = _older(oldest_chatter, player)
	if same >= (1 if id in SINGLE_VOICE else (CHATTER_VOICES if id in CHATTER else players.size())):
		return oldest_same
	if free != null or id in CHATTER:
		return free
	return oldest_chatter

func _older(a: AudioStreamPlayer, b: AudioStreamPlayer) -> AudioStreamPlayer:
	return b if a == null or b.get_playback_position() > a.get_playback_position() else a

func track_for(sim: RefCounted, in_port: bool) -> String:
	if in_port:
		return "starport"
	if sim.boss_spawned:
		return "boss"
	if sim.secret_entered:
		return "archive"
	return WORLD_TRACKS[(int(sim.stage) - 1) % WORLD_TRACKS.size()]

func _update_music(want: String, gain: float, delta: float) -> void:
	music_gain = lerpf(music_gain, gain, 1.0 - exp(-delta * 3.5)) if music_gain > -80.0 else gain
	if silent:
		return
	var active := deck_track.find(want)
	if active < 0 and not want.is_empty():
		active = _start_track(want)
	# Until the next track is ready, hold the louder deck and clear the other.
	var held := active
	if active < 0 and not want.is_empty():
		held = 0 if deck_mix[0] >= deck_mix[1] else 1
	for i in range(decks.size()):
		if deck_track[i].is_empty():
			continue
		deck_mix[i] = move_toward(deck_mix[i], 1.0 if i == held else 0.0, delta / CROSSFADE_SECONDS)
		if i != held and deck_mix[i] <= 0.0:
			decks[i].stop()
			decks[i].stream = null
			deck_track[i] = ""
			continue
		decks[i].volume_db = music_gain + float(LEVELS["score-" + deck_track[i]]) + linear_to_db(maxf(0.0001, sin(deck_mix[i] * PI * 0.5)))

## Returns the deck now playing the track, or -1 while it is still loading.
## Tracks load in the background, one at a time, and only into an empty deck.
func _start_track(id: String) -> int:
	var deck := deck_track.find("")
	if deck < 0:
		return -1
	if loading_track.is_empty():
		loading_track = id
		ResourceLoader.load_threaded_request(_track_path(id))
	if ResourceLoader.load_threaded_get_status(_track_path(loading_track)) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return -1
	var loaded := loading_track
	var stream: AudioStreamOggVorbis = ResourceLoader.load_threaded_get(_track_path(loaded))
	loading_track = ""
	if loaded != id or stream == null:
		return -1
	stream.loop = true
	var from := 0.0
	var other := 1 - deck
	if id in IN_STEP and deck_track[other] in IN_STEP:
		from = fmod(decks[other].get_playback_position(), stream.get_length())
	decks[deck].stream = stream
	decks[deck].volume_db = -80.0
	decks[deck].play(from)
	deck_track[deck] = id
	deck_mix[deck] = 0.0
	return deck

func _track_path(id: String) -> String:
	return "res://assets/audio/score-" + id + ".ogg"

## in_port is true on the title screen and everything opened from it.
func update(sim: RefCounted, mode: String, delta: float, in_port: bool = false) -> void:
	var flying := mode in ["playing", "stage_clear", "warp"]
	var ducked: bool = not sim.charges.is_empty()
	var gain := -24.0 if in_port else ((-23.0 if ducked else -17.0) if flying else -28.0)
	_update_music(track_for(sim, in_port) if music_enabled else "", gain, delta)
	var fade := 1.0 - exp(-delta * 3.5)
	engine.volume_db = lerpf(engine.volume_db, -28.0 if flying and enabled else -80.0, fade)
	engine.pitch_scale = 0.95 + minf(sim.ship_velocity().length() / 150.0, 0.35)
	explosion_timer = maxf(0, explosion_timer - delta)
	low_hull_timer = maxf(0, low_hull_timer - delta)
	if sim != previous_sim or sim.time < previous_time:
		previous_pulse = sim.pulse_timer
		previous_seeker = sim.seeker_timer
		previous_arc = sim.arc_timer
		previous_beams = sim.beams_fired
		previous_hull = sim.hull
		previous_shield = sim.shield
		previous_kills = sim.kills
	var danger: bool = sim.beam_danger()
	var beam_fired: bool = sim.beams_fired > previous_beams
	# The charge-up ends with the beam it announced, whether that beam fired,
	# was interrupted or no longer points at the ship.
	if (previous_danger and (beam_fired or not danger)) or (sim.intro_run and beam_fired) or (mode == "results" and last_mode != "results"):
		stop("beam-warning")
	if flying and beam_fired:
		play("beamfire", -10.0 if previous_danger or sim.intro_run or sim.secret_entered else -18.0)
	if flying and sim.time > previous_time:
		if sim.pulse_timer > previous_pulse + 0.02:
			play("pulse", -22.0)
		if sim.seeker_timer > previous_seeker + 0.02 and sim.shots.any(func(shot): return shot.weapon == "seeker" and shot.p.distance_to(sim.ship_position()) < 100):
			play("seeker", -22.0)
		if sim.arc_timer > previous_arc + 0.02:
			play("arc", -22.0)
		if sim.kills > previous_kills and explosion_timer <= 0:
			play("boss-explosion" if sim.won else "explosion", -14.0)
			explosion_timer = 0.09
		if previous_shield > 0 and sim.shield <= 0:
			play("shield-break", -9.0)
		if sim.hull < sim.max_hull * 0.3 and low_hull_timer <= 0:
			play("low-hull", -10.0)
			low_hull_timer = 3.5
	if mode == "results" and last_mode != "results":
		play("victory" if sim.won else "defeat", -8.0)
	previous_sim = sim
	previous_danger = danger
	previous_beams = sim.beams_fired
	previous_time = sim.time
	previous_pulse = sim.pulse_timer
	previous_seeker = sim.seeker_timer
	previous_arc = sim.arc_timer
	previous_kills = sim.kills
	previous_hull = sim.hull
	previous_shield = sim.shield
	last_mode = mode

func _exit_tree() -> void:
	if not loading_track.is_empty():
		ResourceLoader.load_threaded_get(_track_path(loading_track))
	for player in players + decks + [engine]:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
	players.clear()
	sounds.clear()
