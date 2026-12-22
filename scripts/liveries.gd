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
	for key in ["livery_awards","livery_equipped"]:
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
