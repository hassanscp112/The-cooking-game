class_name Still
extends MeshInstance3D
## What stands about at rest is one shape for whoever looks from afar: ten little things on the low table then cost as much as one.
## Come closer, or let somebody touch one of them, and each is itself again at once.

const FAR := 3.4                             # metres from the eye
const LOOK := 0.4                            # so often it is looked who stands still, seconds

var kitchen: Kitchen
var paint: ShaderMaterial                    # only what wears this
var middle := Vector3.ZERO
var round_it := 1.0                          # metres: whatever stands nearer to the middle than this
var _in := {}                                # number of a thing -> where it stood when the shape was made
var _was := {}                               # and at the last look
var _t := 0.0


func _ready() -> void:
	material_override = paint
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(dt: float) -> void:
	var eye := get_viewport().get_camera_3d()
	var far := eye != null and eye.global_position.distance_squared_to(middle) > FAR * FAR
	for id: int in _in:
		var it := kitchen.thing(id)
		if it == null or not far or not _rests(it) or not it.global_transform.is_equal_approx(_in[id]):
			_each_itself()
			break
	_t += dt
	if _t < LOOK:
		return
	_t = 0.0
	if far:
		var now := {}
		for it in kitchen.items:
			if it.skin.material_override == paint and it.global_position.distance_squared_to(middle) < round_it * round_it and _rests(it) and (it.skin.visible or _in.has(it.id)):
				var at := it.global_transform
				if _was.get(it.id, Transform3D()).is_equal_approx(at):          # not `quiet`: only the one who moves a thing counts that
					now[it.id] = at
				_was[it.id] = at
		if now.size() > 1 and now.keys() != _in.keys():
			_each_itself()
			_as_one(now)


func _rests(it: Item) -> bool:
	return it.holders.is_empty() and it.inside == null and it.carrier == null


func _as_one(who: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for id: int in who:
		var s := kitchen.thing(id).skin
		st.append_from(s.mesh, 0, global_transform.affine_inverse() * s.global_transform)
		s.visible = false
	mesh = st.commit()
	_in = who


func _each_itself() -> void:
	for id: int in _in:
		if kitchen.thing(id):
			kitchen.thing(id).skin.visible = true
	_in = {}
	mesh = null
