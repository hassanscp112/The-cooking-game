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
	chanterelle = {many = [3, 5], apart = 0.095, size = [0.78, 1.12], tilt = 0.20, sink = 0.006, mound = true, high = 0.030},
	penny_bun = {many = [1, 2], apart = 0.135, size = [0.80, 1.06], tilt = 0.12, sink = 0.012, mound = true, high = 0.040},
	mushroom = {many = [3, 5], apart = 0.105, size = [0.80, 1.10], tilt = 0.14, sink = 0.006, mound = true, high = 0.035},
	mint = {many = [4, 6], apart = 0.15, size = [0.95, 1.30], tilt = 0.14, sink = 0.0, wild = "Wild_Mint", high = 0.050},
	thyme = {many = [3, 5], apart = 0.16, size = [0.95, 1.30], tilt = 0.10, sink = 0.0, wild = "Wild_Thyme", high = 0.030},
	wild_garlic = {many = [4, 7], apart = 0.15, size = [0.90, 1.20], tilt = 0.10, sink = 0.0, wild = "Wild_Wild_Garlic", high = 0.045},
	sorrel = {many = [3, 5], apart = 0.18, size = [0.95, 1.25], tilt = 0.10, sink = 0.0, wild = "Wild_Sorrel", high = 0.045},
	oyster_mushroom = {many = [1, 1], apart = 0.0, size = [0.95, 1.30], tilt = 0.10, sink = 0.0, high = 0.0},
	truffle = {many = [1, 1], apart = 0.0, size = [0.95, 1.15], tilt = 0.0, sink = 0.026, high = 0.034},
	sumac = {many = [6, 6], apart = 0.0, size = [0.92, 1.12], tilt = 0.0, sink = 0.0, high = 0.05},
	walnut = {many = [2, 3], apart = 0.11, size = [1.25, 1.40], tilt = 0.8, sink = 0.004, high = 0.016},
}
const SHARE := 0.7               # so many of the good spots are taken each morning
const RARE := {truffle = 0.3, walnut = 0.35}
const CLODS := 9                 # so much dry earth lies on a truffle
const NUTS := 8                  # so many fall when somebody shoves the tree
const LEAVES := 22               # and so many yellow leaves with them
const SHAKES := 3                # and so often there are any left up there
const SEEN := 15.0               # metres from its edge

var kind := ""
var number := 0
var at := Vector2.ZERO
var wide := 1.0
var spots: Array[Vector3] = []   # x, z, radius
var plants: Array[Transform3D] = []
var there := PackedByteArray()   # 1: still there
var open := PackedByteArray()    # truffles: how many clods are scraped away
var shakes: Array[Vector2] = []  # walnuts: who shoved the tree today, and where they stood
var day := 0
var _clods: Array[MeshInstance3D] = []
var _shown := PackedFloat32Array()
var _air: Array[Dictionary] = []         # nuts on their way down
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
func grow(number_of_day: int) -> void:
	day = number_of_day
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
	some.resize(ceili(some.size() * (1.0 if fixed else float(RARE.get(kind, SHARE)))))
	plants.clear()
	var cushions: Array[Transform3D] = []
	for s: Vector3 in some:
		var mid := Vector2(s.x, s.y)
		if Clearing.water_at(mid) > Clearing.high(mid) - 0.01 or not fixed and not Places.bare(mid, 0.30):   # not in the stream, not under a table
			continue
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
			var p := mid + (Vector2.from_angle(from + k * 2.39996 + r.randf_range(-0.3, 0.3)) * float(g.apart) * sqrt(k + 0.35) * 0.80 if n > 1 else Vector2.ZERO)
			var lift := _on_cushion(p.distance_to(mid), 0.55 + 0.17 * n) if _mounds else 0.0
			var size := r.randf_range(g.size[0], g.size[1])
			var b := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-1, 1) * float(g.tilt)) * Basis(Vector3.BACK, r.randf_range(-1, 1) * float(g.tilt))
			plants.append(Transform3D(b.scaled(Vector3.ONE * size), _ground(p, lift - float(g.sink))))
	there.resize(plants.size())
	there.fill(1)
	open.resize(plants.size())
	open.fill(0)
	shakes.clear()
	_air.clear()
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
	var cook := Vector3(p.x, 0, p.y) - on                    # the side that spot is on; right on the trunk: the side of the camp
	if Vector2(cook.x, cook.z).length() < float(best.r):
		cook = Vector3(-2.0, 0, 2.0) - on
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


# ---------------------------------------------------------------- a truffle under its cracked earth

func closed(i: int) -> bool:
	return kind == "truffle" and open[i] < CLODS


func dig(i: int) -> void:
	open[i] = mini(open[i] + 1, CLODS)


## the earth over each of them
func _earth() -> void:
	while _clods.size() < plants.size():
		var m := MeshInstance3D.new()
		m.mesh = Gather.wild("Clods", "").mesh
		m.material_override = Gather.wild("Clods", "").mat.duplicate()
		(Gather.of(self) as Gather).light(m.material_override)
		m.layers = 2
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = SEEN + wide
		add_child(m)
		_clods.append(m)
	_shown.resize(plants.size())
	for i in _clods.size():
		_clods[i].visible = i < plants.size()
		if i < plants.size():
			_shown[i] = open[i]
			_clods[i].transform = Transform3D(Basis(Vector3.UP, i * 2.1), plants[i].origin - position + Vector3.UP * float(GROWS.truffle.sink))
			_clods[i].material_override.set_shader_parameter("open", float(open[i]))


# ---------------------------------------------------------------- nuts out of the tree

## The next ones come down. All players work out alike where they land; half of them come down where that cook stands
func shake(from: Vector2, at_once := false) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([kind, number, day, shakes.size()])
	shakes.append(from)
	if shakes.size() > SHAKES:
		return
	var trunk := Gather.trunk(at)
	var foot := Vector2(trunk.x, trunk.y)
	if not at_once:
		_leaves(foot, trunk.z, from)
	for k in NUTS:
		var p := from + Vector2.from_angle(r.randf() * TAU) * sqrt(r.randf()) * 0.60
		if k % 2:
			p = foot + (from - foot).normalized().rotated(r.randf_range(-1.1, 1.1)) * (trunk.z + r.randf_range(0.5, 1.8))      # on your side of the tree
		if p.distance_to(Vector2(trunk.x, trunk.y)) < trunk.z + 0.15:
			p = Vector2(trunk.x, trunk.y) + (p - Vector2(trunk.x, trunk.y)).normalized() * (trunk.z + 0.15)
		var b := Basis.from_euler(Vector3(r.randf_range(-1, 1), r.randf() * TAU, r.randf_range(-1, 1)))
		plants.append(Transform3D(b.scaled(Vector3.ONE * lerpf(GROWS.walnut.size[0], GROWS.walnut.size[1], r.randf())), _ground(p, 0.0)))
		there.append(1 if at_once else 0)
		open.append(0)
		var side := Vector2.from_angle(r.randf() * TAU) * r.randf() * 0.5      # drawn for a late friend too, or the next nuts would lie elsewhere
		var late := r.randf_range(0.10, 1.10)
		var up := r.randf_range(5.0, 6.5)
		if not at_once:
			_air.append({i = plants.size() - 1, t = -late, from = _ground(p, 0.0) + Vector3(side.x, up, side.y), v = 0.0, y = 0.0, n = null, bonk = false})
	draw()


## yellow leaves come down with the nuts, slower, all round whoever shoved. Only to look at: they sink into the others on the ground
func _leaves(foot: Vector2, thick: float, from: Vector2) -> void:
	var c := CPUParticles3D.new()
	c.mesh = Gather.wild("Leaf", "").mesh
	var m: ShaderMaterial = Gather.wild("Leaf", "").mat.duplicate()
	m.set_shader_parameter("lift", 1.7)                       # small things in the air are half ink outline
	m.set_shader_parameter("sway", 0.0)
	c.material_override = m
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.one_shot = true
	c.explosiveness = 0.55
	c.amount = LEAVES
	c.lifetime = 5.0
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(1.6, 0.7, 1.6)
	c.direction = Vector3.DOWN
	c.spread = 40.0
	c.initial_velocity_min = 0.7
	c.initial_velocity_max = 1.3
	c.gravity = Vector3(0.10, -0.25, 0.05)
	c.particle_flag_rotate_y = true
	c.angular_velocity_min = -160.0
	c.angular_velocity_max = 160.0
	c.tangential_accel_min = -0.35
	c.tangential_accel_max = 0.35
	c.scale_amount_min = 1.5                                  # as big as the maple leaves that lie about
	c.scale_amount_max = 2.3
	c.visibility_range_end = SEEN
	add_child(c)
	var p := foot + (from - foot).normalized() * (thick + 1.0)
	c.global_position = _ground(p, 4.2)
	c.emitting = true
	c.finished.connect(c.queue_free)


func _process(dt: float) -> void:
	for i in _shown.size():
		if _shown[i] < open[i] and _clods.size() > i:
			_shown[i] = minf(open[i], _shown[i] + dt * 5.5)
			_clods[i].material_override.set_shader_parameter("open", _shown[i])
	if _air.is_empty():
		return
	var g := Gather.of(self) as Gather
	for a in _air.duplicate():
		a.t += dt
		if a.t < 0.0:
			continue
		if a.n == null:
			a.n = MeshInstance3D.new()
			a.n.mesh = look().mesh
			a.n.material_override = look().mat
			a.n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(a.n)
			a.y = a.from.y
		a.v = minf(a.v + 9.8 * dt, 9.0)
		var was: float = a.y
		a.y -= a.v * dt
		var to: Vector3 = plants[a.i].origin
		var p: Vector3 = to.lerp(a.from, clampf((a.y - to.y) / maxf(a.from.y - to.y, 0.1), 0.0, 1.0))
		p.y = a.y
		if not a.bonk and a.v > 0.0:
			for c: Cook in g.kitchen.cooks.values():         # it bounces off a hood
				var top := c.head.y + 0.16
				if was > top and a.y <= top and Vector2(p.x - c.head.x, p.z - c.head.z).length() < 0.19:
					a.bonk = true
					a.y = top
					a.v = -2.4
					a.from = p + (Vector3(c.head.x, 0, c.head.z) - Vector3(p.x, 0, p.z)) * 0.0 + Vector3.UP * 0.4
					Sfx.play("nut", p, 0.9, randf_range(1.0, 1.2))
					if c.peer == g.kitchen.me():
						Sfx.buzz(20)
		if g.falls_into(self, a, p, was):
			continue
		if a.y <= to.y:
			if a.v > 2.0:
				Sfx.play("nut", to, clampf(a.v * 0.1, 0.1, 0.7), randf_range(0.85, 1.1))
				a.y = to.y + 0.001
				a.v = -a.v * 0.28
			else:
				_air.erase(a)
				a.n.queue_free()
				there[a.i] = 1
				draw()
				continue
		a.n.global_transform = Transform3D(plants[a.i].basis * Basis(Vector3.RIGHT, a.y * 6.0), Vector3(p.x, a.y, p.z))


## somebody's basket has it
func caught(i: int) -> void:
	for a in _air.duplicate():
		if a.i == i:
			_air.erase(a)
			if a.n:
				a.n.queue_free()
	there[i] = 0


func _lay(mm: MultiMesh, all: Array[Transform3D]) -> void:
	mm.instance_count = all.size()
	for i in all.size():
		mm.set_instance_transform(i, Transform3D(all[i].basis, all[i].origin - position))


func draw() -> void:
	_lay(_mm.multimesh, plants)
	if kind == "truffle":
		_earth()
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
