extends RefCounted
## A policy can use only the current hand, ship and prior picks. No seed,
## future roll, forced mutation, injected enemy or rerolled result.
const Tech = preload("res://scripts/flight_tech.gd")
const GUNS := ["pulse","arc","seeker","lance"]
const LINKS := {
	"split_seeker":["foundry","broadside","volatile","uplink"],
	"pulse_battery":["capacitor_bank","resonance"],
	"seeker_echo":["recycler","uplink","screen"],
	"lance_pod":["recycler","screen","uplink"],
	"lance_surge":["relay"],"arc_void":["chain","volatile"],
	"arc_swarm":["volatile","broadside"],"seeker_net":["foundry","dynamo"],
	"pulse_mine":["gravity_well"],"breach_seeker":["gravity_well","foundry"]
}

static func data() -> Dictionary:
	return {"damage":{},"boss":[],"peak_fleet":0,"peak_mines":0,"peak_captured":0,"peak_seekers":0,"peak_ammo":0,"choices":[],"turns":0,"directions":0}

static func sample(s) -> void:
	var d: Dictionary = s.study
	d.peak_fleet = maxi(d.peak_fleet,s.tech.allies.size()+s.hijacked_ships.size()+(s.escort_count if s.escort_left>0 else 0)+(s.guard_count if s.guard_left>0 else 0))
	d.peak_mines = maxi(d.peak_mines,s.ion_mines.size())
	d.peak_captured = maxi(d.peak_captured,s.hijacked_ships.size())
	d.peak_ammo = maxi(d.peak_ammo,s.tech.get("ammo",0))
	if s.shots.size()>d.peak_seekers:
		var n := 0
		for shot in s.shots:
			if shot.weapon=="seeker": n+=1
		d.peak_seekers = maxi(d.peak_seekers,n)

static func affinity(s, id: String) -> int:
	var n := 0
	for key in Tech.PARTS[id][2]:
		if key in s.tech.owned or int(s.upgrades.get(key,0))>0: n+=1
	for prior in s.tech.owned:
		if id in Tech.PARTS[prior][2]: n+=1
	return n

static func worth(s,id:String,policy:String,channel:String) -> bool:
	if id=="": return false
	var fit := affinity(s,id)
	var accept := true
	if policy=="never" and id in ["echo","starlight","induction","carrier_link"]: accept = false
	if channel in ["draft","elite"]:
		var gun := 0
		for key in GUNS: gun+=int(s.upgrades[key])
		if s.hull<s.max_hull*0.35 and s.cards.any(func(c):return c.id in ["repair","hull"]): accept=false
		if gun<8 and s.cards.any(func(c):return c.id in GUNS): accept=false
		if s.tech.owned.size()>=4 and fit==0 and id not in ["boarding","reactor","chain","resonance"]: accept=false
	elif channel=="prototype" and fit==0 and id not in ["boarding","reactor","carrier_link"]: accept=false
	var different: bool = not s.tech.owned.is_empty() and not s.tech.owned.any(func(x):return x in Tech.PARTS[id][2] or id in Tech.PARTS[x][2])
	if different:
		s.study.directions+=1
		if accept: s.study.turns+=1
	s.study.choices.append([s.stage,channel,id,fit,accept])
	return accept

static func shop(s,policy:String) -> bool:
	for item in s.merchant_offers:
		if item.id.begins_with("tech:") and worth(s,item.id.substr(5),policy,"merchant"):
			return s.merchant_hail() and s.merchant_preview(item.id) and s.merchant_accept() and s.merchant_acknowledge_receipt()
	return s.merchant_leave()

static func lab(s) -> String:
	var best := ""
	var score := -1
	for id in s.mutation_offers:
		var candidate := 0
		for part in LINKS.get(id,[]):
			if part in s.tech.owned: candidate+=3
		if Tech.LAB.any(func(spec):return spec.id==id): candidate+=1
		if candidate>score:
			score = candidate
			best = id
	return best

static func partner(s,policy:String) -> int:
	if s.hull<0.4*s.max_hull or s.tech.owned.is_empty(): return -1
	var best := -1
	var score := 0
	for i in range(s.cards.size()):
		var card: Dictionary = s.cards[i]
		if card.tag=="ABILITY" and (policy=="never" or (s.active_slots.size()>=4 and card.id not in s.active_slots)): continue
		var weight := 0
		for id in s.tech.owned:
			if card.id in Tech.PARTS[id][2]: weight+=1
			if id in LINKS.get(card.id,[]): weight+=4
		if weight>score and (weight>=2 or card.tag in ["WEAPON","ABILITY"]):
			best = i
			score = weight
	return best
