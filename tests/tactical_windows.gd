extends SceneTree
const Sim = preload("res://scripts/simulation.gd")
const Main = preload("res://scripts/main.gd")
const Progress = preload("res://scripts/meta_progress.gd")
const Styles = preload("res://scripts/liveries.gd")
class Memory extends "res://scripts/platform_services.gd":
	var values := {}
	func write_atomic(path: String, value: Dictionary) -> bool:
		values[path] = value.duplicate(true)
		return true
	func read_save(path: String) -> Dictionary:
		return values.get(path,{})
	func delete_run() -> void:
		values.erase(RUN)
var failures := 0
func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)

func battle(stage: int) -> RefCounted:
	var s := Sim.new(621)
	s.stage = stage
	s._spawn_boss()
	s.heavy_ready_at = 0
	var core := s._boss_core()
	core.erase("arrive_y")
	core.p.y = 135.0
	core.fire = 0.0 if stage in [1,4] else 10.0
	if stage in [1,4]:
		core.campaign_attack_index = 2
	for gun in ["pulse","seeker","arc","lance"]:
		s.upgrades[gun] = 0
	s.hull = 10000
	s.max_hull = 10000
	return s

func boss_health(s: RefCounted) -> float:
	# Pulse is routed into surviving vents or pylons on the late bosses.
	var hp := 0.0
	for e in s.enemies:
		if str(e.kind).begins_with("boss"):
			hp += maxf(0.0,e.hp)
	return hp

func counters() -> void:
	for stage in range(1,5):
		for tactic in ["special","miss","cooldown","alternate","part"]:
			var s := battle(stage)
			s.step()
			check(s.counter_open() and not s.counter_hint().is_empty(),"Live boss opportunity "+str(stage))
			var before: int = s.payout()
			var id: String = ["emp","barrage","mend","chrono"][stage-1]
			if tactic == "alternate":
				id = "nova"
			s.active_slots = [id]
			s.upgrades[id] = 1
			s.cooldowns[id] = 0.0
			if tactic == "cooldown":
				s.cooldowns[id] = 3.0
				check(not s.counter_ready(id) and not s.activate(id),"Cannot counter on cooldown")
			if tactic in ["alternate","special"]:
				check(s.counter_ready(id) and s.activate(id),"Activate "+id)
			if tactic == "part":
				if stage in [2,3]:
					s._damage_enemy(s.enemies[1],9999999.0,"pulse")
					check(not s.counter_open(),"Part consumes the window")
				else:
					s.aegis_left = 2.0
			for i in range(110):
				s.step()
			var missed: bool = tactic in ["miss","cooldown"]
			check(not s.counter_open() and s.counter_hint().is_empty() == missed,"Outcome %d %s" % [stage,tactic])
			check((s.hull < s.max_hull or s.shield < s.max_shield) == missed,"Damage %d %s" % [stage,tactic])
			check(s.payout() == before and s.stage_clears == 0,"No duplicate payment")
			var core: Dictionary = s._boss_core()
			var hp := boss_health(s)
			s._damage_enemy(core,10.0,"pulse")
			var damage: float = hp-boss_health(s)
			for i in range(200):
				s.step()
			check(s.counter_hint().is_empty() and not s.stage_transition_queued and not s.ended,"Recovery "+str(stage)+tactic)
			hp = boss_health(s)
			s._damage_enemy(core,10.0,"pulse")
			print("DAMAGE ",stage," ",tactic," ",damage," ",hp-boss_health(s)," ",core.hp," ",s.tick)
			check(is_equal_approx(damage,(hp-boss_health(s))*(1.0 if missed else 1.15)) and damage>0,"Weak point damage "+str(stage)+tactic)
			for i in range(40):
				s.step()
			# A fresh attack may already be active on the two late bosses.
			check(s.counter_hint().is_empty() or s.counter_open(),"No stale weak point")
			check(s.tick==351 and s.payout()==before and s.stage_clears==0,"Recovery never pays again")
			print("COUNTER ",stage," ",tactic," fired ",s.beams_fired," canceled ",s.beams_cancelled)

func collection() -> void:
	var profile := {"ship":"vanguard","cores":400,"remove_ads":true,"ships_owned":["vanguard","lancer"]}
	Progress.prepare(profile)
	for id in Styles.ITEMS:
		var s := Sim.new(321+Styles.ITEMS.keys().find(id),{},id)
		check(not Styles.toggle(profile,id),"Locked style")
		s.ended = true
		s.stage_clears = 1
		s.note_codex() # Settlement records discoveries independently of style awards.
		var state := s.snapshot()
		var award := Progress.settle(profile,s)
		var paid: int = profile.cores
		check(award.has("livery") and Styles.toggle(profile,id) and Styles.equipped(profile,id),"Earn and equip "+id)
		Progress.settle(profile,s)
		check(profile.cores == paid and not Styles.award(profile,id,"duplicate"),"Idempotent")
		profile = bytes_to_var(var_to_bytes(profile))
		Progress.prepare(profile)
		check(Styles.equipped(profile,id) and profile.remove_ads and "lancer" in profile.ships_owned,"Legacy purchase and award")
		check(Styles.toggle(profile,id) and not Styles.equipped(profile,id) and Styles.toggle(profile,id),"Switch and restore")
		check(state == s.snapshot(),"Power-neutral")
	check(profile.livery_awards.size()==7,"Seven stable unlocks")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	collection()
	counters()
	var game := Main.new()
	game.services = Memory.new()
	root.add_child(game)
	game.set_process(false)
	game.world.set_process(false)
	game.profile.beam_tutorial_seen = true
	game.profile.reduced = true
	game.sound.enabled = false
	game.sound.music_enabled = false
	game._clear_overlay()
	game.flight_started = true
	for stage in range(1,5):
		for speed in [0.5,1.0,2.0,3.0]:
			game.sim = battle(stage)
			game.game_speed = speed
			game.boss_intro_stage = stage
			game.mode = "playing"
			game.accumulator = 0.0
			game._process(0.2)
			game.world.queue_redraw()
			await process_frame
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
			check(game.sim.beam_danger() and game.sim.tick == 1 and game.mode == "playing","No charge eaten by backlog")
			check(game._combat_speed() <= speed,"Never accelerate")
			var frames := 0
			while game.sim.beams_fired == 0 and frames < 280:
				game._process(1.0/60)
				frames += 1
			var seconds := frames/60.0
			check(seconds >= 0.8 and frames < 280 and game._combat_speed()==speed and game.sim.hull < game.sim.max_hull,"Fixed-step warning length or restoration")
			print("FIXED_WINDOW ",stage," ",speed," ",seconds)
	for kind in ["sniper","void_lancer"]:
		for speed in [0.5,1.0,2.0,3.0]:
			game.sim = Sim.new(624)
			game.sim.stage = 4 if kind=="void_lancer" else 2
			game.sim._add_enemy(kind,Vector2(230,170))
			game.sim.enemies[0].hp = 100000
			game.sim.heavy_ready_at = 0
			game.sim.upgrades.pulse = 0
			game.sim.upgrades.seeker = 0
			game.game_speed = speed
			game.mode = "playing"
			game.save_clock = 10.1
			game.services.delete_run()
			game.accumulator = 0
			game._process(0.2)
			game.world.queue_redraw()
			await process_frame
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
			check(game.sim.beam_danger() and game.services.read_save(game.Services.RUN).is_empty(),"Defer auto-save through warning")
			check(game._save_run() and not game.services.read_save(game.Services.RUN).is_empty(),"Explicit suspend writes immediately")
			game.services.delete_run()
			game.save_clock = 10.1
			var frames := 0
			while game.sim.beams_fired == 0 and frames<280:
				game._process(1.0/60)
				frames += 1
			check(frames>=48 and frames<280 and game._combat_speed()==speed,"Emitter reaction time")
			check(not game.services.read_save(game.Services.RUN).is_empty(),"Auto-save after impact")
			print("FIXED_WINDOW ",kind," ",speed," ",frames/60.0)
	game.sim = battle(4)
	game.game_speed = 3.0
	game._process(0.1)
	var saved: Dictionary = game.sim.snapshot()
	game.mode = "paused"
	game._process(0.2)
	check(saved == game.sim.snapshot(),"Pause freezes windows")
	game.sim = Sim.new()
	check(game.sim.restore(saved) and game.sim.beam_danger(),"Restore real charge")
	game.mode = "playing"
	game.game_speed = 0.5
	check(game._combat_speed()==0.5,"Selected speed change")
	game.game_speed = 3.0
	# Offset impacts must not restore fast-forward between live threats.
	var overlap := Sim.new()
	check(overlap.restore(saved),"Restore overlapping beams")
	overlap.charges[1].remaining = 2.15
	overlap.charges[1].x = overlap.ship_position(overlap.time+2.15).x
	game.sim = overlap
	game.accumulator = 0
	for i in range(110):
		game._process(1.0/60)
	check(overlap.beams_fired==1 and overlap.beam_danger() and game._combat_speed()==1,"Still threatened after first hit")
	for i in range(21):
		game._process(1.0/60)
	check(overlap.beams_fired==2 and game._combat_speed()==3,"Second impact restores speed")
	check(game.sim.restore(saved),"Restore for cancellation")
	game.sim.charges.pop_front()
	check(game._combat_speed()==3 and not game.sim.beam_danger(),"Safe flank restores speed")
	check(not game.sim.counter_open(),"No counter prompt on safe pass")
	game.previous_warning = false
	for i in range(38):
		game._process(1.0/60)
	check(game.banner_text=="BEAM PASSED","Safe pass feedback")
	check(game.sim.restore(saved),"Restore for scripted flight")
	game.sim.charges[0].x = game.sim.ship_position(game.sim.time+game.sim.charges[0].remaining).x
	game.sim.intro_run = true
	game.sim.intro_scripted = true
	check(not game.sim.beam_danger(),"Scripted ejection")
	print("TACTICAL_FAILURES ",failures)
	game.queue_free()
	await process_frame
	quit(int(failures>0))
