extends RefCounted
## Stable award IDs. Flight logic never reads this collection.
const ITEMS := {
	"vanguard":["polar","Polar ice","paint","84deff"],
	"kestrel":["comet","Comet tail","trail","ffbb71"],
	"bulwark":["bronze","Burnished bronze","paint","ffbf86"],
	"wraith":["ember","Ember wake","trail","ff7967"],
	"arcwing":["aurora","Aurora crown","victory","caa3ff"],
	"haven":["orchard","Jade bloom","victory","87ffbf"],
	"lancer":["sundog","Sun dog","trail","ffe382"]
}

static func prepare(profile: Dictionary) -> void:
	for key in ["livery_awards","livery_equipped","mastery"]:
		if not profile.get(key) is Dictionary:
			profile[key] = {}

static func award(profile: Dictionary, ship: String, receipt: String) -> bool:
	prepare(profile)
	if not ITEMS.has(ship):
		return false
	var key: String = ITEMS[ship][0]
	if profile.livery_awards.has(key):
		return false
	profile.livery_awards[key] = {"version":1,"ship":ship,"receipt":receipt}
	return true

static func equipped(profile: Dictionary, ship: String) -> bool:
	if not ITEMS.has(ship):
		return false
	var key: String = ITEMS[ship][0]
	return profile.get("livery_awards",{}).has(key) and profile.get("livery_equipped",{}).get(ship) == key

static func toggle(profile: Dictionary, ship: String) -> bool:
	prepare(profile)
	if not ITEMS.has(ship) or not profile.livery_awards.has(ITEMS[ship][0]):
		return false
	if equipped(profile,ship):
		profile.livery_equipped.erase(ship)
	else:
		profile.livery_equipped[ship] = ITEMS[ship][0]
	return true

static func color(ship: String, category: String, enabled: bool, fallback := Color.WHITE) -> Color:
	if enabled and ITEMS.has(ship) and ITEMS[ship][2] == category:
		return Color(ITEMS[ship][3])
	return fallback

static func flourish(canvas: CanvasItem, ship: String, center: Vector2, radius: float) -> void:
	var tint := color(ship,"victory",true)
	var petals := 6 if ship == "haven" else 9
	for i in range(petals):
		var ray := Vector2.from_angle(TAU*i/petals)
		var tip := center + ray*radius
		canvas.draw_polyline(PackedVector2Array([tip-ray.rotated(0.48)*radius*0.25,tip,tip-ray.rotated(-0.48)*radius*0.25]),tint,2,true)
		canvas.draw_circle(center+ray*radius*0.55,2,tint)

# The gold wing insignia overlays the original per-hull style. Count the
# mechanic, never particles or frames. Receipts stop growing at completion.
const GOALS := {
	"vanguard":["Fire a boosted volley after a timed Aegis block",8],
	"kestrel":["Fire the sixth volley during Overdrive",20],
	"bulwark":["Return fire with Deflector",12],
	"wraith":["Split a Seeker volley across distinct targets",100],
	"arcwing":["Send spare Arc jumps back into a surviving target",75],
	"haven":["Intercept shots with two or more Hive drones",30],
	"lancer":["Fire a reversal beam with Prism",12]
}

static func progress(p: Dictionary, ship: String) -> int:
	return int(p.get("mastery",{}).get(ship,{}).get("count",0))

static func record(p: Dictionary, s: RefCounted, receipt: String) -> bool:
	if not s.ended or s.mastery_events <= 0 or s.intro_run or not s.daily_day.is_empty() or not s.challenge.is_empty():
		return false
	var id: String = s.ship_id
	var goal: int = GOALS[id][1]
	var row: Dictionary = p.mastery.get(id,{"count":0,"receipts":{}})
	if row.count >= goal or row.receipts.has(receipt): return false
	row.receipts[receipt] = s.mastery_events
	row.count = mini(goal,row.count+s.mastery_events)
	p.mastery[id] = row
	if row.count < goal: return false
	p.livery_awards["wings_"+id] = {"version":1,"ship":id,"receipt":receipt}
	award(p,id,receipt)
	return true

static func wings(canvas: CanvasItem, center: Vector2, scale: float) -> void:
	for side in [-1,1]:
		var points := PackedVector2Array()
		for point in [Vector2(2,0),Vector2(18,-8),Vector2(13,1),Vector2(3,5)]:
			points.append(center+point*Vector2(side,1)*scale)
		canvas.draw_colored_polygon(points,Color("ffc55c"))
		canvas.draw_line(points[0],points[1],Color("fff7cf"),1.5,true)
