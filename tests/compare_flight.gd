extends SceneTree
## Compare the same seed and tick across the two unscaled SubViewport captures.
const Sim = preload("res://scripts/simulation.gd")
const SHIPS = preload("res://scripts/catalog.gd").SHIPS
var failures := 0
func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)

func _initialize() -> void:
	var counts := {}
	for revision in ["base","current"]:
		var scale_factor := (589.0 if revision=="base" else 650.0)/960.0
		var offset := Vector2((390-540*scale_factor)/2,113 if revision=="base" else 92)
		var path: String = "/tmp/starrun-visuals/"+revision+"/"
		for spec in SHIPS:
			var frame := Image.load_from_file(path+spec.id+".png")
			var s := Sim.new(450,{},spec.id)
			var center := Vector2i(offset+s.ship_position()*scale_factor)
			var pixels := 0
			for y in range(center.y-40,center.y+40):
				for x in range(center.x-40,center.x+40):
					pixels += int(frame.get_pixel(x,y).v > 0.65)
			print("SHIP_PIXELS ",revision," ",spec.id," ",pixels)
			check(pixels>0 and pixels>counts.get(spec.id,0),"Visible hull increase "+spec.id)
			counts[spec.id] = pixels
		for stage in range(1,6):
			var frame := Image.load_from_file(path+"world-%d.png"%stage)
			var sim := Sim.new(450)
			sim.stage = stage
			var predicted := sim.ship_position(1.8).x
			var boundaries := []
			for sign_x in [-1,1]:
				var x := floori(offset.x+(predicted+33*sign_x)*scale_factor)
				var matches := 0
				for y in range(155,620):
					for u in range(x-1,x+2):
						var c := frame.get_pixel(u,y)
						if c.r>0.84 and c.g<0.61 and c.b<0.66:
							matches += 1
							break
				boundaries.append(matches)
				check(matches>=100,"Beam edge at collision boundary")
			var light := 0.0
			var area := 0
			for y in range(220,500,2):
				for x in range(50,325,2):
					light += frame.get_pixel(x,y).get_luminance()
					area += 1
			print("WORLD_PIXELS ",revision," ",stage," boundaries ",boundaries," mean ",snappedf(light/area,0.001))
			check(light/area < 0.30,"Background below live threat")
	print("COMPARISON_FAILURES ",failures)
	quit(int(failures>0))
