extends RefCounted
## A small on-device ledger, isolated from save games and simulation RNG.
## Only fixed keys leave this object. No account, advertising ID or save data.
const Store = preload("res://scripts/platform_services.gd")
const PATH := "user://flight_metrics_v1.save"
const FLAGS := [
	"FirstFlightSkipped", "FirstFlightCompleted", "FirstAbilityActivated",
	"FirstBossReached", "FirstBossDefeated", "FirstPermanentUpgrade",
	"FirstRunStarted", "SecondRunStarted", "ReturnedD1", "ReturnedD7"
]
var store := Store.new()
var facts: Dictionary = {}
var active := false
var last_ms := 0
var saved_ms := 0
var session_ms := 0
var observed_day := 0
var dirty := false

static func utc_day() -> int:
	return floori(Time.get_unix_time_from_system() / 86400.0)

static func bounded(value: Variant, fallback: int) -> int:
	return value if value is int and value >= 0 and value < 100000000000000 else fallback

func begin(day: int, now: int) -> void:
	if active:
		return
	if facts.is_empty():
		var raw := store.read_save(PATH)
		facts = {"day": bounded(raw.get("day"), day), "sessions": bounded(raw.get("sessions"), 0),
			"elapsed_ms": bounded(raw.get("elapsed_ms"), 0)}
		for key in FLAGS:
			if raw.get(key) is bool and raw[key]:
				facts[key] = true
	active = true
	session_ms = 0
	observed_day = day
	last_ms = now
	facts.sessions += 1
	var age := day - int(facts.day)
	if age == 1 or age == 7:
		facts["ReturnedD%d" % age] = true
	dirty = true
	save(now)

func mark(key: String) -> void:
	if not active or facts.has(key) or not FLAGS.has(key):
		return
	facts[key] = true
	dirty = true

func launch() -> void:
	mark("SecondRunStarted" if facts.has("FirstRunStarted") else "FirstRunStarted")

func observe_boss(training: bool, stage: int, spawned: bool, clears: int) -> void:
	# Stage selection can grant synthetic earlier clears. Only count a real
	# Harvester encounter in world one, never training, Archive or Endless.
	if training or stage != 1 or (not spawned and clears < 1):
		return
	mark("FirstBossReached")
	if clears == 1:
		mark("FirstBossDefeated")

func tick(now: int) -> void:
	if not active:
		return
	session_ms += maxi(0, now - last_ms)
	facts.elapsed_ms += maxi(0, now - last_ms)
	last_ms = now
	if now - saved_ms >= 30000 or (dirty and now - saved_ms >= 1000):
		save(now)

func save(now: int) -> void:
	saved_ms = now
	dirty = not store.write_atomic(PATH, facts)

func pause(now: int) -> void:
	if not active:
		return
	session_ms += maxi(0, now - last_ms)
	facts.elapsed_ms += maxi(0, now - last_ms)
	active = false
	save(now)

func summary() -> Dictionary:
	if facts.is_empty():
		return {}
	var report := {"schema": 1, "platform": OS.get_name(), "cohort_day": facts.day,
		"observed_day": observed_day, "session_seconds": floori(float(session_ms) / 1000.0),
		"sessions": facts.sessions, "foreground_seconds": floori(float(facts.elapsed_ms) / 1000.0)}
	for key in FLAGS:
		report[key] = facts.has(key)
	return report
