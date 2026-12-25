class_name GlassLook
extends Node3D
## One glass of tea: the glass itself, the tea in it from the side, and what one sees through it.
## What is in it belongs to the Liquids. In here is only how it lies: strong at the bottom, weak on top, and how the pouring mixes it.

const LAYERS := 12

var item: Item
var liquids: Liquids
var layers := PackedVector4Array()       # x tea, y stewed, z sugar that melted, w stirred up; from the bottom up
var foam := 0.0
var sugar := 0.0                         # grams of sugar that lie on the bottom
var mint := Vector2.ZERO                 # grams of mint leaves in it, and what part of their taste they have given
var heap := 0.0                          # the same as one sees it
var churn := 0.0
var spin := 0.0                          # how fast the tea goes round, radians a second
var _swirl := 0.0
var _ml := 0.0
var _tea := 0.0
var _stewed := 0.0
var _shell: MeshInstance3D
var _body: MeshInstance3D
var _spoon: MeshInstance3D
var _glass := ShaderMaterial.new()
var _look := ShaderMaterial.new()
var _seed := 0.0
var _apart := 0.0                        # 1: a cook drinks, and the saucer with its spoon stays on the left palm


func _ready() -> void:
	layers.resize(LAYERS)
	_seed = fmod(item.id * 0.618034, 1.0)
	item.skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # it lies flat, one wouldn't see it
	item.skin.name = "saucer"                                # a traveler keeps it in the left hand while the glass goes up, see travelers/
	_shell = Paint.part("res://tea/art/tea.glb", "Glass")
	_shell.name = "glass"
	_glass.shader = preload("res://tea/glass.gdshader")
	_glass.render_priority = 112
	_shell.material_override = _glass
	_body = Paint.part("res://tea/art/tea.glb", "Tea")
	_look.shader = preload("res://tea/glass_tea.gdshader")
	_look.set_shader_parameter("grit", preload("res://liquid/art/grit.png"))
	_look.set_shader_parameter("seed", _seed)
	_body.material_override = _look
	_body.visible = false
	for n: MeshInstance3D in [_shell, _body]:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
	_spoon = Paint.part("res://tea/art/tea.glb", "Spoon")
	_spoon.name = "spoon"
	_spoon.material_override = item.skin.material_override
	_spoon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spoon.visibility_range_end = 3.2                         # from afar it is less than one pixel wide
	add_child(_spoon)
	var b: Brew = liquids.brews.get(item.id) if liquids else null
	if b:
		_fresh(b)


func _saucer(dt: float) -> void:
	var c: Cook = item.holders[0].cook if item.holders.size() == 1 else null
	var drinks := c != null and c.hands[1].held == null and (item.global_transform * Vector3(0, 0.0975, 0)).distance_to(c.head) < (0.19 if c.local else 0.30)      # friends drink at the edge of the hood
	if not drinks and _apart == 0.0:
		return
	_apart = move_toward(_apart, 1.0 if drinks else 0.0, dt * 5.0) if c else 0.0
	var there := item.global_transform
	if _apart > 0.0:
		there = there.interpolate_with(Transform3D(Basis(Vector3.UP, c.yaw), c.hands[1].shown * Hand.PALM), smoothstep(0.0, 1.0, _apart))
	item.skin.global_transform = there
	_spoon.global_transform = there


## what a picture of many of them at once needs, see tea.gd
func mesh_of(what: String) -> Mesh:
	return _body.mesh if what == "Tea" else _shell.mesh


func paint_of(what: String) -> Material:
	return _look if what == "Tea" else _glass


func has_tea() -> bool:
	return _body.visible


func amount() -> float:
	return _ml


## as if it had stood there for a while: all the same from the bottom to the top
func _fresh(b: Brew) -> void:
	_ml = b.amount()
	_tea = float(b.parts.get("tea", 0.0))
	_stewed = float(b.parts.get("stewed", 0.0))
	for i in LAYERS:
		layers[i] = Vector4(_tea, _stewed, 0.0, 0.0) / maxf(_ml, 1.0)


func frame(dt: float) -> void:
	_saucer(dt)
	_float()
	var b: Brew = liquids.brews.get(item.id)
	if b == null:
		return
	var ml := b.amount()
	if heap > sugar and ml > 0.5:                            # it melts: streaks rise from the bottom
		for i in 3:
			layers[i].z = minf(1.0, layers[i].z + (heap - sugar) * 0.25 * (3 - i) / 3.0)
	heap = Glide.ease_to(heap, 0.0, sugar, 0.3, dt).x if absf(heap - sugar) > 0.01 else sugar
	_dry(ml < 0.5 and heap > 0.15)
	if ml < 0.5:
		_ml = 0.0
		_tea = 0.0
		_stewed = 0.0
		foam = 0.0
		_body.visible = false
		_glass.set_shader_parameter("level", 0.0)
		_glass.set_shader_parameter("plain", 0.0)
		return
	var h := Hollow.of(item)
	var up := item.global_basis.y.normalized()
	var tip := up.angle_to(Vector3.UP)
	var tea := float(b.parts.get("tea", 0.0))
	var stewed := float(b.parts.get("stewed", 0.0))
	if absf(ml - _ml) > 0.02 or absf(tea - _tea) > 0.02:
		fall = lerpf(fall, liquids.fell.get(item.id, 0.1), 0.5)
		_change(ml, tea, stewed, dt)
	_settle(dt)
	churn = move_toward(churn, 0.0, dt * 1.6)
	foam = move_toward(foam, 0.0, dt * (0.010 + 0.05 * foam))
	spin *= exp(-dt * 0.7)
	_swirl = fmod(_swirl + spin * dt, TAU * 100.0)
	var top: Surface = liquids.tops.get(item.id)
	var level := h.level(ml, tip)
	var lean := item.global_basis.inverse() * (Vector3.UP - (Vector3(top.slosh.x, 0, top.slosh.y) if top else Vector3.ZERO)).normalized()
	var plain := smoothstep(0.08, 0.015, (tea + 2.0 * stewed) / ml)      # hardly any tea in it: clear water
	_body.visible = plain < 0.99
	_glass.set_shader_parameter("plain", plain)
	for m: ShaderMaterial in ([_look, top.mat] if top else [_look]):
		m.set_shader_parameter("layers", layers)
		m.set_shader_parameter("level", level)
		m.set_shader_parameter("up", lean)
		m.set_shader_parameter("foam", foam)
		m.set_shader_parameter("churn", churn)
		m.set_shader_parameter("swirl", _swirl)
		m.set_shader_parameter("heap", high())
		m.set_shader_parameter("plain", plain)
	if top:
		if top.mat.get_shader_parameter("grit") == null:
			top.mat.set_shader_parameter("grit", preload("res://liquid/art/grit.png"))
			top.mat.set_shader_parameter("seed", _seed)
		top.mat.set_shader_parameter("to_glass", item.global_transform.affine_inverse())
	_glass.set_shader_parameter("level", level)
	_glass.set_shader_parameter("up", lean)
	var low := layers[0]
	_glass.set_shader_parameter("foot", Vector3(0.62, 0.50, 0.36) * Vector3(exp(-low.x * 0.7 - low.y * 2.2), exp(-low.x * 1.9 - low.y * 3.2), exp(-low.x * 4.0 - low.y * 5.0)) + Vector3(0.05, 0.035, 0.025))


## something ran in or out. `fell`: how far the stream falls, metres, 0 when none is known
func _change(ml: float, tea: float, stewed: float, dt: float) -> void:
	if ml > _ml + 0.01:
		var more := ml - _ml
		var new := Vector4(maxf(tea - _tea, 0.0) / more, maxf(stewed - _stewed, 0.0) / more, 0.0, 1.0)
		new.x = minf(new.x, 1.0)
		new.y = minf(new.y, 1.0)
		_stretch(_ml / ml)
		var n := LAYERS * more / ml
		var deep := lerpf(0.10, 0.95, smoothstep(0.03, 0.30, fall))     # a high stream goes to the bottom, a gentle one stays on top
		var rest := n
		for i in range(LAYERS - 1, -1, -1):
			var share := clampf(rest, 0.0, 1.0)
			layers[i] = layers[i].lerp(new, share)
			rest -= share
			if rest <= 0.0:
				break
		# and it takes along what is already in there
		var mix := clampf(more / ml * 6.0, 0.0, 1.0) * deep
		if mix > 0.0:
			var mid := Vector4.ZERO
			for l in layers:
				mid += l
			mid /= LAYERS
			for i in LAYERS:
				var w := mix * smoothstep(-0.2, 1.0, deep + float(i) / LAYERS - 0.55)
				var l := layers[i].lerp(mid, w)
				l.w = maxf(l.w, minf(1.0, w * 4.0 + 0.4))
				layers[i] = l
		churn = minf(1.0, churn + dt * 6.0 * lerpf(0.35, 1.0, deep))
		spin = lerpf(spin, 2.4 * deep, 0.08)
		foam = minf(1.0, foam + more * lerpf(0.0010, 0.0115, smoothstep(0.10, 0.45, fall)) * clampf((tea + 2.0 * stewed) / ml * 1.6 + 0.12, 0.0, 1.0))
	else:                                                    # poured out or drunk: from the top
		_stretch(_ml / maxf(ml, 0.01))
	_ml = ml
	_tea = tea
	_stewed = stewed


var fall := 0.1                          # how far the last stream fell


## the layers lie on other heights now: the new top one was at `k` of the old height
func _stretch(k: float) -> void:
	var was := layers.duplicate()
	for i in LAYERS:
		var f := clampf((i + 0.5) / k - 0.5, 0.0, LAYERS - 1.0)
		var a := int(f)
		layers[i] = was[a].lerp(was[mini(a + 1, LAYERS - 1)], f - a)


## it mixes by itself, slowly; the threads fade
func _settle(dt: float) -> void:
	var k := clampf(dt * (0.12 + absf(spin) * 0.5 + churn * 1.5), 0.0, 0.4)
	for i in LAYERS - 1:
		var a := layers[i]
		var b := layers[i + 1]
		var d := (a - b) * k * 0.5
		d.w = 0.0
		layers[i] = a - d
		layers[i + 1] = b + d
	for i in LAYERS:
		layers[i].w = move_toward(layers[i].w, 0.0, dt * 0.09)
		layers[i].z = move_toward(layers[i].z, 0.0, dt * 0.12)


## how high the sugar lies, metres
func high() -> float:
	return clampf(heap * 0.0011, 0.0, 0.016)


## sugar in an empty glass: a small heap of its own, the one in the tea is drawn with the tea
func _dry(on: bool) -> void:
	if _heap == null:
		if not on:
			return
		_heap = MeshInstance3D.new()
		var m := SphereMesh.new()
		m.radius = 1.0
		m.height = 1.0
		m.is_hemisphere = true
		m.radial_segments = 12
		m.rings = 4
		_heap.mesh = m
		var s := ShaderMaterial.new()
		s.shader = preload("res://tea/sugar.gdshader")
		s.set_shader_parameter("grit", preload("res://liquid/art/grit.png"))
		_heap.material_override = s
		_heap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_heap)
	_heap.visible = on
	if on:
		_heap.transform = Transform3D(Basis.from_scale(Vector3(0.0245, high() * 1.35, 0.0245)), Vector3(0, 0.0162, 0))


var _heap: MeshInstance3D


# ---------------------------------------------------------------- mint

const LEAVES := 7
const LONG := 0.0195                     # of one leaf, metres
var _green: MultiMeshInstance3D
static var _leaf: ArrayMesh


## Leaves lie on top of the tea and go round with it. When it is drunk they are left lying on the bottom
func _float() -> void:
	var many := clampi(ceili(mint.x / 0.45), 1, LEAVES) if mint.x > 0.05 else 0
	if many == 0:
		if _green:
			_green.visible = false
		return
	if _green == null:
		_green = MultiMeshInstance3D.new()
		_green.name = "mint"
		_green.multimesh = MultiMesh.new()
		_green.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		_green.multimesh.mesh = _leaf_mesh()
		_green.multimesh.instance_count = LEAVES
		var m := ShaderMaterial.new()
		m.shader = preload("res://tea/mint.gdshader")
		m.set_shader_parameter("paint", load("res://gather/mint.png"))
		_green.material_override = m
		_green.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_green.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_green.visibility_range_end = 2.6
		add_child(_green)
	_green.visible = true
	_green.multimesh.visible_instance_count = many
	(_green.material_override as ShaderMaterial).set_shader_parameter("spent", mint.y)
	var top: Surface = liquids.tops.get(item.id) if liquids else null
	var swims := top != null and top.visible and _ml > 4.0
	var here := global_transform.affine_inverse()
	for i in many:
		var a := i * 2.4 + _seed * TAU + _swirl * 0.7
		var out := sqrt((i + 0.35) / many)
		var turned := Basis(Vector3.UP, a * 1.7 + i * 1.3 + _swirl * 0.4)
		var size := 0.82 + 0.26 * fmod(i * 0.618 + _seed, 1.0)
		turned = turned * Basis(Vector3.RIGHT, 0.10 * sin(i * 2.1)) * Basis(Vector3.BACK, 0.16 * cos(i * 3.7))
		if swims:
			var way := top.global_basis * Vector3(cos(a), 0, sin(a))      # to the glass
			var far := maxf(way.length() - LONG * 0.5 * size, 0.0) * out * 0.92
			var up := top.global_basis.x.cross(-top.global_basis.z).normalized()
			var lies := Basis(Quaternion(Vector3.UP, up)) if up.dot(Vector3.UP) > -0.9 else Basis()
			var bob := churn * 0.0015 * sin(_swirl * 9.0 + i * 2.0)
			_green.multimesh.set_instance_transform(i, here * Transform3D((lies * turned).scaled(Vector3.ONE * size), top.global_position + way.normalized() * far + up * (0.0006 + 0.0005 * i + bob)))
		else:
			_green.multimesh.set_instance_transform(i, Transform3D(turned.scaled(Vector3.ONE * size), Vector3(cos(a) * out * 0.0075, 0.0170 + 0.0009 * i, sin(a) * out * 0.0075)))


## one leaf, painted like those on the bunch: [how far along, half as wide, how high its middle and its edge lie]
static func _leaf_mesh() -> ArrayMesh:
	if _leaf == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rows := [[0.0, 0.0006, 0.0010, 0.0010], [0.20, 0.0044, 0.0, 0.0010], [0.48, 0.0060, -0.0002, 0.0013], [0.78, 0.0040, 0.0002, 0.0012], [1.0, 0.0002, 0.0014, 0.0014]]
		var at := func(r: Array, side: float) -> void:
			st.set_uv(Vector2(0.252 + side * 0.248 * r[1] / 0.0060, 0.010 + 0.355 * r[0]))
			st.add_vertex(Vector3(side * r[1], r[2] if side == 0.0 else r[3], (r[0] - 0.5) * LONG))
		for i in rows.size() - 1:
			for side: float in [-1.0, 1.0]:
				var q := [[rows[i], 0.0], [rows[i], side], [rows[i + 1], side], [rows[i], 0.0], [rows[i + 1], side], [rows[i + 1], 0.0]]
				if side > 0.0:
					q.reverse()
				for v: Array in q:
					at.call(v[0], v[1])
		st.generate_normals()
		_leaf = st.commit()
	return _leaf
