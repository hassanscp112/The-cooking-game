extends HandJob
## Pots and pans in the oven. With one in the hand point into the mouth and press: it goes in and stands on the hot floor. An empty hand takes it out
## again, the mittens are thick enough for a handle. What is wider or higher than the mouth stays outside.
## A pot with two handles goes in lengthwise: one hand leads it, and the other one takes hold again as soon as it is outside.

const BEFORE := 0.76             # so far from the middle of the oven its rim waits, metres
const WIDEST := 0.165
const HIGHEST := 0.235
const OVER := 0.035              # so high over the floor it goes in

enum { WAY, IN, DOWN, REACH, GRAB, OUT }

var _o: Oven
var _it: Item
var _to := Vector3.ZERO
var _part := WAY
var _t := 0.0
var _busy := false
var _takes := false
var _b := Basis()


func title() -> String:
	return "take" if _takes else "put"


func either() -> bool:
	return false


## is it a vessel that goes through the mouth?
static func goes_in(v: Item) -> bool:
	return v != null and not v.card.get("dips", false) and v.card.get("sound") != "wood" and v.round_part() >= 0.06 and (Hollow.of(v) != null or Frying.fries(v)) and v.round_part() <= WIDEST and _tall(v) <= HIGHEST and not v is Peel


static func _tall(v: Item) -> float:
	var first: Dictionary = v.card.solid[0]
	return float(first.wall[-1][1]) - float(first.get("base", 0.0)) if first.has("wall") else 0.10


func fits(held: Item, hit: Dictionary) -> Item:
	if _busy:
		return _it if is_instance_valid(_it) else null
	if hit.is_empty():
		return null
	_o = f.cook.kitchen.get_node_or_null("Oven") as Oven
	if _o == null or _o.shut() or Vector2(hit.position.x - f.cook.place.x, hit.position.z - f.cook.place.y).length() > 1.8:
		return null
	if held == null:
		var it := hit.collider as Item
		while it and it.inside:                                  # a piece in the pan means the pan
			it = it.inside
		if it is Food and it.on_body:                          # a leg means its chicken
			it = it.on_body
		if it == null or Peel.carries(it) or not _o.inside(it.global_position) or not it.holders.is_empty() or it.carrier:
			return null
		_takes = true
		_it = it
		return it
	if not hit.collider == _o.body or not goes_in(held) or not (_o.inside(hit.position) or _o.before(hit.position)):
		return null
	var near: Vector3 = _o.room.to_local(hit.position)            # not further in than one can reach
	if held.card.grips[0].has("rim"):                            # the arm goes in beside it
		near.x = minf(near.x, 0.15 - held.round_part())
	var spot: Variant = _o.free_spot(_o.room.to_global(Vector3(near.x, 0, clampf(near.z, 0.02, 0.22))), held.round_part())
	if spot == null:
		return null
	_takes = false
	_to = spot
	_it = held
	return held


func begin(_on: Item, _at: Vector3) -> void:
	if _busy:
		return
	_busy = true
	_part = REACH if _takes else WAY
	_t = 0.0
	if _takes:
		f.cook.kitchen.claim(_it)
		_to = _it.global_position
		_b = _it.global_basis


func work_at() -> Vector3:
	return _o.room.to_global(Vector3(0, 0.08, 0.30)) if is_instance_valid(_o) else f._spot


func near() -> float:
	return 1.05 if _part != OUT or _t < 0.2 else 1.35         # and back with it, or it stays stuck in the shelf before the mouth


func low() -> float:
	return Oven.LOOK


func pace() -> float:
	return 0.0 if _part == GRAB else 0.14


## along the way through the mouth: 0 before it, 1 where it stands. First straight in, then to the side
## where one takes hold of it on the side of the mouth, a hair to the right
func _near_grip(at: Transform3D, side: float) -> Transform3D:
	var inv := at.affine_inverse()
	var z := _o.room.global_basis * Vector3(0.25 * side, 0, 1.0).normalized()
	return Grips.best(_it.card, side, inv * (at.origin + z * _it.wide() + Vector3.UP * 0.08), inv.basis * z)


## the handle in this hand comes to your side: it has to be in the mouth and not in the clay beside it
func _lengthwise(b: Basis, g: Transform3D) -> Basis:
	var out := b * Vector3(g.origin.x, 0, g.origin.z)
	if out.length() < 0.04 or _it.card.grips[0].has("rim"):
		return b
	var z := _o.room.global_basis * Vector3(-0.45 * _o.room.to_local(_to).x, 0, 1.0)
	return Basis(Vector3.UP, atan2(z.x, z.z) - atan2(out.x, out.z)) * b


func _way(k: float, high: float) -> Vector3:
	var a := _o.room.to_local(_to)
	var z := lerpf(BEFORE + _it.round_part(), a.z, k)
	return _o.room.to_global(Vector3(a.x * smoothstep(maxf(a.z + 0.10, 0.54 - _it.round_part()), a.z, z), a.y + high, z))


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	if not is_instance_valid(_it) or not is_instance_valid(_o) or not _takes and h.held != _it:
		_stop()
		return h.aim
	match _part:
		WAY, IN, DOWN:
			var b := _lengthwise(f._turned(_to, true), h.use)
			if _part == WAY:
				if _t > 0.05:                                            # before it is at the mouth, or this arm is in the clay beside it
					f._let_go_left()
				if _t > 0.24:
					if _it.card.grips[0].has("rim"):                    # the hand goes round the rim to your side of it
						f.cook.kitchen.shift(h, _near_grip(_it.global_transform, h.side), 0.18)
					_go(IN)
				return Transform3D(b, _way(0.0, OVER))
			if _part == IN:
				if _t > 0.42:
					_go(DOWN)
				return Transform3D(b, _way(smoothstep(0.0, 0.40, _t), OVER))
			var goal := Transform3D(b, _way(1.0, 0.007 + OVER * smoothstep(0.16, 0.0, _t)))
			if _t > 0.30:
				_leave()
			return goal
		REACH:
			h.grip = _near_grip(_it.global_transform, h.side)
			h.reach_to = _it
			h.near = smoothstep(0.25, 0.45, _t)
			var at := _it.global_transform * h.grip
			h.mood = "reach"
			var k := smoothstep(0.10, 0.42, _t)
			var before := Transform3D(at.basis, _o.room.to_global(Vector3(0.05, 0.16, 0.86)))
			if _t > 0.50:
				_go(GRAB)
				if _o.hot > 0.3:
					Sfx.play("hiss", at.origin, 0.22, 1.2)
				h.mood = "rest"
				f.cook.kitchen.grab(h, _it, h.grip)
				return _it.global_transform
			return Transform3D(at.basis, before.origin.lerp(at.origin, k))
		GRAB:
			_go(OUT)
			return Transform3D(_b, _to)
		OUT:
			if _t > 0.50:
				_stop()
				h.reach_to = null
				if _it.card.has("two") and f.one_free():        # outside the other hand takes hold of it too
					var o := f.other()
					var from := _it.global_transform.affine_inverse()
					var g := _it.easy_grip(o.side, from * (_it.global_position * 2.0 - _it.global_transform * h.use.origin), from.basis * f._arm(_it.global_position, o.side))
					o.catch_in = 0.22
					f.cook.kitchen.grab(o, _it, g)
			return Transform3D(_b, _way(1.0 - smoothstep(0.08, 0.48, _t), OVER * smoothstep(0.0, 0.10, _t)))
	return h.aim


func _go(part: int) -> void:
	_part = part
	_t = 0.0


func _leave() -> void:
	var k := f.cook.kitchen
	_stop()
	_free.call_deferred(_it, k)


func _free(it: Item, k: Kitchen) -> void:
	if f.hand().held != it:
		return
	f._let_go_left()
	k.release(f.hand())
	k.knock(it, "stone", 0.3)


func _stop() -> void:
	_busy = false
	if f.hand().held == null:
		f.hand().mood = "rest"


func busy() -> bool:
	return _busy
