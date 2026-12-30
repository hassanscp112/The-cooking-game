extends HandJob
## The reins are coiled up on the horse's collar: you take the coil off, swing it, and throw it back to the bench. A click does it.
## With two horses each has its own: the second one's goes the same way once it stands beside the first. See travel/travel.gd, travel/train.gd and travel/harness.gd

enum { TAKE, SWING, THROW, DONE }

var _t := 0.0
var _what := DONE
var _self := false
var _n := 0                      # 0 the first horse, 1 the second one


func title() -> String:
	return "reins"


func motion() -> String:
	return "side"


func _travel() -> Travel:
	var t := f.cook.kitchen.get_node_or_null("Travel") as Travel
	return t if t and t.cart else null


func walks() -> bool:
	return true


func fits_place(held: Item, _hit: Dictionary) -> bool:
	var t := _travel()
	if t == null:
		return false
	if held or f.other().held or f.cook.sits.is_valid() or not t.hitched or Travel.moving:
		return false
	for n in 2 if t.harness.pair() else 1:
		if t.train.reins or t.train.coil_of or not t.train.second_ready() if n else t.reins or t.coil_of:
			continue
		var c := t.harness.coil(n)
		var h := t.harness.horse_of(n)
		if Travel.off(f, c + Vector3.UP * 0.12, c + Vector3.DOWN * 0.12) < 0.20 and Vector2(c.x - f.cook.place.x, c.z - f.cook.place.y).length() < 1.9 \
				and (h.global_transform.affine_inverse() * Vector3(f.cook.place.x, h.global_position.y, f.cook.place.y)).x * t.harness.coil_side() > 0.0:
			_n = n
			return true
	return false


func _act(what: String, more: Array) -> void:
	var t := _travel()
	if _n:
		t.train.act(what, more if what == "coil" else [])
	else:
		t.act(what, more)


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	_self = false
	_what = TAKE


func lost() -> bool:
	var t := _travel()
	return t == null or _what in [TAKE, SWING] and (not t.hitched or _n == 1 and not (t.harness.pair() and t.train.second_ready()))


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var t := _travel()
	var h := f.hand()
	var see := f.cook.facing()
	h.mood = "steady"
	match _what:
		TAKE:
			if _t > 0.34 and h.aim.origin.distance_to(t.harness.coil(_n)) < 0.14 or _t > 0.9:
				_act("coil", [true])
				_what = SWING
				_t = 0.0
			return h.clasp(t.harness.on_collar(t.harness.hangs(0.09), _n), t.cart.global_basis.x, 0.035)
		SWING:                                               # up and to you, and away from the cart: that is how one takes a run. High, so that the rope never hangs down across shaft or chain
			if _t > 0.42 and _self or _t > 0.30 and drag.length() > 0.012:
				_act("reins", [true])
				Sfx.buzz(35)
				_what = THROW
				_t = 0.0
			var e := smoothstep(0.0, 0.42, _t)
			var to_it := t.harness.on_collar(t.harness.hangs(), _n) - f.cook.head
			to_it.y = 0.0
			var p: Vector3 = f.cook.head + to_it.normalized() * 0.42 + Vector3.DOWN * 0.13 + t.cart.global_basis.x * 0.16 * e
			return h.clasp(p, t.cart.global_basis.x.lerp(see * Vector3.FORWARD, 0.35).normalized(), 0.03)
		THROW:
			if _t > 0.42:
				_what = DONE
				_t = 0.0
			var p: Vector3 = f.cook.head + see * Vector3(0.10, -0.22, -0.40) - t.cart.global_basis.x * 0.30
			var to := h.clasp(p, t.cart.global_basis.x, 0.03)
			h.mood = "rest" if _t > 0.12 else "steady"                # it opens, and the rope is gone
			return to
	h.push = 0.0
	h.mood = "rest"
	return Transform3D(h.aim.basis, h.aim.origin + (f.cook.shoulder(h.side) - h.aim.origin).limit_length(dt * 0.5))


func pace() -> float:
	return {TAKE: 0.24, SWING: 0.30, THROW: 0.14}.get(_what, 0.2)


func stands() -> Variant:
	var t := _travel()
	if t == null or _what == DONE or _what != TAKE and not (t.train.two() and _n == 0):
		return null
	if _what != TAKE:                                        # a step back with it: the second horse comes in here
		var q := t.horse.global_position + t.horse.global_basis.x * t.harness.coil_side() * 1.62 - t.horse.global_basis.z * 0.35
		return Vector2(q.x, q.z)
	var p := t.harness.coil(_n) + t.cart.global_basis.z * t.harness.coil_side() * 0.62
	return Vector2(p.x, p.z)


## the eyes go after the rope
func work_at() -> Vector3:
	var t := _travel()
	var c := t.harness.coil(_n)
	return c if _what in [TAKE, SWING] else c.lerp(t.cart.global_transform * Vector3(Travel.BENCH_X + 0.08, Travel.BENCH, 0), 0.45)


func near() -> float:
	return 0.66


func end(_moved: float, _seconds: float) -> void:
	_self = true


func busy() -> bool:
	return _what != DONE and _t < 2.0 or _what == DONE and _t < 0.2


func forget() -> void:
	super()
	var t := _travel()
	if t and _n == 0 and t.coil_of == f.cook.peer and not t.reins:       # called away: it hangs there again
		_act("coil", [false])
	elif t and _n == 1 and t.train.coil_of == f.cook.peer and not t.train.reins:
		_act("coil", [false])
	_what = DONE
	f.hand().push = 0.0
