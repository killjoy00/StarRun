extends SceneTree
const Sim = preload("res://scripts/simulation.gd")
const Events = preload("res://scripts/challenges.gd")
const Progress = preload("res://scripts/meta_progress.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func kills(s: RefCounted, n: int) -> void:
	for i in n:
		s._add_enemy("drone",Vector2(270,360))
		s._damage_enemy(s.enemies[-1],1e6,"pulse")

func _initialize() -> void:
	var sim := Sim.new(16655919)
	sim.enable_expedition_rules()
	var before := sim.snapshot().duplicate(true)
	before.erase("income_version")
	var legacy := Sim.new()
	check(legacy.restore(before) and legacy.snapshot() == before,"Unversioned checkpoint")
	for s in [sim,legacy]:
		s.ended = true
		s.choice_cores = 10
		s.time = 15.0
	check(legacy.payout() == 49 and sim.payout() == 17,"Opening loss prorates only new stipend")
	sim.time = 45.0
	check(sim.payout() == 30,"Half stipend plus fixed draft reward")
	sim.time = 90.0
	check(sim.payout() == legacy.payout(),"Full recovery at 90 seconds")
	sim.time = 15.0
	sim.stage_clears = 1
	legacy.stage_clears = 1
	check(sim.payout() == legacy.payout(),"No penalty on early clear")
	for difficulty in ["hard","insane"]:
		var a := Sim.new(108,{},"vanguard","rookie",difficulty)
		a.enable_expedition_rules()
		a.ended = true
		a.time = 15.0
		check(a.payout() == 0,"No advanced launch bonus")
		a.kills = 30
		var old := a.payout()
		a.income_version = 0
		check(a.payout() == old and old > 0,"Keep earned recovery")
	var surge := Sim.new(108)
	surge.enable_expedition_rules()
	surge.upgrades.salvage = 1
	surge.active_slots.append("salvage")
	check(surge.activate("salvage"),"Activate Surge")
	kills(surge,1)
	var restored := Sim.new()
	check(restored.restore(surge.snapshot()),"Save the window")
	kills(restored,10)
	check(restored.bonus_cores == 2 and restored.salvage_window_cores == 2,"Restore cannot refill")
	restored.cooldowns.salvage = 0
	restored.upgrades.salvage = 10
	check(restored.activate("salvage"),"Cast again")
	kills(restored,10)
	check(restored.bonus_cores == 7,"New window earns again and scales with ranks")
	restored.stage = 8
	restored.endless_enabled = true
	check(restored.salvage_core_cap() == 5,"Endless cap")
	restored.upgrades.salvage = 0
	restored.upgrades.scrap_converter = 9
	check(restored.salvage_core_cap() == 5,"Fusion cap")
	legacy.upgrades.salvage = 10
	check(legacy.salvage_core_cap() == 60,"Old save cap unchanged")
	var daily := Sim.new(108)
	daily.daily_day = "2026-12-23"
	daily.upgrades.salvage = 10
	check(not daily.enable_expedition_rules() and daily.salvage_core_cap() == 60 and daily.payout() == 30,"Daily income preserved")
	var weekly := Events.launch("weekly",1798416000)
	check(not weekly.earned_income() and weekly.payout() == 0,"Separate Weekly")
	var p := {"cores":0,"ships_owned":["vanguard"],"pilots_owned":["rookie"]}
	restored.stage_clears = 7
	restored.ended = true
	Progress.settle(p,restored)
	check(p.achievement_stats.victories == 1 and Progress.settle(p,restored).earned == 0,"Endless defeat protects Citadel credit")
	print("CAREER_GUARDS ",failures)
	quit(int(failures>0))
