class_name TrayStand
extends Table
## The low stand beside the tripod: whoever cooks there sets a full tray down on it and has both hands free, or an empty one after it is tipped.
## It is there when the plan in core/places.gd has a table `tray_stand`. A table like the others for putting things down, see core/table.gd.

const SPOT := "tray_stand"
const TALL := 0.75


static func here(on: Vector2, turned: float) -> TrayStand:
	var t := TrayStand.new()
	t.spot = SPOT
	t.name = "Table_" + SPOT
	t.at = on
	t.turn = turned
	t.half = Vector2(0.300, 0.230)                       # as in tools/art/tray.py
	t.top = TALL
	return t


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	transform = Transform3D(Basis(Vector3.UP, turn), Vector3(at.x, 0, at.y))
	var m := Paint.part("res://tray/stand.glb", "Tray_Stand")
	m.material_override = Paint.mat("res://tray/stand.png")
	var low := Clearing.high(at)                             # on ground that isn't level its legs are that much shorter
	m.scale.y = (TALL - low) / TALL
	m.position.y = low
	add_child(m)
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.friction = 0.8
	_solid(b, Vector3(half.x, 0.031, half.y), Vector3(0, top - 0.031, 0))
	for x: float in [-0.23, 0.23]:
		for z: float in [-0.165, 0.165]:
			_solid(b, Vector3(0.035, (top - 0.06) * 0.5, 0.035), Vector3(x, (top - 0.06) * 0.5, z))
	add_child(b)


func _solid(b: StaticBody3D, sized: Vector3, middle: Vector3) -> void:
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = sized * 2.0
	box.margin = 0.004
	c.shape = box
	c.position = middle
	b.add_child(c)
