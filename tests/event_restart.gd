extends SceneTree
## Execute in separate OS processes using tools/test-events.sh.
const Events = preload("res://scripts/challenges.gd")
const Styles = preload("res://scripts/liveries.gd")
const Main = preload("res://scripts/main.gd")
const Sim = preload("res://scripts/simulation.gd")
const Progress = preload("res://scripts/meta_progress.gd")
const Services = preload("res://scripts/platform_services.gd")
const EDGE := 1798416000 # 2026-12-28 Monday UTC
var failures := 0

func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		push_error(why)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var path := OS.get_environment("XDG_DATA_HOME")
	if not path.get_file().begins_with("tmp.") or not OS.get_user_data_dir().begins_with(path+"/"):
		quit(2)
		return
	var phase := OS.get_cmdline_user_args()[0]
	var game := Main.new()
	var disk := Services.new()
	var campaign := Sim.new(78259)
	campaign.enable_expedition_rules()
	campaign.step()
	if phase == "start":
		var old := {"cores":400,"hangar":{"hull":2},"hangar_paid":{"hull":9},"ships_owned":Styles.ITEMS.keys(),"livery_awards":{"polar":{"receipt":"old"}},"livery_equipped":{"vanguard":"polar"},"daily_records":{"2026-12-20":{"best_score":73,"rewarded":true}}}
		check(disk.write_atomic(Services.PROFILE,old) and disk.write_atomic(Services.RUN,campaign.snapshot()),"Write legacy saves")
	root.add_child(game)
	game.set_process(false)
	game.world.set_process(false)
	game.sound.enabled = false
	var p: Dictionary = game.profile
	check(Styles.equipped(p,"vanguard") and p.livery_awards.polar.receipt == "old" and p.hangar_paid.hull == 9 and p.hangar.hull == 2,"Preserve ranks, receipts and styles")
	check(Events.week(EDGE).id == "2026-12-28" and Events.week(EDGE-1).id == "2026-12-21","Monday UTC boundary")
	var old_key: String = Events.week(EDGE-1).id
	var new_key: String = Events.week(EDGE).id
	if phase == "start":
		for i in 4:
			var t := EDGE+i*Events.WEEK
			var a := Events.launch("weekly",t)
			var b := Events.launch("weekly",t+Events.WEEK-1)
			check(a.snapshot() == b.snapshot() and a.seed_value != Events.week(t-1).seed,"Stable seed and loadout")
			check(a.daily_day == "" and a.artifact_id != "standard" and not a.enable_endless(),"Independent rule")
			for frame in 60: a.step()
			var copy := Sim.new()
			check(copy.restore(a.snapshot()),"Restore rule "+a.artifact_id)
			copy.step()
			a.step()
			check(copy.snapshot() == a.snapshot(),"Resume deterministically")
			match a.artifact_id:
				"glass_fleet": check(a.max_hull*2 == Sim.new(a.seed_value,a.meta,a.ship_id).max_hull,"Glass hull")
				"drone_armada": check(a.upgrades.pulse == 0 and a.escort_left > 0,"Drones replace guns")
				"arsenal_roulette":
					var before: int = a.upgrades.pulse
					a.stage_clears = 1
					a.stage_transition_queued = true
					check(a.begin_intermission() and a.choose_prototype(0) and a.choose_route_policy("repair"),"Arsenal route")
					if a.intermission_step == "mutation": a.choose_lab_mutation("skip")
					check(a.advance_stage() and a.upgrades.seeker == before,"Arsenal rotation")
				"custodian_core":
					a.shield = 0
					check(a.activate(a.active_slots[0]) and a.shield > 0,"Custodian recovery")
		game._open_event("weekly",EDGE-1)
		game.sim.step()
		game._show_pause()
		game._show_menu()
		game._open_event("gauntlet")
		game.sim.step()
		game._show_pause()
		for id in Styles.ITEMS:
			var s := Sim.new(100+Styles.ITEMS.keys().find(id),{},id)
			s.mastery_events = Styles.GOALS[id][1]-1
			s.ended = true
			Progress.settle(p,s)
			check(not Styles.record(p,s,"flight:%d"%s.seed_value) and Styles.progress(p,id) == Styles.GOALS[id][1]-1,"Partial mastery once")
		check(game._save_profile(),"Save partial goals")
	elif phase == "resume":
		check(p.challenge_slots.size() == 2,"Independent slots")
		game._open_event("weekly",EDGE)
		check(game.sim.tick == 1 and game.sim.challenge.key == old_key and game.sim.seed_value == Events.week(EDGE-1).seed,"Rollover resumes original week")
		game.sim.ended = true
		game.sim.stage_clears = 2
		var wallet: int = p.cores
		var stats: Dictionary = p.achievement_stats.duplicate(true)
		check(Progress.settle(p,game.sim).earned == 0,"Reject campaign payout")
		game._finish()
		var previous := game.sim
		check(p.cores == wallet+50 and not p.challenge_slots.has("weekly") and p.challenge_records[old_key].best >= 200000,"Weekly credited to launch week")
		game._open_event("gauntlet")
		check(game.sim.tick == 1 and game.sim.boss_spawned,"Gauntlet resume")
		game.sim.ended = true
		game.sim.stage_clears = 1
		game._finish()
		check(p.cores == wallet+100 and p.challenge_records.gauntlet.clears == 1 and p.achievement_stats == stats,"Independent settlements")
		game._open_event("gauntlet")
		check(game.sim.tick == 0 and game.sim.stage == 1,"Fresh quick retry")
		game._retire_event("gauntlet")
		game._open_event("weekly",EDGE)
		check(game.sim.challenge.key == new_key and game.sim.tick == 0,"New week")
		game.sim.ended = true
		game.sim.stage_clears = 1
		game._finish()
		check(Events.settle(p,previous).earned == 0 and p.cores == wallet+125,"Duplicate after unrelated settlements")
		for id in Styles.ITEMS:
			var s := Sim.new(200+Styles.ITEMS.keys().find(id),{},id)
			s.mastery_events = 1
			var copy := Sim.new()
			check(copy.restore(s.snapshot()) and copy.mastery_events == 1,"Pending progress restored")
			copy.ended = true
			check(Progress.settle(p,copy).has("livery"),"Complete "+id)
			check(Styles.progress(p,id) == Styles.GOALS[id][1] and not Styles.record(p,copy,"duplicate"),"Capped mastery")
			var frozen: Dictionary = copy.snapshot().duplicate(true)
			if not Styles.equipped(p,id): Styles.toggle(p,id)
			check(copy.snapshot() == frozen,"No cosmetic simulation dependency")
		check(game._save_profile(),"Save awards")
	else:
		check(p.challenge_records.size() == 3 and p.challenge_slots.is_empty(),"Completed flights stay closed")
		for id in Styles.ITEMS:
			check(Styles.equipped(p,id) and p.livery_awards.has("wings_"+id) and Styles.progress(p,id) == Styles.GOALS[id][1],"Mastery restored "+id)
	check(disk.read_save(Services.RUN) == campaign.snapshot(),"Campaign checkpoint unchanged")
	check(p.daily_records == {"2026-12-20":{"best_score":73,"rewarded":true}},"Daily unchanged")
	print("EVENT_RESTART ",phase," ",failures)
	game.queue_free()
	await process_frame
	quit(int(failures>0))
