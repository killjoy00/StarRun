extends RefCounted
## Flight-only equipment. The draw has its own seed, never advances the ordinary
## draft stream, and costs the same level as a card. No unlocks or permanent fees.
const PARTS := {
	"boarding":["Boarding Party","Capture weakened fighters, up to two. Hijacker expands the fleet.",["emp","jammer","blackout","parasite","carrier_link","uplink"]],
	"carrier_link":["Carrier Link","Every capture or cast launches two fighters. Room for 12 temporary allies.",["boarding","echo","assembly","recycler","uplink"]],
	"broadside":["Broadside","Seeker kills load 3 missiles. Mass interceptions triple Foundry output.",["foundry","seeker","uplink","volatile"]],
	"resonance":["Resonance","Every 30 restored or excess shield points fire a piercing beam.",["relay","capacitor_bank","dynamo","capacitor","regen"]],
	"ice":["Dead Signal","Every fifth gun hit on a jammed or stunned enemy triggers a blast.",["blackout","parasite","emp","jammer","boarding"]],
	"foundry":["Missile Foundry","Intercept 3 shots to build a homing Seeker.",["flak","guard_drones","barrier","nova","shieldstorm","recycler","screen"]],
	"capacitor_bank":["Overcharged Shields","Every 12 excess shield points zap up to 3 enemies.",["regen","capacitor","deflector","dynamo","relay"]],
	"chain":["Chain Reaction","Kills explode. Nearby kills can set off more blasts.",["gravity_well","recycler","volatile","arc"]],
	"parasite":["Parasite","Kills during EMP or Jammer spawn temporary allies.",["emp","jammer","stasis_lock","ghost_signal","blackout","recycler"]],
	"echo":["Afterimage","Casts copy your guns at 35% power for 3 seconds.",["coolant","recycler","uplink"]],
	"recycler":["Recycling Plant","Expiring drones and lost escorts deploy ion mines.",["wing_drones","guard_drones","echo","parasite","nursery","storm_carrier"]],
	"assembly":["Rapid Assembly","Every 5 kills launch a drone. Lost wings and escorts deploy replacements.",["recycler","uplink","screen"]],
	"gravity_well":["Singularity Rounds","Every 12 gun hits pull nearby fighters together.",["chain","arc","ion_mine","volatile"]],
	"reactor":["Unstable Reactor","Gain 3% weapon power per 3s, up to 90%. Hull damage resets it.",["aegis","barrier","shield","screen"]],
	"mirror":["Reverse Engineering","Copy a fallen elite’s attack for 10s, including its fighters, mines or beams.",["recycler","uplink","screen"]],
	"dynamo":["Dynamo","Each interception restores 2 shield, even during recharge delay.",["capacitor_bank","guard_drones","flak","nova"]],
	"screen":["Point Defense","Each temporary ally intercepts a nearby bullet every second.",["echo","parasite","assembly","nursery","foundry"]],
	"relay":["Repair Relay","Convert excess hull repair into shield at half strength.",["mend","repair_bots","repair_matrix","capacitor_bank"]],
	"blackout":["Blackout","Every 8 kills jam hostile guns for 2s. Recharges in 6s.",["parasite","emp","jammer"]],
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

# Under this share of a full Hangar, World 1 drafts are guns and defenses only.
# Matched bot flights at 8% cleared World 1 every time with or without tech,
# but with an empty Hangar an early part cost a needed rank (42% to 35%).
const STARTER_HANGAR := 0.07
const BLACKOUT_COOLDOWN := 360

static func fresh() -> Dictionary:
	return {"version":2,"payloads":[],"next":3,"elite":false,"source":"","blueprint":"","owned":[], "offer":"", "uses":{}, "meters":{}, "allies":[], "queue":[], "draft":0, "last":[], "reset":0, "mutation":""}

static func available(s) -> bool:
	return not s.tech.is_empty() and s.challenge.is_empty() and not s.intro_run and s.daily_day.is_empty() and s.artifact_id != "drone_armada"

# Decided at launch and saved, so a flight never changes rules midway.
static func held(s) -> bool:
	return s.stage == 1 and bool(s.tech.get("hold",false))

static func expanded(s) -> bool:
	return s.tech.get("version",1) >= 2

static func limit(s) -> int:
	return 8 if expanded(s) else 6

static func offer(s) -> void:
	var t: Dictionary = s.tech
	t.offer = ""
	if not available(s) or not s.expedition_active() or s.stage > 4 or s.catch_up_levels > 0 or s.smuggler_draft_open or t.owned.size() >= limit(s):
		return
	t.draft += 1
	var n: int = t.draft
	if held(s): return
	if expanded(s):
		if not t.elite and n < t.next: return
		t.source = "elite" if t.elite else "draft"
		t.elite = false
		t.next = n + 3 + posmod(s.seed_value*17+n*31+s.stage,4)
	elif n != 3 and n != 7 and (n < 12 or (n-12) % 6 != 0):
		return
	t.offer = draw(s,n)

# Intermissions and traders use separate seeded rolls. Neither spends a level
# nor advances the draft RNG. The player still gets just one reward.
static func extra(s, channel: String) -> String:
	if not expanded(s) or not available(s) or not s.expedition_active() or s.skipping_worlds() or s.stage>3 or s.tech.owned.size()>=limit(s):
		return ""
	var salt: int = s.stage*41 + (617 if channel=="prototype" else 311)
	if posmod(s.seed_value*37+salt,100) >= (48 if channel=="prototype" else 72): return ""
	return draw(s,salt)

static func draw(s, n: int) -> String:
	var t: Dictionary = s.tech
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s.seed_value)*7919 + n*104729
	var pool := []
	var related := []
	for id in PARTS:
		if id in t.owned or id in t.last:
			continue
		if not expanded(s) and id in ["boarding","carrier_link","broadside","resonance","ice"]: continue
		if id == "ice" and not ("blackout" in t.owned or s._source_active("emp") or s._source_active("jammer")): continue
		if id == "broadside" and not (s.upgrades.seeker or "foundry" in t.owned or "uplink" in t.owned or t.mutation=="arc_swarm"): continue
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
			var temporary: bool = t.owned.any(func(x): return x in ["echo","assembly","parasite","mirror","nursery","carrier_link"]) or t.mutation in ["seeker_echo","lance_pod"]
			if not temporary:
				if id == "screen": continue
				if id == "recycler" and not (s._source_active("wing_drones") or s._source_active("guard_drones") or s.hijack_capacity()>0): continue
				if id == "uplink" and not (s._source_active("wing_drones") or s.hive_count()>0 or s.hijack_capacity()>0): continue
		if id == "volatile" and not (s.upgrades.seeker>0 or "foundry" in t.owned or "uplink" in t.owned or t.mutation=="arc_swarm"): continue
		pool.append(id)
		if fit: related.append(id)
	if not related.is_empty() and rng.randi_range(0,2) != 0:
		pool = related
	if pool.is_empty(): return ""
	var chosen: String = pool[rng.randi_range(0,pool.size()-1)]
	t.last.append(chosen)
	if t.last.size() > 3: t.last.pop_front()
	s.codex_seen["tech:"+chosen] = true
	return chosen

static func take(s, id: String) -> bool:
	if not available(s) or not s.expedition_active() or s.cards.is_empty() or not s.pending_build_choices.is_empty() or s.ended:
		return false
	var t: Dictionary = s.tech
	if id != t.offer or not install(s,id): return false
	t.offer = ""
	s.cards.clear()
	return true

static func install(s, id: String) -> bool:
	if not available(s) or not PARTS.has(id) or id in s.tech.owned or s.tech.owned.size() >= limit(s) or s.ended: return false
	s.tech.owned.append(id)
	if id == "reactor": s.tech.reset = s.tick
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
	var text := activation_text(s,id)
	var damage := roundi(float(s.tech.get("direct",{}).get(id,0)) + float(s.damage_dealt.get(id,0)))
	if damage>0: text += "  ·  %d damage" % damage
	return text

static func activation_text(s, id: String) -> String:
	if id == "reactor": return "+%d%% power" % reactor_power(s)
	var times := int(s.tech.uses.get(id,0))
	if id == "relay": return "%d shield generated" % times
	if id in ["nursery","assembly","carrier_link","parasite","lance_pod"]: return "%d allies" % times
	if id == "boarding": return "%d captures" % times
	if id in ["foundry","broadside","uplink"]: return "%d missiles" % times
	return "Triggered ×%d" % times

static func reactor_power(s) -> int:
	return 3*mini(30 if expanded(s) else 10,int((s.tick-int(s.tech.reset))/180))

static func magazine(s) -> int:
	if not expanded(s): return 12
	return 96 if "broadside" in s.tech.owned else 36

static func wing_limit(s) -> int:
	return 12 if "carrier_link" in s.tech.get("owned",[]) else 6

static func mine_limit(s) -> int:
	return 14 if "assembly" in s.tech.get("owned",[]) and "recycler" in s.tech.owned else 6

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
	if t.get("ammo",0) >= magazine(s): return
	t.ammo = int(t.get("ammo",0))+1
	if expanded(s): t.payloads.append(id)
	count(t,id)

static func ally(s, id: String, duration: int, role := "gunship", kind := "") -> void:
	var t: Dictionary = s.tech
	if t.allies.size() >= wing_limit(s): return
	t.allies.append({"kind":kind,"duration":duration,"end":s.tick+duration,"fire":s.tick,"screen":s.tick,"role":role,"source":id})
	count(t,id)

static func position(s, i: int) -> Vector2:
	var offset := Vector2((-1 if i%2==0 else 1)*(76+16*(i/2)), -22-32*(i/2))
	var p: Vector2 = s.ship_position()+offset
	return Vector2(clampf(p.x,14,526),p.y)

static func shield_gain(s, amount: float) -> void:
	var excess := maxf(0,s.shield+amount-s.max_shield)
	s.shield = minf(s.max_shield,s.shield+amount)
	if "resonance" in s.tech.owned:
		for _i in range(mini(4,charge(s.tech,"resonance",amount,30))):
			enqueue(s,"resonance",s.ship_position())
	if excess > 0 and "capacitor_bank" in s.tech.owned:
		for _i in range(mini(3,charge(s.tech,"capacitor_bank",excess,12))):
			enqueue(s,"capacitor_bank",s.ship_position())

static func intercepted(s, n: int) -> void:
	if n <= 0 or s.tech.is_empty(): return
	var t: Dictionary = s.tech
	if "foundry" in t.owned:
		var produced := charge(t,"foundry",n,3)
		if n>=12 and "broadside" in t.owned:
			produced *= 3
		for _i in range(mini(magazine(s),produced)): missile(s,"foundry")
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
	launch_pair(s)
	if "starlight" in t.owned and charge(t,"starlight",1,3)>0:
		sweep(s,s.ship_position(),180,20)
		s._repair_flight(5.0)
		count(t,"starlight")

static func launch_pair(s) -> void:
	if "carrier_link" in s.tech.owned:
		for _i in range(2): ally(s,"carrier_link",240)

static func captured(s) -> void:
	if s.tech.is_empty(): return
	if "boarding" in s.tech.owned: count(s.tech,"boarding")
	launch_pair(s)

static func retired(s, n: int, replace := true) -> void:
	# Only independent wings and captured ships seed replacements. A temporary
	# replacement can still recycle, but can never replace itself.
	if replace and expanded(s) and "assembly" in s.tech.owned:
		for _i in range(mini(n,4)): ally(s,"assembly",300)
	if not s.tech.is_empty() and "recycler" in s.tech.owned:
		for _i in range(mini(n,3)): enqueue(s,"recycler",s.ship_position())

static func killed(s, enemy: Dictionary, weapon := "") -> void:
	var t: Dictionary = s.tech
	if str(enemy.kind).begins_with("boss"): return
	if expanded(s) and not held(s) and t.owned.size()<limit(s) and enemy.get("elite_role","")=="leader" and s.stage<=4 and not t.get("elite_w"+str(s.stage),false):
		t.elite = true
		t["elite_w"+str(s.stage)] = true
		s._log("Elite salvage · flight tech at next eligible upgrade")
	if t.owned.is_empty(): return
	if weapon in ["seeker","seeker_blast","volatile"] and "broadside" in t.owned and ready(s,"reload",12):
		for _i in range(3): missile(s,"broadside")
	if "chain" in t.owned: enqueue(s,"chain",enemy.p)
	if "assembly" in t.owned and charge(t,"assembly",1,5)>0: ally(s,"assembly",300)
	if "parasite" in t.owned and (s.jammer_left>0 or s.emp_left>0 or enemy.get("jam_until",0)>s.time): ally(s,"parasite",300)
	# Kills during the recharge do not count, so guns always come back online.
	if "blackout" in t.owned and s.tick>=int(t.meters.get("blackout_ready",0)) and charge(t,"blackout",1,8)>0:
		t.meters["blackout_ready"] = s.tick + BLACKOUT_COOLDOWN
		s.jammer_left = maxf(s.jammer_left,2.0)
		count(t,"blackout")
	if "mirror" in t.owned and enemy.get("elite_role","")=="leader":
		ally(s,"mirror",600,str(s.HIJACK_ROLES.get(enemy.kind,"gunship")),str(enemy.kind))

static func hit(s, weapon: String, p: Vector2, local_jam := false) -> void:
	var t: Dictionary = s.tech
	if t.owned.is_empty() and t.mutation == "": return
	if weapon in ["pulse","arc","lance","seeker"] and "gravity_well" in t.owned and charge(t,"gravity_well",1,12)>0:
		enqueue(s,"gravity_well",p)
	if weapon in ["pulse","seeker","arc","lance"] and "ice" in t.owned and (local_jam or s.jammer_left>0 or s.emp_left>0) and charge(t,"ice",1,5)>0:
		enqueue(s,"ice",p)
	if weapon in ["escort","engine_hijacker"] and "uplink" in t.owned and charge(t,"uplink",1,8)>0: missile(s,"uplink")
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
			var size := mini(t.ammo,(12 if t.ammo>=24 else 6) if "broadside" in t.owned else (3 if t.ammo>12 else 1))
			for j in range(mini(size,500-s.shots.size())):
				t.ammo -= 1
				fire(s,s.ship_position()+Vector2((j-(size-1)*0.5)*13,0),target,"seeker",18.0+3.0*s.upgrades.seeker)
				if expanded(s): s.shots.back().source_tech = t.payloads.pop_front()
	for i in range(t.allies.size()-1,-1,-1):
		if s.stage_transition_queued or s.ended: return
		var unit: Dictionary = t.allies[i]
		if s.tick >= unit.end:
			t.allies.remove_at(i)
			retired(s,1,false)
			continue
		var p := position(s,i)
		if "screen" in t.owned and s.tick>=unit.screen:
			var before: int = s.bullets.size()
			sweep(s,p,130,1)
			if s.bullets.size()<before:
				count(t,"screen")
				unit.screen = s.tick+60
		if unit.source=="echo" and expanded(s): continue
		if s.tick<unit.fire: continue
		var enemy: Dictionary = s._nearest(p)
		if enemy.is_empty(): continue
		unit.fire = s.tick+30
		if unit.source=="mirror" and expanded(s):
			copy_attack(s,unit,p,enemy)
			continue
		match unit.role:
			"guard":
				sweep(s,p,155,1)
				fire(s,p,enemy,"escort",12,unit.source)
			"bomber","carrier":
				fire(s,p,enemy,"seeker",16,unit.source)
				fire(s,p,enemy,"seeker",16,unit.source)
			"arc","lancer","disruptor":
				s.effects.append({"kind":"arc","p":p,"to":enemy.p,"life":0.22,"max_life":0.22,"born":s.tick})
				s._damage_enemy(enemy,24.0*s.weapon_power(),"escort",unit.source)
			_:
				fire(s,p,enemy,"escort",14,unit.source)

	if not q.is_empty() or not t.allies.is_empty():
		s.enemies = s.enemies.filter(func(e): return e.hp > 0.0)

static func fire(s, p: Vector2, enemy: Dictionary, weapon: String, power: float, source := "") -> void:
	if s.shots.size() >= 500: return
	s.shots.append({"p":p,"v":(enemy.p-p).normalized()*650,"damage":power*s.weapon_power(),"weapon":weapon,"target":enemy.id,"homing":true,"source_tech":source})

static func resolve(s,id:String,p:Vector2) -> void:
	match id:
		"seeker_net":
			var before: int = s.bullets.size()
			sweep(s,p,145,1)
			if s.bullets.size()==before: return
		"pulse_mine","recycler":
			if s.ion_mines.size()>=mine_limit(s): return
			if id=="recycler":
				s._deploy_ion_mines(1,65*s.weapon_power(),145)
				s.ion_mines.back().source_tech = id
			else:
				s.ion_mines.append({"p":p,"fuse":1.8,"damage":70*s.weapon_power(),"radius":145.0,"source_tech":id})
		"resonance":
			var target: Dictionary = s._nearest(p)
			if target.is_empty(): return
			beam(s,p,target.p,84*s.weapon_power(),"resonance")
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
			var power: float = (30.0 if id=="chain" else (65.0 if id=="ice" else 22.0))*s.weapon_power()
			s.effects.append({"kind":"ion-burst","p":p,"radius":radius,"life":0.35,"max_life":0.35,"born":s.tick})
			for enemy in s.enemies.duplicate():
				if enemy.hp<=0 or enemy.p.distance_squared_to(p)>radius*radius: continue
				if pull and s._hijack_eligible(enemy,1.0):
					enemy.p = enemy.p.lerp(p,0.55)
				if id!="gravity_well": s._damage_enemy(enemy,power,id)
				if s.stage_transition_queued or s.ended: break
	count(s.tech,id)
	if id == s.tech.mutation: s._mutation_feedback(id,p)

# Replay only the actual primary volleys emitted this tick. No duplicate
# timers, casts, derived projectiles, or recursive copies of copies.
static func echo_volley(s, first: int, origin: Vector2, arc_fired: bool, lance_fired: bool) -> void:
	if not expanded(s) or "echo" not in s.tech.owned: return
	var stop: int = s.shots.size()
	for i in range(s.tech.allies.size()):
		var unit: Dictionary = s.tech.allies[i]
		if unit.source!="echo" or unit.end<=s.tick: continue
		var p := position(s,i)
		for j in range(first,stop):
			if s.shots.size()>=500: break
			var shot: Dictionary = s.shots[j]
			if shot.weapon not in ["pulse","seeker"]: continue
			var twin: Dictionary = shot.duplicate()
			twin.p += p-origin
			twin.damage *= 0.35
			twin.source_tech = "echo"
			s.shots.append(twin)
		if arc_fired:
			var visited := []
			var start := p
			for _n in range(2+int(s.upgrades.arc)/2):
				var aim: Dictionary = s._nearest(start,visited)
				if aim.is_empty() or start.distance_to(aim.p)>640 or s.stage_transition_queued or s.ended: break
				visited.append(aim.id)
				s.effects.append({"kind":"arc","p":start,"to":aim.p,"life":0.22,"max_life":0.22,"born":s.tick})
				start = aim.p
				s._damage_enemy(aim,(10+s.upgrades.arc*3)*s.weapon_power()*0.35,"arc","echo")
		if lance_fired:
			var target: Dictionary = s._nearest(p)
			if not target.is_empty(): beam(s,p,target.p,(22+s.upgrades.lance*7)*s.weapon_power()*0.35,"lance","echo")

static func beam(s,p:Vector2,aim:Vector2,power:float,weapon:String,source := "") -> void:
	if s.ended or s.stage_transition_queued: return
	var end := p+p.direction_to(aim)*1200
	s.effects.append({"kind":"lance","p":p,"to":end,"life":0.34,"max_life":0.34,"born":s.tick})
	for e in s.enemies.duplicate():
		if s.stage_transition_queued or s.ended: break
		if e.hp>0 and e.p.distance_to(Geometry2D.get_closest_point_to_segment(e.p,p,end))<28:
			s._damage_enemy(e,power,weapon,source)

# Leaders come from the first slot of each authored formation. Imitate
# their offensive pattern with friendly shots, mines and fighter sorties.
static func copy_attack(s, unit: Dictionary, p: Vector2, target: Dictionary) -> void:
	var kind: String = unit.kind
	unit.fire = s.tick + 72
	match kind:
		"carrier","echo_carrier":
			ally(s,"sortie",210)
			fire(s,p,target,"escort",16,unit.source)
		"slag_bomber","minelayer":
			if s.ion_mines.size()<mine_limit(s):
				s.ion_mines.append({"p":target.p,"fuse":1.8,"damage":120*s.weapon_power(),"radius":165.0,"source_tech":"mirror"})
		"void_lancer","sniper":
			beam(s,p,target.p,122*s.weapon_power(),"lance","mirror")
		"missile_bomber":
			for side in [-1,1]:
				fire(s,p+Vector2(side*16,0),target,"seeker",34,unit.source)
		_:
			if kind=="shieldguard": sweep(s,p,170,3)
			for n in range(3):
				if s.shots.size()>=500: break
				fire(s,p,target,"escort",15,unit.source)
				s.shots.back().v = s.shots.back().v.rotated((n-1)*0.15)
