extends SceneTree
const Sim = preload("res://scripts/simulation.gd")
const Catalog = preload("res://scripts/catalog.gd")
var failures := 0

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)

func fresh(id: String) -> RefCounted:
	var s := Sim.new(119,{},id)
	s._add_enemy("drone",Vector2(270,310))
	s.enemies[0].hp = 5000.0
	s.enemies[0].max_hp = 5000.0
	return s

func cast(s: RefCounted, ability: String) -> void:
	s.active_slots = [ability]
	s.upgrades[ability] = 5
	check(s.activate(ability), "Activate " + ability)

func cue(s: RefCounted) -> bool:
	return s.effects.any(func(e): return e.kind == "signature" and e.hull == s.ship_id)

func _initialize() -> void:
	for spec in Catalog.SHIPS:
		var id: String = spec.id
		var s := fresh(id)
		cast(s,"aegis")
		s._hit(10,"heavy","boss")
		check(s.signature.get("armed",false) == (id == "vanguard"), "Aegis charge " + id)
		var restored := Sim.new()
		check(restored.restore(s.snapshot()) and restored.snapshot() == s.snapshot(), "Signature checkpoint " + id)
		if id == "vanguard":
			check(restored._volley_boost() > 1.5 and restored._volley_boost() == 1.0 and cue(restored),"Single charged volley")
			restored.tick = 50
			restored._hit(10,"heavy","boss")
			check(restored._volley_boost() == 1.0,"Expired Aegis")
			check(restored.mastery_events == 1,"Single mastery event · "+id)
		s = fresh(id)
		cast(s,"overdrive")
		for i in range(5):
			check(s._volley_boost() == 1.0,"Burst needs six volleys")
		check((s._volley_boost() > 1.0 and cue(s)) == (id == "kestrel") and s._volley_boost() == 1.0,"Kestrel burst reset")
		check(s.mastery_events == int(id == "kestrel"),"Single mastery event · "+id)
		s = fresh(id)
		s.bullets = [{"p":s.ship_position(),"v":Vector2.DOWN,"damage":160.0,"kind":"chaff"}]
		cast(s,"deflector")
		check((s.shots.size() == 1 and s.shots[0].damage == 70.0 and cue(s)) == (id == "bulwark"),"Return fire cap")
		check(s.mastery_events == int(id == "bulwark"),"Single mastery event · "+id)
		s = fresh(id)
		s._add_enemy("drone",Vector2(270,410))
		s.bullets = [{"p":s.ship_position(),"v":Vector2.DOWN,"damage":5.0,"kind":"chaff"}]
		cast(s,"prism")
		check((s.damage_dealt.get("reversal",0) > 0 and s.enemies[1].hp < s.enemies[1].max_hp and cue(s)) == (id == "lancer"),"Reversal pierces")
		check(s.mastery_events == int(id == "lancer"),"Single mastery event · "+id)
		s = fresh(id)
		s.upgrades.mend = 1
		s.upgrades.guard_drones = 1
		s.bullets = [{"p":s.ship_position(),"damage":2.0,"kind":"chaff"},{"p":s.ship_position(),"damage":3.0,"kind":"chaff"}]
		s._hive_screen(s.hive_count())
		s._hive_screen(s.hive_count())
		check((s.bullets.size() == 1 and s.signature.screen == 120 and cue(s)) == (id == "haven"),"Coordinated intercept")
		check(s.mastery_events == int(id == "haven"),"Single mastery event · "+id)
		s = fresh(id)
		s.upgrades.pulse = 0
		s.upgrades.seeker = 10
		s.upgrades.arc = 0
		s.upgrades.lance = 0
		for x in [80,200,380,460]:
			s._add_enemy("drone",Vector2(x,250))
		s.charges = [{"source":s.enemies[2].id,"remaining":1.0,"x":270.0}]
		s.bullets = [{"kind":"ordnance","hp":9,"p":Vector2(190,420)}]
		s._update_weapons()
		check(s.shots.size() == (4 if id == "wraith" else 3),"Extra tube only on Wraith")
		if id == "wraith":
			var locks := {}
			for shot in s.shots:
				locks[shot.target] = true
			check(cue(s) and locks.size() == 4 and s.shots[0].target == s.enemies[2].id and s.shots[1].target < -2,"Emitter then ordnance then fresh targets")
			check(s.mastery_events == 1,"Single mastery event · "+id)
			s.enemies[2].hp = 0
			s._update_shots()
			check(s.shots[0].target != s.charges[0].source,"Dead target released")
			locks.clear()
			for shot in s.shots:
				locks[shot.target] = true
			check(locks.size()==4 and -1 not in locks,"Reacquire fresh target after emitter death")
			s.bullets.clear()
			s._update_shots()
			locks.clear()
			for shot in s.shots:
				locks[shot.target] = true
			check(locks.size()==4 and -1 not in locks,"Reacquire fresh target after ordnance death")
			var saved := Sim.new()
			check(saved.restore(s.snapshot()) and saved.snapshot()==s.snapshot(),"Restore reassigned locks")
		for evo in ["tempest","conductor"]:
			for mutation in ["grounding_arc","arc_reactor"]:
				s = fresh(id)
				s.upgrades.arc = 10
				s.upgrades.seeker = 0
				s.upgrades.lance = 0
				s.stage = 2
				s.build_choices_active = true
				s.weapon_evolutions.arc = evo
				s._install_mutation(mutation)
				s._update_weapons()
				var returned: float = s.damage_dealt.get("return_arc",0)
				check((returned > 0 and cue(s)) == (id == "arcwing") and returned <= s.damage_dealt.arc * 0.61, "Bounded nonrecursive Arc " + id + evo + mutation)
				check(s.mastery_events == int(id == "arcwing"),"Single mastery event · "+id)
	print("SIGNATURE_FAILURES ",failures)
	quit(int(failures > 0))
