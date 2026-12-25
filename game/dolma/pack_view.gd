class_name PackView
extends Node3D
## What one sees of a packed pot, or of the cake on the tray.

const DROP := 0.16               # seconds a piece needs from the hand into its place

var pack: Pack
var rolls: WrapsView
var cups: VegView                # vegetables and ribs, once there are any
var _born: Array[float] = []
var _from: Array[Vector3] = []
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


func _box() -> void:
	var b := AABB(Vector3(-pack.r - 0.03, -0.02, -pack.r - 0.03), Vector3(pack.r * 2 + 0.06, 0.30, pack.r * 2 + 0.06))
	rolls.room(b)
	if cups:
		cups.room(b)


## the newest pieces fall from here, in the vessel's space. `each`: or every one from a place of its own
func falls(many: int, from: Vector3, each: Array[Vector3] = []) -> void:
	while _born.size() < pack.what.size():
		_born.append(9.0)
		_from.append(Vector3.ZERO)
	for i in range(maxi(0, pack.what.size() - many), pack.what.size()):
		_born[i] = 0.0
		var k := i - (pack.what.size() - many)
		_from[i] = each[k] if k >= 0 and k < each.size() else from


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


func frame(dt: float, near: bool) -> void:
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
			t.origin = _from[i].lerp(t.origin, e) + Vector3.UP * 0.03 * sin(e * PI)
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
