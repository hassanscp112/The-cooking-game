extends HandJob
## Kneading the meat in the basin with both hands: aim at the meat with empty hands and keep pressing. The hands lean into it, let go, and lean
## into the next place by themselves; your movement leads them. Lumps of fat and onion melt into the meat, and at last it is smooth and sticky.
## A short press takes a handful out of it, rolled to a ball, for whoever of the other foods wants one: `handful(basin, where)` in a part of the
## kitchen. Without one it takes the basin up. By its rim you take the basin always.

const BEAT := 0.44               # seconds from one push to the next
const MOUSE := 0.50
const APART := 0.040

var _b: Basin
var _c := Vector2.ZERO           # where the hands work, seen from the basin's middle, in the world's directions
var _want := Vector2.ZERO
var _t := 0.0
var _phase := 0.0
var _n := 0
var _sunk := true
var _left := Transform3D()
var _go := Vector2.UP
var _began := Vector3.ZERO


func _butcher() -> Butcher:
	var m := f.cook.kitchen.get_node_or_null("Manqal") as Manqal
	return m.butcher if m else null


func title() -> String:
	return "knead"


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or not hit.collider is Basin or not hit.collider.holders.is_empty() or _butcher() == null:
		return null
	var b: Basin = hit.collider
	return b if b.over(hit.position) and b.mix.grams() > 60.0 else null


func begin(on: Item, at: Vector3) -> void:
	_b = on
	_began = at
	var q := at - _b.global_position
	_c = Vector2(q.x, q.z).limit_length(0.05)
	_want = _c
	_t = 0.0
	_n = 0
	_phase = 0.0
	_sunk = false


func work_at() -> Vector3:
	return _b.global_position + Vector3.UP * 0.05 if is_instance_valid(_b) else f.cook.head + f.cook.gaze() * Vector3.FORWARD


func near() -> float:
	return 0.20


func low() -> float:
	return 0.10


func frame(dt: float, drag: Vector2) -> Transform3D:
	var h := f.hand()
	if not is_instance_valid(_b) or not _b.holders.is_empty():
		h.push = 0.0
		h.mood = "rest"
		return h.aim
	_t += dt
	h.reach_to = null
	h.squeeze = 0.0
	h.mood = "press"
	var by := f.cook.facing() * Vector3(drag.x, 0, drag.y) * MOUSE
	_want = (_want + Vector2(by.x, by.z)).limit_length(0.072)
	_c = _c.lerp(_want, 1.0 - exp(-12.0 * dt))
	_phase += dt / BEAT
	if _phase >= 1.0:
		_phase = fmod(_phase, 1.0)
		_n += 1
		_sunk = false
	var firm := smoothstep(0.18, 0.55, _phase) * (1.0 - smoothstep(0.72, 1.0, _phase))
	h.push = firm
	var ahead := f.cook.facing() * Vector3.FORWARD
	_go = Vector2(ahead.x, ahead.z).normalized().rotated(sin(_n * 1.7) * 0.7)
	# every push goes in a little further round, so that all of it gets its turn
	var p := (_c + Vector2.from_angle(_n * 2.2) * 0.030 - _go * 0.018 + _go * 0.036 * smoothstep(0.2, 0.7, _phase)).limit_length(0.082)
	if _phase > 0.5 and not _sunk:
		_sunk = true
		var inv := _b.global_basis.inverse()
		var a := inv * Vector3(p.x, 0, p.y)
		var w := inv * Vector3(_go.x, 0, _go.y)
		_butcher().knead(_b, Vector2(a.x, a.z), Vector2(w.x, w.z))
		Sfx.buzz(12)
	var out: Array[Transform3D] = []
	var across := f.cook.facing().x
	for side: float in [1.0, -1.0]:
		var q := _b.global_position + Vector3(p.x, 0, p.y) + across * APART * side
		var own := _b.to_local(q)
		q.y = _b.global_position.y + _b.mound.top(Vector2(own.x, own.z))
		var arm := f._arm(q, side)
		var z := (Vector3(arm.x, 0, arm.z).normalized() + across * side * 0.22 + Vector3.UP * 0.55).normalized()        # over the rim, so the wrists come from above
		var y := Vector3.UP + ahead * 0.5
		y = (y - z * y.dot(z)).normalized()
		out.append(Transform3D(Basis(y.cross(z), y, z), q + z * 0.034 + Vector3.UP * lerpf(0.046, 0.010, firm)))
	_left = out[1]
	return out[0]


func left(_dt: float) -> Variant:
	if _t < 0.18:                                    # perhaps only a click
		return null
	var o := f.other()
	o.mood = "press"
	o.push = f.hand().push
	o.reach_to = null
	return _left


var _take := false


func end(moved: float, seconds: float) -> void:
	_take = seconds < 0.22 and moved < 0.03
	f.hand().push = 0.0
	f.hand().mood = "rest"


func grabs() -> Item:
	if not _take or not is_instance_valid(_b) or not _b.holders.is_empty():
		return null
	for p in f.cook.kitchen.parts:
		if p.has_method("handful"):
			var some: Item = p.handful(_b, _began)
			if some:
				return some
	return _b


func motion() -> String:
	return "fro"
