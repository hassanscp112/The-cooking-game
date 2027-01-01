class_name Wisps
## (called Wisps because the Steam add-on brings a class of its own named Steam)
extends MultiMeshInstance3D
## All steam of the kitchen in one go. Every hot vessel gets its share of the cards.

const CARDS := 34
var _mm := MultiMesh.new()
var _at: Array[Vector3] = []


func _init() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = q
	_mm.instance_count = CARDS
	_mm.visible_instance_count = 0
	multimesh = _mm
	var m := ShaderMaterial.new()
	m.shader = preload("res://liquid/steam.gdshader")
	m.set_shader_parameter("grit", preload("res://liquid/art/grit.png"))
	m.render_priority = 118
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	custom_aabb = AABB(Vector3(-4, 0, -4), Vector3(8, 4, 8))      # until something is hot, see frame()
	for i in CARDS:
		_at.append(Vector3.INF)


## hot: [[place, wide, strength, how many cards if not the usual number, 1 for smoke], ...]
func frame(hot: Array, dt: float) -> void:
	var n := 0
	for h in hot:
		var cards: int = h[3] if h.size() > 3 else (9 if h[1] > 0.1 else 4)
		for k in cards:
			if n >= CARDS:
				break
			if _at[n] == Vector3.INF or _at[n].distance_to(h[0]) > 0.4:
				_at[n] = h[0]
			_at[n] = _at[n].lerp(h[0], 1.0 - exp(-dt * (2.0 + 3.0 * fmod(n * 0.618, 1.0))))      # it stays behind when the pot is moved
			_mm.set_instance_transform(n, Transform3D(Basis(), _at[n]))
			_mm.set_instance_custom_data(n, Color(fmod(n * 0.618034, 1.0), h[2], h[1], h[4] if h.size() > 4 else 0.0))
			n += 1
	if n:                                                    # drawn wherever in the camp it rises, not only around the cart
		var all := AABB(_at[0], Vector3.ZERO)
		for i in range(1, n):
			all = all.expand(_at[i])
		custom_aabb = all.grow(1.3)
	for i in range(n, CARDS):
		_at[i] = Vector3.INF
	_mm.visible_instance_count = n
