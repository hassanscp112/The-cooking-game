class_name HungBook
extends Node3D
## The notebook on its cord, on the column at the cooks' right. Press on it and it comes into your hands.
## When a traveler loved a dish nobody made before, the new page flies over from them with the drawing on it, and the book
## swings now and then, until you have looked.

const AT := Vector3(-1.462, 1.77, -0.622)       # the peg, on the inner side of the column
const FACES := PI / 2 + 0.42                    # to the cooks behind the counter
const SIZE := Vector3(0.166, 0.236, 0.034)
const DROP := 0.095                             # from the peg to the top of the book
const PICTURE := "res://notebook/hung.png"
const FLY := 1.9                                # seconds a page is on its way
const AGAIN := 4.5                              # and between two swings of a book that wants to be read

## places on hung.png, in dots
const FRONT := Rect2(0, 0, 56, 80)
const LEATHER := Rect2(56, 0, 36, 64)
const EDGES := Rect2(92, 0, 32, 32)
const WOOD := Rect2(92, 32, 32, 32)
const CORD := Rect2(92, 64, 32, 16)
const WOOL := Rect2(56, 64, 36, 16)


## what the hand finds, see `pressed` in input/flat_hands.gd
class Touch extends StaticBody3D:
	var book: HungBook
	var word := "read"
	func pressed() -> void:
		Hud.me.show_book()
	func aimed(on: bool) -> void:
		book.skin.material_overlay = Paint.aimed(book.skin) if on else null
		var from := Notebook.source(book.kitchen)
		if on and from and from.pages:                       # so that it is there when it opens
			Sketch.ahead(from.pages[Notebook.start(from.pages)].dish)


var kitchen: Kitchen
var skin := MeshInstance3D.new()
var _hangs := Node3D.new()
var _swing := 0.0
var _speed := 0.0
var _twist := 0.0
var _twist_v := 0.0
var _call := 0.0
var _keys := {}                  # the dishes that were in it a moment ago
var _here := 0.0                 # seconds since somebody cooks here
var _wait: Array[Dictionary] = []    # pages somebody is still drawing
var _sheets: Array[Dictionary] = []


func _ready() -> void:
	transform = Transform3D(Basis(Vector3.UP, FACES), AT)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var peg := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0, 0.004, -0.004), Vector3(0.008, 0.008, 0.044), WOOD, Basis(Vector3.RIGHT, 0.16))
	_box(st, Vector3(0, 0.008, 0.036), Vector3(0.012, 0.012, 0.007), WOOD, Basis(Vector3.RIGHT, 0.16))
	peg.mesh = st.commit()
	peg.material_override = Paint.mat(PICTURE, 0.0, Color(0.66, 0.70, 0.64))
	add_child(peg)
	add_child(_hangs)
	_hangs.position.z = 0.022
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := SIZE * 0.5
	var m := Vector3(0, -DROP - h.y, 0)
	for s: float in [-1.0, 1.0]:                             # the cord goes round the back and through both ends of it
		var a := Vector3(0, 0.012, 0)
		var b := Vector3(s * (h.x - 0.012), -DROP + 0.004, 0)
		_box(st, (a + b) * 0.5, Vector3(0.0032, a.distance_to(b) * 0.5, 0.0032), CORD, Basis(Vector3.BACK, atan2(-(a - b).x, (a - b).y)))
		_box(st, m + Vector3(0, 0, s * (h.z - 0.003)), Vector3(h.x, h.y, 0.003), FRONT if s > 0.0 else LEATHER)
	_box(st, m + Vector3(-h.x + 0.002, 0, 0), Vector3(0.004, h.y, h.z), LEATHER)      # its back
	_box(st, m + Vector3(0.001, 0, 0), Vector3(h.x - 0.006, h.y - 0.006, h.z - 0.006), EDGES)
	_box(st, m + Vector3(0.024, -h.y - 0.018, 0), Vector3(0.007, 0.024, 0.0012), WOOL, Basis(Vector3.BACK, 0.10))
	skin.mesh = st.commit()
	skin.material_override = Paint.mat(PICTURE, 0.0, Color(0.66, 0.70, 0.64))
	_hangs.add_child(skin)
	var body := Touch.new()
	body.book = self
	body.collision_layer = 1
	body.collision_mask = 0
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = SIZE + Vector3(0.05, 0.07, 0.03)
	c.shape = box
	c.position = Vector3(0, -DROP - h.y + 0.02, 0.022)
	body.add_child(c)
	add_child(body)
	_listen.call_deferred()


static func _box(st: SurfaceTool, at: Vector3, half: Vector3, where: Rect2, turn := Basis()) -> void:
	for axis in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = s
			var up := 1 if axis != 1 else 2
			var side := 3 - axis - up
			var p := []
			var uv := []
			for q: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				var c := n * half
				c[side] = q.x * half[side]
				c[up] = q.y * half[up]
				p.append(at + turn * c)
				var k := Vector2(q.x * 0.5 + 0.5, 0.5 - q.y * 0.5)
				uv.append((where.position + where.size * (k * 0.96 + Vector2(0.02, 0.02))) / Vector2(128, 96))
			Notebook._quad(st, p, uv, turn * n)


func _listen() -> void:
	var from := Notebook.source(kitchen)
	if from:
		_remember(from)
		from.pages_changed.connect(_changed.bind(from))


func _remember(from: Object) -> void:
	_keys.clear()
	for p: Dictionary in from.pages:
		_keys[p.key] = true


## one more page: something new. Many at once: that is a book somebody has had before
func _changed(from: Object) -> void:
	var more: Array = from.pages.filter(func(p: Dictionary) -> bool: return not _keys.has(p.key))
	_remember(from)
	for k: String in Notebook.fresh.keys():
		if not _keys.has(k):
			Notebook.fresh.erase(k)
	if more.size() != 1 or _here < 1.0:
		return
	Notebook.fresh[more[0].key] = true
	Sketch.ahead(more[0].dish)
	_wait.append(more[0])


# ------------------------------------------------------------ a new page

func _send(p: Dictionary) -> void:
	var from := Clearing.FIRE + Vector3(0, 1.1, 0)
	var g := kitchen.get_node_or_null("Guests") as Guests
	if g:
		var best := INF
		for t: Traveler in g.who.values():
			var far := t.global_position.distance_to(AT)
			if t.kind == p.by and far < best:
				best = far
				from = t.global_position + Vector3(0, 1.05 if t.sitting > 0.5 else 1.5, 0)
	var img := Image.create(Sketch.W, Sketch.W + 20, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.80, 0.69, 0.49))
	var dish := Sketch.of(p.dish).get_image()
	img.blend_rect(dish, Rect2i(Vector2i.ZERO, dish.get_size()), Vector2i(0, 18))
	img.convert(Image.FORMAT_RGB8)
	img.generate_mipmaps()
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/world.gdshader")
	m.set_shader_parameter("paint", ImageTexture.create_from_image(img))
	m.set_shader_parameter("glow", 0.12)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:                                              # a sheet that isn't quite flat
		var x0 := lerpf(-0.07, 0.07, i / 4.0)
		var x1 := lerpf(-0.07, 0.07, (i + 1) / 4.0)
		var z0 := 0.016 * cos(x0 * 30.0)
		var z1 := 0.016 * cos(x1 * 30.0)
		for s: float in [1.0, -1.0]:
			Notebook._quad(st, [Vector3(x0, 0.09, z0), Vector3(x1, 0.09, z1), Vector3(x1, -0.09, z1), Vector3(x0, -0.09, z0)], [Vector2(i / 4.0, 0), Vector2((i + 1) / 4.0, 0), Vector2((i + 1) / 4.0, 1), Vector2(i / 4.0, 1)], Vector3(z0 - z1, 0, 0.035).normalized() * s)
	var sheet := MeshInstance3D.new()
	sheet.mesh = st.commit()
	sheet.material_override = m
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	kitchen.add_child(sheet)
	sheet.global_position = from
	_sheets.append({node = sheet, from = from, t = 0.0})
	Sfx.play("page", from, 0.8)


## the wind carries it, over the counter and past your eyes
func _fly(s: Dictionary, dt: float) -> void:
	s.t = minf(1.0, s.t + dt / FLY)
	var k: float = s.t
	var e := smoothstep(0.0, 1.0, k)
	var to := AT + global_basis * Vector3(0, -DROP - SIZE.y * 0.5, 0.05)
	var c := kitchen.my_cook()
	var past := (Vector3(s.from) + to) * 0.5 + Vector3(0, 0.55, 0)
	if c:
		past = past.lerp(c.head + (Vector3(s.from) - c.head).limit_length(1.0) + Vector3(0, 0.12, 0), 0.45)
	var a: Vector3 = Vector3(s.from).lerp(past, e)
	var b := past.lerp(to, e)
	var flutter := (1.0 - e) * minf(k * 6.0, 1.0)
	var p := a.lerp(b, e) + Vector3(0.10 * sin(k * 19.0), 0.07 * sin(k * 13.0 + 1.0), 0.0) * flutter
	var face := Basis(Vector3.UP, FACES)
	if c:
		face = Basis.looking_at(p - c.head, Vector3.UP) * Basis(Vector3.UP, PI) if p.distance_to(c.head) > 0.05 else face
	face = Basis(face.get_rotation_quaternion().slerp(Quaternion(Vector3.UP, FACES), e * e))
	face *= Basis(Vector3.RIGHT, 0.55 * sin(k * 15.0) * flutter) * Basis(Vector3.BACK, 0.45 * sin(k * 11.0 + 0.6) * flutter) * Basis(Vector3.UP, 0.7 * sin(k * 9.0) * flutter)
	(s.node as Node3D).global_transform = Transform3D(face * Basis.from_scale(Vector3.ONE * lerpf(1.25, 1.0, e)), p)
	if k >= 1.0:
		s.node.queue_free()
		Sfx.play("page", to, 1.0, 0.9)
		_speed += 2.6
		_twist_v += 3.0
		_call = 0.0


func swinging() -> bool:
	return absf(_swing) > 0.02 or absf(_speed) > 0.05


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	_here = _here + dt if kitchen.my_cook() else 0.0
	if _wait and Sketch.ahead(_wait[0].dish):
		_send(_wait.pop_front())
	for s in _sheets:
		_fly(s, dt)
	_sheets = _sheets.filter(func(s: Dictionary) -> bool: return s.t < 1.0)
	_hangs.visible = not (Board.me and is_instance_valid(Board.me) and Board.me.book)      # it is in your hands
	if Notebook.fresh and _sheets.is_empty() and _hangs.visible:
		_call += dt
		if _call > AGAIN:
			_call = 0.0
			_speed += 1.7
			_twist_v += 2.4
			Sfx.play("page", global_position, 0.35, 1.15)
	_speed += (-_swing * 46.0 - _speed * 1.5) * dt
	_swing += _speed * dt
	_twist_v += (-_twist * 30.0 - _twist_v * 1.7) * dt
	_twist += _twist_v * dt
	_hangs.basis = Basis(Vector3.BACK, _swing) * Basis(Vector3.UP, _twist * 0.5)
