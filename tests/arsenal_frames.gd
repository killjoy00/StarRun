extends SceneTree
const Sim = preload("res://scripts/simulation.gd")
const Field = preload("res://scripts/playfield.gd")
const Art = preload("res://scripts/arsenal_art.gd")
const Fusion = preload("res://scripts/fusion_art.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Styles = preload("res://scripts/liveries.gd")
const OUT := "/tmp/starrun-visuals/arsenal/"
class Fixture extends Node:
	var sim: RefCounted
	var profile := {"reduced":false}
	var visual_time := 9.0
	var mode := "playing"
	var banner_clock := 0.0
	var stage_clear_clock := 0.76
	var banner_text := ""
var view := SubViewport.new()
var host := Fixture.new()
var field := Field.new()
var failures := 0

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)

func frame(name: String = "") -> Image:
	field.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	if not name.is_empty():
		check(image.save_png(OUT+name+".png") == OK,"Capture "+name)
	for k in Field.CAPS:
		check(field.used.get(k,0) <= Field.CAPS[k],"Budget "+k)
	return image

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	call_deferred("run")

func load_weapon(weapon: String, rank: int) -> void:
	var s := Sim.new(903)
	s.stage = 2
	s.build_choices_active = true
	s.upgrades[weapon] = rank
	var pos := Vector2(270,420)
	if weapon in ["pulse","seeker"]:
		s.shots = [{"weapon":weapon,"p":pos,"v":Vector2.UP*650}]
	else:
		s.effects = [{"kind":weapon,"p":Vector2(270,500),"to":Vector2(270,350),"life":0.2,"max_life":0.3,"born":0}]
	host.sim = s

func mask(image: Image, empty: Image, center := 270) -> int:
	# Compare changed pixel occupancy. A simple tint swap cannot add rails.
	var n := 0
	for y in range(315,530):
		for x in range(maxi(0,center-90),mini(540,center+90)):
			if image.get_pixel(x,y) != empty.get_pixel(x,y):
				n += 1
	return n

func weapons() -> void:
	for reduced in [false,true]:
		host.profile.reduced = reduced
		load_weapon("pulse",1)
		host.sim.shots.clear()
		var empty := await frame()
		var max_frames := {}
		for weapon in ["pulse","seeker","arc","lance"]:
			var counts := []
			for rank in [1,5,10]:
				load_weapon(weapon,rank)
				var image := await frame("%s-%d-%s"%[weapon,rank,reduced])
				counts.append(mask(image,empty))
				if rank == 10:
					max_frames[weapon] = image
			print("TIER_MASK ",weapon," ",reduced," ",counts)
			check(counts[0]>0 and counts[1]>counts[0] and counts[2]>counts[1],"Tier geometry "+weapon)
			load_weapon(weapon,4)
			var s: RefCounted = host.sim
			s.cards = s.content.cards.filter(func(c): return c.id == weapon)
			check(s.choose_card(0) and s.upgrades[weapon]>5 and Art.tier(s.upgrades[weapon])==2,"Cross rank 5")
			for evolution in s.content.weapon_evolutions[weapon]:
				load_weapon(weapon,10)
				host.sim.weapon_evolutions[weapon] = evolution.id
				check(Art.MARKS.has(evolution.id) and host.sim.evolution_id(weapon)==evolution.id,"Mapped "+evolution.id)
				var marked := await frame("%s-%s"%[evolution.id,reduced])
				check(mask(marked,max_frames[weapon])>5,"Visible evolution "+evolution.id)
		for mut in Catalog.MUTATIONS:
			load_weapon(mut.requires,10)
			check(Art.MARKS.has(mut.id) and host.sim._install_mutation(mut.id),"Mapped "+mut.id)
			var marked := await frame("%s-%s"%[mut.id,reduced])
			check(mask(marked,max_frames[mut.requires])>5,"Visible mutation "+mut.id)
		for fusion in host.sim.content.fusions:
			var s := Sim.new(119)
			host.sim = s
			s.active_slots = [fusion.id]
			s.upgrades[fusion.id] = 5
			s.cooldowns[fusion.id] = 0
			check(Fusion.PALETTES.has(fusion.id) and s.activate(fusion.id) and s.effects.any(func(e): return e.kind=="fusion-cast"),"Cast "+fusion.id)
			await frame("%s-%s"%[fusion.id,reduced])

func bosses() -> void:
	for stage in range(1,5):
		for mode in ["full","low","reduced"]:
			var s := Sim.new(24)
			host.sim = s
			host.mode = "playing"
			host.profile.reduced = mode=="reduced"
			field.detail = 0 if mode=="low" else 2
			s.stage = stage
			s._spawn_boss()
			var core: Dictionary = s._boss_core()
			core.erase("arrive_y")
			core.p = Vector2(270,198)
			for e in s.enemies:
				if e.kind == "boss_module":
					e.p = core.p+e.offset
			var prefix := "boss-%d-%s-"%[stage,mode]
			await frame(prefix+"intact")
			if s.enemies.size()>1:
				var before: int = s._alive_modules()
				s._damage_enemy(s.enemies[1],1e9,"nova")
				check(s._alive_modules()==before-1,"Module removed")
			core.hp = core.max_hp*0.58
			await frame(prefix+"damaged")
			for i in range(3):
				for e in s.enemies.duplicate():
					if e.kind=="boss_module" and e.hp>0:
						s._damage_enemy(e,1e9,"nova")
				if stage>=3 and s.late_boss_phase<2:
					s._damage_enemy(core,1e9,"nova")
			core.hp = core.max_hp*0.18
			await frame(prefix+"critical")
			s._damage_enemy(core,1e9,"nova")
			var snapshot := s.snapshot()
			host.mode = "stage_clear"
			await frame(prefix+"destroyed")
			var resumed := Sim.new()
			check(s.stage_transition_queued and resumed.restore(snapshot) and resumed.snapshot()==snapshot and snapshot==s.snapshot(),"Ceremony has no state changes "+prefix)
			check(resumed.payout()==s.payout(),"No replay payout")
	host.mode = "playing"

func saturation() -> void:
	for mode in ["full","low","reduced"]:
		host.mode = "playing"
		host.profile = {"reduced":mode=="reduced"}
		field.detail = 0 if mode=="low" else 2
		var s := Sim.new(314)
		host.sim = s
		var x := roundi(s.ship_position(1.8).x)
		s.charges = [{"x":x,"duration":1.8,"remaining":1.8}]
		s.bullets = [{"kind":"chaff","p":Vector2(x,425),"v":Vector2.DOWN}]
		var clean := await frame("warning-clear-"+mode)
		for i in range(100):
			var pos := Vector2(x+(i%5-2)*14,420 if i%2 else 672)
			s.shots.append({"weapon":"seeker","v":Vector2.UP*650,"p":pos})
			s.effects.append({"kind":"explosion","victim":"sniper","p":pos,"born":i,"life":0.2,"max_life":0.5})
		var busy := await frame("warning-dense-"+mode)
		print("PEAK ",mode," ",field.used)
		for k in Field.CAPS:
			var cap: int = Field.CAPS[k] if mode=="full" else (36 if k=="particles" else 0)
			check(field.used.get(k,0)==cap,"Reach exact "+mode+" "+k+" cap")
		for region in [Rect2i(x-3,422,6,6),Rect2i(x-47,659,95,26),Rect2i(x-34,421,2,9),Rect2i(x+32,421,2,9)]:
			var same := 0
			var bright := 0
			for y in range(region.position.y,region.end.y):
				for u in range(region.position.x,region.end.x):
					var px := busy.get_pixel(u,y)
					if px == clean.get_pixel(u,y):
						same += 1
					if px.r>0.8:
						bright += 1
			check(same>=region.get_area()*0.95 and bright>=8,"Protected threat pixels "+str(region)+" "+str([same,bright]))
		check(mask(busy,clean,x)>120,"Nonempty saturation scene")

func liveries() -> void:
	field.detail = 2
	for id in Styles.ITEMS:
		var s := Sim.new(699,{},id)
		var plain := Sim.new(699,{},id)
		host.sim = s
		host.mode = "stage_clear" if Styles.ITEMS[id][2]=="victory" else "playing"
		host.profile = {"reduced":false}
		var before := await frame("stock-"+id)
		check(Styles.award(host.profile,id,"flight") and Styles.toggle(host.profile,id),"Equip "+id)
		var after := await frame("earned-"+id)
		check(before.get_data()!=after.get_data(),"Rendered style "+id)
		for i in range(180):
			if i == 30:
				s.activate(s.active_slots[0])
				plain.activate(plain.active_slots[0])
			s.step()
			plain.step()
		check(s.snapshot()==plain.snapshot(),"Equipped gameplay and RNG "+id)
	host.mode = "playing"

func trigger(id: String, rank: int) -> RefCounted:
	var s := Sim.new(119,{},id)
	s._add_enemy("drone",Vector2(270,310))
	s.enemies[0].hp = 5000
	s.enemies[0].max_hp = 5000
	for weapon in ["pulse","seeker","lance","arc"]:
		s.upgrades[weapon] = 0
	var ability: String = {"vanguard":"aegis","kestrel":"overdrive","bulwark":"deflector","lancer":"prism"}.get(id,"")
	if not ability.is_empty():
		s.active_slots = [ability]
		s.upgrades[ability] = rank
		if id in ["bulwark","lancer"]:
			s.upgrades.lance = rank if id=="lancer" else 0
			s.bullets = [{"p":s.ship_position(),"v":Vector2.DOWN,"damage":160.0,"kind":"chaff"}]
		check(s.activate(ability),"Signature cast "+id)
	match id:
		"vanguard","kestrel":
			s.upgrades.pulse = 1
			if id=="vanguard":
				s._hit(10,"heavy","boss")
			for i in (6 if id=="kestrel" else 1):
				s.pulse_timer = 0
				s._update_weapons()
		"wraith","arcwing":
			s.upgrades["arc" if id=="arcwing" else "seeker"] = rank
			s._update_weapons()
		"haven":
			s.upgrades.mend = 1
			s.upgrades.guard_drones = int(rank>1)
			s.bullets = [{"p":s.ship_position(),"damage":5.0,"kind":"chaff"}]
			s._hive_screen(s.hive_count())
	return s

func signatures() -> void:
	field.detail = 2
	for id in Art.SIGNS:
		var base := trigger(id,1)
		var s := trigger(id,5)
		match id:
			"vanguard","kestrel","bulwark":
				check(s.shots.back().damage>base.shots.back().damage,"Volley rank "+id)
			"wraith":
				check(s.shots.size()==3 and base.shots.size()==2,"Single target extra tube")
			"arcwing":
				check(s.damage_dealt.return_arc>base.damage_dealt.return_arc,"Spare jumps scale")
			"lancer":
				check(s.damage_dealt.reversal>base.damage_dealt.reversal,"Pierce scales")
			"haven":
				check(s.signature.screen<base.signature.screen,"Drone recharge improves")
		host.sim = s
		var cues: Array = s.effects.filter(func(e): return e.kind=="signature")
		check(cues.size()==(2 if id=="vanguard" else 1) and cues.all(func(e): return e.hull==id),"Signature "+id)
		if cues.is_empty():
			continue
		var p: Vector2 = cues[0].p
		var center := Vector2i(clampi(roundi(p.x),80,460),clampi(roundi(p.y)-62,136,850))
		for reduced in [false,true]:
			host.profile = {"reduced":reduced}
			var with_cue := await frame("signature-%s-%s"%[id,reduced])
			for cue in cues:
				s.effects.erase(cue)
			if cues.size()>1:
				s.effects.append(cues.back())
				var single := await frame()
				check(single.get_data()==with_cue.get_data(),"Simultaneous cues render once")
				s.effects.erase(cues.back())
			var plain := await frame()
			s.effects.append_array(cues)
			var count := 0
			for x in range(center.x-80,center.x+80):
				for y in range(center.y-20,center.y+2):
					if with_cue.get_pixel(x,y)!=plain.get_pixel(x,y):
						count += 1
			check(count>60,"Visible signature text "+id)
			print("SIGNATURE_PIXELS ",id," ",reduced," ",count)

func acceleration() -> void:
	# Equal intervals at 650 units/sec. Track the outer fins independently
	# from the fixed guidance tip and the exhaust.
	load_weapon("seeker",5)
	var s: RefCounted = host.sim
	var rail: Vector2 = s.ship_position()+Vector2(0,-34).rotated(clampf(s.ship_velocity().x*0.004,-0.32,0.32))
	var shot: Dictionary = s.shots.pop_back()
	host.profile = {"reduced":true}
	var plain := await frame()
	s.shots.append(shot)
	var fins := []
	for travel in [16,32,48,96]:
		shot.p = rail+Vector2.UP*travel
		var state: Dictionary = s.snapshot()
		var image := await frame("seeker-launch-%d"%travel)
		check(s.snapshot()==state,"Render preserves guidance")
		var x := roundi(rail.x)+6
		var y := floori(shot.p.y)
		var first := -1
		for row in range(y,y+40):
			if image.get_pixel(x,row)!=plain.get_pixel(x,row):
				first = row
				break
		check(first>=y and image.get_pixel(roundi(rail.x),y+1)!=plain.get_pixel(roundi(rail.x),y+1),"Guidance and booster visible "+str(travel))
		fins.append(first)
	print("BOOSTER_ROWS ",fins)
	check(fins[0]>fins[1] and fins[1]-fins[2]>fins[0]-fins[1] and absf(fins[3]-rail.y+96-7)<3,"Accelerating booster and final alignment")

func stress() -> void:
	var reference := {}
	for mode in ["full","low","reduced","disabled"]:
		var s := Sim.new(343)
		host.sim = s
		host.profile = {"reduced":mode=="reduced"}
		if mode=="full":
			Styles.award(host.profile,s.ship_id,"fixture")
			Styles.toggle(host.profile,s.ship_id)
		field.detail = 0 if mode=="low" else 2
		if mode=="disabled":
			# No renderer in this control. No particles, weapon art, banners
			# or cached feedback can execute, even outside the FX pass.
			host.remove_child(field)
			check(not field.is_inside_tree(),"Renderer detached")
		s.stage = 4
		s._spawn_boss()
		s.max_hull = 1e8
		s.hull = s.max_hull
		for e in s.enemies:
			e.hp = 1e8
			e.max_hp = e.hp
		for gun in ["pulse","seeker","arc","lance"]:
			s.upgrades[gun] = 10
		for i in range(3600):
			if i % 60 == 0:
				for j in range(18):
					s.effects.append({"kind":"explosion","victim":"drone","p":Vector2(200+j*7,420),"born":s.tick,"life":0.42,"max_life":0.5})
			if i % 900 == 0:
				s.activate("aegis")
			s.step()
			if i%60 == 0 and mode!="disabled":
				field._process(0.0)
				await frame()
				if mode=="reduced" or mode=="low":
					check(field.used.get("flashes",0)==0,"No flashes")
			check(s.effects.size()<250,"Bounded combat events")
		check(s.tick==3600 and s.effects.all(func(e): return e.life>0 and e.born>3400),"Expired events released")
		if mode=="full":
			reference = s.snapshot()
		check(s.snapshot()==reference and s.rng.state==reference.rng,"Same state, input and RNG "+mode)
		print("STRESS ",mode," ",s.tick," ticks")
	host.add_child(field)

func run() -> void:
	view.size = Vector2i(540,960)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.add_child(host)
	field.host = host
	host.sim = Sim.new(903)
	host.add_child(field)
	field.set_process(false)
	for i in range(110):
		field.sample_frame(0.04)
	check(field.detail==0,"Reduce under sustained load")
	for i in range(380):
		field.sample_frame(1.0/60)
	check(field.detail==1,"Restore one tier")
	for i in range(380):
		field.sample_frame(1.0/60)
	check(field.detail==2,"Restore full")
	await liveries()
	await acceleration()
	await signatures()
	await weapons()
	await bosses()
	await saturation()
	await stress()
	view.queue_free()
	await process_frame
	print("ARSENAL_FAILURES ",failures)
	quit(int(failures>0))
