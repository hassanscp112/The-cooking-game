class_name ThinCart
## The thin cart (Hassan, 2026-12-27: "make the cart thinner so it becomes reachable from anywhere"; 2026-12-29: "the cart is way too small",
## so it grew in everything but the depth an arm reaches). The wide one stays in cart.glb.
## All its sizes come from assets/cart/thin.json, which tools/art/prepare_thin_cart.py writes together with the model:
##   half (x, z) and top of the counter, posts (x, z), post (how thick, with post_shaft between its collars and post_cut at its corners), beam (height of their tops), flames of the four lanterns, slots, pivots of the moving pieces, solid,
##   and for the road axles (x, height), hook, eyes, sink (how far posts and roof slide down). `grey` stands there while it has no paint yet.
## No table is written here by hand, so another width needs no change in the game.

const MODEL := "res://assets/cart/thin.glb"
const PIECES := "res://assets/cart/thin_parts.glb"
const PAINT := "res://assets/cart/thin.png"

static var _info := {}


static func info() -> Dictionary:
	if _info.is_empty():
		_info = load("res://assets/cart/thin.json").data
	return _info


## the middle of one of its four posts at the height of the counter: `s` -1 at the shafts or 1, `z` -1 at the cook's side or 1
static func post(s: float, z: float) -> Vector3:
	return Vector3(absf(info().posts[0][0]) * s, info().top, absf(info().posts[0][1]) * z)


## half of how thick they are
static func post_half() -> float:
	return info().get("post_w", 0.118) * 0.5


## where the fire of its lanterns is
static func flames() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for f: Array in info().flames:
		out.append(_v(f))
	return out


## what one sees in the camp: the cart, its lanterns and their glow, three draws. `grey`: without its paint
static func look(grey := false) -> Array[MeshInstance3D]:
	var wood: Material = _wood(grey)
	var out: Array[MeshInstance3D] = []
	for part: Array in [["Cart", wood], ["Lanterns", Paint.mat(Cards.KIT_PAINT)], ["Lantern_Glow", Paint.mat(Cards.KIT_PAINT, 1.6, Color(1.0, 0.70, 0.34))]]:
		var m := Paint.part(MODEL, part[0])
		m.material_override = part[1]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.append(m)
	return out


## the same cart in the pieces that move on the road, each at the point it turns or slides from: Cart_Roof, Cart_Posts, Cart_Flags, Cart_Shafts, Wheel_...
static func pieces(grey := false) -> Dictionary:
	var out := {}
	for n: String in info().pivots:
		var m := Paint.part(PIECES, n)
		m.material_override = _wood(grey)
		m.position = _v(info().pivots[n])
		out[n] = m
	return out


## its solid shapes, within about a centimetre of what one sees. `counter` gets the few that food lies on and hands touch, `rest` body, wheels, shafts and roof
static func solid(counter: StaticBody3D, rest: StaticBody3D) -> void:
	var s: Dictionary = info().solid
	for pair: Array in [[s.counter, counter], [s.rest, rest]]:
		for b: Array in pair[0].boxes:
			var shape := BoxShape3D.new()
			shape.size = _v(b[1])
			shape.margin = 0.004
			_put(shape, Transform3D(Basis(), _v(b[0])), pair[1])
		for h: Array in pair[0].hulls:
			var shape := ConvexPolygonShape3D.new()
			var p := PackedVector3Array()
			for q: Array in h:
				p.append(_v(q))
			shape.points = p
			shape.margin = 0.002
			_put(shape, Transform3D(), pair[1])
		for r: Array in pair[0].rods:
			var a := _v(r[0])
			var b := _v(r[1])
			var shape := CylinderShape3D.new()
			shape.radius = r[2]
			shape.height = a.distance_to(b)
			_put(shape, Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5), pair[1])
	var roof := ConcavePolygonShape3D.new()
	var f := PackedVector3Array()
	for t: Array in s.roof:
		for q: Array in t:
			f.append(_v(q))
	roof.backface_collision = true
	roof.set_faces(f)
	_put(roof, Transform3D(), rest)


static func _put(s: Shape3D, at: Transform3D, to: StaticBody3D) -> void:
	var c := CollisionShape3D.new()
	c.shape = s
	c.transform = at
	to.add_child(c)


static func _wood(grey: bool) -> Material:
	return _plain() if grey or info().get("grey", false) else Paint.mat(PAINT)


static func _plain() -> Material:
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/world.gdshader")
	var i := Image.create(4, 4, false, Image.FORMAT_RGB8)
	i.fill(Color(0.42, 0.40, 0.37))
	m.set_shader_parameter("paint", ImageTexture.create_from_image(i))
	m.set_shader_parameter("tint", Color.WHITE)
	return m


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
