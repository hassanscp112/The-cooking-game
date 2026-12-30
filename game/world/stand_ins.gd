class_name StandIns
extends Node3D
## Only in the grey version: the whole kitchen of core/places.gd in plain grey shapes, with grey figures for size and room. The real ones come from their own threads.
## Lighter grey: what one works at. Dark: iron and coals. Orange: fire. `names`: every station says what it is.

const CART := Vector3(3.44, 1.0, 0.74)                      # the thin cart, agreed with the cart thread on 2026-12-27
const COOKS := [[-1.15, -0.78, 0.0], [4.30, -6.05, PI / 2], [-3.95, -10.95, PI + 0.83]]      # x, z, turn: one serves, one at the mortar, one at the manqal; the player is the fourth
const GUESTS := [[0.55, 1.02, PI], [-0.75, 1.10, PI]]        # two at the counter
const OUT := [[-20.7, -2.9, -1.7], [-17.7, 1.0, -1.6], [23.0, -4.7, 1.0], [-9.2, -17.0, 0.6], [16.6, 27.4, 0.6]]      # one fishing from the jetty, one from the bank, one at the fallen trees, one in the hollow, one at the east gate
const NAMES := {end_right = "PANTRY", back_right = "RICE, DOLMA", stoves = "PAN, BURGERS", cutting = "KNIVES", block = "MEAT", back_left = "MORTAR", end_left = "DOUGH",
	tannour = "TANNOUR", oven = "OVEN", split_wood = "WOOD", tower = "SHAWARMA", manqal = "MANQAL", big_pot = "BIG POT", spit = "SPIT", animal_cart = "ANIMALS", trough = "WATER", gifts = "GIFTS", wagon_1 = "WAGON", wagon_2 = "WAGON", wagon_3 = "WAGON"}
static var first := "first" in OS.get_cmdline_user_args()      # the first evening: tripod, fire, logs and the travel cart, nothing bought yet
static var names := "names" in OS.get_cmdline_user_args()
var _night: Night
var _paints := {}


static func add(place: Node3D, night: Night) -> void:
	var s := StandIns.new()
	s._night = night
	place.add_child(s)
	if not first:
		s._the_cart()
		for t: String in Places.TABLES:
			s._table(t)
	for g: String in Places.GROUND:
		if not first or g in ["wagon_1", "horse"]:
			s._ground(g)
	s._fire(Clearing.FIRE)
	s._fire(_v(Clearing.camp().camp_fire))
	s._tripod(Clearing.FIRE)
	for c: Array in COOKS + GUESTS if not first else []:
		s._body(Vector3(c[0], Clearing.high(Vector2(c[0], c[1])), c[1]), c[2], 0.0, 0.33 if c in COOKS else 0.24)
	for c: Dictionary in Clearing.camp().seats:
		s._body(Vector3(c.at[0], 0.0, c.at[2]), c.face, c.high)
	var far: Array = Clearing.camp().road.filter(func(p: Array) -> bool: return p[0] > 8.0)
	far.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	s._body(Vector3(far[0][0], Clearing.high(Vector2(far[0][0], far[0][1])), far[0][1]), -2.0, 0.0)
	for o: Array in OUT:
		s._body(Vector3(o[0], Clearing.bed(Vector2(o[0], o[1])), o[1]), o[2], 0.0)


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _paint(how: float) -> ShaderMaterial:
	if not _paints.has(how):
		var m := ShaderMaterial.new()
		m.shader = preload("res://look/scan.gdshader")
		var i := Image.create(4, 4, false, Image.FORMAT_RGB8)
		i.fill(Color(how, how, how))
		for t in 3:
			m.set_shader_parameter("tile_" + "abc"[t], ImageTexture.create_from_image(i))
		_night.lit(m)
		_paints[how] = m
	return _paints[how]


func _node(at: Transform3D) -> Node3D:
	var n := Node3D.new()
	n.transform = at
	add_child(n)
	return n


func _name(to: Node3D, what: String, high: float) -> void:
	if not names or not NAMES.has(what):
		return
	var l := Label3D.new()
	l.text = NAMES[what]
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 64
	l.outline_size = 20
	l.pixel_size = 0.0036
	l.no_depth_test = true
	l.position.y = high
	to.add_child(l)


func _the_cart() -> void:
	var c := _node(Transform3D())
	_put(c, _box(Vector3(CART.x, 0.06, CART.z)), Vector3(0, CART.y - 0.03, 0), 0.55)
	_put(c, _box(Vector3(3.0, 0.50, 0.56)), Vector3(0, 0.67, 0), 0.40)
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.29, 0.29]:
			var w := _put(c, _cone(0.36, 0.36, 0.07), Vector3(x, 0.36, z), 0.30)
			w.rotation.x = PI / 2
	for x: float in [-1.52, 1.52]:
		for z: float in [-0.28, 0.28]:
			_put(c, _box(Vector3(0.12, 1.30, 0.12)), Vector3(x, 1.65, z), 0.40)
	for z: float in [-0.25, 0.25]:                              # the shafts
		_put(c, _box(Vector3(0.90, 0.07, 0.07)), Vector3(-1.90, 0.62, z), 0.35)
	var roof := PrismMesh.new()
	roof.size = Vector3(1.90, 0.62, 4.60)
	_put(c, roof, Vector3(0, 2.42, 0), 0.46).rotation.y = PI / 2
	# what stands on it: one pot, a board, bread, bowls, tea, a tray that was just set down
	_pot(c, Vector3(0.35, CART.y, -0.12), 0.20, 0.20)
	_put(c, _box(Vector3(0.46, 0.03, 0.28)), Vector3(-0.30, CART.y + 0.015, -0.20), 0.70)
	_put(c, _cone(0.20, 0.16, 0.13), Vector3(0.88, CART.y + 0.065, -0.12), 0.62)
	for i in 3:
		_put(c, _cone(0.085, 0.05, 0.16), Vector3(1.22 + 0.19 * (i % 2), CART.y + 0.08, -0.22 + 0.18 * i), 0.66)
	_tray(c, Vector3(-0.92, CART.y, -0.14))
	_put(c, _cone(0.10, 0.13, 0.22), Vector3(-1.46, CART.y + 0.11, 0.02), 0.30)
	for x: float in [-0.55, -0.25, 0.45]:                       # bowls that were served
		_put(c, _cone(0.085, 0.05, 0.06), Vector3(x, CART.y + 0.03, 0.26), 0.75)


func _pot(to: Node3D, at: Vector3, r: float, high: float) -> void:
	_put(to, _cone(r + 0.03, r + 0.03, 0.04), at + Vector3(0, 0.02, 0), 0.12)
	_put(to, _cone(r, r * 0.86, high), at + Vector3(0, 0.04 + high / 2, 0), 0.22)
	_put(to, _cone(r * 0.88, r * 0.88, 0.01), at + Vector3(0, 0.05 + high, 0), 0.62)


func _tray(to: Node3D, at: Vector3) -> void:
	_put(to, _box(Vector3(0.50, 0.03, 0.38)), at + Vector3(0, 0.015, 0), 0.74)
	for i in 4:
		_put(to, _cone(0.075, 0.045, 0.06), at + Vector3(-0.10 + 0.20 * (i % 2), 0.06, -0.085 + 0.17 * floorf(i / 2.0)), 0.60)


func _table(what: String) -> void:
	var l: Array = Places.TABLES[what]
	var half: Vector2 = l[2] if l.size() > 2 else Vector2(0.72, 0.36)
	var top := 0.75 if what == "tray_stand" else 0.80 if what == "block" else 0.88
	var n := _node(Transform3D(Basis(Vector3.UP, l[1]), Vector3(l[0].x, Clearing.high(l[0]), l[0].y)))
	_put(n, _box(Vector3(half.x * 2, 0.07, half.y * 2)), Vector3(0, top - 0.035, 0), 0.55)
	if what in ["back_left", "back_right", "block", "tray_stand"]:
		_put(n, _box(Vector3(half.x * 1.8, top - 0.07, half.y * 1.7)), Vector3(0, (top - 0.07) / 2, 0), 0.40)
	else:
		for x: float in [-1, 1]:
			for z: float in [-1, 1]:
				_put(n, _box(Vector3(0.09, top - 0.07, 0.09)), Vector3(x * (half.x - 0.10), (top - 0.07) / 2, z * (half.y - 0.08)), 0.35)
	match what:
		"end_right":                                         # steps with crates, a slanting roof
			for i in 2:
				_put(n, _box(Vector3(1.40, 0.16 + 0.16 * i, 0.26)), Vector3(0, top + 0.08 + 0.08 * i, -0.16 + 0.30 * i), 0.62)
			for x: float in [-0.66, 0.66]:
				_put(n, _box(Vector3(0.07, 1.10, 0.07)), Vector3(x, 1.45, 0.30), 0.35)
			_put(n, _box(Vector3(1.70, 0.07, 0.95)), Vector3(0, 2.02, 0.10), 0.46).rotation.x = -0.25
		"back_right":
			for i in 3:
				_put(n, _cone(0.13, 0.09, 0.12), Vector3(-0.40 + 0.36 * i, top + 0.06, 0.08), 0.66)
		"stoves":
			_put(n, _box(Vector3(0.58, 0.12, 0.44)), Vector3(0.52, top + 0.06, 0), 0.14)
			_put(n, _cone(0.19, 0.15, 0.10), Vector3(-0.08, top + 0.05, 0), 0.16)
			_put(n, _box(Vector3(0.05, 0.03, 0.30)), Vector3(-0.08, top + 0.09, -0.30), 0.30)
			_pot(n, Vector3(-0.60, top, 0.02), 0.20, 0.20)
		"cutting":
			for x: float in [-0.58, 0.0]:
				_put(n, _box(Vector3(0.52, 0.035, 0.31)), Vector3(x, top + 0.018, -0.16), 0.72)
			for i in 4:
				_put(n, _box(Vector3(0.035, 0.03, 0.30)), Vector3(-0.30 + 0.06 * (i - 1.5), top + 0.02, 0.20), 0.18)
			_tray(n, Vector3(0.60, top, -0.02))
		"back_left":
			_put(n, _cone(0.14, 0.09, 0.17), Vector3(0.02, top + 0.085, -0.13), 0.60)
			for i in 4:
				_put(n, _cone(0.08, 0.05, 0.07), Vector3(-0.50 + 0.32 * i, top + 0.035, 0.22), 0.66)
		"end_left":
			_put(n, _cone(0.14, 0.17, 0.09), Vector3(-0.15, top + 0.045, -0.06), 0.80)
			_put(n, _cone(0.16, 0.12, 0.14), Vector3(0.48, top + 0.07, 0.10), 0.66)
	_name(n, what, 2.45 if what == "end_right" else 1.55)


func _ground(what: String) -> void:
	var n := _node(Places.at(what))
	if first and what == "wagon_1":                          # on the first evening the travel cart stands right beside the fire
		n.transform = Transform3D(Basis(Vector3.UP, 1.25), Vector3(2.9, 0, -6.4))
	var g: Dictionary = Places.GROUND[what]
	var half: Vector2 = g.get("half", Vector2.ONE * float(g.get("round", 0.3)))
	var off: Vector2 = g.get("off", Vector2.ZERO)
	var mid := Vector3(off.x, 0, off.y)
	var high := 1.5
	match what:
		"stove", "tray_step":
			_put(n, _cone(half.x * 0.9, half.x, 0.80), mid + Vector3(0, 0.40, 0), 0.42)
		"tannour":
			_put(n, _cone(0.27, 0.38, 0.84), mid + Vector3(0, 0.42, 0), 0.52)
			_put(n, _cone(0.20, 0.20, 0.01), mid + Vector3(0, 0.845, 0), 0.05)
		"oven":
			_put(n, _box(Vector3(1.20, 0.10, 1.80)), mid + Vector3(0, 0.90, 0), 0.38)
			for x: float in [-0.62, 0.62]:
				_put(n, _cone(0.45, 0.45, 0.08), mid + Vector3(x, 0.45, 0.1), 0.30).rotation.z = PI / 2
			var dome := SphereMesh.new()
			dome.radius = 0.62
			dome.height = 1.24
			dome.radial_segments = 14
			dome.rings = 7
			_put(n, dome, mid + Vector3(0, 1.05, 0.0), 0.56)
			_put(n, _box(Vector3(0.44, 0.30, 0.10)), mid + Vector3(0, 1.13, 0.60), 0.05)
			high = 2.0
		"lamp":
			_put(n, _box(Vector3(0.08, 2.0, 0.08)), mid + Vector3(0, 1.0, 0), 0.35)
			_put(n, _box(Vector3(0.18, 0.24, 0.18)), mid + Vector3(0, 1.90, 0), 0.75)
		"manqal":
			_put(n, _box(Vector3(1.70, 0.16, 0.36)), mid + Vector3(0.10, 0.80, 0), 0.14)
			for x: float in [-0.8, 0.0, 0.8]:
				_put(n, _box(Vector3(0.06, 0.74, 0.30)), mid + Vector3(x, 0.37, 0), 0.28)
			for i in 9:
				_put(n, _box(Vector3(0.05, 0.05, 0.46)), mid + Vector3(-0.50 + 0.15 * i, 0.92, 0), 0.60)
		"big_pot":
			_put(n, _cone(0.60, 0.42, 0.55), mid + Vector3(0, 0.62, 0), 0.30)
			_put(n, _cone(0.55, 0.55, 0.01), mid + Vector3(0, 0.88, 0), 0.62)
			_put(n, _cone(0.50, 0.60, 0.36), mid + Vector3(0, 0.18, 0), 0.40)
		"spit":
			for x: float in [-1.05, 1.05]:
				_put(n, _box(Vector3(0.09, 1.15, 0.09)), mid + Vector3(x, 0.575, 0), 0.35)
			_put(n, _box(Vector3(2.30, 0.05, 0.05)), mid + Vector3(0, 1.05, 0), 0.25)
			var meat := _put(n, _cone(0.19, 0.19, 1.00), mid + Vector3(0, 1.05, 0), 0.55)
			meat.rotation.z = PI / 2
			_put(n, _box(Vector3(1.60, 0.16, 0.60)), mid + Vector3(0, 0.12, 0), 0.14)
		"animal_bench":
			_put(n, _box(Vector3(half.x * 2, 0.08, half.y * 2)), mid + Vector3(0, 0.70, 0), 0.50)
			_put(n, _box(Vector3(half.x * 1.7, 0.66, 0.10)), mid + Vector3(0, 0.33, 0), 0.35)
		"animal_cart":
			_put(n, _box(Vector3(half.x * 2, 0.34, half.y * 2)), mid + Vector3(0, 0.62, 0), 0.45)
			for z: float in [-0.6, 0.6]:
				_put(n, _cone(0.42, 0.42, 0.07), mid + Vector3(0, 0.42, z), 0.30).rotation.x = PI / 2
		"horse", "guest_horse":
			_put(n, _box(Vector3(0.50, 0.62, 1.40)), Vector3(0, 1.12, -0.10), 0.36)
			_put(n, _box(Vector3(0.26, 0.80, 0.34)), Vector3(0, 1.62, 0.62), 0.36).rotation.x = 0.5
			_put(n, _box(Vector3(0.22, 0.26, 0.56)), Vector3(0, 1.92, 0.98), 0.36).rotation.x = 0.35
			for x: float in [-0.16, 0.16]:
				for z: float in [-0.68, 0.46]:
					_put(n, _box(Vector3(0.13, 0.86, 0.13)), Vector3(x, 0.43, z), 0.30)
		"split_wood":
			for y in 3:
				for i in 5 - y:
					_put(n, _cone(0.08, 0.08, 0.50), mid + Vector3(0, 0.08 + 0.14 * y, (i - (4 - y) * 0.5) * 0.17), 0.45).rotation.z = PI / 2
		"chopping":
			_put(n, _cone(0.33, 0.36, 0.50), mid + Vector3(0, 0.25, 0), 0.50)
		"gifts":
			_put(n, _box(Vector3(0.80, 0.60, 0.60)), mid + Vector3(-0.60, 0.30, 0), 0.50)
			_put(n, _box(Vector3(0.70, 0.80, 0.70)), mid + Vector3(0.55, 0.40, 0), 0.45)
		"tower":
			_put(n, _box(Vector3(half.x * 2, 0.90, half.y * 2)), mid + Vector3(0, 0.45, 0), 0.40)
			_put(n, _cone(0.20, 0.11, 0.62), mid + Vector3(0, 1.24, 0), 0.60)
			_put(n, _box(Vector3(half.x * 2, 0.75, 0.10)), mid + Vector3(0, 1.28, half.y), 0.25)
			high = 1.95
		"trough":
			_put(n, _box(Vector3(half.x * 2, 0.62, half.y * 2)), mid + Vector3(0, 0.31, 0), 0.42)
			_put(n, _box(Vector3(half.x * 2 - 0.14, 0.01, half.y * 2 - 0.14)), mid + Vector3(0, 0.625, 0), 0.72)
			high = 1.1
		"wagon_1", "wagon_2", "wagon_3":                     # an open travel cart, a covered one, one to sleep in
			var kind := int(what[-1])
			_put(n, _box(Vector3(3.6, 0.10, 1.40)), Vector3(0, 0.85, 0), 0.42)
			for z: float in [-0.68, 0.68]:
				_put(n, _box(Vector3(3.6, 0.50 if kind < 3 else 1.40, 0.06)), Vector3(0, 1.12 if kind < 3 else 1.60, z), 0.40)
				for x: float in [-1.1, 1.1]:
					_put(n, _cone(0.52, 0.52, 0.08), Vector3(x, 0.52, z * 1.22), 0.30).rotation.x = PI / 2
			if kind > 1:
				var roof := _put(n, _cone(0.74, 0.74, 3.5), Vector3(0, 1.40 if kind == 2 else 2.25, 0), 0.52)
				roof.rotation.z = PI / 2
				roof.scale = Vector3(1.0 if kind == 2 else 0.5, 1, 1)
			if first:                                        # its back board is folded down: the first table
				_put(n, _box(Vector3(0.62, 0.05, 1.36)), Vector3(-2.10, 0.88, 0), 0.62)
				_put(n, _box(Vector3(0.30, 0.035, 0.46)), Vector3(-2.15, 0.92, -0.25), 0.74)
				for q in 3:
					_put(n, _box(Vector3(0.62, 0.42, 0.52)), Vector3(-0.8 + 0.8 * q, 1.12, 0.1), 0.52)
			high = 2.6 if kind > 1 else 1.9
		"low_table":
			_put(n, _box(Vector3(half.x * 2, 0.42, half.y * 2)), mid + Vector3(0, 0.21, 0), 0.48)
	_name(n, what, high)


func _fire(at: Vector3) -> void:
	for i in 9:
		var a := i * TAU / 9.0
		_put(self, _box(Vector3(0.24, 0.20, 0.30)), at + Vector3(sin(a), 0, cos(a)) * 0.60 + Vector3(0, 0.08, 0), 0.40).rotation.y = a + PI / 2
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("d8701c")
	for i in 3:
		_put(self, _cone(0.0, 0.15 - 0.03 * i, 0.34 + 0.10 * i), at + Vector3(0.13 * cos(i * 2.1), 0.20, 0.13 * sin(i * 2.1)), 0.5).material_override = glow


## seat 0: standing, 1.75 m with the hood
func _body(at: Vector3, turn: float, seat: float, how := 0.24) -> void:
	var b := _node(Transform3D(Basis(Vector3.UP, turn), at))
	var hip := seat if seat > 0.0 else 0.92
	_put(b, _cone(0.15, 0.25, 0.56), Vector3(0, hip + 0.28, 0), how)
	_put(b, _cone(0.03, 0.17, 0.32), Vector3(0, hip + 0.68, 0.01), how)
	if seat > 0.0:
		for x: float in [-0.11, 0.11]:
			_put(b, _box(Vector3(0.15, 0.15, 0.46)), Vector3(x, seat + 0.05, 0.22), how)
			_put(b, _box(Vector3(0.12, seat, 0.14)), Vector3(x, seat / 2, 0.42), how)
	else:
		_put(b, _cone(0.24, 0.30, 0.92), Vector3(0, 0.46, 0), how)


## the open side, 140 degrees wide, looks to the cart: whoever comes from there stands right at the pot
func _tripod(at: Vector3) -> void:
	var top := at + Vector3(0, 2.0, 0)
	for degrees: float in [70.0, -70.0, 180.0]:
		var a := deg_to_rad(degrees)
		var foot := at + Vector3(sin(a), 0, cos(a)) * 1.05
		_pole(foot, foot + (top - foot) * 1.12, 0.045)
	_pole(at + Vector3(0, 0.98, 0), top, 0.014)
	_put(self, _cone(0.27, 0.30, 0.21), at + Vector3(0, 0.855, 0), 0.16)
	_put(self, _cone(0.30, 0.14, 0.19), at + Vector3(0, 0.655, 0), 0.16)
	_put(self, _cone(0.25, 0.25, 0.01), at + Vector3(0, 0.93, 0), 0.62)


func _pole(a: Vector3, b: Vector3, r: float) -> void:
	var m := _put(self, _cone(r, r, a.distance_to(b)), (a + b) / 2, 0.35)
	var y := (b - a).normalized()
	var x := y.cross(Vector3(0.3, 0.1, 1)).normalized()
	m.basis = Basis(x, y, x.cross(y))


func _put(to: Node3D, mesh: Mesh, at: Vector3, how: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = _paint(how)
	m.position = at
	m.layers = 2
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(m)
	return m


static func _cone(top: float, foot: float, high: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = foot
	c.height = high
	c.radial_segments = 11
	c.rings = 1
	return c


static func _box(size: Vector3) -> BoxMesh:
	var c := BoxMesh.new()
	c.size = size
	return c
