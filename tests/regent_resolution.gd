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
	quit(int(failures > 0))
