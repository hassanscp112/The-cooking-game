class_name HazelBush
extends Node3D
## The old hazel by the pond. Three of its rods stand ripe round it: pull at one and it breaks off, just right for a fishing rod.
## What is in your hands then belongs to the fishing part (card `hazel_stick`). Without that part it is only a bush. Every morning they are back.

const RODS := [0.55, 2.65, 4.75]             # where round the bush they stand, radians
const OUT := 0.27                            # and so far from its middle, metres
const LEAN := 0.13                           # and so far they lean outwards, radians
const LONG := 2.4
const THICK := 0.40                          # a stick's own zero is so far from its thick end, see fishing/hazel_stick.gd

var kitchen: Kitchen
var there := PackedByteArray([1, 1, 1])
var rods: Array[MeshInstance3D] = []
var _block := Vector3()
var _back := 0.0                             # it swings back when one has come off


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var skin := _part("Hazel_Bush", 42.0)
	add_child(skin)
	for i in RODS.size():
		var r := _part("Hazel_Rod", 34.0)
		add_child(r)
		r.global_transform = stands(i)
		rods.append(r)
	_block = Vector3(global_position.x, global_position.z, 0.24)
	kitchen.blocks.append(_block)
	if gives():
		add_to_group("hazel")                                 # the pond asks for it


func _exit_tree() -> void:
	kitchen.blocks.erase(_block)


func _part(what: String, far: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Gather.wild(what, "").mesh
	m.material_override = Gather.wild(what, "").mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = far
	return m


## is there anybody who knows what to do with a stick?
static func gives() -> bool:
	return Cards.all.has("hazel_stick")


func stands(i: int) -> Transform3D:
	var out := Vector3(cos(RODS[i]), 0, sin(RODS[i]))
	var p := global_position + out * OUT
	return Transform3D(Basis(Vector3.UP.cross(out), LEAN) * Basis(Vector3.UP, i * 2.1), Vector3(p.x, Clearing.high(Vector2(p.x, p.z)) - 0.03, p.z))


## the rod you look at, or -1
func at_ray(from: Vector3, way: Vector3, feet: Vector2) -> int:
	var best := -1
	var near := 0.13
	for i in rods.size():
		var t := stands(i)
		if there[i] == 0 or Vector2(t.origin.x, t.origin.z).distance_to(feet) > FlatHands.REACH:
			continue
		var p := Geometry3D.get_closest_points_between_segments(from, from + way * 2.8, t * Vector3(0, 0.1, 0), t * Vector3(0, 2.1, 0))
		if p[0].distance_to(p[1]) < near:
			near = p[0].distance_to(p[1])
			best = i
	return best


## it gives way to the hands: `much` 0..1, `way`: to where, flat
func bend(i: int, much: float, way: Vector3) -> void:
	var t := stands(i)
	rods[i].global_transform = Transform3D(Basis(Vector3.UP.cross(way).normalized(), 0.34 * much) * t.basis, t.origin)


## how a stick lies in the world that stood like this
static func as_stick(rod: Transform3D) -> Transform3D:
	var z := -rod.basis.y.normalized()
	var x := rod.basis.x.normalized()
	return Transform3D(Basis(x, z.cross(x), z), rod * Vector3(0, THICK, 0))


func broke(i: int) -> void:
	there[i] = 0
	_back = 1.0
	draw()


func grow() -> void:
	there.fill(1)
	draw()


func draw() -> void:
	for i in rods.size():
		rods[i].visible = there[i] == 1
		rods[i].global_transform = stands(i)


func _process(dt: float) -> void:
	if _back > 0.0:
		_back = maxf(0.0, _back - dt * 1.4)
		rotation = Vector3(sin(_back * 21.0), 0.0, cos(_back * 17.0)) * 0.045 * _back * _back
