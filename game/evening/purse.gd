class_name Purse
extends Node3D
## The coins: heaps on the counter, coins on their way, and the clay jar they all go into. The jar only knows how many; one picture
## of a coin, drawn many times.

const MODEL := "res://evening/art/evening.glb"
const COIN := "res://evening/art/coin.png"
const HIGH := 0.0050                                         # one coin, metres
const NEAR := 0.10                                           # so near to a heap you mean the heap
const ALONG := 0.62                                          # one swipe takes the heaps this near to it along
const MOUTH := 0.215
const MOST := 160                                            # coins to be seen at once
const TAG := Vector2i(48, 34)

var kitchen: Kitchen
var at := Vector3.ZERO                                       # where the jar stands
var heaps := {}                                              # number -> [place, coins]
var shown := 0                                               # what the tag says
var _coins := MultiMeshInstance3D.new()
var _way := []                                               # coins on their way: {from, to, t, wait, long, spin, high, then}
var _body := StaticBody3D.new()
var _img: Image
var _tex: ImageTexture
var _dirty := true
var _nod := 0.0
var _jar: Node3D


func _ready() -> void:
	_jar = Node3D.new()
	add_child(_jar)
	_jar.position = at
	_jar.rotation.y = 0.30                                   # its tag towards the middle, where the cooks are
	for p: Array in [["Jar", "res://evening/art/jar.png", Color.WHITE], ["Rope", "res://assets/scans/wood.png", Color(1.25, 1.10, 0.80)]]:
		var m := Paint.part(MODEL, p[0])
		m.material_override = Paint.mat(p[1], 0.0, p[2])
		_jar.add_child(m)
	var tag := Paint.part(MODEL, "Tag")
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://look/world.gdshader")
	_img = Image.create(TAG.x, TAG.y, false, Image.FORMAT_RGB8)
	_draw_tag()
	_tex = ImageTexture.create_from_image(_img)
	mat.set_shader_parameter("paint", _tex)
	tag.material_override = mat
	_jar.add_child(tag)
	_body.collision_layer = 1
	_body.collision_mask = 0
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = 0.086
	s.height = 0.21
	c.shape = s
	c.position.y = 0.105
	_body.add_child(c)
	_jar.add_child(_body)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Paint.part(MODEL, "Coin").mesh
	mm.instance_count = MOST
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-6, 0, -3), Vector3(12, 3, 9))
	_coins.multimesh = mm
	_coins.material_override = Paint.mat(COIN)
	_coins.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_coins)


## where coin `i` of a heap lies: little stacks that somebody counted out in a hurry
static func place(heap: int, i: int, of: int) -> Transform3D:
	var stack := i / 4 if of > 5 else i / 3
	var up := i % 4 if of > 5 else i % 3
	var wild := fposmod(sin(heap * 12.9898 + stack * 78.233) * 43758.5453, 1.0)
	var little := fposmod(sin(heap * 3.7 + i * 17.17) * 9731.13, 1.0)
	var a := stack * 2.4 + wild * 1.3
	var r := 0.0 if stack == 0 else 0.041 + 0.012 * (stack / 4)
	var o := Vector3(cos(a) * r + (little - 0.5) * 0.005, up * HIGH + 0.0005, sin(a) * r + (wild - 0.5) * 0.004 * up)
	return Transform3D(Basis(Vector3.UP, little * TAU), o)


func lay(id: int, where: Vector3, n: int) -> void:
	if n <= 0 or heaps.has(id):
		return
	heaps[id] = [where, n]
	_dirty = true
	Sfx.play("coins", where, 0.55)


## the heap at this point of the counter, or -1
func near(p: Vector3) -> int:
	var best := -1
	var least := NEAR
	for id: int in heaps:
		var d: Vector3 = heaps[id][0] - p
		if absf(d.y) < 0.09 and Vector2(d.x, d.z).length() < least:
			least = Vector2(d.x, d.z).length()
			best = id
	return best


## what one swipe takes: this heap and those on the way to the jar
func along(id: int) -> PackedInt32Array:
	var out := PackedInt32Array([id])
	var from: Vector3 = heaps[id][0]
	for o: int in heaps:
		if o != id:
			var p: Vector3 = heaps[o][0]
			if p.distance_to(from) < ALONG or p.distance_to(Geometry3D.get_closest_point_to_segment(p, from, at)) < 0.22:
				out.append(o)
	return out


## Off into the jar with them. `to`: how many it holds afterwards
func sweep(ids: PackedInt32Array, to: int) -> void:
	var k := 0
	for id in ids:
		if not heaps.has(id):
			continue
		var h: Array = heaps[id]
		for i in int(h[1]):
			var t := place(id, i, h[1])
			t.origin += h[0]
			k += 1
			_way.append({from = t, to = at + Vector3(0, MOUTH, 0), t = 0.0, wait = 0.035 * k + randf() * 0.03, long = 0.40 + 0.10 * t.origin.distance_to(at), high = 0.13, spin = randf_range(8.0, 15.0), then = 1})
		heaps.erase(id)
	if k == 0:
		tell(to)
	_goal = to
	_dirty = true


## and out of it again, one after the other, to somewhere else: into the bowl of a thing one pays for
func pay(n: int, to: Vector3, left: int) -> void:
	for i in mini(n, 40):
		_way.append({from = Transform3D(Basis(), at + Vector3(0, MOUTH, 0)), to = to, t = 0.0, wait = 0.05 * i, long = 0.55 + 0.06 * to.distance_to(at), high = 0.35, spin = randf_range(8.0, 15.0), then = -1})
	_goal = left
	_dirty = true
	if n <= 0:
		tell(left)


var _goal := 0


func tell(n: int) -> void:
	_goal = n
	if n != shown:
		shown = n
		if _img:
			_draw_tag()
			_tex.update(_img)
		_dirty = true


func clear() -> void:
	heaps.clear()
	_way.clear()
	_dirty = true


func _process(dt: float) -> void:
	_nod = maxf(0.0, _nod - dt * 5.0)
	_jar.rotation.x = 0.03 * sin(_nod * 9.0) * _nod
	if _way.is_empty() and not _dirty:
		return
	_dirty = false
	var mm := _coins.multimesh
	var k := 0
	for id: int in heaps:
		for i in int(heaps[id][1]):
			if k < MOST:
				var t := place(id, i, heaps[id][1])
				t.origin += heaps[id][0]
				mm.set_instance_transform(k, t)
				k += 1
	var full := mini(shown, 9)                               # what you see of them when you look into the jar
	var level := at.y + 0.05 + 0.10 * minf(1.0, shown / 260.0)
	for i in full:
		if k < MOST:
			var a := i * 2.4
			var r := 0.013 * sqrt(float(i)) * 1.15
			mm.set_instance_transform(k, Transform3D(Basis(Vector3(cos(a), 0, sin(a)), 0.25) * Basis(Vector3.UP, a), Vector3(at.x + cos(a) * r, level + 0.004 * (i % 3), at.z + sin(a) * r)))
			k += 1
	var left := []
	for w: Dictionary in _way:
		w.wait -= dt
		var t: Transform3D = w.from
		if w.wait <= 0.0:
			w.t += dt / w.long
			if w.t >= 1.0:
				_lands(w)
				continue
			var e: float = w.t
			var p: Vector3 = (w.from.origin as Vector3).lerp(w.to, e)
			p.y += 4.0 * w.high * e * (1.0 - e)
			t = Transform3D(Basis(Vector3(0.3, 0.2, 1).normalized(), e * w.spin) * (w.from.basis as Basis), p)
		elif w.then < 0:                                     # still in the jar
			left.append(w)
			continue
		left.append(w)
		if k < MOST:
			mm.set_instance_transform(k, t)
			k += 1
	_way = left
	mm.visible_instance_count = k
	if _way.is_empty() and shown != _goal:
		tell(_goal)


func _lands(w: Dictionary) -> void:
	Sfx.play("coin", w.to, 0.5)
	if w.then > 0:
		_nod = 1.0
		if shown < _goal:
			tell_one(1)
	elif shown > _goal:
		tell_one(-1)


## the tag counts along, coin by coin
func tell_one(by: int) -> void:
	shown += by
	_draw_tag()
	_tex.update(_img)
	_dirty = true


## burnt into a bit of light wood
func _draw_tag() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for y in TAG.y:
		for x in TAG.x:
			var grain := 1.0 + 0.10 * sin(y * 1.1 + 1.4 * sin(x * 0.11)) + r.randf_range(-0.03, 0.03)
			var edge := minf(minf(x, TAG.x - 1 - x), minf(y, TAG.y - 1 - y))
			_img.set_pixel(x, y, Color(0.62, 0.45, 0.27) * grain * (0.62 if edge < 1.0 else 0.86 if edge < 2.0 else 1.0))
	var n := str(mini(shown, 9999))
	var big := 3 if n.length() < 4 else 2
	var wide := n.length() * 4 * big - big
	for i in n.length():
		var rows: PackedStringArray = Slate.DIGITS[int(n[i])].split(",")
		for y in rows.size():
			for x in rows[y].length():
				if rows[y][x] == "#":
					for q in big * big:
						_img.set_pixel((TAG.x - wide) / 2 + (i * 4 + x) * big + q % big, (TAG.y - 5 * big) / 2 + y * big + q / big, Color(0.13, 0.07, 0.05))
