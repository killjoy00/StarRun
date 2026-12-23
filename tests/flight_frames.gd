extends SceneTree
## Same harness runs against the base checkout and the PR with a real
## pixel-for-point SubViewport. No window stretch or physical display.
const Bounds = preload("res://tests/text_bounds.gd")
const Sim = preload("res://scripts/simulation.gd")
const Catalog = preload("res://scripts/catalog.gd")
class Canvas extends "res://scripts/main.gd":
	var margin := {"top":14.0,"bottom":14.0}
	func _insets() -> Dictionary:
		return margin
	func _touch_first() -> bool:
		return true
class Memory extends "res://scripts/platform_services.gd":
	var values := {}
	func write_atomic(path: String, value: Dictionary) -> bool:
		values[path] = value.duplicate(true)
		return true
	func read_save(path: String) -> Dictionary:
		return values.get(path, {})
	func delete_run() -> void:
		values.erase(RUN)

var failures := 0
var view := SubViewport.new()
var game := Canvas.new()
var baseline := false
var folder := "/tmp/starrun-visuals/current"
func _initialize() -> void:
	baseline = "--baseline" in OS.get_cmdline_user_args()
	if baseline:
		folder = "/tmp/starrun-visuals/base"
	DirAccess.make_dir_recursive_absolute(folder)
	call_deferred("run")

func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		push_error(str(view.size) + " " + why)

func render(tag: String) -> void:
	game.world.queue_redraw()
	game.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := view.get_texture().get_image()
	check(frame.get_size() == view.size,"Canvas pixel size")
	check(frame.save_png(folder.path_join(tag+".png")) == OK,"Write capture")
	for corner in [Vector2i.ZERO,Vector2i(view.size.x-1,0),Vector2i(0,view.size.y-1),view.size-Vector2i.ONE]:
		var pixel := frame.get_pixelv(corner)
		check(pixel.a == 1.0 and pixel.v > 0.02,"Edge coverage")
	var path: Vector2 = game.sim.ship_position(game.sim.time+1.8)
	var expected: Vector2 = game.field.position + path * game.field.size.x/540.0
	check((game.world.get_global_transform_with_canvas()*path).distance_to(expected)<0.01,"Projected hit transform")

func controls() -> void:
	var buttons := [game.pause_button,game.speed_button,game.build_button]
	for button in game.ability_buttons.values():
		if button.visible:
			buttons.append(button)
	if game.signal_button.visible:
		buttons.append(game.signal_button)
	if game.intro_popup_buttons.is_visible_in_tree():
		buttons.append_array([game.intro_popup_aegis,game.intro_continue])
	for b in buttons:
		check(Bounds.fits(b),"HUD button "+b.text)
		var r: Rect2 = b.get_global_rect()
		check(r.size.x >= 44 and r.size.y >= 44 and r.position.y >= game.margin.top and r.end.y <= view.size.y-game.margin.bottom+0.01 and r.position.x >= 0 and r.end.x <= view.size.x+0.01,"Target "+str(r))
		check(not game.field.intersects(r) or b in [game.signal_button,game.intro_popup_aegis,game.intro_continue],"Clear battlefield")
		for other in buttons:
			check(b == other or not r.intersects(other.get_global_rect()),"Buttons overlap")
	for label in game.root.find_children("*","Label",true,false):
		if not label.is_visible_in_tree() or label.text.is_empty():
			continue
		var rect: Rect2 = label.get_global_rect()
		check(Rect2(Vector2.ZERO,view.size).grow(0.5).encloses(rect) and Bounds.fits(label),"Label "+label.text+" "+str(rect))

func check_page(page: String) -> void:
	await process_frame
	await process_frame
	var targets := []
	var viewport_bounds := Rect2(Vector2.ZERO,view.size)
	for node in game.overlay.find_children("*","Control",true,false):
		if not node.is_visible_in_tree() or not (node is Button or node is Label):
			continue
		var rect: Rect2 = node.get_global_rect()
		var parent: Node = node.get_parent()
		var scroll: ScrollContainer
		while parent != null and parent != game.overlay:
			if parent is ScrollContainer:
				scroll = parent
				break
			parent = parent.get_parent()
		var shown := rect
		if scroll != null:
			shown = rect.intersection(scroll.get_global_rect())
		if node is Button and not node.disabled:
			check(rect.size.x>=44 and rect.size.y>=44,page+" small "+node.text+" "+str(rect))
			check(rect.position.x>=-1 and rect.end.x<=view.size.x+1,page+" horizontal "+node.text)
			if scroll != null:
				var limit: float = scroll.get_v_scroll_bar().max_value-scroll.get_v_scroll_bar().page
				check(scroll.size.y>=44 and rect.position.y-limit < scroll.get_global_rect().end.y,page+" unreachable "+node.text)
			else:
				check(rect.position.y>=game.margin.top-1 and rect.end.y<=view.size.y-game.margin.bottom+1,page+" vertical "+node.text+" "+str(rect))
			if shown.has_area():
				for other in targets:
					check(not other.intersects(shown),page+" overlap "+node.text)
				targets.append(shown)
		check(Bounds.fits(node),page+" clipped "+node.text+" "+str(rect.size))
		if not shown.has_area():
			continue
		check(viewport_bounds.grow(1).encloses(shown),page+" offscreen "+node.text+" "+str(shown))
	check(not targets.is_empty() or page=="boss",page+" no action")

func tap_title(prefix: String) -> void:
	for b in game.overlay.find_children("*","Button",true,false):
		if b.text.begins_with(prefix) and b.is_visible_in_tree() and not b.disabled:
			for down in [true,false]:
				var event := InputEventMouseButton.new()
				event.button_index = MOUSE_BUTTON_LEFT
				event.position = b.get_global_rect().get_center()
				event.pressed = down
				view.push_input(event,true)
			await process_frame
			check(game.mode == "playing" and game.flight_started,"Single tap "+prefix+" -> "+game.mode)
			return
	check(false,"Missing "+prefix)

func pages() -> void:
	game._show_pause()
	await check_page("pause")
	game._toggle_pause()
	game._show_beam_tutorial()
	await check_page("tutorial")
	game._clear_overlay()
	game.mode = "playing"
	game._show_signal()
	await check_page("signal")
	game.sim.stage = 2
	game.sim.merchant_state = "signal"
	game._show_merchant_signal()
	await check_page("merchant")
	game.sim.merchant_state = ""
	game.sim.signal_status = ""
	game.sim._spawn_boss()
	game._show_boss_intro()
	await check_page("boss")
	game.services.write_atomic(game.Services.RUN,Sim.new(108,{},"wraith","hunter").snapshot())
	game._show_menu()
	await check_page("resume")
	check(game.overlay.find_child("SelectedShipArt",true,false).ship_id=="wraith","Saved hull on title")
	check(game.overlay.find_child("SelectedPilotPortrait",true,false).pilot_id=="hunter","Saved pilot on title")
	check(game.overlay.find_children("*","Button",true,false).any(func(b): return b.text.begins_with("Resume") and not b.disabled),"Resume action")
	await tap_title("Resume")
	check(game.sim.ship_id=="wraith" and game.sim.pilot_id=="hunter","Resume inherited saved flight")
	game.services.delete_run()
	game.profile.intro_status = "complete"
	game._show_menu()
	await check_page("menu")
	check(game.overlay.find_child("SelectedShipArt",true,false).ship_id==game.profile.ship,"Restore selected hull")
	check(game.overlay.find_children("*","Button",true,false).any(func(b): return b.text=="Launch" and not b.disabled),"Launch action")
	await tap_title("Launch")
	check(game.sim.ship_id==game.profile.ship,"Launch selected ship")
	game._show_menu()
	game._loadout_tab("Style")
	await check_page("styles")
	game._clear_overlay()
	game.services.delete_run()
	game._new_intro_run(true)
	game.sim.intro_aegis_prompt = true
	game._show_intro_aegis()
	game._process(0)
	await process_frame
	await process_frame
	check(game.intro_popup_buttons.is_visible_in_tree(),"First Flight actions")
	controls()
	game._continue_intro_aegis()
	game.services.delete_run()
	game.sim = Sim.new(501)
	game._layout()
	game._process(0)

func run() -> void:
	view.size = Vector2i(390,844)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	game.services = Memory.new()
	view.add_child(game)
	game.set_process(false)
	game.world.set_process(false)
	game.sound.enabled = false
	game.sound.music_enabled = false
	game._clear_overlay()
	game.mode = "playing"
	game.flight_started = true
	game.visual_time = 12.0
	game.sim = Sim.new(450)
	game._layout()
	game._process(0.0)
	await process_frame
	var field: Rect2 = game.field
	var coverage := field.get_area() / float(view.size.x*view.size.y)
	print("BATTLEFIELD ",field," area ",field.get_area()," fraction ",coverage)
	if not baseline:
		check(coverage >= 0.70,"Battlefield coverage")
	for spec in Catalog.SHIPS:
		game.sim = Sim.new(450,{},spec.id)
		game._process(0.0)
		if DisplayServer.get_name()!="headless": await render(spec.id)
	for stage in range(1,6):
		game.sim = Sim.new(450)
		game.sim.stage = stage
		game.sim.secret_entered = stage == 5
		game.sim._add_enemy("sniper",Vector2(260,280))
		game.sim.charges = [{"remaining":1.8,"duration":1.8,"source":game.sim.enemies[0].id,"x":game.sim.ship_position(1.8).x}]
		game._process(0.0)
		if DisplayServer.get_name()!="headless": await render("world-%d" % stage)
	if not baseline:
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var probe := Label.new()
		probe.clip_text = true
		probe.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		probe.text = "A long label which must be detected"
		view.add_child(probe)
		probe.size = Vector2(52,24)
		check(not Bounds.fits(probe),"Detect ellipsis")
		probe.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		probe.max_lines_visible = 1
		probe.size = Vector2(52,24)
		check(not Bounds.fits(probe),"Detect truncated wrap")
		probe.queue_free()
		for dimensions in [Vector2i(320,568),Vector2i(375,667),Vector2i(390,844),Vector2i(430,932),Vector2i(768,1024),Vector2i(1024,1366)]:
			view.size = dimensions
			for inset in [{"top":14.0,"bottom":14.0},{"top":59.0,"bottom":34.0}]:
				game.margin = inset
				game.sim = Sim.new(501)
				game._layout()
				var first := game.ability_a.position
				for id in ["aegis","overdrive","shieldstorm","guard_drones"]:
					if id != "aegis":
						game.sim.active_slots.append(id)
					game.sim.upgrades[id] = 5
					game.sim.cooldowns[id] = 2.2
					game._process(0)
					await process_frame
					check(game.ability_a.position == first,"Slot moved")
					check(game.ability_buttons.values().filter(func(b): return b.visible).size() == game.sim.active_slots.size(),"Empty slot visibility")
					controls()
				game.sim.signal_status = "offer"
				game._process(0)
				controls()
				check(is_equal_approx(game.field.size.aspect(),540.0/960.0),"Aspect")
				game.sim.effects = [{"kind":"explosion","p":Vector2(270,415),"life":0.42,"max_life":0.5,"born":0}]
				game.profile.reduced = true
				game._process(0)
				check(game.world.position == Vector2.ZERO,"Calmer visuals prevent shake")
				game.profile.reduced = false
				await pages()
				print("GEOMETRY ",dimensions," ",inset," ",game.field)
	view.queue_free()
	await process_frame
	print("FRAME_FAILURES ",failures)
	quit(int(failures>0))
