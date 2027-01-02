extends HandJob
## Scattering over a flat dough what you have in your hand, on the knife or on the board: keep pressing, and your hand goes calmly over all of it and lets it fall.
## Move, and it falls where you want it: slowly it lies close together, quickly it flies further apart. Let go and the rest stays in your hand; a short press drops a pinch.

const MOUSE := 0.60              # metres for a movement as high as the picture
const HIGH := 0.135              # so far over the dough the hand goes
const CALM := 0.20               # metres a second, when it goes by itself

var _d: Dough
var _at := Vector3.ZERO          # where the hand is, on the dough
var _want := Vector3.ZERO
var _v := Vector3.ZERO           # and how fast it goes there
var _t := 0.0
var _due := 0.0                  # pieces that should have fallen by now
var _fell := 0
var _lean := 0.0
var _busy := false
var _more := 0.0                 # seconds it still goes on by itself after a short press
var _aim := Vector3.ZERO
var _out := [1.0]                # by itself: on its way to the edge, or back


func title() -> String:
	return "scatter"


func motion() -> String:
	return "round"


func alone(_t: float) -> Vector2:
	if not is_instance_valid(_d):
		return Vector2.ZERO
	var q := _d.global_transform.affine_inverse() * _want
	var at := Vector2(q.x, q.z)
	var v := Pizzas.glide(at, _pizzas().edge(_d, at) - 0.040, CALM, _out)
	var way := f.cook.facing().inverse() * (_d.global_basis * Vector3(v.x, 0, v.y))
	return Vector2(way.x, way.z) / MOUSE


func _pizzas() -> Pizzas:
	return f.cook.kitchen.get_node_or_null("Pizzas") as Pizzas


func _heap() -> Heap:
	var c := f.cook.kitchen.get_node_or_null("Cuts")
	return c.heap if c else null


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or hit.is_empty() or _pizzas() == null:
		return null
	var full := _heap() != null and _heap().loaded(held)
	if not (full or Pizzas.edible(held)):
		return null
	var d := _pizzas().under(hit.position)
	if d == null or hit.position.y > d.global_position.y + 0.10:
		return null
	_d = d
	_aim = hit.position
	return d


func hover(_dt: float) -> Variant:
	if f.hand().held == null or f.hand().held.kind != "knife":
		return null
	_lean = 0.0
	_at = _aim
	return _pose()


func begin(_on: Item, at: Vector3) -> void:
	_at = at
	_want = at
	_v = Vector3.ZERO
	_t = 0.0
	_due = 0.0
	_fell = 0
	_lean = 0.0
	_more = 0.0
	_out[0] = 1.0
	_busy = true


func work_at() -> Vector3:
	return _d.global_position.lerp(_at, 0.25) + Vector3.UP * 0.02 if is_instance_valid(_d) else f._spot


func near() -> float:
	return 0.20


func low() -> float:
	return 0.26


func _pose() -> Transform3D:
	var it := f.hand().held
	var shake := sin(_t * 31.0) * minf(1.0, _lean * 2.0) * (0.35 + minf(1.0, _v.length() * 2.0))
	var c := Vector3(_at.x, _d.global_position.y, _at.z)
	if it.kind == "knife":                                    # flat over the dough, and it leans over its edge
		var blade := (f.cook.facing() * Vector3(-0.90, 0, -0.45)).normalized()
		var lean := _lean * 0.95 + shake * 0.10
		var nose := 0.10 + 0.10 * minf(1.0, _lean)
		var z := -(blade * cos(nose) + Vector3.DOWN * sin(nose))
		var up := (Vector3.UP - z * z.y).normalized().rotated(-z, lean)
		var b := Basis(up, z.cross(up), z)
		return Transform3D(b, c + Vector3.UP * (HIGH - 0.03) - b * (it.card.solid[0].box as Vector3))
	var p := c + Vector3.UP * (HIGH + 0.004 * shake) + f.cook.facing().x * 0.018 + f.cook.facing().z * 0.030
	var level := f._turned(p, false)
	var axis := level * f.hand().use.basis.z
	axis = Vector3(axis.x, 0, axis.z).normalized()
	return Transform3D(Basis(axis, _lean * 0.85 + shake * 0.16) * level, p)


func frame(dt: float, drag: Vector2) -> Transform3D:
	var it := f.hand().held
	if it == null or not is_instance_valid(_d) or _d.holders:
		_busy = false
		return f.hand().aim
	_t += dt
	var see := f.cook.facing()
	_want += see * Vector3(drag.x, 0, drag.y) * MOUSE
	var mid := _d.global_position                              # it stays over the dough
	var off := Vector2(_want.x - mid.x, _want.z - mid.z).limit_length(_d.radius - 0.030)
	_want = Vector3(mid.x + off.x, _want.y, mid.z + off.y)
	var was := _at
	_at = _at.lerp(_want, 1.0 - exp(-16.0 * dt))
	_v = _v.lerp((_at - was) / maxf(dt, 0.001), 1.0 - exp(-12.0 * dt))
	_lean = move_toward(_lean, 1.0, dt * 6.0)
	if _lean > 0.75 and (f.grip or _fell < _pinch(it) or _more > 0.0):
		_more -= dt
		_due += dt * _rate(it)
		while _due >= 1.0 and f.hand().held:
			_due -= 1.0
			_fell += 1
			_let_one_go(f.hand().held)
	if f.hand().held == null:
		_busy = false
		return f.hand().aim
	return _pose()


## how many fall in a second: some always, more when you shake and move
func _rate(it: Item) -> float:
	var speed := pow(minf(1.0, Vector2(_v.x, _v.z).length() / 0.55), 2.0)
	var many: float = lerpf(Strewn.KINDS[it.kind].rate[0], Strewn.KINDS[it.kind].rate[1], speed) if it is Handful else lerpf(3.0, 9.0, speed) + it.cargo.size() * 0.16
	return maxf(many, _pinch(it) / 0.28) if _fell < _pinch(it) else many      # the first pinch falls at once


func _pinch(it: Item) -> int:
	return Strewn.KINDS[it.kind].pinch if it is Handful else 1


## where the next one lands: under the hand, further about the faster it goes
func _spot(wide := 0.020) -> Vector2:
	var speed := Vector2(_v.x, _v.z).length()
	var p := _at + _v * 0.05
	var q := _d.global_transform.affine_inverse() * p
	var a := randf() * TAU
	var to := Vector2(q.x, q.z) + Vector2(cos(a), sin(a)) * sqrt(randf()) * (wide + 0.045 * minf(1.0, speed))
	return to.limit_length(_pizzas().edge(_d, to) - 0.021)


func _let_one_go(it: Item) -> void:
	if it is Handful:
		var h := it as Handful
		var ml := minf(h.left, randf_range(Strewn.KINDS[it.kind].ml[0], Strewn.KINDS[it.kind].ml[1]))
		h.left -= ml
		_pizzas().throw(_d, it.global_transform * Vector3(randf_range(-0.02, 0.02), 0.008, randf_range(-0.02, 0.02)), _spot(Strewn.KINDS[it.kind].wide), ml, it.kind)
		if _fell % 7 == 0:
			Sfx.buzz(5)
		if h.show_left():
			_pizzas().say_handful(h)
		if h.left <= 0.005:
			var k := f.cook.kitchen
			k.release(f.hand())
			k.vanish(it)
		return
	var heap := _heap()
	var to := _d.global_transform * Vector3(_spot().x, 0.012, 0.0)
	var s := _spot()
	to = _d.global_transform * Vector3(s.x, 0.012, s.y)
	if heap and heap.loaded(it):                               # the one nearest to the low side goes first
		var best: Item = null
		var low := INF
		for o: Item in it.cargo:
			var y := (it.global_transform * o.seat).origin.y + randf() * 0.012
			if y < low:
				low = y
				best = o
		if best:
			heap.drop(best, _fly(best, to), null)
			best.angular_velocity *= 1.6
			Sfx.buzz(6)
			return
	if it.kind == "knife":
		return
	var h := f.hand()
	var v := _fly(it, to)
	f.cook.kitchen.release(h)
	it.fly(v, Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * 3.0)
	h.squeeze = 0.0


## so that it comes down right there
func _fly(o: Item, to: Vector3) -> Vector3:
	var d := to - o.global_position
	var t := sqrt(2.0 * maxf(0.02, -d.y) / 9.8)
	return Vector3(d.x / t, 0.0, d.z / t).limit_length(1.6)


func end(_moved: float, seconds: float) -> void:
	if seconds < 0.30:
		_more = 0.16


func busy() -> bool:
	return _busy and f.hand().held != null and (_fell < _pinch(f.hand().held) or _more > 0.0)
