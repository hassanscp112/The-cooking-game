class_name Hung
extends Item
## The big pot. It hangs, so nobody can carry it: it swings about the top of its chain when it is touched, and comes to rest again.
## On a journey it comes off its hook: two hands take it by its handle, carry it, set it down, or hang it on a hook of the cart, see comes_off().
## A ladle that moves in it takes it along a little; everybody works that out alone from the ladles they see.
## A push by hand is told to the others, because nobody else can feel it.

const LONG := 1.33               # from the top of the chain to the pot's underside
const FAR := 0.11                # how far it may swing, radians; soup runs over at about twice that
const BAIL := 0.593              # from its underside to where a hook goes under its handle
const TELL := 0.08
const LINK := 0.06               # its hook goes into every second link of the chain, this far apart
const LOW := -0.12               # down in the flames
const HIGH := 0.12               # well above them
const SHOTS := {chain = 4, rope = 3, bail = 2}      # cuts in tripod/sound, see SOURCES.md there

var top := Vector3.ZERO          # where the chain hangs from
var chain: Node3D
var lean := Vector2.ZERO         # how far it swings, radians, towards +X and +Z
var speed := Vector2.ZERO
var pull := Vector2.INF          # a hand holds it out here (radians), INF: nobody does
var where := "chain"             # "chain", "cart": on the hook there, "": in somebody's hands, or it stands where they put it
var hook := Callable()           # the hook of the cart: gives the place from which the pot hangs there. Valid only on a journey, see travel/travel.gd
var turn := 0.0                  # how it hangs, seen from above: as the hands brought it
var square := 0.0                # over the fire it turns on its hook until its handle lies across the cook's view: this way, or the other way round. Else that would hang right over the soup
var _turns := false
var legs: Array = Tripod.TURN    # where the three poles round it stand, degrees
var waits_to := Vector3(1, 0, 0.8)      # to this side a ladle leans that waits in it, seen from the camp: at a cook's right hand, beside the pole
const POLE := 0.42               # so far from a pole, seen from the middle, is room for a ladle's handle and a fist, radians
var _free := Soft.new(Vector2.ZERO, 0.75, 0.20)      # the empty chain swings by itself
var _nod := Soft.new(Vector2.ZERO, 0.62, 0.22)       # and the pot under the hands that carry it, or on the cart's hook
var _held_at := Vector3.INF
var _came := Transform3D()       # where the hands let go of it, a finger's breadth away: it slides that far, see travel/gear.gd
var _slides := 0.0
var _held_v := Vector3.ZERO
var lift := 0.0                  # how much higher it hangs than in the middle link, metres
var _lift_to := 0.0
var _lift_v := 0.0
var _hoists := false             # our hand is lifting it
var _link := 0
var _own := false                # that hand is ours
var _tilt := Vector2.ZERO        # the pot nods on its hook, a little late
var _tilt_v := Vector2.ZERO
var _rest := {}                  # ladle -> how it leans in the pot
var _was := {}                   # held thing -> where it was
var _lies := {}                  # what lies or swims in it
var _tell := 0.0
var _creak := 0.0
var _side := 0.0
var _ropes := 0.0
var _voices: Array[AudioStreamPlayer3D] = []
var _last := {}


func _dress() -> void:
	super()
	skin.layers = 2                                      # the fire's own lamp would sit inside it
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## nobody else's hand empties it
func empty_out() -> void:
	pass


## on its hook it is never loose
func settle() -> void:
	if where == "":
		super()
		return
	collision_layer = LAYER
	collision_mask = 0
	freeze = true
	set_physics_process(true)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func hear(at: Transform3D, v: Vector3) -> void:
	if where == "":
		super(at, v)


## From now on it can be taken off its hook, and `at` is the one on the cart. An invalid one: it is over, it hangs where it always does
func comes_off(at: Callable) -> void:
	hook = at
	if at.is_valid():
		card = card.duplicate(true)
		card.two = true
		card.spot = Vector3(0, -0.62, -0.56)             # its handle is before you, and you look down into it
		axis_lock_angular_x = true                       # set down it stands
		axis_lock_angular_z = true
	else:
		card = Cards.all[kind]
		turn = 0.0
		for h in holders.duplicate():
			kitchen.release(h)
	hang("chain", 0.0)


func hang(place: String, how := 0.0) -> void:
	_came = global_transform if is_inside_tree() else Transform3D()
	_slides = TravelGear.SLIDES if hook.is_valid() else 0.0
	where = place
	turn = how if is_finite(how) else 0.0
	_turns = place == "chain"
	lift = 0.0
	_lift_to = 0.0
	lean = Vector2.ZERO
	speed = Vector2.ZERO
	pull = Vector2.INF
	_held_at = Vector3.INF
	if place == "chain":                                 # its ladle came along on any side: now it waits where one gets at it
		for o in cargo:
			if o.kind == "ladle":
				_rest[o.id] = leaning(o, waits())
	if hook.is_valid():
		mass = 30.0
		if place == "chain":
			card.hangs = true
		else:
			card.erase("hangs")
	settle()


func hold_changed() -> void:
	if holders and where != "":                          # off the hook it goes
		_say("bail", global_position + Vector3.UP * 0.6, 0.8)
		if where == "chain":
			_free.now = Vector2.ZERO
			_free.speed = Vector2(randf_range(-0.5, 0.5), 0.8)
			_say("chain", top + Vector3.DOWN * 0.6, 0.6)
		hang("")
	_nod.jump(Vector2.ZERO)
	_held_at = Vector3.INF
	if hook.is_valid():
		mass = 4.0 if holders else 30.0                  # what a hand can still move about without lagging behind
	piled = not holders.is_empty()                       # the ladle that leans in it stays
	super()


## Two fists round its handle, one on each side of the middle. `side`: which hand of the cook who takes it
func under(side: float, at := global_transform) -> Transform3D:
	var c := kitchen.my_cook()
	if holders:
		c = holders[0].cook
	var to_right := (at.basis.inverse() * c.facing().x).x if c else 1.0
	var s := side if to_right >= 0.0 else -side
	var near := Vector3(s * 0.11, 0.55, 0)
	var back := Vector3(0, 0.25, 1.0 if to_right >= 0.0 else -1.0).normalized()
	return Grips.easy({grips = [{bar = Vector3(s * 0.045, 0.583, 0), to = Vector3(s * 0.185, 0.512, 0), r = 0.012, back = Vector3.UP, diag = 0.0}]}, side, near, back, Vector3.UP)


func grip_for(side: float, near: Vector3, arm: Vector3) -> Transform3D:
	return under(side) if hook.is_valid() else super(side, near, arm)


func use_grip(side: float, was: Transform3D, arm: Vector3) -> Transform3D:
	return under(side) if hook.is_valid() else super(side, was, arm)


func easy_grip(side: float, near: Vector3, arm: Vector3, at := global_transform) -> Transform3D:
	return under(side, at) if hook.is_valid() else super(side, near, arm, at)


## a hand on its rim: while one stirs or pours nobody holds it by its handle, that stands over the soup
func rim_grip(side: float, near: Vector3, arm: Vector3) -> Transform3D:
	return super.easy_grip(side, near, arm)


## A ladle is to lean to this side of the world, but not into one of the poles: the same in the pot's own space, however that hangs
func beside_poles(arm: Vector3) -> Vector3:
	var a := atan2(arm.x, arm.z)
	if where == "chain":
		for d: float in legs:
			var pole := atan2(sin(deg_to_rad(d)), -cos(deg_to_rad(d))) + square
			var gap := angle_difference(pole, a)
			if absf(gap) < POLE:
				a = pole + (POLE if gap >= 0.0 else -POLE)
				break
	return (global_basis.inverse() * Vector3(sin(a), 0, cos(a)) * Vector3(1, 0, 1)).normalized()


## where a waiting ladle leans, in its own space, once it hangs still
func waits() -> Vector3:
	return (Basis(Vector3.UP, _still_turn()).inverse() * Basis(Vector3.UP, square) * waits_to).normalized()


## as it was brought its handle is nearer to one end or to the other
func _still_turn() -> float:
	return square + (0.0 if absf(angle_difference(square, turn)) <= PI * 0.5 else PI)


## nobody forgets it, and it never hops anywhere by itself
func stays() -> float:
	return INF


func one_of_many() -> bool:
	return false


## in the hands it hangs from its handle, always upright, and sways a little when they move
func wanted() -> Transform3D:
	var t := super()
	var bail := t * Vector3(0, 0.583, 0)
	var x := t.basis.x
	x = Vector3(x.x, 0, x.z).normalized() if Vector2(x.x, x.z).length() > 0.1 else Vector3.RIGHT
	var level := Basis(x, Vector3.UP, x.cross(Vector3.UP))
	level = _bent(_nod.now) * level
	return Transform3D(level, bail - level * Vector3(0, 0.583, 0))


func follow(dt: float) -> void:
	var at := holders[0].aim.origin
	if _held_at != Vector3.INF and dt > 0.0:
		var v := (at - _held_at) / dt
		var push := (_held_v - v).limit_length(0.6)
		_nod.speed += Vector2(push.x, push.z) * 0.35
		_held_v = _held_v.lerp(v, 1.0 - exp(-12.0 * dt))
	else:
		_held_v = Vector3.ZERO
	_held_at = at
	_nod.follow(Vector2.ZERO, dt)
	_nod.now = (_nod.now as Vector2).limit_length(0.09)
	super(dt)
	_keep_ladles(dt)


func _physics_process(dt: float) -> void:
	if where == "":
		super(dt)
		return
	quiet = 9.0                                          # nothing to tell about its place
	if (Engine.get_physics_frames() + id) % 4:
		return
	var now := {}
	for o in kitchen.riders(self):
		if o.inside or o.holders or o.kind == "ladle":
			continue
		now[o.id] = true
		if not _lies.has(o.id):                          # it fell in: the pot feels it
			var d := o.global_position - global_position
			nudge((Vector2(d.x, d.z) * 0.7 + Vector2(o.linear_velocity.x, o.linear_velocity.z) * 0.12).limit_length(0.12) * clampf(o.mass * 4.0, 0.4, 1.0))
	_lies = now


func is_vessel() -> bool:
	return true


## how it hangs at a swing of `l`
func hanging(l: Vector2, nod := Vector2.ZERO) -> Transform3D:
	var b := _bent(l)
	return Transform3D(b * _bent(nod) * Basis(Vector3.UP, turn), top + b * Vector3(0, -long(), 0))


## from the top of the chain to its underside, as it hangs now
func long() -> float:
	return LONG - lift


## how much of the fire it gets: all of it down in the flames, half in the middle where a soup simmers, high up just enough to stay warm
static func heat(at: float) -> float:
	var k := clampf(inverse_lerp(LOW, HIGH, at), 0.0, 1.0)
	return lerpf(1.0, 0.5, k * 2.0) if k < 0.5 else lerpf(0.5, 0.18, k * 2.0 - 1.0)


## what a friend who comes later must know
func pack() -> PackedByteArray:
	return var_to_bytes([_lift_to, where, _still_turn() if where == "chain" else turn] if hook.is_valid() else _lift_to)


func unpack(data: PackedByteArray) -> void:
	for o in cargo:                                      # the ladle of your own table: where it is now the others know. In here still, it is taken up again
		o.inside = null
		o.settle()
	cargo.clear()
	_rest.clear()
	var to: Variant = bytes_to_var(data) if data.size() >= 4 else null
	if to is Array and to.size() == 3:
		if hook.is_valid() and to[1] in ["chain", "cart", ""] and (to[2] is float or to[2] is int):
			hang(to[1], to[2])
		to = to[0]
	if to is float and is_finite(to):
		_lift_to = clampf(to, LOW, HIGH)
		lift = _lift_to
		_link = roundi(lift / LINK)


## a ladle left in it: the bowl down on the side of `arm`, where a cook stands, and the long shaft on the rim, so the grip waits for the hand
## (in the pot's own space)
func leaning(it: Item, arm: Vector3) -> Transform3D:
	var bar: Vector3 = it.card.solid[1].bar
	var stick: Vector3 = (it.card.solid[1].to - bar).normalized()
	var level := Basis(Vector3.UP, atan2(arm.x, arm.z))
	var w: Array = card.solid[0].wall
	var low := arm * 0.055 + Vector3.UP * (float(card.solid[0].floor) + it.deep() + 0.034)
	var rest := arm * (float(w[-1][0]) - 0.004) + Vector3.UP * (float(w[-1][1]) + 0.016)
	var b := level
	for i in 4:                                          # the shaft does not start in the middle of the bowl
		b = Basis(Quaternion(level * stick, (rest - (low + b * bar)).normalized())) * level
	return Transform3D(b, low)


func _bent(l: Vector2) -> Basis:
	var a := l.length()
	return Basis(Vector3(-l.y, 0, l.x) / a, a) if a > 0.00001 else Basis()


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	if where != "chain":
		_free.follow(Vector2.ZERO, dt)
		_hang_chain(_bent(_free.now), 0.0)
		if where == "cart":
			_on_hook(dt)
		elif holders.is_empty() or not mine():
			_keep_ladles(dt)
		return
	var push := _ladles(dt)
	var steps := maxi(1, ceili(dt * 120.0))
	var h := dt / steps
	for i in steps:
		var acc := -lean * (9.8 / LONG * 1.15) - speed * 0.55 + push
		if pull != Vector2.INF:
			acc = (pull - lean) * 130.0 - speed * 19.0
		speed += acc * h
		lean += speed * h
		if lean.length() > FAR:                          # the chain groans, and that is it
			var out := lean.normalized()
			lean = out * FAR
			speed -= out * maxf(0.0, speed.dot(out)) * 1.15
		_tilt_v += (-_tilt * 60.0 - _tilt_v * 3.2 - acc * 0.16) * h
		_tilt += _tilt_v * h
	_tilt = _tilt.limit_length(0.05)
	if _turns:
		var to := _still_turn()
		turn = lerp_angle(turn, to, 1.0 - exp(-5.0 * dt))
		if absf(angle_difference(turn, to)) < 0.002:
			turn = to
			_turns = false
	_raise(dt)
	global_transform = hanging(lean, _tilt)
	if _slides > 0.0:
		global_transform = TravelGear.slid(_came, global_transform, _slides)
		_slides -= dt
	_hang_chain(_bent(lean), lift)
	_keep_ladles(dt)
	_sound(dt)
	if _own and kitchen.linked() and multiplayer.get_peers():
		_tell += dt
		if _tell > TELL:
			_tell = 0.0
			_hear_pull.rpc(pull)
	if _hoists and kitchen.linked() and multiplayer.get_peers():
		_tell += dt
		if _tell > TELL:
			_tell = 0.0
			_hear_lift.rpc(_lift_to)


## the rest of it goes up into the lashing
func _hang_chain(b: Basis, up: float) -> void:
	if chain and not hook.is_valid():
		chain.basis = b
		chain.position = Vector3(0, Tripod.PIVOT, 0) + b.y * up
	elif is_instance_valid(chain):                       # that of the poles one carries, see travel/fold_tripod.gd
		chain.basis = b
		chain.position = b.y * up


## on the hook of a cart that rolls: it sways behind it
func _on_hook(dt: float) -> void:
	var at: Transform3D = hook.call()
	if _held_at != Vector3.INF and dt > 0.0:
		var v := ((at.origin - _held_at) / dt).limit_length(4.0)
		var push := (_held_v - v).limit_length(0.25)
		_nod.speed += Vector2(push.x, push.z) * 0.8
		_held_v = _held_v.lerp(v, 1.0 - exp(-12.0 * dt))
	else:
		_held_v = Vector3.ZERO
	_held_at = at.origin
	_nod.follow(Vector2.ZERO, dt)
	_nod.now = (_nod.now as Vector2).limit_length(0.10)
	global_transform = Transform3D(_bent(_nod.now) * Basis(Vector3.UP, at.basis.get_euler().y + turn), at.origin) * Transform3D(Basis(), Vector3(0, -BAIL, 0))
	if _slides > 0.0:
		global_transform = TravelGear.slid(_came, global_transform, _slides)
		_slides -= dt
	_keep_ladles(dt)


## A ladle that is let go in it leans on the rim and swings along. It would slide down into the soup if it were left to the physics
func _keep_ladles(dt: float) -> void:
	for it: Item in kitchen.of("ladle"):
		if it.holders or it.inside:
			continue
		var p := global_transform.affine_inverse() * it.global_position
		if p.y < 0.0 or p.y > 0.40 or Vector2(p.x, p.z).length() > 0.27:
			continue
		var arm := global_basis.inverse() * (it.global_basis * Vector3(0, 0, 1))
		arm = Vector3(arm.x, 0, arm.z)
		cargo.append(it)
		it.inside = self
		it.seat = global_transform.affine_inverse() * it.global_transform
		it.settle()
		it.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_rest[it.id] = leaning(it, arm.normalized() if arm.length() > 0.1 else Vector3.FORWARD)
	for it in cargo:
		if _rest.has(it.id):
			it.seat = it.seat.interpolate_with(_rest[it.id], 1.0 - exp(-14.0 * dt))
		it.global_transform = global_transform * it.seat


## what moves in it, or along it, takes it with it
func _ladles(dt: float) -> Vector2:
	var out := Vector2.ZERO
	for c: Cook in kitchen.cooks.values():
		for h in c.hands:
			var it := h.held
			if it == null or it == self:
				continue
			var p := it.global_position
			var was: Vector3 = _was.get(it.id, p)
			_was[it.id] = p
			var q := global_transform.affine_inverse() * p
			if q.y > 0.36 or q.y < -0.05 or Vector2(q.x, q.z).length() > 0.36:
				continue
			var v := ((p - was) / maxf(dt, 0.001)).limit_length(1.6)
			var mine_v := speed * LONG
			out += (Vector2(v.x, v.z) - mine_v) * 0.55
	return out


## a thing falls in or knocks against it
func nudge(p: Vector2) -> void:
	speed += p / LONG
	if p.length() > 0.02:
		_say("bail", global_position + Vector3.UP * 0.6, clampf(p.length() * 5.0, 0.2, 0.7))


## the hand on its rim. `to`: how far it holds the pot out, metres; INF lets go
func held_out(to: Vector2) -> void:
	var was := pull
	pull = (to / LONG).limit_length(FAR) if to != Vector2.INF else Vector2.INF
	_own = true
	if was == Vector2.INF and to != Vector2.INF:
		_say("bail", global_position + Vector3.UP * 0.6, 0.4)
	if to == Vector2.INF:
		_own = false
		if was != Vector2.INF and kitchen.linked() and multiplayer.get_peers():
			_hear_go.rpc(lean, speed)


@rpc("any_peer", "unreliable_ordered", "call_remote", 6)
func _hear_pull(to: Vector2) -> void:
	if not _own and (to == Vector2.INF or to.is_finite()):
		pull = to if to == Vector2.INF else to.limit_length(FAR)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_go(l: Vector2, v: Vector2) -> void:
	if not _own and l.is_finite() and v.is_finite():
		pull = Vector2.INF
		lean = l.limit_length(FAR)
		speed = v.limit_length(1.0)


## it is heavy: it comes along slowly, and every link it passes clinks
func _raise(dt: float) -> void:
	var was := lift
	var e := Glide.ease_to(lift, _lift_v, _lift_to, 0.30, dt)
	lift = clampf(e.x, LOW - 0.01, HIGH + 0.01)
	_lift_v = clampf(e.y, -0.55, 0.55)
	if absf(lift - was) < 0.000001:
		return
	var n := roundi(lift / LINK)
	if n != _link:
		_link = n
		speed += Vector2(randf_range(-0.02, 0.02), randf_range(-0.02, 0.02))
		_say("chain", global_position + Vector3.UP * 0.75, 0.5)


## the hand on its handle holds it this high
func hoisted(to: float) -> void:
	if not _hoists:
		_say("bail", global_position + Vector3.UP * 0.6, 0.35)
	_hoists = true
	_lift_to = clampf(to, LOW, HIGH)


## let go: the hook drops into the nearest link
func hook_in() -> void:
	if not _hoists:
		return
	_hoists = false
	_lift_to = clampf(roundf(_lift_to / LINK) * LINK, LOW, HIGH)
	_say("bail", global_position + Vector3.UP * 0.6, 0.6)
	if kitchen.linked() and multiplayer.get_peers():
		_hear_hook.rpc(_lift_to)


@rpc("any_peer", "unreliable_ordered", "call_remote", 6)
func _hear_lift(to: float) -> void:
	if not _hoists and is_finite(to):
		_lift_to = clampf(to, LOW, HIGH)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_hook(to: float) -> void:
	if is_finite(to):
		_hoists = false
		_lift_to = clampf(to, LOW, HIGH)
		_say("bail", global_position + Vector3.UP * 0.6, 0.6)


func calm() -> void:
	_lift_to = 0.0
	_hoists = false
	lean = Vector2.ZERO
	speed = Vector2.ZERO
	pull = Vector2.INF
	_own = false


## Where it turns round the links shift, and when it went far the rope up there creaks as well
func _sound(dt: float) -> void:
	_creak = maxf(0.0, _creak - dt)
	var s := lean.dot(speed)
	var far := lean.length() / FAR
	if _side > 0.0 and s <= 0.0 and far > 0.12 and _creak <= 0.0:
		_creak = 0.45
		_say("chain", top + Vector3.DOWN * 0.6, clampf(far, 0.2, 1.0) * 0.55)
		_ropes += far
		if _ropes > 0.7:
			_ropes = 0.0
			_say("rope", top, clampf(far, 0.3, 1.0) * 0.6)
	_side = s


func _say(what: String, at: Vector3, loud: float) -> void:
	if not Sfx.on or loud < 0.02:
		return
	var n := randi() % int(SHOTS[what])
	if n == int(_last.get(what, -1)):
		n = (n + 1) % int(SHOTS[what])
	_last[what] = n
	if _voices.size() < 3:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 1.6
		p.max_distance = 14.0
		p.top_level = true
		add_child(p)
		_voices.append(p)
	else:
		_voices.append(_voices.pop_front())
	var v := _voices[-1]
	v.stream = load("res://tripod/sound/%s_%d.ogg" % [what, n])
	v.global_position = at
	v.volume_db = linear_to_db(loud) + Sfx.LIFT
	v.pitch_scale = randf_range(0.92, 1.04)
	v.play()
