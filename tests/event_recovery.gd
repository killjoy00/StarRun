extends SceneTree
const Main = preload("res://scripts/main.gd")
const Events = preload("res://scripts/challenges.gd")
const Sim = preload("res://scripts/simulation.gd")
const Progress = preload("res://scripts/meta_progress.gd")

class Storage extends "res://scripts/platform_services.gd":
	var store := {}
	var refuse_settlement := false
	func write_atomic(path: String, value: Dictionary) -> bool:
		if refuse_settlement and path == PROFILE and value.get("challenge_slots",{}).is_empty():
			return false
		store[path] = value.duplicate(true)
		return true
	func read_save(path: String) -> Dictionary:
		return store.get(path,{}).duplicate(true)
	func delete_run() -> void:
		store.erase(RUN)

var failures := 0
var disk := Storage.new()

func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		push_error(why)

func scene() -> Node:
	var game := Main.new()
	game.services = disk
	root.add_child(game)
	game.set_process(false)
	game.world.set_process(false)
	game.sound.enabled = false
	game.sound.music_enabled = false
	return game

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game := scene()
	game._new_daily_run()
	game.sim.step()
	game._show_pause()
	var checkpoint: Dictionary = disk.read_save(disk.RUN)
	var daily: Dictionary = game.profile.daily_records.duplicate(true)
	var bank: int = game.profile.cores
	for kind in ["weekly","gauntlet"]:
		game._show_challenges()
		game._open_event(kind)
		game.sim.stage_clears = 1
		game.sim.ended = true
		disk.refuse_settlement = true
		game._finish()
		check(game.challenge_result.is_empty() and game.profile.cores == bank,"Failed write banks nothing")
		check(disk.read_save(disk.PROFILE).challenge_slots[kind].ended,"Recoverable terminal checkpoint")
		game.queue_free()
		await process_frame
		disk.refuse_settlement = false
		game = scene()
		game._open_event(kind)
		var payment := 25 if kind == "weekly" else 50
		bank += payment
		check(game.challenge_result.earned == payment and game.profile.cores == bank,"Recovered one settlement")
		game._finish()
		check(game.profile.cores == bank and disk.read_save(disk.PROFILE).challenge_slots.is_empty(),"Repeat callback")
		game._open_event(kind)
		game.sim.stage_clears = 1
		game.sim.ended = true
		game._finish()
		check(game.challenge_result.earned == 0 and game.profile.cores == bank,"Rematch cannot farm")
		game._open_event(kind)
		game.sim.stage_clears = 4
		game.sim.ended = true
		game.sim.won = true
		game._finish()
		bank += 3*payment
		check(game.challenge_result.earned == 3*payment and game.profile.cores == bank,"Only new milestones pay")
		check(game.profile.daily_records == daily and disk.read_save(disk.RUN) == checkpoint,"Suspended Daily unaffected")
	game._resume_run()
	check(game.sim.snapshot() == checkpoint,"Daily restores exactly")
	game._show_menu()
	game._new_run()
	var s: RefCounted = game.sim
	s.stage = 2
	s.upgrades.pulse = 1
	s.cards = [s.content.cards.filter(func(c): return c.id == "pulse")[0]]
	check(not s.auto_rank,"Manual by default")
	game._combat_draft()
	check(game.mode == "cards" and s.upgrades.pulse == 1,"Manual draft still pauses")
	game.mode = "playing"
	game._show_build()
	game._toggle_auto_rank()
	game._show_menu()
	game._resume_run()
	s = game.sim
	check(s.auto_rank and game.mode == "cards","Flight preference persists and a suspended draft stays visible")
	game.mode = "playing"
	game._combat_draft()
	check(s.cards.is_empty() and game.mode == "playing" and s.upgrades.pulse == 4,"Real rank installed, no interruption")
	s.cards = [s.content.cards.filter(func(c): return c.id == "pulse")[0]]
	check(s.repeat_rank_index() == -1,"Protect evolution")
	s.upgrades.pulse = 1
	for id in ["nova","piercing_pulse","repair"]:
		s.cards.append({"id":id,"tag":"ABILITY" if id=="nova" else ("MUTATION" if id=="piercing_pulse" else "RECOVERY")})
		check(s.repeat_rank_index() == -1,"Manual "+id)
		s.cards.pop_back()
	s.hull = 1
	check(s.repeat_rank_index() == -1,"Low hull")
	s.hull = s.max_hull
	s.smuggler_draft_open = true
	check(s.repeat_rank_index() == -1,"Protected destination")
	s.smuggler_draft_open = false
	s.daily_day = "2026-12-23"
	check(s.repeat_rank_index() == -1,"Daily remains manual")
	game.queue_free()
	await process_frame
	print("EVENT_RECOVERY ",failures)
	quit(int(failures>0))
