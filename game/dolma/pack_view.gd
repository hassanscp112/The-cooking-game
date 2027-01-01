class_name PackView
extends Node3D
## What one sees of a packed pot, or of the cake on the tray.

const DROP := 0.13               # seconds a piece settles where a hand has laid it, or slides from a turner

var pack: Pack
var rolls: WrapsView
var cups: VegView                # vegetables and ribs, once there are any
var _born: Array[float] = []
var _from: Array[Transform3D] = []
var _hops: Array[float] = []
var _wait := 0.0
var _deep := false
var _small := false              # a portion on a plate, seen from near


## `deep`: in a pot, not on a tray
func _init(p: Pack, deep := false) -> void:
	pack = p
	_deep = deep
	_small = not p.walls.is_empty()
	rolls = WrapsView.new(16 if _small else 120, not _small)
	if deep:
		rolls.no_shade()
	add_child(rolls)
	_box()


var _juice: MeshInstance3D       # what has run out from under it, on a tray or a plate
var _ran := 0.0


## red and shining round everything that has been cooked in sauce
func _runs(dt: float) -> void:
	var wet := 0.0
	if pack.cake and not _deep:
		for w in pack.what:
			wet += w.sauce * smoothstep(0.3, 0.8, w.skin)
		wet /= maxi(pack.what.size(), 1)
	if wet < 0.12:
		if _juice:
			_juice.visible = false
		return
	if _juice == null:
		_juice = MeshInstance3D.new()
		var m := PlaneMesh.new()
		m.size = Vector2.ONE * (pack.r * 2.0 + 0.16)
		_juice.mesh = m
		_juice.material_override = ShaderMaterial.new()
		_juice.material_override.shader = preload("res://dolma/juice.gdshader")
		_juice.material_override.set_shader_parameter("mine", pack.what[0].seed * 40.0)
		_juice.material_override.set_shader_parameter("edge", _room())
		_juice.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_juice)
	_juice.visible = true
	_ran = minf(_ran + dt / 2.6, 1.0)
	var e := 1.0 - pow(1.0 - _ran, 2.0)
	var wide := 0.0
	for t in pack.at:
		wide = maxf(wide, minf(Vector2(t.origin.x, t.origin.z).length(), pack.r))
	_juice.position.y = pack.low + (0.0008 if not _small else 0.0022)
	_juice.material_override.set_shader_parameter("reach", (wide + (0.012 if _small else 0.020)) * lerpf(0.86, 1.0, e) + (0.022 if _small else 0.030) * minf(wet, 1.0) * e)


## how wide the flat part of what they lie on is
func _room() -> float:
	return pack.r - 0.004 if _small else 0.166


func _box() -> void:
	var b := AABB(Vector3(-pack.r - 0.03, -0.02, -pack.r - 0.03), Vector3(pack.r * 2 + 0.06, 0.30, pack.r * 2 + 0.06))
	rolls.room(b)
	if cups:
		cups.room(b)


## the newest pieces fall from here, in the vessel's space. `each`: or every one from a place of its own
func falls(many: int, from: Vector3, each: Array[Vector3] = []) -> void:
	_room_for_all()
	for i in range(maxi(0, pack.what.size() - many), pack.what.size()):
		_born[i] = 0.0
		_hops[i] = 0.03
		var k := i - (pack.what.size() - many)
		_from[i] = Transform3D(pack.at[i].basis, each[k] if k >= 0 and k < each.size() else from)


## a hand has just laid the newest one down: it was there, in the vessel's space
func laid(from: Transform3D) -> void:
	_room_for_all()
	_born[-1] = 0.0
	_hops[-1] = 0.0
	_from[-1] = from.orthonormalized()


func _room_for_all() -> void:
	while _born.size() < pack.what.size():
		_born.append(9.0)
		_from.append(Transform3D())
		_hops.append(0.0)


## The pot comes off, and everything moves to its new place as soon as it is free: the pot's rim passes it at `speed` metres a second
func tumbles(to: Array[Transform3D], speed: float) -> void:
	_was = pack.at.duplicate()
	pack.at = to
	pack.heights()
	_free = 0.0
	_speed = maxf(speed, 0.12)


## the pot's rim is so high over the tray now
func freed(high: float) -> void:
	_rim = maxf(_rim, high)


var _was: Array[Transform3D] = []
var _free := -1.0
var _speed := 0.3
var _rim := 0.0
var _go: Array[float] = []


## where the steam comes out of it
func level() -> float:
	if _level < 0.0:
		_level = maxf(pack.level(), 0.0)
	return _level


var _level := -1.0
var _simmer: Simmer              # the sauce that boils up between them


func frame(dt: float, near: bool) -> void:
	if _deep and near and (pack.boil > 0.05 or _simmer and not _simmer.quiet()):
		if _simmer == null:
			_simmer = Simmer.new(AABB(Vector3(-pack.r, 0, -pack.r), Vector3(pack.r * 2, 0.25, pack.r * 2)))
			add_child(_simmer)
		_simmer.frame(pack, dt)
	if _free >= 0.0:
		_free += dt
		_rim += dt * _speed * 0.3
		while _go.size() < _was.size():
			_go.append(0.0)
		var over := true
		for i in _was.size():
			if _rim > _was[i].origin.y - 0.01 or _free > 1.6:
				_go[i] += dt
			over = over and _go[i] > 0.62
		pack.changed = true
		if over:
			_free = -1.0
			_was.clear()
			_go.clear()
	_wait -= dt
	var busy := false
	for i in _born.size():
		if _born[i] < DROP + 0.05:
			_born[i] += dt
			busy = true
	if _born.size() > pack.what.size():
		_born.resize(pack.what.size())
		_from.resize(pack.what.size())
		_hops.resize(pack.what.size())
	if _ran < 1.0 or pack.changed:
		_runs(dt)
	if not busy and not pack.changed and (_wait > 0.0 or not near):
		return
	_wait = 0.6
	pack.changed = false
	_level = -1.0
	draw()


func draw() -> void:
	var n := 0
	var m := 0
	var dyed := false
	for i in pack.what.size():
		var w := pack.what[i]
		var t := pack.at[i]
		if i < _born.size() and _born[i] < DROP:
			var e := clampf(_born[i] / DROP, 0.0, 1.0)
			var b := _from[i].basis
			if b.x.dot(t.basis.x) < 0.0 and pack.what[i].rolled():             # a roll has no front: it turns the short way
				b = b * Basis(Vector3.UP, PI)
			t = Transform3D(Basis(b.get_rotation_quaternion().slerp(t.basis.get_rotation_quaternion(), e)), _from[i].origin.lerp(t.origin, e) + Vector3.UP * _hops[i] * sin(e * PI))
		if _free >= 0.0 and i < _was.size():
			t = _path(_was[i], t, _go[i] if i < _go.size() else 0.0)
		if cups == null and not w.rolled():
			cups = VegView.new(16 if _small else 60, true)
			if _deep:
				cups.no_shade()
			add_child(cups)
			_box()
		if w.fill and not dyed:
			dyed = true
			rolls.dress(w.fill)
			if cups:
				cups.dress(w.fill)
		if w.rolled() and n < rolls.leaves.multimesh.instance_count:
			rolls.put(n, t * Transform3D(Basis(), Vector3(0, -w.girth(), Wrap.LONG * w.scale())), w, 1.0 + w.tight)
			n += 1
		elif not w.rolled() and m < cups.many():
			cups.put(m, t, w)
			m += 1
	rolls.count(n)
	if cups:
		cups.count(m)


## from where it was in the cake to where it comes to lie: out, over the edge and down
func _path(a: Transform3D, b: Transform3D, secs: float) -> Transform3D:
	var far := Vector2(a.origin.x - b.origin.x, a.origin.z - b.origin.z).length()
	var long := 0.30 + 0.30 * clampf(far / 0.12, 0.0, 1.0)
	var e := clampf(secs / long, 0.0, 1.0)
	var out := 1.0 - (1.0 - e) * (1.0 - e)
	var p := a.origin.lerp(b.origin, out)
	p.y = lerpf(a.origin.y, b.origin.y, e * e if far > 0.03 else smoothstep(0.0, 1.0, e))
	var q := Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), out))
	if far > 0.05 and e < 1.0:                               # it rolls over on its way
		q = Basis(Vector3(b.origin.z - a.origin.z, 0, a.origin.x - b.origin.x).normalized(), -TAU * (1.0 - out)) * q
	return Transform3D(q, p)


# ---------------------------------------------------------------- several eat from it, see travelers/feast.gd

var _most := 1


func left() -> float:
	_most = maxi(_most, pack.what.size())
	return float(pack.what.size()) / _most


## the next one on the side of whoever sits at `from`, as a place in the pack
func next_bite(from: Vector3) -> Vector2:
	var q := to_local(from)
	var i := pack.next(Vector2(q.x, q.z).limit_length(pack.r * 0.8), 1.0)
	return Vector2(-1, -1) if i < 0 else Vector2(pack.at[i].origin.x, pack.at[i].origin.z)


func flat_spot(p: Vector2) -> Vector3:
	return Vector3(p.x, pack.high_at(p.x, p.y), p.y)


func flake_colour(_p: Vector2) -> Color:
	return Color(0.30, 0.27, 0.10)


## that one, for the fingers
func mouthful(p: Vector2) -> Node3D:
	var i := pack.next(p, 0.06)
	return one(pack.what[i]) if i >= 0 else null


## one piece by itself, its middle in the middle
static func one(w: Wrap) -> Node3D:
	var box := AABB(Vector3.ONE * -0.1, Vector3.ONE * 0.2)
	if w.rolled():
		var s := WrapsView.new(1, true)
		s.dress(w.fill)
		s.put(0, Transform3D(Basis(), Vector3(0, -w.girth(), Wrap.LONG * w.scale())), w, 1.0 + w.tight)
		s.count(1)
		s.room(box)
		return s
	var c := VegView.new(1, true)
	c.dress(w.fill)
	c.put(0, Transform3D(), w)
	c.count(1)
	c.room(box)
	return c
