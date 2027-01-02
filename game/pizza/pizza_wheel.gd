class_name PizzaWheel
extends Item
## The wheel for cutting a pizza. Its disc turns as far as it has rolled, for everybody who sees it: nobody has to send that. How it cuts: input/jobs/pizza_cut.gd

const FILE := "res://pizza/wheel.glb"
const PAINT := "res://pizza/wheel.png"
const R := 0.046                 # the disc; the same number is in tools/art/pizza_wheel.py

var _disc: MeshInstance3D
var _was := Vector3.INF


func _dress() -> void:
	super()
	_disc = Paint.part(FILE, "Disc")
	_disc.material_override = skin.material_override
	skin.add_child(_disc)


func _process(_dt: float) -> void:
	var at := global_position
	var way := at - _was
	_was = at
	if holders.is_empty() or way.length() > 0.2 or way.length() < 0.0002 or at.y - kitchen.top_at(Vector2(at.x, at.z)) > R + 0.03:
		return
	_disc.rotation.x += way.dot(-global_basis.z) / -R if absf(global_basis.x.y) < 0.5 else 0.0      # only while it stands on its edge
