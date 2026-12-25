class_name PackView
extends Node3D
## What one sees of a packed pot, or of the cake on the tray.

const DROP := 0.16               # seconds a piece needs from the hand into its place

var pack: Pack
var rolls: WrapsView
var solids := {}                 # kind -> MultiMeshInstance3D
var _born: Array[float] = []
var _from: Array[Vector3] = []
var _wait := 0.0
var _n := 0


func _init(p: Pack) -> void:
	pack = p
	rolls = WrapsView.new(120, true)
	add_child(rolls)
	_box()


func _box() -> void:
	var b := AABB(Vector3(-pack.r - 0.03, -0.02, -pack.r - 0.03), Vector3(pack.r * 2 + 0.06, 0.30, pack.r * 2 + 0.06))
	rolls.room(b)
	for k: String in solids:
		solids[k].custom_aabb = b


## the newest pieces fall from here, in the vessel's space
func falls(many: int, from: Vector3) -> void:
	while _born.size() < pack.what.size():
		_born.append(9.0)
		_from.append(Vector3.ZERO)
	for i in range(maxi(0, pack.what.size() - many), pack.what.size()):
		_born[i] = 0.0
		_from[i] = from


func frame(dt: float, near: bool) -> void:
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
	draw()


func draw() -> void:
	var n := 0
	var many := {}
	for i in pack.what.size():
		var w := pack.what[i]
		var t := pack.at[i]
		if i < _born.size() and _born[i] < DROP:
			var e := clampf(_born[i] / DROP, 0.0, 1.0)
			t.origin = _from[i].lerp(t.origin, e) + Vector3.UP * 0.03 * sin(e * PI)
		if w.kind == "leaf" or w.kind == "onion":
			if n < 120:
				rolls.put(n, t * Transform3D(Basis(), Vector3(0, -w.girth(), Wrap.LONG)), w, 1.0 + w.tight)
				n += 1
		else:
			_solid(w, t, many)
	if n and pack.what[0].fill:
		rolls.dress(pack.what[0].fill)
	rolls.count(n)
	for k: String in solids:
		solids[k].multimesh.visible_instance_count = many.get(k, 0)


func _solid(_w: Wrap, _t: Transform3D, _many: Dictionary) -> void:
	pass
