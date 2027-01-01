class_name Purse
extends Node3D
## The coins: heaps on the counter, coins on their way, and the clay jar they all go into. The jar is a thing like any other: a cook can
## carry it down to the road and tip coins into the bowl of what a traveler brought. It only knows how many; one picture of a coin, drawn many times.

const MODEL := "res://evening/art/evening.glb"
const COIN := "res://evening/art/coin.png"
const HIGH := 0.0050                                         # one coin, metres
const BIG := 1.25                                            # on the counter they are a bit bigger than in the jar: one sees from the pot who has paid
const APART := 0.050                                         # from one little stack to the next
const DROP := 0.12                                           # so high above its place a traveler lets go of them, over its slip
const NEAR := 0.10                                           # so near to a heap you mean the heap
const ALONG := 0.62                                          # one swipe takes the heaps this near to it along
const MOUTH := 0.215
const MOST := 160                                            # coins to be seen at once
const TAG := Vector2i(48, 34)
const FAR := 3.2                                             # from the heap to the jar: farther than that nobody sweeps
const COUNTER := 1.0                                         # coins lie on the counter so far to the left and to the right
const ALONE := 4.0                                           # so many seconds it stands where no coin gets to it, then it is back on the counter

var kitchen: Kitchen
var jar: Item
var bowls := []                                              # [place, coins] of bowls with coins in them, see gifts.gd
var at: Vector3:                                             # where the jar stands
	get:
		return jar.drawn().origin if is_instance_valid(jar) and jar.is_inside_tree() else _last_at
var heaps := {}                                              # number -> [place, coins]
var shown := 0                                               # what the tag says
var _coins := MultiMeshInstance3D.new()
var _falls := {}                                             # heaps that are just dropping out of a hand -> for how long
var _way := []                                               # coins on their way: {from, to, t, wait, long, spin, high, then}
var _tag: Node3D                                             # hangs on its cord, and slides round to whoever carries the jar
var _img: Image
var _tex: ImageTexture
var _dirty := true
var _nod := 0.0
var _was := Transform3D()
var _last_at := Vector3.ZERO


func _ready() -> void:
	var cord := Paint.part(MODEL, "Rope")
	cord.material_override = Paint.mat("res://assets/scans/wood.png", 0.0, Color(1.25, 1.10, 0.80))
	cord.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jar.skin.add_child(cord)
	var tag := Paint.part(MODEL, "Tag")
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://look/world.gdshader")
	_img = Image.create(TAG.x, TAG.y, false, Image.FORMAT_RGB8)
	_draw_tag()
	_tex = ImageTexture.create_from_image(_img)
	mat.set_shader_parameter("paint", _tex)
	tag.material_override = mat
	tag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jar.skin.add_child(tag)
	_tag = tag
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Paint.mesh(MODEL, "Coin")
	mm.instance_count = MOST
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-9, 0, -4), Vector3(18, 3, 16))
	_coins.multimesh = mm
	_coins.material_override = Paint.mat(COIN, 0.0, Color(1.45, 1.25, 0.95))      # brighter than the wood they lie on
	_coins.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_coins)


## Where coin `i` of a heap lies: counted out into one to three little stacks side by side, as wide as the slip behind them, none quite straight
static func place(heap: int, i: int, of: int) -> Transform3D:
	var stacks := clampi(ceili(of / 4.0), 1, 3)
	var stack := i % stacks
	var up := i / stacks
	var wild := fposmod(sin(heap * 12.9898 + stack * 78.233) * 43758.5453, 1.0)
	var little := fposmod(sin(heap * 3.7 + i * 17.17) * 9731.13, 1.0)
	var o := Vector3((stack - (stacks - 1) * 0.5) * APART + (little - 0.5) * 0.005, up * HIGH * BIG + 0.0005, (wild - 0.5) * 0.008 + (fposmod(little * 7.0, 1.0) - 0.5) * 0.005)
	return Transform3D(Basis(Vector3.UP, little * TAU).scaled(Vector3.ONE * BIG), o)


func lay(id: int, where: Vector3, n: int) -> void:
	if n <= 0 or heaps.has(id):
		return
	heaps[id] = [where, n]
	_falls[id] = 0.0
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


## where its mouth is
func mouth() -> Vector3:
	return jar.drawn() * Vector3(0, MOUTH, 0) if is_instance_valid(jar) and jar.is_inside_tree() else _last_at + Vector3(0, MOUTH, 0)


## the jar isn't somewhere down the road just now
func by(p: Vector3) -> bool:
	return Vector2(p.x - at.x, p.z - at.z).length() < FAR


## Down at the road no coin gets to it. Other things stay where a cook puts them down, but this one comes back, or nobody could take the coins
func _back(dt: float) -> void:
	var lost := jar.mine() and jar.holders.is_empty() and jar.carrier == null and jar.inside == null and not jar.shelved and not jar.freeze \
		and _way.is_empty() and not (by(Vector3(-COUNTER, 0, Places.front("bowls"))) and by(Vector3(COUNTER, 0, Places.front("bowls"))))
	_alone = _alone + dt if lost else 0.0
	if _alone > ALONE:
		_alone = 0.0
		jar.sleeping = false
		kitchen.go_home(jar)


var _alone := 0.0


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
			if not by(t.origin):                             # a new morning, and the jar was left somewhere
				continue
			_way.append({from = t, to = mouth(), t = 0.0, wait = 0.035 * k + randf() * 0.03, long = 0.40 + 0.10 * t.origin.distance_to(at), high = 0.13, spin = randf_range(8.0, 15.0), then = 1})
		heaps.erase(id)
	_goal = to
	_dirty = true
	if k == 0 or _way.is_empty():
		tell(to)


## and out of it again: they fall into a bowl. `left` stay in the jar
func pay(n: int, to: Vector3, left: int) -> void:
	for i in mini(n, 8):
		_way.append({from = Transform3D(Basis(), mouth() + Vector3(randf_range(-0.012, 0.012), 0, randf_range(-0.012, 0.012))), to = to + Vector3(randf_range(-0.03, 0.03), 0, randf_range(-0.03, 0.03)), t = 0.0, wait = 0.012 * i,
			long = sqrt(2.0 * maxf(0.02, mouth().y - to.y) / 9.8), high = 0.0, spin = randf_range(8.0, 15.0), then = -1})
	_goal = left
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
	_falls.clear()
	_way.clear()
	_dirty = true


func _process(dt: float) -> void:
	if not is_instance_valid(jar) or not jar.is_inside_tree():
		return
	_back(dt)
	_nod = maxf(0.0, _nod - dt * 5.0)
	jar.skin.rotation.x = 0.03 * sin(_nod * 9.0) * _nod
	for id: int in _falls.keys():
		_falls[id] += dt
		_dirty = true
		if not heaps.has(id) or _falls[id] > 0.6:
			_falls.erase(id)
	var now := jar.drawn()
	var eye := get_viewport().get_camera_3d()
	var round_to := 0.0
	if jar.holders and jar.mine() and eye:
		var q := now.affine_inverse() * eye.global_position
		round_to = atan2(q.x, q.z) - PI                      # it hangs at the back of the jar
	_tag.rotation.y = lerp_angle(_tag.rotation.y, round_to, 1.0 - exp(-9.0 * dt))
	if _way.is_empty() and not _dirty and now.is_equal_approx(_was):
		return
	_was = now
	_last_at = now.origin
	_dirty = false
	var mm := _coins.multimesh
	var k := 0
	for id: int in heaps:
		for i in int(heaps[id][1]):
			if k < MOST:
				var t := place(id, i, heaps[id][1])
				t.origin += heaps[id][0]
				if _falls.has(id):                           # one after the other
					t.origin.y += maxf(0.0, DROP - 4.9 * pow(maxf(0.0, _falls[id] - 0.015 * i), 2.0))
				mm.set_instance_transform(k, t)
				k += 1
	var full := mini(shown, 9)                               # what you see of them when you look into the jar
	var level := 0.05 + 0.10 * minf(1.0, shown / 260.0)
	for i in full:
		if k < MOST:
			var a := i * 2.4
			var r := 0.013 * sqrt(float(i)) * 1.15
			mm.set_instance_transform(k, now * Transform3D(Basis(Vector3(cos(a), 0, sin(a)), 0.25) * Basis(Vector3.UP, a), Vector3(cos(a) * r, level + 0.004 * (i % 3), sin(a) * r)))
			k += 1
	for b: Array in bowls:
		for i in mini(b[1], 26):                             # a bowl shows the first few, and then it is full
			if k < MOST:
				var a := i * 2.4
				var r := minf(0.055, 0.0115 * sqrt(float(i) + 0.3)) * (1.0 - 0.012 * i)
				mm.set_instance_transform(k, Transform3D(Basis(Vector3(cos(a * 1.7), 0, sin(a * 1.7)), 0.22) * Basis(Vector3.UP, a), b[0] + Vector3(cos(a) * r, 0.020 + 0.0016 * i + 0.10 * r, sin(a) * r)))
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
			var to: Vector3 = mouth() if w.then > 0 else w.to     # somebody may carry it meanwhile
			var p: Vector3 = (w.from.origin as Vector3).lerp(to, e)
			if w.then > 0:
				p.y += 4.0 * w.high * e * (1.0 - e)
			else:                                            # it simply falls
				p.y = lerpf(w.from.origin.y, to.y, e * e)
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


## the tag counts along, coin by coin
func tell_one(by: int) -> void:
	shown += by
	_draw_tag()
	_tex.update(_img)
	_dirty = true


func _draw_tag() -> void:
	brand(_img, str(mini(shown, 9999)))


const KNIFE := "......#######,.....########,####.#######.,####.#####...,####.........."      # it is paid: cut the rope


## a number burnt into a bit of light wood, or a little knife
static func brand(img: Image, n: String) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for y in TAG.y:
		for x in TAG.x:
			var grain := 1.0 + 0.10 * sin(y * 1.1 + 1.4 * sin(x * 0.11)) + r.randf_range(-0.03, 0.03)
			var edge := minf(minf(x, TAG.x - 1 - x), minf(y, TAG.y - 1 - y))
			img.set_pixel(x, y, Color(0.72, 0.54, 0.33) * grain * (0.62 if edge < 1.0 else 0.86 if edge < 2.0 else 1.0))
	if n == "":
		_burn(img, KNIFE.split(","), Vector2i(3, 10), 3)
		return
	var big := mini(5, (TAG.x - 2) / (n.length() * 4 - 1))    # as large as the wood: it is read from two steps away
	var wide := n.length() * 4 * big - big
	for i in n.length():
		_burn(img, Slate.DIGITS[int(n[i])].split(","), Vector2i((TAG.x - wide) / 2 + i * 4 * big, (TAG.y - 5 * big) / 2), big)


static func _burn(img: Image, rows: PackedStringArray, at_: Vector2i, big: int) -> void:
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "#":
				for q in big * big:
					img.set_pixel(at_.x + x * big + q % big, at_.y + y * big + q / big, Color(0.09, 0.045, 0.03))
