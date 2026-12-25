class_name WildPatch
extends Node3D
## One place in the forest where something grows. Every morning it grows anew, never quite in the same spots: all players work that out
## alike from the number of the day, so only what somebody picks has to be told.

## many    so many stand together            apart   how far from each other, metres
## size    smallest and largest              tilt    how crooked they grow, radians
## sink    so deep in the ground             mound   they stand on a cushion of moss
## wild    what it looks like while it grows, if that isn't what one has in the hand
## high    how high the hand takes it, metres
const GROWS := {
	chanterelle = {many = [2, 3], apart = 0.085, size = [0.78, 1.12], tilt = 0.20, sink = 0.006, mound = true, high = 0.030},
	penny_bun = {many = [1, 2], apart = 0.135, size = [0.80, 1.06], tilt = 0.12, sink = 0.012, mound = true, high = 0.040},
	mushroom = {many = [2, 4], apart = 0.095, size = [0.80, 1.10], tilt = 0.14, sink = 0.006, mound = true, high = 0.035},
	mint = {many = [2, 4], apart = 0.13, size = [0.95, 1.30], tilt = 0.14, sink = 0.0, wild = "Wild_Mint", high = 0.050},
	thyme = {many = [2, 3], apart = 0.15, size = [0.95, 1.30], tilt = 0.10, sink = 0.0, wild = "Wild_Thyme", high = 0.030},
	wild_garlic = {many = [3, 5], apart = 0.13, size = [0.90, 1.20], tilt = 0.10, sink = 0.0, wild = "Wild_Wild_Garlic", high = 0.045},
	sorrel = {many = [2, 3], apart = 0.17, size = [0.95, 1.25], tilt = 0.10, sink = 0.0, wild = "Wild_Sorrel", high = 0.045},
	oyster_mushroom = {many = [1, 1], apart = 0.0, size = [0.95, 1.30], tilt = 0.10, sink = 0.0, high = 0.0},
	truffle = {many = [1, 1], apart = 0.0, size = [0.95, 1.15], tilt = 0.0, sink = 0.0, high = 0.02},
	sumac = {many = [6, 6], apart = 0.0, size = [0.92, 1.12], tilt = 0.0, sink = 0.0, high = 0.05},
	walnut = {many = [2, 3], apart = 0.11, size = [1.0, 1.0], tilt = 0.8, sink = 0.004, high = 0.016},
}
const SHARE := 0.7               # so many of the good spots are taken each morning
const SEEN := 15.0               # metres from its edge

var kind := ""
var number := 0
var at := Vector2.ZERO
var wide := 1.0
var spots: Array[Vector3] = []   # x, z, radius
var plants: Array[Transform3D] = []
var there := PackedByteArray()   # 1: still there
var _mm := MultiMeshInstance3D.new()
var _mounds: MultiMeshInstance3D
var _bushes: Array[MeshInstance3D] = []
var _low := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_low = Clearing.high(at)
	position = Vector3(at.x, _low, at.y)
	_many(_mm, look().mesh, look().mat)
	if GROWS[kind].get("mound"):
		_mounds = MultiMeshInstance3D.new()
		_many(_mounds, Gather.wild("Mound", "").mesh, Gather.wild("Mound", "").mat)


## what grows here: mesh, mat
func look() -> Dictionary:
	if GROWS[kind].has("wild"):
		return Gather.wild(GROWS[kind].wild, kind)
	return Gather.model(kind, true)


func _many(m: MultiMeshInstance3D, mesh: Mesh, mat: Material) -> void:
	m.multimesh = MultiMesh.new()
	m.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	m.multimesh.mesh = mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = SEEN + wide
	m.custom_aabb = AABB(Vector3(-wide - 0.4, -1.0, -wide - 0.4), Vector3(wide * 2.0 + 0.8, 3.0, wide * 2.0 + 0.8))
	add_child(m)


## a new morning
func grow(day: int) -> void:
	var g: Dictionary = GROWS[kind]
	var r := RandomNumberGenerator.new()
	r.seed = hash([kind, number, day])
	var some := spots.duplicate()
	for i in range(some.size() - 1, 0, -1):                 # Array.shuffle would not be the same for everybody
		var j := r.randi_range(0, i)
		var x: Vector3 = some[i]
		some[i] = some[j]
		some[j] = x
	var fixed := kind == "sumac"                             # a bush stays where it is
	some.resize(ceili(some.size() * (1.0 if fixed else SHARE)))
	plants.clear()
	var cushions: Array[Transform3D] = []
	for s: Vector3 in some:
		var mid := Vector2(s.x, s.y)
		if not fixed:
			mid += Vector2.from_angle(r.randf() * TAU) * r.randf() * minf(s.z, 0.20)
		if kind == "sumac":
			_bush(s, r)
			continue
		if kind == "oyster_mushroom":
			_on_trunk(mid, r)
			continue
		var n := r.randi_range(g.many[0], g.many[1])
		var from := r.randf() * TAU
		if _mounds:
			cushions.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * (0.55 + 0.17 * n)), _ground(mid, -0.004)))
		for k in n:
			var p := mid + Vector2.from_angle(from + k * TAU / n + r.randf_range(-0.4, 0.4)) * (float(g.apart) * (0.62 if n < 4 else 0.85) if n > 1 else 0.0)
			var lift := _on_cushion(p.distance_to(mid), 0.55 + 0.17 * n) if _mounds else 0.0
			var size := r.randf_range(g.size[0], g.size[1])
			var b := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-1, 1) * float(g.tilt)) * Basis(Vector3.BACK, r.randf_range(-1, 1) * float(g.tilt))
			plants.append(Transform3D(b.scaled(Vector3.ONE * size), _ground(p, lift - float(g.sink))))
	there.resize(plants.size())
	there.fill(1)
	if _mounds:
		_lay(_mounds.multimesh, cushions)
	draw()


## how high the moss is, so far from its middle: see mound() in tools/art/gather.py
static func _on_cushion(d: float, size: float) -> float:
	return size * remap(clampf(d / size, 0.0, 0.15), 0.0, 0.15, 0.030, 0.004) - 0.004


static func _ground(p: Vector2, up: float) -> Vector3:
	return Vector3(p.x, Clearing.high(p) + up, p.y)


## shelves on the side of a fallen trunk, where one gets at them from the camp
func _on_trunk(p: Vector2, r: RandomNumberGenerator) -> void:
	var best := {}
	var near := INF
	for b: Dictionary in Clearing.camp().bars:
		var t := Clearing._along(b, p)
		if t.y < near and t.x > 0.0 and t.x < 1.0:
			near = t.y
			best = b
	if best.is_empty():
		return
	var a := Vector3(best.a[0], best.a[1], best.a[2])
	var to := Vector3(best.b[0], best.b[1], best.b[2])
	var on := a.lerp(to, Clearing._along(best, p).x)
	var out := (to - a).normalized().cross(Vector3.UP).normalized()
	var cook := Vector3(p.x, 0, p.y) - on
	if out.dot(cook) < 0.0:
		out = -out
	var up := r.randf_range(0.15, 0.75)
	var way := (out * cos(up) + Vector3.UP * sin(up)).normalized()
	var level := Vector3(out.x, 0, out.z).normalized()
	var b := Basis(Vector3.UP.cross(level), Vector3.UP, level) * Basis(Vector3.BACK, r.randf_range(-0.15, 0.15))
	plants.append(Transform3D(b.scaled(Vector3.ONE * r.randf_range(GROWS[kind].size[0], GROWS[kind].size[1])), on + way * (float(best.r) - 0.004) - Vector3.UP * 0.018))


func _bush(s: Vector3, r: RandomNumberGenerator) -> void:
	var turn := fposmod(s.x * 3.7 + s.y * 1.9, TAU)
	var t := Transform3D(Basis(Vector3.UP, turn), _ground(Vector2(s.x, s.y), 0.0))
	if _bushes.size() < spots.size():
		var m := Paint.part(Gather.FILE, "Sumac_Bush")
		m.material_override = Gather.wild("Sumac_Bush", "").mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.transform = Transform3D(Basis(), -position) * t
		m.visibility_range_end = 30.0
		add_child(m)
		_bushes.append(m)
	for c: Vector3 in Gather.SHAPES.CONES:
		var b := Basis.from_euler(Vector3(r.randf_range(-0.25, 0.25), r.randf() * TAU, r.randf_range(-0.25, 0.25)))
		plants.append(t * Transform3D(b.scaled(Vector3.ONE * r.randf_range(0.92, 1.12)), c))


func _lay(mm: MultiMesh, all: Array[Transform3D]) -> void:
	mm.instance_count = all.size()
	for i in all.size():
		mm.set_instance_transform(i, Transform3D(all[i].basis, all[i].origin - position))


func draw() -> void:
	_lay(_mm.multimesh, plants)
	for i in plants.size():
		if not there[i]:
			hide_one(i)


func hide_one(i: int) -> void:
	_mm.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), plants[i].origin - position))


func take(i: int) -> void:
	there[i] = 0
	hide_one(i)


## where a hand takes it
func stem(i: int) -> Vector3:
	return plants[i] * Vector3(0, float(GROWS[kind].high), 0)


## roughly the middle of what one sees
func middle(i: int) -> Vector3:
	return plants[i] * look().mid
