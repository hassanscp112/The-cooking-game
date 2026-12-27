class_name VillageThings
## What the people of the village hold in their hands: one model file, one picture, made by tools/travelers/village/things.py.
## Each lies as it lies in a fist: zero in the middle of the grip, +Y out at the thumb's side, -Z where the knuckles look.

const FILE := "res://assets/travelers/village_things.glb"
static var _m: ShaderMaterial


static func part(name_: String) -> MeshInstance3D:
	var n := Paint.part(FILE, name_)
	n.material_override = paint()
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return n


static func paint() -> ShaderMaterial:
	if _m == null:
		_m = ShaderMaterial.new()
		_m.shader = preload("res://travelers/traveler.gdshader")
		_m.set_shader_parameter("paint", load("res://assets/travelers/village_things.png"))
	return _m


## the butcher's is the same one that lies beside the board
static func cleaver() -> Node3D:
	var n := Paint.part("res://tools/tools.glb", "Cleaver")
	n.material_override = Paint.mat(Cards.KIT_PAINT)
	n.transform = Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3(0, -0.044, 0.0085))      # its blade goes on from the thumb, its edge looks where the knuckles look
	var out := Node3D.new()
	out.add_child(n)
	return out


## and the bucket is the one that stands at the cart. Zero is its handle, and it hangs
static func bucket() -> Node3D:
	var out := Node3D.new()
	for name_: String in ["Bucket", "Bail"]:
		var n := Paint.part("res://liquid/art/bucket.glb", name_)
		n.material_override = Paint.mat(Cards.KIT_PAINT)
		n.position.y = -Bucket.EAR - 0.112 + (Bucket.EAR if name_ == "Bail" else 0.0)
		out.add_child(n)
	return out
