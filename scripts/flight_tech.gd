extends RefCounted
## Flight-only equipment. The draw has its own seed, never advances the ordinary
## draft stream, and costs the same level as a card. No unlocks or permanent fees.
const PARTS := {
	"foundry":["Missile Foundry","Intercept 3 shots to build a homing Seeker.",["flak","guard_drones","barrier","nova","shieldstorm","recycler","screen"]],
	"capacitor_bank":["Overcharged Shields","Every 12 excess shield points zap up to 3 enemies.",["regen","capacitor","deflector","dynamo","relay"]],
	"chain":["Chain Reaction","Kills explode. Nearby kills can set off more blasts.",["gravity_well","recycler","volatile","arc"]],
	"parasite":["Parasite","Kills during EMP or Jammer spawn temporary allies.",["emp","jammer","stasis_lock","ghost_signal","blackout","recycler"]],
	"echo":["Afterimage","Each cast leaves a gunship that fires for 3 seconds.",["coolant","recycler","uplink"]],
	"recycler":["Recycling Plant","Expiring drones and lost escorts deploy ion mines.",["wing_drones","guard_drones","echo","parasite","nursery","storm_carrier"]],
	"assembly":["Rapid Assembly","Every 5 kills launch a drone for 5 seconds.",["recycler","uplink","screen"]],
	"gravity_well":["Singularity Rounds","Every 12 gun hits pull nearby fighters together.",["chain","arc","ion_mine","volatile"]],
	"reactor":["Unstable Reactor","Gain 3% weapon power per 3s, up to 30%. Hull damage resets it.",["aegis","barrier","shield","screen"]],
	"mirror":["Reverse Engineering","Elite leader kills copy their weapon class for 10s.",["recycler","uplink","screen"]],
	"dynamo":["Dynamo","Each interception restores 2 shield, even during recharge delay.",["capacitor_bank","guard_drones","flak","nova"]],
	"screen":["Point Defense","Each temporary ally intercepts a nearby bullet every second.",["echo","parasite","assembly","nursery","foundry"]],
	"relay":["Repair Relay","Convert excess hull repair into shield at half strength.",["mend","repair_bots","repair_matrix","capacitor_bank"]],
	"blackout":["Blackout","Every 8th kill jams hostile guns for 2 seconds.",["parasite","emp","jammer"]],
	"uplink":["Drone Uplink","Every 8 drone hits launch a homing Seeker.",["wing_drones","echo","assembly","parasite","nursery"]],
	"volatile":["Volatile Payload","Every 4th Seeker hit blasts nearby targets.",["foundry","seeker","uplink","gravity_well"]],
	"nursery":["Drone Bay","Shield breaks launch two drones for 6s. Recharges in 4s.",["screen","recycler","uplink"]],
	"rebound":["Backlash","Every 20 shield damage fires a piercing return arc.",["shield","regen","dynamo"]],
	"induction":["Induction Coil","Every 6 Arc hits cut active cooldowns by 0.6s.",["arc","echo","coolant"]],
	"starlight":["Starlight","Every third cast clears nearby bullets and repairs 5 hull.",["coolant","foundry","relay"]]
}
const LAB := [
	{"id":"pulse_battery","requires":"pulse","name":"Battery Rounds","description":"Every 8 Pulse hits restore 5 shield, including overflow."},
	{"id":"pulse_mine","requires":"pulse","name":"Mine Layer","description":"Every 16 Pulse hits drop an ion mine near the enemy."},
	{"id":"seeker_echo","requires":"seeker","name":"Drone Pods","description":"Every 9 Seeker hits launch a temporary drone."},
	{"id":"seeker_net","requires":"seeker","name":"Net Warheads","description":"Seeker hits intercept a nearby projectile once per second."},
	{"id":"arc_swarm","requires":"arc","name":"Ball Lightning","description":"Every 10 Arc hits launch a homing Seeker."},
	{"id":"arc_void","requires":"arc","name":"Vacuum Arc","description":"Every 8 Arc hits pull fighters together and damage the cluster."},
	{"id":"lance_surge","requires":"lance","name":"Relay Lance","description":"Lance hits repair 2 hull once per second. Excess repair feeds Repair Relay."},
	{"id":"lance_pod","requires":"lance","name":"Hangar Lance","description":"Every 6 Lance hits launch two temporary drones."}
]

static func fresh() -> Dictionary:
	return {"owned":[], "offer":"", "uses":{}, "meters":{}, "allies":[], "queue":[], "draft":0, "last":[], "reset":0, "mutation":""}

static func available(s) -> bool:
	return not s.tech.is_empty() and s.challenge.is_empty() and not s.intro_run and s.daily_day.is_empty() and s.artifact_id != "drone_armada"

static func offer(s) -> void:
	var t: Dictionary = s.tech
	t.offer = ""
	if not available(s) or not s.expedition_active() or s.stage > 4 or s.catch_up_levels > 0 or s.smuggler_draft_open or t.owned.size() >= 6:
		return
	t.draft += 1
	var n: int = t.draft
	if n != 3 and n != 7 and (n < 12 or (n-12) % 6 != 0):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s.seed_value)*7919 + n*104729
	var pool := []
	var related := []
	for id in PARTS:
		if id in t.owned or id in t.last:
			continue
		var fit := false
		for part in PARTS[id][2]:
			if part in t.owned or part in s.active_slots or int(s.upgrades.get(part,0)) > 0:
				fit = true
				break
		if id == "induction" and s.upgrades.arc == 0: continue
		if id == "relay" and not (s._source_active("mend") or s._source_active("siphon") or s.meta.repair or s.meta.cast_repair or s.upgrades.repair_bots or s.upgrades.get("field_medic",0) or s.ship_id == "haven" or t.mutation == "lance_surge" or "starlight" in t.owned): continue
		if id == "mirror" and s.stage == 1: continue
		if id == "parasite" and not ("blackout" in t.owned or s._source_active("jammer") or s._source_active("emp")): continue
		if id in ["screen","recycler","uplink"]:
			var temporary: bool = t.owned.any(func(x): return x in ["echo","assembly","parasite","mirror","nursery"]) or t.mutation in ["seeker_echo","lance_pod"]
			if not temporary:
				if id == "screen": continue
				if id == "recycler" and not (s._source_active("wing_drones") or s._source_active("guard_drones") or s.hijack_capacity()>0): continue
				if id == "uplink" and not (s._source_active("wing_drones") or s.hive_count()>0): continue
		if id == "volatile" and not (s.upgrades.seeker>0 or "foundry" in t.owned or "uplink" in t.owned or t.mutation=="arc_swarm"): continue
		pool.append(id)
		if fit: related.append(id)
	if not related.is_empty() and rng.randi_range(0,2) != 0:
		pool = related
	if pool.is_empty(): return
	t.offer = pool[rng.randi_range(0,pool.size()-1)]
	t.last.append(t.offer)
	if t.last.size() > 3: t.last.pop_front()
	s.codex_seen["tech:"+t.offer] = true

static func take(s, id: String) -> bool:
	if not available(s) or not s.expedition_active() or s.cards.is_empty() or not s.pending_build_choices.is_empty() or s.ended:
		return false
	var t: Dictionary = s.tech
	if not PARTS.has(id) or id != t.offer or id in t.owned or t.owned.size() >= 6: return false
	t.owned.append(id)
	t.offer = ""
	if id == "reactor": t.reset = s.tick
	s.cards.clear()
	s.note_codex()
	s._log("Installed " + PARTS[id][0])
	s.effects.append({"kind":"engine-online","engine":id,"p":s.ship_position(),"life":0.75,"max_life":0.75,"born":s.tick})
	return true

static func lab_offer(s, rng: RandomNumberGenerator) -> void:
	if not available(s): return
	var pool := LAB.filter(func(m): return s.upgrades.get(m.requires,0)>0)
	if pool.is_empty(): return
	var id: String = pool[rng.randi_range(0,pool.size()-1)].id
	if s.mutation_offers.size() == 3: s.mutation_offers.pop_back()
	s.mutation_offers.append(id)


static func impact(s, id: String) -> String:
	if id == "reactor": return "+%d%% power" % (3*mini(10,int((s.tick-int(s.tech.reset))/180)))
	var times := int(s.tech.uses.get(id,0))
	if id == "relay": return "%d shield generated" % times
	if id == "nursery": return "%d drones" % times
	return "Triggered ×%d" % times

static func count(t: Dictionary, id: String, n := 1) -> void:
	t.uses[id] = int(t.uses.get(id,0)) + n

static func charge(t: Dictionary, id: String, amount: float, cost: float) -> int:
	var total := float(t.meters.get(id,0.0)) + amount
	var times := floori(total/cost)
	t.meters[id] = total - cost*times
	return times

static func ready(s, id: String, delay: int) -> bool:
	if s.tech.meters.get(id,0) > s.tick: return false
	s.tech.meters[id] = s.tick + delay
	return true

static func enqueue(s, id: String, p: Vector2) -> void:
	if s.tech.queue.size() < 32:
		s.tech.queue.append([id,p])

static func missile(s, id: String) -> void:
	var t: Dictionary = s.tech
	if t.get("ammo",0) >= 12: return
	t.ammo = int(t.get("ammo",0))+1
	count(t,id)

static func ally(s, id: String, duration: int, role := "gunship") -> void:
	var t: Dictionary = s.tech
	if t.allies.size() >= 6: return
	t.allies.append({"duration":duration,"end":s.tick+duration,"fire":s.tick,"screen":s.tick,"role":role,"source":id})
	count(t,id)

static func position(s, i: int) -> Vector2:
	var offset := Vector2((-1 if i%2==0 else 1)*(76+16*(i/2)), -22-32*(i/2))
	var p: Vector2 = s.ship_position()+offset
	return Vector2(clampf(p.x,14,526),p.y)

static func shield_gain(s, amount: float) -> void:
	var excess := maxf(0,s.shield+amount-s.max_shield)
	s.shield = minf(s.max_shield,s.shield+amount)
	if excess > 0 and "capacitor_bank" in s.tech.owned:
		for _i in range(mini(3,charge(s.tech,"capacitor_bank",excess,12))):
			enqueue(s,"capacitor_bank",s.ship_position())

static func intercepted(s, n: int) -> void:
	if n <= 0 or s.tech.is_empty(): return
	var t: Dictionary = s.tech
	if "foundry" in t.owned:
		for _i in range(mini(12,charge(t,"foundry",n,3))): missile(s,"foundry")
	if "dynamo" in t.owned:
		shield_gain(s,2.0*n)
		count(t,"dynamo",n)

static func sweep(s, p: Vector2, radius: float, limit: int) -> void:
	var removed := 0
	for i in range(s.bullets.size()-1,-1,-1):
		var b: Dictionary = s.bullets[i]
		if float(b.get("hp",1))<=0 or b.p.distance_squared_to(p)>radius*radius: continue
		s.bullets.remove_at(i)
		s.prevented += b.damage
		s.effects.append({"kind":"guard-shot","from":p,"p":b.p,"life":0.18,"max_life":0.18,"born":s.tick})
		removed += 1
		if removed >= limit: break
	intercepted(s,removed)

static func cast(s, cleared: int) -> void:
	var t: Dictionary = s.tech
	if t.is_empty(): return
	intercepted(s,cleared)
	if "echo" in t.owned: ally(s,"echo",180)
	if "starlight" in t.owned and charge(t,"starlight",1,3)>0:
		sweep(s,s.ship_position(),180,20)
		s._repair_flight(5.0)
		count(t,"starlight")

static func retired(s, n: int) -> void:
	if not s.tech.is_empty() and "recycler" in s.tech.owned:
		for _i in range(mini(n,3)): enqueue(s,"recycler",s.ship_position())

static func killed(s, enemy: Dictionary) -> void:
	var t: Dictionary = s.tech
	if t.owned.is_empty(): return
	if str(enemy.kind).begins_with("boss"): return
	if "chain" in t.owned: enqueue(s,"chain",enemy.p)
	if "assembly" in t.owned and charge(t,"assembly",1,5)>0: ally(s,"assembly",300)
	if "parasite" in t.owned and (s.jammer_left>0 or s.emp_left>0): ally(s,"parasite",300)
	if "blackout" in t.owned and charge(t,"blackout",1,8)>0:
		s.jammer_left = maxf(s.jammer_left,2.0)
		count(t,"blackout")
	if "mirror" in t.owned and enemy.get("elite_role","")=="leader":
		ally(s,"mirror",600,str(s.HIJACK_ROLES.get(enemy.kind,"gunship")))

static func hit(s, weapon: String, p: Vector2) -> void:
	var t: Dictionary = s.tech
	if t.owned.is_empty() and t.mutation == "": return
	if weapon in ["pulse","arc","lance","seeker"] and "gravity_well" in t.owned and charge(t,"gravity_well",1,12)>0:
		enqueue(s,"gravity_well",p)
	if weapon == "escort" and "uplink" in t.owned and charge(t,"uplink",1,8)>0: missile(s,"uplink")
	if weapon == "seeker" and "volatile" in t.owned and charge(t,"volatile",1,4)>0: enqueue(s,"volatile",p)
	if weapon == "arc" and "induction" in t.owned and charge(t,"induction",1,6)>0:
		for key in s.active_slots: s.cooldowns[key] = maxf(0,s.cooldowns[key]-0.6)
		count(t,"induction")
	var id: String = t.mutation
	if id.is_empty() or not id.begins_with(weapon+"_"): return
	var before := int(t.uses.get(id,0))
	match id:
		"pulse_battery":
			if charge(t,id,1,8)==0: return
			shield_gain(s,5)
		"pulse_mine":
			if charge(t,id,1,16)==0: return
			enqueue(s,id,p)
			return
		"seeker_echo":
			if charge(t,id,1,9)==0: return
			ally(s,id,240)
		"seeker_net":
			if not ready(s,id,60): return
			enqueue(s,id,p)
			return
		"arc_swarm":
			if charge(t,id,1,10)==0: return
			missile(s,id)
		"arc_void":
			if charge(t,id,1,8)>0: enqueue(s,id,p)
			return
		"lance_surge":
			if not ready(s,id,60): return
			s._repair_flight(2)
		"lance_pod":
			if charge(t,id,1,6)==0: return
			ally(s,id,240)
			ally(s,id,240)
	if id in ["pulse_battery","lance_surge"]: count(t,id)
	if int(t.uses.get(id,0))>before: s._mutation_feedback(id,p)

# Drain one generation after collision loops. Kills may schedule the next wave,
# but triggered area damage never counts as a weapon hit or crosses a warp.
static func update(s) -> void:
	var t: Dictionary = s.tech
	if t.is_empty() or (t.owned.is_empty() and t.mutation==""): return
	if s.ended or s.stage_transition_queued: return
	var q: Array = t.queue
	if not q.is_empty(): t.queue = []
	for event in q:
		if s.stage_transition_queued or s.ended: return
		resolve(s,event[0],event[1])
	if s.stage_transition_queued or s.ended: return
	if t.get("ammo",0)>0 and s.shots.size()<500:
		var target: Dictionary = s._nearest(s.ship_position())
		if not target.is_empty() and ready(s,"salvo",5):
			t.ammo -= 1
			fire(s,s.ship_position(),target,"seeker",18.0+3.0*s.upgrades.seeker)
	for i in range(t.allies.size()-1,-1,-1):
		if s.stage_transition_queued or s.ended: return
		var unit: Dictionary = t.allies[i]
		if s.tick >= unit.end:
			t.allies.remove_at(i)
			retired(s,1)
			continue
		var p := position(s,i)
		if "screen" in t.owned and s.tick>=unit.screen:
			var before: int = s.bullets.size()
			sweep(s,p,130,1)
			if s.bullets.size()<before:
				count(t,"screen")
				unit.screen = s.tick+60
		if s.tick<unit.fire: continue
		var enemy: Dictionary = s._nearest(p)
		if enemy.is_empty(): continue
		unit.fire = s.tick+30
		match unit.role:
			"guard":
				sweep(s,p,155,1)
				fire(s,p,enemy,"escort",12)
			"bomber","carrier":
				fire(s,p,enemy,"seeker",16)
				fire(s,p,enemy,"seeker",16)
			"arc","lancer","disruptor":
				s.effects.append({"kind":"arc","p":p,"to":enemy.p,"life":0.22,"max_life":0.22,"born":s.tick})
				s._damage_enemy(enemy,24.0*s.weapon_power(),"escort")
			_:
				fire(s,p,enemy,"escort",14)

	if not q.is_empty() or not t.allies.is_empty():
		s.enemies = s.enemies.filter(func(e): return e.hp > 0.0)

static func fire(s, p: Vector2, enemy: Dictionary, weapon: String, power: float) -> void:
	if s.shots.size() >= 500: return
	s.shots.append({"p":p,"v":(enemy.p-p).normalized()*650,"damage":power*s.weapon_power(),"weapon":weapon,"target":enemy.id,"homing":true})

static func resolve(s,id:String,p:Vector2) -> void:
	match id:
		"seeker_net":
			var before: int = s.bullets.size()
			sweep(s,p,145,1)
			if s.bullets.size()==before: return
		"pulse_mine","recycler":
			if s.ion_mines.size()>=6: return
			if id=="recycler":
				s._deploy_ion_mines(1,65*s.weapon_power(),145)
			else:
				s.ion_mines.append({"p":p,"fuse":1.8,"damage":70*s.weapon_power(),"radius":145.0})
		"capacitor_bank","rebound":
			var exclude := []
			for _i in range(3):
				var enemy: Dictionary = s._nearest(p,exclude)
				if enemy.is_empty() or s.stage_transition_queued or s.ended: break
				exclude.append(enemy.id)
				s.effects.append({"kind":"arc","p":p,"to":enemy.p,"life":0.22,"max_life":0.22,"born":s.tick})
				s._damage_enemy(enemy,30*s.weapon_power(),id)
				p = enemy.p
			if exclude.is_empty(): return
		_:
			var pull := id in ["gravity_well","arc_void"]
			var radius := 215.0 if pull else 132.0
			var power: float = (30.0 if id=="chain" else 22.0)*s.weapon_power()
			s.effects.append({"kind":"ion-burst","p":p,"radius":radius,"life":0.35,"max_life":0.35,"born":s.tick})
			for enemy in s.enemies.duplicate():
				if enemy.hp<=0 or enemy.p.distance_squared_to(p)>radius*radius: continue
				if pull and s._hijack_eligible(enemy,1.0):
					enemy.p = enemy.p.lerp(p,0.55)
				if id!="gravity_well": s._damage_enemy(enemy,power,id)
				if s.stage_transition_queued or s.ended: break
	count(s.tech,id)
	if id == s.tech.mutation: s._mutation_feedback(id,p)
