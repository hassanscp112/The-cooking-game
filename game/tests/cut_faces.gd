extends Node3D
## Every food with its cut faces turned to you, to look at them large: do they look good enough to eat, and does none of them show a cross?
## xvfb-run -a -s "-screen 0 1600x1000x24" godot --rendering-method gl_compatibility --resolution 1600x1000 res://tests/cut_faces.tscn -- OUT [kinds, or all] [cooked 0..2]
## Top row: whole, cut across in the middle from both sides, and near each end. Then along its length twice and slanted five ways, a quarter and a slice

const WIDE := 5
const HIGH := 3

var cam := Camera3D.new()
var things := Node3D.new()


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var kinds := a[1].split(",") if a.size() > 1 and a[1] != "all" else PackedStringArray(Foods.ALL.keys())
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.16, 0.10, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.42, 0.28)
	env.ambient_light_energy = 0.5
	cam.environment = env
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(cam)
	cam.look_at_from_position(Vector3(0, 0, 2), Vector3.ZERO)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.78, 0.52)
	sun.light_energy = 1.15
	add_child(sun)
	sun.look_at_from_position(Vector3(-0.8, 1.2, 1.6), Vector3.ZERO)
	add_child(things)
	for k in kinds:
		if not Foods.has(k) or not Cards.all.has(k):
			print("no ", k)
			continue
		await _sheet(k, out, float(a[2]) if a.size() > 2 else 0.0)
	get_tree().quit()


func _sheet(kind: String, out: String, cooked: float) -> void:
	for c in things.get_children():
		c.free()
	var w := Foods.whole(kind)
	var m := Foods.look(kind)
	if Foods.ALL[kind].has("sheet"):                         # a part of an animal: painted as in animals/limb.gd, raw
		m = m.duplicate()
		m.shader = Limb.LOOK
		m.set_shader_parameter("sheet", Foods.ALL[kind].sheet)
		m.set_shader_parameter("warmth", Foods.ALL[kind].shade)
		m.set_shader_parameter("crust", RoastCrust.new().picture())
		var fresh := PackedFloat32Array()
		fresh.resize(Lump.FACES)
		m.set_shader_parameter("cuts", fresh)
	elif Foods.ALL[kind].has("deep"):
		m = m.duplicate()
		MeatCut.suit(m, kind)
	elif kind == "boiled_egg":
		m = m.duplicate()
		m.shader = BoiledEgg.EGG
	m.set_shader_parameter("cooked", minf(cooked, 1.0))
	m.set_shader_parameter("over", maxf(cooked - 1.0, 0.0))
	var spine: Vector3 = Vector3.BACK if Foods.ALL[kind].axis == 2 else Vector3.UP
	var side := Vector3.UP if Foods.ALL[kind].axis == 2 else Vector3.BACK
	var size := 0.0
	for d in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		size = maxf(size, w.along(d).y - w.along(d).x)
	size *= 1.12
	cam.size = size * HIGH
	_show(w, Vector3(0.5, 0.75, 0.6).normalized(), 0, m, size)
	var cuts := [[spine, 0.5], [-spine, 0.5], [spine, 0.25], [spine, 0.75],
		[Vector3.RIGHT, 0.5], [side, 0.5], [(Vector3.RIGHT + side).normalized(), 0.42],
		[(spine + Vector3.RIGHT).normalized(), 0.5], [(spine + side * 0.6).normalized(), 0.38], [(spine * 0.7 - side + Vector3.RIGHT * 0.6).normalized(), 0.55]]
	var at := 1
	for c in cuts:
		var e := w.along(c[0])
		var two := w.cut(c[0], lerpf(e.x, e.y, c[1]))
		if not two.is_empty():
			_show(two.under, c[0], at, m, size)
		at += 1
	var e := w.along(spine)
	var half := w.cut(spine, lerpf(e.x, e.y, 0.5))
	if not half.is_empty():                                  # a quarter from two sides, and a thin slice
		var f: Vector2 = half.under.along(Vector3.RIGHT)
		var q: Dictionary = half.under.cut(Vector3.RIGHT, lerpf(f.x, f.y, 0.5))
		if not q.is_empty():
			_show(q.under, Vector3.RIGHT, at, m, size)
			_show(q.under, (Vector3.RIGHT + spine + side * 0.3).normalized(), at + 1, m, size)
		var s: Dictionary = half.under.cut(-spine, -lerpf(e.x, e.y, 0.5) + 0.005)
		if not s.is_empty():
			_show(s.under, (spine + side * 0.8).normalized(), at + 2, m, size)
			_show(s.under, -spine, at + 3, m, size)
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(kind + ".png"))
	print("shot ", kind)


func _show(l: Lump, to: Vector3, cell: int, m: ShaderMaterial, size: float) -> void:
	var n := MeshInstance3D.new()
	n.mesh = l.to_mesh(l.middle)
	var own := m.duplicate() as ShaderMaterial
	own.set_shader_parameter("middle", l.middle)
	own.set_shader_parameter("uncut", cell == 0)                # only meats/ has that one: it was done before it was cut
	own.set_shader_parameter("had", m.get_shader_parameter("cooked"))
	n.material_override = own
	things.add_child(n)
	var up := Vector3.UP if absf(to.y) < 0.9 else Vector3.FORWARD
	n.basis = Basis.looking_at(-to, up).inverse()
	n.position = Vector3((cell % WIDE - (WIDE - 1) * 0.5) * size, ((HIGH - 1) * 0.5 - cell / WIDE) * size, 0)
