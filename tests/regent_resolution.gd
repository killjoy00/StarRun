extends SceneTree
const Sim = preload("res://scripts/simulation.gd")
var failures := 0

func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		push_error(why)

func encounter(difficulty: String, at_tick: int) -> RefCounted:
	var s := Sim.new(15, {}, "vanguard", "rookie", difficulty)
	s.stage = 4
	s.max_hull = 1e7
	s.hull = s.max_hull
	s.tick = at_tick
	s.time = s.tick * Sim.DT
	s._spawn_boss()
	var core: Dictionary = s._boss_core()
	core.erase("arrive_y")
	core.p.y = 135.0
	for i in range(3):
		core.fire = 0.0
		s.heavy_ready_at = 0.0
		s._update_enemies()
		s.bullets.clear()
	return s

func resolve(s: RefCounted) -> float:
	var total: float = s.hull + s.shield
	for i in range(110):
		s.tick += 1
		s.time = s.tick * Sim.DT
		s._update_charges()
	return total - s.hull - s.shield

func _initialize() -> void:
	for difficulty in ["normal", "hard", "insane"]:
		var s := encounter(difficulty, 0)
		var projected: float = s.ship_position(s.time + 1.8).x
		print(difficulty, " projected ", projected, " lanes ", s.charges.map(func(c): return c.x))
		check(s.charges.size() == 2 and resolve(s) > 0.0, "Twin pylons missed the projected path")
		var samples := {"center":-1,"left":-1,"right":-1}
		for tick in range(0,9000,15):
			var x: float = s.ship_position(tick*Sim.DT+1.8).x
			if absf(x-270)<12: samples.center = tick
			if x<95: samples.left = tick
			if x>445: samples.right = tick
			if -1 not in samples.values(): break
		for pos in samples:
			var at: int = samples[pos]
			check(at >= 0,"Sample "+pos)
			for side in [0,1]:
				var fight := encounter(difficulty,at)
				var removed: int = fight.charges[side].source
				var parts: Array = fight.enemies.filter(func(e): return e.kind=="boss_module")
				for i in range(30):
					fight.tick += 1
					fight.time = fight.tick*Sim.DT
					fight._update_charges()
				fight._damage_enemy(parts[side],1e9,"nova")
				var saved: Dictionary = fight.snapshot()
				var resumed := Sim.new()
				check(resumed.restore(saved) and resumed.snapshot()==saved,"Resume mid-charge")
				check(resumed.charges.size()==1 and resumed.charges[0].source!=removed,"Only destroyed emitter released")
				check((resolve(resumed)>0) == (side==1),"Flank is safe, primary hits")
				check(resolve(fight)==0 or side==1,"Original lane result")
				for remaining in [1,0]:
					if remaining == 0:
						fight._damage_enemy(parts[1-side],1e9,"nova")
					var core: Dictionary = fight._boss_core()
					core.campaign_attack_index = 2
					core.fire = 0
					fight.heavy_ready_at = 0
					fight._update_enemies()
					check(fight.charges.size()==1 and fight.beam_danger(),"Retarget next cycle")
					var blocked := Sim.new()
					check(blocked.restore(fight.snapshot()),"Save one lane")
					blocked.aegis_left = 3.0
					check(resolve(blocked)==0 and blocked.prevented>0,"Actual prevention")
					check(resolve(fight)>0,"Remaining emitter or exposed core hits")
				var interrupt := encounter(difficulty,at)
				interrupt.upgrades.emp = 1
				interrupt.active_slots = ["emp"]
				check(interrupt.activate("emp") and resolve(interrupt)==0 and interrupt.beams_fired==0,"Early interrupt")
	print("REGENT_FAILURES ",failures)
	quit(int(failures > 0))
