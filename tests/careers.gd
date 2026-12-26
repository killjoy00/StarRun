extends "res://tests/project_balance_audit.gd"
## Explicit research only. One worker owns a whole profile. No injected clears.
const Pilot = preload("res://tests/tech_pilot.gd")
const Intro = preload("res://scripts/first_flight.gd")
const Rivals = preload("res://scripts/rival_captains.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var policy := args[0]
	var cohort := int(args[1])
	if policy == "probe":
		_probes(cohort, int(args[2]))
	elif policy in STRATEGIES:
		_career(policy, cohort, int(args[2]) if args.size() > 2 else 50)
	else:
		quit(2)
		return
	quit(0)

func _profile() -> Dictionary:
	var p := {"cores":0,"runs":0,"intro_status":"available","hangar":Catalog.defaults(),"hangar_paid":{},"ships_owned":["vanguard"],"pilots_owned":["rookie"],"last_paid_run":-1}
	Progress.prepare(p)
	return p

func _buy(p: Dictionary, id: String) -> int:
	var cost := Catalog.price(id,p.hangar[id])
	p.cores -= cost
	p.hangar[id] += 1
	p.hangar_paid[id] = int(p.hangar_paid.get(id,0)) + cost
	return cost

func _career(policy: String, cohort: int, n: int) -> void:
	var p := _profile()
	var tutor := Sim.new(Intro.SEED)
	tutor.configure_first_flight(true)
	for frame in 16000:
		if tutor.ended: break
		if tutor.intro_aegis_prompt: tutor.activate("aegis")
		if not tutor.cards.is_empty(): tutor.choose_card(0)
		tutor.step()
	Progress.settle_first_flight(p,tutor)
	Progress.settle_first_flight(p,tutor)
	if p.cores != Intro.REWARD or p.cores < Catalog.price("hull",0):
		push_error("Tutorial ledger")
		return
	var gross := Intro.REWARD
	var plating := _buy(p,"hull")
	print("TUTOR ",JSON.stringify([policy,cohort,Intro.SEED,gross,plating,p.cores,tutor.time]))
	var first := 0
	var dry := 0
	for i in range(1,n+1):
		p.runs = i
		var difficulty: String = "normal" if first == 0 else ["normal","hard","insane"][(i-first-1)%3]
		var seed := 810000 + (1000+cohort*50+i)*7919
		var row := _flight(p, seed, "vanguard", difficulty, policy, "baseline", "repair", "")
		if row.won and first == 0: first = i
		gross += int(row.earned)
		var purchases := []
		var affordable := 0
		while true:
			var price := 1<<30
			var best := ""
			for item in Catalog.HANGAR:
				var id: String = item.id
				if p.hangar[id] >= item.max: continue
				var cost := Catalog.price(id,p.hangar[id])
				if purchases.is_empty() and cost <= p.cores: affordable += 1
				if cost < price:
					price = cost
					best = id
			if best.is_empty() or price > p.cores:
				dry = dry+1 if purchases.is_empty() and not best.is_empty() else 0
				break
			purchases.append([best,_buy(p,best)])
		var spent := Catalog.refund(p.hangar,p.hangar_paid)
		if gross != p.cores + spent or p.cores < 0: push_error("Ledger drift")
		row.merge({"cohort":cohort,"run":i,"first":first,"dry":dry,"bank":p.cores,"spent":spent,"affordable":affordable,"purchases":purchases,"ranks":p.hangar.values().reduce(func(a,b): return a+b,0),"ships":p.ships_owned,"pilots":p.pilots_owned})
		print("ROW ", JSON.stringify(row))
		if row.status == "fault": return

func _probes(index: int, rep: int) -> void:
	var ship: String = Catalog.SHIPS[index].id
	var seed := 810000 + (2001+rep)*7919
	for label in ["normal","hard","insane","hard32","insane32","hard100","insane100","spread","weapons","hull","abilities","salvage","tools","baseline","focused","shielded","engine","bounty","overclock","archive","endless"]:
		var p := _profile()
		var difficulty := "hard" if label.begins_with("hard") else ("insane" if label.begins_with("insane") else "normal")
		var share := 0 if label in ["normal","hard","insane"] else (100 if label.ends_with("100") or label in ["archive","endless"] else 32)
		if label in ["spread","weapons","hull","abilities","salvage","tools"]:
			share = 8
			p.hangar = _audit_portfolio(share,label)
		else: p.hangar = Catalog.share_hangar(share)
		var row := _flight(p,seed,ship,difficulty,"timed",label if label in ["focused","shielded","engine"] else "baseline",label if label in ["overclock","bounty"] else "repair",label if label in ["archive","endless"] else "")
		row.merge({"probe":label,"share":share,"spent":Catalog.refund(p.hangar)})
		print("ROW ",JSON.stringify(row))

func _flight(p: Dictionary, seed: int, ship: String, difficulty: String, policy: String, style: String, route: String, extension: String) -> Dictionary:
	var s := Sim.new(seed,p.hangar,ship,"rookie",difficulty)
	s.enable_expedition_rules()
	s.enable_merchant()
	var rival := Rivals.for_launch(p,s)
	if not rival.is_empty(): s.configure_rival(rival)
	var c := {"auto_matches":0,"offers":{},"picks":{},"fusion":{},"lab":[],"repeated":0,"adjacent":0,"drafts":0,"destinations":[],"checkpoints":0}
	var survey := style in ["adaptive","ordinary"]
	var adaptive := style=="adaptive"
	if survey:
		s.study = Pilot.data()
		c.study = s.study
	var previous := []
	var status := "fault"
	var limit := 10 if extension == "endless" else 4
	var entered := false
	for frame in range(limit*60*1000):
		if s.ended:
			status = "won" if s.won else "dead"
			break
		if s.secret_intro_pending:
			if not s.dismiss_secret_intro(): break
			continue
		if s.merchant_state == "signal":
			if not (Pilot.shop(s,policy) if adaptive else s.merchant_leave()): break
			continue
		if s.stage_transition_queued:
			if survey: s.study.boss.append(snappedf(s.time-s.boss_spawn_time,0.01))
			var state: Dictionary = bytes_to_var(var_to_bytes(s.snapshot()))
			s = Sim.new()
			if not s.restore(state) or s.snapshot() != state: break
			if survey: s.study = c.study
			c.checkpoints += 1
			if s.stage == 4:
				if extension == "archive" and s.can_enter_secret():
					if not s.enter_secret(): break
					entered = true
					continue
				if extension == "endless":
					if not s.enable_endless(): break
					entered = true
			if s.stage >= limit:
				if s.endless_enabled:
					if not s.claim_endless(): break
				elif not s.advance_stage(): break
				continue
			if not s.begin_intermission(): break
			if s.intermission_step == "prototype":
				if adaptive and Pilot.worth(s,s.tech.blueprint,policy,"prototype"):
					if not s.choose_blueprint(): break
				elif not s.choose_prototype(_choose_prototype(s,"baseline" if survey else style)): break
			if not s.choose_route_policy(route): break
			c.destinations.append(s.destination_choice)
			if s.intermission_step == "mutation":
				c.lab.append_array(s.mutation_offers)
				if not s.choose_lab_mutation(Pilot.lab(s) if adaptive else s.mutation_offers[-1 if style == "tech" else 0]): break
			if not s.advance_stage(): break
			continue
		if not s.pending_build_choices.is_empty():
			for choice in s.pending_build_choices:
				if choice.kind == "fusion": _audit_increment(c.fusion,choice.id)
			s._auto_resolve_build_choices()
			if not s.pending_build_choices.is_empty(): break
			continue
		if not s.cards.is_empty():
			var hand := s.cards.duplicate(true)
			# Read-only opportunity count. Policies still choose every card.
			var auto: int = s.repeat_rank_index() if s.has_method("repeat_rank_index") else -1
			c.drafts += 1
			for card in hand:
				if c.offers.has(card.id): c.repeated += 1
				if card.id in previous: c.adjacent += 1
				_audit_increment(c.offers,card.id)
			previous = hand.map(func(card): return card.id)
			if (adaptive and Pilot.worth(s,s.tech.offer,policy,s.tech.source)) or (style == "tech" and s.tech.get("offer","") != ""):
				var tech_id: String = s.tech.offer
				_audit_increment(c.offers,tech_id)
				if not Sim.Tech.take(s,tech_id): break
				_audit_increment(c.picks,tech_id)
				continue
			var partner := Pilot.partner(s,policy) if adaptive else -1
			if partner>=0: s.choose_card(partner)
			elif style == "engine": _audit_engine_pick(s)
			else: _pick_upgrade(s,"baseline" if style == "tech" else style)
			if not s.pending_build_choices.is_empty() and s.pending_build_choices[0].kind == "swap":
				var targets := s.fusion_swap_targets(s.pending_build_choices[0].id)
				targets.sort_custom(func(a,b): return s.upgrades[a] < s.upgrades[b])
				if targets.is_empty() or not s.resolve_build_choice(targets[0]): break
			if not s.cards.is_empty(): break
			var picked := ""
			for event in range(s.events.size()-1,-1,-1):
				if not s.events[event].message.begins_with("Installed "): continue
				for card in hand:
					if s.events[event].message == "Installed "+str(card.name): picked = str(card.id)
				break
			if picked.is_empty(): break
			_audit_increment(c.picks,picked)
			if auto >= 0 and hand[auto].id == picked: c.auto_matches += 1
			continue
		if not extension.is_empty() and s.signal_status == "offer": s.choose_signal("cast")
		if s.signal_cast_window() or (s.secret_entered and not s.archive_attack.is_empty()):
			for ability in s.active_slots:
				if s.activate(ability): break
		_cast(s,policy)
		if s.ended or s.stage_transition_queued or not s.cards.is_empty(): continue
		s.step()
		if survey: Pilot.sample(s)
		if s.time-s.stage_start > 900 and not s.ended and not s.stage_transition_queued:
			status = "timeout"
			break
	var paid := {"earned":0,"unlocked":[]}
	if s.ended and status != "fault":
		var before := int(p.cores)
		paid = Progress.settle(p,s)
		if Progress.settle(p,s).earned != 0 or p.cores != before + paid.earned or paid.earned != s.payout(): status = "fault"
	if status == "fault": push_error("Flight failure %d W%d tick %d" % [seed,s.stage,s.tick])
	c.merge({"policy":policy,"seed":seed,"ship":ship,"difficulty":difficulty,"status":status,"won":s.won,"clears":s.stage_clears,"stage":s.stage,"boss":s.boss_spawned,"seconds":s.time,"earned":paid.earned,"unlocked":paid.unlocked,"casts":s.ability_uses,"engines":s.engine_procs,"evolutions":s.weapon_evolutions,"mutations":s.mutations,"slots":s.active_slots,"entered":entered,"level":s.level})
	if style == "tech" or survey:
		c.tech = s.tech.owned
		c.uses = s.tech.uses
	return c
