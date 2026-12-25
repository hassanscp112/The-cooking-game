extends HandJob
## A rod off the hazel bush: take hold with both hands, it bends, it cracks, and you have it. Hold, or pull towards you and it goes quicker.

const HIGH := [1.20, 0.88]                   # where the right and the left hand take it, metres above the ground
const LONG := 0.80                           # seconds it holds

var _g: Gather
var _i := -1
var _t := 0.0
var _pull := 0.0
var _way := Vector3.BACK
var _over := false
var _creaked := false


func title() -> String:
	return "take"


func motion() -> String:
	return "down"


func fits(held: Item, _hit: Dictionary) -> Item:
	if held or not HazelBush.gives():
		return null
	_g = f.cook.kitchen.get_node_or_null("Gather")
	if _g == null or _g.hazel == null:
		return null
	var i := _g.hazel.at_ray(f.cook.camera.project_ray_origin(f.at), f.cook.camera.project_ray_normal(f.at), f.cook.place)
	if i < 0:
		return null
	_i = i
	_g.show_rod(i)
	return _g.knob


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	_pull = 0.0
	_over = false
	_creaked = false
	_g.hands_free()
	var p := _g.hazel.stands(_i).origin
	_way = Vector3(f.cook.place.x - p.x, 0, f.cook.place.y - p.z).normalized()


func work_at() -> Vector3:
	return _g.hazel.stands(_i) * Vector3(0, 1.15, 0)


func near() -> float:
	return 0.80


## a fist round it, thumb up, the back of the hand to its own side
func _grip(side: float) -> Transform3D:
	var t := _g.hazel.rods[_i].global_transform
	var on := Vector3(0, HIGH[0 if side > 0.0 else 1], 0)
	var out := t.basis.inverse() * (Vector3.UP.cross(_way) * side + _way * 0.25)
	return t * Grips.best({grips = [{bar = on, to = on + Vector3(0, 0.05, 0), r = 0.0145, back = out, diag = 10.0, mug = true}]}, side, on, t.basis.inverse() * _way)


func left(_dt: float) -> Variant:
	if _over:
		return null
	f.other().mood = "fist" if _pull > 0.0 else "steady"
	return _grip(-1.0)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	if _over or _g.hazel.there[_i] == 0:                     # or a friend was quicker
		_over = true
		return h.aim
	var there := _grip(1.0)
	h.mood = "steady"
	if _pull <= 0.0 and h.aim.origin.distance_to(there.origin) > 0.05 and _t < 0.7:
		return there
	h.mood = "fist"
	_pull += dt / LONG + maxf(0.0, drag.y) * 1.6
	if not _creaked:
		_creaked = true
		Sfx.play("leaves_shake", there.origin + Vector3.UP * 0.8, 0.5)
	var s := clampf(_pull, 0.0, 1.0)
	_g.hazel.bend(_i, smoothstep(0.0, 1.0, s) + 0.10 * sin(s * TAU * 2.0), _way)
	if _pull >= 1.0:
		_over = true
		var k := f.cook.kitchen
		var id := k.new_id()
		_g.act("break", [_i, id, HazelBush.as_stick(_g.hazel.rods[_i].global_transform), _g.day])
		var it := k.thing(id)
		if it:
			Sfx.buzz(45)
			for x: Hand in [h, f.other()]:
				f._choose_grip(x, it)
				k.grab(x, it, x.grip)
	return _grip(1.0) if not _over else h.aim


func busy() -> bool:
	return not _over and _t < 2.2
