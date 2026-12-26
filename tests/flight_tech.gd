extends SceneTree
const Sim = preload("res://scripts/simulation.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Tech = Sim.Tech
var checks := 0
var failures := 0

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func flight(ids := [], seed := 4321):
	var s := Sim.new(seed)
	s.enable_expedition_rules()
	s.tech.owned = ids.duplicate()
	return s

func enemy(s, x := 230, hp := 5000.0) -> Dictionary:
	s._add_enemy("drone", Vector2(x,340))
	var e: Dictionary = s.enemies.back()
	e.hp = hp
	e.max_hp = hp
	return e

func bullet(p: Vector2) -> Dictionary:
	return {"kind":"ordnance","p":p,"v":Vector2.ZERO,"source":"missile_bomber","damage":4.0,"hp":1.0}

func _initialize() -> void:
	drafts()
	casts()
	mutations()
	interceptions()
	swarms()
	weapons()
	shields()
	print("FLIGHT TECH ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func drafts() -> void:
	var s = flight()
	var old := Sim.new(4321)
	old.enable_expedition_rules()
	var legacy := old.snapshot()
	legacy.erase("tech")
	check(old.restore(legacy) and old.tech.is_empty(),"legacy save stays on original rules")
	for n in range(3):
		for run in [s,old]:
			run.pending_levels = 1
			run._offer_cards()
		check(s.cards == old.cards and s.rng.state == old.rng.state and s.draft_rng.state == old.draft_rng.state,"ordinary draws unchanged")
		if n<2:
			check(s.tech.offer == "" and s.choose_card(0) and old.choose_card(0),"opening hands")
	var id: String = s.tech.offer
	check(id in Tech.PARTS and s.repeat_rank_index()<0,"third draft adds an optional pick")
	var copy := Sim.new()
	check(copy.restore(bytes_to_var(var_to_bytes(s.snapshot()))) and copy.tech==s.tech,"offered pick survives resume")
	check(copy.choose_card(0) and not Tech.take(copy,id) and copy.tech.owned.is_empty(),"can decline without paying")
	s.rerolls_left = 1
	s.banishes_left = 1
	check(s.reroll_cards() and s.banish_card(0) and s.tech.offer == id,"fixed through reroll and banish")
	check(not Tech.take(s,"invalid") and Tech.take(s,id) and not Tech.take(s,id) and s.cards.is_empty(),"single valid selection")
	for variant in ["daily","weekly","intro","drone_armada"]:
		var v := Sim.new()
		match variant:
			"weekly": v.challenge = {"kind":"weekly"}
			"daily": v.daily_day = "2026-01-01"
			"intro": v.intro_run = true
			"drone_armada": v.artifact_id = variant
		v.enable_expedition_rules()
		check(v.tech.is_empty() and not v._install_mutation("pulse_battery"),"isolated "+variant)
	var pool := {}
	for seed in range(1024):
		var pilot = flight(["echo","blackout"],seed+10001)
		pilot.stage = 2
		pilot.upgrades.arc = 1
		pilot.upgrades.repair_bots = 1
		pilot.tech.draft = 2
		Tech.offer(pilot)
		pool[pilot.tech.offer] = true
	check(pool.size()==Tech.PARTS.size()-2 and not pool.has(""),"all unowned parts discoverable")

func casts() -> void:
	var sample := Sim.new()
	var ids: Array = sample.content.abilities.keys()
	check(sample.content.fusions.size()==12 and sample.content.fusions.all(func(f): return f.id in ids),"all fusions registered")
	check(ids.size()==35,"23 actives and 12 fusions")
	for id in ids:
		var s = flight(["echo"])
		s.active_slots = [id]
		s.upgrades[id] = 5
		s.cooldowns[id] = 0
		enemy(s)
		check(s.activate(id) and s.tech.allies.size()==1,"one Afterimage for "+id)
		check(not s.activate(id) and s.tech.allies.size()==1,"failed cast has no echo "+id)

func mutations() -> void:
	var lab = flight()
	lab.stage = 2
	lab._prepare_mutation_lab()
	var last: String = lab.mutation_offers.back()
	var costs := Vector2(lab.max_hull,lab.max_shield)
	check(lab.mutation_offers.size()==3 and lab.choose_lab_mutation(last) and lab.tech.mutation==last,"real workshop grants one new option")
	check(Vector2(lab.max_hull,lab.max_shield)==costs and not lab._install_mutation("split_seeker"),"no cost and one mutation")
	for spec in Tech.LAB:
		var s = flight()
		s.upgrades[spec.requires] = 1
		check(not s._market_offers().has(spec) and s._market_offers().size()>=4,"lab only")
		check(Catalog.mutation(spec.id)==spec and s._install_mutation(spec.id),"registered "+spec.id)
		var e := enemy(s)
		s.bullets.append(bullet(e.p))
		s.shield = 0
		s.hull -= 10
		for i in range(16): s._damage_enemy(e,1.0,spec.requires)
		Tech.update(s)
		check(s.tech.uses.get(spec.id,0)>0,"real hits proc "+spec.id)
		var copy := Sim.new()
		check(copy.restore(s.snapshot()) and copy.snapshot()==s.snapshot(),"resume "+spec.id)

func interceptions() -> void:
	var s = flight(["foundry","dynamo","capacitor_bank"])
	s._install_mutation("split_seeker")
	s.active_slots = ["flak"]
	s.upgrades.flak = 1
	for i in range(6): s.bullets.append(bullet(Vector2(300,120)))
	for x in [240,330,440]: enemy(s,x)
	check(s.activate("flak") and s.tech.ammo==2 and s.tech.queue.size()==1,"Flak feeds Foundry and excess shield")
	Tech.update(s)
	check(s.shots.size()==1 and s.shots[0].weapon=="seeker" and s.tech.uses.capacitor_bank==1,"stagger homing shots and arc")
	s.shots[0].p = s.enemies[0].p + Vector2(0,6)
	s._update_shots()
	check(s.shots.any(func(shot): return shot.get("shard",false)),"manufactured missiles split with Hydra")
	Tech.intercepted(s,10000)
	check(s.tech.ammo==36 and s.tech.payloads.size()==36 and s.tech.queue.size()<=32,"bounded volley")

func swarms() -> void:
	var s = flight(["blackout","parasite","mirror","screen","recycler","uplink"])
	for i in range(9):
		var e := enemy(s)
		if i==0: e.elite_role = "leader"
		s._damage_enemy(e,99999,"pulse")
	check(s.tech.allies.size()==2 and s.tech.uses.mirror==1 and s.tech.uses.parasite==1,"elite + Blackout recruits")
	var target := enemy(s)
	s.bullets.append(bullet(Tech.position(s,0)))
	Tech.update(s)
	check(s.bullets.is_empty() and s.tech.uses.screen==1,"ally screens once")
	for i in range(8): s._damage_enemy(target,1,"escort")
	check(s.tech.ammo==1,"Uplink launches seeker")
	for i in range(20): Tech.ally(s,"parasite",60)
	check(s.tech.allies.size()==6,"wing cap")
	s.tick += 601
	Tech.update(s)
	Tech.update(s)
	check(s.ion_mines.size()==6 and s.tech.allies.is_empty(),"lost allies deploy real mines")
	var wing = flight(["recycler"])
	wing._launch_escorts(2,0.001,1.0)
	wing._update_support()
	Tech.update(wing)
	check(wing.ion_mines.size()==2,"normal drone expiration recycles")

func weapons() -> void:
	var s = flight(["chain","assembly"])
	for x in [20,120,220,320,420]: enemy(s,x,1)
	s._damage_enemy(s.enemies[0],500,"pulse")
	Tech.update(s)
	check(s.kills==2 and s.tech.queue.size()==1,"one chain generation per tick")
	var resumed := Sim.new()
	check(resumed.restore(bytes_to_var(var_to_bytes(s.snapshot()))),"checkpoint with pending blast")
	for i in range(5):
		s.step()
		resumed.step()
	check(s.kills==5 and s.tech.uses.assembly==1 and s.tech.queue.is_empty(),"chain terminates and pays once")
	check(resumed.snapshot()==s.snapshot(),"deterministic chain after resume")
	var g = flight(["gravity_well","induction","volatile"])
	var center := enemy(g)
	var neighbor := enemy(g,400)
	g.cooldowns.aegis = 10
	for i in range(12): g._damage_enemy(center,1,"arc")
	Tech.update(g)
	check(neighbor.p.x<400 and is_equal_approx(g.cooldowns.aegis,8.8),"pull and cooldown refund")
	for i in range(4): g._damage_enemy(center,1,"seeker")
	Tech.update(g)
	check(neighbor.hp<5000 and g.tech.uses.volatile==1,"missile splash hits pulled neighbor")

func shields() -> void:
	var s = flight(["reactor","rebound","nursery","starlight","relay","capacitor_bank"])
	var base: float = s.weapon_power()
	s.tick = 6000
	check(is_equal_approx(s.weapon_power(),base*1.90),"reactor ceiling")
	s._hit(10,"chaff","drone")
	check(s.tech.reset==0,"shield absorbs without reset")
	s._hit(65,"chaff","drone")
	check(s.tech.reset==6000 and s.tech.allies.size()==2 and s.tech.queue.size()>0,"shield break and reset")
	enemy(s)
	Tech.update(s)
	check(s.tech.uses.rebound>0,"return arcs")
	s.hull = s.max_hull
	s.shield = s.max_shield-2
	for i in range(3): Tech.cast(s,0)
	check(s.tech.uses.starlight==1 and s.shield==s.max_shield,"cast repair reaches shield via Relay")
	s._repair_flight(24)
	Tech.update(s)
	check(s.tech.uses.capacitor_bank==1,"overheal passes through to arcs")
