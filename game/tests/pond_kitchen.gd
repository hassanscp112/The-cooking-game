class_name PondKitchen
extends Kitchen
## The kitchen beside a stand-in pond, for trying out the fishing until the camp's own pond is there.

static var yard := PackedVector2Array()
const LEVEL := -0.5
const FROM := Vector2(-57.4, -2.2)
const TO := Vector2(-61.0, -3.0)


## what the camp's list will say about the real one
static func lay_out() -> void:
	for i in 40:
		var a := TAU * i / 40.0
		var r := 1.0 + 0.05 * sin(a * 3.0 + 1.0) + 0.035 * sin(a * 7.0)
		yard.append(Vector2(-74.3 + cos(a) * 17.0 * r, -3.0 + sin(a) * 12.0 * r))
	var c := Clearing.camp()
	c["pond"] = {level = LEVEL, outline = Array(yard).map(func(p: Vector2) -> Array: return [p.x, p.y])}
	c["jetty"] = {from = [FROM.x, FROM.y], to = [TO.x, TO.y], width = 1.5, top = LEVEL + 0.3}


static func shore(p: Vector2) -> float:
	var d := INF
	for i in yard.size():
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, yard[i], yard[(i + 1) % yard.size()])))
	return -d if Geometry2D.is_point_in_polygon(p, yard) else d


static func ground(p: Vector2) -> float:
	var d := shore(p)
	return LEVEL + lerpf(0.02, 0.5, smoothstep(0.0, 4.0, d)) if d > 0.0 else LEVEL - minf(0.15 - d * 0.12, 0.9)


static func on_jetty(p: Vector2, more := 0.0) -> bool:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, FROM, TO)) < 0.75 + more


func floor_at(p: Vector2, feet: float) -> float:
	if p.x > -45.0:
		return super(p, feet)
	return LEVEL + 0.3 if on_jetty(p) else ground(p)


func room_for(from: Vector2, to: Vector2, feet := -INF) -> Vector2:
	if to.x > -45.0:
		return super(from, to, feet)
	if on_jetty(to, -0.2):
		return to
	if on_jetty(from, -0.15):
		var on := Geometry2D.get_closest_point_to_segment(to, FROM, TO)
		if shore(to) < 0.1:
			return on + (to - on).limit_length(0.54)
	return to if shore(to) > 0.1 else from
