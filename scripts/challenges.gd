extends RefCounted
## Independent, local challenge slots. The progress record and the checkpoint
## it consumes are part of the same atomic profile write.
const Catalog = preload("res://scripts/catalog.gd")
const Sim = preload("res://scripts/simulation.gd")
const WEEK := 604800
const MONDAY := 345600 # 1970-01-05 00:00 UTC
const ROTATION := [
	["kestrel","glass_fleet"], ["arcwing","arsenal_roulette"],
	["haven","drone_armada"], ["lancer","custodian_core"]
]
const REFITS := [
	["Crossfire","Add two ranks each to Pulse and Seeker."],
	["Conduit","Add two ranks each to Arc and Lance."],
	["Bulwark","Add 40 maximum hull and shield. Restore both."]
]

static func week(utc: int) -> Dictionary:
	var index := floori(float(utc-MONDAY)/WEEK)
	var rule: Array = ROTATION[posmod(index,ROTATION.size())]
	return {"id":Time.get_date_string_from_unix_time(MONDAY+index*WEEK),
		"seed":17000000+index*7919,"ship":rule[0],"artifact":rule[1]}

static func prepare(profile: Dictionary) -> void:
	for key in ["challenge_slots","challenge_records"]:
		if not profile.get(key) is Dictionary:
			profile[key] = {}

static func launch(kind: String, utc: int) -> RefCounted:
	var weekly := kind == "weekly"
	var rule := week(utc)
	var sim := Sim.new(rule.seed if weekly else 108004, Catalog.share_hangar(32 if weekly else 100),
		rule.ship if weekly else "vanguard","rookie","normal",rule.artifact if weekly else "standard")
	sim.challenge = {"kind":kind,"key":rule.id if weekly else "gauntlet","refits":[]}
	if weekly:
		sim.enable_expedition_rules()
	else:
		for gun in ["pulse","seeker","arc","lance"]:
			sim.upgrades[gun] = 3
		sim.active_slots = ["aegis","nova"]
		sim.upgrades.aegis = 3
		sim.upgrades.nova = 3
		sim.upgrades.boss_hunter = 7
		sim.upgrades.munitions = 7
		sim.upgrades.armor = 7
		sim.upgrades.autoloader = 7
		sim._spawn_boss()
	return sim

static func refit(sim: RefCounted, index: int) -> bool:
	if sim.challenge.get("kind") != "gauntlet" or not sim.stage_transition_queued or sim.ended or sim.stage >= 4 or index < 0 or index >= REFITS.size():
		return false
	# Reuse the production warp reset, bypass the campaign destination shop.
	sim.route_choice = "repair"
	sim.intermission_step = "ready"
	if not sim.advance_stage(): return false
	sim.stage_power = 1.0
	sim.stage_fire_rate = 1.0
	sim.stage_defense = 1.0
	sim.route_choice = ""
	sim.challenge.erase("choosing")
	sim.challenge.refits.append(index)
	if index == 2:
		sim.max_hull += 40
		sim.max_shield += 40
		sim.hull = sim.max_hull
		sim.shield = sim.max_shield
	else:
		for gun in (["pulse","seeker"] if index == 0 else ["arc","lance"]):
			sim.upgrades[gun] += 2
		sim._queue_weapon_evolutions()
	sim._spawn_boss()
	return true

static func record(p: Dictionary, key: String) -> Dictionary:
	return p.get("challenge_records",{}).get(key,{"clears":0,"best":0})

static func reward(p: Dictionary, s: RefCounted) -> int:
	var prior := record(p,s.challenge.key)
	return maxi(0,s.stage_clears-int(prior.clears)) * (25 if s.challenge.kind == "weekly" else 50)

static func score(s: RefCounted) -> int:
	# Clears outrank the tie-break, even on an unusually long flight.
	var extra: int = s.kills + s.choice_cores + s.bonus_cores if s.challenge.kind == "weekly" else (maxi(0,99999-int(s.time*10)) if s.won else 0)
	return s.stage_clears * 100000 + mini(extra,99999)

static func settle(p: Dictionary, s: RefCounted) -> Dictionary:
	prepare(p)
	if not s.ended or s.challenge.is_empty(): return {}
	var key: String = s.challenge.key
	var prior := record(p,key)
	var earned := reward(p,s)
	var points := score(s)
	var best := maxi(points,prior.best)
	p.challenge_records[key] = {"clears":maxi(prior.clears,s.stage_clears),"best":best}
	p.cores += earned
	return {"earned":earned,"score":points,"best":best,"new_best":points>prior.best}
