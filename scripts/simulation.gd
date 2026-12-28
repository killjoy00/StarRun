extends RefCounted
## Fixed-step simulation: no rendering, platform services, wall clock, or input polling.
const DT := 1.0 / 60.0
const WIDTH := 540.0
const HEIGHT := 960.0
const SAVE_VERSION := 1
const DAILY_ORIGINAL_MUTATIONS := ["piercing_pulse", "split_seeker", "arc_reactor"]
# Cards added after the Daily shipped stay out of its draft pool so a Daily
# seed draws the same hands on every app version.
const DAILY_EXCLUDED_CARDS := ["guard_drones"]
const DRONE_ABILITIES := ["mend", "wing_drones", "guard_drones"]
const PROTOTYPE_SKIP_CORES := 10
const MAXED_DRAFT_CORES := 5
# Accelerate permanent progression without changing prices or Daily payouts.
const REGULAR_CORE_MULTIPLIER := 1.30
const NORMAL_WORLD2_WAVE_HEALTH := 0.98
const NORMAL_WORLD3_WAVE_HEALTH := 1.10
# Shift ordinary wave pressure from the Ion Storm bottleneck into the Foundry.
# These multiply existing Normal wave HP only, preserving spawn/reward budgets.
const NORMAL_WORLD2_WAVE_REBALANCE := 0.90
const NORMAL_WORLD3_WAVE_REBALANCE := 1.10
const NORMAL_WORLD3_BOSS_HEALTH_FACTOR := 1.15
## The Void Regent's three phases each last at least one attack rotation
## (gravity, void, beam). Strong builds used to skip the whole fight: most
## max-Hangar wins ended it in under two seconds.
const REGENT_PHASE_SECONDS := 4.5
const REGENT_ENTRY_SECONDS := 1.0
const REROLLS_PER_RANK := 1 # Hangar rerolls are a per-run total; they do not refill each world.
# Starting later: the level a player has, on average, when they reach each
# world (bot, mid Hangar). Skipped worlds hand over these level-ups up front.
# Level a typical flight has reached at the start of each world (catch-up).
const START_WORLD_LEVELS := [1, 13, 32, 57]
## Ranks per pick. Fewer, bigger level-ups: a pick adds 3 ranks (0-3-6-10;
## the pick that would stop at 9 goes to 10), a new ability starts at 1
## (1-4-7-10) and is 25% stronger at rank 1. Before: 2 ranks per pick and
## about 1.5x as many level-ups.
const RANKS_PER_PICK := 3
## Lancer: its lance is its only starting gun, so it fires about twice as
## often and hits twice as hard. At +15% / +35% it cleared no-Hangar World 1 in 0 of
## 12 runs (Vanguard 7 of 12): one beam every 2 s left the screen unanswered.
const LANCER_LANCE_INTERVAL := 0.45
const LANCER_LANCE_DAMAGE := 2.00
const BULWARK_DAMAGE := 1.15
## Haven Hive drones: a shot every HIVE_INTERVAL seconds from each drone.
const HIVE_INTERVAL := 0.5
const HIVE_BASE := 5.5
const HIVE_PER_LEVEL := 1.4
const HIVE_PER_WORLD := 0.6
const HIVE_MAX := 4
# A pack's members share 108% of one ship's health, offsetting the shots
# lost to overkill on small targets. Base size per light kind.
const PACK_HP_TOTAL := 1.08
# World 1 light ships only (they also appear in Endless). Worlds 2-4 packs
# were measured and held back: the Arcwing Archive route won 5 of 8 seeds
# with them versus 7 of 8 without.
const PACK_KINDS := {"drone":4, "rusher":3, "interceptor":3}
const WORLD1_STRIKE_WINGS := {
	"gunship": ["gunship", "drone", "interceptor"],
	"shieldguard": ["shieldguard", "interceptor", "gunship"],
	"missile_bomber": ["missile_bomber", "drone", "rusher"],
	"sniper": ["sniper", "gunship", "interceptor"],
}
const Catalog = preload("res://scripts/catalog.gd")
const FirstFlight = preload("res://scripts/first_flight.gd")
const CampaignFormations = preload("res://scripts/campaign_formations.gd")
const Expedition = preload("res://scripts/expedition_rules.gd")
const HiddenSector = preload("res://scripts/hidden_sector.gd")
var intro_run := false
var intro_scripted := false # Checkpoints from the original intro keep their schedule.
var intro_campaign_waves := false
var intro_clear_at := -1.0
var intro_ejected := false
var intro_reward_eligible := false
var intro_wave := 0
var intro_picks: Array = []
var intro_pick_at := -1.0
var intro_speed := 1.0
var intro_lesson_seen := false
var intro_aegis_prompt := false
var intro_boss_intro_pending := false
var intro_beam_blocked := false
var intro_blocked_at := -1.0
var signal_count := 0
var signal_status := "" # "", "offer", "cast", "courier", "received", "missed"
var signal_until := 0.0
var secret_entered := false
var secret_intro_pending := false
var secret_payout := 0
var archive_next_attack := 0.0
var archive_attack_until := 0.0
var archive_exposed_until := 0.0
var archive_phase := 0
# Assigned on a new Archive entry; already-suspended Archive visits keep their rules.
var archive_challenge_version := 0
var archive_phase_released := false
var archive_attack := ""
var archive_attack_x := 0.0
var content: Dictionary
var rng := RandomNumberGenerator.new()
var seed_value := 1
# A separate seeded course never consumes the combat/draft random stream.
var course: Array[Dictionary] = []
var course_pilot := RandomNumberGenerator.new() # Separate from combat RNG; reconstructed from seed on restore.
var movement_version := 4
var difficulty := "normal"
var daily_day := "" # Empty for standard flights; immutable UTC start date for Daily runs.
var daily_attempt := 0 # Distinguishes replays with the same fixed UTC seed.
var stage := 1
var start_world := 1 # Worlds before this were skipped at launch; they pay no Cores.
var catch_up_levels := 0 # Level-ups from skipped worlds not yet drafted.
# Dailies draw upgrade offers from their own sequence, so combat (kills,
# timing, ability use) never changes what is offered. Same picks, same offers.
var draft_rng := RandomNumberGenerator.new()
var draft_rng_ready := false
var endless_enabled := false
var endless_stage_spec: Dictionary = {}
var campaign_choreography_version := 4 # v4 adds hull signatures and campaign counter windows.
var encounter_index := 0
var encounter_queue: Array = []
var next_encounter_at := 50.0
var next_pressure_wave_at := 8.0
# Redistribute normal Worlds 2-4 arrivals: no additional spawn slots or XP.
var spawn_rhythm_slot := 0
var pressure_waves := 0
var opening_scout_wave := 0
var boss_attack_pattern := "sweep"
var cooldown_totals: Dictionary = {}
var stage_start := 0.0
var stage_clears := 0
var stage_transition_queued := false
var active_slots: Array = []
# Fresh regular flights offer player-selected evolution and fusion decisions.
# Existing suspended flights opt out if their checkpoint lacks the flag.
const Tech = preload("res://scripts/flight_tech.gd")
var tech := {}
# Optional research counters, detached from live saves and all game decisions.
var study := {}
var build_choices_active := true
var weapon_evolutions: Dictionary = {}
var pending_build_choices: Array = []
var fusion_declined: Array = []
## Discovery codex: everything this flight has shown the player, as
## "kind:id" keys (card, fusion, evolution, link, synergy, engine).
## Merged into the profile when the flight settles.
var codex_seen: Dictionary = {}
var evolution_lifeline_tick := -1
# Visual feedback is rate-limited per specialization; no combat/draft RNG used.
var evolution_cue_next_tick: Dictionary = {}
var ship_id := "vanguard"
var pilot_id := "rookie"
var artifact_id := "standard"
var mutations: Array = []
# Only presentation; suppress repeated automatic-weapon mutation highlights.
var mutation_feedback_next_tick := 0
var lance_refund_ready := false
# In-flight traveling merchant. Explicitly enabled by the regular-flight UI:
# Daily, existing simulation probes and historical saves are unchanged.
var merchant_enabled := false
var merchant_state := "" # "", "signal", "shop", "confirm", "receipt"
var merchant_offers: Array = []
var merchant_selected := ""
var merchant_next_at := 1000000000.0
var merchant_seen_stages: Array = []
var merchant_visits := 0
var merchant_trade_count := 0
var merchant_pact_power := 0.0
var merchant_trade_log: Array = []
var sentry_left := 0.0
var sentry_timer := 0.0
var engineer_service_used := false
# Combat skill identities. Rookie/Vale deliberately remains the generic pilot.
var ace_chain := 0
var ace_chain_left := 0.0
var hunter_target_id := -1
var hunter_mark_left := 0.0
var hunter_mark_cooldown := 0.0
var tactician_counter_used := false
var pilot_procs := {"ace":0, "hunter":0, "tactician":0, "engineer":0, "scavenger":0}
# Engine state is deliberately deterministic and saved alongside normal combat.
# Automatic engine damage cannot recursively trigger other engine procs.
var engine_execution_target := -1
var engine_execution_hits := 0
var engine_execution_ready_tick := 0
var engine_siege_target := -1
var engine_siege_stacks := 0
var engine_siege_expires := 0.0
var engine_storm_marks: Array = []
var engine_storm_ready_tick := 0
var engine_prism_target := -1
var engine_prism_hits := 0
var engine_prism_ready_tick := 0
var engine_fortress_charge := 0.0
var engine_salvage_charge := 0.0
var engine_salvage_ready_tick := 0
var engine_procs: Dictionary = {"execution_network":0, "missile_siege":0, "storm_circuit":0, "prism_hunter":0, "fortress_reactor":0, "salvage_carrier":0, "hijacker":0}
# Captured hulls are separate friendly units, never hostile targets or rewards.
const HIJACK_ROLES := {
	"drone":"gunship", "gunship":"gunship", "interceptor":"gunship", "rusher":"gunship",
	"ion_frigate":"gunship", "storm_weaver":"gunship", "ember_hunter":"gunship",
	"phase_stalker":"gunship", "splitter":"gunship", "missile_bomber":"bomber",
	"slag_bomber":"bomber", "minelayer":"bomber", "shieldguard":"guard",
	"gravity_sentinel":"guard", "arc_spire":"arc", "forge_turret":"arc",
	"disruptor":"disruptor", "corroder":"disruptor", "carrier":"carrier",
	"echo_carrier":"carrier", "void_lancer":"lancer", "sniper":"lancer"
}
var hijacked_ships: Array = []
var hijack_ready_at := 0.0
var hijack_lost := 0
var hijack_blocked := 0
# A rival is explicitly configured by the regular-flight UI. Plain Sim.new()
# and all Dailies are rival-free, keeping old balance fixtures comparable.
var rival_record: Dictionary = {}
var rival_stage := 1
var rival_spawn_at := 110.0
var rival_spawned := false
var rival_intro_pending := false
var rival_retire_pending := false
var rival_outcome := "" # "", "retired", "escaped"
var last_killing_source := ""
var next_hazard := 20.0
var tick := 0
var time := 0.0
var hull := 100.0
var max_hull := 100.0
var shield := 50.0
var max_shield := 50.0
var shield_offline := 0.0
var aegis_left := 0.0
var cooldowns := {"aegis": 0.0, "nova": 0.0, "barrage": 0.0, "overdrive": 0.0, "chrono": 0.0, "mend": 0.0}
var upgrades := {"pulse": 1, "seeker": 1, "armor": 0, "regen": 0, "hull": 0, "coolant": 0, "aegis": 0, "nova": 0}
var stage_casts: Dictionary = {}
var escort_left := 0.0
var escort_timer := 0.0
var escort_count := 0
var escort_damage := 0.0
var ion_mines: Array = []
var guard_left := 0.0
var guard_timer := 0.0
var guard_count := 0
var aftercast_left := 0.0
var overdrive_left := 0.0
var chrono_left := 0.0
var emp_left := 0.0
var barrier_left := 0.0
var focus_left := 0.0
var decoy_left := 0.0
var jammer_left := 0.0
var salvage_left := 0.0
var corrosion_left := 0.0
var heat_left := 0.0
var gravity_left := 0.0
var last_boss_position := Vector2(270, 135)
var boss_spawn_time := 0.0
# The regular World 3/4 bosses advance by damage and targetable objectives,
# never by a hidden timer. This state survives save / resume.
var late_boss_phase := 0
var prototypes: Array = []
var capacity_milestones: Array = [] # Tracks one-time rank 5/10 hull and shield increases.
var prototype_offers: Array = []
var intermission_step := "" # "", "prototype", "route", "ready"
var route_choice := ""
# Explicit rules version: new regular launches opt in before the first tick.
# Historical suspended flights, Daily and fixed legacy fixtures keep old rules.
var expedition_rules := false
var destination_rules_version := 0
var smuggler_draft_pending := false
var smuggler_draft_open := false
var destination_choice := ""
var route_offers: Array = []
var mutation_offers: Array = []
var mutation_lab_seen := false
var stage_power := 1.0
var stage_risk := 1.0
var stage_defense := 1.0 # Shielded passage reduces incoming damage.
var stage_fire_rate := 1.0 # Redline accelerates automatic weapons.
var bounty_earned := 0
var safeguard_used := false
var shieldstorm_pulse_used := false # Resets on warp; retained across checkpoints.
var bonus_cores := 0
var choice_cores := 0 # Flat, banked rewards. Added after payout multipliers at settlement.
var mend_left := 0.0
var mend_rate := 0.0
var emergency_used := false
var second_wind_used := false
## Cores from one Salvage window are capped; dense later worlds made it pay thousands.
var salvage_window_cores := 0
var arc_timer := 0.0
var lance_timer := 0.0
var rerolls_left := 0
var pilot_rerolls_left := 0 # Tactician bonus, part of the per-run total.
var banishes_left := 0
var skips_left := 0
var banished: Array = []
var enemies: Array = []
var bullets: Array = []
var shots: Array = []
var effects: Array = []
var charges: Array = []
var events: Array = []
var damage_taken := {"chaff": 0.0, "heavy": 0.0, "ordnance": 0.0, "hazard": 0.0, "ion": 0.0, "corrosion": 0.0, "disrupt": 0.0, "heat": 0.0, "gravity": 0.0, "void": 0.0}
var damage_dealt := {"pulse": 0.0, "seeker": 0.0, "nova": 0.0, "barrage": 0.0, "arc": 0.0, "lance": 0.0}
var xp := 0.0
var level := 1
var kills := 0
var cards: Array = []
var pending_levels := 0
var ended := false
var won := false
var next_spawn := 1.0
## Adaptive spawn pace. Each world's enemies follow a fixed schedule; this
## clock walks that schedule faster when the field is nearly clear and
## never slower than real time. A player mowing through gets the next ships
## (and the boss) sooner. The ships,
## XP and enemy health in a world do not change, only when they arrive.
## Everything scheduled "N seconds into the world" runs on this clock.
## Stored as an offset from real time (wave_now() = time + wave_drift).
var wave_drift := 0.0
## Haven (Hive carrier): permanent drones that shoot for it all run.
var hive_timer := 0.0
const FLOW_FAST := 1.6
## Worlds 2-4 open gently: the clock is capped while the first ships arrive.
const OPENING_RAMP := 35.0
const OPENING_FLOW := 0.6
var pulse_timer := 0.0
var seeker_timer := 0.0
var heavy_ready_at := 10.0
var boss_spawned := false
var next_id := 1
var ability_uses := 0
var prevented := 0.0
var beams_fired := 0
var beams_cancelled := 0
# Stacked heavy-beam damage in one physics frame offers no extra input window.
var last_heavy_hit_tick := -1
var meta := Catalog.defaults()

func _init(run_seed: int = 1, hangar: Dictionary = {}, selected_ship: String = "vanguard", selected_pilot: String = "rookie", selected_difficulty: String = "normal", selected_artifact: String = "standard", revised_hangar: bool = true) -> void:
	if not revised_hangar:
		campaign_choreography_version = 1
	content = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	for id in Catalog.ABILITIES:
		if not cooldowns.has(id):
			cooldowns[id] = 0.0
		cooldown_totals[id] = float(content.abilities[id].cooldown)
	for fusion in content.fusions:
		content.abilities[str(fusion.id)] = {"name": str(fusion.name), "cooldown": float(fusion.cooldown)}
		cooldowns[str(fusion.id)] = 0.0
		cooldown_totals[str(fusion.id)] = float(fusion.cooldown)
		upgrades[str(fusion.id)] = 0
		content.cards.append({"id":str(fusion.id), "name":str(fusion.name), "tag":"ABILITY", "description":str(fusion.description), "max":10, "rank5":"20% stronger, recharges 10% faster", "rank10":"45% stronger, recharges 20% faster"})
	for mutation in Catalog.MUTATIONS:
		content.cards.append({"id":str(mutation.id), "name":str(mutation.name), "tag":"MUTATION", "description":str(mutation.description), "max":1, "min_stage":2})
	for card in content.cards:
		if not upgrades.has(card.id):
			upgrades[card.id] = 0
	ship_id = Catalog.ship(selected_ship).id
	pilot_id = Catalog.pilot(selected_pilot).id
	difficulty = selected_difficulty if selected_difficulty in Catalog.DIFFICULTIES else "normal"
	artifact_id = selected_artifact if not Catalog.artifact(selected_artifact).is_empty() and str(Catalog.artifact(selected_artifact).id) == selected_artifact else "standard"
	seed_value = run_seed
	rng.seed = run_seed
	# Seeded from the run seed, never randomly: saves and replays stay exact.
	draft_rng.seed = int(run_seed) * 2654435761 + 97
	# Normal World 1 needs an actual encounter inside the first fifteen seconds.
	# Advanced modes retain their deliberately different progression gates.
	next_encounter_at = (12.0 + float(run_seed % 5)) if difficulty == "normal" else (55.0 + float(run_seed % 23))
	_build_course()
	for key in meta:
		meta[key] = int(hangar.get(key, 0))
	var chassis: Dictionary = Catalog.ship(ship_id)
	max_hull = float(chassis.hull) + meta.hull * hangar_rank_bonus("hull")
	hull = max_hull
	max_shield = float(chassis.shield) + meta.shield * hangar_rank_bonus("shield") + (20.0 if pilot_id == "engineer" else 0.0)
	shield = max_shield
	upgrades.pulse = int(chassis.pulse) + meta.pulse_start
	upgrades.seeker = int(chassis.seeker) + meta.seeker_start
	upgrades.arc = int(chassis.arc) + int(meta.arc_start)
	upgrades.lance = int(chassis.get("lance", 0)) + int(meta.lance_start)
	upgrades.mend = int(chassis.mend)
	var signature: String = chassis.signature
	upgrades[signature] = maxi(1, int(upgrades.get(signature, 0))) + int(meta.signature_rank)
	active_slots = [signature]
	if artifact_id == "glass_fleet":
		max_hull *= 0.50
		hull = max_hull
		max_shield *= 1.25
		shield = max_shield
	elif artifact_id == "drone_armada":
		for weapon in ["pulse", "seeker", "arc", "lance"]:
			upgrades[weapon] = 0
	pilot_rerolls_left = 1 if pilot_id == "tactician" else 0
	rerolls_left = int(meta.rerolls) * REROLLS_PER_RANK + pilot_rerolls_left
	banishes_left = meta.banishes
	skips_left = meta.skips

# Only the seven explicitly revised per-rank values change. The rank
# integers, other purchased effects, and all reward rules are untouched.
func hangar_rank_bonus(id: String) -> float:
	if campaign_choreography_version >= 2 and daily_day.is_empty():
		return float(Catalog.HANGAR_RANK_BONUSES[id])
	return float(Catalog.LEGACY_HANGAR_RANK_BONUSES[id])

func enable_expedition_rules() -> bool:
	if tick != 0 or stage != 1 or not daily_day.is_empty() or start_world != 1:
		return false
	expedition_rules = true
	destination_rules_version = 1
	if challenge.is_empty():
		income_version = 1
		if tech.is_empty() and not intro_run and artifact_id != "drone_armada":
			tech = Tech.fresh()
			tech.hold = Catalog.hangar_share(meta) < Tech.STARTER_HANGAR
	return true

func expedition_active() -> bool:
	return expedition_rules and daily_day.is_empty() and not secret_entered

func destination_spec(id: String = "") -> Dictionary:
	return Expedition.route(destination_choice if id.is_empty() else id, destination_rules_version)

func _route_value(key: String, fallback: float) -> float:
	var spec: Dictionary = destination_spec() if expedition_active() else {}
	return fallback if spec.is_empty() else float(spec.get(key, {"repair":0.40,"shield":1.0,"power":1.0,"risk":1.0,"defense":1.0,"fire":1.0,"shield_power":1.0,"cooldown":1.0,"hull_risk":1.0,"xp":1.0,"bounty":0.0,"picks":0.0,"rerolls":0.0}.get(key, fallback)))

func available_destinations() -> Array:
	if not expedition_active():
		return []
	return route_offers.duplicate()

# Diagnostics can select a group rather than pretending a specific
# destination was offered. The interactive UI selects only a concrete ID.
func choose_route_policy(group: String) -> bool:
	if not expedition_active():
		return choose_route(group)
	for id in route_offers:
		if str(Expedition.route(str(id)).group) == group:
			return choose_route(str(id))
	return false

func _build_course() -> void:
	course_pilot.seed = seed_value ^ 0x53746172
	course.clear()
	course.append({"t": -6.0, "p": Vector2(270, 790)})
	course.append({"t": 0.0, "p": Vector2(270, 790)})
	_extend_course(1200.0)

func _extend_course(until_time: float) -> void:
	# Generate only as required. The same seed and independent RNG reproduce
	# the exact path after save/restore, without consuming draft/combat RNG.
	var pilot := course_pilot
	var arrival: float = float(course[-1].t)
	var previous: Vector2 = course[-1].p
	while arrival < until_time:
		var movement: float = float(Catalog.ship(ship_id).movement) if movement_version >= 4 else 1.0
		arrival += (pilot.randf_range(1.65, 2.8) / movement if movement_version >= 4 else (pilot.randf_range(2.2, 4.0) if movement_version >= 3 else pilot.randf_range(3.8, 7.5)))
		var target: Vector2
		if movement_version >= 4:
			target = previous + Vector2(pilot.randf_range(-245, 245), pilot.randf_range(-115, 115))
		elif movement_version >= 3:
			target = previous + Vector2(pilot.randf_range(-220, 220), pilot.randf_range(-72, 72))
		else:
			target = previous + Vector2(pilot.randf_range(-115, 115), pilot.randf_range(-20, 20))
		if pilot.randf() < (0.05 if movement_version >= 4 else (0.10 if movement_version >= 3 else 0.24)):
			target = previous + Vector2(pilot.randf_range(-18, 18), pilot.randf_range(-8, 8))
		target.x = clampf(target.x, 80 if movement_version >= 4 else (100 if movement_version >= 3 else 125), 460 if movement_version >= 4 else (440 if movement_version >= 3 else 415))
		target.y = clampf(target.y, 610 if movement_version >= 4 else (665 if movement_version >= 3 else 755), 835 if movement_version >= 4 else (815 if movement_version >= 3 else 810))
		course.append({"t": arrival, "p": target})
		previous = target

func ship_position(at: float = -1.0) -> Vector2:
	if at < 0.0:
		at = time
	# Keep an old suspended flight's original trajectory; all new flights use the new pilot.
	if movement_version == 1:
		return Vector2(WIDTH * 0.5 + sin(at * TAU / 6.0) * WIDTH * 0.30, 790.0)
	# World 4 and endless can pass the old 1200-second course boundary.
	# Extend before the interpolation lookahead reaches the final segment.
	if at >= float(course[course.size() - 2].t):
		_extend_course(at + 45.0)
	# Binary search avoids re-scanning the growing multi-world course for every projectile.
	var lo := 1
	var hi := course.size() - 2
	while lo < hi:
		var mid := (lo + hi) / 2
		if at > float(course[mid + 1].t):
			lo = mid + 1
		else:
			hi = mid
	var index := lo
	var current: Dictionary = course[index]
	var next: Dictionary = course[index + 1]
	var duration: float = next.t - current.t
	var weight := clampf((at - current.t) / duration, 0, 1)
	var start: Vector2 = current.p
	var end: Vector2 = next.p
	var p0: Vector2 = course[index - 1].p
	var p3: Vector2 = course[mini(index + 2, course.size() - 1)].p
	var velocity0: Vector2 = (end - p0) / float(next.t - course[index - 1].t)
	var velocity1: Vector2 = (p3 - start) / float(course[mini(index + 2, course.size() - 1)].t - current.t)
	# Cubic Bezier is equivalent to Hermite until the control points reach
	# the safety envelope. Keeping handles within it prevents overshooting
	# the gameplay boundary, without snapping the ship or changing old saves.
	var u := weight
	if movement_version >= 4:
		var handle1: Vector2 = start + velocity0 * duration / 3.0
		var handle2: Vector2 = end - velocity1 * duration / 3.0
		handle1.x = clampf(handle1.x, 75.0, 465.0)
		handle2.x = clampf(handle2.x, 75.0, 465.0)
		handle1.y = clampf(handle1.y, 600.0, 850.0)
		handle2.y = clampf(handle2.y, 600.0, 850.0)
		return start * pow(1.0-u, 3) + 3.0 * handle1 * pow(1.0-u, 2) * u + 3.0 * handle2 * (1.0-u) * u*u + end * u*u*u
	return (2*u*u*u - 3*u*u + 1) * start + (u*u*u - 2*u*u + u) * velocity0 * duration + (-2*u*u*u + 3*u*u) * end + (u*u*u - u*u) * velocity1 * duration

func ship_velocity(at: float = -1.0) -> Vector2:
	if at < 0.0:
		at = time
	return (ship_position(at + 0.025) - ship_position(maxf(0, at - 0.025))) / 0.05

func configure_first_flight(reward_eligible: bool) -> void:
	intro_run = true
	intro_scripted = true
	intro_campaign_waves = true
	intro_reward_eligible = reward_eligible
	rerolls_left = 0
	banishes_left = 0
	skips_left = 0

func intro_boss_enraged() -> bool:
	if not intro_run or not boss_spawned:
		return false
	var core := _boss_core()
	return not core.is_empty() and float(core.hp) <= float(core.max_hp) * 0.5

func _shield_flight(amount: float) -> void:
	if tech.is_empty() or ("capacitor_bank" not in tech.owned and "resonance" not in tech.owned):
		shield = minf(max_shield,shield+amount)
	else:
		Tech.shield_gain(self,amount)

func _repair_flight(amount: float) -> void:
	if not tech.is_empty() and "relay" in tech.owned and hull+amount>max_hull:
		var excess := hull+amount-max_hull
		_shield_flight(excess*0.5)
		Tech.count(tech,"relay",Tech.charge(tech,"relay",excess,2.0))
	hull = minf(max_hull,hull+amount)

func step() -> void:
	if not pending_build_choices.is_empty():
		_auto_resolve_build_choices()
	if ended or intro_aegis_prompt or stage_transition_queued or secret_intro_pending or not intermission_step.is_empty() or not merchant_state.is_empty() or not cards.is_empty():
		return
	# The Daily UTC day is assigned after Sim.new(). Restore its original
	# first-formation clock before the first combat tick, rather than the
	# 12-second regular-flight opener introduced in PR #46.
	if tick == 0 and stage == 1 and difficulty == "normal" and not daily_day.is_empty():
		next_encounter_at = 55.0 + float(seed_value % 23)
	tick += 1
	time = tick * DT
	var recharge_step := DT * (1.20 if daredevil_active() else 1.0)
	for key in cooldowns:
		cooldowns[key] = maxf(0.0, cooldowns[key] - recharge_step)
	aegis_left = maxf(0.0, aegis_left - DT)
	overdrive_left = maxf(0.0, overdrive_left - DT)
	chrono_left = maxf(0.0, chrono_left - DT)
	ace_chain_left = maxf(0.0, ace_chain_left - DT)
	if ace_chain_left <= 0.0:
		ace_chain = 0
	hunter_mark_left = maxf(0.0, hunter_mark_left - DT)
	hunter_mark_cooldown = maxf(0.0, hunter_mark_cooldown - DT)
	for timer in ["aftercast_left", "emp_left", "barrier_left", "focus_left", "decoy_left", "jammer_left", "salvage_left", "corrosion_left", "heat_left", "gravity_left"]:
		set(timer, maxf(0.0, float(get(timer)) - DT))
	if corrosion_left > 0.0:
		var corrosion_damage := DT * 1.4 * stage_damage_scale() * enemy_damage_multiplier() * stage_risk * stage_defense
		corrosion_damage *= status_damage_multiplier()
		if aegis_left > 0.0:
			# Aegis is full immunity: it stops the corrosion tick like any other hit.
			prevented += corrosion_damage
		else:
			hull = maxf(0.0, hull - corrosion_damage * hull_damage_multiplier())
			if not tech.is_empty(): tech.reset = tick
			damage_taken.corrosion += corrosion_damage
			if hull <= 0.0 and not _try_second_wind():
				ended = true
				_log("Hull lost to corrosion")
				return
			_try_emergency_field()
	if mend_left > 0.0:
		_repair_flight(mend_rate * minf(DT, mend_left))
		mend_left = maxf(0.0, mend_left - DT)
	# Rank 2 of the permanent Hangar repair line is a meaningful milestone.
	# No-Hangar Hard/Insane progression gates remain completely unchanged.
	var repair_rate: float = upgrades.repair_bots * 0.15 + meta.repair * (0.20 if meta.repair >= 2 else 0.15) + (0.25 if ship_id == "haven" else 0.0)
	if rank_at("repair_bots", 5): repair_rate += 0.35
	if rank_at("repair_bots", 10): repair_rate += 0.70
	if passive_link_active("field_recovery"): repair_rate *= 1.40
	if engine_tier("salvage_carrier") >= 1: repair_rate *= 1.06
	_repair_flight(repair_rate * DT)
	if shield_offline > 0.0:
		shield_offline = maxf(0.0, shield_offline - DT)
	else:
		var recharge: float = (1.5 + upgrades.regen * 0.35 + meta.regen * (0.30 if meta.regen >= 2 else 0.25) + (0.8 if pilot_id == "engineer" else 0.0)) * DT
		if rank_at("regen", 5): recharge += 0.55 * DT
		if rank_at("regen", 10): recharge += 1.0 * DT
		if passive_link_active("shield_cycle"): recharge *= 1.40
		if engine_tier("fortress_reactor") >= 1: recharge *= 1.05
		if synergy_active("fortress"):
			recharge *= 1.60
		if _has_prototype("bastion_lattice"):
			recharge *= 1.85
		_shield_flight(recharge)
	_engineer_service_window()
	for effect in effects:
		effect.life -= DT
	effects = effects.filter(func(e): return e.life > 0.0)
	if intro_run:
		FirstFlight.spawn(self)
	else:
		_spawn_campaign_encounters()
	if secret_intro_pending:
		return
	_update_enemies()
	if secret_entered:
		_update_archive_attack()
		if ended:
			return
	_update_charges()
	_update_support()
	_update_build_engines()
	_update_weapons()
	_update_bullets()
	_update_shots()
	if not tech.is_empty():
		Tech.update(self)
	if intro_run:
		FirstFlight.after_step(self)
		return
	# A defeated boss pauses the run for an explicit player-controlled celebration.
	if pending_levels > 0 and not ended and not stage_transition_queued:
		_offer_cards()

func _spawn_campaign_encounters() -> void:
	if challenge.get("kind") == "gauntlet": return
	if challenge.is_empty(): _update_signal()
	wave_drift += DT * (spawn_flow() - 1.0)
	if not boss_spawned and wave_elapsed() >= (HiddenSector.BOSS_AT if secret_entered else float(content.boss_at)):
		_spawn_boss()
		if secret_intro_pending:
			return
	if not boss_spawned:
		_spawn_regular_waves()
	if not secret_entered and wave_now() >= next_hazard and not boss_spawned:
		_spawn_hazard()
		next_hazard = wave_now() + rng.randf_range(15.0, 23.0)
	if merchant_enabled and merchant_state.is_empty() and not boss_spawned and stage in [2, 3] and wave_now() >= merchant_next_at:
		_try_merchant_signal()
	if not boss_spawned and not rival_spawned and not rival_record.is_empty() and stage == rival_stage and wave_elapsed() >= rival_spawn_at and merchant_state.is_empty() and signal_status not in ["offer", "cast", "courier"]:
		# A live decision/coordinate countdown wins over an incoming rival.
		# The rival clock stays due and is retried when the interaction clears.
		_try_spawn_rival()
	if not secret_entered and wave_now() >= next_encounter_at and not boss_spawned:
		_spawn_encounter()
		if campaign_choreography_active():
			next_encounter_at = wave_now() + 22.0 + float(posmod(seed_value + encounter_index * 11, 7))
		else:
			next_encounter_at = wave_now() + (35.0 + float((seed_value + encounter_index * 11) % 9) if _regular_world1_opening() else 66.0 + float((seed_value + encounter_index * 11) % 23))

func _spawn_regular_waves() -> void:
	if wave_now() >= next_spawn:
		_spawn_enemy()
		var pace := maxf(0.55, 1.65 - wave_elapsed() / 260.0)
		next_spawn = wave_now() + pace * _spawn_rhythm_factor() / (float(stage_spec().spawn_scale) * enemy_cadence_scale() * stage_risk)
		if _uses_spawn_rhythm():
			spawn_rhythm_slot += 1
	if _uses_world1_opening():
		_spawn_opening_scout_screen()
		if wave_now() >= next_pressure_wave_at:
			_spawn_world1_pressure()
			next_pressure_wave_at = wave_now() + 7.5

func threat_scale() -> float:
	# Insane combat threat is 25% greater than its former 1.6 value.
	# Do not increase spawn count with it: extra kills grant extra XP.
	return {"normal": 1.0, "hard": 1.25, "insane": 2.0}[difficulty]

func enemy_cadence_scale() -> float:
	# Preserve previous spawn frequency so tougher Insane enemies cannot be
	# farmed for additional XP. Carrier launches keep this rate as well.
	return {"normal": 1.0, "hard": 1.25, "insane": 1.6}[difficulty]

func enemy_fire_scale() -> float:
	# Insane fires 25% more ordinary projectiles than before (2.0 vs 1.6),
	# without increasing the number of XP-bearing enemies.
	return {"normal": 1.0, "hard": 1.25, "insane": 2.0}[difficulty]

func boss_projectile_rate_multiplier() -> float:
	# Every boss fires more often. Hard and Insane add boss-specific pressure
	# beyond ordinary enemy fire; minion launches and heavy charge timers stay
	# unchanged, preserving their independently readable counterplay.
	return {"normal": 1.08, "hard": 1.15, "insane": 1.40}[difficulty]

func boss_health_pressure() -> float:
	# Regular enemies retain their existing difficulty health curve.
	# Advanced bosses get a steeper, *separate* difficulty multiplier,
	# and their targetable modules receive exactly the same factor.
	# W1 Hard/Insane already have massive authored opener multipliers, so
	# keep its extra pressure restrained; later bosses carry the escalation.
	if stage == 1:
		return {"normal": 1.10, "hard": 1.12, "insane": 1.35}[difficulty]
	if stage == 2:
		return {"normal": 1.18, "hard": 1.34, "insane": 1.55}[difficulty]
	# The Foundry should be a meaningful second hurdle: make its core and
	# cooling vents tougher, including the reconfigured phase objectives.
	if stage == 3 and difficulty == "normal" and daily_day.is_empty():
		return 1.30 * NORMAL_WORLD3_BOSS_HEALTH_FACTOR
	return {"normal": 1.30, "hard": 1.55, "insane": 1.85}[difficulty]

func boss_projectile_damage_multiplier() -> float:
	# Boss-only threat. Applies to all five bosses' volleys, missiles,
	# stage-three slag and clearly warned heavy beams; no new enemy XP,
	# extra spawn count or faster warning timers.
	return float({"normal": 1.85, "hard": 1.95, "insane": 2.05}[difficulty]) * crucible_attack_factor()

# Health, not elapsed time, controls the heat buildup. Only new attacks
# receive the multiplier: existing projectiles and telegraphed beams retain
# their original damage. The value is derived from saved core HP, not a clock.
func crucible_attack_factor() -> float:
	if stage != 3 or difficulty != "normal" or not daily_day.is_empty() or secret_entered or not boss_spawned:
		return 1.0
	var core := _boss_core()
	if core.is_empty() or str(core.kind) != "boss3" or float(core.max_hp) <= 0.0:
		return 1.0
	var hp: float = float(core.hp)
	var maximum: float = float(core.max_hp)
	if hp <= maximum * 0.10 + 0.01:
		return 1.40
	if hp <= maximum * 0.30 + 0.01:
		return 1.25
	if hp <= maximum * 0.65 + 0.01:
		return 1.10
	return 1.0

func is_pressure_shooter(kind: String) -> bool:
	# This group shoots ordinary projectile patterns, not additional
	# XP-bearing minions, mines, heavy charge lanes or boss volleys.
	return kind in [
		"gunship", "shieldguard", "ion_frigate", "corroder",
		"disruptor", "arc_spire", "forge_turret", "gravity_sentinel"
	]

func shooter_health_pressure(kind: String) -> float:
	# Only slower ranged shooters in Worlds 2+ get HP. Keep World 1 and
	# hazard/boss/beam ecology unchanged for accessible first-run learning.
	if stage <= 1 or not is_pressure_shooter(kind):
		return 1.0
	if stage == 2:
		return {"normal":1.12, "hard":1.16, "insane":1.20}[difficulty]
	return {"normal":1.15, "hard":1.20, "insane":1.25}[difficulty]

func shooter_first_fire_window(kind: String) -> Vector2:
	# Normal World 1 keeps the original initial fire window; special wing
	# arrivals have an explicit, readable first shot timer of their own.
	# A surviving shooter should get a chance to reveal its projectile
	# pattern before the auto-weapons erase it. A shorter *first* timer
	# does not accelerate the ongoing fire interval or increase XP.
	if stage <= 1 or not is_pressure_shooter(kind):
		return Vector2(1.0, 3.0)
	return Vector2(0.95, 1.80) if stage == 2 else Vector2(0.85, 1.65)

func projectile_interval_factor(kind: String) -> float:
	# v1.1: a little more *ordinary gunfire*, with the bigger increase in
	# the relatively quiet first world. Higher worlds already have a stage
	# fire-rate multiplier. Do not create extra XP-bearing minions, extra
	# mine/slag hazards, or shorten the heavy-beam warning/interval.
	if kind in ["carrier", "echo_carrier", "minelayer", "slag_bomber"]:
		return 1.0
	if kind.begins_with("boss"):
		return 0.95  # ~5% more boss projectile fans
	if kind == "missile_bomber":
		return 0.96  # Ordnance is harder to clear than ordinary shots
	return 0.92 if stage == 1 else 0.94  # ~9% W1, ~6% W2+

# Harvester pressure rises during a prolonged opening boss fight on the
# progression difficulties. It is independent of Hangar state, does not
# create extra enemies or XP, and leaves Normal untouched. Faster builds
# can end the fight before the later volleys escalate.
func opener_boss_enrage() -> float:
	if intro_run:
		return 0.72 if intro_boss_enraged() else 0.48
	if stage != 1 or difficulty == "normal" or not boss_spawned:
		return 1.0
	var elapsed := maxf(0.0, time - boss_spawn_time - 20.0)
	# Long defensive stall builds should not indefinitely out-heal the
	# advanced opening boss. Well-upgraded offense can beat this timer.
	return 1.0 + minf(6.0, elapsed / (25.0 if difficulty == "hard" else 20.0))

func stage_spec() -> Dictionary:
	if intro_run:
		return FirstFlight.SECTOR
	if secret_entered:
		return HiddenSector.SPEC
	if stage <= int(content.stage_count):
		return content.stages[clampi(stage - 1, 0, content.stages.size() - 1)]
	if int(endless_stage_spec.get("_stage", -1)) != stage:
		var depth := stage - int(content.stage_count)
		var template: Dictionary = content.stages[(stage - 1) % int(content.stage_count)]
		var baseline: Dictionary = content.stages[int(content.stage_count) - 1]
		endless_stage_spec = template.duplicate(true)
		endless_stage_spec._stage = stage
		endless_stage_spec.id = "endless_%d" % stage
		endless_stage_spec.name = "ENDLESS %d · %s" % [depth, template.name]
		endless_stage_spec.subtitle = "Escalation sector"
		endless_stage_spec.boss_name = "%s Ascendant" % template.boss_name
		# Endless should eventually overcome a finished build. Increase pressure
		# more than durability, without increasing the XP-bearing spawn budget
		# beyond the existing curve or shortening heavy-beam telegraphs.
		endless_stage_spec.boss_hp = float(baseline.boss_hp) * pow(1.55, depth)
		endless_stage_spec.health_scale = float(baseline.health_scale) * pow(1.35, depth)
		endless_stage_spec.damage_scale = float(baseline.damage_scale) * pow(1.35, depth)
		endless_stage_spec.spawn_scale = float(baseline.spawn_scale) * pow(1.08, depth)
		endless_stage_spec.fire_scale = float(baseline.fire_scale) * pow(1.12, depth)
		endless_stage_spec.module_scale = float(baseline.module_scale) * pow(1.48, depth)
		endless_stage_spec.transition = "ENDLESS %d" % (depth + 1)
		endless_stage_spec.reward_label = "ENDLESS RUN · BONUS %d" % depth
	return endless_stage_spec

func boss_name() -> String:
	return str(stage_spec().boss_name)

func stage_name() -> String:
	return str(stage_spec().name)

func stage_count() -> int:
	if intro_run:
		return 1
	if secret_entered:
		return HiddenSector.WORLD
	return maxi(int(content.stage_count), stage + 1) if endless_enabled else int(content.stage_count)

func enable_endless() -> bool:
	if not challenge.is_empty(): return false
	if secret_entered or endless_enabled or stage != int(content.stage_count) or not stage_transition_queued or stage_clears != stage:
		return false
	endless_enabled = true
	_log("Endless unlocked: keeping the existing build")
	return true

func claim_endless() -> bool:
	if not endless_enabled or not stage_transition_queued or stage_clears != stage:
		return false
	stage_transition_queued = false
	ended = true
	won = true
	_log("Endless victory claimed after world %d" % stage)
	return true

func campaign_choreography_active() -> bool:
	return campaign_choreography_version >= 1 and not intro_run and daily_day.is_empty() and not secret_entered and stage in [1, 2, 3, 4]

func _regular_world1_opening() -> bool:
	# Daily keeps its historical World 1 timing, encounter formation and
	# crowd limit. Hidden sectors and Endless never use the new opener.
	return not intro_run and stage == 1 and difficulty == "normal" and daily_day.is_empty()

func _uses_world1_opening() -> bool:
	return intro_campaign_waves or _regular_world1_opening()

func _enemy_limit() -> int:
	# Normal regular World 1 has a bounded crowd; Dailies retain the
	# original 20-enemy limit used by the fixed UTC challenge. Tougher
	# ships stay on screen longer, so the cap grows with them.
	if _uses_world1_opening():
		return 11
	return mini(55, 20 + (stage - 1) * 5)

## Seconds into the current world on the adaptive spawn clock.
func wave_now() -> float:
	return time + wave_drift

func wave_elapsed() -> float:
	return wave_now() - stage_start

## How fast the spawn schedule advances this tick (see wave_drift).
## The field target is 30% of the crowd cap: at or below a third of that the
## schedule runs at FLOW_FAST, at the target and above it runs at real
## speed. A crowded field never slows arrivals: that would rescue a player
## who is falling behind and flatten the difficulty.
func spawn_flow() -> float:
	if secret_entered or boss_spawned:
		return 1.0
	# World 1's scripted opener (scouts, warning, first formation) keeps its beats.
	if not world1_opening_phase().is_empty():
		return 1.0
	var target: float = maxf(2.0, float(_enemy_limit()) * 0.30)
	var count := float(_crowd_count())
	var flow: float
	if count <= target * 0.35:
		flow = FLOW_FAST
	elif count <= target:
		flow = lerpf(FLOW_FAST, 1.0, (count - target * 0.35) / (target * 0.65))
	else:
		flow = 1.0
	if stage >= 2:
		var opened := time - stage_start
		if opened < OPENING_RAMP:
			flow = minf(flow, lerpf(OPENING_FLOW, 1.0, opened / OPENING_RAMP))
	return flow

func _has_mutation(id: String) -> bool:
	return id in mutations

func _weapon_has_mutation(weapon: String) -> bool:
	for id in mutations:
		if str(Catalog.mutation(str(id)).get("requires", "")) == weapon:
			return true
	return false

func _install_mutation(id: String) -> bool:
	var spec: Dictionary = Catalog.mutation(id)
	if spec.is_empty() or not mutations.is_empty() or int(upgrades.get(str(spec.requires), 0)) <= 0 or artifact_id == "drone_armada" or (not daily_day.is_empty() and id not in DAILY_ORIGINAL_MUTATIONS):
		return false
	var lab_only := Tech.LAB.any(func(m): return m.id == id)
	if lab_only:
		if not Tech.available(self): return false
		tech.mutation = id
	mutations.append(id)
	upgrades[id] = 1
	effects.append({"kind":"mutation-installed", "mutation":id, "p":ship_position(), "life":1.15, "max_life":1.15, "born":tick})
	_log("WEAPON MUTATED - " + str(spec.name))
	return true

# A rare mutation looks special when it actually does something, not simply
# while it is installed. The highlight never changes damage or combat RNG.
func _mutation_feedback(id: String, position: Vector2) -> void:
	if tick < mutation_feedback_next_tick:
		return
	mutation_feedback_next_tick = tick + 90
	effects.append({"kind":"mutation-proc", "mutation":id, "p":position, "life":0.82, "max_life":0.82, "born":tick})

func _apply_mutation_cost(id: String) -> void:
	var item: Dictionary = Catalog.mutation(id)
	if item.is_empty():
		return
	max_hull *= float(item.get("hull_factor", 1.0))
	hull = minf(max_hull, hull)
	max_shield *= float(item.get("shield_factor", 1.0))
	shield = minf(max_shield, shield)

func world1_opening_phase() -> String:
	if not _uses_world1_opening():
		return ""
	var elapsed: float = time - stage_start
	if elapsed < 8.0: return "scouts"
	if elapsed < 12.0: return "warning"
	if elapsed < 18.0: return "formation"
	if elapsed < 21.0: return "recovery"
	if elapsed < 30.0: return "counterattack"
	return ""

func enable_merchant() -> bool:
	if not daily_day.is_empty() or merchant_enabled or ended:
		return false
	merchant_enabled = true
	if stage in [2,3]:
		_schedule_merchant()
	return true

func _schedule_merchant() -> void:
	merchant_next_at = 1000000000.0
	if not merchant_enabled or not daily_day.is_empty() or merchant_visits >= 2 or stage not in [2,3] or stage in merchant_seen_stages:
		return
	# Independent seed math; never touch combat/draft RNG to decide visits.
	if posmod(seed_value * 13 + stage * 47, 100) < 62:
		merchant_next_at = stage_start + 65.0 + float(posmod(seed_value + stage * 29, 20))

func _make_merchant_offers() -> Array:
	var result: Array = []
	var available: Array = _market_offers()
	if not available.is_empty():
		var item: Dictionary = available[posmod(seed_value + stage * 17, available.size())]
		result.append({"id":"mutation:" + str(item.id), "name":"EXOTIC · " + str(item.name), "gain":str(item.description), "cost":str(item.market_cost), "tag":"ILLEGAL TECH"})
	if merchant_pact_power <= 0.0:
		result.append({"id":"pact", "name":"Hot Reactor", "gain":"+35% automatic weapon damage for the rest of this flight.", "cost":"Give up 22% maximum shield capacity this flight.", "tag":"HULL PACT"})
	var old_slot := ""
	for id in active_slots:
		if str(id) != str(Catalog.ship(ship_id).signature) and fusion_spec(str(id)).is_empty():
			old_slot = str(id)
			break
	if not old_slot.is_empty():
		var new_id := ""
		for candidate in ["emp","deflector","flak","jammer","overdrive","decoy","barrier"]:
			if candidate not in active_slots and int(upgrades.get(candidate,0)) == 0 and fusion_spec(candidate).is_empty():
				new_id = candidate
				break
		if not new_id.is_empty():
			result.append({"id":"exchange:" + old_slot + ":" + new_id, "name":"Ability Exchange", "gain":"Replace %s with %s at rank 1; no extra ability slot." % [str(content.abilities[old_slot].name), str(content.abilities[new_id].name)], "cost":"Surrender every invested rank in %s." % str(content.abilities[old_slot].name), "tag":"UNLICENSED SWAP"})
	if hull < max_hull * 0.90 or shield < max_shield * 0.75:
		result.append({"id":"repair", "name":"Field Salvage", "gain":"Repair 40% of max hull and refill 30% of max shield.", "cost":"Spend 8 Cores already earned during this flight (no future credit).", "tag":"SALVAGE"})
	result.append({"id":"sell_hull", "name":"Wreckage Contract", "gain":"Bank 16 bonus Cores for the flight's final payout.", "cost":"Give up 18% of maximum hull capacity this flight.", "tag":"SALVAGE PACT"})
	var extra := Tech.extra(self,"merchant")
	if extra!="":
		var info: Array = Tech.PARTS[extra]
		result.push_front({"id":"tech:"+extra,"name":info[0],"gain":info[1],"cost":"Uses this visit’s one deal. No Cores required.","tag":"FLIGHT TECH"})
	return result

func _try_merchant_signal() -> bool:
	if not merchant_enabled or not daily_day.is_empty() or not merchant_state.is_empty() or merchant_visits >= 2 or stage not in [2,3] or stage in merchant_seen_stages or boss_spawned or wave_now() < merchant_next_at:
		return false
	# Never interrupt a countdown or cover another required decision. Keep
	# merchant_next_at pending so the hail can happen once the event clears.
	if signal_status in ["offer", "cast", "courier"] or rival_intro_pending or rival_retire_pending or secret_intro_pending or not cards.is_empty():
		return false
	# Don't stack a trading interlude on a nemesis, heavy warning, or boss.
	if _crowd_count() >= _enemy_limit() - 7 or not charges.is_empty() or enemies.any(func(e): return bool(e.get("rival", false))):
		return false
	merchant_offers = _make_merchant_offers()
	merchant_seen_stages.append(stage)
	merchant_visits += 1
	merchant_next_at = 1000000000.0
	merchant_selected = ""
	merchant_state = "signal"
	_log("TRADER - a trader is calling")
	return true

func merchant_hail() -> bool:
	if merchant_state != "signal":
		return false
	merchant_state = "shop"
	return true

func merchant_preview(id: String) -> bool:
	if merchant_state != "shop" or not merchant_offers.any(func(offer): return str(offer.id) == id):
		return false
	merchant_selected = id
	merchant_state = "confirm"
	return true

func merchant_back() -> bool:
	if merchant_state != "confirm":
		return false
	merchant_state = "shop"
	merchant_selected = ""
	return true

func merchant_offer_spec(id: String) -> Dictionary:
	for offer in merchant_offers:
		if str(offer.id) == id:
			return offer
	return {}

func merchant_can_afford(id: String) -> bool:
	if id.begins_with("tech:"):
		return not merchant_offer_spec(id).is_empty() and Tech.available(self) and tech.owned.size()<Tech.limit(self) and id.substr(5) not in tech.owned
	if id.begins_with("mutation:"):
		var mutation: Dictionary = Catalog.mutation(id.trim_prefix("mutation:"))
		return not mutation.is_empty() and mutations.is_empty() and artifact_id != "drone_armada" and int(upgrades.get(str(mutation.requires),0)) > 0
	if id == "pact":
		return merchant_pact_power <= 0.0
	if id == "sell_hull":
		return max_hull > 35.0
	if id == "repair":
		return choice_cores + bonus_cores >= 8
	if id.begins_with("exchange:"):
		var old_id: String = id.get_slice(":",1)
		var new_id: String = id.get_slice(":",2)
		return old_id in active_slots and old_id != str(Catalog.ship(ship_id).signature) and fusion_spec(old_id).is_empty() and int(upgrades.get(new_id,0)) == 0 and new_id not in active_slots and new_id in Catalog.ABILITIES
	return false

func merchant_accept() -> bool:
	if merchant_state != "confirm" or merchant_selected.is_empty() or merchant_offer_spec(merchant_selected).is_empty() or not merchant_can_afford(merchant_selected):
		return false
	var chosen: String = merchant_selected
	match chosen:
		"pact":
			max_shield *= 0.78
			shield = minf(shield,max_shield)
			merchant_pact_power = 0.35
		"repair":
			var remaining := 8
			var from_bounty: int = mini(remaining,bonus_cores)
			bonus_cores -= from_bounty
			remaining -= from_bounty
			choice_cores -= remaining
			hull = minf(max_hull,hull + max_hull * 0.40)
			shield = minf(max_shield,shield + max_shield * 0.30)
		"sell_hull":
			max_hull *= 0.82
			hull = minf(max_hull,hull)
			choice_cores += 16
		_:
			if chosen.begins_with("tech:"):
				if not Tech.install(self,chosen.substr(5)): return false
			elif chosen.begins_with("mutation:"):
				var mutation_id: String = chosen.trim_prefix("mutation:")
				if not _install_mutation(mutation_id):
					return false
				_apply_mutation_cost(mutation_id)
			elif chosen.begins_with("exchange:"):
				var old_id: String = chosen.get_slice(":",1)
				var new_id: String = chosen.get_slice(":",2)
				var slot_index: int = active_slots.find(old_id)
				if slot_index < 0:
					return false
				upgrades[old_id] = 0
				upgrades[new_id] = 1
				active_slots[slot_index] = new_id
				cooldowns[new_id] = 0.0
				cooldown_totals[new_id] = float(content.abilities[new_id].cooldown)
			else:
				return false
	merchant_trade_count += 1
	merchant_trade_log.append(chosen)
	# Preserve the confirmation receipt as a saveable, paused interaction.
	# Leaving and returning to the app must show the completed trade, not
	# silently resume combat or permit a second payment.
	merchant_state = "receipt"
	merchant_selected = ""
	merchant_offers.clear()
	_log("DEAL DONE - " + chosen)
	return true

func merchant_acknowledge_receipt() -> bool:
	if merchant_state != "receipt":
		return false
	merchant_state = ""
	return true

func merchant_leave() -> bool:
	if merchant_state not in ["signal","shop","confirm"]:
		return false
	merchant_state = ""
	merchant_selected = ""
	merchant_offers.clear()
	_log("Trader ignored")
	return true

func _market_offers() -> Array:
	if not mutations.is_empty() or artifact_id == "drone_armada":
		return []
	var offers: Array = []
	for mutation in Catalog.MUTATIONS:
		if not daily_day.is_empty() and str(mutation.id) not in DAILY_ORIGINAL_MUTATIONS:
			continue
		if int(upgrades.get(str(mutation.requires), 0)) > 0:
			offers.append(mutation)
	return offers

func _has_prototype(id: String) -> bool:
	return id in prototypes

func fusion_spec(id: String) -> Dictionary:
	for fusion in content.fusions:
		if str(fusion.id) == id:
			return fusion
	return {}

func fused_into(id: String) -> String:
	for fusion in content.fusions:
		if str(fusion.id) in active_slots and id in fusion.parts:
			return str(fusion.id)
	return ""

func stage_damage_scale() -> float:
	var scale: float = float(stage_spec().get("damage_scale", 1.0))
	# The Archive spec had no damage scale, leaving its boss attacks far
	# below the 4.2x Citadel baseline. Only the new boss version changes.
	if secret_entered and boss_spawned and archive_challenge_version >= 4:
		scale = 4.2
	# Each warp is followed by new status effects and stronger enemies. Ease
	# players into those mechanics without handing out extra kills or XP.
	# The encounter reaches its full authored damage well before the boss.
	if stage in [2, 3, 4] and not boss_spawned:
		var entry_factor := 0.75 if stage == 2 else (0.82 if stage == 3 else 0.65)
		var full_at := 155.0 if stage == 2 else (170.0 if stage == 3 else 195.0)
		var ramp: float = clampf((wave_elapsed() - 25.0) / (full_at - 25.0), 0.0, 1.0)
		scale *= lerpf(entry_factor, 1.0, ramp)
	return scale

# Later worlds trade slightly less enemy durability for more dangerous hits.
# World 1 and endless are untouched to protect the opening progression gate.
func enemy_health_multiplier() -> float:
	return 0.90 if stage in [2, 3, 4] else 1.0

## Ordinary enemies in Worlds 2-4, per difficulty. Normal: 6% more health,
## which brought mid-Hangar campaign wins from 66% to 55% (target 40-60%)
## with max Hangar at 84%. Hard and Insane share Normal's tougher waves, so
## their enemies get a little less health there. Bosses and World 1 are
## unaffected.
func advanced_wave_health() -> float:
	if stage not in [2, 3, 4]:
		return 1.0
	# The regular Normal World 2 wall was steeper than Worlds 3 and 4.
	# Leave Daily, boss HP and boss-spawned escorts, World 1 and the harder difficulties untouched.
	if difficulty == "normal" and daily_day.is_empty():
		if stage == 2:
			return NORMAL_WORLD2_WAVE_HEALTH * (NORMAL_WORLD2_WAVE_REBALANCE if campaign_choreography_version >= 3 and not boss_spawned else 1.0)
		if stage == 3:
			return NORMAL_WORLD3_WAVE_HEALTH * (NORMAL_WORLD3_WAVE_REBALANCE if campaign_choreography_version >= 3 and not boss_spawned else 1.0)
	return {"normal": 1.06, "hard": 0.85, "insane": 0.85}[difficulty]

func enemy_damage_multiplier() -> float:
	return 1.05 if stage in [2, 3, 4] else 1.0

func passive_bonus(id: String, per_rank: float, at_five: float, at_ten: float) -> float:
	return int(upgrades.get(id, 0)) * per_rank + (at_five if rank_at(id, 5) else 0.0) + (at_ten if rank_at(id, 10) else 0.0)

func status_damage_multiplier() -> float:
	# Insulation now resists damaging status attacks as well as reducing
	# their duration. Rank 5: 7% resisted; rank 10: 15% resisted.
	var factor := 1.0 - passive_bonus("insulation", 0.008, 0.03, 0.04)
	# Vanguard veteran systems also harden against the World 2+ status
	# barrage (ion, corrosion, disrupt, heat, gravity, void) that killed it.
	if ship_id == "vanguard":
		factor *= 1.0 - [0.0, 0.10, 0.15, 0.20][clampi(stage_clears, 0, 3)]
	return factor

func status_duration_scale() -> float:
	return (1.0 - passive_bonus("insulation", 0.03, 0.10, 0.10)) * (1.0 - meta.hazard_seals * 0.05)

func _source_active(id: String) -> bool:
	if id in active_slots:
		return true
	for fusion in content.fusions:
		if str(fusion.id) in active_slots and id in fusion.parts:
			return true
	return false

const FUSION_RANK := 5

func fusion_target(id: String) -> String:
	# Preview only a pick that will actually complete a rank-5 pair.
	var current := int(upgrades.get(id, 0))
	var after_pick := current + rank_gain({"tag": "ABILITY", "max": 10}, current)
	for fusion in content.fusions:
		if id in fusion.parts:
			if _new_build_decisions() and str(fusion.id) in fusion_declined:
				continue
			var other: String = str(fusion.parts[1]) if str(fusion.parts[0]) == id else str(fusion.parts[0])
			if id in active_slots and other in active_slots and after_pick >= FUSION_RANK and int(upgrades[other]) >= FUSION_RANK:
				return str(fusion.id)
	return ""

func fusion_hint(id: String) -> String:
	var target := fusion_target(id)
	if target.is_empty(): return ""
	var spec := fusion_spec(target)
	return str(spec.name) + ": " + str(spec.description) + " (frees one slot)"

func _new_build_decisions() -> bool:
	return build_choices_active and stage >= 2 and daily_day.is_empty() and artifact_id != "drone_armada"

func evolution_id(weapon: String) -> String:
	return str(weapon_evolutions.get(weapon, "")) if _new_build_decisions() else ""

func _queue_weapon_evolutions() -> void:
	if not _new_build_decisions():
		return
	for weapon in ["pulse", "seeker", "arc", "lance"]:
		if int(upgrades.get(weapon, 0)) < 5 or weapon_evolutions.has(weapon):
			continue
		if not pending_build_choices.any(func(c): return str(c.kind) == "evolution" and str(c.id) == weapon):
			pending_build_choices.append({"kind":"evolution", "id":weapon})
			for option in content.weapon_evolutions.get(weapon, []):
				codex_seen["evolution:" + str(option.id)] = true

func _fusion_is_eligible(id: String) -> bool:
	var spec: Dictionary = fusion_spec(id)
	return not spec.is_empty() and str(spec.parts[0]) in active_slots and str(spec.parts[1]) in active_slots and int(upgrades[str(spec.parts[0])]) >= FUSION_RANK and int(upgrades[str(spec.parts[1])]) >= FUSION_RANK

## Record what the build has now: owned upgrades, fusions, evolutions,
## and every active team-up (passive pair, synergy, build engine).
func note_codex() -> void:
	for card in content.cards:
		if int(upgrades.get(str(card.id), 0)) > 0:
			codex_seen[("fusion:" if not fusion_spec(str(card.id)).is_empty() else "card:") + str(card.id)] = true
	for id in mutations:
		codex_seen["card:" + str(id)] = true
	for weapon in weapon_evolutions:
		codex_seen["evolution:" + str(weapon_evolutions[weapon])] = true
	for link in content.passive_links:
		if passive_link_active(str(link.id)):
			codex_seen["link:" + str(link.id)] = true
	for synergy in content.synergies:
		if synergy_active(str(synergy.id)):
			codex_seen["synergy:" + str(synergy.id)] = true
	for engine in content.get("build_engines", []):
		if engine_tier(str(engine.id)) >= 1:
			codex_seen["engine:" + str(engine.id)] = true

func _commit_fusion(id: String) -> bool:
	if not _fusion_is_eligible(id):
		return false
	var spec: Dictionary = fusion_spec(id)
	var first: String = str(spec.parts[0])
	var second: String = str(spec.parts[1])
	var insert_at: int = mini(active_slots.find(first), active_slots.find(second))
	var current_cd: float = maxf(float(cooldowns.get(first, 0.0)), float(cooldowns.get(second, 0.0)))
	active_slots.erase(first)
	active_slots.erase(second)
	active_slots.insert(insert_at, id)
	upgrades[id] = 1
	cooldowns[id] = current_cd
	effects.append({"kind":"fusion-formed", "fusion":id, "p":ship_position(), "life":1.2, "max_life":1.2, "born":tick})
	_log(str(content.abilities[first].name) + " + " + str(content.abilities[second].name) + " became " + str(spec.name) + ". One slot freed.")
	codex_seen["fusion:" + id] = true
	return true

func resolve_build_choice(value: String) -> bool:
	if pending_build_choices.is_empty():
		return false
	var choice: Dictionary = pending_build_choices[0]
	var id: String = str(choice.id)
	if str(choice.kind) == "swap":
		if value == "back":
			pending_build_choices.pop_front()
			return true
		if value not in fusion_swap_targets(id):
			return false
		var index := -1
		for i in range(cards.size()):
			if str(cards[i].id) == id:
				index = i
				break
		if index < 0:
			return false
		active_slots.erase(value)
		upgrades[value] = 0
		cooldowns[value] = 0.0
		stage_casts.erase(value)
		_log("Replaced " + str(content.abilities[value].name) + " to pursue a fusion")
		pending_build_choices.pop_front()
		return choose_card(index)
	if str(choice.kind) == "evolution":
		if weapon_evolutions.has(id) or not content.weapon_evolutions.has(id):
			return false
		var options: Array = content.weapon_evolutions[id]
		if not options.any(func(o): return str(o.id) == value):
			return false
		weapon_evolutions[id] = value
		for option in options:
			if str(option.id) == value:
				_log(str(option.name) + " evolution installed on " + id.capitalize())
		effects.append({"kind":"engine-online", "engine":"evolution_" + id, "p":ship_position(), "life":0.85, "max_life":0.85, "born":tick})
	elif str(choice.kind) == "fusion":
		if value == "keep":
			if id not in fusion_declined:
				fusion_declined.append(id)
			_log("Kept separate abilities instead of " + str(fusion_spec(id).get("name", id)))
		elif value == "fuse":
			if not _commit_fusion(id):
				return false
		else:
			return false
	else:
		return false
	pending_build_choices.pop_front()
	note_codex()
	# Two eligible fusion recipes can share a component. Accepting one
	# consumes it; stale overlapping offers must not block resume or bots.
	var valid: Array = []
	for other_choice in pending_build_choices:
		if str(other_choice.kind) == "fusion":
			if _fusion_is_eligible(str(other_choice.id)) and str(other_choice.id) not in fusion_declined:
				valid.append(other_choice)
		elif str(other_choice.kind) == "evolution":
			if not weapon_evolutions.has(str(other_choice.id)) and int(upgrades.get(str(other_choice.id), 0)) >= 5:
				valid.append(other_choice)
	pending_build_choices = valid
	return true

# Noninteractive simulation clients use a reproducible default when the next
# step begins. The real UI intercepts the queued decision before that step.
func _auto_resolve_build_choices() -> void:
	while not pending_build_choices.is_empty():
		var choice: Dictionary = pending_build_choices[0]
		var answer := "fuse"
		if str(choice.kind) == "swap":
			var targets := fusion_swap_targets(str(choice.id))
			if targets.is_empty():
				answer = "back"
			else:
				targets.sort_custom(func(a,b): return int(upgrades[a]) < int(upgrades[b]))
				answer = str(targets[0])
		elif str(choice.kind) == "evolution":
			var weapon: String = str(choice.id)
			answer = str(content.weapon_evolutions[weapon][0].id)
			if (weapon == "pulse" and pilot_id not in ["ace", "rookie"]) or (weapon == "seeker" and pilot_id == "engineer") or (weapon == "arc" and ship_id == "arcwing") or (weapon == "lance" and pilot_id == "engineer"):
				answer = str(content.weapon_evolutions[weapon][1].id)
		if not resolve_build_choice(answer):
			break

func fusion_swap_targets(id: String) -> Array:
	if not expedition_active() or not _new_build_decisions() or active_slots.size() != Catalog.ACTIVE_SLOTS or int(upgrades.get(id, 0)) != 0 or id not in Catalog.ABILITIES:
		return []
	var partners: Array = []
	for fusion in content.fusions:
		if str(fusion.id) in fusion_declined or id not in fusion.parts:
			continue
		for part in fusion.parts:
			if part != id and part in active_slots and int(upgrades.get(part, 0)) >= 3 and part not in partners:
				partners.append(part)
	if partners.is_empty():
		return []
	return active_slots.filter(func(slot): return slot not in partners and fusion_spec(str(slot)).is_empty())

func _can_learn_active(id: String) -> bool:
	return active_slots.size() < Catalog.ACTIVE_SLOTS or not fusion_swap_targets(id).is_empty()

func _try_fuse() -> void:
	for fusion in content.fusions:
		var id: String = str(fusion.id)
		if not _fusion_is_eligible(id):
			continue
		if _new_build_decisions():
			# One offer only. Keeping two separate actives is a valid build.
			if id not in fusion_declined and not pending_build_choices.any(func(c): return str(c.kind) == "fusion" and str(c.id) == id):
				pending_build_choices.append({"kind":"fusion", "id":id})
				codex_seen["fusion:" + id] = true
		else:
			# W1, published Dailies, and pre-overhaul saves keep auto-fusion.
			_commit_fusion(id)

# Every engine is earned in regular Worlds 2+ only. The published Daily,
# World 1 opener, old saves and no-Hangar difficulty gates are unchanged.
# Tier 1: primary rank 4 + secondary rank 2 (small precursor).
# Tier 2: primary rank 5 + secondary and third rank 2 (new behavior).
# Tier 3: primary rank 8 + secondary and third rank 5 (mastery).
func engine_tier(id: String) -> int:
	if id == "hijacker" and (not campaign_choreography_active() or not build_choices_active):
		return 0
	if not daily_day.is_empty() or stage < 2 or artifact_id == "drone_armada":
		return 0
	for spec in content.get("build_engines", []):
		if str(spec.id) != id:
			continue
		var primary_rank: int = int(upgrades.get(str(spec.primary), 0))
		var secondary_rank: int = int(upgrades.get(str(spec.secondary), 0))
		if primary_rank < 4 or secondary_rank < 2:
			return 0
		var third_rank: int = int(upgrades.get(str(spec.get("third", "")), 0))
		if spec.has("third_any"):
			third_rank = 0
			for weapon in spec.third_any:
				third_rank = maxi(third_rank, int(upgrades.get(str(weapon), 0)))
		if primary_rank < 5 or third_rank < 2:
			return 1
		if primary_rank >= 8 and secondary_rank >= 5 and third_rank >= 5:
			return 3
		return 2
	return 0

func active_engines() -> Array:
	var result: Array = []
	for spec in content.get("build_engines", []):
		var tier: int = engine_tier(str(spec.id))
		if tier >= 2:
			var copy: Dictionary = spec.duplicate(true)
			copy["tier"] = tier
			result.append(copy)
	return result

# A debrief is a report of *observed* build behavior, not a fabricated
# rating. Escort damage has other sources, so only count its launch events.
func build_impact_rows(max_rows: int = 2) -> Array:
	var labels := {
		"execution_network": ["precision volley", "precision volleys"],
		"missile_siege": ["breach opened", "breaches opened"],
		"storm_circuit": ["storm discharge", "storm discharges"],
		"prism_hunter": ["focus strike", "focus strikes"],
		"fortress_reactor": ["counterbattery shot", "counterbattery shots"],
		"salvage_carrier": ["support sortie", "support sorties"],
		"hijacker": ["ship captured", "ships captured"]
	}
	var damage_sources := {
		"execution_network": "engine_execution",
		"storm_circuit": "engine_storm",
		"prism_hunter": "engine_prism",
		"fortress_reactor": "engine_fortress",
		"hijacker": "engine_hijacker"
	}
	var rows: Array = []
	for spec in content.get("build_engines", []):
		var id: String = str(spec.id)
		var count: int = int(engine_procs.get(id, 0))
		if count <= 0:
			continue
		var forms: Array = labels.get(id, ["trigger", "triggers"])
		var detail: String = "%d %s" % [count, str(forms[0 if count == 1 else 1])]
		var source: String = str(damage_sources.get(id, ""))
		if not source.is_empty():
			var dealt: int = roundi(float(damage_dealt.get(source, 0.0)))
			if dealt > 0:
				detail += " · %d direct damage" % dealt
		if id == "hijacker" and hijack_blocked > 0:
			detail += " · %d shots intercepted" % hijack_blocked
		rows.append({"id":id, "name":str(spec.name), "detail":detail, "triggers":count})
	# This is a frequency recap, not a claim that the largest count is
	# strongest. Break ties by stable ID so save/replay agrees.
	rows.sort_custom(func(a, b): return int(a.triggers) > int(b.triggers) if int(a.triggers) != int(b.triggers) else str(a.id) < str(b.id))
	return rows.slice(0, mini(maxi(0, max_rows), rows.size()))

func _engine_priority_target(enemy: Dictionary) -> bool:
	return str(enemy.kind).begins_with("boss") or str(enemy.get("elite_role", "")) == "leader" or str(enemy.kind) == "archive_relay"

func _evolution_feedback(id: String, position: Vector2) -> void:
	if not _new_build_decisions() or tick < int(evolution_cue_next_tick.get(id, 0)):
		return
	evolution_cue_next_tick[id] = tick + 90
	effects.append({"kind":"evolution-proc", "evolution":id, "p":position, "life":0.75, "max_life":0.75, "born":tick})

func _engine_cue(id: String, online: bool, position: Vector2) -> void:
	effects.append({"kind":"engine-online" if online else "engine-proc", "engine":id, "p":position, "life":0.90 if online else 0.65, "max_life":0.90 if online else 0.65, "born":tick})

func _engine_charge_salvage(amount: float) -> void:
	if engine_tier("salvage_carrier") >= 2:
		engine_salvage_charge = minf(8.0, engine_salvage_charge + amount)

# Damage has already applied and the target is still alive. Only actual
# Pulse/Seeker/Arc/Lance impacts can charge an engine; engine-sourced followups
# and fusions never feed back into these mechanics.
func _engine_on_weapon_hit(enemy: Dictionary, amount: float, weapon: String) -> void:
	if amount <= 0.01:
		return
	var id: int = int(enemy.id)
	if weapon == "pulse" and engine_tier("execution_network") >= 2:
		if engine_execution_target != id:
			engine_execution_target = id
			engine_execution_hits = 0
		engine_execution_hits += 1
		var tier: int = engine_tier("execution_network")
		var needed: int = maxi(3, (3 if tier == 3 else 5) - (1 if pilot_id == "ace" else 0) - (1 if _source_active("overdrive") else 0))
		if engine_execution_hits >= needed and tick >= engine_execution_ready_tick:
			engine_execution_hits = 0
			engine_execution_ready_tick = tick + (36 if tier == 3 else 55)
			engine_procs.execution_network += 1
			_engine_cue("execution_network", false, enemy.p)
			_damage_enemy(enemy, minf(1600.0, amount * (2.0 if tier == 3 else 1.4) * (1.10 if _has_prototype("volatile_core") else 1.0)), "engine_execution")
	elif weapon == "seeker" and engine_tier("missile_siege") >= 2 and _engine_priority_target(enemy):
		if engine_siege_target != id or engine_siege_expires < time:
			engine_siege_target = id
			engine_siege_stacks = 0
		engine_siege_stacks = mini(3, engine_siege_stacks + (2 if pilot_id == "hunter" else 1))
		engine_siege_expires = time + 5.0
		if engine_siege_stacks == 2:
			engine_procs.missile_siege += 1
			_engine_cue("missile_siege", false, enemy.p)
	elif weapon == "arc" and engine_tier("storm_circuit") >= 2:
		engine_storm_marks = engine_storm_marks.filter(func(mark): return float(mark.expires) > time and int(mark.id) != id)
		engine_storm_marks.append({"id":id, "expires":time + 4.0})
		while engine_storm_marks.size() > 6:
			engine_storm_marks.pop_front()
	if weapon in ["pulse", "seeker", "lance"] and engine_tier("storm_circuit") >= 2 and tick >= engine_storm_ready_tick:
		for mark in engine_storm_marks:
			if int(mark.id) != id or float(mark.expires) <= time:
				continue
			engine_storm_marks.erase(mark)
			var tier: int = engine_tier("storm_circuit")
			engine_storm_ready_tick = tick + (32 if tier == 3 else (46 if pilot_id == "tactician" or _has_prototype("null_harmonics") else 52))
			engine_procs.storm_circuit += 1
			_engine_cue("storm_circuit", false, enemy.p)
			_damage_enemy(enemy, minf(900.0, amount * (0.95 if tier == 3 else 0.65)), "engine_storm")
			var jumped := 0
			for nearby in enemies:
				if jumped >= (2 if tier == 3 or ship_id == "arcwing" else 1):
					break
				if float(nearby.hp) > 0.0 and int(nearby.id) != id and nearby.p.distance_squared_to(enemy.p) <= 180.0 * 180.0:
					effects.append({"kind":"arc", "p":enemy.p, "to":nearby.p, "life":0.28, "max_life":0.28, "born":tick})
					_damage_enemy(nearby, minf(600.0, amount * 0.35), "engine_storm")
					jumped += 1
			break
	if weapon == "lance" and engine_tier("prism_hunter") >= 2 and _engine_priority_target(enemy):
		if engine_prism_target != id:
			engine_prism_target = id
			engine_prism_hits = 0
		engine_prism_hits += 1
		var tier: int = engine_tier("prism_hunter")
		if engine_prism_hits >= (2 if tier == 3 else 3) and tick >= engine_prism_ready_tick:
			engine_prism_hits = 0
			engine_prism_ready_tick = tick + 90
			engine_procs.prism_hunter += 1
			_engine_cue("prism_hunter", false, enemy.p)
			_damage_enemy(enemy, minf(2200.0, amount * (1.50 if tier == 3 else 1.10) * (1.10 if _source_active("focus") else 1.0)), "engine_prism")

# Both fortress and salvage fire themselves. No extra combat button or
# ability casts; bounded tick budgets and no extra XP/kill duplication.
func _update_build_engines() -> void:
	_update_hijacker()
	var tier: int = engine_tier("fortress_reactor")
	if tier >= 2 and shield_offline <= 0.0 and max_shield > 0.0 and shield >= max_shield * 0.75:
		engine_fortress_charge = minf(9.0, engine_fortress_charge + DT)
		var threshold := 6.0 if tier == 3 else 8.0
		threshold -= (0.70 if pilot_id == "engineer" else 0.0) + (0.40 if _source_active("aegis") else 0.0) + (0.35 if route_choice == "repair" else 0.0)
		if engine_fortress_charge >= threshold:
			var target: Dictionary = _nearest(ship_position())
			if not target.is_empty():
				engine_fortress_charge = 0.0
				engine_procs.fortress_reactor += 1
				_engine_cue("fortress_reactor", false, ship_position())
				_damage_enemy(target, minf(500.0, (65.0 if tier == 3 else 42.0) * weapon_power() * (1.0 + float(stage - 1) * 0.30) * (1.18 if _has_prototype("bastion_lattice") else 1.0)), "engine_fortress")
	else:
		engine_fortress_charge = 0.0
	if engine_tier("salvage_carrier") >= 2 and engine_salvage_charge >= 6.0 and tick >= engine_salvage_ready_tick and shots.size() < 498:
		var target: Dictionary = _nearest(ship_position())
		if not target.is_empty():
			engine_salvage_charge -= 6.0
			engine_salvage_ready_tick = tick + 65
			engine_procs.salvage_carrier += 1
			_engine_cue("salvage_carrier", false, ship_position())
			var origin: Vector2 = ship_position()
			for n in range(2 if engine_tier("salvage_carrier") == 3 else 1):
				var p: Vector2 = origin + Vector2(-26.0 if n == 0 else 26.0, -10.0)
				shots.append({"p":p, "v":(target.p - p).normalized() * 690.0, "damage":minf(280.0, 26.0 * weapon_power() * (1.0 + float(stage - 1) * 0.25)), "weapon":"escort", "target":int(target.id), "homing":true})
			_repair_flight((4.0 if engine_tier("salvage_carrier") == 3 else 2.5) + (0.5 if pilot_id == "engineer" else 0.0))

# Ranks earn the engine; equipped source abilities (including their fused
# versions) supply the actual control hardware. No extra slot is required.
func hijack_capacity() -> int:
	var tier: int = engine_tier("hijacker")
	var base := 2 if "boarding" in tech.get("owned",[]) else 0
	if tier == 0 or not _source_active("jammer") or not _source_active("emp"):
		return base
	if tier >= 2 and not _source_active("decoy"):
		return base+1
	return base+tier

func _hijack_eligible(enemy: Dictionary, threshold: float, incoming: bool = false) -> bool:
	var kind: String = str(enemy.kind)
	return HIJACK_ROLES.has(kind) and float(enemy.hp) > 0.0 and float(enemy.hp) <= float(enemy.max_hp) * threshold and (incoming or not enemy.has("arrive_y")) and enemy.p.y >= (-140.0 if incoming else 20.0) and enemy.p.y < 720.0 and not enemy.has("pack_id") and not bool(enemy.get("rival", false)) and not bool(enemy.get("rival_escort", false)) and not bool(enemy.get("no_reward", false)) and not bool(enemy.get("pressure_wing", false)) and str(enemy.get("elite_role", "")) != "leader"

func _try_hijack(manual: bool = false) -> bool:
	var capacity: int = hijack_capacity()
	if capacity <= 0 or (not manual and capacity < 2) or boss_spawned or time < hijack_ready_at or hijacked_ships.size() >= capacity:
		return false
	var threshold: float = (0.50 if capacity == 1 else (0.60 if capacity == 2 else 0.70)) if manual else (0.40 if capacity == 2 else 0.55)
	var target: Dictionary = {}
	var weakest := INF
	for enemy in enemies:
		if not _hijack_eligible(enemy, threshold):
			continue
		var fraction: float = float(enemy.hp) / maxf(1.0, float(enemy.max_hp))
		if fraction < weakest:
			weakest = fraction
			target = enemy
	if target.is_empty():
		return false
	_convert_hijacked_ship(target, capacity)
	enemies.erase(target)
	return true

# Do not remove from the enemy array inside damage loops; lethal-hit
# captures leave a zero-HP record for the normal simulation cleanup.
func _convert_hijacked_ship(target: Dictionary, capacity: int) -> void:
	var origin: Vector2 = target.p
	var kind: String = str(target.kind)
	var identity: int = int(target.id)
	var support_hp: float = 50.0 + float(stage) * 18.0 + (20.0 if capacity >= 3 else 0.0)
	hijacked_ships.append({"id":identity, "kind":kind, "role":str(HIJACK_ROLES[kind]), "p":origin, "hp":support_hp, "max_hp":support_hp, "fire":0.6})
	# Award the original enemy's XP exactly once, not a destruction, salvage
	# payout, splitter spawn or pilot kill proc. Existing projectiles persist.
	_award_enemy_xp(float(target.xp))
	var before: int = charges.size()
	charges = charges.filter(func(c): return int(c.source) != identity)
	beams_cancelled += before - charges.size()
	target.hp = 0.0
	hijack_ready_at = time + (7.0 if capacity >= 3 else 10.0)
	engine_procs.hijacker += 1
	Tech.captured(self)
	var cue_position := Vector2(origin.x, maxf(30.0, origin.y))
	_engine_cue("hijacker", false, cue_position)
	effects.append({"kind":"hijack-capture", "p":cue_position, "life":1.0, "max_life":1.0, "born":tick})
	_log("%s HIJACKED · %d/%d" % [kind.replace("_", " ").to_upper(), hijacked_ships.size(), capacity])

func hijack_position(index: int) -> Vector2:
	var offsets: Array[Vector2] = [Vector2(-103,-92), Vector2(103,-92), Vector2(0,-153), Vector2(-151,-31), Vector2(151,-31)]
	var position: Vector2 = ship_position() + offsets[clampi(index, 0, 4)]
	position.x = clampf(position.x, 37.0, WIDTH - 37.0)
	position.y = clampf(position.y, 65.0, HEIGHT - 55.0)
	return position

func _hijack_shot(origin: Vector2, target: Dictionary, damage: float, angle: float = 0.0) -> void:
	if target.is_empty() or shots.size() >= 498:
		return
	shots.append({"p":origin, "v":(target.p - origin).normalized().rotated(angle) * 650.0, "damage":damage, "weapon":"engine_hijacker", "target":int(target.id), "homing":true})

func _update_hijacker() -> void:
	var capacity: int = hijack_capacity()
	if capacity <= 0:
		hijacked_ships.clear()
		return
	while hijacked_ships.size() > capacity:
		hijacked_ships.pop_back()
	_try_hijack()
	for i in range(hijacked_ships.size()):
		var ally: Dictionary = hijacked_ships[i]
		ally.p = ally.p.move_toward(hijack_position(i), DT * 480.0)
		ally.fire = maxf(0.0, float(ally.fire) - DT)
		if ally.fire > 0.0:
			continue
		var target: Dictionary = _nearest(ally.p)
		if target.is_empty():
			continue
		var power: float = minf(1250.0 if capacity >= 3 else 800.0, 24.0 * weapon_power() * (1.0 + float(stage - 2) * 0.60))
		var role: String = str(ally.role)
		ally.fire = 1.30 if capacity >= 3 else 1.65
		match role:
			"gunship":
				for n in range(3):
					_hijack_shot(ally.p + Vector2((n - 1) * 10.0, -12.0), target, power * 0.40, float(n - 1) * 0.18)
			"bomber":
				ally.fire *= 1.30
				for side in [-1, 1]:
					_hijack_shot(ally.p + Vector2(side * 18.0,-8.0), target, power * 0.80, side * 0.18)
			"guard":
				# Wide, destructible interceptor radius is handled at the actual
				# projectile collision. No unconditional shield regeneration.
				_hijack_shot(ally.p, target, power * 0.50)
			"arc":
				effects.append({"kind":"arc", "p":ally.p, "to":target.p, "life":0.33, "max_life":0.33, "born":tick})
				_damage_enemy(target, power, "engine_hijacker")
				var second: Dictionary = _nearest(target.p, [int(target.id)])
				if not second.is_empty() and second.p.distance_squared_to(target.p) <= 260.0 * 260.0:
					effects.append({"kind":"arc", "p":target.p, "to":second.p, "life":0.28, "max_life":0.28, "born":tick})
					_damage_enemy(second, power * 0.55, "engine_hijacker")
			"disruptor":
				# A local disruption, not another global EMP or boss stun.
				if not str(target.kind).begins_with("boss") and not bool(target.get("rival", false)):
					target.fire = maxf(float(target.fire), 1.8)
					if Tech.expanded(self): target.jam_until = time+1.8
					var target_id: int = int(target.id)
					var before: int = charges.size()
					charges = charges.filter(func(c): return int(c.source) != target_id)
					beams_cancelled += before - charges.size()
					effects.append({"kind":"ion-burst", "p":target.p, "radius":55.0, "life":0.5, "max_life":0.5, "born":tick})
				_hijack_shot(ally.p, target, power * 0.65)
			"carrier":
				# Each sortie is two visibly deployed fighters, not extra captures.
				ally.fire *= 1.45
				ally["sortie_until"] = time + 1.5
				for side in [-1, 1]:
					_hijack_shot(ally.p + Vector2(side * 40.0,-24.0), target, power * 0.70)
			"lancer":
				# A distinct slow, powerful beam rather than another missile.
				ally.fire *= 1.8
				effects.append({"kind":"lance", "p":ally.p, "to":target.p, "life":0.45, "max_life":0.45, "born":tick})
				_damage_enemy(target, power * 2.0, "engine_hijacker")

func _hijack_intercept(bullet: Dictionary) -> bool:
	if hijacked_ships.is_empty() or float(bullet.get("hp", 1)) <= 0.0 or str(bullet.kind) in ["mine", "slag"]:
		return false
	for ally in hijacked_ships:
		var radius: float = 76.0 if str(ally.role) == "guard" and _is_small_shot(str(bullet.kind)) else 23.0
		if bullet.p.distance_squared_to(ally.p) >= radius * radius:
			continue
		var hit: float = float(bullet.damage) * sqrt(maxf(1.0, stage_damage_scale()))
		ally.hp -= hit
		hijack_blocked += 1
		Tech.intercepted(self,1)
		prevented += float(bullet.damage)
		bullet.hp = 0.0
		effects.append({"kind":"impact", "p":bullet.p, "life":0.25, "max_life":0.25, "born":tick})
		if ally.hp <= 0.0:
			hijacked_ships.erase(ally)
			hijack_lost += 1
			Tech.retired(self,1)
			effects.append({"kind":"explosion", "p":ally.p, "life":0.50, "max_life":0.50, "born":tick})
			_log("HIJACKED %s LOST" % str(ally.kind).replace("_", " ").to_upper())
		return true
	return false

func active_passive_links() -> Array:
	var pairs: Array = []
	for link in content.passive_links:
		if int(upgrades.get(str(link.requires[0]), 0)) > 0 and int(upgrades.get(str(link.requires[1]), 0)) > 0:
			pairs.append(link)
	return pairs

func passive_link_active(id: String) -> bool:
	for link in active_passive_links():
		if str(link.id) == id:
			return true
	return false

func passive_hint(id: String) -> String:
	for link in content.passive_links:
		if id in link.requires:
			var other: String = str(link.requires[1]) if str(link.requires[0]) == id else str(link.requires[0])
			if int(upgrades.get(other, 0)) > 0:
				return str(link.name) + ": " + str(link.description)
	return ""

func rank_at(id: String, milestone: int) -> bool:
	return int(upgrades.get(id, 0)) >= milestone

func _active_rank_scale(id: String) -> float:
	var sources: Array = [id]
	var spec: Dictionary = fusion_spec(id)
	if not spec.is_empty():
		sources = spec.parts
	var total := 0.0
	for source in sources:
		var rank: int = int(upgrades.get(str(source), 0))
		# A fresh rank-1 ability is 25% stronger, so learning one is worth a
		# pick now that the next pick takes it straight to rank 4.
		total += 1.0 + (0.25 if rank == 1 else 0.0) + (0.20 if rank >= 5 else 0.0) + (0.25 if rank >= 10 else 0.0)
	var inherited := total / maxf(1.0, float(sources.size()))
	if not spec.is_empty():
		inherited *= 1.0 + maxf(0, int(upgrades[id]) - 1) * 0.04 + (0.20 if rank_at(id, 5) else 0.0) + (0.25 if rank_at(id, 10) else 0.0)
	return inherited

func _active_rank_cooldown(id: String) -> float:
	var sources: Array = [id]
	var spec: Dictionary = fusion_spec(id)
	if not spec.is_empty():
		sources = spec.parts
	var total := 0.0
	for source in sources:
		var rank: int = int(upgrades.get(str(source), 0))
		total += 1.0 - (0.10 if rank >= 5 else 0.0) - (0.10 if rank >= 10 else 0.0)
	var inherited := total / maxf(1.0, float(sources.size()))
	if not spec.is_empty():
		inherited *= 1.0 - (0.10 if rank_at(id, 5) else 0.0) - (0.10 if rank_at(id, 10) else 0.0)
	return inherited

func active_synergies() -> Array:
	var found: Array = []
	for spec in content.synergies:
		if bool(spec.get("any_two", false)):
			if spec.first.filter(func(id): return _source_active(str(id))).size() >= 2:
				found.append(spec)
			continue
		var has_first := false
		var has_second := false
		for id in spec.first:
			if _source_active(str(id)):
				has_first = true
		for id in spec.second:
			if _source_active(str(id)):
				has_second = true
		if has_first and has_second:
			found.append(spec)
	return found

func synergy_active(id: String) -> bool:
	for item in active_synergies():
		if str(item.id) == id:
			return true
	return false

func synergy_hint(ability: String) -> String:
	if ability in active_slots:
		return ""
	for spec in content.synergies:
		if synergy_active(str(spec.id)):
			continue
		if bool(spec.get("any_two", false)):
			if ability in spec.first and spec.first.any(func(other): return str(other) != ability and _source_active(str(other))):
				return str(spec.name) + ": " + str(spec.description)
			continue
		var belongs_first: bool = ability in spec.first
		var belongs_second: bool = ability in spec.second
		if (belongs_first and spec.second.any(func(other): return _source_active(str(other)))) or (belongs_second and spec.first.any(func(other): return _source_active(str(other)))):
			return str(spec.name) + ": " + str(spec.description)
	return ""

func _alive_modules(role: String = "") -> int:
	var count := 0
	for enemy in enemies:
		if enemy.kind == "boss_module" and enemy.hp > 0.0 and (role.is_empty() or str(enemy.role) == role):
			count += 1
	return count

func _boss_core() -> Dictionary:
	for enemy in enemies:
		if _is_boss(str(enemy.kind)) and enemy.hp > 0.0:
			return enemy
	return {}

func _is_boss(kind: String) -> bool:
	return kind.begins_with("boss") and kind != "boss_module"

func boss_phase_label() -> String:
	if not boss_spawned:
		return ""
	if secret_entered:
		if not archive_attack.is_empty():
			if archive_challenge_version >= 5:
				return "CAST NOW · COUNTER SURGE" if archive_precise_counter_window() else "HOLD FOR A STRONGER COUNTER"
			if archive_challenge_version >= 4:
				return "CAST NOW · LONGER OPENING" if archive_precise_counter_window() else "HOLD FOR A LONGER OPENING"
			return "CAST AN ABILITY TO BREAK THE LOCK"
		if archive_boss_reworked():
			if archive_phase == 0 and _alive_modules("archive_emitter") > 0:
				return "LOCKDOWN · DESTROY EMITTERS"
			if archive_phase == 2 and archive_attack_pressure() >= 2.38 - 0.001:
				return "COLLAPSE · CRITICAL DAMAGE"
			return ["LOCKDOWN", "LATTICE", "COLLAPSE"][archive_phase] + (" · CORE EXPOSED" if time < archive_exposed_until else " · SHIELD UP")
		return ("CORE EXPOSED · CROSSFIRE" if archive_challenge_active() else "CORE EXPOSED") if time < archive_exposed_until else ["READING YOUR FLIGHT", "LATTICE RECONFIGURING", "COLLAPSE IMMINENT"][archive_phase]
	if intro_run:
		if intro_scripted:
			return "MAIN GUN CHARGING"
		if not charges.is_empty():
			return "BEAM CHARGING"
		return "HEAVY FIRE" if intro_boss_enraged() else "LASER PREPARING"
	if stage == 1:
		if not charges.is_empty():
			return "BEAM CHARGING - INTERRUPT" if beam_danger() else "BEAM PASSING CLEAR"
		if campaign_choreography_active():
			var last_attack: String = str(_boss_core().get("campaign_attack_label", "MISSILES PREPARING"))
			return "MISSILES PREPARING" if last_attack == "BEAM CHARGING - INTERRUPT" else last_attack
		return "LASER PREPARING"
	if stage == 2:
		if campaign_choreography_active() and _alive_modules("launch_bay") == 1:
			return "ONE LAUNCH BAY LEFT"
		return "LAUNCH BAYS ONLINE" if _alive_modules("launch_bay") > 0 else "LAUNCH BAYS DESTROYED"
	if stage == 3:
		var factor := crucible_attack_factor()
		var vents_alive := _alive_modules("vent") > 0
		# Newly reconfigured vents take precedence in the HUD. The heat release
		# itself remains visible via its effect and event log.
		if _vent_cooling_active() and _alive_modules("vent") < 2:
			return "VENT DOWN - WEAPONS COOLING" if vents_alive else "HEAT RELEASED - CORE EXPOSED"
		# The existing boss HUD updates from this label, so the danger is
		# visible even at the final 10% threshold (no new cooldown or timer).
		if factor >= 1.40:
			return "CRITICAL HEAT +40% - BREAK VENT" if vents_alive else "CRITICAL HEAT +40% - FINISH IT"
		if factor >= 1.25:
			return "OVERHEAT +25% - BREAK VENT" if vents_alive else "OVERHEAT +25% - FINISH IT"
		if factor >= 1.10:
			if vents_alive:
				return "NEW COOLING VENTS - +10% DMG" if late_boss_phase == 1 else "TARGET VENTS - +10% DMG"
			return "PUSH TO 30% - +10% DMG"
		if vents_alive:
			return ["FURNACE SEALED - TARGET VENTS", "RESEALED - NEW COOLING VENTS", "FINAL OVERHEAT - BREAK THE VENT"][late_boss_phase]
		return ["CORE EXPOSED - PUSH TO 65%", "CORE EXPOSED - PUSH TO 30%", "CORE EXPOSED - FINISH IT"][late_boss_phase]
	if stage == 4:
		if late_boss_phase == 2:
			return "FINAL ONSLAUGHT"
		if _alive_modules("pylon") > 0:
			if campaign_choreography_active() and _alive_modules("pylon") == 1:
				return "ONE PYLON LEFT - SHIELD WEAKENED"
			return "SHIELD PYLONS ACTIVE" if late_boss_phase == 0 else "RECONFIGURED - TARGET PYLONS"
		if _regent_braced():
			return "CORE BRACED - KEEP FIRING"
		return "CORE SHIELD DOWN - PUSH TO 65%" if late_boss_phase == 0 else "CORE SHIELD DOWN - PUSH TO 35%"
	return ""

func begin_intermission() -> bool:
	if not stage_transition_queued or stage >= stage_count() or not intermission_step.is_empty():
		return false
	if expedition_active():
		route_offers = Expedition.offers(seed_value, stage + 1)
	var available: Array = []
	for spec in content.prototypes:
		if spec.id not in prototypes:
			available.append(str(spec.id))
	prototype_offers.clear()
	while prototype_offers.size() < mini(3, available.size()):
		prototype_offers.append(available.pop_at(rng.randi_range(0, available.size() - 1)))
	# One third of boss intermissions reveal an optional, costly mutation
	# in the third offer slot. It replaces a Prototype; no extra free pick.
	if not expedition_active() and not prototype_offers.is_empty() and stage <= 3 and rng.randi_range(0, 2) == 0:
		var market: Array = _market_offers()
		if not market.is_empty():
			var offered: Dictionary = market[rng.randi_range(0, market.size() - 1)]
			prototype_offers[prototype_offers.size() - 1] = "market:" + str(offered.id)
	if Tech.expanded(self): tech.blueprint = Tech.extra(self,"prototype")
	intermission_step = "route" if prototype_offers.is_empty() else "prototype"
	return true

func prototype_spec(id: String) -> Dictionary:
	if id.begins_with("market:"):
		var mutation: Dictionary = Catalog.mutation(id.trim_prefix("market:"))
		if mutation.is_empty():
			return {}
		return {"id":id, "name":str(mutation.name), "role":"ILLEGAL TRADE", "benefit":str(mutation.description), "cost":str(mutation.market_cost)}
	for spec in content.prototypes:
		if spec.id == id:
			return spec
	return {}

func choose_blueprint() -> bool:
	if intermission_step!="prototype" or not Tech.install(self,tech.get("blueprint","")): return false
	tech.blueprint = ""
	intermission_step = "route"
	_after_skipped_prototype()
	return true

func choose_prototype(index: int) -> bool:
	if intermission_step != "prototype" or index < 0 or index >= prototype_offers.size():
		return false
	var id: String = str(prototype_offers[index])
	if prototype_spec(id).is_empty():
		return false
	if id.begins_with("market:"):
		var mutation_id: String = id.trim_prefix("market:")
		if not _install_mutation(mutation_id):
			return false
		_apply_mutation_cost(mutation_id)
		intermission_step = "route"
		_log("Trader deal - got " + str(Catalog.mutation(mutation_id).name))
		_after_skipped_prototype()
		return true
	if id in prototypes:
		return false
	prototypes.append(id)
	if id == "mirror_cell":
		var old_capacity: float = max_shield
		max_shield *= 1.60
		shield = minf(max_shield, shield + old_capacity * 0.60)
	intermission_step = "route"
	_log("Prototype installed: " + str(prototype_spec(id).name))
	_after_skipped_prototype()
	return true

func skip_prototype() -> bool:
	if intermission_step != "prototype":
		return false
	choice_cores += PROTOTYPE_SKIP_CORES
	intermission_step = "route"
	_log("Took +%d Cores" % PROTOTYPE_SKIP_CORES)
	_after_skipped_prototype()
	return true

func choose_route(id: String) -> bool:
	if intermission_step != "route":
		return false
	if expedition_active():
		if id not in route_offers:
			return false
		var spec := destination_spec(id)
		if spec.is_empty():
			return false
		destination_choice = id
		route_choice = str(spec.group)
		intermission_step = "ready"
		_log("Destination: " + str(spec.name))
		# A dedicated optional lab after W2, or earlier on a discovery
		# route. Never grant a free mutation in a skipped world or Daily.
		if not skipping_worlds() and stage <= 3 and (stage == 2 or bool(spec.get("mutation", false))):
			_prepare_mutation_lab()
		return true
	if id not in ["repair", "overclock", "bounty"]:
		return false
	destination_choice = ""
	route_choice = id
	intermission_step = "ready"
	_log("Route: " + id)
	return true

func _prepare_mutation_lab() -> void:
	if mutation_lab_seen or not expedition_active() or not mutations.is_empty():
		return
	var pool: Array = _market_offers()
	if pool.is_empty():
		return
	var draw := RandomNumberGenerator.new()
	draw.seed = seed_value * 104729 + stage * 7919 + 137
	mutation_offers.clear()
	while mutation_offers.size() < 3 and not pool.is_empty():
		var item: Dictionary = pool.pop_at(draw.randi_range(0, pool.size() - 1))
		mutation_offers.append(str(item.id))
	Tech.lab_offer(self,draw)
	for id in mutation_offers:
		codex_seen["card:"+id] = true
	mutation_lab_seen = true
	intermission_step = "mutation"

func choose_lab_mutation(id: String) -> bool:
	if intermission_step != "mutation" or not expedition_active():
		return false
	if id != "skip":
		if id not in mutation_offers or not _install_mutation(id):
			return false
		note_codex()
	mutation_offers.clear()
	intermission_step = "ready"
	return true

func can_enter_secret() -> bool:
	if not challenge.is_empty(): return false
	return daily_day.is_empty() and not endless_enabled and not secret_entered and not ended and stage == int(content.stage_count) and stage_clears == stage and stage_transition_queued and signal_count >= HiddenSector.REQUIRED_SIGNALS

func _update_signal() -> void:
	if not daily_day.is_empty() or stage not in [2, 3, 4] or signal_count >= HiddenSector.REQUIRED_SIGNALS:
		return
	if signal_status.is_empty() and wave_elapsed() >= HiddenSector.signal_time(seed_value, stage):
		signal_until = stage_start + 195.0
		signal_status = "offer" if time < signal_until else "missed"
	elif signal_status in ["offer", "cast", "courier"] and time >= signal_until:
		signal_status = "missed"

func choose_signal(action: String) -> bool:
	if not daily_day.is_empty() or ended or stage_transition_queued or signal_status != "offer" or time >= signal_until or stage not in [2, 3, 4] or endless_enabled:
		return false
	match action:
		"cast":
			signal_status = "cast"
			signal_until = time + 52.0
		"courier":
			signal_status = "courier"
			signal_until = time + 24.0
			# A dedicated contact is seeded without touching the campaign RNG.
			var x: float = 115.0 + float(posmod(seed_value + stage * 73, 311))
			var hp: float = 240.0 * stage * sqrt(threat_scale())
			enemies.append({"id":next_id, "kind":"archive_courier", "p":Vector2(x, 230), "hp":hp, "max_hp":hp, "speed":26.0, "fire":2.2, "xp":0, "phase":0.0})
			next_id += 1
			_begin_entry(enemies[-1])
		"ignore":
			signal_status = "missed"
		_:
			return false
	return true

func signal_cast_window() -> bool:
	return signal_status == "cast" and time < signal_until and fposmod(signal_until - time, 8.0) <= 4.0

func _receive_signal() -> void:
	signal_status = "received"
	signal_count += 1
	_log("HIDDEN SIGNAL · %d/%d found" % [signal_count, HiddenSector.REQUIRED_SIGNALS])

func enter_secret() -> bool:
	if not can_enter_secret():
		return false
	secret_payout = payout()
	archive_challenge_version = 5 if expedition_rules else 0
	secret_entered = true
	destination_choice = ""
	route_offers.clear()
	mutation_offers.clear()
	intermission_step = "ready"
	route_choice = "repair"
	return advance_stage()

func dismiss_secret_intro() -> bool:
	if not secret_intro_pending:
		return false
	secret_intro_pending = false
	return true

func _spawn_archive_patrol() -> void:
	# Destroy the relay and the flanking ships lose their coordinated burst.
	var leader: int = next_id
	var center := rng.randf_range(150.0, 390.0)
	_add_enemy("archive_relay", Vector2(center, -18.0))
	enemies[-1].fire = 3.4
	for side in [-1, 1]:
		_add_enemy("archive_shard", Vector2(center + side * 86.0, -40.0))
		enemies[-1]["archive_relay"] = leader
		enemies[-1].fire = 3.4

# Every sixteen existing spawn opportunities keep exactly the same total
# scheduled spacing: W2/3 = 6 * .80 + 2 * .90 + 8 * 1.175 = 16.
# W4's existing escalation needs only a gentle 8 * .95 + 8 * 1.05 = 16.
# The first part gives a satisfying surge; the later stretch lets built
# weapons clear the remaining screen. Crowd caps and boss clocks still win.
func _uses_spawn_rhythm() -> bool:
	return stage in [2, 3, 4] and daily_day.is_empty() and not secret_entered and not boss_spawned

func _spawn_rhythm_factor() -> float:
	if not _uses_spawn_rhythm():
		return 1.0
	var slot: int = spawn_rhythm_slot % 16
	if stage == 4:
		return 0.95 if slot < 8 else 1.05
	return 0.80 if slot < 6 else (0.90 if slot < 8 else 1.175)

func _spawn_enemy() -> void:
	if secret_entered:
		if enemies.size() < 15:
			if encounter_index % 5 == 0:
				_spawn_archive_patrol()
			else:
				_add_enemy("archive_shard", Vector2(rng.randf_range(55, 485), -35))
			encounter_index += 1
		return
	if _crowd_count() >= _enemy_limit():
		return
	# Each authored enemy ecology recurs, but endless mixes threats from later worlds.
	var stage_time := wave_elapsed()
	var pool: Array = []
	match ((stage - 1) % int(content.stage_count)) + 1:
		1:
			pool = ["drone", "drone", "drone", "rusher"]
			if stage_time > 25:
				pool.append_array(["interceptor", "gunship", "drone"])
			if stage_time > 65:
				pool.append_array(["sniper", "missile_bomber", "interceptor"])
			if stage_time > 110:
				pool.append_array(["carrier", "shieldguard", "minelayer", "missile_bomber"])
			if stage_time > 170:
				pool.append_array(["shieldguard", "minelayer", "carrier"])
			if difficulty == "insane" and stage_time > 150:
				pool.append("ion_frigate")
		2:
			pool = ["ion_frigate", "storm_weaver", "interceptor", "ion_frigate", "disruptor"]
			if stage_time > 50:
				pool.append_array(["arc_spire", "corroder", "shieldguard", "storm_weaver"])
			if stage_time > 115:
				pool.append_array(["missile_bomber", "arc_spire", "corroder", "disruptor"])
		3:
			pool = ["ember_hunter", "forge_turret", "splitter", "ember_hunter", "gunship"]
			if stage_time > 45:
				pool.append_array(["slag_bomber", "forge_turret", "splitter", "minelayer"])
			if stage_time > 105:
				pool.append_array(["slag_bomber", "ember_hunter", "forge_turret", "carrier"])
		4:
			pool = ["phase_stalker", "void_lancer", "phase_stalker", "gravity_sentinel", "disruptor"]
			if stage_time > 45:
				pool.append_array(["echo_carrier", "void_lancer", "gravity_sentinel", "phase_stalker"])
			if stage_time > 110:
				pool.append_array(["echo_carrier", "void_lancer", "arc_spire", "slag_bomber"])

	if not encounter_queue.is_empty():
		# A formation consumes normal spawn opportunities, not extra waves of XP.
		var formation_slot: int = 3 - encounter_queue.size()
		# Existing saves can still contain plain string queues. New elite
		# queues carry leader/wing information without a save format bump.
		var queued: Variant = encounter_queue.pop_front()
		var queued_kind: String = str(queued.get("kind", "")) if queued is Dictionary else str(queued)
		var origin := Vector2(120.0 + formation_slot * 150.0, -50.0 - formation_slot * 65.0)
		if queued is Dictionary and queued.has("formation_x"):
			origin = Vector2(float(queued.formation_x), float(queued.formation_y))
		_add_enemy(queued_kind, origin)
		if queued is Dictionary and queued.has("formation_x"):
			enemies[-1]["authored_formation"] = true
		if queued is Dictionary and queued.has("squad") and not enemies.is_empty():
			var unit: Dictionary = enemies[-1]
			unit["elite_squad"] = int(queued.get("squad", -1))
			unit["elite_role"] = "leader" if bool(queued.get("leader", false)) else "wing"
			unit["elite_disrupted"] = bool(queued.get("disrupted", false))
			if unit.elite_role == "leader":
				unit.max_hp *= 1.20
				unit.hp = unit.max_hp
				unit.fire = 1.10
			elif unit.elite_disrupted:
				unit.fire = maxf(float(unit.fire), 1.8)
			else:
				unit.fire = 1.25
		return
	if endless_enabled and stage > int(content.stage_count):
		pool.append_array(["phase_stalker", "slag_bomber", "ion_frigate", "shieldguard", "void_lancer"])
	var kind: String = pool[rng.randi_range(0, pool.size() - 1)]
	var origin := Vector2(rng.randf_range(55, 485), -35)
	if _packs_enabled() and PACK_KINDS.has(kind):
		_add_pack(kind, origin)
	else:
		_add_enemy(kind, origin)

## Swarm packs put more ships on screen without changing the balance budget.
## A light spawn arrives as three or four smaller ships that together carry
## one ship's XP and kill credit (only the lead pays out), escape damage and
## volley rate (one shared timer, slowing as members fall). Member health is
## tuned so a pack costs about one ship of firepower despite overkill. Crowd
## limits, spawn gates and the opening director count a pack as one ship,
## and only the lead draws combat RNG.
func _packs_enabled() -> bool:
	# Normal only: chain lightning and other splash clear tight packs a little
	# faster, and Hard/Insane keep their no-Hangar World 1 gate exactly.
	# Daily keeps its historical spawns; the Archive never uses packs.
	return daily_day.is_empty() and not secret_entered and difficulty == "normal"

## One ship, or a swarm pack in its place where packs apply. Returns every
## spawned member so authored openers can apply their tweaks to all of them.
func _spawn_unit(kind: String, position: Vector2) -> Array:
	var before := enemies.size()
	if _packs_enabled() and PACK_KINDS.has(kind):
		_add_pack(kind, position)
	else:
		_add_enemy(kind, position)
	return enemies.slice(before)

func _add_pack(kind: String, origin: Vector2) -> void:
	var pack_id: int = next_id
	var first_fire := 0.0
	var offsets := [Vector2.ZERO, Vector2(-30, -24), Vector2(30, -24), Vector2(0, -48)]
	# Fixed sizes: bigger packs on empty screens were measured and rejected.
	# Every member needs a shot, so large packs outlive the ship they replace
	# and fire more volleys, which fragile fast-killing ships cannot absorb.
	var size: int = int(PACK_KINDS[kind])
	var lead_phase := 0.0
	for i in range(size):
		var offset: Vector2 = offsets[i]
		# Only the lead draws combat RNG, exactly like the single ship it
		# replaces, so packs do not reshuffle later draft offers.
		var rng_before: int = rng.state
		# Off-screen spawns trail above the lead; authored on-screen arrivals
		# open the formation downward so every member is visible.
		var dy: float = offset.y if origin.y < 0.0 else -offset.y
		_add_enemy(kind, Vector2(clampf(origin.x + offset.x, 35.0, 505.0), origin.y + dy))
		var member: Dictionary = enemies[-1]
		if i == 0:
			lead_phase = float(member.phase)
		else:
			rng.state = rng_before
			member.phase = lead_phase + float(i) * 1.1
		member["pack_id"] = pack_id
		member["pack_share"] = size
		member.max_hp *= PACK_HP_TOTAL / float(size)
		member.hp = member.max_hp
		# One shared volley timer: the first shot comes when a single ship's would.
		if i == 0:
			first_fire = float(member.fire)
		member.fire = first_fire
		if i > 0:
			member.xp = 0
			member["no_reward"] = true

## Pack members count as a fraction of a ship for every crowd rule, so a
## pack never blocks the XP-bearing spawns the single ship would not have.
func _crowd_count() -> int:
	var total := 0.0
	for enemy in enemies:
		total += 1.0 / float(enemy.get("pack_share", 1))
	return ceili(total - 0.001)

func _add_enemy(kind: String, position: Vector2) -> void:
	var spec: Dictionary = HiddenSector.ENEMIES[kind] if HiddenSector.ENEMIES.has(kind) else content.enemies[kind]
	var scaling := (1.0 + wave_elapsed() / 340.0) * float(stage_spec().health_scale) * threat_scale() * stage_risk * enemy_health_multiplier() * advanced_wave_health() * shooter_health_pressure(kind)
	var first_fire := shooter_first_fire_window(kind)
	enemies.append({"id": next_id, "kind": kind, "p": position, "hp": float(spec.hp) * scaling, "max_hp": float(spec.hp) * scaling, "speed": float(spec.speed), "fire": rng.randf_range(first_fire.x, first_fire.y), "xp": 0 if intro_campaign_waves else int(spec.xp), "phase": rng.randf_range(0, TAU)})
	next_id += 1

## Ships placed directly on screen (scripted waves, rivals, bosses) fly in
## from above the top edge and ease into position instead of popping in.
func _begin_entry(enemy: Dictionary) -> void:
	enemy["arrive_y"] = float(enemy.p.y)
	enemy.p.y = -120.0 if intro_campaign_waves and enemy.kind == "boss" else -50.0

func _advance_entry(enemy: Dictionary) -> void:
	var target: float = float(enemy.arrive_y)
	if float(enemy.p.y) >= target:
		# Already there (or moved past it): finish without snapping back.
		enemy.erase("arrive_y")
		return
	var gap: float = target - float(enemy.p.y)
	enemy.p.y = minf(target, float(enemy.p.y) + maxf(90.0, gap * 5.0) * DT)
	if enemy.p.y >= target - 0.5:
		enemy.p.y = target
		enemy.erase("arrive_y")

## Encounter variants are reproducible by seed. Worlds 2-4 sometimes promote
## the same three normal spawn slots into an elite leader/wing formation.
## Breaking the leader cancels coordination, not enemies, XP or future waves.
func _elite_leader_active(wing: Dictionary) -> bool:
	if str(wing.get("elite_role", "")) != "wing" or bool(wing.get("elite_disrupted", false)):
		return false
	var leader_id: int = int(wing.get("elite_squad", -1))
	for other in enemies:
		if int(other.id) == leader_id and float(other.hp) > 0.0 and str(other.get("elite_role", "")) == "leader":
			return true
	return false

func _spawn_encounter() -> void:
	if _crowd_count() >= _enemy_limit() - 5 or not encounter_queue.is_empty():
		return
	if campaign_choreography_active() and (not _regular_world1_opening() or wave_elapsed() >= 30.0):
		_spawn_authored_formation()
		return
	if _regular_world1_opening():
		# If slow guns are already holding a crowded screen, do not pile
		# another formation on top of it just to hit a clock.
		if _visible_world1_enemies() < 3:
			_spawn_world1_strike_wing()
		return
	var ecology := ((stage - 1) % int(content.stage_count)) + 1
	var pattern := (seed_value + stage * 7 + encounter_index * 5) % 3
	# One elite squad in every two natural encounter opportunities; never
	# World 1, boss phases, or an extra third-party spawn/kill payout.
	var elite: bool = (stage in [2, 3, 4] and (encounter_index + seed_value) % 2 == 0) or (expedition_active() and bool(destination_spec().get("elite", false)))
	encounter_index += 1
	var formation: Array = []
	match pattern:
		0:
			formation = ["shieldguard", "interceptor", "gunship"] if ecology == 1 else (["shieldguard", "ion_frigate", "storm_weaver"] if ecology == 2 else (["shieldguard", "ember_hunter", "splitter"] if ecology == 3 else ["shieldguard", "phase_stalker", "disruptor"]))
			_log("ESCORT GROUP - tough leader with fighters")
		1:
			formation = ["missile_bomber", "minelayer", "missile_bomber"] if ecology == 1 else (["missile_bomber", "arc_spire", "ion_frigate"] if ecology == 2 else (["slag_bomber", "forge_turret", "slag_bomber"] if ecology == 3 else ["void_lancer", "gravity_sentinel", "void_lancer"]))
			_log("BOMBERS - missiles incoming")
		2:
			formation = ["carrier", "gunship", "interceptor"] if ecology == 1 else (["carrier", "shieldguard", "disruptor"] if ecology == 2 else (["carrier", "slag_bomber", "ember_hunter"] if ecology == 3 else ["echo_carrier", "phase_stalker", "gravity_sentinel"]))
			_log("CARRIER - kill the carrier first")
	if elite:
		var leader_id: int = next_id
		encounter_queue.clear()
		for index in range(formation.size()):
			encounter_queue.append({
				"kind":str(formation[index]), "squad":leader_id,
				"leader":index == 0, "disrupted":false
			})
		_log("ELITE GROUP - kill the marked leader to break it up")
	else:
		encounter_queue = formation.duplicate()

func _spawn_authored_formation() -> void:
	var formation: Array = CampaignFormations.pick(stage, wave_elapsed(), seed_value, encounter_index)
	var kinds: Array = formation[3]
	if _regular_world1_opening():
		if _visible_world1_enemies() >= 3:
			return
		# The established Normal opener groups three ordinary slots. Keep its
		# crowd safeguard and spend the same future spawn opportunities.
		for index in range(3):
			var lane: Vector2 = CampaignFormations.position(formation, index)
			for member in _spawn_unit(str(kinds[index]), Vector2(lane.x, 38.0 + (lane.y + 100.0) * 0.45)):
				_begin_entry(member)
				member["strike_wing"] = true
				member["authored_formation"] = true
				member.max_hp *= 1.20
				member.hp = member.max_hp
				member.fire = 1.85 + index * 0.20
		var pace := maxf(0.55, 1.65 - wave_elapsed() / 260.0)
		next_spawn = maxf(next_spawn, wave_now()) + 3.0 * pace / (float(stage_spec().spawn_scale) * enemy_cadence_scale() * stage_risk)
	else:
		# Queued slots retain the ordinary cadence, cap and rewards. Elite
		# promotion remains the same one-in-two rule and destination override.
		var elite: bool = (stage in [2, 3, 4] and (encounter_index + seed_value) % 2 == 0) or (expedition_active() and bool(destination_spec().get("elite", false)))
		var leader_id: int = next_id
		for index in range(3):
			var lane: Vector2 = CampaignFormations.position(formation, index)
			var queued := {"kind":str(kinds[index]), "formation_x":lane.x, "formation_y":lane.y}
			if elite:
				queued.merge({"squad":leader_id, "leader":index == 0, "disrupted":false})
			encounter_queue.append(queued)
		if elite:
			_log("ELITE GROUP - break the leader")
	encounter_index += 1
	_log(str(formation[0]).to_upper() + " INCOMING")

func _spawn_opening_scout_screen() -> void:
	if not _uses_world1_opening():
		return
	# A deliberate series of early, attackable contact groups. They grant
	# no XP and leave the combat/draft RNG unchanged. Their first shots have
	# a long lead-in so fragile starters see threats before being punished.
	var times := [1.5, 5.5, 9.0, 21.5]
	if opening_scout_wave >= times.size() or time - stage_start < float(times[opening_scout_wave]):
		return
	var phase: int = opening_scout_wave
	opening_scout_wave += 1
	var count: int = mini(2, maxi(0, mini(_enemy_limit() - _crowd_count(), 3 - _visible_world1_enemies())))
	for index in range(count):
		var enemy_type := "drone" if (phase + index) % 3 == 0 else ("interceptor" if phase != 3 else "gunship")
		var x: float = 135.0 if index == 0 else 405.0
		var y: float = 95.0 if phase < 2 else 120.0
		var rng_before: int = rng.state
		var unit: Array = _spawn_unit(enemy_type, Vector2(x, y + float(index) * 32.0))
		rng.state = rng_before
		for scout in unit:
			_begin_entry(scout)
			scout["opening_scout"] = true
			scout["pressure_wing"] = true
			scout["xp"] = 0
			scout["max_hp"] *= 0.85 if phase < 2 else 0.70
			scout["opening_scout_expires"] = time + 3.8
			scout.hp = scout.max_hp
			scout.fire = 4.5 if phase == 0 else (3.2 if phase == 1 else 2.5)
	if count > 0:
		_log("SCOUT SWEEP - enemies ahead" if phase < 2 else "ESCORTS INCOMING - attack coming")

func _spawn_world1_strike_wing() -> void:
	if not _regular_world1_opening():
		return
	# Three enemies ARRIVE TOGETHER instead of in widely separated singles.
	# Advance the next ordinary spawn by three slots: no three extra XP-bearing
	# kills on top of the regular wave schedule, no change to Hard/Insane.
	var elapsed: float = wave_elapsed()
	var pattern: int = (seed_value + encounter_index * 5) % 3
	var lead := "gunship"
	if elapsed >= 48.0 and pattern >= 0:
		lead = ["shieldguard", "missile_bomber", "sniper"][pattern]
	_send_world1_strike_wing(lead)

func _send_world1_strike_wing(lead: String) -> void:
	var formation: Array = WORLD1_STRIKE_WINGS[lead]
	encounter_index += 1
	for index in range(3):
		for member in _spawn_unit(str(formation[index]), Vector2(100.0 + index * 165.0, 38.0 - index * 16.0)):
			_begin_entry(member)
			member["strike_wing"] = true
			# Only the grouped attackers gain a modest window to reveal their
			# patterns before automatic fire clears the formation.
			member.max_hp *= 1.20
			member.hp = member.max_hp
			member.fire = 1.85 + index * 0.20
	var pace := maxf(0.55, 1.65 - wave_elapsed() / 260.0)
	next_spawn = maxf(next_spawn, wave_now()) + 3.0 * pace / (float(stage_spec().spawn_scale) * enemy_cadence_scale() * stage_risk)
	_log("THREE-SHIP ATTACK")

func _visible_world1_enemies() -> int:
	# Pack members count as a fraction of a ship (see _crowd_count).
	var visible := 0.0
	for enemy in enemies:
		var p: Vector2 = enemy.p
		# Ships still flying in count: they are about to hold the screen.
		if enemy.hp > 0.0 and p.x >= 0.0 and p.x <= WIDTH and (p.y >= 0.0 or enemy.has("arrive_y")) and p.y <= 920.0:
			visible += 1.0 / float(enemy.get("pack_share", 1))
	return ceili(visible - 0.001)

func _spawn_world1_pressure() -> void:
	if not _uses_world1_opening():
		return
	# The opening director fills EMPTY space, not low ship statistics.
	# Extra pressure ships are genuine, attackable enemies, but do not
	# grant XP or turn strong early builds into an endless upgrade fountain.
	var count: int = mini(1, maxi(0, 2 - _visible_world1_enemies()))
	count = mini(count, maxi(0, _enemy_limit() - _crowd_count()))
	if count <= 0:
		return
	for index in range(count):
		var kind: String = ["gunship", "interceptor", "drone"][(seed_value + pressure_waves + index) % 3]
		for wing in _spawn_unit(kind, Vector2(135.0 + 270.0 * index, 72.0 + 30.0 * index)):
			_begin_entry(wing)
			wing["strike_wing"] = true
			wing["pressure_wing"] = true
			wing.xp = 0
			wing.max_hp *= 1.65
			wing.hp = wing.max_hp
			wing.fire = 2.20 + index * 0.20
			# Extra director ships are non-XP presence, not permanent reinforcements.
			# Slow automatic guns must never accumulate an endless no-reward backlog.
			wing["pressure_expires"] = time + 8.0
	pressure_waves += 1
	_log("MORE ENEMIES - no extra XP")

func configure_rival(record: Dictionary) -> bool:
	# Called only for selected regular flights, never by stress fixture
	# constructors. A run has at most one captain regardless of stage.
	if not daily_day.is_empty() or ended or not rival_record.is_empty():
		return false
	if int(record.get("version", 0)) != 1 or int(record.get("id", 0)) <= 0:
		return false
	if str(record.get("name", "")).is_empty() or str(record.get("trait", "")) not in ["charged_barrage", "interceptor_screen", "reactive_shield", "hunter_lock", "mine_scatter"]:
		return false
	rival_record = record.duplicate(true)
	rival_stage = clampi(int(record.get("world_created", 1)), 1, 3)
	rival_spawn_at = 127.0 if rival_stage == 1 else 78.0
	return true

## Start a regular flight at a later world. The skipped worlds still give
## what clearing them would: their level-ups (drafted before the first
## wave), one Prototype pick each and the warp itself. They pay no Cores.
func begin_at_world(world: int) -> bool:
	if world < 2 or world > stage_count() or tick != 0 or stage != 1 or start_world != 1 or not daily_day.is_empty() or endless_enabled:
		return false
	start_world = world
	# Level rises one step per catch-up draft, as it would from XP, so the
	# draft rules that key off the level behave the same as in a full run.
	catch_up_levels = int(START_WORLD_LEVELS[world - 1]) - 1
	pending_levels += catch_up_levels
	if not rival_record.is_empty() and rival_stage < world:
		rival_stage = world
		rival_spawn_at = 78.0
	_queue_skipped_world()
	return true

func skipping_worlds() -> bool:
	return stage < start_world

func _queue_skipped_world() -> void:
	stage_clears = stage
	stage_transition_queued = true
	begin_intermission()

## A skipped world's intermission is a Prototype pick only. The route is
## chosen once, for the world the flight actually starts in.
func _after_skipped_prototype() -> void:
	if stage + 1 >= start_world:
		return
	route_choice = "repair"
	destination_choice = ""
	intermission_step = "ready"
	advance_stage()

## Default pick for catch-up drafts: guns first, then a free ability slot,
## then defense. Same order the balance bot uses.
const AUTO_PICK_ORDER := ["seeker", "pulse", "arc", "lance", "regen", "hull",
	"armor", "munitions", "autoloader", "coolant", "shield", "targeting",
	"repair_bots", "harvester", "amplifier", "nova", "aegis",
	"barrage", "overdrive", "chrono", "mend", "repair"]

# Optional for ordinary campaign flights only. Follow the established
# catch-up priority, but delegate only existing guns, armor or systems.
# Never consume tools, a new active, an evolution or a fusion decision.
func repeat_rank_index() -> int:
	if tech.get("offer","") != "": return -1
	if not expedition_active() or not challenge.is_empty() or intro_run or stage < 2 or stage > 4:
		return -1
	if cards.is_empty() or not pending_build_choices.is_empty() or catch_up_levels > 0 or smuggler_draft_open or hull < 0.40*max_hull:
		return -1
	for card in cards:
		var id: String = card.id
		var rank := int(upgrades.get(id,0))
		if card.tag in ["RECOVERY","MUTATION"]: return -1
		if card.tag == "ABILITY" and (rank == 0 or not fusion_target(id).is_empty()): return -1
		if card.tag == "WEAPON" and rank < 5 and rank+rank_gain(card,rank) >= 5 and not weapon_evolutions.has(id): return -1
	var index := auto_pick_index()
	var pick: Dictionary = cards[index]
	if pick.tag == "ABILITY" or int(upgrades.get(pick.id,0)) == 0 or pick.id not in AUTO_PICK_ORDER: return -1
	return index

func auto_pick_index() -> int:
	var best := 0
	var best_priority := 100
	for index in range(cards.size()):
		var card: Dictionary = cards[index]
		var id: String = str(card.id)
		var priority: int = AUTO_PICK_ORDER.find(id)
		if priority < 0:
			priority = 90
		if not fusion_spec(id).is_empty():
			priority = 4 if int(upgrades.get(id, 0)) < 5 else 14
		if card.tag == "ABILITY" and int(upgrades.get(id, 0)) == 0 and active_slots.size() < Catalog.ACTIVE_SLOTS:
			priority = 0 if id in ["nova", "emp", "flak", "capacitor", "siphon", "jammer"] else 2
		if hull < max_hull * 0.35 and id in ["hull", "repair"]:
			priority = -1
		if priority < best_priority:
			best = index
			best_priority = priority
	return best

## Resolve the current hand and every remaining catch-up draft with the
## default pick. Build decisions (fusions, evolutions) take their defaults.
func auto_finish_catch_up() -> bool:
	if cards.is_empty() or catch_up_levels <= 0:
		return false
	var guard := 0
	while guard < 400:
		guard += 1
		if not cards.is_empty():
			if not choose_card(auto_pick_index()):
				break
			_auto_resolve_build_choices()
		if catch_up_levels <= 0 or pending_levels <= 0:
			break
		_offer_cards()
	return true

func _try_spawn_rival() -> bool:
	if rival_spawned or rival_record.is_empty() or not daily_day.is_empty() or boss_spawned or stage != rival_stage or _crowd_count() >= _enemy_limit() - 3:
		return false
	var kind: String = str(rival_record.get("combat_kind", "gunship"))
	if not content.enemies.has(kind) or kind in ["boss", "boss2", "boss3", "boss4", "boulder"]:
		kind = "gunship"
	_add_enemy(kind, Vector2(270.0, 62.0))
	var captain: Dictionary = enemies[-1]
	_begin_entry(captain)
	captain["rival"] = true
	captain["rival_id"] = int(rival_record.id)
	captain["rival_trait"] = str(rival_record.trait)
	captain["rival_rank"] = mini(3, maxi(1, int(rival_record.get("defeat_count", 1)) + int(rival_record.get("times_escaped", 0))))
	captain["rival_timer"] = 2.8
	captain["rival_shield_left"] = 0.0
	captain["rival_shield_cooldown"] = 0.0
	captain["rival_trait_used"] = 0
	captain.speed *= 0.33
	captain.max_hp = minf(740.0, maxf(160.0, float(captain.max_hp) * 4.5) * (1.0 + 0.15 * float(int(captain.rival_rank) - 1)))
	captain.hp = captain.max_hp
	captain.xp = 0
	captain.fire = 3.2
	rival_spawned = true
	rival_intro_pending = true
	_log("RIVAL SIGHTED - " + str(rival_record.name))
	return true

func _rival_action(enemy: Dictionary, minions: Array) -> void:
	if not bool(enemy.get("rival", false)) or enemy.hp <= 0.0:
		return
	enemy.rival_shield_left = maxf(0.0, float(enemy.get("rival_shield_left", 0.0)) - DT)
	enemy.rival_shield_cooldown = maxf(0.0, float(enemy.get("rival_shield_cooldown", 0.0)) - DT)
	enemy.rival_timer = float(enemy.rival_timer) - DT * (0.45 if chrono_left > 0 else 1.0)
	if enemy.rival_timer > 0.0:
		return
	if jammer_left > 0.0 or emp_left > 0.0:
		enemy.rival_timer = 0.7
		return
	var signature_id: String = str(enemy.rival_trait)
	var power: float = threat_scale() * stage_risk * (1.0 + 0.12 * float(int(enemy.rival_rank) - 1))
	match signature_id:
		"charged_barrage":
			if charges.size() < 3:
				var predicted: float = ship_position(time + 1.9).x
				for offset in [-35.0, 35.0]:
					charges.append({"source":int(enemy.id), "x":clampf(predicted + offset, 36.0, 504.0), "remaining":1.9, "duration":1.9, "damage":19.0 * power})
				_log("RIVAL BARRAGE - two heavy beams charging")
			enemy.rival_timer = 9.5
		"hunter_lock":
			if charges.size() < 3:
				charges.append({"source":int(enemy.id), "x":clampf(ship_position(time + 1.6).x, 35.0, 505.0), "remaining":1.6, "duration":1.6, "damage":24.0 * power})
				_log("RIVAL ATTACK - use a defense ability")
			enemy.rival_timer = 7.0
		"interceptor_screen":
			if int(enemy.rival_trait_used) < 1 and _crowd_count() + minions.size() <= _enemy_limit() - 3:
				for side in [-1.0, 1.0]:
					minions.append({"kind":"interceptor", "p":enemy.p + Vector2(side * 70.0, 25.0), "rival_escort":true})
				enemy.rival_trait_used = 1
				_log("RIVAL ESCORT - two interceptors launched")
			enemy.rival_timer = 11.0
		"mine_scatter":
			for side in [-1.0, 0.0, 1.0]:
				bullets.append({"p":enemy.p + Vector2(side*55.0,20.0), "v":Vector2(side*12.0,90.0), "damage":12.0*power, "kind":"mine", "fuse":3.8, "hp":15.0, "source":"rival"})
			_log("RIVAL MINES - three lanes blocked")
			enemy.rival_timer = 10.0
		"reactive_shield":
			# Reacts to real incoming damage in _damage_enemy, not a flat buff.
			enemy.rival_timer = 8.0

func _spawn_hazard() -> void:
	if _crowd_count() >= _enemy_limit() - 1:
		return
	var kind := "station"
	match ((stage - 1) % int(content.stage_count)) + 1:
		1: kind = "boulder" if rng.randf() < 0.65 else "station"
		2: kind = "arc_spire" if rng.randf() < 0.7 else "station"
		3: kind = "forge_turret" if rng.randf() < 0.6 else "slag_bomber"
		4: kind = "gravity_sentinel" if rng.randf() < 0.65 else "void_lancer"
	_add_enemy(kind, Vector2(rng.randf_range(85, 455), -65))
	_log("Incoming %s" % kind.replace("_", " "))

func _spawn_boss() -> void:
	encounter_queue.clear()
	late_boss_phase = 0
	boss_spawned = true
	boss_spawn_time = time
	if secret_entered:
		hijacked_ships.clear()
		secret_intro_pending = true
		archive_next_attack = time + 1.6
		archive_attack = ""
		archive_phase = 0
		archive_phase_released = false
		archive_exposed_until = time + 1.6
	# The safeguard is once per stage; spawning the boss must not recharge it.
	enemies.clear()
	bullets.clear()
	charges.clear()
	shield = max_shield
	hull = minf(max_hull, hull + 15)
	heavy_ready_at = time + 3.0
	var spec := stage_spec()
	boss_attack_pattern = ["sweep", "crossfire", "delayed fan"][(seed_value + stage * 11) % 3]
	if campaign_choreography_active() and stage == 1:
		_log("HARVESTER - MISSILES, GUNFIRE, BEAM")
	elif campaign_choreography_active() and stage == 4:
		_log("VOID REGENT - DESTROY THE PYLONS")
	else:
		_log("BOSS WARNING - %s attack" % boss_attack_pattern.to_upper())
	# Progression difficulties need stronger boss fights without making
	# World 1 tankier than World 2. The World 2 bridge maintains ascending
	# boss HP; Worlds 3 and 4 naturally exceed that threshold.
	var opener_boss_scale := 1.0
	if difficulty in ["hard", "insane"]:
		if stage == 1:
			opener_boss_scale = 6.5 if difficulty == "hard" else 5.5
		elif stage == 2:
			opener_boss_scale = 2.5
	var hp := float(spec.boss_hp) * threat_scale() * stage_risk * opener_boss_scale * enemy_health_multiplier() * boss_health_pressure()
	if archive_boss_reworked():
		# Insane already multiplies legacy HP by 2x threat and 1.85 boss pressure.
		# Avoid double-stacking durability while preserving a stronger absolute boss.
		hp *= (3.5 if difficulty == "insane" else 6.0) if archive_challenge_version >= 4 else 4.0
	var boss_id: int = next_id
	enemies.append({"id": boss_id, "kind": str(spec.boss), "p": Vector2(270, 135), "hp": hp, "max_hp": hp, "speed": 0.0, "fire": 1.0, "xp": 0, "phase": 0.0})
	next_id += 1
	_begin_entry(enemies[-1])
	if campaign_choreography_active() and str(spec.boss) in ["boss", "boss4"]:
		enemies[-1]["campaign_attack_index"] = 0
	if _regent_paced():
		enemies[-1]["phase_since"] = time + REGENT_ENTRY_SECONDS
	for part in content.boss_modules.get(str(spec.boss), []):
		var part_hp: float = float(part.hp) * threat_scale() * stage_risk * float(stage_spec().get("module_scale", 1.0)) * opener_boss_scale * enemy_health_multiplier() * boss_health_pressure()
		enemies.append({"id": next_id, "kind": "boss_module", "role": str(part.role), "name": str(part.name), "parent": boss_id, "offset": Vector2(float(part.offset_x), float(part.offset_y)), "p": Vector2(270 + float(part.offset_x), 135 + float(part.offset_y)), "hp": part_hp, "max_hp": part_hp, "speed": 0.0, "fire": 999999.0, "xp": 0, "phase": 0.0})
		next_id += 1
	if archive_boss_reworked():
		# Real visible emitters, not a timed invulnerability barrier. They
		# receive normal gun/ability damage and never yield XP or Cores.
		for side in [-1, 1]:
			var offset := Vector2(side * 112.0, 40.0)
			enemies.append({"id":next_id,"kind":"boss_module","role":"archive_emitter","name":"Lockdown emitter","parent":boss_id,"offset":offset,"p":Vector2(270,135)+offset,"hp":hp*0.16,"max_hp":hp*0.16,"speed":0.0,"fire":999999.0,"xp":0,"phase":0.0,"phase_objective":true,"no_reward":true})
			next_id += 1
	_log(str(spec.boss_name) + " arrived - %d targetable modules" % _alive_modules())

func _late_boss_objective_role() -> String:
	return "vent" if stage == 3 else "pylon"

# Regular campaign flights only. Daily, Weekly and Gauntlet results stay
# comparable, and a fight saved before this rule has no phase_since mark.
func _regent_paced() -> bool:
	return stage == 4 and not secret_entered and expedition_active() and challenge.is_empty() and daily_day.is_empty()

# The lowest the core can go right now. On a paced Regent it falls steadily to
# the phase threshold, so damage always shows and slower builds never notice.
func _late_boss_floor(core: Dictionary) -> float:
	var threshold := _late_boss_threshold(core)
	if stage != 4 or not core.has("phase_since"):
		return threshold
	var start: float = float(core.max_hp) * [1.0, 0.65, 0.35][late_boss_phase]
	var left: float = 1.0 - clampf((time - float(core.phase_since)) / REGENT_PHASE_SECONDS, 0.0, 1.0)
	return threshold + (start - threshold) * left

func _regent_braced() -> bool:
	var core := _boss_core()
	if core.is_empty() or not core.has("phase_since"):
		return false
	var floor_hp := _late_boss_floor(core)
	return floor_hp > _late_boss_threshold(core) + 0.01 and float(core.hp) <= floor_hp + float(core.max_hp) * 0.02

func _late_boss_threshold(core: Dictionary) -> float:
	# Thresholds reject only overkill that would bypass visible mechanics.
	# Reaching them and breaking actual modules triggers the next phase now.
	if stage == 3:
		if late_boss_phase == 0:
			return float(core.max_hp) * 0.65
		if late_boss_phase == 1:
			return float(core.max_hp) * 0.30
		return float(core.max_hp) * 0.06 if _alive_modules("vent") > 0 else 0.0
	if late_boss_phase == 0:
		return float(core.max_hp) * 0.65
	if late_boss_phase == 1:
		return float(core.max_hp) * 0.35
	return 0.0

func _spawn_late_boss_objectives(core: Dictionary) -> void:
	# Use the existing part art and HP. Respawned components are real targets
	# but award no kills, XP, module bounty or additional Cores.
	var role := _late_boss_objective_role()
	var templates: Array = content.boss_modules.get(str(core.kind), [])
	if templates.is_empty():
		return
	var blueprint: Dictionary = templates[0]
	var positions: Array[Vector2] = []
	if stage == 3:
		if late_boss_phase == 1:
			positions.append(Vector2(-76.0, 52.0))
			positions.append(Vector2(76.0, 52.0))
		else:
			positions.append(Vector2(0.0, 74.0))
	elif late_boss_phase == 1:
		positions.append(Vector2(-92.0, 38.0))
		positions.append(Vector2(92.0, 38.0))
	var hp: float = float(blueprint.hp) * threat_scale() * stage_risk * float(stage_spec().get("module_scale", 1.0)) * enemy_health_multiplier() * boss_health_pressure()
	for offset in positions:
		var name: String = "Reconfigured Cooling Vent" if role == "vent" else "Reconfigured Shield Pylon"
		enemies.append({"id":next_id, "kind":"boss_module", "role":role, "name":name,
			"parent":int(core.id), "offset":offset, "p":core.p + offset,
			"hp":hp, "max_hp":hp, "speed":0.0, "fire":999999.0, "xp":0,
			"phase":0.0, "phase_objective":true, "no_reward":true})
		next_id += 1

func _late_boss_phase_surge(core: Dictionary) -> void:
	# Immediate dodgeable attack, no fixed invulnerability or pacing wait.
	var count: int = 7 if stage == 3 else 9
	var aim: Vector2 = ship_position(time + 1.4)
	var direction: Vector2 = (aim - core.p).normalized()
	for i in range(count):
		var angle: float = (float(i) - float(count - 1) * 0.5) * 0.16
		bullets.append({"p":core.p, "v":direction.rotated(angle) * 240.0,
			"damage":3.6 * threat_scale() * boss_projectile_damage_multiplier(),
			"kind":"heat" if stage == 3 else "void", "source":str(core.kind)})
	effects.append({"kind":"ion-burst", "p":core.p, "radius":135.0,
		"life":0.72, "max_life":0.72, "born":tick})

func _advance_late_boss_phase(core: Dictionary) -> void:
	if not boss_spawned or secret_entered or stage not in [3, 4] or core.is_empty() or float(core.hp) <= 0.0 or late_boss_phase >= 2:
		return
	if _alive_modules(_late_boss_objective_role()) > 0:
		return
	if float(core.hp) > _late_boss_threshold(core) + 0.01:
		return
	late_boss_phase += 1
	if core.has("phase_since"):
		core["phase_since"] = time
	_spawn_late_boss_objectives(core)
	_late_boss_phase_surge(core)
	if campaign_choreography_active() and stage == 4:
		core["campaign_attack_index"] = 0
		core.fire = minf(float(core.fire), 0.8)
		if late_boss_phase == 2:
			# The unshielded Regent opens with two visible flanking bursts.
			for side in [-1, 1]:
				var origin: Vector2 = core.p + Vector2(side * 84.0, 25.0)
				var direction: Vector2 = (ship_position(time + 1.4) - origin).normalized()
				for i in range(5):
					bullets.append({"p":origin, "v":direction.rotated((i - 2) * 0.20) * 210.0, "damage":2.1 * threat_scale() * boss_projectile_damage_multiplier(), "kind":"gravity" if side < 0 else "void", "source":"boss4"})
				effects.append({"kind":"ion-burst", "p":origin, "radius":100.0, "life":0.80, "max_life":0.80, "born":tick})
	effects.append({"kind":"boss-phase-break", "p":core.p, "phase":late_boss_phase + 1, "life":1.0, "max_life":1.0, "born":tick})
	_log("%s · PHASE %d/3 · %s" % [str(stage_spec().boss_name).to_upper(), late_boss_phase + 1, boss_phase_label()])

func advance_stage() -> bool:
	if not stage_transition_queued or stage_clears != stage:
		return false
	if stage >= stage_count():
		stage_transition_queued = false
		ended = true
		won = true
		_log("The Archive is free · secret route complete" if secret_entered else "The Citadel has fallen - full run complete")
		return true
	if intermission_step != "ready" or route_choice not in ["repair", "overclock", "bounty"]:
		return false
	signature.clear()
	if not tech.is_empty():
		if Tech.expanded(self):
			tech.blueprint = ""
			tech.payloads.clear()
			tech.elite = false
		tech.ammo = 0
		tech.queue.clear()
		tech.allies.clear()
		tech.offer = ""
	stage += 1
	if not campaign_choreography_active():
		hijacked_ships.clear()
	_queue_weapon_evolutions()
	_try_fuse()
	signal_status = ""
	signal_until = 0.0
	if secret_entered:
		archive_next_attack = time + 24.0
		secret_intro_pending = true
	if artifact_id == "arsenal_roulette":
		# Move existing ranks, rather than gifting or destroying upgrades.
		# A weapon carrying a mutation is pinned: its ranks stay put so the
		# mutation can never be stranded on a weapon rotated down to rank 0.
		# The remaining weapons rotate among themselves in the usual order.
		var cycle: Array = []
		for weapon in ["pulse", "seeker", "arc", "lance"]:
			if not _weapon_has_mutation(weapon):
				cycle.append(weapon)
		if cycle.size() >= 2:
			var before: Array = cycle.map(func(w): return int(upgrades[w]))
			for i in range(cycle.size()):
				upgrades[cycle[i]] = before[(i - 1 + cycle.size()) % cycle.size()]
		_log("ARSENAL SHIFT - gun ranks moved to the next gun")
	stage_casts.clear()
	tactician_counter_used = false
	engineer_service_used = false
	ace_chain = 0
	ace_chain_left = 0.0
	hunter_target_id = -1
	hunter_mark_left = 0.0
	hunter_mark_cooldown = 0.0
	banishes_left += int(meta.banish_relay)
	escort_left = 0.0
	escort_timer = 0.0
	ion_mines.clear()
	encounter_index = 0
	encounter_queue.clear()
	spawn_rhythm_slot = 0
	# Local target locks cannot track enemies across a warp.
	engine_execution_target = -1
	engine_execution_hits = 0
	engine_siege_target = -1
	engine_siege_stacks = 0
	engine_storm_marks.clear()
	engine_prism_target = -1
	engine_prism_hits = 0
	engine_fortress_charge = 0.0
	engine_salvage_charge = 0.0
	wave_drift = 0.0
	next_encounter_at = wave_now() + 55.0 + float((seed_value + stage * 13) % 23)
	next_pressure_wave_at = wave_now() + 8.0
	pressure_waves = 0
	endless_stage_spec.clear()
	stage_start = time
	_schedule_merchant()
	boss_spawned = false
	boss_spawn_time = 0.0
	stage_transition_queued = false
	intermission_step = ""
	prototype_offers.clear()
	enemies.clear()
	bullets.clear()
	shots.clear()
	charges.clear()
	effects.clear()
	stage_power = _route_value("power", 1.35 if route_choice == "overclock" else 1.0)
	stage_risk = _route_value("risk", 1.30 if route_choice == "bounty" else 1.0)
	stage_defense = _route_value("defense", 0.65 if route_choice == "repair" else 1.0)
	var destination: Dictionary = destination_spec()
	if expedition_active() and destination.has("damaged_defense") and hull < max_hull * 0.80:
		stage_defense = float(destination.damaged_defense)
	stage_fire_rate = _route_value("fire", 1.20 if route_choice == "overclock" else 1.0)
	var repair_fraction := _route_value("repair", 0.70 if route_choice == "repair" else (0.10 if route_choice == "overclock" else 0.40))
	hull = minf(max_hull, hull + max_hull * (repair_fraction + meta.warp_repairs * 0.04))
	shield = max_shield * _route_value("shield", 0.50 if route_choice == "overclock" else 1.0)
	route_offers.clear()
	mutation_offers.clear()
	safeguard_used = false
	shieldstorm_pulse_used = false
	next_spawn = wave_now() + 1.5
	next_hazard = wave_now() + 15.0
	heavy_ready_at = time + 10.0
	# No free level-up between worlds: the drafts in the world are plenty.
	# The Bounty route still pays its extra pick.
	smuggler_draft_pending = false
	smuggler_draft_open = false
	if not secret_entered:
		var picks: int = int(_route_value("picks", 1.0 if route_choice == "bounty" else 0.0))
		if expedition_active() and bool(destination.get("wildcard", false)):
			picks = Expedition.wildcard_picks(seed_value, stage)
			_log("Uncharted cache: %d bonus upgrades" % picks)
		smuggler_draft_pending = expedition_active() and bool(destination.get("curated", false))
		pending_levels += picks
		rerolls_left += int(_route_value("rerolls", 0.0))
	_log("STAGE %d - %s - %s" % [stage, stage_name(), str(destination.get("name", route_choice.to_upper() + " ROUTE"))])
	if skipping_worlds():
		_queue_skipped_world()
	note_codex()
	return true

# Historical test shim; regular gameplay always uses both decisions.
func _enter_stage_two() -> void:
	if begin_intermission():
		choose_prototype(0)
		choose_route("repair")
	advance_stage()

func _update_enemies() -> void:
	var pace := 0.45 if chrono_left > 0 else 1.0
	var minions: Array = []
	for enemy in enemies:
		if enemy.hp <= 0:
			continue
		# Visual scouts peel away on schedule. They cannot soak automatic
		# fire for an entire wave, escape to inflict hazard damage, or
		# starve low-DPS Bulwark/Haven starters of normal enemy XP.
		if bool(enemy.get("opening_scout", false)) and time >= float(enemy.get("opening_scout_expires", 999999.0)):
			enemy.hp = -1.0
			continue
		if bool(enemy.get("pressure_wing", false)) and time >= float(enemy.get("pressure_expires", 999999.0)):
			enemy.hp = -1.0
			continue
		var kind: String = enemy.kind
		if kind == "boss_module":
			var core: Dictionary = _boss_core()
			if core.is_empty():
				enemy.hp = -1.0
			else:
				enemy.p = core.p + enemy.offset
			continue
		if kind == HiddenSector.BOSS:
			enemy.p.x = 270.0 + sin((time - boss_spawn_time) * 0.68) * 99.0
			enemy.p.y = 154.0 + cos((time - boss_spawn_time) * 0.52) * 16.0
			_archive_index_fire(enemy)
			continue
		var arriving: bool = enemy.has("arrive_y")
		if arriving:
			_advance_entry(enemy)
		if HiddenSector.ENEMIES.has(kind):
			_update_archive_enemy(enemy, pace, arriving)
			continue
		if kind.begins_with("boss"):
			enemy.p.x = 270.0 + sin(time * (0.7 + stage * 0.16)) * (100.0 + stage * 9.0)
		else:
			if not arriving:
				enemy.p.y += enemy.speed * DT * pace
			if kind == "interceptor":
				enemy.p.x += cos(time * 4.2 + enemy.phase) * 135.0 * DT * pace
			elif kind in ["rusher", "ember_hunter", "storm_weaver"]:
				enemy.p.x = move_toward(enemy.p.x, ship_position().x, (28.0 if kind == "rusher" else 65.0) * DT * pace)
			elif kind == "phase_stalker" and (not bool(enemy.get("authored_formation", false)) or (not arriving and enemy.p.y >= 0.0)):
				var cycle: int = floori((time - stage_start + float(enemy.phase)) / 2.8)
				if int(enemy.get("blink", -1)) != cycle:
					enemy.blink = cycle
					enemy.p.x = clampf(270.0 + sin(cycle * 2.7 + enemy.phase) * 175.0, 52.0, 488.0)
					effects.append({"kind":"phase", "p":enemy.p, "life":0.50, "max_life":0.50, "born":tick})
			elif kind in ["minelayer", "slag_bomber", "echo_carrier"]:
				enemy.p.x += sin(time * 3.0 + enemy.phase) * 48.0 * DT * pace
			else:
				enemy.p.x += sin(time * 1.8 + enemy.phase) * 12.0 * DT * pace
			enemy.p.x = clampf(enemy.p.x, 35, 505)
		if kind == "boulder":
			if enemy.p.y > 945.0:
				enemy.hp = -1.0
			elif enemy.p.distance_to(ship_position()) < 44.0:
				_hit(17.0, "hazard", "Boulder collision")
				enemy.hp = -1.0
			continue
		# Authored enemies enter the visible field before opening fire or
		# issuing a beam warning. Old Daily and opener scripts are unchanged.
		if bool(enemy.get("authored_formation", false)) and (arriving or enemy.p.y < 0.0):
			continue
		enemy.fire -= DT * pace * float(stage_spec().get("fire_scale", 1.0))
		if campaign_choreography_active() and enemy.has("campaign_attack_index"):
			if not arriving and enemy.fire <= 0.0:
				_campaign_boss_attack(enemy)
			continue
		_rival_action(enemy, minions)
		if (kind in ["sniper", "void_lancer"] or kind.begins_with("boss")) and time >= heavy_ready_at and charges.is_empty() and jammer_left <= 0.0 and emp_left <= 0.0:
			var lead := 2.15 if kind.begins_with("boss") and stage > 1 and boss_attack_pattern == "delayed fan" else 1.8
			var damage := (28.0 if kind in ["sniper", "void_lancer"] else (29.0 + stage * 6.0)) * threat_scale()
			if kind.begins_with("boss"):
				damage *= boss_projectile_damage_multiplier()
			# Late World 1 beam pressure is answerable by Aegis/EMP/Nova/Jammer.
			# This changes damage, not XP or the visible charge warning.
			if stage == 1 and wave_elapsed() >= 110.0:
				damage *= 1.20
				if difficulty == "hard":
					damage *= 1.30
				elif difficulty == "insane":
					damage *= 1.50
			if kind == "boss" and stage == 1:
				damage *= opener_boss_enrage()
			var beam_count := 2 if kind == "boss4" and _alive_modules("pylon") > 0 else 1
			for beam in range(beam_count):
				var pattern_shift := 0.0
				# Keep the primary heavy beam aimed at the ship. Only auxiliary
				# lanes sweep or crossfire; timing the counter must stay valuable.
				if beam > 0 and kind.begins_with("boss") and boss_attack_pattern == "sweep":
					pattern_shift = sin((time - boss_spawn_time) * 0.72) * 75.0
				elif beam > 0 and kind.begins_with("boss") and boss_attack_pattern == "crossfire":
					pattern_shift = 62.0 if beams_fired % 2 == 0 else -62.0
				var target_x: float = ship_position(time + lead).x + (beam * 2 - beam_count + 1) * 68.0 + pattern_shift
				charges.append({"source": enemy.id, "x": clampf(target_x, 35.0, 505.0), "remaining": lead, "duration": lead, "damage": damage})
				if tactical_rules() and kind in ["boss2","boss3"]:
					charges[-1].boss_window = true
			var beam_interval := 7.5 if stage == 1 else (6.0 if stage == 2 else (5.7 if stage == 3 else (4.4 if _alive_modules("pylon") == 0 else 5.8)))
			# Early Citadel lancer beams were stacking before new builds could adapt.
			# The boss retains its original heavy cadence and two-lane pylon phase.
			if stage == 4 and not boss_spawned and wave_elapsed() < 135.0:
				beam_interval = maxf(beam_interval, 7.8)
			heavy_ready_at = time + beam_interval
			_log("%s charging a big beam" % kind.replace("_", " "))
		if enemy.fire <= 0.0:
			# A player who cannot manually steer or aim should not face a
			# never-ending crossfire just because slow starter guns left six
			# enemies alive. Preserve the visible formation and normal XP,
			# but stagger ordinary volleys once 14 hostile shots already fly.
			# Clearer before 30s (few volleys), reactive when genuinely crowded.
			if stage == 1 and difficulty == "normal" and daily_day.is_empty() and not boss_spawned and _visible_world1_enemies() >= 5 and bullets.size() >= 14:
				enemy.fire = 0.40
				continue
			# An opening salvo from a very slow turret should emerge
			# at the top edge, not be held until deep into the playfield.
			# This applies only to the HP-tested shooters in Worlds 2+;
			# their later volleys use their existing interval unchanged.
			if stage > 1 and is_pressure_shooter(kind) and enemy.p.y < 0.0:
				enemy.fire = 0.0
				continue
			# Jammer and EMP still cancel boss beams, but the Harvester
			# gradually adapts after a prolonged advanced-difficulty fight.
			# It keeps firing its dodgeable projectile fans instead of
			# allowing an infinite healing + jamming stalemate.
			var boss_overload := kind == "boss" and stage == 1 and difficulty != "normal" and time - boss_spawn_time >= 75.0
			if (jammer_left > 0.0 or emp_left > 0.0) and not boss_overload:
				enemy.fire = 0.5
				continue
			if kind.begins_with("boss"):
				enemy.fire = ((2.1 if stage == 1 else maxf(1.1, 1.8 - stage * 0.15)) / boss_projectile_rate_multiplier()) * projectile_interval_factor(kind)
				if campaign_choreography_active() and kind == "boss3":
					enemy.fire *= [1.0, 0.94, 0.85][late_boss_phase]
			else:
				# Carrier attacks also launch minions; do not accelerate their
				# launch cycle and accidentally create more XP on Insane.
				var attack_scale := enemy_cadence_scale() if kind in ["carrier", "echo_carrier"] else enemy_fire_scale()
				enemy.fire = (float(content.enemies[kind].interval) / attack_scale) * projectile_interval_factor(kind)
				# Elite wingmen fire about 20% more volleys only while their
				# marked leader survives. Destroying it restores normal pacing.
				if _elite_leader_active(enemy):
					enemy.fire *= 0.80
			# More shots late in World 1, without granting additional enemy XP.
			# Boss attacks begin unchanged; the first telegraph stays readable.
			# Fire more often late in the opener on advanced difficulties.
			# Extra enemy kills would grant XP and weaken this pressure curve.
			if stage == 1 and wave_elapsed() >= 65.0 and not kind.begins_with("boss"):
				if difficulty == "hard":
					enemy.fire *= 0.65
				elif difficulty == "insane":
					enemy.fire *= 0.55
			if stage == 1 and wave_elapsed() >= 110.0:
				if kind == "boss":
					if time - boss_spawn_time >= 18.0:
						enemy.fire *= 0.80
				else:
					enemy.fire *= 0.80
			if kind == "boss4" and boss_phase_label() == "FINAL ONSLAUGHT":
				enemy.fire *= 0.70
			var flight_time: float = enemy.p.distance_to(ship_position()) / 215.0
			flight_time = enemy.p.distance_to(ship_position(time + flight_time)) / 215.0
			var aim: Vector2 = ship_position(time + flight_time)
			if decoy_left > 0.0:
				aim = Vector2(70 if ship_position().x > 270 else 470, 700)
			var direction: Vector2 = (aim - enemy.p).normalized()
			if kind == "boss2" and _alive_modules("launch_bay") > 0:
				var launch_cycle: int = floori((time - boss_spawn_time) / 5.0)
				if int(enemy.get("last_launch", -1)) < launch_cycle:
					enemy.last_launch = launch_cycle
					for bay in enemies:
						if bay.kind == "boss_module" and bay.hp > 0 and bay.role == "launch_bay" and _crowd_count() + minions.size() < _enemy_limit() - 2:
							minions.append({"p":bay.p + Vector2(0, 25), "kind":"storm_weaver"})
							if campaign_choreography_active():
								effects.append({"kind":"ion-burst", "p":bay.p, "radius":48.0, "life":0.55, "max_life":0.55, "born":tick})
					_log("Storm Carrier launched fighters - shoot its bays")
			if kind in ["carrier", "echo_carrier"]:
				if _crowd_count() + minions.size() < _enemy_limit() - 2:
					minions.append({"p": enemy.p + Vector2(rng.randf_range(-30, 30), 28), "kind":"phase_stalker" if kind == "echo_carrier" else "drone"})
				bullets.append({"p": enemy.p, "v": direction * 165.0, "damage": 2.0 * threat_scale(), "kind": "void" if kind == "echo_carrier" else "chaff", "source": "rival" if bool(enemy.get("rival", false)) else kind})
			elif kind in ["minelayer", "slag_bomber"]:
				var is_slag := kind == "slag_bomber"
				bullets.append({"p": enemy.p, "v": Vector2(0, 75 if is_slag else 62), "damage": (18.0 if is_slag else 12.0) * threat_scale(), "kind": "slag" if is_slag else "mine", "hp": 18.0 if is_slag else 14.0, "fuse": 2.9 if is_slag else 3.4, "source": "rival" if bool(enemy.get("rival", false)) else kind})
			else:
				var count := 3
				if kind == "gunship": count = 5
				elif kind in ["interceptor", "rusher"]: count = 2
				elif kind in ["arc_spire", "forge_turret"]: count = 9
				elif kind == "gravity_sentinel": count = 7
				elif kind.begins_with("boss"):
					count = 9 + stage * 2
					# World 1 boss adds real dodgable fire after the first
					# telegraphs. No guaranteed hits or synthetic failure rule.
					if stage == 1 and time - boss_spawn_time >= 15.0:
						if difficulty == "hard":
							count += 6
						elif difficulty == "insane":
							count += 8
				if kind == "boss4" and boss_phase_label() == "FINAL ONSLAUGHT":
					count += 6
				var bullet_kind := "chaff"
				match kind:
					"ion_frigate", "arc_spire", "storm_weaver": bullet_kind = "ion"
					"corroder": bullet_kind = "corrosion"
					"disruptor": bullet_kind = "disrupt"
					"ember_hunter", "forge_turret", "boss3": bullet_kind = "heat"
					"phase_stalker", "void_lancer", "boss4": bullet_kind = "void"
					"gravity_sentinel": bullet_kind = "gravity"
				if kind == "boss4" and floori(time * 0.5) % 2 == 0:
					bullet_kind = "gravity"
				for i in range(count):
					var angle: float = (i - (count - 1) / 2.0) * (0.19 if kind in ["arc_spire", "forge_turret"] else 0.15)
					bullets.append({"p": enemy.p, "v": direction.rotated(angle) * (260.0 if kind in ["ember_hunter", "phase_stalker"] else 215.0), "damage": (2.1 if kind.begins_with("boss") else (1.25 if kind in ["rusher", "interceptor"] else 1.6)) * threat_scale() * (boss_projectile_damage_multiplier() if kind.begins_with("boss") else 1.0) * (opener_boss_enrage() if kind == "boss" else 1.0), "kind": bullet_kind, "source": "rival" if bool(enemy.get("rival", false)) else kind})
				if kind in ["gunship", "missile_bomber", "station", "boss2", "boss4"]:
					var volley := (1 if _alive_modules("launch_bay") == 0 else 3) if kind == "boss2" else (3 if kind == "boss4" else (2 if kind == "missile_bomber" else 1))
					if campaign_choreography_active() and kind == "boss2":
						volley = 1 + _alive_modules("launch_bay")
					for i in range(volley):
						bullets.append({"p": enemy.p + Vector2((i * 2 - volley + 1) * 13, 0), "v": direction.rotated((i * 2 - volley + 1) * 0.10) * (175.0 if kind == "missile_bomber" else 140.0), "damage": (11.0 if kind == "missile_bomber" else 12.0) * threat_scale() * (boss_projectile_damage_multiplier() if kind.begins_with("boss") else 1.0), "kind":"ordnance", "hp":12.0, "source":"rival" if bool(enemy.get("rival", false)) else kind})
				if kind == "boss3" and _alive_modules("vent") > 0:
					for i in range(2):
						bullets.append({"p":enemy.p + Vector2((i * 2 - 1) * 70, 10), "v":Vector2(0, 95), "damage":18.0 * threat_scale() * boss_projectile_damage_multiplier(), "kind":"slag", "hp":18.0, "fuse":3.2, "source":"rival" if bool(enemy.get("rival", false)) else kind})
				# A pack shares one volley timer, so it fires like one ship, and
				# fires less as members fall: a lone survivor of a mostly
				# destroyed pack is not a full-strength gunship.
				if enemy.has("pack_id"):
					var mates: Array = enemies.filter(func(m): return float(m.hp) > 0.0 and int(m.get("pack_id", -1)) == int(enemy.pack_id))
					enemy.fire *= float(enemy.pack_share) / float(maxi(1, mates.size()))
					for mate in mates:
						mate.fire = enemy.fire
		if enemy.p.y > 885:
			if bool(enemy.get("rival", false)) and rival_outcome.is_empty():
				rival_outcome = "escaped"
				_log(str(rival_record.get("name", "Rival")) + " escaped")
			enemy.hp = -1.0
			if kind not in ["boulder", "station"]:
				_hit(5.0 / float(enemy.get("pack_share", 1)), "hazard", "Escaped " + kind)
	enemies = enemies.filter(func(e): return e.hp > 0.0)
	for minion in minions:
		if _crowd_count() < _enemy_limit():
			_add_enemy(str(minion.kind), minion.p)
			if bool(minion.get("rival_escort", false)):
				enemies[-1]["rival_escort"] = true
				enemies[-1]["xp"] = 0

# The Harvester and Regent now take distinct turns rather than firing every
# weapon on independent clocks. Phase progress is still driven by real damage.
func _campaign_boss_attack(core: Dictionary) -> void:
	var kind: String = str(core.kind)
	var harvester: bool = kind == "boss"
	var final: bool = kind == "boss4" and late_boss_phase == 2
	var count: int = 3 if harvester or not final else 4
	var attack: int = posmod(int(core.campaign_attack_index), count)
	var jammed: bool = jammer_left > 0.0 or emp_left > 0.0
	var overload: bool = harvester and difficulty != "normal" and time - boss_spawn_time >= 75.0
	if jammed and not overload:
		core.fire = 0.5
		return
	if not charges.is_empty():
		core.fire = 0.25
		return
	var beam: bool = attack == count - 1
	var interval: float = ((2.1 if harvester else 1.2) / boss_projectile_rate_multiplier()) * projectile_interval_factor(kind)
	if harvester and time - boss_spawn_time >= 18.0:
		interval *= 0.80
	if final:
		interval *= 0.70
	core.fire = interval
	if beam:
		if jammed: # A suppressed charge cannot prevent the next physical salvo.
			core.campaign_attack_index += 1
			return
		if time < heavy_ready_at:
			core.fire = maxf(0.1, heavy_ready_at - time)
			return
		var lead: float = 1.8
		var damage: float = (29.0 + stage * 6.0) * threat_scale() * boss_projectile_damage_multiplier()
		if harvester:
			damage *= 1.20 * opener_boss_enrage()
			if difficulty == "hard":
				damage *= 1.30
			elif difficulty == "insane":
				damage *= 1.50
		var lanes: Array = enemies.filter(func(e): return e.kind == "boss_module" and str(e.get("role", "")) == "pylon" and e.hp > 0.0) if not harvester else []
		if lanes.is_empty():
			lanes.append(core)
		var aim_x: float = ship_position(time + lead).x
		for i in range(lanes.size()):
			var shift: float = float(i * 2 - lanes.size() + 1) * 68.0
			if tactical_rules():
				# Aim the lead emitter at the actual path. Project the flank
				# toward open space so edge clamping never stacks two hits.
				shift = 0.0 if i == 0 else (118.0 if aim_x < 270.0 else -118.0)
			charges.append({"source":int(lanes[i].id), "x":clampf(aim_x + shift, 35.0, 505.0), "remaining":lead, "duration":lead, "damage":damage})
			if tactical_rules():
				charges[-1].boss_window = true
		heavy_ready_at = time + (7.5 if harvester else (4.4 if final else 5.8))
		core.fire = maxf(interval, lead + 0.30)
		core["campaign_attack_label"] = "BEAM CHARGING - INTERRUPT"
		_log("HARVESTER - CHARGED BEAM" if harvester else "REGENT - BEAM CHARGING")
	else:
		var flight_time: float = core.p.distance_to(ship_position()) / 215.0
		var aim: Vector2 = ship_position(time + flight_time)
		if decoy_left > 0.0:
			aim = Vector2(70 if ship_position().x > 270 else 470, 700)
		var direction: Vector2 = (aim - core.p).normalized()
		var multiplier: float = threat_scale() * boss_projectile_damage_multiplier() * (opener_boss_enrage() if harvester else 1.0)
		if (harvester and attack == 0) or (final and attack == 2):
			var missiles: int = 2 if harvester else 3
			for i in range(missiles):
				var spread: float = float(i * 2 - missiles + 1)
				bullets.append({"p":core.p + Vector2(spread * 24.0, 12.0), "v":direction.rotated(spread * 0.12) * 140.0, "damage":12.0 * multiplier, "kind":"ordnance", "hp":12.0, "source":kind})
			core["campaign_attack_label"] = "MISSILE BARRAGE"
			_log("HARVESTER - MISSILES" if harvester else "REGENT - MISSILE BARRAGE")
		else:
			var shot_kind: String = "chaff"
			var shots_count: int = 11
			var spread: float = 0.15
			if harvester:
				if time - boss_spawn_time >= 15.0:
					shots_count += 6 if difficulty == "hard" else (8 if difficulty == "insane" else 0)
			else:
				var pylons: Array = enemies.filter(func(e): return e.kind == "boss_module" and str(e.get("role", "")) == "pylon" and e.hp > 0.0)
				# Left pylon powers gravity, right pylon powers void. Breaking
				# one removes its status barrage and its beam lane immediately.
				shot_kind = "gravity" if attack == 0 else "void"
				if pylons.size() == 1:
					shot_kind = "gravity" if float(pylons[0].offset.x) < 0.0 else "void"
				shots_count = 15 if final else (11 if pylons.size() == 1 else 13)
				spread = 0.21 if shot_kind == "gravity" else 0.11
			for i in range(shots_count):
				var angle: float = (float(i) - float(shots_count - 1) * 0.5) * spread
				bullets.append({"p":core.p, "v":direction.rotated(angle) * (240.0 if shot_kind == "void" else 215.0), "damage":2.1 * multiplier, "kind":shot_kind, "source":kind})
			core["campaign_attack_label"] = "GUNFIRE" if harvester else shot_kind.to_upper() + " BARRAGE"
			_log("HARVESTER - GUNFIRE" if harvester else "REGENT - " + shot_kind.to_upper() + " BARRAGE")
	core.campaign_attack_index += 1

func _vent_cooling_active() -> bool:
	return campaign_choreography_active() and stage == 3 and boss_spawned and time < float(_boss_core().get("vent_cooling_until", -1.0))

func _update_archive_enemy(enemy: Dictionary, pace: float, arriving: bool = false) -> void:
	var kind: String = enemy.kind
	var age: float = time - stage_start
	if not arriving:
		enemy.p.y += enemy.speed * DT * pace
	if kind == "archive_shard":
		enemy.p.x = clampf(enemy.p.x + sin(age * 4.2 + enemy.phase) * 65.0 * DT * pace, 32.0, 508.0)
	if enemy.p.y > 885.0 or (kind == "archive_courier" and (signal_status != "courier" or time >= signal_until)):
		enemy.hp = -1.0
		return
	enemy.fire -= DT * pace
	if enemy.fire > 0.0 or enemy.p.y < 10.0 or emp_left > 0.0 or jammer_left > 0.0:
		return
	enemy.fire = float(HiddenSector.ENEMIES[kind].interval)
	var linked: bool = kind == "archive_relay"
	if kind == "archive_shard" and enemy.has("archive_relay"):
		linked = enemies.any(func(relay): return int(relay.id) == int(enemy.archive_relay) and relay.hp > 0.0)
	var direction: Vector2 = (ship_position(time + 1.9) - enemy.p).normalized()
	var count := 3 if linked else 1
	for i in range(count):
		bullets.append({"p":enemy.p, "v":direction.rotated((i - (count - 1) * 0.5) * 0.17) * 245.0, "damage":2.5 * threat_scale(), "kind":"chaff", "source":kind})

func archive_challenge_active() -> bool:
	return secret_entered and archive_challenge_version >= 1 and daily_day.is_empty()

func archive_boss_reworked() -> bool:
	return archive_challenge_active() and archive_challenge_version >= 3

func archive_attack_pressure() -> float:
	if not archive_challenge_active() or not boss_spawned:
		return 1.0
	var factor: float = float([1.20, 1.45, 1.70][clampi(archive_phase, 0, 2)])
	if archive_boss_reworked() and archive_phase == 2:
		var core := _boss_core()
		if not core.is_empty():
			var fraction: float = float(core.hp) / maxf(1.0,float(core.max_hp))
			factor *= 1.40 if fraction <= 0.10 else (1.20 if fraction <= 0.20 else 1.0)
	return factor

func archive_precise_counter_window() -> bool:
	return archive_boss_reworked() and archive_challenge_version >= 4 and boss_spawned and not archive_attack.is_empty() and archive_attack_until - time <= 1.8

func archive_counter_exposure() -> float:
	if archive_boss_reworked() and archive_challenge_version >= 4 and boss_spawned:
		return 4.2 if archive_precise_counter_window() else 1.4
	return 3.4 if archive_challenge_active() and boss_spawned else HiddenSector.COUNTER_EXPOSURE_SECONDS

func archive_missed_exposure() -> float:
	return 1.2 if archive_challenge_active() and boss_spawned else HiddenSector.UNANSWERED_EXPOSURE_SECONDS

func archive_sealed_factor() -> float:
	# Insane's stronger baseline HP must not turn an earned gate into a stall.
	if archive_boss_reworked() and archive_challenge_version >= 4 and difficulty == "insane":
		return 0.10
	# Fixed counter surges still bypass armor. Keep ordinary burst damage
	# from skipping most of the Normal/Hard encounter between warnings.
	if archive_boss_reworked() and archive_challenge_version >= 5:
		return 0.035
	return 0.06 if archive_boss_reworked() else (0.10 if archive_challenge_active() else HiddenSector.SEALED_DAMAGE_FACTOR)

func archive_exposed_damage_factor() -> float:
	# Insane retains full exposed damage after the two natural stall fixes.
	# Normal/Hard need stronger residual armor to sustain readable phases
	# even on high-DPS builds. Counters still deal fixed integrity damage.
	if archive_boss_reworked() and archive_challenge_version >= 5 and boss_spawned:
		return 1.0 if difficulty == "insane" else float([0.45, 0.35, 0.25][clampi(archive_phase, 0, 2)])
	# The earlier armor still admits damage when sealed.
	if archive_challenge_active() and archive_challenge_version >= 2 and boss_spawned:
		return float([0.65, 0.50, 0.40][clampi(archive_phase, 0, 2)])
	return 1.0

func _archive_index_fire(core: Dictionary) -> void:
	core.fire -= DT
	if core.fire > 0.0 or jammer_left > 0.0 or emp_left > 0.0:
		return
	core.fire = float(HiddenSector.VOLLEY_INTERVALS[archive_phase]) * (0.86 if archive_challenge_active() else 1.0)
	var aim := ship_position(time + 2.35)
	for side in [-1, 1]:
		var origin: Vector2 = core.p + Vector2(side * 66.0, 12.0)
		var direction := (aim - origin).normalized()
		var count: int = int(HiddenSector.VOLLEY_COUNTS[archive_phase])
		for i in range(count):
			var angle: float = (float(i) - float(count - 1) * 0.5) * 0.11
			var speed: float = 242.0 + 17.0 * i
			if archive_challenge_version >= 5:
				# Split trajectories by phase and stagger arrival times. Alternate
				# fans deterministically from saved simulation time; no RNG draws,
				# additional projectiles, instant damage or shorter warnings.
				var swing: float = 1.0 if int(floor((time - boss_spawn_time) / 4.0)) % 2 == 0 else -1.0
				if archive_phase == 0:
					angle += float(side) * swing * 0.10
				elif archive_phase == 1:
					angle += float(side) * 0.15
					speed *= 0.86 if side == -1 else 1.12
				else:
					angle += float(side) * swing * 0.19
					speed *= 0.80 if (i + (1 if side == 1 else 0)) % 2 == 0 else 1.18
			bullets.append({"p":origin, "v":direction.rotated(angle) * speed, "damage":HiddenSector.VOLLEY_DAMAGE * threat_scale() * boss_projectile_damage_multiplier() * archive_attack_pressure(), "kind":"void", "source":HiddenSector.BOSS})

func _update_archive_attack() -> void:
	var core := _boss_core() if boss_spawned else {}
	if boss_spawned and core.is_empty():
		return
	if not archive_attack.is_empty():
		if time >= archive_attack_until:
			_resolve_archive_attack(core)
		return
	# Lockdown is an objective phase, not a second damage sponge. Each broken
	# emitter accounts for 16% of maximum core integrity. Require the first
	# readable lock to resolve, then release Lattice with no extra DPS gate.
	var emitter_release: bool = archive_boss_reworked() and archive_challenge_version >= 5 and archive_phase == 0 and _alive_modules("archive_emitter") == 0
	if not core.is_empty() and archive_phase < 2 and archive_phase_released and (not archive_boss_reworked() or _alive_modules("archive_emitter") == 0) and (emitter_release or core.hp <= core.max_hp * HiddenSector.PHASE_FLOORS[archive_phase] + 0.001):
		if emitter_release:
			core.hp = minf(float(core.hp), float(core.max_hp) * HiddenSector.PHASE_FLOORS[0])
			_log("EMITTER LINK BROKEN · lattice released")
		archive_phase += 1
		effects.append({"kind":"boss-phase-break", "p":core.p, "phase":archive_phase + 1, "life":1.0, "max_life":1.0, "born":tick})
		archive_phase_released = false
		# The shield hardens between phases. Players must survive the next
		# pattern instead of ending every phase within a single burst.
		archive_next_attack = time + HiddenSector.PHASE_TRANSITION_SECONDS
		if archive_challenge_active() and archive_challenge_version >= 2:
			archive_exposed_until = time
		# A brief visible phase surge creates actual dodging pressure instead
		# of waiting behind an invulnerable timer. It has no XP or Core reward.
		var count: int = int(HiddenSector.PHASE_SURGE_SHOTS[archive_phase])
		var direction: Vector2 = (ship_position(time + 1.4) - core.p).normalized()
		for i in range(count):
			var angle: float = (float(i) - float(count - 1) * 0.5) * 0.14
			bullets.append({"p":core.p, "v":direction.rotated(angle) * 290.0, "damage":HiddenSector.PHASE_SURGE_DAMAGE * threat_scale() * boss_projectile_damage_multiplier() * archive_attack_pressure(), "kind":"void", "source":HiddenSector.BOSS})
		effects.append({"kind":"ion-burst", "p":core.p, "radius":115.0, "life":0.70, "max_life":0.70, "born":tick})
		_log("BOSS PHASE %d/3 · core moved · attack coming" % (archive_phase + 1))
	if time < archive_next_attack:
		return
	archive_attack = HiddenSector.ATTACKS[archive_phase] if boss_spawned else "lock"
	# Preserve a readable counter window even in the high-pressure finale.
	archive_attack_until = time + 3.6
	archive_attack_x = ship_position(archive_attack_until).x
	_log("ARCHIVE " + archive_attack.to_upper() + " charging · any active ability breaks the lock")

func _resolve_archive_attack(core: Dictionary) -> void:
	var origin: Vector2 = core.get("p", Vector2(270, 165))
	var attack := archive_attack
	archive_attack = ""
	archive_phase_released = true
	archive_next_attack = time + (16.0 if not boss_spawned else (7.5 if archive_phase == 2 else 10.0))
	archive_exposed_until = time + archive_missed_exposure()
	if attack != "lattice":
		effects.append({"kind":"beam", "p":Vector2(archive_attack_x, 0), "life":0.32, "max_life":0.32, "born":tick})
		beams_fired += 1
		if absf(ship_position().x - archive_attack_x) < 38.0:
			_hit((HiddenSector.COLLAPSE_BEAM_DAMAGE if attack == "collapse" else (HiddenSector.LOCK_BEAM_DAMAGE if boss_spawned else 27.0)) * threat_scale() * (boss_projectile_damage_multiplier() * archive_attack_pressure() if boss_spawned else 1.0), "heavy", HiddenSector.BOSS if boss_spawned else "Archive gate")
	if attack in ["lattice", "collapse"]:
		var count: int = HiddenSector.LATTICE_PROJECTILES_PER_SIDE if attack == "lattice" else HiddenSector.COLLAPSE_PROJECTILES_PER_SIDE
		for side in [-1, 1]:
			var source := origin + Vector2(side * 115.0, 18.0)
			var dir: Vector2 = (ship_position(time + 2.0) - source).normalized()
			for i in range(count):
				var offset := (i - (count - 1) * 0.5) * 0.15
				bullets.append({"p":source, "v":dir.rotated(offset) * (220.0 + i * 7.0), "damage":HiddenSector.ATTACK_PROJECTILE_DAMAGE * threat_scale() * boss_projectile_damage_multiplier() * archive_attack_pressure(), "kind":"void", "source":HiddenSector.BOSS})

func _counter_archive_attack() -> void:
	var exposure: float = archive_counter_exposure()
	var precise: bool = archive_precise_counter_window()
	archive_attack = ""
	archive_phase_released = true
	archive_next_attack = time + (16.0 if not boss_spawned else 9.0)
	archive_exposed_until = time + exposure
	beams_cancelled += 1
	effects.append({"kind":"ion-burst", "p":ship_position(), "radius":215.0, "life":0.75, "max_life":0.75, "born":tick})
	_log("SHIELD DOWN · %.1fs opening" % exposure if archive_challenge_version >= 4 and boss_spawned else "SHIELD DOWN · shoot the core")
	# A successful interrupt still cancels the entire advertised heavy attack.
	# The upgraded Custodian's auxiliary emitters keep firing a smaller,
	# travel-time-limited crossfire; do not apply instant damage or clear
	# existing bullets. Any active remains a valid counter.
	if archive_challenge_active() and boss_spawned:
		var core := _boss_core()
		if not core.is_empty():
			var count: int = int([3, 5, 7][archive_phase])
			if archive_boss_reworked() and archive_phase == 0 and _alive_modules("archive_emitter") == 0:
				count = 0
			for side in [-1, 1]:
				var origin: Vector2 = core.p + Vector2(side * 115.0, 18.0)
				var direction: Vector2 = (ship_position(time + 2.0) - origin).normalized()
				for i in range(count):
					var angle: float = (float(i) - float(count - 1) * 0.5) * 0.16
					var speed: float = 220.0 + i * 9.0
					if archive_challenge_version >= 5 and archive_phase >= 1:
						angle += float(side) * (0.12 if archive_phase == 1 else -0.18)
						speed *= 0.85 if (i + (1 if side == 1 else 0)) % 2 == 0 else 1.15
					bullets.append({"p":origin, "v":direction.rotated(angle) * speed, "damage":HiddenSector.ATTACK_PROJECTILE_DAMAGE * 0.65 * threat_scale() * boss_projectile_damage_multiplier() * archive_attack_pressure(), "kind":"void", "source":HiddenSector.BOSS})
			effects.append({"kind":"ion-burst", "p":core.p, "radius":125.0, "life":0.7, "max_life":0.7, "born":tick})
			if count > 0:
				_log("AUXILIARY CROSSFIRE · core remains exposed")
			if archive_challenge_version >= 5:
				_archive_feedback_surge(core, precise)

# An actual interrupted warning discharges the station into its own defenses.
# Fixed maximum-core-HP damage, not a weapon proc or an XP/Core reward. In
# Lockdown the discharge attacks the live objectives first; spillover reaches
# the core. Ordinary phase floors and the real boss death path still apply.
func _archive_feedback_surge(core: Dictionary, precise: bool) -> void:
	if core.is_empty() or float(core.hp) <= 0.0:
		return
	var maximum: float = float(core.max_hp)
	var remaining: float = maximum * (0.05 if precise else 0.03)
	var before: float = float(damage_dealt.get("archive_feedback", 0.0))
	if archive_phase == 0:
		for part in enemies:
			if remaining <= 0.0:
				break
			if str(part.get("role", "")) == "archive_emitter" and float(part.hp) > 0.0:
				var hit: float = minf(remaining, float(part.hp))
				_damage_enemy(part, hit, "archive_feedback")
				remaining -= hit
	if remaining > 0.0:
		_damage_enemy(core, remaining, "archive_feedback")
	var actual: float = float(damage_dealt.get("archive_feedback", 0.0)) - before
	if actual > 0.0:
		var percent: float = actual / maxf(1.0, maximum) * 100.0
		effects.append({"kind":"archive-feedback","p":core.p,"amount":percent,"life":0.85,"max_life":0.85,"born":tick})
		effects.append({"kind":"arc","p":ship_position(),"to":core.p,"life":0.5,"max_life":0.5,"born":tick})
		_log("COUNTER SURGE · %.1f%% integrity damage" % percent)

# All windows use the same physics clock as impact. The view can slow the
# clock, but cannot move, resolve or cancel a lane.
func tactical_rules() -> bool:
	return campaign_choreography_version >= 4 and campaign_choreography_active()

func threatens(c: Dictionary) -> bool:
	return float(c.remaining) > 0 and absf(ship_position(time + float(c.remaining)).x - float(c.x)) < 33.0

func beam_danger() -> bool:
	return not intro_run and not secret_entered and not charges.is_empty() and charges.any(threatens)

func counter_open() -> bool:
	if not boss_spawned or not tactical_rules() or not beam_danger():
		return false
	var core := _boss_core()
	if core.is_empty():
		return false
	for c in charges:
		if c.get("boss_window", false) and threatens(c):
			return true
	return false

func counter_hint() -> String:
	if not tactical_rules() or not boss_spawned:
		return ""
	if counter_open():
		var action := "BLOCK OR INTERRUPT"
		if stage == 2:
			action = "BREAK A BAY" if _alive_modules("launch_bay") else "INTERRUPT"
		elif stage == 3:
			action = "BREAK A VENT" if _alive_modules("vent") else "INTERRUPT"
		elif stage == 4:
			action = "DEFEND OR INTERRUPT"
		for slot in active_slots:
			if counter_ready(slot):
				action = str(content.abilities[slot].name).to_upper()
				break
		return ["OVERLOAD","ION SCREEN","HEAT","GRAVITY"][stage-1] + " · " + action
	if time < float(_boss_core().get("exposed_until", -1.0)):
		return "COUNTERED · WEAK POINT +15%"
	return ""

func _win_counter() -> void:
	var core := _boss_core()
	if core.is_empty() or not tactical_rules() or not boss_spawned:
		return
	# A consumed window cannot pay twice, even with multiple emitters.
	for c in charges:
		c.erase("boss_window")
	core.exposed_until = time + 3.0
	if stage == 2:
		shield_offline = 0.0
	elif stage == 3:
		heat_left = 0.0
		core.vent_cooling_until = time + 2.5
	elif stage == 4:
		gravity_left = 0.0
	_log("COUNTERED - weak point exposed")

func _interrupt_cast(id: String) -> bool:
	return id in ["emp","nova","nova_aegis","stasis_lock","ghost_signal","shieldstorm"] or (id == "jammer" and charges.any(func(c): return c.get("boss_window",false) and threatens(c) and c.remaining <= 1.5))

func _break_cast(id: String) -> bool:
	match stage:
		2: return id in ["barrage","strike","overload","railstorm","missile_grid"]
		3: return id in ["capacitor","mend","reboot","repair_matrix","reactor_surge"]
		4: return id in ["chrono","deflector","barrier","reflective_wall","prism","prism_focus"]
	return false

func counter_ready(id: String) -> bool:
	if not counter_open() or upgrades.get(id,0) <= 0 or cooldowns.get(id,1.0) > 0.0:
		return false
	if id == "aegis":
		# Aegis pays on actual prevention. A late cast also earns its rebate.
		return charges.any(func(c): return c.get("boss_window",false) and threatens(c) and c.remaining <= 0.7)
	return _interrupt_cast(id) or _break_cast(id)

func _counter_cast(id: String) -> void:
	if counter_open() and (_interrupt_cast(id) or _break_cast(id)):
		_finish_window(_break_cast(id))

func _finish_window(cancel: bool) -> void:
	var stopped := charges.filter(func(c): return c.get("boss_window",false))
	_win_counter()
	for c in stopped:
		# Nova, EMP and related interrupts consume charges in their own handlers.
		if cancel:
			charges.erase(c)
			beams_cancelled += 1
		effects.append({"kind":"beam-canceled","p":_boss_core().p,"source":c.source,"x":c.x,"life":0.85,"max_life":0.85,"born":tick})

func _update_charges() -> void:
	for charge in charges:
		charge.remaining -= DT
		if charge.remaining <= 0.0:
			beams_fired += 1
			effects.append({"kind": "beam", "p": Vector2(charge.x, 0), "life": 0.32, "max_life": 0.32, "born": tick})
			if absf(ship_position().x - charge.x) < 33:
				if aegis_left > 0.0 and charge.get("boss_window", false):
					_win_counter()
				if aegis_left > 0.0 and upgrades.aegis >= 5:
					for enemy in enemies:
						if enemy.id == charge.source:
							effects.append({"kind":"lance","p":ship_position(),"to":enemy.p,"life":0.38,"max_life":0.38,"born":tick})
							_damage_enemy(enemy, 60.0, "nova")
							_log("Aegis reflected the heavy beam")
				var attacker := boss_name() if boss_spawned else "Heavy lancer"
				for charging_enemy in enemies:
					if int(charging_enemy.id) == int(charge.source):
						attacker = "rival" if bool(charging_enemy.get("rival", false)) else str(charging_enemy.kind)
						break
				var blocked: bool = intro_run and aegis_left > 0.0
				var guarded := aegis_left > 0.0
				_hit(charge.damage, "heavy", attacker)
				if not intro_run:
					_log("BEAM BLOCKED" if guarded else "BEAM HIT")
				if blocked:
					intro_beam_blocked = true
					intro_blocked_at = time
			elif not intro_run:
				_log("BEAM PASSED")
	charges = charges.filter(func(c): return c.remaining > 0.0)

## Haven's permanent drones: 1, plus 1 for each drone ability it owns
## (Wing drones, its starting ability, makes 2; Guard and Repair drones
## add one each, up to 4).
func hive_count() -> int:
	if ship_id != "haven":
		return 0
	var owned := 0
	for id in DRONE_ABILITIES:
		if int(upgrades.get(id, 0)) > 0:
			owned += 1
	return mini(HIVE_MAX, 1 + owned)

## Each Hive drone shot: grows with level and world, boosted by anything that
## boosts all guns (weapon_power) and by Haven's 25% drone bonus.
func hive_damage() -> float:
	return (HIVE_BASE + level * HIVE_PER_LEVEL) * weapon_power() * (1.0 + HIVE_PER_WORLD * float(stage - 1)) * 1.25

func hive_position(index: int) -> Vector2:
	var side := -1.0 if index % 2 == 0 else 1.0
	var p := ship_position() + Vector2(side * (30.0 + (index / 2) * 18.0), 26.0 + (index / 2) * 14.0)
	return Vector2(clampf(p.x, 12, 528), p.y)

func escort_position(index: int) -> Vector2:
	var side := -1.0 if index % 2 == 0 else 1.0
	var p := ship_position() + Vector2(side * (46.0 + (index / 2) * 22.0), 8.0 + (index / 2) * 22.0)
	return Vector2(clampf(p.x,12,528),p.y)

func _launch_escorts(count: int, duration: float, damage: float) -> void:
	# Haven is the drone carrier: every drone wing it launches (Wing drones,
	# the Storm Carrier fusion, Drone Armada) gets one more drone that hits
	# 25% harder, as its Repair drones heal 25% more.
	if ship_id == "haven":
		count += 1
		damage *= 1.25
	escort_count = count
	escort_left = duration * drone_duration_scale()
	escort_damage = damage
	escort_timer = 0.0

## Drones last longer with the SWARM drone synergy.
func drone_duration_scale() -> float:
	return 1.40 if synergy_active("swarm") else 1.0

## Guard drones circle the ship and shoot down small enemy bullets close to
## it. Haven launches one more and keeps them up 25% longer.
func _launch_guards(count: int, duration: float) -> void:
	if ship_id == "haven":
		count += 1
		duration *= 1.25
	guard_count = count
	guard_left = duration * drone_duration_scale()
	guard_timer = 0.0

func guard_position(index: int) -> Vector2:
	var angle := time * 2.4 + index * TAU / maxf(1.0, float(guard_count))
	return ship_position() + Vector2.from_angle(angle) * 58.0

func _update_guards() -> void:
	if guard_left <= 0.0:
		return
	guard_left = maxf(0.0, guard_left - DT)
	if guard_left<=0: Tech.retired(self,guard_count)
	guard_timer -= DT
	if guard_timer > 0.0:
		return
	guard_timer += 0.30
	var center := ship_position()
	for i in range(guard_count):
		var best := -1
		var best_distance := 170.0 * 170.0
		for index in range(bullets.size()):
			var bullet: Dictionary = bullets[index]
			if not _is_small_shot(str(bullet.kind)):
				continue
			var distance: float = bullet.p.distance_squared_to(center)
			if distance < best_distance:
				best_distance = distance
				best = index
		if best < 0:
			return
		var downed: Dictionary = bullets[best]
		prevented += float(downed.get("damage", 1.0))
		effects.append({"kind":"guard-shot", "p":downed.p, "from":guard_position(i), "life":0.18, "max_life":0.18, "born":tick})
		bullets.remove_at(best)
		Tech.intercepted(self,1)

func _deploy_ion_mines(count: int, damage: float, radius: float) -> void:
	var target := _nearest(ship_position())
	var anchor: Vector2 = target.p + Vector2(0,100) if not target.is_empty() else ship_position() + Vector2(0,-170)
	for i in range(count):
		var p := anchor + Vector2((i - (count-1)*0.5)*100.0,0)
		p.x = clampf(p.x,25,515)
		p.y = clampf(p.y,65,865)
		ion_mines.append({"p":p,"fuse":1.8,"damage":damage,"radius":radius})
	while ion_mines.size() > Tech.mine_limit(self): ion_mines.pop_front()

func _engineer_service_window() -> void:
	if pilot_id != "engineer" or engineer_service_used or boss_spawned or time - stage_start < 25.0 or shield <= max_shield * 0.50:
		return
	engineer_service_used = true
	sentry_left = maxf(sentry_left, 4.0)
	sentry_timer = 0.0
	pilot_procs.engineer += 1
	_log("FIELD SENTRY - turret dropped")

func _update_support() -> void:
	if artifact_id == "drone_armada" and escort_left <= 0.0:
		_launch_escorts(3, 9999.0, 10.0)
	_update_guards()
	# Hunter selects a REAL high-priority enemy. The same mark drives
	# auto-targeting, damage, and visible ring cues; no manual aiming.
	if pilot_id == "hunter":
		if hunter_mark_left <= 0.0:
			hunter_target_id = -1
		if hunter_target_id >= 0 and not enemies.any(func(e): return int(e.id) == hunter_target_id and float(e.hp) > 0.0):
			hunter_target_id = -1
			hunter_mark_left = 0.0
		if hunter_target_id < 0 and hunter_mark_cooldown <= 0.0:
			var priority: Dictionary = {}
			for candidate in enemies:
				if float(candidate.hp) <= 0.0 or candidate.p.y < -5.0 or candidate.kind == "boulder":
					continue
				if candidate.kind in ["gunship","sniper","missile_bomber","shieldguard","carrier","ion_frigate","storm_weaver","slag_bomber","void_lancer","boss_module","boss","boss2","boss3","boss4",HiddenSector.BOSS,"archive_relay"] or str(candidate.get("elite_role","")) == "leader":
					priority = candidate
					break
			if not priority.is_empty():
				hunter_target_id = int(priority.id)
				hunter_mark_left = 14.0
				hunter_mark_cooldown = 18.0
				_log("HUNTER LOCK - target marked")
	if sentry_left > 0.0:
		sentry_left = maxf(0.0, sentry_left - DT)
		sentry_timer -= DT
		if sentry_timer <= 0.0:
			sentry_timer += 0.45
			var sentry_origin: Vector2 = ship_position() + Vector2(36.0, -5.0)
			var sentry_target: Dictionary = _nearest(sentry_origin)
			if not sentry_target.is_empty() and shots.size() < 500:
				shots.append({"p":sentry_origin, "v":(sentry_target.p - sentry_origin).normalized() * 750.0, "damage":12.0 * weapon_power(), "weapon":"escort", "target":int(sentry_target.id)})
	if escort_left > 0.0:
		escort_left = maxf(0.0,escort_left-DT)
		if escort_left<=0: Tech.retired(self,escort_count)
		escort_timer -= DT
		if escort_timer <= 0.0 and escort_left > 0.0:
			escort_timer += 0.48 if artifact_id == "drone_armada" else 0.5
			for i in range(escort_count):
				var p := escort_position(i)
				var target := _nearest(p)
				if not target.is_empty() and shots.size() < 500:
					shots.append({"p":p,"v":(target.p-p).normalized()*700.0,"damage":((9.0 + level * 1.8) * weapon_power() * (1.0 + 0.75 * float(stage - 1)) if artifact_id == "drone_armada" else escort_damage),"weapon":"escort","target":int(target.id), "homing":artifact_id == "drone_armada"})
	var hive := hive_count()
	if hive > 0:
		hive_timer -= DT * gun_rate()
		if hive_timer <= 0.0:
			hive_timer += HIVE_INTERVAL
			_hive_screen(hive)
			for i in range(hive):
				var hp := hive_position(i)
				var hive_target := _nearest(hp)
				if not hive_target.is_empty() and shots.size() < 500:
					shots.append({"p":hp, "v":(hive_target.p - hp).normalized() * 720.0, "damage":hive_damage(), "weapon":"escort", "target":int(hive_target.id)})
	var armed: Array = []
	for mine in ion_mines:
		mine.fuse -= DT
		var contact: bool = mine.fuse < 1.45 and enemies.any(func(e): return e.hp > 0 and e.p.distance_squared_to(mine.p) <= 90.0*90.0)
		if mine.fuse > 0.0 and not contact:
			armed.append(mine)
			continue
		var radius_squared: float = mine.radius * mine.radius
		for enemy in enemies:
			if enemy.p.distance_squared_to(mine.p) <= radius_squared:
				_damage_enemy(enemy,mine.damage,"ion_mine",mine.get("source_tech",""))
		var kept: Array = []
		for bullet in bullets:
			if bullet.p.distance_squared_to(mine.p) <= radius_squared:
				Tech.intercepted(self,1)
				prevented += float(bullet.get("damage",0.0))
			else: kept.append(bullet)
		bullets = kept
		effects.append({"kind":"ion-burst","p":mine.p,"radius":mine.radius,"life":0.65,"max_life":0.65,"born":tick})
	ion_mines = armed

func _focus_reroll() -> void:
	if cards.any(func(card): return int(upgrades.get(card.id,0)) > 0): return
	var available: Array = content.cards.filter(func(card): return int(upgrades.get(card.id,0)) > 0 and int(upgrades[card.id]) < int(card.max) and card.id not in banished and fused_into(str(card.id)).is_empty() and (fusion_spec(str(card.id)).is_empty() or card.id in active_slots) and stage >= int(card.get("min_stage",1)))
	if not available.is_empty() and not cards.is_empty():
		cards[-1] = available[_draft_rand(0,available.size()-1)].duplicate(true)

## How fast the ship's guns reload: Autoloader, Hangar fire rate, Overdrive,
## the ship's own fire rate, Redline, Afterburn and gravity wells.
func gun_rate() -> float:
	var rate: float = (1.0 + upgrades.autoloader * 0.08 + meta.fire_rate * hangar_rank_bonus("fire_rate") + (0.75 if overdrive_left > 0 else 0.0)) * float(Catalog.ship(ship_id).fire_rate) * stage_fire_rate
	if rank_at("autoloader", 5): rate += 0.15
	if rank_at("autoloader", 10): rate += 0.25
	if aftercast_left > 0.0:
		rate *= 1.0 + passive_bonus("afterburn", 0.03, 0.10, 0.15)
	if gravity_left > 0.0:
		rate *= 0.72
	# Haven's Hive uses this same reload rate, unlike temporary ability escorts.
	if artifact_id == "custodian_core" and daily_day.is_empty():
		rate *= 0.90
	return rate

# Signature charge belongs to the flight. No cosmetic/profile input and
# no extra RNG draws just to pick secondary targets.
var signature := {}
var mastery_events := 0
var auto_rank := false
var income_version := 0 # Absence keeps a suspended campaign on its original payout.
var challenge := {}

func _signature_cue(at: Vector2, qualifies := true) -> void:
	if qualifies and challenge.is_empty() and daily_day.is_empty() and not intro_run:
		mastery_events += 1
	effects.append({"kind":"signature","p":at,"hull":ship_id,"born":tick,"life":0.58,"max_life":0.58})

func _volley_boost() -> float:
	if not tactical_rules():
		return 1.0
	if ship_id == "vanguard" and signature.get("armed",false):
		signature.erase("armed")
		_signature_cue(ship_position())
		return 1.5 + 0.05 * upgrades.aegis
	if ship_id == "kestrel" and overdrive_left > 0.0:
		signature.streak = int(signature.get("streak",0)) + 1
		if signature.streak >= 6:
			signature.streak = 0
			_signature_cue(ship_position())
			return 1.30 + 0.03 * upgrades.overdrive
	return 1.0

func _reversal(reflected: int) -> void:
	if reflected <= 0 or not tactical_rules() or ship_id != "lancer":
		return
	var origin := ship_position()
	var target := _nearest(origin)
	if target.is_empty():
		return
	var end: Vector2 = origin + (target.p-origin).normalized()*1200.0
	effects.append({"kind":"lance","p":origin,"to":end,"life":0.55,"max_life":0.55,"born":tick})
	_signature_cue(origin)
	for e in enemies.duplicate():
		if e.hp > 0 and e.p.distance_to(Geometry2D.get_closest_point_to_segment(e.p,origin,end)) < 32:
			_damage_enemy(e,(22 + upgrades.lance * 7) * weapon_power() * (1.0 + mini(reflected,5)*0.1),"reversal")

func _return_fire(amount: float) -> void:
	if amount <= 0.0 or not tactical_rules() or ship_id != "bulwark":
		return
	var target := _nearest(ship_position())
	if target.is_empty():
		return
	var power: float = minf(45.0 + upgrades.deflector * 5.0, amount * 2.0)
	shots.append({"p":ship_position(),"v":(target.p-ship_position()).normalized()*650.0,"target":target.id,"weapon":"counter","homing":true,"damage":power})
	_signature_cue(ship_position())

func _hive_screen(count: int) -> void:
	if not tactical_rules() or count < 2 or ship_id != "haven" or int(signature.get("screen",0)) > tick:
		return
	for b in bullets:
		if _is_small_shot(b.kind) and b.p.distance_squared_to(ship_position()) < 145.0 * 145.0:
			signature.screen = tick + 60 * (6 - count)
			prevented += float(b.damage)
			bullets.erase(b)
			Tech.intercepted(self,1)
			for i in range(count):
				effects.append({"kind":"arc","p":hive_position(i),"to":b.p,"life":0.16,"max_life":0.16,"born":tick})
			_signature_cue(b.p)
			return

func _locks(origin: Vector2, count: int, reserved: Array = []) -> Array:
	var result: Array = []
	var ids: Array = reserved.duplicate()
	for c in charges:
		for e in enemies:
			if e.id == c.source and e.hp > 0 and e.id not in ids:
				ids.append(e.id)
				result.append({"id":e.id,"p":e.p})
	for b in bullets:
		if result.size() >= count:
			break
		if b.kind in ["ordnance","mine","slag"] and float(b.get("hp",1)) > 0:
			if b.get("lock_id",0) in reserved:
				continue
			if not b.has("lock_id"):
				signature.serial = int(signature.get("serial",0)) + 1
				b.lock_id = -2 - signature.serial
			result.append({"id":b.lock_id,"p":b.p})
	while result.size() < count:
		var e := _nearest(origin,ids)
		if e.is_empty():
			break
		ids.append(e.id)
		result.append({"id":e.id,"p":e.p})
	return result

# Prefer a free target when an emitter, module or missile disappears in
# flight. Reserve all surviving locks before considering a shared target.
func _relock(shot: Dictionary) -> int:
	if ship_id == "wraith" and shot.weapon == "seeker" and tactical_rules() and not shot.get("shard",false):
		var reserved := []
		for other in shots:
			if other.weapon == "seeker" and other.target != -1:
				reserved.append(other.target)
		var alternatives := _locks(shot.p,1,reserved)
		if alternatives.is_empty():
			alternatives = _locks(shot.p,1)
		return -1 if alternatives.is_empty() else int(alternatives[0].id)
	return int(_nearest(shot.p).get("id",-1))

func _update_weapons() -> void:
	var rate := gun_rate()
	pulse_timer -= DT * rate
	seeker_timer -= DT * rate
	arc_timer -= DT * rate * (1.15 if passive_link_active("arc_feed") else 1.0)
	lance_timer -= DT * rate
	var first := shots.size()
	var arc_fired := false
	var lance_fired := false
	var bank := clampf(ship_velocity().x * 0.004, -0.32, 0.32)
	var origin := ship_position() + Vector2(0, -34).rotated(bank)
	if upgrades.pulse > 0 and pulse_timer <= 0.0:
		pulse_timer += 0.19
		var barrels := 3 if rank_at("pulse", 10) else (2 if rank_at("pulse", 5) else 1)
		var boost := _volley_boost()
		for n in range(barrels):
			shots.append({"p": origin + Vector2((n * 2 - barrels + 1) * 8, 0), "v": Vector2(0, -980).rotated(bank), "damage": boost * (7.0 + (upgrades.pulse - 1) * 1.68) * weapon_power() * (1.0 + int(meta.get("pulse_tuning", 0)) * 0.05) * (1.25 if pilot_id == "ace" else 1.0) * (1.20 if rank_at("pulse", 10) else 1.0) * (1.20 if passive_link_active("smart_pulse") else 1.0), "weapon": "pulse", "target": -1, "pierce":(1 if _has_mutation("piercing_pulse") else 0), "last_enemy":-1})
	if upgrades.seeker > 0 and seeker_timer <= 0.0:
		# Haven clears early waves with rapid support pods instead of a Pulse starter.
		var seeker_interval: float = 0.62 if pilot_id == "hunter" else 0.70
		if ship_id == "wraith":
			# Without a Pulse, Wraith needs a quicker volley to clear early swarms.
			seeker_interval = 0.56 if pilot_id == "hunter" else 0.62
		seeker_timer += seeker_interval
		# Priority is readable and build-controlled: charging source, missile, nearest enemy.
		var target_id := -1
		var target_pos := Vector2(270, -100)
		if not charges.is_empty():
			target_id = charges[0].source
		for enemy in enemies:
			if enemy.id == target_id:
				target_pos = enemy.p
		if target_id < 0:
			for bullet in bullets:
				if bullet.kind in ["ordnance", "mine", "slag"]:
					target_pos = bullet.p
					target_id = -2
					break
		if target_id == -1 and not enemies.is_empty():
			var chosen: Dictionary = _nearest(origin)
			if not chosen.is_empty():
				target_id = int(chosen.id)
				target_pos = chosen.p
		if target_id != -1:
			var volley: int = 3 if rank_at("seeker", 10) else (2 if rank_at("seeker", 5) else 1)
			var split := tactical_rules() and ship_id == "wraith"
			var multiplier: float = 1.35 if ship_id == "wraith" else _volley_boost()
			var locks: Array = []
			if split:
				# Divide 1.55 volleys across one extra tube. Keep the existing
				# fast reload (and Hunter advantage) rather than stacking both.
				multiplier = 1.55 * volley / (volley + 1)
				volley += 1
				locks = _locks(origin,volley)
				if locks.is_empty():
					volley = 0
				else:
					_signature_cue(origin, locks.size() > 1 and locks[0].id != locks[1].id)
			for n in range(volley):
				if split:
					var lock: Dictionary = locks[n % locks.size()]
					target_id = lock.id
					target_pos = lock.p
				shots.append({"p": origin + Vector2((n * 2 - volley + 1) * 7, 0), "v": (target_pos - origin).normalized().rotated((n * 2 - volley + 1) * 0.06) * 650.0, "damage": (14.0 + (upgrades.seeker - 1) * 4.2) * (1.0 + meta.ordnance_damage * 0.05) * weapon_power() * multiplier * (1.3 if pilot_id == "hunter" else 1.0) * (1.25 if passive_link_active("guided_payload") else 1.0), "weapon": "seeker", "target": target_id})
	if upgrades.arc > 0 and arc_timer <= 0.0 and not enemies.is_empty():
		arc_fired = true
		arc_timer = 1.7
		var visited: Array = []
		var start := origin
		var last_live := {}
		var jumps := 2 + int(upgrades.arc) / 2 + (1 if rank_at("arc", 5) else 0) + (2 if rank_at("arc", 10) else 0) + (1 if passive_link_active("arc_feed") else 0) + (1 if evolution_id("arc") == "tempest" else 0)
		for chain in range(jumps):
			var target := _nearest(start, visited)
			if target.is_empty() or start.distance_to(target.p) > 640:
				if ship_id == "arcwing" and tactical_rules() and not last_live.is_empty() and last_live.hp > 0:
					# Fold spare jumps into one non-Arc hit. No recursive
					# chain, mutation, additional crit roll or engine trigger.
					var repeat_power := minf(0.60, (jumps - chain) * 0.20)
					effects.append({"kind":"arc","p":origin,"to":last_live.p,"life":0.32,"max_life":0.32,"born":tick})
					_signature_cue(last_live.p)
					_damage_enemy(last_live, repeat_power * (10 + upgrades.arc * 3) * weapon_power() * 1.3, "return_arc")
				break
			visited.append(target.id)
			effects.append({"kind":"arc", "p":start, "to":target.p, "life":0.22, "max_life":0.22, "born":tick})
			start = target.p
			_damage_enemy(target, (10 + upgrades.arc * 3) * weapon_power() * (1.0 + int(meta.get("arc_tuning", 0)) * 0.05) * (1.3 if ship_id == "arcwing" else 1.0) * (1.25 if rank_at("arc", 10) else 1.0), "arc")
			if target.hp > 0:
				last_live = target
			if _has_mutation("grounding_arc") and target.hp > 0.0:
				target.fire = maxf(float(target.fire), 1.8)
				if Tech.expanded(self): target.jam_until = time+1.8
				var canceled: int = charges.size()
				charges = charges.filter(func(charge): return int(charge.source) != int(target.id))
				beams_cancelled += canceled - charges.size()
				effects.append({"kind":"timed-counter", "p":target.p, "life":0.55, "max_life":0.55, "born":tick})
				_mutation_feedback("grounding_arc", target.p)
	if upgrades.lance > 0 and lance_timer <= 0.0:
		var target := _nearest(origin)
		for enemy in enemies:
			if not charges.is_empty() and enemy.id == charges[0].source and enemy.hp > 0.0:
				target = enemy
		# Kills earlier this tick leave dead enemies in the array until the
		# projectile pass. Do not consume a full lance cycle without firing.
		if not target.is_empty():
			lance_fired = true
			lance_timer = 2.4 * (0.60 if rank_at("lance", 10) else (0.78 if rank_at("lance", 5) else 1.0)) * (LANCER_LANCE_INTERVAL if ship_id == "lancer" else 1.0)
			lance_refund_ready = true
			var echo_used := false
			var end: Vector2 = origin + (target.p - origin).normalized() * 1200
			# Keep each instantaneous strike legible at 3x (0.20s real time).
			# The effect duration changes visuals, not damage or shot cadence.
			effects.append({"kind":"lance", "p":origin, "to":end, "life":0.60, "max_life":0.60, "born":tick})
			for enemy in enemies:
				var closest := Geometry2D.get_closest_point_to_segment(enemy.p, origin, end)
				if closest.distance_to(enemy.p) < (68 if str(enemy.kind).begins_with("boss") else 28):
					var strike_damage: float = (22 + upgrades.lance * 7) * weapon_power() * (1.0 + int(meta.get("lance_tuning", 0)) * 0.05) * (1.25 if rank_at("lance", 10) else 1.0) * (1.35 if passive_link_active("lance_sight") else 1.0) * (LANCER_LANCE_DAMAGE if ship_id == "lancer" else 1.0)
					_damage_enemy(enemy, strike_damage, "lance")
					if _has_mutation("refracting_lance") and not echo_used:
						for other in enemies:
							if other.hp > 0.0 and int(other.id) != int(enemy.id) and Geometry2D.get_closest_point_to_segment(other.p, origin, end).distance_to(other.p) >= 32.0 and other.p.distance_squared_to(enemy.p) <= 245.0 * 245.0:
								effects.append({"kind":"lance", "p":enemy.p, "to":other.p, "life":0.42, "max_life":0.42, "born":tick})
								_damage_enemy(other, strike_damage * 0.35, "lance_echo")
								_mutation_feedback("refracting_lance", enemy.p)
								echo_used = true
								break

	if not tech.is_empty() and not tech.allies.is_empty():
		Tech.echo_volley(self,first,origin,arc_fired,lance_fired)

## Kade (Daredevil): below half hull, guns hit 25% harder and abilities
## recharge 20% faster.
func daredevil_active() -> bool:
	return pilot_id == "daredevil" and hull < max_hull * 0.5

func weapon_power() -> float:
	var power: float = (1.0 + meta.damage * hangar_rank_bonus("damage") + upgrades.munitions * 0.08 + (0.14 if rank_at("munitions", 5) else 0.0) + (0.22 if rank_at("munitions", 10) else 0.0) + (0.05 if passive_link_active("guided_payload") else 0.0)) * (1.85 if focus_left > 0.0 else 1.0) * (0.85 if heat_left > 0.0 else 1.0) * stage_power
	if artifact_id == "glass_fleet":
		power *= 1.50
	if daredevil_active():
		power *= 1.25
	# Bulwark: 15% more damage. Its damage reduction kept it alive in World 1
	# but it still lost later worlds on kill speed (1 of 8 mid-Hangar wins).
	if not tech.is_empty() and "reactor" in tech.owned:
		power *= 1.0 + 0.01*Tech.reactor_power(self)
	if ship_id == "bulwark":
		power *= BULWARK_DAMAGE
	power *= vanguard_veteran_bonus()
	if merchant_pact_power > 0.0:
		power *= 1.0 + merchant_pact_power
	# Shielded Passage contributes immediate offense without needing a niche draft.
	# It only rewards shields above half capacity during Worlds 2-4.
	if stage >= 2 and shield > max_shield * 0.50:
		power *= _route_value("shield_power", 1.15 if stage in [2, 3, 4] and route_choice == "repair" else 1.0)
	# Engineer can convert well-maintained shields into modest weapon output.
	# Its repair identity remains, while the payoff no longer disappears
	# against max-Hangar boss health in long fights.
	if pilot_id == "engineer" and shield > max_shield * 0.50:
		power *= 1.06
	if hull < max_hull * 0.60:
		power *= 1.0 + passive_bonus("last_stand", 0.03, 0.10, 0.20)
	if shield > max_shield * 0.75:
		power *= 1.0 + passive_bonus("shield_focus", 0.025, 0.10, 0.15)
	# Rank milestones make protecting a pristine hull an offensive decision.
	# Shield Focus is a World 2+ draft; the opening progression is unchanged.
	if stage >= 2 and hull >= max_hull - 0.01:
		power *= 1.0 + (0.12 if rank_at("shield_focus", 5) else 0.0) + (0.18 if rank_at("shield_focus", 10) else 0.0)
	if synergy_active("fortress"):
		power *= 0.82
	if synergy_active("assault"):
		power *= 1.28
	if synergy_active("control"):
		power *= 0.88
	if synergy_active("salvager"):
		power *= 0.82
	if synergy_active("swarm"):
		power *= 0.90
	for prototype in prototypes:
		match str(prototype):
			"bastion_lattice": power *= 0.88
			"volatile_core": power *= 1.55
			"null_harmonics": power *= 0.88
			"salvage_charter": power *= 0.85
			"emergency_safeguard": power *= 0.90
	return power

func ability_power() -> float:
	var power: float = 1.0 + meta.ability_power * hangar_rank_bonus("ability_power") + upgrades.amplifier * 0.06
	if rank_at("amplifier", 5): power += 0.15
	if rank_at("amplifier", 10): power += 0.25
	if passive_link_active("quick_charge"): power *= 1.15
	if synergy_active("assault"):
		power *= 1.20
	if _has_prototype("echo_coil"):
		power *= 1.70
	return power * vanguard_veteran_bonus()

## Vanguard keeps pace after World 1 instead of falling behind the specialist
## hulls, whose focused weapons scale better into World 2's 4.8x enemy health.
## Front-loaded: +15% weapon and ability power after World 1, +20% after
## World 2, +25% after World 3 (status resistance is in status_damage_multiplier).
## World 1 (and its no-Hangar difficulty gates) is unchanged.
func vanguard_veteran_bonus() -> float:
	if ship_id != "vanguard":
		return 1.0
	return 1.0 + [0.0, 0.10, 0.15, 0.20][clampi(stage_clears, 0, 3)]

func hull_damage_multiplier() -> float:
	var factor := 1.0
	if synergy_active("fortress"):
		factor *= 0.85
	if passive_link_active("reinforced_plating"):
		factor *= 0.90
	if synergy_active("assault"):
		factor *= 1.28
	if _has_prototype("volatile_core"):
		factor *= 1.30
	if stage >= 2:
		factor *= _route_value("hull_risk", 1.20 if route_choice == "overclock" else 1.0)
	return factor

func cooldown_multiplier() -> float:
	var factor := 1.0
	# Shielded Passage protects the player through more timely active choices,
	# not extra auto-weapon damage. World 1 is always unaffected.
	if stage >= 2:
		factor *= _route_value("cooldown", 0.85 if route_choice == "repair" else 1.0)
	if synergy_active("control"):
		factor *= 0.82
	if rank_at("coolant", 5): factor *= 0.95
	if rank_at("coolant", 10): factor *= 0.90
	if passive_link_active("quick_charge"): factor *= 0.88
	if _has_prototype("null_harmonics"):
		factor *= 0.62
	if _has_prototype("mirror_cell"):
		factor *= 1.15
	if _has_prototype("echo_coil"):
		factor *= 1.18
	return factor

func _nearest(origin: Vector2, excluded: Array = []) -> Dictionary:
	# Auto-target components first during boss fights. Players never aim or steer.
	var best: Dictionary = {}
	var distance := INF
	for enemy in enemies:
		if enemy.hp > 0.0 and enemy.id not in excluded:
			var d: float = origin.distance_squared_to(enemy.p)
			if enemy.kind == "boss_module" or enemy.kind == "archive_courier":
				# World 3/4 weak points must remain the automatic-weapons'
				# highest-priority targets while their shields are active.
				d *= 0.09 if enemy.kind == "boss_module" and boss_spawned and stage in [3, 4] else 0.22
			elif enemy.kind == "archive_relay":
				d *= 0.58
			elif pilot_id == "hunter" and int(enemy.id) == hunter_target_id and hunter_mark_left > 0.0:
				d *= 0.14
			elif str(enemy.get("elite_role", "")) == "leader":
				# The player controls abilities, not aim. Give a readable
				# elite counterplay objective a moderate auto-target bias.
				d *= 0.55
			if d < distance:
				distance = d
				best = enemy
	return best

func _is_small_shot(kind: String) -> bool:
	# Status projectiles are small shots too. Only beams, missiles, mines
	# and molten slag should bypass the chaff barrier/deflector/prism family.
	return kind in ["chaff", "ion", "corrosion", "disrupt", "heat", "gravity", "void"]

func _update_bullets() -> void:
	var ship := ship_position()
	var control_pace: float = 0.88 if synergy_active("control") else 1.0
	for bullet in bullets:
		if bullet.kind == "ordnance":
			var target := Vector2(70 if ship.x > 270 else 470, 700) if decoy_left > 0.0 else ship
			bullet.v = bullet.v.lerp((target - bullet.p).normalized() * (185.0 if bullet.source == "missile_bomber" else 155.0), DT * 0.9)
		if bullet.kind in ["mine", "slag"]:
			bullet.fuse -= DT * (0.45 if chrono_left > 0 else 1.0)
			if bullet.fuse <= 0.0:
				effects.append({"kind":"explosion", "p":bullet.p, "life":0.38, "max_life":0.38, "born":tick})
				if bullet.p.distance_to(ship) < (105.0 if bullet.kind == "slag" else 83.0):
					_hit(bullet.damage, "hazard", "rival" if str(bullet.get("source","")) == "rival" else ("Molten slag" if bullet.kind == "slag" else "Proximity mine"))
				bullet.hp = 0.0
		var bullet_pace: float = (0.45 if chrono_left > 0 else 1.0) * control_pace
		bullet.p += bullet.v * DT * bullet_pace
		if _hijack_intercept(bullet):
			continue
		var hit_radius := 18.0 if bullet.kind == "ordnance" else (13.0 if bullet.kind in ["mine", "slag"] else 10.0)
		if bullet.p.distance_squared_to(ship) < hit_radius * hit_radius and int(bullet.get("hp", 1)) > 0:
			if aegis_left>0 or (barrier_left>0 and _is_small_shot(str(bullet.kind))):
				Tech.intercepted(self,1)
			if not (barrier_left > 0.0 and _is_small_shot(str(bullet.kind))):
				_hit(bullet.damage, "hazard" if bullet.kind in ["mine", "slag"] else bullet.kind, "rival" if str(bullet.get("source","")) == "rival" else ("Molten slag" if bullet.kind == "slag" else ("Proximity mine" if bullet.kind == "mine" else str(bullet.source))))
			bullet.p.y = HEIGHT + 100
	bullets = bullets.filter(func(b): return b.p.y < HEIGHT + 35 and b.p.y > -100 and b.p.x > -60 and b.p.x < WIDTH + 60 and b.get("hp", 1) > 0)

func _update_shots() -> void:
	var spawned_shards: Array = []
	# Only interceptor-capable projectiles belong in collision buckets.
	# Avoid the former every-player-shot x every-enemy-bullet scan.
	const CELL := 64.0
	var ordnance_cells: Dictionary = {}
	for bullet in bullets:
		if bullet.kind not in ["ordnance", "mine", "slag"] or float(bullet.get("hp", 1)) <= 0.0:
			continue
		var cell := Vector2i(floori(bullet.p.x / CELL), floori(bullet.p.y / CELL))
		if not ordnance_cells.has(cell):
			ordnance_cells[cell] = []
		ordnance_cells[cell].append(bullet)
	for shot in shots:
		if (shot.weapon in ["seeker", "barrage"] or bool(shot.get("homing", false))) and shot.target >= 0:
			var alive := enemies.any(func(e): return e.id == shot.target and e.hp > 0)
			if not alive:
				shot.target = _relock(shot)
		if shot.weapon == "pulse":
			# Mild forward-only steering: no U-turns or seeker-style pursuit.
			var candidate: Dictionary = {}
			var score := INF
			for enemy in enemies:
				var offset: Vector2 = enemy.p - shot.p
				if enemy.hp <= 0 or offset.y >= -8 or absf(Vector2.UP.angle_to(offset)) > 0.58 + meta.guidance * 0.035 + (0.12 if pilot_id == "ace" else 0.0):
					continue
				var candidate_score := (absf(offset.x) + offset.length() * 0.10) * (0.60 if enemy.kind == "boss_module" else 1.0)
				if candidate_score < score:
					score = candidate_score
					candidate = enemy
			if not candidate.is_empty():
				var desired: Vector2 = (candidate.p - shot.p).normalized()
				shot.v = shot.v.rotated(clampf(shot.v.angle_to(desired), -DT * (0.85 + meta.guidance * 0.12 + (0.25 if pilot_id == "ace" else 0.0)), DT * (0.85 + meta.guidance * 0.12)))
		if (shot.weapon in ["seeker", "barrage"] or bool(shot.get("homing", false))) and shot.target >= 0:
			for enemy in enemies:
				if enemy.id == shot.target:
					shot.v = shot.v.lerp((enemy.p - shot.p).normalized() * 650, DT * 8.0)
		if shot.weapon == "seeker" and shot.target < -2:
			var found := false
			for b in bullets:
				if b.get("lock_id",0) == shot.target and float(b.get("hp",1)) > 0:
					shot.v = shot.v.lerp((b.p - shot.p).normalized() * 650, DT * 8.0)
					found = true
					break
			if not found:
				shot.target = _relock(shot)
		if shot.weapon == "seeker" and shot.target == -2:
			for bullet in bullets:
				if bullet.kind in ["ordnance", "mine", "slag"]:
					shot.v = shot.v.lerp((bullet.p - shot.p).normalized() * 650, DT * 8.0)
					break
		shot.p += shot.v * DT
		var struck := false
		if shot.weapon in ["seeker", "barrage", "pulse"]:
			var center := Vector2i(floori(shot.p.x / CELL), floori(shot.p.y / CELL))
			for dx in range(-1, 2):
				if struck:
					break
				for dy in range(-1, 2):
					if struck:
						break
					for bullet in ordnance_cells.get(center + Vector2i(dx, dy), []):
						if float(bullet.get("hp", 1)) > 0.0 and bullet.p.distance_squared_to(shot.p) < 28.0 * 28.0:
							bullet.hp -= shot.damage
							if bullet.hp <= 0.0:
								Tech.intercepted(self,1)
								effects.append({"kind":"explosion", "p":bullet.p, "life":0.30, "max_life":0.30, "born":tick})
							struck = true
							break
		if not struck:
			for enemy in enemies:
				if enemy.hp <= 0.0:
					continue
				var radius := 68.0 if str(enemy.kind).begins_with("boss") and enemy.kind != "boss_module" else (30.0 if enemy.kind == "boss_module" else 25.0)
				if shot.p.distance_squared_to(enemy.p) < radius * radius and int(shot.get("last_enemy", -1)) != int(enemy.id):
					_damage_enemy(enemy, shot.damage, shot.weapon,shot.get("source_tech",""))
					if shot.weapon == "pulse" and _has_mutation("ricochet_pulse"):
						var jump: Dictionary = {}
						for other in enemies:
							if other.hp > 0.0 and int(other.id) != int(enemy.id) and other.p.distance_squared_to(enemy.p) <= 290.0 * 290.0:
								jump = other
								break
						if not jump.is_empty():
							effects.append({"kind":"arc", "p":enemy.p, "to":jump.p, "life":0.32, "max_life":0.32, "born":tick})
							_damage_enemy(jump, float(shot.damage) * 0.35, "pulse_echo")
						_mutation_feedback("ricochet_pulse", enemy.p)
					if shot.weapon == "seeker" and _has_mutation("breach_seeker"):
						var spread := 0
						for other in enemies:
							if spread >= 2:
								break
							if other.hp > 0.0 and int(other.id) != int(enemy.id) and other.p.distance_squared_to(enemy.p) < 170.0 * 170.0:
								_damage_enemy(other, float(shot.damage) * 0.25, "seeker_blast")
								spread += 1
						if spread > 0:
							effects.append({"kind":"ion-burst", "p":enemy.p, "radius":125.0, "life":0.50, "max_life":0.50, "born":tick})
							_mutation_feedback("breach_seeker", enemy.p)
					if shot.weapon == "seeker" and _has_mutation("split_seeker") and not bool(shot.get("shard", false)):
						var victims: Array = []
						for other in enemies:
							if other.hp > 0.0 and int(other.id) != int(enemy.id) and other.p.distance_squared_to(enemy.p) < 380.0 * 380.0:
								victims.append(other)
						victims.sort_custom(func(a, b): return a.p.distance_squared_to(enemy.p) < b.p.distance_squared_to(enemy.p))
						for n in range(mini(3, victims.size())):
							var victim: Dictionary = victims[n]
							var start: Vector2 = enemy.p + Vector2((n - 1) * 13.0, -12.0)
							spawned_shards.append({"p":start, "v":(victim.p - start).normalized() * 650.0, "damage":float(shot.damage) * 0.35, "weapon":"seeker", "target":int(victim.id), "shard":true})
						if not victims.is_empty():
							effects.append({"kind":"explosion", "p":enemy.p, "life":0.42, "max_life":0.42, "born":tick})
							_mutation_feedback("split_seeker", enemy.p)
					if shot.weapon == "pulse" and int(shot.get("pierce", 0)) > 0:
						_mutation_feedback("piercing_pulse", enemy.p)
						shot["pierce"] = 0
						shot["last_enemy"] = int(enemy.id)
						shot["damage"] = float(shot.damage) * 0.60
					else:
						struck = true
						break
		if struck:
			shot.p.y = -200
	shots.append_array(spawned_shards)
	shots = shots.filter(func(s): return s.p.y > -100 and s.p.y < HEIGHT and s.p.x > -50 and s.p.x < WIDTH + 50)
	enemies = enemies.filter(func(e): return e.hp > 0.0)

func _evolution_on_weapon_hit(enemy: Dictionary, damage: float, weapon: String) -> void:
	if damage <= 0.01:
		return
	if weapon == "pulse":
		match evolution_id("pulse"):
			"duelist":
				var old_hits: int = int(enemy.get("evo_duelist_hits", 0)) if float(enemy.get("evo_duelist_until", -1.0)) >= time else 0
				enemy["evo_duelist_hits"] = mini(5, old_hits + 1)
				enemy["evo_duelist_until"] = time + 3.0
				if old_hits >= 2:
					_evolution_feedback("duelist", enemy.p)
			"spotter":
				enemy["evo_spotter_until"] = time + 3.0
	elif weapon == "arc" and evolution_id("arc") == "conductor":
		enemy["evo_conductor_until"] = time + 3.0
	elif weapon == "lance":
		if evolution_id("lance") == "executioner" and _engine_priority_target(enemy):
			var old_hits: int = int(enemy.get("evo_lance_hits", 0)) if float(enemy.get("evo_lance_until", -1.0)) >= time else 0
			enemy["evo_lance_hits"] = mini(4, old_hits + 1)
			enemy["evo_lance_until"] = time + 7.0
			if old_hits >= 2:
				_evolution_feedback("executioner", enemy.p)
		elif evolution_id("lance") == "lifeline" and evolution_lifeline_tick != tick:
			evolution_lifeline_tick = tick
			var old_shield: float = shield
			_shield_flight(minf(8.0, damage * 0.08))
			if shield > old_shield + 0.001:
				_evolution_feedback("lifeline", ship_position())
	elif weapon == "seeker" and evolution_id("seeker") == "interceptor" and float(enemy.get("evo_intercept_ready", 0.0)) <= time:
		var before: int = charges.size()
		for charge in charges:
			if int(charge.source) == int(enemy.id):
				effects.append({"kind":"beam-canceled", "p":enemy.p, "x":float(charge.x), "source":int(enemy.id), "reason":"interceptor", "life":1.0, "max_life":1.0, "born":tick})
		charges = charges.filter(func(charge): return int(charge.source) != int(enemy.id))
		beams_cancelled += before - charges.size()
		if before > charges.size():
			enemy["evo_intercept_ready"] = time + 7.0
			enemy["fire"] = maxf(float(enemy.get("fire", 0.0)), 0.70)
			_log("INTERCEPTOR - seeker stopped a beam")
			_evolution_feedback("interceptor", enemy.p)

func _damage_enemy(enemy: Dictionary, amount: float, weapon: String, origin_tech := "") -> void:
	if enemy.hp <= 0.0:
		return
	var fixed_feedback: bool = weapon == "archive_feedback" and archive_boss_reworked() and archive_challenge_version >= 5 and (str(enemy.kind) == HiddenSector.BOSS or str(enemy.get("role", "")) == "archive_emitter")
	var feedback_amount: float = amount
	# No manual aiming: the boss core's broad collision area can intercept
	# a shot intended for a visible weak point. Route automatic shots to
	# that part instead of wasting them against the seal.
	if boss_spawned and stage in [3, 4] and str(enemy.kind) in ["boss3", "boss4"] and weapon in ["pulse", "seeker", "arc", "lance", "barrage", "pulse_echo", "seeker_blast", "lance_echo"]:
		for part in enemies:
			if part.kind == "boss_module" and part.hp > 0.0 and str(part.role) == _late_boss_objective_role():
				effects.append({"kind":"arc", "p":enemy.p, "to":part.p, "life":0.20, "max_life":0.20, "born":tick})
				_damage_enemy(part, amount, weapon,origin_tech)
				return
	# Autopilot aims at the visible Lockdown emitters instead of wasting
	# damage against the core. Route all ordinary attack types, including
	# drone/ability-only builds, so the encounter has no required weapon.
	if archive_boss_reworked() and str(enemy.kind) == HiddenSector.BOSS and archive_phase == 0:
		for part in enemies:
			if str(part.kind) == "boss_module" and str(part.role) == "archive_emitter" and float(part.hp) > 0.0:
				effects.append({"kind":"arc","p":enemy.p,"to":part.p,"life":0.20,"max_life":0.20,"born":tick})
				_damage_enemy(part, amount, weapon,origin_tech)
				return
	# Each rank-5 evolution has a meaningful mechanical tradeoff. Per-enemy
	# marks are stored on the enemy dictionary, so save/restore is exact.
	if weapon == "pulse" and evolution_id("pulse") == "duelist":
		var hits: int = int(enemy.get("evo_duelist_hits", 0)) if float(enemy.get("evo_duelist_until", -1.0)) >= time else 0
		amount *= 1.0 + 0.05 * float(mini(5, hits))
	elif weapon == "seeker":
		if evolution_id("seeker") == "breacher" and _engine_priority_target(enemy):
			amount *= 1.22 if enemy.kind == "boss_module" else 1.15
	elif weapon == "arc" and evolution_id("arc") == "tempest" and not _engine_priority_target(enemy):
		amount *= 1.14
	elif weapon == "lance":
		if evolution_id("lance") == "lifeline":
			amount *= 0.88
		elif evolution_id("lance") == "executioner" and _engine_priority_target(enemy):
			var stacks: int = int(enemy.get("evo_lance_hits", 0)) if float(enemy.get("evo_lance_until", -1.0)) >= time else 0
			amount *= 1.0 + 0.11 * float(mini(4, stacks))
	# Marks are consumed only by another real weapon; secondary/mutation/
	# engine damage never creates extra cross-weapon triggers.
	var spotter_triggered: bool = weapon in ["seeker", "arc", "lance"] and float(enemy.get("evo_spotter_until", -1.0)) >= time
	var conductor_triggered: bool = weapon in ["pulse", "seeker", "lance"] and float(enemy.get("evo_conductor_until", -1.0)) >= time
	if spotter_triggered:
		amount *= 1.20
	if conductor_triggered:
		amount *= 1.23
	# Small, weapon-specific precursors reward deliberate investment before
	# any three-piece signature unlock. Daily/World 1 are isolated by tier 0.
	if weapon == "pulse" and engine_tier("execution_network") >= 1:
		amount *= 1.06
	elif weapon == "seeker" and engine_tier("missile_siege") >= 1:
		amount *= 1.06
		if engine_tier("missile_siege") >= 2 and _engine_priority_target(enemy) and engine_siege_target == int(enemy.id) and engine_siege_expires >= time:
			amount *= 1.0 + 0.14 * float(engine_siege_stacks) + (0.06 if engine_tier("missile_siege") == 3 else 0.0) + (0.04 if _has_prototype("breach_optics") and enemy.kind == "boss_module" else 0.0)
	elif weapon == "arc" and engine_tier("storm_circuit") >= 1:
		amount *= 1.06
	elif weapon == "lance" and engine_tier("prism_hunter") >= 1:
		amount *= 1.06
	if weapon in ["pulse", "seeker", "arc", "lance"]:
		if str(enemy.kind).begins_with("boss"):
			amount *= (1.0 + passive_bonus("boss_hunter", 0.05, 0.15, 0.25)) * (1.0 + meta.boss_damage * 0.03)
			# Bulwark retains its slower fire and tank role, but is no
			# longer disproportionately weak at long bosses (World 1 included).
			if ship_id == "bulwark":
				amount *= 1.20
		if enemy.hp < enemy.max_hp * 0.35:
			amount *= 1.0 + passive_bonus("finisher", 0.04, 0.15, 0.25)
		if float(enemy.hp) > float(enemy.max_hp) * 0.75:
			amount *= 1.0 + passive_bonus("opening_salvo", 0.04, 0.15, 0.25)
	if weapon == "seeker" and _has_mutation("breach_seeker") and str(enemy.kind).begins_with("boss"):
		amount *= 1.25
	if pilot_id == "hunter" and hunter_mark_left > 0.0 and int(enemy.id) == hunter_target_id and weapon in ["pulse", "seeker", "arc", "lance"]:
		amount *= 1.15
	if bool(enemy.get("rival", false)) and str(enemy.get("rival_trait", "")) == "reactive_shield":
		if float(enemy.get("rival_shield_cooldown", 0.0)) <= 0.0 and amount >= 14.0:
			enemy.rival_shield_left = 1.3
			enemy.rival_shield_cooldown = 8.0
			_log("RIVAL SHIELD - break the rhythm")
		if float(enemy.get("rival_shield_left", 0.0)) > 0.0:
			amount *= 0.5
	if boss_spawned and tactical_rules() and str(enemy.kind).begins_with("boss") and time < float(_boss_core().get("exposed_until",-1.0)):
		amount *= 1.15
	if enemy.kind == "shieldguard":
		amount *= 0.72
	if enemy.kind == "boss_module":
		# Optional Hangar specialist tool: trade Cores for faster destruction
		# of exposed launch bays, vents and pylons, never the core itself.
		amount *= (2.40 if _has_prototype("breach_optics") else 1.0) * (1.0 + meta.module_breaker * 0.06)
	elif _has_prototype("breach_optics"):
		amount *= 0.90
	if enemy.kind == "boss2" and _alive_modules("launch_bay") > 0:
		amount *= (0.55 if _alive_modules("launch_bay") == 2 else 0.78) if campaign_choreography_active() else 0.85
	if enemy.kind == "boss3" and _alive_modules("vent") > 0:
		amount *= 0.28 if _alive_modules("vent") > 1 else 0.58
	if enemy.kind == "boss4" and _alive_modules("pylon") > 0:
		amount *= 0.28 if _alive_modules("pylon") > 1 else 0.58
	if upgrades.targeting > 0 and weapon in ["pulse", "seeker", "arc", "lance"] and rng.randf() < (upgrades.targeting * 0.05 + (0.05 if weapon == "pulse" and passive_link_active("smart_pulse") else 0.0) + (0.08 if weapon == "lance" and passive_link_active("lance_sight") else 0.0)):
		amount *= 3.0 if rank_at("targeting", 10) else (2.5 if rank_at("targeting", 5) else 2.0)
	if boss_spawned and stage in [3, 4] and str(enemy.kind) in ["boss3", "boss4"]:
		amount = minf(amount, maxf(0.0, float(enemy.hp) - _late_boss_floor(enemy)))
	# Feedback is a fixed amount of station integrity: weapon modifiers,
	# prototype penalties, and the armor multiplier cannot alter its value.
	if fixed_feedback:
		amount = feedback_amount
	if enemy.kind == HiddenSector.BOSS:
		if not fixed_feedback:
			if time >= archive_exposed_until:
				amount *= archive_sealed_factor()
			else:
				amount *= archive_exposed_damage_factor()
		if archive_phase < 2 or not archive_phase_released:
			var floor_hp: float = enemy.max_hp * HiddenSector.PHASE_FLOORS[archive_phase]
			amount = minf(amount, maxf(0.0, enemy.hp - floor_hp))
	var actual_damage: float = minf(maxf(0.0, amount), float(enemy.hp))
	# Do not consume a cross-weapon mark on a sealed boss phase or zero-hit.
	if actual_damage > 0.01:
		if spotter_triggered:
			enemy["evo_spotter_until"] = -1.0
			_evolution_feedback("spotter", enemy.p)
		if conductor_triggered:
			enemy["evo_conductor_until"] = -1.0
			_evolution_feedback("conductor", enemy.p)
		if weapon == "seeker" and evolution_id("seeker") == "breacher" and _engine_priority_target(enemy):
			_evolution_feedback("breacher", enemy.p)
		elif weapon == "arc" and evolution_id("arc") == "tempest" and not _engine_priority_target(enemy):
			_evolution_feedback("tempest", enemy.p)
	damage_dealt[weapon] = float(damage_dealt.get(weapon, 0.0)) + actual_damage
	# Source attribution is a breakdown of the same damage, never added to
	# weapon totals a second time. Store it on the flight for pause and resume.
	if actual_damage>0 and (not study.is_empty() or origin_tech!=""):
		var key: String = weapon if origin_tech=="" else origin_tech
		if not study.is_empty():
			study.damage[key] = float(study.damage.get(key,0.0)) + actual_damage
		if origin_tech!="" and Tech.expanded(self):
			if not tech.has("direct"): tech.direct = {}
			tech.direct[key] = float(tech.direct.get(key,0.0)) + actual_damage
	# A strong build can cross the entire capture band in a single hit.
	# Convert the same enemy instead of requiring a lucky one-tick window.
	# Only real auto-weapons qualify; ally damage cannot chain captures.
	if actual_damage >= float(enemy.hp) and weapon in ["pulse", "seeker", "arc", "lance"] and (int(upgrades.get("jammer", 0)) >= 5 or "boarding" in tech.get("owned",[])) and not boss_spawned and time >= hijack_ready_at:
		var capacity: int = hijack_capacity()
		if capacity >= 2 and hijacked_ships.size() < capacity and _hijack_eligible(enemy, 1.0, true):
			_convert_hijacked_ship(enemy, capacity)
			return
	enemy.hp -= amount
	if not tech.is_empty() and actual_damage>0.0 and weapon in ["pulse","seeker","arc","lance","escort","engine_hijacker"]:
		Tech.hit(self,weapon,enemy.p,float(enemy.get("jam_until",0))>time)
	if weapon in ["pulse", "seeker", "arc", "lance"]:
		_evolution_on_weapon_hit(enemy, actual_damage, weapon)
	if actual_damage > 0.0 and weapon in ["pulse", "seeker", "arc", "lance"] and _engine_priority_target(enemy):
		_engine_charge_salvage(minf(0.38, actual_damage / 140.0))
	effects.append({"kind": "impact", "p": enemy.p, "life": 0.16, "max_life": 0.16, "born": tick})
	if enemy.hp > 0:
		if weapon in ["pulse", "seeker", "arc", "lance"]:
			_engine_on_weapon_hit(enemy, actual_damage, weapon)
		if boss_spawned and stage in [3, 4] and str(enemy.kind) in ["boss3", "boss4"]:
			_advance_late_boss_phase(enemy)
		return
	if weapon == "lance" and _has_mutation("capacitor_lance") and lance_refund_ready:
		lance_timer = maxf(0.0, lance_timer - 0.65)
		lance_refund_ready = false
		effects.append({"kind":"timed-counter", "p":enemy.p, "life":0.45, "max_life":0.45, "born":tick})
		_mutation_feedback("capacitor_lance", enemy.p)
	if bool(enemy.get("rival", false)) and rival_outcome.is_empty():
		rival_outcome = "retired"
		rival_retire_pending = true
		_log("RIVAL DEFEATED - " + str(rival_record.get("name", "Captain")))
	if enemy.kind == "archive_courier":
		if signal_status == "courier" and time < signal_until:
			_receive_signal()
		effects.append({"kind":"explosion", "p":enemy.p, "life":0.5, "max_life":0.5, "born":tick})
		return
	if not bool(enemy.get("no_reward", false)):
		kills += 1
		if not tech.is_empty(): Tech.killed(self,enemy,weapon)
		if not str(enemy.kind).begins_with("boss") and enemy.kind != "archive_courier":
			_engine_charge_salvage(1.0 + (0.20 if pilot_id == "scavenger" else 0.0) + (0.15 if _has_prototype("salvage_charter") else 0.0))
	# Ace rewards rapid, accurate auto-weapon kills with a visible crossfire
	# from the destruction point. The shots cannot trigger the combo again.
	if pilot_id == "ace" and not bool(enemy.get("no_reward", false)) and weapon in ["pulse", "seeker", "arc", "lance"] and not str(enemy.kind).begins_with("boss"):
		ace_chain = ace_chain + 1 if ace_chain_left > 0.0 else 1
		ace_chain_left = 6.0
		if ace_chain >= 3:
			ace_chain = 0
			ace_chain_left = 0.0
			var strikes := 0
			for nearby in enemies:
				if strikes >= 2:
					break
				if float(nearby.hp) > 0.0 and int(nearby.id) != int(enemy.id) and enemy.p.distance_squared_to(nearby.p) <= 370.0 * 370.0:
					effects.append({"kind":"lance", "p":enemy.p, "to":nearby.p, "life":0.45, "max_life":0.45, "born":tick})
					_damage_enemy(nearby, 14.0 * weapon_power(), "precision")
					strikes += 1
			if strikes > 0:
				pilot_procs.ace += 1
				_log("PRECISION CROSSFIRE - Ace volley")
	# Hunter's hunted target pays off with an immediate shield recovery and
	# frees the lock for the next threat; the next mark is not instantaneous.
	if pilot_id == "hunter" and not bool(enemy.get("no_reward", false)) and int(enemy.id) == hunter_target_id and hunter_mark_left > 0.0:
		shield = minf(max_shield, shield + 10.0)
		hunter_target_id = -1
		hunter_mark_left = 0.0
		hunter_mark_cooldown = maxf(hunter_mark_cooldown, 10.0)
		pilot_procs.hunter += 1
		_log("HUNT COMPLETE - shields restored")
	# The Salvager turns collected wreckage into a physical shockwave every
	# twelve real kills. Chained wreckage damage does not trigger itself.
	if weapon == "arc" and _has_mutation("arc_reactor"):
		var chained := 0
		for nearby in enemies:
			if chained >= 2:
				break
			if float(nearby.hp) > 0.0 and int(nearby.id) != int(enemy.id) and nearby.p.distance_squared_to(enemy.p) <= 180.0 * 180.0:
				effects.append({"kind":"arc", "p":enemy.p, "to":nearby.p, "life":0.42, "max_life":0.42, "born":tick})
				_damage_enemy(nearby, amount * 0.35, "nova")
				chained += 1
		if chained > 0:
			_mutation_feedback("arc_reactor", enemy.p)
	if pilot_id == "scavenger" and not bool(enemy.get("no_reward", false)) and weapon != "scrap" and kills % 12 == 0 and not str(enemy.kind).begins_with("boss"):
		effects.append({"kind":"ion-burst", "p":enemy.p, "radius":145.0, "life":0.65, "max_life":0.65, "born":tick})
		var jumped := 0
		for nearby in enemies:
			if jumped >= 2:
				break
			if float(nearby.hp) > 0.0 and int(nearby.id) != int(enemy.id) and nearby.p.distance_squared_to(enemy.p) <= 145.0 * 145.0:
				_damage_enemy(nearby, 30.0 * weapon_power(), "scrap")
				jumped += 1
		pilot_procs.scavenger += 1
		_log("SCRAP STORM - salvaged wreckage discharged")
	if not bool(enemy.get("no_reward", false)):
		_repair_flight(passive_bonus("field_medic", 0.10, 0.25, 0.50))
	if enemy.kind == "boss_module":
		if str(enemy.get("role", "")) in ["launch_bay","vent"] and counter_open():
			_finish_window(true)
		if campaign_choreography_active() and str(enemy.get("role", "")) == "vent":
			var core := _boss_core()
			if not core.is_empty():
				core["vent_cooling_until"] = time + 2.5
				heat_left = 0.0
				effects.append({"kind":"vent-release", "p":enemy.p, "life":1.05, "max_life":1.05, "born":tick})
				_log("COOLING VENT DOWN - WEAPONS RESTORED")
		effects.append({"kind":"boss-module-break", "p":enemy.p, "role":str(enemy.get("role", "module")), "life":0.85, "max_life":0.85, "born":tick})
		if not bool(enemy.get("no_reward", false)):
			bonus_cores += int(meta.module_salvage)
		if boss_spawned and stage in [3, 4]:
			_advance_late_boss_phase(_boss_core())
		_log(str(enemy.name) + " destroyed - " + boss_phase_label())
	if str(enemy.get("elite_role", "")) == "leader":
		# Escorts should lose their buff even if the leader dies before all
		# queued wings appear. This is a brief tactical opening, not a kill
		# reward or a free removal of the remaining enemies.
		var disrupted := 0
		var squad_id: int = int(enemy.id)
		for wing in enemies:
			if int(wing.id) != squad_id and int(wing.get("elite_squad", -1)) == squad_id and float(wing.hp) > 0.0:
				wing["elite_disrupted"] = true
				wing.fire = maxf(float(wing.fire), 1.8)
				disrupted += 1
		for queued in encounter_queue:
			if queued is Dictionary and int(queued.get("squad", -1)) == squad_id:
				queued["disrupted"] = true
				disrupted += 1
		effects.append({"kind":"elite-broken", "p":enemy.p, "source":squad_id, "life":1.25, "max_life":1.25, "born":tick})
		_log("FORMATION BROKEN - %d escorts disrupted" % disrupted)
	if salvage_left > 0.0 and not bool(enemy.get("no_reward", false)) and not secret_entered and enemy.kind != "archive_courier" and not bool(enemy.get("rival", false)) and not bool(enemy.get("rival_escort", false)):
		var salvage_pay: int = mini(1 + int(upgrades.salvage / 2) + (1 if synergy_active("salvager") else 0), maxi(0, salvage_core_cap() - salvage_window_cores))
		salvage_window_cores += salvage_pay
		bonus_cores += salvage_pay
	# Boss components are targets, but only the core can end a stage or pay a contract.
	var is_boss := _is_boss(str(enemy.kind))
	effects.append({"kind": "explosion", "p": enemy.p, "life": 1.5 if is_boss else 0.5, "max_life": 1.5 if is_boss else 0.5, "born": tick, "boss": is_boss, "victim":str(enemy.kind)})
	var before := charges.size()
	for charge in charges:
		if int(charge.source) == int(enemy.id):
			# Explain why a heavy-beam warning vanishes when its emitter dies.
			# The playfield holds the cue in real time even at 3x game speed.
			effects.append({"kind":"beam-canceled", "p":enemy.p, "x":float(charge.x), "source":int(enemy.id), "reason":"source", "life":1.0, "max_life":1.0, "born":tick})
	charges = charges.filter(func(c): return c.source != enemy.id)
	beams_cancelled += before - charges.size()
	if charges.size() < before:
		_log("Beam canceled - charging enemy destroyed")
	_award_enemy_xp(float(enemy.xp))
	if enemy.kind == "splitter" and _crowd_count() < _enemy_limit() - 2:
		for i in range(2):
			_add_enemy("drone", enemy.p + Vector2((i * 2 - 1) * 22, 14))
	if is_boss:
		if secret_entered:
			archive_attack = ""
			bullets.clear()
		if not secret_entered and hull > max_hull * 0.60:
			bonus_cores += int(meta.clean_clear) * 3
		var route_bounty: int = int(_route_value("bounty", 30.0 if stage_risk > 1.0 else 0.0))
		if route_bounty > 0:
			var reward: int = route_bounty * stage
			bonus_cores += reward
			bounty_earned += reward
			_log("Bounty done - +%d Cores" % reward)
		last_boss_position = enemy.p
		stage_clears = stage
		stage_transition_queued = true
		_log("%s destroyed · Stage %d complete" % [boss_name(), stage])

func _award_enemy_xp(base_xp: float) -> void:
	if challenge.get("kind") == "gauntlet": return
	xp += base_xp * (1.0 + meta.xp * hangar_rank_bonus("xp") + upgrades.harvester * 0.08 + (0.15 if rank_at("harvester", 5) else 0.0) + (0.25 if rank_at("harvester", 10) else 0.0) + (0.20 if passive_link_active("field_recovery") else 0.0) + (0.25 if pilot_id == "scavenger" else 0.0)) * _route_value("xp", 1.50 if route_choice == "bounty" else 1.0)
	while xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		pending_levels += 1

func xp_needed() -> int:
	# About two thirds as many level-ups as the old 25 + 9 per level, each
	# worth 3 ranks instead of 2 (World 1: about 12 instead of 17).
	return 28 + (level - 1) * 21

## Ranks a card adds when picked at its current rank.
static func rank_gain(card: Dictionary, before: int) -> int:
	var cap := int(card.get("max", 10))
	if str(card.get("tag", "")) == "ABILITY" and before == 0:
		return 1
	var after := before + RANKS_PER_PICK
	if after == cap - 1:
		after = cap
	return maxi(0, mini(cap, after) - before)

func _hit(amount: float, kind: String, source: String) -> void:
	if ended:
		return
	amount *= stage_damage_scale() * enemy_damage_multiplier()
	if aegis_left > 0:
		if ship_id == "vanguard" and tactical_rules() and tick <= int(signature.get("guard",-1)) and amount > 0:
			signature.erase("guard")
			signature.armed = true
			_signature_cue(ship_position(), false)
		prevented += amount
		effects.append({"kind": "shield-hit", "p": ship_position(), "life": 0.16, "max_life": 0.16, "born": tick})
		return
	var reduced := amount * stage_risk * stage_defense
	# Boss projectile defense only covers ordinary status/chaff rounds and
	# boss-launched missiles. Charged heavy beams and slag still require
	# their own specific counters, not an invisible blanket resistance.
	if source.begins_with("boss") and kind not in ["heavy", "hazard"]:
		reduced *= 1.0 - float(meta.point_defense) * 0.05
	# Simultaneous boss4 heavy lanes can both hit an autopiloted ship on a
	# single simulation frame. Leave the first full-strength and cap the
	# second to 35%, without shortening charge telegraphs or changing Aegis.
	if kind == "heavy":
		if tick == last_heavy_hit_tick:
			reduced *= 0.35
			_log("Overlapping heavy beams - second hit reduced")
		last_heavy_hit_tick = tick
	# Haven's support chassis resists damaging status rounds, which dominate
	# later worlds; direct beams, chaff, mines and escaped enemies still hurt.
	if kind in ["ion", "corrosion", "disrupt", "heat", "gravity", "void"]:
		reduced *= status_damage_multiplier()
	if kind in ["heavy", "ordnance"] or (kind == "hazard" and source in ["Molten slag", "Proximity mine"]):
		reduced *= (1.0 - passive_bonus("ablative", 0.03, 0.05, 0.05)) * (1.0 - meta.beam_plating * 0.03)
		# Fortress plating: Bulwark died to Harvester beams and missiles in
		# no-Hangar World 1 despite its hull. It now shrugs off part of them.
		# 50% (was 30%; 20% before Bulwark traded Aegis for Deflector).
		if ship_id == "bulwark":
			reduced *= 0.50
	if kind == "ion":
		shield_offline = maxf(shield_offline, 4.0 * status_duration_scale())
	elif kind == "heat":
		# Toned down: -15% automatic damage for 3.5s (was -25% for 5s), so
		# World 3 heat stays a pressure to answer, not a near-permanent tax.
		if not _vent_cooling_active():
			heat_left = maxf(heat_left, 3.5 * status_duration_scale())
	elif kind == "gravity":
		gravity_left = maxf(gravity_left, 4.5 * status_duration_scale())
	elif kind == "void":
		# The Citadel's early void swarms once bypassed shields for 30% on
		# every hit, disproportionately punishing non-Nova defensive builds.
		# Preserve the shield-piercing identity while leaving counterplay.
		var hull_bleed := 0.20 if stage == 4 else 0.30
		hull = maxf(0.0, hull - reduced * hull_bleed * hull_damage_multiplier())
		reduced *= 1.0 - hull_bleed
	elif kind == "corrosion":
		corrosion_left = maxf(corrosion_left, 5.0 * status_duration_scale())
	elif kind == "disrupt":
		for id in active_slots:
			if cooldowns[id] > 0.0:
				cooldowns[id] = minf(60.0, cooldowns[id] + 2.0 * status_duration_scale())
	if kind == "chaff":
		reduced = maxf(reduced * 0.25, reduced - upgrades.armor * 0.35 - meta.armor * 0.12 - (0.75 if ship_id == "bulwark" else 0.0) - (0.65 if rank_at("armor", 5) else 0.0) - (1.10 if rank_at("armor", 10) else 0.0) - (0.25 if passive_link_active("reinforced_plating") else 0.0))
	var shield_damage := minf(shield, reduced)
	var had_shield := shield > 0.0
	shield -= shield_damage
	var hull_damage := reduced - shield_damage
	if not tech.is_empty():
		if hull_damage > 0.0 or (kind == "void" and reduced > 0): tech.reset = tick
		if shield_damage>0 and "rebound" in tech.owned:
			for _i in range(mini(3,Tech.charge(tech,"rebound",shield_damage,20))):
				Tech.enqueue(self,"rebound",ship_position())
		if had_shield and shield<=0 and "nursery" in tech.owned and Tech.ready(self,"nursery",240):
			for _i in range(2): Tech.ally(self,"nursery",360)
	hull = maxf(0.0, hull - hull_damage * hull_damage_multiplier())
	effects.append({"kind": "hull-hit" if hull_damage > 0 else "shield-hit", "p": ship_position(), "life": 0.22, "max_life": 0.22, "born": tick})
	damage_taken[kind] = float(damage_taken.get(kind, 0.0)) + reduced
	if had_shield and shield <= 0:
		if pilot_id == "engineer" and hull > 0.0:
			sentry_left = 6.0
			sentry_timer = 0.0
			pilot_procs.engineer += 1
			_log("FIELD SENTRY - Engineer deployed an emergency turret")
		shield_offline = maxf(0.5, (1.5 if passive_link_active("shield_cycle") else 3.0) - meta.shield_restart * 0.2)
		effects.append({"kind": "shield-break", "p": ship_position(), "life": 0.75, "max_life": 0.75, "born": tick})
		_log("Shield broke")
		# Shieldstorm is an earned Aegis + Flak fusion, not a free route effect.
		# Once per world, its reactive pulse sweeps projectiles/charges (not enemies
		# or XP) after an actual survivable shield break. World 1 is unchanged.
		if stage >= 2 and "shieldstorm" in active_slots and not shieldstorm_pulse_used and hull > 0.0:
			shieldstorm_pulse_used = true
			Tech.intercepted(self,bullets.size())
			for bullet in bullets:
				prevented += float(bullet.get("damage", 0.0))
			beams_cancelled += charges.size()
			bullets.clear()
			charges.clear()
			effects.append({"kind":"fusion-cast", "fusion":"shieldstorm", "p":ship_position(), "life":0.9, "max_life":0.9, "born":tick, "targets":[]})
			_log("Shieldstorm fired when your shield broke")
		if _has_prototype("emergency_safeguard") and not safeguard_used:
			safeguard_used = true
			shield_offline = 0.0
			shield = minf(max_shield, max_shield * 0.80)
			hull = minf(max_hull, hull + 15.0)
			_log("Emergency Safeguard: 80% shield and 15 hull back")
	if kind != "chaff" or hull_damage > 0.0:
		_log("%s · %.1f %s damage%s" % [source, reduced, kind, " to hull" if hull_damage > 0 else " to shield"])
	if hull <= 0 and not _try_second_wind():
		ended = true
		if source == "rival" or content.enemies.has(source):
			last_killing_source = source
		var availability := PackedStringArray()
		for id in Catalog.ABILITIES:
			if upgrades[id] > 0:
				availability.append("%s %.1fs" % [content.abilities[id].name, cooldowns[id]])
		_log("Hull lost · " + " / ".join(availability))
	else:
		_try_emergency_field()

# Once per flight, low hull from any source (hits or damage over time)
# deploys the Hangar's Emergency Field.
## Hangar Second wind: once per run, a killing blow leaves the ship at
## 25% hull (+15% per extra rank) with a short moment of immunity.
func _try_second_wind() -> bool:
	if second_wind_used or int(meta.get("second_wind", 0)) <= 0:
		return false
	second_wind_used = true
	hull = max_hull * (0.25 + 0.15 * float(int(meta.second_wind) - 1))
	aegis_left = maxf(aegis_left, 1.5)
	_log("SECOND WIND - back in the fight")
	return true

func _try_emergency_field() -> void:
	if hull > 0.0 and hull < max_hull * 0.35 and meta.emergency > 0 and not emergency_used:
		emergency_used = true
		aegis_left = maxf(aegis_left, 1.0 + meta.emergency * 0.5)
		_log("Emergency field: immune for a moment")

func activate(ability: String) -> bool:
	if ended or stage_transition_queued or secret_intro_pending or not intermission_step.is_empty() or not cards.is_empty() or ability not in active_slots or not cooldowns.has(ability) or int(upgrades.get(ability, 0)) <= 0 or cooldowns[ability] > 0.0:
		return false
	var prior_bullets := bullets.size()
	ability_uses += 1
	if intro_run and ability == "aegis":
		intro_aegis_prompt = false
	if signal_cast_window():
		_receive_signal()
	if secret_entered and not archive_attack.is_empty():
		_counter_archive_attack()
	if tactical_rules() and ship_id == "vanguard" and ability in ["aegis","nova_aegis"]:
		signature.guard = tick + 48
	if tactical_rules() and ship_id == "kestrel" and ability in ["overdrive","railstorm"]:
		signature.streak = 0
	_counter_cast(ability)
	var effect_strength: float = ability_power() * _active_rank_scale(ability)
	cooldowns[ability] = float(content.abilities[ability].cooldown) * maxf(0.4, 1.0 - upgrades.coolant * 0.08 - meta.ability_cooldown * hangar_rank_bonus("ability_cooldown") - (0.15 if pilot_id == "tactician" else 0.0)) * cooldown_multiplier() * _active_rank_cooldown(ability)
	if ability in DRONE_ABILITIES and synergy_active("swarm"):
		cooldowns[ability] *= 0.85
	if not stage_casts.has(ability):
		cooldowns[ability] *= 1.0 - meta.opening_charge * 0.10
		stage_casts[ability] = true
	cooldown_totals[ability] = cooldowns[ability]
	_repair_flight(meta.cast_repair)
	aftercast_left = 4.0
	_shield_flight(meta.reserve_shield * 5 + max_shield * passive_bonus("shield_surge", 0.0075, 0.025, 0.05))
	if artifact_id == "custodian_core" and daily_day.is_empty():
		var shield_before: float = shield
		_shield_flight(max_shield * 0.08)
		var recovered: float = shield - shield_before
		if recovered > 0.001:
			effects.append({"kind":"custodian-shield","p":ship_position(),"amount":recovered,"ability":ability,"life":0.85,"max_life":0.85,"born":tick})
	_log(str(content.abilities[ability].name) + " used")
	# The Tactician gets one earned counterbattery per world. An ability used
	# on an empty screen earns nothing: time it into real incoming danger.
	if pilot_id == "tactician" and not tactician_counter_used:
		var imminent: bool = charges.any(func(c): return float(c.remaining) > 0.0 and float(c.remaining) <= 0.8)
		for bullet in bullets:
			if (bullet.p + bullet.v * 0.35).distance_squared_to(ship_position(time + 0.35)) < 110.0 * 110.0:
				imminent = true
				break
		if imminent:
			tactician_counter_used = true
			var kept: Array = []
			var suppressed := 0
			for bullet in bullets:
				if suppressed < 3 and bullet.p.distance_squared_to(ship_position()) <= 155.0 * 155.0:
					prevented += float(bullet.get("damage", 0.0))
					suppressed += 1
				else:
					kept.append(bullet)
			bullets = kept
			for slot in active_slots:
				if cooldowns.has(slot) and float(cooldowns[slot]) > 0.0:
					cooldowns[slot] *= 0.82
					if slot == ability:
						cooldown_totals[slot] = cooldowns[slot]
			effects.append({"kind":"ion-burst", "p":ship_position(), "radius":150.0, "life":0.6, "max_life":0.6, "born":tick})
			pilot_procs.tactician += 1
			_log("TACTICAL COUNTERBATTERY - %d enemies jammed" % suppressed)
	if not fusion_spec(ability).is_empty():
		_activate_fusion(ability, effect_strength)
		Tech.cast(self,prior_bullets-bullets.size())
		if ability in ["ghost_signal", "stasis_lock"]:
			_try_hijack(true)
		return true
	if ability == "aegis":
		# A well-read telegraph earns a small resource rebate; blind cooldown
		# casts still give normal short-lived immunity without the bonus.
		var imminent := charges.any(func(c): return float(c.remaining) > 0.0 and float(c.remaining) <= 0.7 and absf(ship_position(time + float(c.remaining)).x - float(c.x)) < 43.0)
		if not imminent:
			var near_ship: Vector2 = ship_position(time + 0.30)
			for bullet in bullets:
				if (bullet.p + bullet.v * 0.30).distance_squared_to(near_ship) < 65.0 * 65.0:
					imminent = true
					break
		if imminent:
			_shield_flight((18.0 if stage >= 2 else 14.0) * effect_strength)
			cooldowns[ability] *= 0.75
			cooldown_totals[ability] = cooldowns[ability]
			effects.append({"kind":"timed-counter", "p":ship_position(), "life":0.65, "max_life":0.65, "born":tick})
			_log("Aegis timed well - shield restored")
		aegis_left = minf((1.8 + (upgrades.aegis - 1) * 0.25) * effect_strength, maxf(0.0, cooldowns[ability] - 1.5))
	elif ability == "nova":
		beams_cancelled += charges.size()
		charges.clear()
		prevented += bullets.reduce(func(total, b): return total + b.damage if b.p.distance_squared_to(ship_position()) < 160 * 160 else total, 0.0)
		bullets.clear()
		effects.append({"kind": "nova", "p": ship_position(), "life": 0.65, "max_life": 0.65, "born": tick})
		for enemy in enemies:
			_damage_enemy(enemy, 65.0 * (1 + (upgrades.nova - 1) * 0.25) * effect_strength, "nova")
		enemies = enemies.filter(func(e): return e.hp > 0.0)
	elif ability == "barrage":
		var targets := enemies.filter(func(e): return e.hp > 0)
		for i in range(7 + (int(upgrades.barrage) - 1) * 2):
			var target: Dictionary = targets[i % targets.size()] if not targets.is_empty() else {}
			shots.append({"p":ship_position() + Vector2(0, -30), "v":Vector2.UP.rotated((i - 3) * 0.14) * 650, "damage":(24 + upgrades.barrage * 5) * effect_strength, "weapon":"barrage", "target":int(target.get("id", -1))})
	elif ability == "overdrive":
		overdrive_left = (4.0 + (upgrades.overdrive - 1) * 0.6) * effect_strength
	elif ability == "chrono":
		chrono_left = (4.0 + (upgrades.chrono - 1) * 0.5) * effect_strength
	elif ability == "mend":
		mend_left = 4.0 * drone_duration_scale()
		# This ship invests in field repair instead of the second starting gun.
		mend_rate = (24 + (upgrades.mend - 1) * 6) * effect_strength * (1.25 if ship_id == "haven" else 1.0) / 4.0
		# Repair drones are the support counter to the status damage in
		# Ion Storm and the weapon-suppressing heat of Solar Foundry.
		if corrosion_left > 0.0 or heat_left > 0.0:
			corrosion_left = 0.0
			heat_left = 0.0
			_log("Repair cleared corrosion and heat")
		# Later-world Mend can also reboot suppressed shields.
		if stage >= 2 and shield_offline > 0.0:
			shield_offline = 0.0
			_log("Repair restarted your shield")
		if upgrades.mend >= 5:
			_shield_flight(15)
	elif ability == "flak":
		var close_call := false
		for bullet in bullets:
			if bullet.kind == "ordnance" and (bullet.p + bullet.v * 0.45).distance_squared_to(ship_position(time + 0.45)) < 90.0 * 90.0:
				close_call = true
			elif bullet.kind in ["mine", "slag"] and float(bullet.get("fuse", 10.0)) <= 0.75 and bullet.p.distance_squared_to(ship_position()) < 110.0 * 110.0:
				close_call = true
		var stopped := bullets.filter(func(b): return b.kind in ["ordnance", "mine", "slag"]).size()
		bullets = bullets.filter(func(b): return b.kind not in ["ordnance", "mine", "slag"])
		prevented += stopped * 12.0
		if stopped > 0 and close_call:
			_shield_flight((16.0 if stage >= 2 else 10.0) * effect_strength)
			cooldowns[ability] *= 0.90
			cooldown_totals[ability] = cooldowns[ability]
			effects.append({"kind":"timed-counter", "p":ship_position(), "life":0.65, "max_life":0.65, "born":tick})
			_log("Flak near miss - shield restored")
		for enemy in enemies:
			if enemy.kind in ["missile_bomber", "minelayer", "slag_bomber", "boss2", "boss3", "boss4"]:
				_damage_enemy(enemy, 30.0 * effect_strength, "flak")
	elif ability == "emp":
		beams_cancelled += charges.size()
		charges.clear()
		emp_left = (3.0 + upgrades.emp * 0.25) * effect_strength
	elif ability == "deflector":
		var remaining: Array = []
		var absorbed := 0
		var defended := 0.0
		for bullet in bullets:
			if _is_small_shot(str(bullet.kind)) and bullet.p.distance_squared_to(ship_position()) < 300.0 * 300.0:
				absorbed += 1
				defended += float(bullet.damage)
			else:
				remaining.append(bullet)
		bullets = remaining
		_shield_flight(absorbed * (2.0 + upgrades.deflector * 0.5))
		prevented += absorbed * 1.5
		_return_fire(defended)
	elif ability == "strike":
		var target: Dictionary = {}
		for enemy in enemies:
			if target.is_empty() or enemy.hp > target.hp:
				target = enemy
		for charge in charges:
			for enemy in enemies:
				if enemy.id == charge.source:
					target = enemy
		if not target.is_empty():
			# A bounded slice of boss max HP keeps Rail Strike useful in later worlds.
			var boss_bonus := minf(2200.0, float(target.max_hp) * 0.008) if str(target.kind).begins_with("boss") else 0.0
			_damage_enemy(target, (170.0 + 70.0 * upgrades.strike + boss_bonus) * effect_strength, "strike")
	elif ability == "prism":
		var remaining: Array = []
		var reflected := 0
		for bullet in bullets:
			if reflected < 18 and _is_small_shot(str(bullet.kind)) and bullet.p.distance_squared_to(ship_position()) < 310.0 * 310.0:
				var target := _nearest(bullet.p)
				shots.append({"p": bullet.p, "v": Vector2.UP * 630.0, "damage": (15.0 + upgrades.prism * 4.0) * effect_strength, "weapon": "barrage", "target": int(target.get("id", -1))})
				reflected += 1
			else:
				remaining.append(bullet)
		bullets = remaining
		prevented += reflected * 1.5
		_reversal(reflected)
	elif ability == "barrier":
		barrier_left = (6.0 + upgrades.barrier * 0.75) * effect_strength
	elif ability == "capacitor":
		shield_offline = 0.0
		_shield_flight((30.0 + upgrades.capacitor * 15.0) * effect_strength)
	elif ability == "focus":
		focus_left = (6.0 + upgrades.focus * 0.6) * effect_strength
	elif ability == "decoy":
		decoy_left = (5.0 + upgrades.decoy * 0.6) * effect_strength
	elif ability == "jammer":
		jammer_left = (5.0 + upgrades.jammer * 0.5) * effect_strength
		# The regular cast suppresses future charges. A cast during the visible
		# final 1.5s of a beam charge also interrupts it and earns a cooldown rebate.
		var precise_interrupt := charges.any(func(c): return float(c.remaining) > 0.0 and float(c.remaining) <= 0.9)
		var interrupted := charges.filter(func(c): return float(c.remaining) > 0.0 and float(c.remaining) <= 1.5).size()
		if interrupted > 0:
			charges = charges.filter(func(c): return float(c.remaining) > 1.5)
			beams_cancelled += interrupted
			cooldowns[ability] *= (0.70 if precise_interrupt else 0.90)
			cooldown_totals[ability] = cooldowns[ability]
			effects.append({"kind":"timed-counter", "p":ship_position(), "life":0.65, "max_life":0.65, "born":tick})
			_log("Signal jammer interrupted %d charging beam(s)" % interrupted)
	elif ability == "siphon":
		var target := _nearest(ship_position())
		if not target.is_empty():
			# Scale boss damage modestly, but never allow late-world boss HP to
			# create limitless healing. Heal only for damage actually inflicted.
			var boss_bonus := minf(1200.0, float(target.max_hp) * 0.004) if str(target.kind).begins_with("boss") else 0.0
			var before: float = float(damage_dealt.get("siphon", 0.0))
			_damage_enemy(target, (75.0 + upgrades.siphon * 38.0 + boss_bonus) * effect_strength, "siphon")
			var actual: float = maxf(0.0, float(damage_dealt.get("siphon", 0.0)) - before)
			_repair_flight(minf(25.0 * effect_strength, actual * 0.30))
	elif ability == "overload":
		var remaining: Array = []
		var detonated := 0
		for bullet in bullets:
			if bullet.kind == "chaff" and bullet.p.distance_squared_to(ship_position()) < 450.0 * 450.0:
				detonated += 1
			else:
				remaining.append(bullet)
		bullets = remaining
		for enemy in enemies:
			_damage_enemy(enemy, minf(250.0, 35.0 + detonated * 5.0 + upgrades.overload * 14.0) * effect_strength, "overload")
	elif ability == "reboot":
		for id in active_slots:
			if id != "reboot":
				cooldowns[id] = maxf(0.0, cooldowns[id] * 0.4 - 2.0 * upgrades.reboot * effect_strength)
	elif ability == "wing_drones":
		_launch_escorts(2 + int(rank_at("wing_drones",5)) + int(rank_at("wing_drones",10)), (6.0 + (upgrades.wing_drones-1)*0.35) * effect_strength, (12.0 + upgrades.wing_drones*2.5) * effect_strength)
	elif ability == "guard_drones":
		_launch_guards(2 + int(rank_at("guard_drones",5)) + int(rank_at("guard_drones",10)), (6.0 + (upgrades.guard_drones-1)*0.4) * effect_strength)
	elif ability == "ion_mine":
		_deploy_ion_mines(2 if rank_at("ion_mine",10) else 1, (150.0+upgrades.ion_mine*24.0)*effect_strength, 190.0 if rank_at("ion_mine",5) else 150.0)
	elif ability == "salvage":
		salvage_left = (10.0 + upgrades.salvage * 1.0) * effect_strength
		salvage_window_cores = 0
	Tech.cast(self,prior_bullets-bullets.size())
	if ability in ["jammer", "emp", "decoy"]:
		_try_hijack(true)
	if ability not in ["aegis", "nova", "ion_mine"]:
		effects.append({"kind":ability, "p":ship_position(), "life":0.6, "max_life":0.6, "born":tick})
	return true

func _activate_fusion(id: String, strength: float) -> void:
	# One cast, one cooldown, and one occupied slot for the two source abilities.
	var visual := {"kind":"fusion-cast", "fusion":id, "p":ship_position(), "life":0.9, "max_life":0.9, "born":tick, "targets":[]}
	match id:
		"nova_aegis":
			# Countering a telegraphed beam or a shot about to connect pays off.
			# Firing as soon as the cooldown ends still clears bullets, but loses
			# the shield, hull and cooldown rebate of a well-timed counter.
			var counter_window: bool = charges.any(func(c): return float(c.remaining) <= 0.7)
			if not counter_window:
				var soon: Vector2 = ship_position(time + 0.30)
				for bullet in bullets:
					if (bullet.p + bullet.v * 0.30).distance_squared_to(soon) < 65.0 * 65.0:
						counter_window = true
						break
			visual["counter"] = counter_window
			if counter_window:
				_shield_flight(40.0 * strength)
				_repair_flight(12.0 * strength)
				cooldowns[id] *= 0.65
				_log("Nova Guard blocked incoming fire")
			aegis_left = maxf(aegis_left, minf((3.8 if counter_window else 2.4) * strength, maxf(0.0, cooldowns[id] - 1.5)))
			_shield_flight(28.0 * strength)
			beams_cancelled += charges.size()
			charges.clear()
			prevented += bullets.reduce(func(sum, b): return sum + float(b.damage), 0.0)
			bullets.clear()
			# The blast is deliberately modest on an early cast; a true counter
			# is much more powerful. This makes timing matter more than spam.
			var blast: float = (235.0 if counter_window else 70.0) * strength
			for enemy in enemies:
				_damage_enemy(enemy, blast, "nova")
		"shieldstorm":
			# A protective alternative to Nova Guard: no free kills or blast XP.
			for bullet in bullets:
				prevented += float(bullet.get("damage", 0.0))
			beams_cancelled += charges.size()
			bullets.clear()
			charges.clear()
			shield_offline = 0.0
			_shield_flight(45.0 * strength)
			aegis_left = maxf(aegis_left, minf(3.3 * strength, maxf(0.0, cooldowns[id] - 1.5)))
			_log("Shieldstorm cleared bullets and refilled shield")
		"railstorm":
			overdrive_left = maxf(overdrive_left, 7.0 * strength)
			for n in range(3):
				var target: Dictionary = _nearest(ship_position())
				if not target.is_empty():
					visual.targets.append(target.p)
					_damage_enemy(target, 180.0 * strength, "strike")
		"stasis_lock":
			chrono_left = maxf(chrono_left, 6.0 * strength)
			emp_left = maxf(emp_left, 5.0 * strength)
			beams_cancelled += charges.size()
			charges.clear()
			for enemy in enemies:
				_damage_enemy(enemy, 45.0 * strength, "nova")
		"repair_matrix":
			mend_left = 6.0
			mend_rate = (62.0 * strength) / mend_left
			shield_offline = 0.0
			_shield_flight(65.0 * strength)
			barrier_left = maxf(barrier_left, 4.0 * strength)
			corrosion_left = 0.0
			heat_left = 0.0
		"missile_grid":
			var stopped := bullets.filter(func(b): return b.kind in ["ordnance", "mine", "slag"]).size()
			bullets = bullets.filter(func(b): return b.kind not in ["ordnance", "mine", "slag"])
			prevented += stopped * 12.0
			var targets: Array = enemies.filter(func(e): return float(e.hp) > 0.0)
			for n in range(14):
				if targets.is_empty():
					break
				var target: Dictionary = targets[n % targets.size()]
				shots.append({"p":ship_position() + Vector2((n % 3 - 1) * 9, -28), "v":Vector2.UP.rotated((n - 7) * 0.10) * 710.0, "damage":40.0 * strength, "weapon":"barrage", "fusion":id, "target":int(target.id)})
		"scrap_converter":
			salvage_left = maxf(salvage_left, 16.0 * strength)
			salvage_window_cores = 0
			var target: Dictionary = _nearest(ship_position())
			if not target.is_empty():
				visual.targets.append(target.p)
				var dealt: float = minf(float(target.hp), 175.0 * strength)
				_damage_enemy(target, dealt, "siphon")
				_repair_flight(dealt * 0.55)
		"prism_focus":
			focus_left = maxf(focus_left, 9.0 * strength)
			var kept: Array = []
			var turned := 0
			for bullet in bullets:
				if turned < 25 and bullet.p.distance_squared_to(ship_position()) < 400.0 * 400.0:
					var target: Dictionary = _nearest(bullet.p)
					if not target.is_empty():
						shots.append({"p":bullet.p, "v":Vector2.UP * 700.0, "damage":35.0 * strength, "weapon":"barrage", "fusion":id, "target":int(target.id)})
						turned += 1
						continue
				kept.append(bullet)
			bullets = kept
			prevented += turned * 2.0
			_reversal(turned)
		"reflective_wall":
			barrier_left = maxf(barrier_left, 10.0 * strength)
			# Same small-shot family the Barrier itself blocks, including the
			# World 3-4 heat, gravity and void rounds.
			var defended := 0.0
			for b in bullets:
				if _is_small_shot(str(b.kind)):
					defended += float(b.get("damage",0))
			_return_fire(defended)
			var absorbed := bullets.filter(func(b): return _is_small_shot(str(b.kind))).size()
			bullets = bullets.filter(func(b): return not _is_small_shot(str(b.kind)))
			_shield_flight(absorbed * 3.5 * strength)
			prevented += absorbed * 2.0
			for n in range(mini(12, absorbed)):
				var target: Dictionary = _nearest(ship_position())
				if not target.is_empty():
					shots.append({"p":ship_position(), "v":Vector2.UP * 720.0, "damage":28.0 * strength, "weapon":"barrage", "fusion":id, "target":int(target.id)})
		"ghost_signal":
			jammer_left = maxf(jammer_left, 10.0 * strength)
			decoy_left = maxf(decoy_left, 10.0 * strength)
			beams_cancelled += charges.size()
			charges.clear()
			var stopped := bullets.filter(func(b): return b.kind == "ordnance").size()
			bullets = bullets.filter(func(b): return b.kind != "ordnance")
			prevented += stopped * 12.0
		"storm_carrier":
			_launch_escorts(4, 8.0 * strength, 30.0 * strength)
			_deploy_ion_mines(3, 260.0 * strength, 190.0)
		"reactor_surge":
			for slot in active_slots:
				if str(slot) != id:
					cooldowns[str(slot)] = maxf(0.0, float(cooldowns.get(str(slot), 0.0)) * 0.25 - 2.0)
			var detonated := bullets.filter(func(b): return b.kind == "chaff").size()
			bullets = bullets.filter(func(b): return b.kind != "chaff")
			for enemy in enemies:
				_damage_enemy(enemy, minf(320.0, 70.0 + detonated * 7.0) * strength, "overload")
	effects.append(visual)


# One compact line on a card, not a long synergy explanation. Relevance
# only counts an upgrade if the next actual +1/+2 pick advances a recipe.
func _recipe_rank(id: String, picked: String, old_gain: int = 2) -> int:
	var current: int = int(upgrades.get(id, 0))
	if id != picked:
		return current
	if expedition_active():
		for card in content.cards:
			if str(card.id) == id:
				return current + rank_gain(card, current)
	return current + old_gain

func _engine_recipe_progress(spec: Dictionary, picked: String = "") -> int:
	if str(spec.id) == "hijacker" and not campaign_choreography_active():
		return 0
	var primary: String = str(spec.primary)
	var secondary: String = str(spec.secondary)
	var primary_rank: int = _recipe_rank(primary, picked)
	var secondary_rank: int = _recipe_rank(secondary, picked)
	var third_rank: int = 0
	if spec.has("third_any"):
		for weapon in spec.third_any:
			third_rank = maxi(third_rank, _recipe_rank(str(weapon), picked))
	else:
		var third: String = str(spec.third)
		third_rank = _recipe_rank(third, picked, 1 if third == "wing_drones" else 2)
	return (1 if primary_rank >= 5 else 0) + (1 if secondary_rank >= 2 else 0) + (1 if third_rank >= 2 else 0)

func engine_hint_for_pick(id: String) -> String:
	if not _new_build_decisions():
		return ""
	var best_progress := -1
	var best_hint := ""
	for spec in content.get("build_engines", []):
		if engine_tier(str(spec.id)) >= 2:
			continue
		var primary: String = str(spec.primary)
		var secondary: String = str(spec.secondary)
		if int(upgrades.get(primary, 0)) < 2 and int(upgrades.get(secondary, 0)) < 2:
			continue
		var before: int = _engine_recipe_progress(spec)
		var after: int = _engine_recipe_progress(spec, id)
		# A genuinely completed engine outranks a 2/3 partial recipe.
		# Ties keep the authored recipe order; no extra card text or RNG.
		if after > before and after > best_progress:
			best_progress = after
			best_hint = ("Completes " if after == 3 else "") + str(spec.name) + (" · %d/3" % after if after < 3 else "")
	return best_hint

func _engine_relevance_score(id: String) -> int:
	if not _new_build_decisions():
		return 0
	var best := 0
	for spec in content.get("build_engines", []):
		if engine_tier(str(spec.id)) >= 3:
			continue
		var primary: String = str(spec.primary)
		var secondary: String = str(spec.secondary)
		if str(spec.id) == "hijacker" and not campaign_choreography_active():
			continue
		var focus: int = int(upgrades.get(primary, 0)) + int(upgrades.get(secondary, 0))
		if focus < 2:
			continue
		var third: bool = str(spec.get("third", "")) == id or (spec.has("third_any") and id in spec.third_any)
		if id != primary and id != secondary and not third:
			continue
		var before: int = _engine_recipe_progress(spec)
		var after: int = _engine_recipe_progress(spec, id)
		if after > before:
			best = maxi(best, 3 + before * 2 + (3 if after == 3 else 0))
		elif int(upgrades.get(id, 0)) > 0:
			best = maxi(best, 1 + mini(4, focus / 3))
	return best

func _inject_build_aware_offer(pool: Array) -> void:
	# Two of every three regular mid/late flight offers, but only when the
	# genuine eligible pool has a relevant card. Keep the other choices random.
	if expedition_active() or not _new_build_decisions() or level % 3 == 0 or cards.size() < 2:
		return
	if cards.any(func(c): return _engine_relevance_score(str(c.id)) > 0):
		return
	var candidates: Array = []
	for card in pool:
		if cards.any(func(c): return str(c.id) == str(card.id)):
			continue
		var weight: int = _engine_relevance_score(str(card.id))
		for n in range(weight):
			candidates.append(card)
	if candidates.is_empty():
		return
	# Do not replace recovery, rare mutations, or a unique 4th Hangar slot.
	var slot: int = 1 if str(cards[1].tag) not in ["RECOVERY", "MUTATION"] else 0
	if str(cards[slot].tag) in ["RECOVERY", "MUTATION"]:
		return
	cards[slot] = candidates[_draft_rand(0, candidates.size() - 1)].duplicate(true)

# Every two out of three later-world hands retain at least one genuinely
# eligible build-progress card when available. Never overwrite recovery
# or a rare mutation, and preserve one independent random choice.
func _expedition_relevance(id: String) -> int:
	var score := _engine_relevance_score(id)
	if not fusion_swap_targets(id).is_empty():
		score = maxi(score, 14)
	if id in Catalog.ABILITIES:
		for spec in content.fusions:
			if id not in spec.parts or str(spec.id) in fusion_declined or str(spec.id) in active_slots:
				continue
			for part in spec.parts:
				if part != id and part in active_slots and int(upgrades.get(part, 0)) >= 3 and int(upgrades.get(id, 0)) < 5:
					score = maxi(score, 12 + int(upgrades.get(part, 0)))
		if not synergy_hint(id).is_empty():
			score = maxi(score, 4)
	if not passive_hint(id).is_empty():
		score = maxi(score, 3)
	return score

func _inject_expedition_build_offer(pool: Array) -> void:
	if not expedition_active() or not _new_build_decisions() or level % 3 == 0 or cards.size() < 2:
		return
	var candidates: Array = []
	var best := 0
	for card in pool:
		var id: String = str(card.id)
		if cards.any(func(c): return str(c.id) == id):
			continue
		var score := _expedition_relevance(id)
		if score <= 0:
			continue
		if score > best:
			best = score
			candidates.clear()
		if score == best:
			candidates.append(card)
	if candidates.is_empty() or cards.any(func(c): return _expedition_relevance(str(c.id)) >= best):
		return
	for index in range(1, cards.size()):
		if str(cards[index].tag) not in ["RECOVERY", "MUTATION"]:
			cards[index] = candidates[_draft_rand(0, candidates.size()-1)].duplicate(true)
			return

# The one bonus Corridor hand prioritizes real recipe progress. Rank and
# slot limits, banishes, owned mutations and duplicate checks still apply.
func _curate_smuggler_hand(pool: Array) -> void:
	var available: Array = pool.duplicate(true)
	for card in cards:
		if not available.any(func(c): return str(c.id) == str(card.id)):
			available.append(card.duplicate(true))
	var curated: Array = []
	# Preserve emergency repairs and any legitimately drawn rare mutation.
	for card in cards:
		if str(card.tag) in ["RECOVERY", "MUTATION"]:
			curated.append(card)
	var remaining: Array = available.filter(func(c): return not curated.any(func(kept): return str(kept.id) == str(c.id)))
	while curated.size() < 3 + int(meta.extra_card) and not remaining.is_empty():
		var best := -1
		var ties: Array = []
		for card in remaining:
			var id: String = str(card.id)
			var score: int = _expedition_relevance(id) * 10
			if str(card.tag) == "WEAPON" and int(upgrades.get(id,0)) > 0:
				score += 15 + mini(10,int(upgrades[id]))
				if int(upgrades[id]) < 5 and int(upgrades[id]) + rank_gain(card,int(upgrades[id])) >= 5:
					score += 50
			elif str(card.tag) == "ABILITY" and int(upgrades.get(id,0)) > 0:
				score += 10 + mini(10,int(upgrades[id]))
			if score > best:
				best = score
				ties.clear()
			if score == best:
				ties.append(card)
		var chosen: Dictionary = ties[_draft_rand(0,ties.size()-1)]
		curated.append(chosen)
		remaining.erase(chosen)
	if not curated.is_empty():
		cards = curated

func _draft_rand(low: int, high: int) -> int:
	if daily_day.is_empty():
		return rng.randi_range(low, high)
	draft_rng_ready = true
	return draft_rng.randi_range(low, high)

func _offer_cards(consume_level: bool = true) -> void:
	var pool: Array = []
	var mutation_pool: Array = []
	for card in content.cards:
		if stage < int(card.get("min_stage", 1)):
			continue
		if card.tag == "MUTATION":
			# A Daily seed must not gain new draft options partway through its
			# UTC day when the app updates. Keep the original 3-card pool.
			if not daily_day.is_empty() and str(card.id) not in DAILY_ORIGINAL_MUTATIONS:
				continue
			var spec: Dictionary = Catalog.mutation(str(card.id))
			if mutations.is_empty() and artifact_id != "drone_armada" and int(upgrades.get(str(spec.requires), 0)) > 0 and int(upgrades.get(str(card.id), 0)) == 0 and card.id not in banished:
				mutation_pool.append(card.duplicate(true))
			continue
		if artifact_id == "drone_armada" and card.tag in ["WEAPON", "MUTATION"]:
			continue
		if not daily_day.is_empty() and str(card.id) in DAILY_EXCLUDED_CARDS:
			continue
		if not fused_into(str(card.id)).is_empty():
			continue
		if not fusion_spec(str(card.id)).is_empty() and str(card.id) not in active_slots:
			continue
		if upgrades[card.id] < int(card.max) and card.id not in banished:
			if card.tag == "ABILITY" and upgrades[card.id] == 0 and not _can_learn_active(str(card.id)):
				continue
			pool.append(card.duplicate(true))
	var catch_up_hand := catch_up_levels > 0
	if consume_level and catch_up_levels > 0:
		catch_up_levels -= 1
		level += 1
	cards.clear()
	# Draw once, checkpoint the exact hand. RNG state is part of the save.
	while cards.size() < 3 + int(meta.extra_card) and not pool.is_empty():
		var index := _draft_rand(0, pool.size() - 1)
		cards.append(pool.pop_at(index))
	# At every even early level, show a discoverable synergy partner alongside
	# independent upgrades. No automatic installation or extra active slot.
	if level % 2 == 0 and not _new_build_decisions():
		var has_new := cards.any(func(c): return c.tag == "ABILITY" and upgrades[c.id] == 0)
		var learnable := pool.filter(func(c): return c.tag == "ABILITY" and upgrades[c.id] == 0)
		if not has_new and not learnable.is_empty():
			cards[-1] = learnable[_draft_rand(0, learnable.size() - 1)]
		var has_partner := cards.any(func(c): return c.tag == "ABILITY" and upgrades[c.id] == 0 and (not fusion_hint(str(c.id)).is_empty() or not synergy_hint(str(c.id)).is_empty()))
		var partners := learnable.filter(func(c): return not fusion_hint(str(c.id)).is_empty() or not synergy_hint(str(c.id)).is_empty())
		if not has_partner and not partners.is_empty():
			var options: Array = partners.filter(func(p): return not cards.any(func(c): return c.id == p.id))
			if not options.is_empty():
				cards[0] = options[_draft_rand(0, options.size() - 1)]
	# Once an active is invested to rank 3, occasionally surface its
	# still-missing fusion partner as a *choice*, not a free installation.
	# Preserve the free-slot, banish, and max-rank rules from the actual pool.
	if level >= 4 and level % 3 == 0 and active_slots.size() < Catalog.ACTIVE_SLOTS and not cards.is_empty():
		var missing_partners: Array = []
		for fusion in content.fusions:
			var first: String = str(fusion.parts[0])
			var second: String = str(fusion.parts[1])
			var candidate := ""
			if first in active_slots and int(upgrades[first]) >= 3 and second not in active_slots:
				candidate = second
			elif second in active_slots and int(upgrades[second]) >= 3 and first not in active_slots:
				candidate = first
			if not candidate.is_empty():
				for option in pool:
					if str(option.id) == candidate and not cards.any(func(c): return str(c.id) == candidate):
						missing_partners.append(option)
		if not missing_partners.is_empty():
			cards[cards.size() - 1] = missing_partners[_draft_rand(0, missing_partners.size() - 1)]
	_inject_build_aware_offer(pool)
	# Rare, opt-in transformation: at a four-level milestone in later
	# worlds, one normal card may be replaced by a matching weapon mutation.
	# Never inject a weapon the player does not own.
	if stage >= 2 and level % 4 == 0 and mutations.is_empty() and not cards.is_empty() and _draft_rand(0, 2) == 0:
		var candidates: Array = mutation_pool
		if not candidates.is_empty():
			cards[cards.size() - 1] = candidates[_draft_rand(0, candidates.size() - 1)]
	if hull < max_hull * 0.40 and not cards.is_empty():
		var has_defense := false
		for card in cards:
			has_defense = has_defense or card.id in ["armor", "regen", "hull", "aegis"]
		if not has_defense:
			cards[0] = {"id": "repair", "name": "Emergency repair", "tag": "RECOVERY", "description": "Restore 30 hull immediately.", "max": 99}
	if cards.is_empty():
		cards.append({"id": "repair", "name": "Field repair", "tag": "RECOVERY", "description": "Restore 30 hull.", "max": 99})
		cards.append({"id": "core_cache", "name": "Salvage Cores", "tag": "RECOVERY", "description": "Bank %d Cores for the end of this flight." % MAXED_DRAFT_CORES, "max": 99})
	_inject_expedition_build_offer(pool)
	if expedition_active() and (smuggler_draft_pending or smuggler_draft_open):
		_curate_smuggler_hand(pool)
		smuggler_draft_pending = false
		smuggler_draft_open = true
	if consume_level:
		pending_levels -= 1
		if not tech.is_empty() and not catch_up_hand and not cards.any(func(c): return c.tag == "RECOVERY"): Tech.offer(self)
	for card in cards:
		if str(card.tag) != "RECOVERY":
			codex_seen["card:" + str(card.id)] = true


func reroll_cards() -> bool:
	if cards.is_empty() or rerolls_left <= 0:
		return false
	# Spend the renewable stage allowance before the one-off pilot bonus.
	if rerolls_left <= pilot_rerolls_left:
		pilot_rerolls_left = maxi(0, pilot_rerolls_left - 1)
	rerolls_left -= 1
	_offer_cards(false)
	if int(meta.reroll_focus) > 0: _focus_reroll()
	return true

func banish_card(index: int) -> bool:
	if index < 0 or index >= cards.size() or banishes_left <= 0 or str(cards[index].id) in ["repair", "core_cache"]:
		return false
	banishes_left -= 1
	banished.append(cards[index].id)
	_offer_cards(false)
	return true

func skip_cards() -> bool:
	if cards.is_empty() or skips_left <= 0:
		return false
	skips_left -= 1
	hull = minf(max_hull, hull + 12 + meta.skip_patch * 6)
	smuggler_draft_open = false
	if not tech.is_empty(): tech.offer = ""
	cards.clear()
	return true

func choose_card(index: int) -> bool:
	if not pending_build_choices.is_empty() and str(pending_build_choices[0].kind) == "swap":
		return false
	if index >= 0 and index < cards.size():
		var card: Dictionary = cards[index]
		var id: String = str(card.id)
		if card.tag == "ABILITY" and active_slots.size() == Catalog.ACTIVE_SLOTS and int(upgrades.get(id, 0)) == 0 and not fusion_swap_targets(id).is_empty():
			pending_build_choices.append({"kind":"swap","id":id})
			return true
	var chosen := _choose_card(index)
	if chosen:
		note_codex()
	return chosen

func _choose_card(index: int) -> bool:
	if index < 0 or index >= cards.size():
		return false
	var id: String = cards[index].id
	var engine_before: Dictionary = {}
	for spec in content.get("build_engines", []):
		engine_before[str(spec.id)] = engine_tier(str(spec.id))
	if not fused_into(id).is_empty():
		return false
	if id == "repair":
		hull = minf(max_hull, hull + 30)
	elif id == "core_cache":
		choice_cores += MAXED_DRAFT_CORES
	elif not Catalog.mutation(id).is_empty():
		if not _install_mutation(id):
			return false
	else:
		var card: Dictionary = cards[index]
		if card.tag == "ABILITY" and int(upgrades[id]) == 0:
			if not _can_learn_active(id):
				return false
			active_slots.append(id)
		var before: int = int(upgrades[id])
		upgrades[id] = before + rank_gain(card, before)
		var gained := int(upgrades[id]) - before
		if id == "hull":
			max_hull += 18 * gained
			hull = minf(max_hull, hull + 18 * gained)
		if id == "shield":
			max_shield += 10 * gained
			shield = minf(max_shield, shield + 10 * gained)
		if id in ["hull", "shield"]:
			for milestone in [5, 10]:
				var marker: String = id + str(milestone)
				if before < milestone and rank_at(id, milestone) and marker not in capacity_milestones:
					capacity_milestones.append(marker)
					var bonus: float = (25.0 if milestone == 5 else 50.0) if id == "hull" else (18.0 if milestone == 5 else 35.0)
					if id == "hull":
						max_hull += bonus
						hull = minf(max_hull, hull + bonus)
					else:
						max_shield += bonus
						shield = minf(max_shield, shield + bonus)
		if card.tag == "ABILITY":
			_try_fuse()
		if card.tag == "WEAPON":
			_queue_weapon_evolutions()
	_log("Installed " + cards[index].name)
	if intro_run:
		intro_picks.append(id)
		intro_pick_at = time
	for spec in content.get("build_engines", []):
		var engine_id: String = str(spec.id)
		if int(engine_before.get(engine_id, 0)) < 2 and engine_tier(engine_id) >= 2:
			_engine_cue(engine_id, true, ship_position())
			_log(str(spec.name).to_upper() + " ONLINE")
	smuggler_draft_open = false
	if not tech.is_empty(): tech.offer = ""
	cards.clear()
	return true

func _log(message: String) -> void:
	events.append({"time": time, "message": message})
	if events.size() > 120:
		events.pop_front()

func earned_income() -> bool:
	return income_version >= 1 and expedition_active() and challenge.is_empty() and not intro_run

func salvage_core_cap() -> int:
	# Every activation can earn again. Limit the raw bonus before difficulty,
	# economy ranks and Charter multiply it, including in Endless.
	if earned_income():
		var rank := maxi(int(upgrades.salvage),int(upgrades.scrap_converter))
		return 2 + int(rank / 3) + int(synergy_active("salvager"))
	return 20 + 4 * int(upgrades.salvage)

func payout() -> int:
	if not challenge.is_empty(): return 0
	if secret_entered:
		return secret_payout
	# A flat amount per run and per world cleared carries more of the reward
	# than kills, so early losing runs still move the Hangar forward and a
	# win is worth about six early losses rather than twenty.
	# Worlds skipped at launch pay nothing; each world played pays what it
	# would in a full run (later worlds are worth more).
	var skipped: int = mini(start_world - 1, stage_clears)
	var played: int = stage_clears - skipped
	var world_pay: int = 20 * played + 5 * (stage_clears * stage_clears - skipped * skipped) + meta.bounty * 5 * played
	var stipend: int = 30 + meta.stipend * 2
	# Only a new Normal opening defeat is prorated. A clear, a late start,
	# banked choices, kill income and the existing advanced recovery survive.
	if earned_income() and difficulty == "normal" and start_world == 1 and ended and played == 0 and time < 90.0:
		stipend = floori(stipend * time / 90.0)
	var base: int = int((stipend + int(kills / 30) + world_pay + bonus_cores) * (1.0 + meta.cores * 0.08) * float(Catalog.REWARD_MULTIPLIERS[difficulty]))
	var advanced_recovery: bool = expedition_active() and difficulty != "normal" and played == 0
	if advanced_recovery:
		base = Expedition.early_advanced_base(kills, int(meta.stipend), bonus_cores, int(meta.cores), float(Catalog.REWARD_MULTIPLIERS[difficulty]))
	if pilot_id == "scavenger" and (not advanced_recovery or base > 0):
		base += maxi(1, int(round(base * 0.15)))
	if synergy_active("salvager"):
		base = int(round(base * 1.25))
	if _has_prototype("salvage_charter"):
		base = int(round(base * 1.75))
	if endless_enabled:
		var bonus_worlds := maxi(0, stage_clears - int(content.stage_count))
		base += 75 * bonus_worlds * (bonus_worlds + 1) / 2
	# Keep explicitly banked draft/Prototype Cores fixed, and preserve Daily.
	if daily_day.is_empty():
		base = int(round(base * REGULAR_CORE_MULTIPLIER))
	return base + choice_cores

func snapshot() -> Dictionary:
	var state: Dictionary = {"version": SAVE_VERSION, "rng": rng.state, "draft_rng": draft_rng.state}
	if intro_run:
		for key in ["intro_run", "intro_scripted", "intro_ejected", "intro_reward_eligible", "intro_wave", "intro_picks", "intro_pick_at", "intro_speed", "intro_lesson_seen", "intro_aegis_prompt", "intro_boss_intro_pending", "intro_beam_blocked", "intro_blocked_at"]:
			state[key] = get(key)
		if intro_campaign_waves:
			state["intro_campaign_waves"] = true
			state["intro_clear_at"] = intro_clear_at
	for key in ["archive_challenge_version", "signal_count", "signal_status", "signal_until", "secret_entered", "secret_intro_pending", "secret_payout", "archive_next_attack", "archive_attack_until", "archive_exposed_until", "archive_phase", "archive_phase_released", "archive_attack", "archive_attack_x"]:
		state[key] = get(key)
	for key in ["capacity_milestones", "prototypes", "prototype_offers", "intermission_step", "route_choice", "stage_power", "stage_risk", "stage_defense", "stage_fire_rate", "bounty_earned", "safeguard_used", "shieldstorm_pulse_used", "boss_spawn_time", "late_boss_phase", "seed_value", "ship_id", "pilot_id", "artifact_id", "mutations", "mutation_feedback_next_tick", "lance_refund_ready", "merchant_enabled", "merchant_state", "merchant_offers", "merchant_selected", "merchant_next_at", "merchant_seen_stages", "merchant_visits", "merchant_trade_count", "merchant_pact_power", "merchant_trade_log", "sentry_left", "sentry_timer", "engineer_service_used", "ace_chain", "ace_chain_left", "hunter_target_id", "hunter_mark_left", "hunter_mark_cooldown", "tactician_counter_used", "pilot_procs", "engine_execution_target", "engine_execution_hits", "engine_execution_ready_tick", "engine_siege_target", "engine_siege_stacks", "engine_siege_expires", "engine_storm_marks", "engine_storm_ready_tick", "engine_prism_target", "engine_prism_hits", "engine_prism_ready_tick", "engine_fortress_charge", "engine_salvage_charge", "engine_salvage_ready_tick", "engine_procs", "hijacked_ships", "hijack_ready_at", "hijack_lost", "hijack_blocked", "rival_record", "rival_stage", "rival_spawn_at", "rival_spawned", "rival_intro_pending", "rival_retire_pending", "rival_outcome", "last_killing_source", "movement_version", "difficulty", "daily_day", "daily_attempt", "stage", "start_world", "catch_up_levels", "draft_rng_ready", "endless_enabled", "campaign_choreography_version", "encounter_index", "encounter_queue", "next_encounter_at", "next_pressure_wave_at", "spawn_rhythm_slot", "pressure_waves", "opening_scout_wave", "boss_attack_pattern", "cooldown_totals", "stage_start", "stage_clears", "stage_transition_queued", "active_slots", "build_choices_active", "weapon_evolutions", "pending_build_choices", "fusion_declined", "evolution_lifeline_tick", "evolution_cue_next_tick", "next_hazard", "tick", "time", "hull", "max_hull", "shield", "max_shield", "shield_offline", "aegis_left", "cooldowns", "upgrades", "enemies", "bullets", "shots", "effects", "charges", "events", "damage_taken", "damage_dealt", "xp", "level", "kills", "cards", "pending_levels", "ended", "won", "next_spawn", "wave_drift", "hive_timer", "codex_seen", "pulse_timer", "seeker_timer", "heavy_ready_at", "boss_spawned", "next_id", "ability_uses", "prevented", "beams_fired", "beams_cancelled", "last_heavy_hit_tick", "meta"]:
		state[key] = get(key)
	for key in ["expedition_rules", "destination_rules_version", "smuggler_draft_pending", "smuggler_draft_open", "destination_choice", "route_offers", "mutation_offers", "mutation_lab_seen", "stage_casts", "escort_left", "escort_timer", "escort_count", "escort_damage", "ion_mines", "guard_left", "guard_timer", "guard_count", "aftercast_left", "overdrive_left", "chrono_left", "emp_left", "barrier_left", "focus_left", "decoy_left", "jammer_left", "salvage_left", "corrosion_left", "heat_left", "gravity_left", "last_boss_position", "bonus_cores", "choice_cores", "mend_left", "mend_rate", "emergency_used", "second_wind_used", "salvage_window_cores", "arc_timer", "lance_timer", "rerolls_left", "pilot_rerolls_left", "banishes_left", "skips_left", "banished"]:
		state[key] = get(key)
	if not challenge.is_empty(): state.challenge = challenge.duplicate(true)
	if mastery_events > 0: state.mastery_events = mastery_events
	if auto_rank: state.auto_rank = true
	if income_version > 0: state.income_version = income_version
	if campaign_choreography_version >= 4 and not signature.is_empty():
		state.signature = signature
	# Pre-choreography flights are intentionally version 0. Keep their exact
	# checkpoint representation, including the frozen Archive qualification
	# gates, rather than serializing unsupported feature defaults into them.
	# Runtime engine counters still contain all current IDs for safe access.
	if campaign_choreography_version == 0:
		for key in ["campaign_choreography_version", "hijacked_ships", "hijack_ready_at", "hijack_lost", "hijack_blocked"]:
			state.erase(key)
		var old_procs: Dictionary = engine_procs.duplicate(true)
		old_procs.erase("hijacker")
		state["engine_procs"] = old_procs
	if not tech.is_empty(): state.tech = tech
	return state.duplicate(true)

func restore(state: Dictionary) -> bool:
	if state.get("version", -1) != SAVE_VERSION:
		return false
	for key in state:
		if key not in ["version", "rng"]:
			# The checkpoint is reusable data, not live simulation state. Never
			# borrow its arrays/dictionaries: mutating a restored boss, bullet,
			# reward or merchant could otherwise mutate the original checkpoint.
			if key == "draft_rng":
				continue
			if key in ["upgrades", "cooldowns", "meta", "damage_dealt", "pilot_procs", "engine_procs"]:
				var merged: Dictionary = get(key).duplicate(true)
				merged.merge(state[key].duplicate(true), true)
				set(key, merged)
			elif state[key] is Array or state[key] is Dictionary:
				set(key, state[key].duplicate(true))
			else:
				set(key, state[key])
	if not state.has("tech"): tech.clear()
	if not state.has("challenge"): challenge.clear()
	if not state.has("mastery_events"): mastery_events = 0
	if not state.has("auto_rank"): auto_rank = false
	if not state.has("income_version"): income_version = 0
	if not state.has("signature"):
		signature.clear()
	if not state.has("campaign_choreography_version"):
		campaign_choreography_version = 0
	if not state.has("hijacked_ships"):
		hijacked_ships.clear()
		hijack_ready_at = 0.0
		hijack_lost = 0
		hijack_blocked = 0
	if not state.has("intro_campaign_waves"):
		intro_campaign_waves = false
		intro_clear_at = -1.0
	if not state.has("archive_challenge_version"):
		archive_challenge_version = 0
	if not state.has("destination_rules_version"):
		destination_rules_version = 0
	if not state.has("smuggler_draft_pending"):
		smuggler_draft_pending = false
		smuggler_draft_open = false
	if not state.has("expedition_rules"):
		expedition_rules = false
	# Pre-overhaul suspended flights retain their original automatic fusion
	# behavior, and no fresh evolution decision is injected mid-run.
	if not state.has("build_choices_active"):
		build_choices_active = false
	# Preserve an older save's remaining uses; start stage refills at its next warp.
	if not state.has("pilot_rerolls_left"):
		pilot_rerolls_left = mini(rerolls_left, 1) if pilot_id == "tactician" else 0
	# Older saves ran every schedule on real time.
	if not state.has("wave_drift"):
		wave_drift = 0.0
	movement_version = int(state.get("movement_version", 1))
	if not state.has("active_slots"):
		active_slots.clear()
		for id in Catalog.ABILITIES:
			if int(upgrades.get(id, 0)) > 0 and active_slots.size() < Catalog.ACTIVE_SLOTS:
				active_slots.append(id)
	if difficulty not in Catalog.DIFFICULTIES:
		difficulty = "normal"
	# Older saved flights had rank 5 upgrades but no one-time capacity rewards.
	if not state.has("capacity_milestones"):
		capacity_milestones = []
		for track in ["hull", "shield"]:
			for milestone in [5, 10]:
				if rank_at(track, milestone):
					var bonus: float = (25.0 if milestone == 5 else 50.0) if track == "hull" else (18.0 if milestone == 5 else 35.0)
					capacity_milestones.append(track + str(milestone))
					if track == "hull":
						max_hull += bonus
						hull = minf(max_hull, hull + bonus)
					else:
						max_shield += bonus
						shield = minf(max_shield, shield + bonus)
	endless_stage_spec.clear()
	_build_course()
	rng.state = state.rng
	if state.has("draft_rng"):
		draft_rng.state = int(state.draft_rng)
	# Old drafts may contain consumed components, or a new partner that used to
	# bypass a full bar when fusions happened at rank 1. Rebuild those once.
	if cards.any(func(card): return not fused_into(str(card.id)).is_empty() or (card.tag == "ABILITY" and int(upgrades[card.id]) == 0 and not _can_learn_active(str(card.id)))):
		_offer_cards(false)
	return true
