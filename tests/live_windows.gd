extends "res://tests/tactical_windows.gd"
## Run the real Main loop on the engine clock, without --fixed-fps.
class Flight extends "res://scripts/main.gd":
	var impact_us := 0
	func _process(delta: float) -> void:
		super(delta)
		if impact_us == 0 and sim.beams_fired > 0:
			impact_us = Time.get_ticks_usec()
	func _insets() -> Dictionary:
		return {"top":14.0,"bottom":14.0}
	func _touch_first() -> bool:
		return true

func verify_ink(game: Flight, frame: Image) -> void:
	var zoom := game.field.size.x / 540.0
	for i in game.sim.charges.size():
		var charge: Dictionary = game.sim.charges[i]
		if not game.sim.threatens(charge):
			continue
		var x := clampf(charge.x-48,6,428)
		for box in [Rect2(x,658-i*32,98,28),Rect2(charge.x-36,390,6,190),Rect2(charge.x+30,390,6,190)]:
			var top: Vector2i = Vector2i(game.field.position+box.position*zoom)
			var end: Vector2i = Vector2i(game.field.position+box.end*zoom)
			var ink := 0
			for y in range(top.y,end.y):
				for u in range(top.x,end.x):
					var pixel := frame.get_pixel(u,y)
					if pixel.r > 0.72 and pixel.r > pixel.g+0.32:
						ink += 1
			check(ink>=12,"First rendered warning "+str(box)+" ink "+str(ink))
		return
	check(false,"Missing dangerous lane")

func run() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(390,844)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var game := Flight.new()
	game.services = Memory.new()
	view.add_child(game)
	game.set_process(false)
	game.profile.beam_tutorial_seen = true
	game.sound.enabled = false
	game.sound.music_enabled = false
	for source in [1,2,3,4,"sniper","void_lancer"]:
		for speed in [0.5,1.0,2.0,3.0]:
			if source is int:
				game.sim = battle(source)
			else:
				game.sim = Sim.new(624)
				game.sim.stage = 4 if source=="void_lancer" else 2
				game.sim._add_enemy(source,Vector2(230,170))
				game.sim.enemies[0].hp = 100000
				game.sim.heavy_ready_at = 0
				game.sim.upgrades.pulse = 0
				game.sim.upgrades.seeker = 0
			game._start_flight(false)
			game.game_speed = speed
			game.impact_us = 0
			game.set_process(true)
			var start := 0
			var deadline := Time.get_ticks_usec()+15000000
			while game.impact_us == 0 and Time.get_ticks_usec()<deadline:
				await RenderingServer.frame_post_draw
				if start == 0 and game.sim.beam_danger():
					start = Time.get_ticks_usec()
					verify_ink(game,view.get_texture().get_image())
					check(game._combat_speed()==minf(speed,1.0) and game.mode=="playing","Actionable clock")
					check(game.ability_a.is_visible_in_tree() and not game.ability_a.disabled,"Defense available")
			game.set_process(false)
			var seconds := (game.impact_us-start)/1e6
			print("WALL_WINDOW ",source," ",speed," ",seconds)
			check(start>0 and seconds>=0.8 and game._combat_speed()==speed,"Wall clock or restoration "+str(source))
	view.queue_free()
	await process_frame
	print("WALL_FAILURES ",failures)
	quit(int(failures>0))
