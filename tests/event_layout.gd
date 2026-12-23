extends "res://tests/layout_fuzz.gd"

func _run() -> void:
	for size in SIZES:
		root.size = size
		await process_frame
		var game := Main.new()
		game.services = MemoryServices.new()
		root.add_child(game)
		game.set_process(false)
		game.world.set_process(false)
		game.sound.enabled = false
		game.sound.music_enabled = false
		game._layout()
		await _settle()
		_scan(game,"menu "+str(size))
		if game.find_child("Events", true, false) == null: failures += 1
		game._show_challenges()
		await _settle()
		_scan(game,"events "+str(size))
		game._open_event("weekly",1700000000)
		game._show_pause()
		game._show_challenges()
		await _settle()
		_scan(game,"rollover "+str(size))
		game._open_event("gauntlet")
		game.sim.stage_clears = 1
		game.sim.stage_transition_queued = true
		game._show_stage_clear()
		game.stage_clear_clock = 2.0
		game._begin_warp()
		game._complete_warp()
		await _settle()
		_scan(game,"refit "+str(size))
		game._take_refit(1)
		if game.mode != "build_choice": failures += 1
		await _settle()
		_scan(game,"refit evolutions "+str(size))
		game.sim.ended = true
		game._finish()
		await _settle()
		_scan(game,"event result "+str(size))
		game._show_menu()
		game._loadout_tab("Style")
		await _settle()
		_scan(game,"mastery "+str(size))
		game.queue_free()
		await process_frame
	print("EVENT_LAYOUT ",checks," failures ",failures)
	quit(int(failures>0))
