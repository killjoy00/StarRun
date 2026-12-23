extends RefCounted
## Stateless geometry. The shot nose and both discharge endpoints are
## always the simulation coordinates, including when exhaust accelerates.
const MARKS := {
	"piercing_pulse":1,"ricochet_pulse":2,"split_seeker":3,"breach_seeker":4,
	"arc_reactor":5,"grounding_arc":6,"refracting_lance":7,"capacitor_lance":8,
	"duelist":9,"spotter":10,"breacher":11,"interceptor":12,"conductor":13,
	"tempest":14,"executioner":15,"lifeline":16
}
const SIGNS := {
	"vanguard":"RIPOSTE","kestrel":"BURST","bulwark":"RETURN FIRE",
	"wraith":"SPLIT LOCK","arcwing":"ARC RETURN","haven":"INTERCEPT","lancer":"REVERSAL"
}
static func tier(rank: int) -> int:
	return 3 if rank >= 10 else (2 if rank >= 5 else 1)

static func mark(c: CanvasItem, p: Vector2, id: String, t: float) -> void:
	if not MARKS.has(id):
		return
	var code: int = MARKS[id]-1
	var rays := 3 + code%4
	var radius := 8.0 + 2.0*floorf(code/4.0)
	var color := Color("a8efff") if code >= 8 else Color("ffb6e9")
	for i in range(rays):
		var axis := Vector2.from_angle(t+TAU*i/rays)
		c.draw_line(p+axis*radius,p+axis.rotated(0.28)*(radius+4),color,1.8,true)

# The guidance tip stays on the hit coordinate. The booster launches
# from rest relative to the rail and smoothly catches the tip at 96 units.
# No shot fields or velocity changes, including on restored flights.
static func booster_lag(travel: float) -> float:
	var t := clampf(travel/96.0,0.0,1.0)
	return 96.0*t*(1.0-t)*(1.0-t)

static func round_art(c: CanvasItem, shot: Dictionary, rank: int, clock: float, trail: bool, tint: Color, travel := 96.0) -> void:
	var level := tier(rank)
	var axis: Vector2 = shot.v.normalized()
	var p: Vector2 = shot.p
	var n := axis.orthogonal()
	var pulse: bool = shot.weapon == "pulse"
	if not pulse:
		p -= axis*booster_lag(travel)
		if travel < 96.0:
			c.draw_line(p,shot.p,tint,2,true)
		c.draw_circle(shot.p,2.5,Color.WHITE)
	var wave := sin(clock*15 + p.y*0.025)
	var reach := 13 + level * 4
	var tail := p-axis*reach
	if trail:
		var ramp := clampf(travel/96.0,0.0,1.0)
		var exhaust := 12.0+level*7+(22*ramp*ramp if not pulse else 0.0)
		c.draw_colored_polygon(PackedVector2Array([tail-n*4,tail-axis*(exhaust+wave*5),tail+n*4]),Color(tint,0.55))
		c.draw_line(tail,tail-axis*exhaust*0.65,Color(Color.WHITE,0.72),1.8,true)
		if not pulse:
			# Accelerating exhaust rings keep the collision nose fixed.
			for i in range(level):
				var age := fposmod(clock*3+i/float(level),1.0)
				var center := tail-axis*exhaust*age*age
				var width := n*(3+age*4)
				c.draw_line(center-width,center+width,Color(tint,1.0-age),2,true)
	if pulse:
		c.draw_line(tail,p,tint,3+level,true)
		c.draw_line(tail+axis*4,p,Color.WHITE,2,true)
		if level >= 2:
			for side in [-1,1]:
				c.draw_line(tail+n*side*5,p-axis*5+n*side*4,tint,1.7,true)
		if level == 3:
			c.draw_arc(p-axis*9,8+wave,0,TAU,16,tint,2,true)
	else:
		var shoulder := p-axis*7
		c.draw_colored_polygon(PackedVector2Array([p,shoulder+n*4,tail+n*3,tail-n*3,shoulder-n*4]),tint)
		c.draw_line(shoulder,tail,Color.WHITE,2,true)
		for side in [-1,1]:
			c.draw_line(p-axis*10,tail+n*side*(3+level*2),tint,2,true)
			if level >= 2:
				c.draw_line(shoulder+n*side*6,tail+n*side*6,Color("ffe1a1"),3,true)
			if level == 3:
				c.draw_line(p-n*side*4,shoulder+n*side*(10+wave),tint,2,true)

static func discharge(c: CanvasItem, fx: Dictionary, rank: int, clock: float, light: bool) -> void:
	var p: Vector2 = fx.p
	var end: Vector2 = fx.to
	var normal := p.direction_to(end).orthogonal()
	var level := tier(rank)
	var age: float = 1.0-fx.life/fx.max_life
	var arc: bool = fx.kind == "arc"
	var color := Color("c89aff" if arc else "ffce7a",1.0-age)
	if arc:
		var points := PackedVector2Array([p])
		for i in range(1,10):
			var wave := sin(i*19+fx.born+clock*25)
			var mid := p.lerp(end,i*0.1) + normal*wave*(9+level*3)
			points.append(mid)
			if i%3 == 0 and level >= 2:
				var fork := mid+normal*(1 if i == 3 else -1)*(16+level*6)
				c.draw_polyline(PackedVector2Array([mid,fork,fork+p.direction_to(end)*20]),color,2,true)
				if level == 3:
					c.draw_line(fork,fork+normal*wave*28,color,2,true)
		points.append(end)
		c.draw_polyline(points,color,2.0+level,true)
		if level == 3:
			c.draw_polyline(points,Color(Color.WHITE,color.a),1.8,true)
		c.draw_arc(end,4+level*3+age*10,0,TAU,18,color,2,true)
	else:
		if not light:
			c.draw_line(p,end,Color(color,color.a*0.12),14+4*level,true)
		c.draw_line(p,end,color,3+level,true)
		c.draw_line(p,end,Color(Color.WHITE,color.a),1.5,true)
		if level >= 2:
			for side in [-1,1]:
				var offset: Vector2 = normal*side*(5+level)
				c.draw_line(p+offset,end+offset,color,1.8,true)
		if level == 3:
			for i in range(8):
				var point := p.lerp(end,fposmod(age+i/8.0,1.0))
				c.draw_line(point-normal*15,point+normal*15,color,3,true)
