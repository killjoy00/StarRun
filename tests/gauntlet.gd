extends "res://tests/balance_matrix.gd"
const Events = preload("res://scripts/challenges.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func resume(s: RefCounted) -> RefCounted:
	var state: Dictionary = bytes_to_var(var_to_bytes(s.snapshot()))
	var restored := Sim.new()
	check(restored.restore(state) and restored.snapshot() == state,"Resume boss %d" % s.stage)
	return restored

func _defeat(s: RefCounted) -> void:
	var branch := resume(s)
	var p := {"cores":2}
	Progress.prepare(p)
	check(Events.settle(p,branch).is_empty(),"No reward before defeat")
	branch.aegis_left = 0
	for i in 5:
		branch._hit(1e6,"heavy","boss")
		branch.aegis_left = 0
	check(branch.ended and not branch.won,"Defeat W%d" % s.stage)
	var restored := resume(branch)
	check(Events.settle(p,restored).earned == 50*(s.stage-1),"Each defeat pays only cleared bosses")
	check(Events.settle(p,branch).earned == 0 and p.cores == 2+50*(s.stage-1),"No duplicate after restore")
	check(Progress.settle(p,branch).earned == 0 and p.achievement_stats.finished_runs == 0,"No career settlement")

func _run() -> void:
	var s := Events.launch("gauntlet",0)
	var seen := []
	var suspended := []
	var p := {"cores":0}
	for frame in 72000:
		if s.ended: break
		if s.stage_transition_queued:
			print("BOSS ",s.stage," time ",s.time," hull ",s.hull)
			s = resume(s)
			if s.stage == 4:
				check(not s.enable_endless() and not s.can_enter_secret(),"No extensions")
				check(s.advance_stage(),"Complete")
				break
			for pick in 3:
				var fork := resume(s)
				check(Events.refit(fork,pick) and not Events.refit(fork,pick),"One refit per gate")
				check(fork.upgrades.arc == s.upgrades.arc+int(pick==1)*2 and fork.max_hull == s.max_hull+int(pick==2)*40 and fork.upgrades.pulse == s.upgrades.pulse+int(pick==0)*2,"Independent refit effects")
				if pick == 2:
					var tank := resume(fork)
					check(tank.max_shield == s.max_shield+40 and tank.shield == tank.max_shield and tank.hull == tank.max_hull,"Bulwark refills both enlarged pools")
			if not Events.refit(s,0): break
			s = resume(s)
		if s.stage not in seen:
			seen.append(s.stage)
			check(s._boss_core().kind == ["boss","boss2","boss3","boss4"][s.stage-1],"Production boss order")
			_defeat(s)
		if not s.pending_build_choices.is_empty(): s._auto_resolve_build_choices()
		if s.stage not in suspended and s.time-s.stage_start >= 2.0:
			suspended.append(s.stage)
			s = resume(s)
		_cast(s,"timed")
		if not s.stage_transition_queued: s.step()
	check(s.won and seen == [1,2,3,4] and suspended == seen,"Timed full clear after interruptions")
	check(Events.settle(p,s).earned == 200 and Events.settle(p,resume(s)).earned == 0,"Full award once")
	check(p.cores == 200 and p.challenge_records.gauntlet.best == Events.score(s),"Personal best")
	print("GAUNTLET ",s.won," ",s.stage_clears," ",s.time," failures ",failures)
	quit(int(failures>0))
