extends "res://tests/moving.gd"
## The labels cut into stations and containers:   godot --headless --fixed-fps 60 res://labels/tests/run.tscn
## Has everything its own, does it look at the cook, does it stay on what it belongs to, and is there no cross on the sheet.

var l: Labels


func tests() -> Array[Callable]:
	return [_sheet, _stations, _things, _looks_at_you, _comes_back, _comes_along]


func _sheet() -> void:
	l = main.find_children("*", "Labels", true, false)[0] if main.find_children("*", "Labels", true, false) else null
	check("there is somebody who labels", l != null)
	var used := Labels.STATIONS.keys().map(func(n: String) -> String: return Labels.STATIONS[n].get("cell", n)) + (Labels.THINGS.values() + Labels.NUMBERS.values()).map(func(t: Array) -> String: return t[0]) + CampSign.SAYS      # those two hang on the cart of a journey only
	var img: Image = (load(Labels.SHEET) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	for n: String in used:
		var c := Labels.cell(n)
		var r := Rect2(c[0], c[1], c[2], c[3])
		var others := Labels._cells.keys().filter(func(o: String) -> bool: return o != n and r.intersects(Rect2(Labels._cells[o][0], Labels._cells[o][1], Labels._cells[o][2], Labels._cells[o][3])))
		check("%s has a place of its own on the sheet" % n, Rect2(0, 0, 1, 1).encloses(r) and others.is_empty(), others)
		check("  as wide and high as in metres", absf((c[2] * img.get_width()) / (c[3] * img.get_height()) / (c[4] / c[5]) - 1.0) < 0.05, [c[4], c[5]])
	var idle := Labels._cells.keys().filter(func(n: String) -> bool: return not n in used)
	check("nothing on the sheet that nobody uses", idle.is_empty(), idle)


func _stations() -> void:
	await wait(1.0)
	var without := Labels.STATIONS.keys().filter(func(n: String) -> bool: return not is_instance_valid(l._on.get(n)))
	check("every station has its label", without.is_empty(), without)
	for n: String in Labels.STATIONS:
		var m := l.skin_of(n)
		check("%s: cut into its own surface" % n, m != null and _is(m.material_override, Labels.STATIONS[n].get("cell", n)), m)


func _things() -> void:
	for it in k.items:
		var line := Labels._line(it)
		if line.is_empty():
			continue
		if it.skin.layers == 0:                              # drawn with others like it
			check("%s %d has its word among the others" % [it.kind, it.id], Labels.which(it).b > 0.0)
		else:
			check("%s %d says %s" % [it.kind, it.id, line[0]], _is(it.skin.material_override, line[0]))
	var one := k.make("water_jug", k.new_id(), Transform3D(Basis(), Vector3(0.0, 1.02, 0.5)))
	await wait(0.2)
	check("a new jug has it at once", _is(one.skin.material_override, "water"))
	check("and shares its paint with the first one", k.items.any(func(o: Item) -> bool: return o != one and o.kind == "water_jug" and o.skin.material_override == one.skin.material_override))
	k.vanish(one)
	await wait(0.2)


## From the counter, or from the tripod in the middle of the kitchen. Those that lie flat on a board are for whoever works there: one stands at the board's own -z
func _looks_at_you() -> void:
	var counter := Vector3(0.0, 1.55, -1.1)
	var tripod := Vector3(0.0, 1.55, Clearing.FIRE.z + 0.9)
	for n: String in Labels.STATIONS:
		var m := l.skin_of(n)
		var by: Transform3D = m.material_override.get_shader_parameter("carved_by")
		var out := (by.basis.inverse() * Vector3(0, 0, 1)).normalized()
		out = (m.global_basis * out).normalized()
		var at: Vector3 = m.global_transform * (by.affine_inverse().origin)
		var cart := counter if out.dot((counter - at).normalized()) > out.dot((tripod - at).normalized()) else tripod
		var to := (cart - at).normalized()
		check("%s can be seen from the middle of the kitchen" % n, out.dot(to) > (0.05 if Labels.STATIONS[n].has("up") else 0.10), "%.2f" % out.dot(to))
		var up := (m.global_basis * (by.basis.inverse() * Vector3(0, -1, 0))).normalized()
		check("  and stands upright", up.y > 0.7 or up.dot((at - cart).normalized()) > 0.5 or Labels.STATIONS[n].has("up") and up.dot(m.global_basis.z.normalized()) > 0.9, up)


## a station that goes and comes again, as on a new cart
func _comes_back() -> void:
	k.drop_part("Shawarma")
	await wait(0.8)
	check("without the tower nothing is wrong", l.skin_of("shawarma") == null, l.skin_of("shawarma"))
	k.bring_part("Shawarma")
	await wait(1.2)
	check("and when it is there again it has its label", l.skin_of("shawarma") != null and _is(l.skin_of("shawarma").material_override, "shawarma"), l.skin_of("shawarma"))


## a thing in the hand, and a pot that is lifted with its ladle
func _comes_along() -> void:
	var it := k.thing(2)
	var m := it.skin.material_override
	k.grab(c.hands[0], it, Transform3D())
	await wait(0.3)
	check("a jug in the hand keeps its word", c.hands[0].held == it and it.skin.material_override == m, c.hands[0].held)
	k.release(c.hands[0])


static func _is(m: Material, n: String) -> bool:
	var s := m as ShaderMaterial
	var c := Labels.cell(n)
	return s != null and s.get_shader_parameter("carved") != null and (s.get_shader_parameter("carved_cell") as Vector4).is_equal_approx(Vector4(c[0], c[1], c[2], c[3]))
