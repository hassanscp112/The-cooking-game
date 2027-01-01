class_name Limb
extends Food
## A part of an animal: a leg, a shoulder, half of the ribs. A food like any other, cut anywhere, thrown in any pot. As long as it sits on its animal
## it moves with that (Food.sit_on). What it doesn't share with other food is its crust: what the fire over the spit did to every place of it.

const LOOK := preload("res://animals/limb.gdshader")
const DRY := Color(0.86, 0.68, 0.42)      # a bird done over the fire, under its crust, as BIRD in part.gd
const BROTHY := Color(0.80, 0.63, 0.25)   # and done in the soup: yellow, never the colour of skin
const DICED := preload("res://animals/limb_diced.gdshader")

var crust: RoastCrust
var net: RoastCrust.Spots
var homing := 0.0                            # so many seconds more it is on its way through the air to
var _leap := []                              # [from, to, how far aside, seconds]
var seared := PackedFloat32Array()           # how brown each of its cut faces got over a fire since then, see Lump.face_of()
var _damp := PackedFloat32Array()            # and how wet they still are
var _cut_so_far := 0
var _sides := {}                             # number of a cut -> [its middle, the way it looks, how large], in the whole part
var _sides_of: Lump                          # for this shape
var had := 0.0                               # so done it was when it came off. What it got since then it got all over, see set_cooked()


func reshape(l: Lump, at: Vector3, mesh: Mesh = null) -> void:
	super(l, at, mesh)
	net = RoastCrust.of(kind)
	if crust == null:
		crust = RoastCrust.new()
	if seared.is_empty():
		seared.resize(Lump.FACES)
		_damp.resize(Lump.FACES)
		_damp.fill(0.9)
	_paint.shader = LOOK
	_paint.set_shader_parameter("warmth", traits.shade)
	_paint.set_shader_parameter("sheet", traits.sheet)
	_paint.set_shader_parameter("crust", crust.picture())
	if l.faces > _cut_so_far:                                # the newest cut is fresh, whatever had its number before
		_cut_so_far = l.faces
		seared[Lump.face_of(l.faces)] = 0.0
		_damp[Lump.face_of(l.faces)] = 0.9
	_paint.set_shader_parameter("cuts", seared)


func show_dice(d: Dice, arrays: Array, jump: bool) -> void:
	super(d, arrays, jump)
	_paint.shader = DICED


## what is cut off an animal that still turns over its fire has seen enough of it. Two pieces of a leg that lies on the board share one crust
func sprout() -> Food:
	var f := Limb.new()
	f.shrunk = shrunk
	f.had = had
	f.crust = crust.copy() if on_body else crust
	f.seared = seared.duplicate()
	f._damp = _damp.duplicate()
	return f


## What a cut uncovered browns too. `heat`: asked with a place and the way it looks, both in the world. How hot the hottest was
func sear(secs: float, at_: Transform3D, heat: Callable) -> float:
	_find_sides()
	var most := 0.0
	for k: int in _sides:
		var s: Array = _sides[k]
		var h: float = heat.call(at_ * (s[0] as Vector3), at_.basis * (s[1] as Vector3))
		most = maxf(most, h)
		_damp[k] = Browning.dry(_damp[k], h, secs)
		h *= lerpf(1.0, RoastCrust.BASTES, smoothstep(RoastCrust.BASTED.x, RoastCrust.BASTED.y, seared[k]))      # as its skin does
		seared[k] = Browning.brown(seared[k], h, _damp[k], secs * RoastCrust.SEARS)
	if most > 0.02:
		_paint.set_shader_parameter("cuts", seared)
	return most


## all that the knife has uncovered on it, by the number of the cut
func _find_sides() -> void:
	if _sides_of == lump:
		return
	_sides_of = lump
	_sides.clear()
	for i in range(0, lump.t.size(), 3):
		var a := lump.t[i]
		if lump.uv[a].x > -0.5:
			continue
		var p := lump.p[a]
		var q := lump.p[lump.t[i + 1]]
		var r := lump.p[lump.t[i + 2]]
		var big := (q - p).cross(r - p).length()
		var s: Array = _sides.get_or_add(int(lump.uv[a].y + 0.5), [Vector3.ZERO, lump.n[a], 0.0])
		s[0] += (p + q + r) / 3.0 * big
		s[2] += big
	for k: int in _sides.keys():
		if _sides[k][2] <= 1e-9:
			_sides.erase(k)
		else:
			_sides[k][0] /= _sides[k][2]


## which way the largest face looks that a knife made on it, in its own space
func cut_side() -> Vector3:
	_find_sides()
	var best := Vector3.ZERO
	var large := 0.0
	for k: int in _sides:
		if _sides[k][2] > large:
			large = _sides[k][2]
			best = _sides[k][1]
	return (form * best).normalized() if best else best


func take_seared(all: PackedFloat32Array) -> void:
	if all.size() == Lump.FACES:
		seared = all
		_paint.set_shader_parameter("cuts", seared)


## another crust, from a friend
func take_crust(c: RoastCrust) -> void:
	crust = c
	_paint.set_shader_parameter("crust", c.picture())


## its bones don't shrink, so it only draws back from them a little, and it never lies down like a cloth
func _shape_of(done: float, gone: float, melted: float, wet: bool) -> Vector3:
	var s := super(done, gone, melted, wet)
	return Vector3(lerpf(1.0, s.x, 0.40), lerpf(1.0, s.y, 0.40), 0.0)


func _soft_of(done: float, shape: Vector3, melted: float, wet: bool) -> float:
	return super(done, shape, melted, wet) * 0.25


func set_cooked(much: float) -> void:
	var all := soft()                                        # done all through
	if all > 0.0 and (kind.begins_with("chicken") or kind.begins_with("duck") or kind.begins_with("turkey")):
		_paint.set_shader_parameter("done_light", DRY.lerp(BROTHY, all))
	if on_body and all <= 0.0:                               # the crust shows it better
		had = much
		super(maxf(1.0, much) if much > 1.0 else 0.0)
	elif much > 1.0:
		super(much)
	elif much <= had + 0.01:
		super(all)
	else:
		super(maxf(all, (much - had) / maxf(0.05, 1.0 - had)))


## How far soup or a dry pot has cooked it, 0 to 1: that goes through all of it, and is no matter of its crust
func soft() -> float:
	var m := Morsels.at(kitchen)
	if m == null:
		return 0.0
	var is_ := m.of(self)
	return clampf(maxf(is_.gave / maxf(float(Larder.line(kind).gives), 0.01), is_.done if is_.how == "pan" else 0.0), 0.0, 1.0)


## the blade is through: nothing pins it any more
func let_go() -> void:
	_still_until = 0
	_pinned = false
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	settle()


## a leg on an animal that is laid down flies nowhere: no hand shall catch it
func pace() -> Vector3:
	return Vector3.ZERO if on_body or homing > 0.0 else super.pace()


## A leap to somewhere, in an arc that nothing on the way can spoil. `aside`: so far it swings out at the half of it, not to fly past somebody's nose
## `lies`: how it lies when it gets there, or nothing: then it tumbles as it likes
func leap(to: Vector3, secs: float, aside: Vector3, high := 0.35, lies: Variant = null) -> void:
	homing = secs
	_leap = [global_position, to, aside + Vector3.UP * high, secs, global_basis.orthonormalized().get_rotation_quaternion(), lies]


func home_in(dt: float) -> void:
	homing -= dt
	if homing <= 0.0 or not mine() or holders:
		homing = 0.0
		linear_velocity = Vector3.DOWN * 0.3
		settle()
		return
	freeze = false
	collision_mask = 0
	var u: float = 1.0 - homing / _leap[3]
	linear_velocity = ((_leap[0] as Vector3).lerp(_leap[1], u) + _leap[2] * sin(u * PI) - global_position) / dt
	if _leap[5] != null:
		collision_layer = 0                                   # nothing it flies past shall knock it over
		var to: Quaternion = (_leap[4] as Quaternion).slerp((_leap[5] as Basis).get_rotation_quaternion(), smoothstep(0.0, 1.0, u))
		var by := to * global_basis.orthonormalized().get_rotation_quaternion().inverse()
		by = -by if by.w < 0.0 else by
		angular_velocity = by.get_axis() * by.get_angle() / dt if by.get_angle() > 0.0005 else Vector3.ZERO


## where it is going to lie
func goal() -> Vector3:
	return _leap[1] if homing > 0.0 else global_position


func set_fire(much: float, way := Vector3.DOWN, round_ := 0.0) -> void:
	_paint.set_shader_parameter("fire", much)
	_paint.set_shader_parameter("fire_way", way)
	_paint.set_shader_parameter("fire_round", round_)


## How done the crust makes it, and how brown: what is cut from the middle is rarer than the rim. [done, brown, black]
func by_crust() -> Array:
	if lump == Foods.whole(kind):
		return [crust.done_all(net), crust.brown_all(), crust.black_all()]
	_find_sides()
	var bare := 0.0
	var tan_ := 0.0
	for k: int in _sides:
		bare += _sides[k][2]
		tan_ += _sides[k][2] * seared[k]
	bare *= 0.5                                              # square metres
	tan_ *= 0.5
	var c := lump.middle
	var done := crust.done_at(net, c)
	var brown := 0.0
	var black := 0.0
	var step_ := maxi(1, _pts.size() / 10)
	var n := 0
	var back := form.inverse()
	for i in range(0, _pts.size(), step_):
		var p := back * _pts[i] + mid
		done += crust.done_at(net, c.lerp(p, 0.55)) + crust.done_at(net, c.lerp(p, 0.90))
		var b := crust.brown_at(net, p)
		if tan_ > 0.0:                                          # its outermost points lie on the rim of its cuts as well
			b = maxf(b, lerpf(b, tan_ / bare, 0.6))
		brown += b
		black += float(b > Browning.DARK + 0.06)
		n += 1
	return [done / (1.0 + n * 2.0), brown / n, black / n]


## the kitchen's own rules for food hear how done and brown it is. Only the host says it
func judged(how := "spit") -> void:
	var m := Morsels.at(kitchen)
	if m == null:
		return
	var by := by_crust()
	var more := maxf(0.0, m.of(self).done - had) if not on_body or soft() > 0.0 else 0.0
	had = by[0]
	m.tell(self, {done = by[0] + more, brown = by[1], black = by[2], how = how, heat = 30.0 + 55.0 * minf(1.0, by[0])})


## it hangs beside the camp fire, or was just taken off or put on there
func hold_changed() -> void:
	super.hold_changed()
	var r := Roast.at(kitchen)
	if r == null or on_body is Animal:
		return
	if holders:
		r.taken(self)
	elif mine():
		r.put_down(self)


## a whole leg is a thing one carries by its shank; nobody wants one that hangs on an animal in the way of the eye while that is carried
func settle() -> void:
	super.settle()
	if on_body and on_body.holders:
		collision_layer = CARRIED
