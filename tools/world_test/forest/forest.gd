extends "res://tests/globe/globe_world.gd"
## A deep oak and beech wood to the horizon, 435 trees a hectare, on the round test world: what it looks like and what it costs. Same words as globe_world.gd, and:
##   levels fine plain pictures shade roof (which of them are drawn; without a word: all)   full METRES (whole trees up to here)   fine METRES   clear METRES (a round place without trees where one stands)
##   cost NAME (how much of it each part is)
## Three kinds (oak, small oak, beech: the shapes of the test map's farm meadow), four ways to draw a tree:
##   up to 22 m the fine shape, about 5,000 triangles; up to 90 m the plainer one, about 550; then pictures, two triangles each, fewer and fewer of them; and from 110 m on the ground
##   itself rises into the crowns, painted with a picture of these same crowns from above.

const SHAPES := [["oak", 0], ["oak2", 1], ["beech", 2]]
const CELL_ := 16.0                                            # whole trees are sorted in squares of 16 m
const MANY := 0.696
const SHEET := 256                                            # dots of one picture

var fine := 22.0
var full := 90.0
var clear_wide := 0.0
var clear_at := [0.0, 0.0]
const ALL := ["ferns", "fine", "plain", "pictures", "shade", "roof"]
var levels := ALL
var forms: Array[Vector3] = []
var shapes := {}                                              # "0_fine": [[mesh, material], [mesh, material]] bark, leaves
var crowds := {}                                              # "0_fine": [MultiMesh, [nodes]]
var ferns := []                                               # [MultiMesh, node] of two shapes
var fern_cells := {}
var cells := {}                                               # Vector2i on the map in steps of 16 m: its trees, [Transform3D on the map..., kind, luck]
var sorted_at := Vector3.INF
var sorted_way := 1e9
var sort_took := 0.0
var sorts := 0
var grown_took := 0.0
var counts_ := {}


func _plant() -> void:
	pool.card = []
	used.card = 0
	var names := {bark = [], leaves = []}
	var kinds: Node = (load("res://assets/lands/meadow/kinds.glb") as PackedScene).instantiate()
	var plants: Texture2D = load("res://assets/lands/meadow/plants.png")
	var tints := [[Color(0.27, 0.235, 0.19), Color(0.82, 0.83, 1.12)], [Color(0.25, 0.22, 0.18), Color(0.76, 0.76, 1.00)], [Color(0.36, 0.35, 0.32), Color(0.88, 0.93, 0.98)]]
	for s: Array in SHAPES:
		var k: int = s[1]
		for l in 2:
			var got := []
			for part in 2:
				var n: MeshInstance3D = kinds.find_child("%s_%s%d" % [s[0], "l" if part else "", l], true, false)
				var m := ShaderMaterial.new()
				m.shader = load("res://tests/forest/whole.gdshader")
				for p in ["base_map", "colour_map", "high_a", "high_b", "high_c", "steep_a", "steep_b", "steep_c"]:
					m.set_shader_parameter(p, mats.tree.get_shader_parameter(p))
				m.set_shader_parameter("leaves", part == 1)
				m.set_shader_parameter("plants", plants)
				m.set_shader_parameter("grain", mats.tree.get_shader_parameter("high_c"))
				m.set_shader_parameter("tint", tints[k][part])
				m.set_shader_parameter("step_", float(l))
				mats["whole_%d_%d_%d" % [k, l, part]] = m
				got.append([n.mesh, m])
			shapes["%d_%s" % [k, ["fine", "plain"][l]]] = got
		var box: AABB = shapes["%d_fine" % k][1][0].get_aabb()
		var wide := maxf(maxf(box.size.x, box.size.z), box.end.y) * 1.06
		forms.append(Vector3(wide, box.end.y * 0.5, 0))
	for k in 3:                                                # what throws the shade is the plainer shape, whether one sees that or the fine one
		for what: String in ["fine", "plain", "shade"]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.use_colors = false
			var nodes := []
			var mm2 := mm.duplicate() as MultiMesh
			for part in 2:
				var one: Array = shapes["%d_%s" % [k, "fine" if what == "fine" else "plain"]][part]
				var q: MultiMesh = [mm, mm2][part]
				q.mesh = one[0]
				var n := MultiMeshInstance3D.new()
				n.multimesh = q
				n.material_override = one[1]
				if what == "shade":
					n.material_override = one[1].duplicate()
					n.material_override.set_shader_parameter("step_", 2.0)
					mats["shade_%d_%d" % [k, part]] = n.material_override
					n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				else:
					n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				n.custom_aabb = AABB(Vector3(-300, -300, -300), Vector3(600, 600, 600))
				world.add_child(n)
				nodes.append(n)
			crowds["%d_%s" % [k, what]] = [mm, mm2, nodes]
	kinds.free()
	kinds = (load("res://assets/lands/green/kinds.glb") as PackedScene).instantiate()
	for i in 2:
		var f: MeshInstance3D = kinds.find_child("fern%d" % i, true, false)
		var m: ShaderMaterial = shapes["0_plain"][1][1].duplicate()
		m.set_shader_parameter("plants", load("res://assets/lands/green/plants.png"))
		m.set_shader_parameter("tint", Color(0.95, 1.05, 0.80))
		m.set_shader_parameter("step_", 3.0)
		m.set_shader_parameter("is_fern", true)
		mats["fern_%d" % i] = m
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = f.mesh
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.layers = 2                                            # without an ink line round every leaf, as everywhere in the game
		world.add_child(n)
		ferns.append([mm, n])
	kinds.free()
	var card := ShaderMaterial.new()
	card.shader = load("res://tests/forest/card.gdshader")
	for p in ["base_map", "colour_map", "high_a", "high_b", "high_c", "steep_a", "steep_b", "steep_c"]:
		card.set_shader_parameter(p, mats.tree.get_shader_parameter(p))
	mats.card = card
	card.set_shader_parameter("forms", PackedVector3Array(forms))
	card.set_shader_parameter("sheet", await _pictures(false))
	card.set_shader_parameter("sheet_normal", await _pictures(true))
	mats.ground.set_shader_parameter("roof", await _from_above(false))
	mats.ground.set_shader_parameter("roof_way", await _from_above(true))
	var quad := _mesh(PackedVector3Array([Vector3(-0.5, 1, 0), Vector3(0.5, 1, 0), Vector3(0.5, 0, 0), Vector3(-0.5, 0, 0)]), PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK]),
		PackedColorArray(), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), PackedVector2Array(), PackedInt32Array([0, 1, 2, 0, 2, 3]))
	trees = MultiMesh.new()
	trees.transform_format = MultiMesh.TRANSFORM_3D
	trees.use_custom_data = true
	trees.mesh = quad
	trees.instance_count = 1024
	for i in 1024:
		trees.set_instance_transform(i, Transform3D())
		trees.set_instance_custom_data(i, Color((i % 32) / 31.0, (i / 32) / 31.0, 0, 0))
	for k: String in mats:
		if k != "sky":
			mats[k].set_shader_parameter("deep_wood", 1.0)


func _stage(size: Vector2i) -> SubViewport:
	var sv := SubViewport.new()
	sv.size = size
	sv.transparent_bg = true
	sv.own_world_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	return sv


func _snap(sv: SubViewport, file: String) -> ImageTexture:
	for i in 3:
		await RenderingServer.frame_post_draw
	var img := sv.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	if out:
		img.save_png(out.path_join(file))
	img.fix_alpha_edges()
	img.generate_mipmaps()
	sv.queue_free()
	return ImageTexture.create_from_image(img)


func _painted(from: ShaderMaterial, ways: bool, top: bool, crown: Vector4) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://tests/forest/shot.gdshader")
	for p in ["leaves", "plants", "grain", "tint"]:
		m.set_shader_parameter(p, from.get_shader_parameter(p))
	m.set_shader_parameter("ways", ways)
	m.set_shader_parameter("from_top", top)
	m.set_shader_parameter("crown", crown)
	return m


## where a kind's leaves are: how high their middle, how wide, how high half of them
func _crown(k: int, what: String) -> Vector4:
	var b: AABB = shapes["%d_%s" % [k, what]][1][0].get_aabb()
	return Vector4(b.get_center().y, (b.size.x + b.size.z) * 0.25, b.size.y * 0.5, 0)


## each kind from four sides, and from 0, 25 and 50 degrees up
func _pictures(ways: bool) -> ImageTexture:
	var sv := _stage(Vector2i(12, 3) * SHEET)
	var all: Image = null
	for row in 3:                                              # one camera for each row, one after the other
		for c in sv.get_children():
			sv.remove_child(c)
			c.queue_free()
		var cm := Camera3D.new()
		cm.projection = Camera3D.PROJECTION_ORTHOGONAL
		cm.keep_aspect = Camera3D.KEEP_HEIGHT
		cm.size = 300.0
		cm.far = 2000.0
		var tip := deg_to_rad(row * 25.0)
		cm.basis = Basis(Vector3.RIGHT, -tip)
		cm.position = cm.basis.z * 1000.0
		sv.add_child(cm)
		for i in 12:
			var k := i / 4
			var size := 100.0 / forms[k].x
			var turn_ := Basis(Vector3.UP, (i % 4 + 0.5) / 4.0 * TAU).scaled(Vector3.ONE * size)
			var mid := cm.basis * Vector3(-550.0 + 100.0 * i, 100.0 - 100.0 * row, 0)
			for part: Array in shapes["%d_fine" % k]:
				var n := MeshInstance3D.new()
				n.mesh = part[0]
				var m := _painted(part[1], ways, false, _crown(k, "fine"))
				n.material_override = m
				n.transform = Transform3D(turn_, mid - Vector3(0, forms[k].y * size, 0))
				sv.add_child(n)
		for i in 3:
			await RenderingServer.frame_post_draw
		var got := sv.get_texture().get_image()
		got.convert(Image.FORMAT_RGBA8)
		if all == null:
			all = got
		else:
			all.blit_rect(got, Rect2i(0, row * SHEET, 12 * SHEET, SHEET), Vector2i(0, row * SHEET))
	sv.queue_free()
	if out:
		all.save_png(out.path_join("trees_%s.png" % ("ways" if ways else "look")))
	if not ways:
		all.fix_alpha_edges()
	all.generate_mipmaps()
	return ImageTexture.create_from_image(all)


## 128 m of wood from above, one after the other without a seam
func _from_above(ways: bool) -> ImageTexture:
	var sv := _stage(Vector2i(512, 512))
	var cm := Camera3D.new()
	cm.projection = Camera3D.PROJECTION_ORTHOGONAL
	cm.size = 128.0
	cm.far = 200.0
	cm.basis = Basis(Vector3.RIGHT, -PI / 2)
	cm.position = Vector3(64, 100, 64)
	sv.add_child(cm)
	var lists := [[], [], []]
	for j in range(-4, 36):
		for i in range(-4, 36):
			var t := tree(posmod(i, 32) + 1024, posmod(j, 32) + 1024)
			if t:
				lists[t[0]].append([Transform3D(t[1], Vector3(i * 4.0 + t[2].x, 0, j * 4.0 + t[2].y)), t[3]])
	for k in 3:
		for part: Array in shapes["%d_plain" % k]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = part[0]
			mm.instance_count = lists[k].size()
			for i in lists[k].size():
				mm.set_instance_transform(i, lists[k][i][0])
				mm.set_instance_custom_data(i, lists[k][i][1])
			var n := MultiMeshInstance3D.new()
			n.multimesh = mm
			n.material_override = _painted(part[1], ways, true, _crown(k, "plain"))
			sv.add_child(n)
	return await _snap(sv, "roof_%s.png" % ("ways" if ways else "look"))


## the tree of this place, in steps of 4 m on the map: [kind, how big and which way round, where from the place, lucks], or nothing. The same sum as in card.gdshader
func tree(x: int, z: int) -> Array:
	var h := ((posmod(x, 75000) * 73856093) & 0xffffffff) ^ (((z + 80000) * 19349663) & 0xffffffff)
	h ^= h >> 16
	h = (h * 0x7feb352d) & 0xffffffff
	h ^= h >> 15
	h = (h * 0x846ca68b) & 0xffffffff
	h ^= h >> 16
	var l := [(h & 255) / 255.0, ((h >> 8) & 255) / 255.0, ((h >> 16) & 255) / 255.0, ((h >> 24) & 255) / 255.0]
	if l[3] >= MANY:
		return []
	var kind := mini(int(fposmod(l[3] * 7.13, 1.0) * 3.0), 2)
	var big := 1.0 if posmod(x, 4) == 0 and posmod(z, 4) == 0 else 0.0
	var more := 1.25 if kind == 1 else 1.0
	var wide: float = (lerpf(0.56, 0.72, l[2]) + 0.14 * big) * more
	var high: float = (lerpf(0.82, 1.02, fposmod(l[2] * 5.7, 1.0)) + 0.10 * big) * more
	return [kind, Basis(Vector3.UP, (floorf(l[0] * 3.99) + 0.5) / 4.0 * TAU).scaled(Vector3(wide, high, wide)), Vector2(l[0] - 0.5, l[1] - 0.5) * 3.4, Color(l[2], l[0], fposmod(l[3] * 91.7, 1.0))]


func _trees_of(c: Vector2i) -> Array:
	if not cells.has(c):
		var from := Time.get_ticks_usec()
		var got := []
		for j in 4:
			for i in 4:
				var t := tree(c.x * 4 + i, c.y * 4 + j)
				if t:
					var x: float = (c.x * 4 + i) * 4.0 + t[2].x
					var z: float = (c.y * 4 + j) * 4.0 + t[2].y
					var y := height(x, z)
					if y > 3.5:
						got.append([x, y, z, t[0], t[1], t[3]])
		cells[c] = got
		grown_took += Time.get_ticks_usec() - from
	return cells[c]


## ferns stand in patches, up to three on a square of 2 m
func _ferns_of(c: Vector2i) -> Array:
	if not fern_cells.has(c):
		var from := Time.get_ticks_usec()
		var got := [PackedFloat64Array(), PackedFloat64Array()]
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(c)
		for i in 190:
			var x := (c.x + rng.randf()) * CELL_
			var z := (c.y + rng.randf()) * CELL_
			var k := rng.randi() % 2
			var big := rng.randf_range(0.8, 1.5)
			var a := rng.randf() * TAU
			var l := rng.randf()
			var p: float = highs[2][(posmod(floori(z * 20.0), 1024) * 1024 + posmod(floori(x * 20.0), 1024)) * 2 + 1]
			if p + l * 0.3 < 0.22:
				continue
			got[k].append_array([cos(a) * big, sin(a) * big, x, height(x, z), z, big, l])
		fern_cells[c] = got
		grown_took += Time.get_ticks_usec() - from
	return fern_cells[c]


## which whole trees are drawn, and how. Again after every 2 m and every 10 degrees
func _sort(eye: Vector3) -> void:
	var ex := Globe.x + eye.x
	var ez := Globe.z + eye.z
	var lists := {}
	for k: String in crowds:
		lists[k] = PackedFloat32Array()
	var ahead_ := Vector2(sin(deg_to_rad(turn)), -cos(deg_to_rad(turn)))
	var half := cos(deg_to_rad(cam.fov * 0.5 * 1.78 + 14.0))
	var n := ceili(full / CELL_) + 1
	var mid := Vector2i(floori(ex / CELL_), floori(ez / CELL_))
	counts_ = {fine = 0, plain = 0, shade = 0}
	for cz in range(mid.y - n, mid.y + n + 1):
		for cx in range(mid.x - n, mid.x + n + 1):
			var to := Vector2((cx + 0.5) * CELL_ - ex, (cz + 0.5) * CELL_ - ez)
			var far := to.length()
			if far > full + 12.0:
				continue
			var seen := far < 30.0 or to.dot(ahead_) / far > half - 14.0 / far
			for t: Array in _trees_of(Vector2i(cx, cz)):
				var x: float = t[0] - ex
				var z: float = t[2] - ez
				var d := sqrt(x * x + z * z + lift * lift)
				if d > full + 2.0 or clear_wide > 0.0 and Vector2(t[0] - clear_at[0], t[2] - clear_at[1]).length() < clear_wide:
					continue
				var b: Basis = t[4]
				var row := [b.x.x, b.y.x, b.z.x, t[0] - Globe.x, b.x.y, b.y.y, b.z.y, t[1] - 0.15, b.x.z, b.y.z, b.z.z, t[2] - Globe.z, t[5].r, t[5].g, t[5].b, 1.0]
				lists["%d_shade" % t[3]].append_array(row)
				counts_.shade += 1
				if not seen:
					continue
				if d < fine + 2.0:
					lists["%d_fine" % t[3]].append_array(row)
					counts_.fine += 1
				if d > fine * 0.75 - 2.0:
					lists["%d_plain" % t[3]].append_array(row)
					counts_.plain += 1
	for k in 2:
		var row := PackedFloat32Array()
		for cz in range(mid.y - 3, mid.y + 4):
			for cx in range(mid.x - 3, mid.x + 4):
				var to := Vector2((cx + 0.5) * CELL_ - ex, (cz + 0.5) * CELL_ - ez)
				if to.length() > 46.0 or to.length() > 14.0 and to.dot(ahead_) / to.length() < half - 14.0 / to.length():
					continue
				var f: PackedFloat64Array = _ferns_of(Vector2i(cx, cz))[k]
				for i in range(0, f.size(), 7):
					if clear_wide > 0.0 and Vector2(f[i + 2] - clear_at[0], f[i + 4] - clear_at[1]).length() < clear_wide:
						continue
					row.append_array([f[i], 0.0, f[i + 1], f[i + 2] - Globe.x, 0.0, f[i + 5], 0.0, f[i + 3], -f[i + 1], 0.0, f[i], f[i + 4] - Globe.z, f[i + 6], f[i + 6], f[i + 6], 1.0])
		ferns[k][0].instance_count = row.size() / 16
		if row:
			ferns[k][0].buffer = row
		ferns[k][1].visible = row.size() > 0 and "ferns" in levels
		ferns[k][1].custom_aabb = AABB(eye - Vector3(50, 60, 50), Vector3(100, 120, 100))
		counts_["fern%d" % k] = row.size() / 16
	for k: String in crowds:
		var what := k.get_slice("_", 1)
		for part in 2:
			var mm: MultiMesh = crowds[k][part]
			mm.instance_count = lists[k].size() / 16
			if mm.instance_count:
				mm.buffer = lists[k]
			crowds[k][2][part].visible = mm.instance_count > 0 and what in levels
			crowds[k][2][part].position = Vector3.ZERO
			crowds[k][2][part].custom_aabb = AABB(eye - Vector3(full + 10, 130, full + 10), Vector3(full * 2 + 20, 260, full * 2 + 20))


func _draw_world() -> void:
	var moved := [Globe.x, Globe.z]
	super()
	var eye := cam.position + Vector3(ahead.x, 0, ahead.y)
	if laid_new:
		_all_cards(eye)
	sun.directional_shadow_max_distance = full * 1.5
	_rest(eye, moved != [Globe.x, Globe.z])


func _all_cards(eye: Vector3) -> void:
	used.card = 0
	for tz in range(floori((eye.z - 6000.0) / 1024.0), floori((eye.z + 6000.0) / 1024.0) + 1):
		for tx in range(floori((eye.x - 6000.0) / 1024.0), floori((eye.x + 6000.0) / 1024.0) + 1):
			_cards(tx * 1024.0, tz * 1024.0, 1024.0, eye.x, eye.z)
	for i in range(used.card, pool.card.size()):
		pool.card[i].visible = false


func _rest(eye: Vector3, moved: bool) -> void:
	var clear_ := Vector4(clear_at[0] - Globe.x, clear_at[1] - Globe.z, clear_wide, 0.0) if clear_wide > 0.0 else Vector4(1e7, 1e7, 0.0, 0.0)
	for k: String in mats:
		if k != "sky":
			mats[k].set_shader_parameter("clearing", clear_)
			mats[k].set_shader_parameter("full", full)
			mats[k].set_shader_parameter("fine", fine)
			mats[k].set_shader_parameter("clock", clock)
			mats[k].set_shader_parameter("deep_wood", 1.0 if "roof" in levels or k != "ground" else 0.0)
	mats.card.set_shader_parameter("zero_four", Vector2i(roundi(Globe.x / 4.0), roundi(Globe.z / 4.0)))
	mats.ground.set_shader_parameter("zero_roof", Vector2(fposmod(Globe.x, 128.0), fposmod(Globe.z, 128.0)) / 128.0)
	if moved or Vector2(sorted_at.x - eye.x, sorted_at.z - eye.z).length() > 2.0 or absf(wrapf(turn - sorted_way, -180.0, 180.0)) > 10.0:
		var from := Time.get_ticks_usec()
		grown_took = 0.0
		_sort(eye)
		sort_took = (Time.get_ticks_usec() - from - grown_took) / 1000.0
		sorts += 1
		sorted_at = eye
		sorted_way = turn


func _wood(_x: float, _z: float, _size: float, _ex: float, _ez: float) -> void:
	pass                                                       # the small wood of globe_world.gd


## squares of pictures, 1024 places each: 4 m apart up to 1000 m, then every second, fourth and eighth of them
func _cards(x: float, z: float, size: float, ex: float, ez: float) -> void:
	var d := _off(x, z, size, ex, ez)
	if d > 6000.0 or not "pictures" in levels:
		return
	if size > 128.0 and d < (3850.0 if size > 512.0 else 2250.0 if size > 256.0 else 1020.0):
		var h := size * 0.5
		_cards(x, z, h, ex, ez)
		_cards(x + h, z, h, ex, ez)
		_cards(x, z + h, h, ex, ez)
		_cards(x + h, z + h, h, ex, ez)
		return
	if sqrt(pow(maxf(absf(x - ex), absf(x + size - ex)), 2) + pow(maxf(absf(z - ez), absf(z + size - ez)), 2) + lift * lift) < full * 0.75 or not (_what(x, z, size) & 1):
		return
	var room := _room(x, z, size, 30.0) if d < 450.0 else AABB(Vector3(-0.1, -400, -0.1), Vector3(1.2, 1500, 1.2))
	_one("card", x, z, size, trees, mats.card, room, d < 160.0 and "shade" in levels)


func _do(words: String) -> void:
	for line in words.split(";", false):
		var w := line.strip_edges().split(" ", false)
		match w[0]:
			"levels":
				levels = Array(w.slice(1)) if w.size() > 1 else ALL
				laid = Vector3.INF
				sorted_at = Vector3.INF
			"full":
				full = float(w[1])
				sorted_at = Vector3.INF
			"fine":
				fine = float(w[1])
				sorted_at = Vector3.INF
			"clear":
				clear_wide = float(w[1])
				clear_at = [mx, mz]
				sorted_at = Vector3.INF
			"set": mats[w[1]].set_shader_parameter(w[2], float(w[3]))      # set card lit 0.6
			"pairs":                                             # pairs METRES N NAME EVERY: at N places EVERY metres apart, the picture once as it is and once drawn for who stands METRES further on
				DirAccess.make_dir_recursive_absolute(out.path_join(w[3]))
				var dir := Vector2(sin(deg_to_rad(turn)), -cos(deg_to_rad(turn)))
				for i in int(w[2]):
					var stop := clock
					for b in 2:
						ahead = dir * float(w[1]) * b
						for k in 2:
							clock = stop
							await _frame()
						_small().save_png(out.path_join("%s/%03d%s.png" % [w[3], i, "ab"[b]]))
					ahead = Vector2.ZERO
					mx += dir.x * float(w[4])
					mz += dir.y * float(w[4])
			"hills": _hills()
			"path": _path(float(w[1]))
			"cost": await _cost(w[1])
			_: await super(line)


func _seen() -> Array:
	var v := view.view.get_viewport_rid()
	return [RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)]


func _cost(called: String) -> void:
	var all := levels
	var got := {}
	for without: String in ["", "ferns", "fine", "plain", "pictures", "shade"]:
		levels = all.filter(func(k: String) -> bool: return k != without)
		laid = Vector3.INF
		sorted_at = Vector3.INF
		for i in 3:
			await _frame()
		got[without] = _seen()
	levels = all
	laid = Vector3.INF
	sorted_at = Vector3.INF
	await _frame()
	var whole: Array = got[""]
	var took := [0.0, 0.0]
	for i in 2:                                                # standing still, and on the step that lays everything out anew
		for k in 5:
			if i:
				laid = Vector3.INF
				sorted_at = Vector3.INF
			var from := Time.get_ticks_usec()
			_draw_world()
			took[i] += (Time.get_ticks_usec() - from) / 5000.0
	var s := "COST %s: seen %d k triangles in %d draws, shade %d k in %d;" % [called, whole[0] / 1000, whole[1], whole[2] / 1000, whole[3]]
	for k in ["ferns", "fine", "plain", "pictures", "shade"]:
		s += " %s %d k + %d k shade," % [k, (whole[0] - got[k][0]) / 1000, (whole[2] - got[k][2]) / 1000]
	print(s, " trees ", counts_, ", squares of pictures ", used.card, ", sorting ", snappedf(sort_took, 0.01), " ms, script for a frame %.2f ms, %.2f when all is laid out anew (every 2 m), buffers " % took, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0, " MB, pictures ", Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, " MB")


## where one can walk so many metres straight on without meeting a trunk
func _path(long: float) -> void:
	var best := [0.0]
	for n in 400:
		var x := mx + (n % 20 - 10) * 2.0
		var z := mz + (n / 20 - 10) * 2.0
		for a in 72:
			var way := Vector2(sin(a * TAU / 72), -cos(a * TAU / 72))
			var room := INF
			for t: Array in _near_line(x, z, way, long):
				var to := Vector2(t[0] - x, t[2] - z)
				var on := clampf(to.dot(way), 0.0, long)
				room = minf(room, (to - way * on).length())
				if room < best[0]:
					break
			if room > best[0]:
				best = [room, x, z, a * 5]
	print("SHOT path of %.0f m with %.2f m to the next trunk: map %.1f %.1f, looking %d" % [long, best[0], best[1], best[2], best[3]])


func _near_line(x: float, z: float, way: Vector2, long: float) -> Array:
	var got := []
	var done := {}
	for i in range(0, int(long) + 9, 8):
		var c := Vector2i(floori((x + way.x * i) / CELL_), floori((z + way.y * i) / CELL_))
		for j in 9:
			var k := c + Vector2i(j % 3 - 1, j / 3 - 1)
			if not done.has(k):
				done[k] = true
				got.append_array(_trees_of(k))
	return got


## tops with much wood round them: for choosing a place to look from
func _hills() -> void:
	var found := []
	for j in range(60, 960, 3):
		for i in range(0, 2048, 3):
			var q := (j * 2048 + i) * 4
			if base[q] < 120.0 or base[q] > 420.0:
				continue
			var x := (i + 0.5) * 146.484375
			var z := (j + 0.5) * 146.484375
			var h := height(x, z)
			if h > 520.0:
				continue
			var low := 0.0
			var dry := true
			for a in 12:
				for r in [700.0, 1400.0, 2200.0]:
					var g := height(x + r * cos(a * TAU / 12), z + r * sin(a * TAU / 12))
					low += maxf(h - g, -60.0) / 36.0
					dry = dry and g > 5.0
			if dry and low > 90.0:
				found.append([low, x, z, h])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for f: Array in found.slice(0, 14):
		print("SHOT hill %d m over what lies round it, at map %.0f %.0f, %d m high" % [f[0], f[1], f[2], f[3]])
