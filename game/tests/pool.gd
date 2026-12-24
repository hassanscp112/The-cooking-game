class_name TestPool
extends Node3D
## A stand-in for the stream behind the cart, for tests: water at a height of its own that remembers who touched it

var high := 0.16
var middle := Vector2(0.65, -3.85)
var rings := 0


func _ready() -> void:
	add_to_group("water")
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = Vector3(2.0, 0.1, 1.2)
	b.add_child(c)
	b.position = Vector3(middle.x, high - 0.08, middle.y)
	add_child(b)
	var m := MeshInstance3D.new()
	m.mesh = PlaneMesh.new()
	m.mesh.size = Vector2(2.0, 1.2)
	m.material_override = StandardMaterial3D.new()
	m.material_override.albedo_color = Color(0.05, 0.08, 0.08, 0.8)
	m.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material_override.roughness = 0.1
	m.position = Vector3(middle.x, high, middle.y)
	add_child(m)


func water_at(p: Vector3) -> float:
	return high if absf(p.x - middle.x) < 1.0 and absf(p.z - middle.y) < 0.6 else -INF


func touched(_p: Vector3, _strength: float) -> void:
	rings += 1


## only where the place has no water of its own yet
static func for_now(k: Kitchen) -> void:
	if k.get_tree().get_nodes_in_group("water").is_empty():
		k.add_child(TestPool.new())
