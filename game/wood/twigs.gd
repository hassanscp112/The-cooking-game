class_name Twigs
extends Node3D
## Dead branches on the forest floor, a few in every place where one can walk. Swipe over them and they jump onto your arms.
## Every morning new ones lie there. Only those near your eyes are drawn.

const EACH := 4                    # in one place
const SHAPES := 5                  # different ones
const SEE := 14.0                  # farther off they are thinner than half a dot of the picture
const SHOWN := 26                  # of each shape at once
const FIRST := 4000                # numbers of their shapes, see Timber.log

var kitchen: Kitchen
var at: Array[Transform3D] = []
var there := PackedByteArray()
var day := 0
var knob := Item.new()             # the one you aim at, as a thing. It is in no list
var aimed := -1
var _mm: Array[MultiMesh] = []
var _shape: Array[Timber] = []
var _look := 0.0


func _ready() -> void:
	for k in SHAPES:
		_shape.append(Timber.whole(FIRST + k, [0.0165, 0.0135, 0.0180, 0.0150, 0.0125][k], [0.50, 0.44, 0.54, 0.40, 0.48][k], true))
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.mesh = _shape[k].mesh(Vector2.ZERO)
		m.instance_count = SHOWN
		m.visible_instance_count = 0
		_mm.append(m)
		var i := MultiMeshInstance3D.new()
		i.multimesh = m
		i.material_override = WoodPiece.paint()
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		i.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(i)
	knob.kitchen = kitchen
	knob.kind = "wood"
	knob.card = Cards.all.wood
	knob.skin = MeshInstance3D.new()
	knob.skin.material_override = WoodPiece.paint()
	knob.add_child(knob.skin)
	knob.collision_layer = 0
	knob.collision_mask = 0
	knob.freeze = true
	knob.shelved = true
	knob.skin.visible = false
	add_child(knob)
	knob.top_level = true
	knob.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	grow(1)


## a new morning: they lie somewhere else, the same for everybody
func grow(number: int) -> void:
	day = number
	at.clear()
	var r := RandomNumberGenerator.new()
	for g: Dictionary in Clearing.camp().get("gather", []):
		if g.kind != "stick":
			continue
		for i in g.spots.size():
			r.seed = hash(Vector2i(number, i))
			var mid := Vector2(g.spots[i][0], g.spots[i][1]) + Vector2.from_angle(r.randf() * TAU) * r.randf_range(0.0, 0.25)
			var turn := r.randf() * TAU
			for k in EACH:                                     # side by side, as the wind leaves them. They never lie across each other
				var yaw := turn + r.randf_range(-0.22, 0.22)
				var p := mid + Vector2.from_angle(turn + PI * 0.5) * (k - (EACH - 1) * 0.5) * 0.15 + Vector2.from_angle(turn) * r.randf_range(-0.16, 0.16)
				var t := shape(at.size())
				var b := Basis(Vector3.UP, -yaw)
				var way := b.x * t.half
				var a := Clearing.high(p + Vector2(way.x, way.z))
				var z := Clearing.high(p - Vector2(way.x, way.z))
				var x := Vector3(way.x * 2.0, a - z, way.z * 2.0).normalized()
				var side := x.cross(Vector3.UP).normalized()
				at.append(Transform3D(Basis(x, side.cross(x), side) * Basis(Vector3.BACK, -PI * 0.5), Vector3(p.x, maxf((a + z) * 0.5, Clearing.high(p)) + t.thick * 0.8, p.y)))
	there.resize(at.size())
	there.fill(1)
	_look = 0.0
	aimed = -1


func shape(i: int) -> Timber:
	return _shape[i % SHAPES]


## the nearest one that still lies there, or -1. `feet`: whoever takes it can reach only so far
func near(p: Vector3, far: float, feet: Vector2) -> int:
	var best := -1
	for i in at.size():
		if there[i] == 0:
			continue
		var o := at[i].origin
		if absf(o.x - p.x) > 1.2 or absf(o.z - p.z) > 1.2:
			continue
		var w := at[i].basis.y * shape(i).half
		var q := Geometry3D.get_closest_point_to_segment(p, o - w, o + w)
		var d := q.distance_to(p)
		if d < far and Vector2(o.x - feet.x, o.z - feet.y).length() < FlatHands.REACH + 0.1:
			far = d
			best = i
	return best


## shows it as something to take
func show_knob(i: int) -> void:
	if aimed != i:
		aimed = i
		knob.skin.mesh = _mm[i % SHAPES].mesh
	knob.global_transform = Transform3D(at[i].basis.scaled_local(Vector3(1.06, 1.004, 1.06)), at[i].origin)
	knob.skin.visible = true


func take(i: int) -> void:
	there[i] = 0
	_look = 0.0
	if aimed == i:
		aimed = -1
		knob.skin.visible = false


func _process(dt: float) -> void:
	var f := kitchen.flat
	if knob.skin.visible and (f == null or f.over != knob or f.working()):
		knob.skin.visible = false
	_look -= dt
	if _look > 0.0:
		return
	_look = 0.4
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var from := eye.global_position
	var n := PackedInt32Array()
	n.resize(SHAPES)
	for i in at.size():
		var k := i % SHAPES
		if there[i] and n[k] < SHOWN and Vector2(at[i].origin.x - from.x, at[i].origin.z - from.z).length_squared() < SEE * SEE:
			_mm[k].set_instance_transform(n[k], at[i])
			n[k] += 1
	for k in SHAPES:
		_mm[k].visible_instance_count = n[k]
