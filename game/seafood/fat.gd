class_name Fat
extends MultiMeshInstance3D
## Fat that drips from fish over a fire. One draw for all of it. Where a drop meets embers or a hot stone it hisses and smokes;
## everybody sees their own drops, nobody has to tell.

const MOST := 12
const HOT := 0.92                # so near to the middle of the camp fire the ground is hot, metres

var smoke := Steam.new()         # the same torn cards as the steam of the pots
var _drops: Array[Array] = []    # [place, speed, ground, hot]
var _puffs: Array[Array] = []    # [place, wide, strength, seconds left]


func _init() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var b := SphereMesh.new()
	b.radius = 0.0042
	b.height = 0.0084
	b.radial_segments = 5
	b.rings = 2
	mm.mesh = b
	mm.instance_count = MOST
	mm.visible_instance_count = 0
	multimesh = mm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.86, 0.50, 0.16)
	m.emission_enabled = true
	m.emission = Color(0.42, 0.17, 0.03)
	m.roughness = 0.25
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	custom_aabb = AABB(Vector3(-4, -0.5, -2), Vector3(8, 4, 9))
	smoke.custom_aabb = custom_aabb
	add_child(smoke)


## a drop lets go at `p`. `ground`: how high what lies under it is; `hot`: whether that is hot
func drip(p: Vector3, ground: float, hot: bool) -> void:
	if _drops.size() < MOST:
		_drops.append([p, 0.0, ground, hot])


func puff(p: Vector3, wide: float, strength: float, secs: float) -> void:
	if _puffs.size() < 5:
		_puffs.append([p, wide, strength, secs])


## `hot`: what smokes all the time: [[place, wide, strength], ...] as in Steam
func frame(dt: float, hot: Array) -> void:
	for d: Array in _drops.duplicate():
		d[1] += 9.8 * dt
		d[0].y -= d[1] * dt
		if d[0].y <= d[2]:
			_drops.erase(d)
			if d[3]:
				Sfx.play("hiss", d[0], randf_range(0.10, 0.24), randf_range(1.1, 1.5))
				puff(Vector3(d[0].x, d[2] + 0.01, d[0].z), 0.03, 0.75, 0.8)
	multimesh.visible_instance_count = _drops.size()
	for i in _drops.size():
		var long := 1.0 + minf(_drops[i][1] * 0.8, 2.2)
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1, long, 1)), _drops[i][0]))
	var all := hot.duplicate()
	for p: Array in _puffs.duplicate():
		p[3] -= dt
		if p[3] <= 0.0:
			_puffs.erase(p)
		else:
			all.append([p[0], p[1], p[2] * minf(1.0, p[3] * 2.0)])
	smoke.frame(all, dt)
