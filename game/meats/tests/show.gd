extends Node3D
## All the meats large and side by side, whole and cut, to judge how they look:
## xvfb-run -a -s "-screen 0 1600x1000x24" godot --rendering-method gl_compatibility --resolution 1600x1000 res://meats/tests/show.tscn -- OUT.png kind,kind,kind,kind [cooked 0..2] [brown 0..1]
## A row for each: from above, from the front end, from the back end, from below, cut across and along, a slice

var things := Node3D.new()
var cam := Camera3D.new()


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var kinds := a[1].split(",")
	var cooked := float(a[2]) if a.size() > 2 else 0.0
	var brown := float(a[3]) if a.size() > 3 else 0.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.13, 0.115, 0.10)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.5, 0.4)
	env.ambient_light_energy = 0.5
	cam.environment = env
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = kinds.size()
	add_child(cam)
	cam.look_at_from_position(Vector3(0, 0, 3), Vector3.ZERO)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.86, 0.68)
	sun.light_energy = 1.1
	add_child(sun)
	sun.look_at_from_position(Vector3(-0.8, 1.2, 1.6), Vector3.ZERO)
	add_child(things)
	for r in kinds.size():
		_row(kinds[r], r, kinds.size(), cooked, brown)
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a[0])
	get_tree().quit()


func _row(kind: String, r: int, rows: int, cooked: float, brown: float) -> void:
	var w := Foods.whole(kind)
	var m := Foods.look(kind).duplicate() as ShaderMaterial
	if Foods.ALL[kind].has("deep"):
		MeatCut.suit(m, kind)
	m.set_shader_parameter("cooked", minf(cooked, 1.0))
	m.set_shader_parameter("had", minf(cooked, 1.0))
	m.set_shader_parameter("over", maxf(cooked - 1.0, 0.0))
	if brown > 0.0:
		m.set_shader_parameter("seared", true)
		m.set_shader_parameter("brown_to", Vector3(0.6, 1.0, 0.6) * brown)
		m.set_shader_parameter("brown_from", Vector3(0.6, 1.0, 0.6) * brown)
	var z := w.along(Vector3.BACK)
	var x := w.along(Vector3.RIGHT)
	var y := w.along(Vector3.UP)
	var all := [[w, Vector3(0.35, 1.0, 0.75)], [w, Vector3(0.15, 0.35, 1.0)], [w, Vector3(-0.15, 0.35, -1.0)], [w, Vector3(0.3, -1.0, 0.4)]]
	var c: Dictionary = w.cut(Vector3.BACK, lerpf(z.x, z.y, 0.36))
	if c:
		all.append([c.under, Vector3(0.15, 0.25, 1.0)])
		var s: Dictionary = (c.under as Lump).cut(Vector3.FORWARD, -lerpf(z.x, z.y, 0.36) + 0.012)
		if s:
			all.append([s.under, Vector3(0.3, 0.6, 1.0)])
	c = w.cut(Vector3.RIGHT, lerpf(x.x, x.y, 0.42))
	if c:
		all.append([c.under, Vector3(1.0, 0.25, 0.25)])
	c = w.cut(Vector3.UP, lerpf(y.x, y.y, 0.55))
	if c:
		all.append([c.under, Vector3(0.1, 1.0, 0.4)])
	var wide := rows * 1.6 / 8.0
	for i in all.size():
		var l: Lump = all[i][0]
		var n := MeshInstance3D.new()
		n.mesh = l.to_mesh(l.middle)
		var own := m.duplicate() as ShaderMaterial
		own.set_shader_parameter("middle", l.middle)
		own.set_shader_parameter("uncut", l == w)
		n.material_override = own
		things.add_child(n)
		var to: Vector3 = (all[i][1] as Vector3).normalized()
		n.basis = Basis.looking_at(-to, Vector3.UP).inverse()
		var far := 0.0
		var high := 0.0
		var lo := Vector3.INF
		var hi := -Vector3.INF
		for p in l.p:
			var q := n.basis * (p - l.middle)
			lo = lo.min(q)
			hi = hi.max(q)
		far = hi.x - lo.x
		high = hi.y - lo.y
		var k := minf(wide * 0.94 / far, 0.94 / high)
		n.basis = n.basis.scaled(Vector3.ONE * k)
		n.position = Vector3((i - 3.5) * wide - (hi.x + lo.x) * 0.5 * k, (rows - 1) * 0.5 - r - (hi.y + lo.y) * 0.5 * k, 0)
