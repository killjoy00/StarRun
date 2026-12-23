extends "res://tests/balance_matrix.gd"
## Optional natural flight through one full rotation. No forced transitions.
const Events = preload("res://scripts/challenges.gd")

func _run() -> void:
	var i := int(OS.get_cmdline_user_args()[0])
	var s := Events.launch("weekly",1798416000+i*Events.WEEK)
	var gates := 0
	for frame in 240000:
		if s.ended: break
		if s.stage_transition_queued:
			if s.can_enter_secret() or s.enable_endless(): break
			if s.stage == 4:
				if not s.advance_stage(): break
			else:
				if not s.begin_intermission(): break
				if s.intermission_step == "prototype" and not s.choose_prototype(_choose_prototype(s,"baseline")): break
				if not _choose_trial_route(s,"repair") or not s.advance_stage(): break
			continue
		if not s.pending_build_choices.is_empty():
			s._auto_resolve_build_choices()
			continue
		if not s.cards.is_empty():
			var state: Dictionary = bytes_to_var(var_to_bytes(s.snapshot()))
			s = Sim.new()
			if not s.restore(state) or s.snapshot() != state: break
			gates += 1
			_pick_upgrade(s)
			continue
		_cast(s,"timed")
		if not s.stage_transition_queued and not s.ended: s.step()
	var p := {"cores":0}
	var result := Events.settle(p,s)
	var ok: bool = s.ended and gates>0 and s.signal_count == 0 and s.payout() == 0 and result.earned == 25*s.stage_clears and Events.settle(p,s).earned == 0 and p.cores == result.earned and not p.has("daily_records")
	print("WEEKLY ",JSON.stringify({"id":s.challenge.key,"seed":s.seed_value,"ship":s.ship_id,"artifact":s.artifact_id,"clears":s.stage_clears,"won":s.won,"ticks":s.tick,"restores":gates,"result":result,"ok":ok}))
	quit(int(not ok))
