class_name ShawarmaTower
extends Turner
## The shawarma tower: the bar stands upright on a slab of a trunk, and the coals lean in a clay hearth behind the meat. You push the slab's rim along
## like a potter's wheel. What may stand on it and how to turn it: spit/turner.gd.
##
## Zero is on the ground, you stand at +Z. In `frame` Z goes up the bar, X looks into the coals and Y to your left.

const FILE := "res://tower/tower.glb"
const AXIS := -0.03                          # the bar stands here; the same numbers are in tools/art/tower.py
const MIDDLE := 0.968                        # half way up the meat
const SLAB := 0.505                          # half way up the slab
const RIM := 0.195
const COALS := Vector3(0.0, 0.972, -0.318)   # the zero of the bed, which stands on edge
const PAN := Vector3(0.0, 0.352, 0.275)
const WHEEL_ID := 35591
const IRON_ID := 35593
const IRON := Vector3(0.394, 0.675, 0.181)   # its iron comes out of the clay beside the meat: the handle when it is drawn out
const INTO := Vector3(-0.450, -0.085, -0.889)
const TONGUES := 5
const KNIFE := Vector3(0.345, 0.902, -0.02)  # on two knobs of clay at its right side

var _flames := MultiMesh.new()
var _high := -1.0


func _ready() -> void:
	transform = Places.at("tower") * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	rim = RIM
	still(FILE, "Tower", self, Transform3D(), ["path", "burned", "moss"], Color(1.30, 1.02, 0.74))
	frame.transform = Transform3D(Basis(Vector3.FORWARD, Vector3.LEFT, Vector3.UP), Vector3(0, MIDDLE, AXIS))
	add_child(frame)
	frame.add_child(axle)
	still(FILE, "Tower_Turning", axle)
	var c := Coals.new()
	c.transform = Transform3D(Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT), COALS)       # its gentle end is below
	c.sound = "tower_coals"
	add_child(c)
	c.settled()
	c._light.light_cull_mask = 3
	c._light.omni_range = 1.05
	c._light.position = Vector3(0.0, 0.17, 0.0)
	beds.append(c)
	_blaze()
	solid([[Vector3(0, 0.165, 0.0), Vector3(0.37, 0.168, 0.39)], [Vector3(0, 0.235, -0.15), Vector3(0.31, 0.235, 0.32)], [Vector3(0, 0.90, -0.42), Vector3(0.31, 0.44, 0.075)],
			[Vector3(0.262, 0.86, -0.20), Vector3(0.045, 0.40, 0.12)], [Vector3(-0.262, 0.86, -0.20), Vector3(0.045, 0.40, 0.12)], [Vector3(0, 1.60, -0.315), Vector3(0.14, 0.26, 0.13)]])
	var p := to_global(Vector3(0, 0, -0.05))
	kitchen.blocks.append(Vector3(p.x, p.z, 0.48))
	wheel = kitchen.make("tower_wheel", WHEEL_ID, frame.global_transform * Transform3D(Basis(), Vector3(0, 0, SLAB - MIDDLE)))
	wheel.spit = self
	wheel.shelve(true)
	lay_iron("fire_iron_short", IRON_ID, IRON, IRON + INTO)
	still(FireIron.FILE, "Iron_Pipe", self, Transform3D(Basis.looking_at(INTO), IRON + INTO.normalized() * 0.280), ["iron", "wood", "burned"])


## small flames that lick up between the coals
func _blaze() -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/flame.gdshader")
	m.set_shader_parameter("grit", preload("res://assets/scans/stone.png"))
	m.set_shader_parameter("dots", Vector2(17, 19))
	_flames.transform_format = MultiMesh.TRANSFORM_3D
	_flames.mesh = q
	_flames.instance_count = TONGUES
	var i := MultiMeshInstance3D.new()
	i.multimesh = _flames
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.custom_aabb = AABB(Vector3(-0.3, 0.4, -0.4), Vector3(0.6, 1.3, 0.4))
	add_child(i)
	_burn(1.0)


## `high`: 1 as they are over a good fire
func _burn(high: float) -> void:
	for k in TONGUES:
		var x := [-0.13, 0.12, -0.03, 0.14, -0.12][k] as float
		var y := [0.55, 0.70, 0.88, 1.06, 1.20][k] as float
		var s := [0.17, 0.15, 0.16, 0.13, 0.12][k] * high as float
		_flames.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(s, s * 1.25, s)), Vector3(x, y, -0.225)))


func _glows(dt: float) -> void:
	super(dt)
	if fire != _high:
		_high = fire
		_burn(lerpf(0.45, 1.0, fire * 2.0) if fire < 0.5 else lerpf(1.0, 1.45, fire * 2.0 - 1.0))


func heat_at(place: Vector3, facing := Vector3.ZERO) -> float:
	if not here:
		return 0.0
	var b := beds[0]
	var q := b.transform.affine_inverse() * to_local(place)
	var out := maxf(absf(q.x) - Coals.HALF.x, absf(q.z) - Coals.HALF.y)
	var rises := lerpf(1.10, 0.96, smoothstep(-0.35, 0.30, q.x))                # where the coals are thin the clay glows with them, so the meat browns evenly
	return minf(1.0, from_bed(b, q.x * 0.9, q.z, q.y) * rises) * (1.0 - smoothstep(0.02, 0.24, out)) * Heat.seen(facing, global_basis * Vector3.FORWARD)
