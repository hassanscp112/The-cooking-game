class_name Hung
extends Item
## The big pot. It hangs, so nobody can carry it: it swings about the top of its chain when it is touched, and comes to rest again.
## A ladle that moves in it takes it along a little; everybody works that out alone from the ladles they see.
## A push by hand is told to the others, because nobody else can feel it.

const LONG := 1.33               # from the top of the chain to the pot's underside
const FAR := 0.11                # how far it may swing, radians; soup runs over at about twice that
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
var rides := Callable()          # while it isn't on its chain: gives the place where it is, see travel/travel.gd
var _rode := false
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


## it is never loose and never carried
func settle() -> void:
	collision_layer = LAYER
	collision_mask = 0
	freeze = true


func hear(_at: Transform3D, _v: Vector3) -> void:
	pass


func _physics_process(_dt: float) -> void:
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
	return Transform3D(b * _bent(nod), top + b * Vector3(0, -long(), 0))


## from the top of the chain to its underside, as it hangs now
func long() -> float:
	return LONG - lift


## how much of the fire it gets: all of it down in the flames, half in the middle where a soup simmers, high up just enough to stay warm
static func heat(at: float) -> float:
	var k := clampf(inverse_lerp(LOW, HIGH, at), 0.0, 1.0)
	return lerpf(1.0, 0.5, k * 2.0) if k < 0.5 else lerpf(0.5, 0.18, k * 2.0 - 1.0)


## what a friend who comes later must know
func pack() -> PackedByteArray:
	return var_to_bytes(_lift_to)


func unpack(data: PackedByteArray) -> void:
	for o in cargo:                                      # the ladle of your own table: where it is now the others know. In here still, it is taken up again
		o.inside = null
		o.settle()
	cargo.clear()
	_rest.clear()
	var to: Variant = bytes_to_var(data) if data.size() >= 4 else null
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
	if rides.is_valid():
		global_transform = rides.call()
		lean = Vector2.ZERO
		speed = Vector2.ZERO
		collision_layer = 0                              # it pushes nothing off the cart
		_rode = true
		return
	if _rode:
		_rode = false
		settle()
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
	_raise(dt)
	global_transform = hanging(lean, _tilt)
	if chain:
		chain.basis = _bent(lean)
		chain.position = Vector3(0, Tripod.PIVOT, 0) + chain.basis.y * lift      # the rest of it goes up into the lashing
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
			if it == null or it == self or it.card.has("ends"):   # a tray goes through its handle and touches nothing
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
