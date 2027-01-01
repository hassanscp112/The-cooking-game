extends RoadJob
## The cart comes home: near its place in the camp you hold, let the horse out, step in between the shafts, lift them, and roll the cart in, ahead and back, until it
## stands where it stood. Let go and it stops; hold again and you go on. See travel/roll_home.gd

enum { UNDO, STEP_IN, ROLL }

const ON := [2.78, 2.38]         # where the hands have a shaft while the horse is let out, from its hinge,
const HOLDS := 2.42              # and where they have both of them to roll it
const FAR := 2.2                 # so far ahead one looks then
const LONG := 0.40               # seconds until the chain is open

var _do := UNDO
var _here := 0.0
var _side := 1.0
var _asked := false
var _rolled := false


func word() -> String:
	return "Roll the cart home"


func far() -> float:
	return 14.0


func packs_up() -> bool:
	return false


func _home() -> RollHome:
	var t_ := _travel()
	return t_.rolls if t_ else null


func part() -> float:
	var r := _home()
	if r == null:
		return 0.0
	if _rolled and (on or r.on or r.t.home()):
		return 1.0
	_rolled = false                                           # that was another time
	return 0.12 + 0.87 * r.part() if r.on else 0.10 * minf(1.0, _here / LONG) if on else 0.0


func why_not() -> String:
	var r := _home()
	if r == null or r.on or on or _rolled or r.t.home():
		return ""
	return "Bring the kitchen home first" if r.waits() else "There is no way in from here" if r.none else ""


func means(hit: Dictionary) -> bool:
	var r := _home()
	if r == null or r.on and r.who not in [0, f.cook.peer] or not r.on and r.plan == null and not r.none and not r.waits() or Travel.moving or r.t.seats.values().has(0):
		return false
	var t_ := r.t
	_side = signf((t_.cart.global_transform.affine_inverse() * Vector3(f.cook.place.x, 0, f.cook.place.y)).z)
	if hit and hit.collider is Node and t_.horse and (t_.horse.is_ancestor_of(hit.collider) or hit.collider == t_.horse) and not r.on:
		return true
	if [-1.0, 1.0].any(func(z: float) -> bool: return Travel.off(f, _on_shaft(t_, 0.3, z), _on_shaft(t_, 2.9, z)) < 0.24):
		return true
	var b := t_.base()                                       # its outline: a line through the middle of the bed, and its two ends
	return r._shown() and Travel.off(f, b * Vector3(-1.5, 0.8, 0), b * Vector3(1.5, 0.8, 0), 16.0) < 0.75


func _on_shaft(t_: Travel, x: float, side: float) -> Vector3:
	return t_.cart.on_shaft(x, side)


## two horses are let out: which of them is at your side, else -1. As soon as they are free it is the one that was
func _pair() -> int:
	var r := _home()
	if r and not r.on:
		_n = (1 if _side > 0.0 else 0) if r.t.train.fast(1) else -1
	return _n if r and (not r.on or on and _do == UNDO) else -1


var _n := -1


func starts() -> void:
	_here = 0.0
	_asked = false
	_rolled = false
	_do = STEP_IN if _home().on else UNDO


func stops() -> void:
	var r := _home()
	if r and r.on and r.who == f.cook.peer:
		r.act("rolled", [r.l])


func works(dt: float) -> void:
	var r := _home()
	_here += dt
	match _do:
		UNDO:
			if r.on:                                              # they are free, and go
				if _here > LONG + 0.12:
					_step(STEP_IN)
			elif not has_it() and _here < 0.8:
				_here = minf(_here, 0.02)
			elif _here > LONG and not _asked and r.plan:
				_asked = true
				r.act("let_out", r.plan.tell())
				Sfx.buzz(40)
		STEP_IN:
			if not r.on:                                          # the host says no
				_step(UNDO)
			elif r.who == 0 and faces_it() and _here > 0.05 and f.cook.place.distance_to(_between()) < 0.6:
				r.act("take", [true])
			elif r.who == f.cook.peer and has_it(0.09) and r.t.shaft > RollHome.LIFTED - 0.02:
				_step(ROLL)
		ROLL:
			if r.on:
				r.pull(f.cook.place.distance_to(spot()))
				if r.arrived():
					Sfx.buzz(60)
					_rolled = true
					r.act("rolled", [r.path.long()])


func _step(to: int) -> void:
	_do = to
	_here = 0.0


func holds(h: Hand) -> Variant:
	var r := _home()
	var t_ := r.t
	var way := (t_.cart.get_node("Shafts") as Node3D).global_basis.x.normalized()
	if _do == UNDO:
		if r.on or f.cook.place.distance_to(spot()) > 0.7 or not faces_it():
			return null
		var ahead: bool = f.cook.facing().x.dot(t_.cart.global_basis.x) * h.side > 0.0
		if _pair() >= 0:                                         # both hands have the bar of this one, and lift it off its hook
			var bar := t_.train.traces[_pair()]
			return h.clasp(bar.grip((0.24 if ahead else 0.09) * bar.outer()) + Vector3.UP * 0.05 * smoothstep(0.1, LONG, _here), bar.along(), 0.024)
		if ahead:
			return h.clasp(t_.harness.chain_end(_side), Vector3.UP.lerp(way, 0.3).normalized(), 0.012)
		return h.clasp(_on_shaft(t_, ON[1], _side), way, 0.034)
	if r.who != f.cook.peer or f.cook.place.distance_to(_between()) > 0.8:
		return null
	return h.clasp(_on_shaft(t_, HOLDS, h.side), way, 0.034)


func pace() -> float:
	if _do == ROLL:                                           # and when it stands, the hands come back to you in peace
		return 0.03 if _home() and _home().who == f.cook.peer else calm(0.24)
	return calm(lerpf(0.18, 0.03, smoothstep(0.0, 0.25, _here)))


func spot() -> Variant:
	var r := _home()
	if r == null:
		return null
	var t_ := r.t
	var bed := t_.cart.global_transform
	if (not on or _do == UNDO) and _pair() >= 0:
		return flat(bed * Vector3(OpenCart.HALF.x + 0.46, 0, _side * (Train.PAIR + 0.80)))
	var beside := flat(bed * Vector3(OpenCart.HALF.x + (ON[0] + ON[1]) * 0.5, 0, _side * 1.02))
	if not on or _do == UNDO:
		return beside
	var in_ := _between()
	if _do == STEP_IN and r.who == 0:                         # one of them is still in there, or in your way
		for h: Horse in [t_.horse, t_.train.horse() if t_.train.there() else null]:
			if h and [-1.15, 0.0, 1.15].any(func(z: float) -> bool: return _near_line(flat(h.global_transform * Vector3(0, 0, z)), f.cook.place, in_) < 0.95):
				return flat(bed * Vector3(OpenCart.HALF.x + 0.46, 0, _side * (Train.PAIR + 1.40))) if t_.train.there() else beside      # of two one needs a step back, and they go by
	return in_


## where one stands between the shafts
func _between() -> Vector2:
	var shafts := _home().t.cart.get_node("Shafts") as Node3D
	return flat(shafts.global_position) + flat(shafts.global_basis.x).normalized() * (HOLDS - 0.44)


static func _near_line(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


func eyes() -> Vector3:
	var r := _home()
	if r == null:
		return super()
	var t_ := r.t
	if _do == UNDO and _pair() >= 0:
		return t_.train.traces[_pair()].grip(0.0) + Vector3.UP * 0.05
	if _do == UNDO:
		return (_on_shaft(t_, ON[0], _side) + _on_shaft(t_, ON[1], _side)) * 0.5 + Vector3.UP * 0.10
	var shafts := t_.cart.get_node("Shafts") as Node3D
	var ahead := flat(shafts.global_basis.x).normalized() * FAR
	return Vector3(f.cook.place.x + ahead.x, _on_shaft(t_, HOLDS, 1.0).y - 0.22, f.cook.place.y + ahead.y)


## (as far as eyes() is: or one would lean back, away from one's own hands)
func eyes_near() -> float:
	return (0.75 if _pair() >= 0 else 0.7) if _do == UNDO else upright()


func on_the_way() -> bool:
	return _do == UNDO and super()


func eyes_low() -> float:
	return 0.40 if _do == UNDO and _pair() >= 0 else 0.0
