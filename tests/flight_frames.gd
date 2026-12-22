extends SceneTree
## Same harness runs against the base checkout and the PR with a real
## pixel-for-point SubViewport. No window stretch or physical display.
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
	for b in buttons:
		var r: Rect2 = b.get_global_rect()
		check(r.size.x >= 44 and r.size.y >= 44 and r.position.y >= game.margin.top and r.end.y <= view.size.y-game.margin.bottom+0.01 and r.position.x >= 0 and r.end.x <= view.size.x+0.01,"Target "+str(r))
		check(not game.field.intersects(r) or b == game.signal_button,"Clear battlefield")
		for other in buttons:
			check(b == other or not r.intersects(other.get_global_rect()),"Buttons overlap")
	for label in game.root.find_children("*","Label",true,false):
		if not label.is_visible_in_tree() or label.text.is_empty() or label.autowrap_mode != TextServer.AUTOWRAP_OFF:
			continue
		var rect: Rect2 = label.get_global_rect()
		var extent: Vector2 = label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size"))
		check(rect.position.x >= -0.5 and rect.end.x <= view.size.x+0.5 and extent.x <= rect.size.x+1 and extent.y <= rect.size.y+1,"Label "+label.text+" "+str(rect))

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
		await render(spec.id)
	for stage in range(1,6):
		game.sim = Sim.new(450)
		game.sim.stage = stage
		game.sim.secret_entered = stage == 5
		game.sim._add_enemy("sniper",Vector2(260,280))
		game.sim.charges = [{"remaining":1.8,"duration":1.8,"source":game.sim.enemies[0].id,"x":game.sim.ship_position(1.8).x}]
		game._process(0.0)
		await render("world-%d" % stage)
	if not baseline:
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
				print("GEOMETRY ",dimensions," ",inset," ",game.field)
	print("FRAME_FAILURES ",failures)
	quit(int(failures>0))
