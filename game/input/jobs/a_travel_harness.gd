extends RoadJob
## The horse stands before the cart, and in one go it is ready for the road: both hands lift the shafts to its collar and hook the chains in, then you take the
## coiled reins off the collar and throw them back to the bench. If the shafts are still one pole, for two horses, you pull them apart first. See travel/travel.gd and travel/harness.gd. With two horses: a_travel_pair.gd

enum { PART, LIFT, TIE, COIL, SWING, THROW }

const ON := [2.78, 2.38]         # where the hands have a shaft, from its hinge
const LIFTS := 0.75              # seconds until it is up
const PARTS := Vector2(3.02, 3.74)      # when they are still one pole, as for two horses: there the hands have them, and there you stand

var _do := LIFT
var _here := 0.0
var _far := 0.0


func word() -> String:
	return "Harness the horse" if _comes() else "Call the horse"


## it is there, or on its way. When you have come home with everything still on the cart it went to its place, and has to be called for the next trip
func _comes() -> bool:
	var t_ := _travel()
	return t_ == null or t_.wanted or t_.harnessed()


func knocks() -> int:
	return 3


func far() -> float:
	return 9.0


func part() -> float:
	var t_ := _travel()
	if t_ == null:
		return 0.0
	return 1.0 if t_.hitched and t_.reins else t_.shaft / 3.0 if not t_.hitched else 0.80 if t_.coil_of else 0.667


func why_not() -> String:
	var t_ := _travel()
	return "" if t_ == null or t_.ready_for_it() or not _comes() or t_.harnessed() and t_.train.pole > 0.0 else "The horse is still coming"


func means(hit: Dictionary) -> bool:
	var t_ := _travel()
	if t_ == null or t_.train.two() or not t_.loaded() or Travel.moving or t_.horse == null:
		return false
	if hit and hit.collider is Node and (t_.horse.is_ancestor_of(hit.collider) or hit.collider == t_.horse):
		return true
	for z: float in [-1.0, 1.0]:
		if Travel.off(f, _on_shaft(t_, 0.3, z), _on_shaft(t_, 2.9, z)) < 0.24:
			return true
	return t_.ready_for_it() and Travel.off(f, t_.harness.coil() + Vector3.UP * 0.2, t_.harness.coil() + Vector3.DOWN * 0.2) < 0.30


## All of it is done at the side where the reins hang
func _side() -> float:
	return _travel().harness.coil_side()


func _on_shaft(t_: Travel, x: float, side: float) -> Vector3:
	return t_.cart.on_shaft(x, side)


func _step(to: int) -> void:
	_do = to
	_here = 0.0


func starts() -> void:
	var t_ := _travel()
	if not _comes():
		t_.act("means", [true])
		Sfx.play("snort", t_.horse.global_position + Vector3.UP * 1.4, 0.7)
		return
	_far = t_.shaft
	_step(COIL if t_.hitched else PART if t_.train.pole > 0.0 else LIFT)
	if _do == PART:
		_far = t_.train.pole


func stops() -> void:
	var t_ := _travel()
	if t_ and t_.coil_of == f.cook.peer and not t_.reins:     # called away: it hangs there again
		t_.act("coil", [false])


func works(dt: float) -> void:
	var t_ := _travel()
	_here += dt
	match _do:
		PART:
			if t_.train.pole <= 0.0:
				_far = 0.0
				_step(LIFT)
			elif _far < 1.0 or faces_it() and has_it(0.10) and _here > 0.05:
				_far = maxf(0.0, _far - dt * 2.1 * lerpf(0.7, 1.3, sin(PI * _far)))
				if tell(dt, dt, _far) > 0.0 or _far <= 0.0:
					t_.act("join", [_far])
		LIFT:
			if not t_.hitched and not t_.ready_for_it():
				_here = 0.0
			elif t_.hitched:                                        # a friend was quicker
				_step(COIL)
			elif t_.shaft > _far + 0.001 or _far > 0.0 or _here > 0.10 and has_it() or _here > 0.6:
				_far = minf(1.0, _far + dt / LIFTS * lerpf(0.8, 1.35, sin(PI * _far)))
				if tell(dt, dt, 1.0 - _far) > 0.0 or _far >= 1.0 and t_.shaft < 1.0:
					t_.act("lift", [_far])
				if _far >= 1.0:
					t_.act("lift", [1.0])
				if _far >= 1.0 and t_.harness.up > 0.97:
					_step(TIE)
		TIE:
			t_._lifted = 0.0
			if _here > 0.26 and not t_.hitched:
				t_.act("hitch", [true])
				Sfx.buzz(40)
			if t_.hitched and _here > 0.40:
				_step(COIL)
		COIL:
			if t_.coil_of not in [0, f.cook.peer]:
				_here = 0.0
			elif _here > 0.24:
				t_.act("coil", [true])
				_step(SWING)
		SWING:
			if _here > 0.34:
				t_.act("reins", [true])
				Sfx.buzz(35)
				_step(THROW)


func holds(h: Hand) -> Variant:
	var t_ := _travel()
	var along := t_.cart.global_basis.x
	if _do < SWING and f.cook.place.distance_to(spot()) > 0.7:      # still on your way
		return null
	if _do == PART:
		return h.clasp(_on_shaft(t_, PARTS.x, -h.side), along.normalized(), 0.026) if faces_it() else null
	if _do in [LIFT, TIE]:                                    # the hand nearer to the horse's head hooks the chain in, the other one keeps the shaft up
		var ahead: bool = f.cook.facing().x.dot(along) * h.side > 0.0
		var way := (t_.cart.get_node("Shafts") as Node3D).global_basis.x.normalized()
		if ahead and _do == TIE:
			return h.clasp(t_.harness.chain_end(_side()), Vector3.UP.lerp(way, 0.3).normalized(), 0.012)
		return h.clasp(_on_shaft(t_, ON[0 if ahead else 1], _side()), way, 0.034)
	if h != f.hand():
		return null
	h.mood = "steady"
	var see := f.cook.facing()
	match _do:
		COIL:
			return h.clasp(t_.harness.on_collar(t_.harness.hangs(0.09)), along, 0.035)
		SWING:                                                    # up and to you, and away from the cart: that is how one takes a run
			var to_it := t_.harness.on_collar(t_.harness.hangs()) - f.cook.head
			to_it.y = 0.0
			return h.clasp(f.cook.head + to_it.normalized() * 0.42 + Vector3.DOWN * 0.13 + along * 0.16 * smoothstep(0.0, 0.34, _here), along.lerp(see * Vector3.FORWARD, 0.35).normalized(), 0.03)
	return null


func spot() -> Variant:
	var t_ := _travel()
	if t_ == null:
		return null
	var p := t_.cart.global_transform * Vector3(OpenCart.HALF.x + (ON[0] + ON[1]) * 0.5, 0, _side() * 1.02)
	if on and _do == PART:
		p = t_.cart.global_transform * Vector3(OpenCart.HALF.x + PARTS.y, 0, 0)
	if _do == COIL and on and t_.hitched:
		p = t_.harness.on_collar(t_.harness.hangs()) + t_.cart.global_basis.z * _side() * 0.62
	return Vector2(p.x, p.z) if _do < SWING or not on else f.cook.place


## (out from before the shafts: to the side first, there the horse steps back in)
func stands() -> Variant:
	var t_ := _travel()
	if on and _do == LIFT and t_:
		var me := t_.cart.global_transform.affine_inverse() * Vector3(f.cook.place.x, 0, f.cook.place.y)
		if absf(me.z) < 1.2 and me.x > OpenCart.HALF.x + 2.8 and me.x < OpenCart.HALF.x + 4.2:
			return flat(t_.cart.global_transform * Vector3(OpenCart.HALF.x + PARTS.y - 0.15, 0, 1.35 * _side()))
	return super()


## the cart, the horse and the shafts between them
func in_between() -> Array:
	if _do == PART:
		return [_travel().cart.global_transform * Transform3D(Basis(), Vector3(1.45, 0, 0)), Vector2(1.45 + OpenCart.HALF.x, 0.62)]
	if _do != LIFT:
		return []
	var mid := (Travel.HORSE + 1.4 - OpenCart.HALF.x) * 0.5
	return [_travel().cart.global_transform * Transform3D(Basis(), Vector3(mid, 0, 0)), Vector2(mid + OpenCart.HALF.x, 0.62)]


## round its head you run with your eyes on it
func watches() -> Variant:
	var h := _travel().horse
	return h.global_transform * Vector3(0, 1.15, -0.55) if h else null


func pace() -> float:
	return calm({COIL: 0.16, SWING: 0.24, THROW: 0.14}.get(_do, lerpf(0.18, 0.03, smoothstep(0.02, 0.22, _here))))


func eyes() -> Vector3:
	var t_ := _travel()
	if _do == PART:
		return (_on_shaft(t_, PARTS.x - 0.25, 1.0) + _on_shaft(t_, PARTS.x - 0.25, -1.0)) * 0.5
	if _do in [LIFT, TIE]:
		return (_on_shaft(t_, ON[0], _side()) + _on_shaft(t_, ON[1], _side())) * 0.5 + Vector3.UP * 0.10
	var c := t_.harness.on_collar(t_.harness.hangs())
	return c if _do != THROW else c.lerp(t_.cart.global_transform * Vector3(Travel.BENCH_X + 0.08, Travel.BENCH, 0), 0.45)      # the eyes go after the rope


func eyes_low() -> float:
	return 0.62 if _do == PART else 0.62 * (1.0 - smoothstep(0.0, 0.75, _travel().shaft)) if _do == LIFT else 0.0
