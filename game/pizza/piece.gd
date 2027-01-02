class_name PizzaPiece
extends RefCounted
## What a knife has made of a pizza: its dough, sauce and cheese as one closed body, and everything on it, cut where the knife went.
## The first cut takes the pizza as it is at that moment, from then on nothing in it moves any more. All places are the whole pizza's own,
## also in the smallest slice: that is how its paint still knows what lies where.

const TOP := 1.0                         # the alpha of a corner says what it belongs to, see base.gdshader
const WALL := 0.4
const UNDER := 0.7
const HIGH := 0.060                      # metres, the full 1.0 of a colour
const STREWN := ["melting_cheese", "black_olives", "green_olives", "corn", "basil", "mozzarella"]

var body := Patch.new()
var things := []                         # [look, Patch or null, where, how far it reaches, what (a bite of the whole one), share of it that is here]
var rim := PackedVector2Array()          # its outline
var cuts := []                           # the straight sides in it: [from, to, millimetres of cheese at five places along it]
var ridge := []                          # how high the skin is along the last cut: [which way it goes, places along it, metres]
var middle := Vector2.ZERO
var area := 0.0                          # square metres
var sauce := 0.0                         # millilitres
var poured := {}                         # what it is, see pizza.gd


var _todo: Array[Callable] = []


## A whole pizza, as it is now. This takes a moment, so it is done bit by bit while the knife is on its way: call work() until it says true
## `there`: what lay on it, see take_along(), if the things themselves are gone
static func of(p: Pizza, there := []) -> PizzaPiece:
	if p._stale:
		p._shape()
		p._lift_again()
	var o := PizzaPiece.new()
	var see := Sight.new(p)
	o._todo = [o._take_body.bind(p, see), o._take_underside, o._take_laid.bind(p, see, there if there else take_along(p))]
	for kind: String in p.strewn:
		o._todo.append(o._take_strewn.bind(p, see, kind))
	for s in Pizza.SPOKES:
		o.rim.append(Vector2.from_angle(TAU * s / Pizza.SPOKES) * p._far[s])
	o.sauce = p.sauce_ml()
	o.poured = p.poured
	o._measure()
	return o


func work() -> bool:
	if _todo:
		(_todo.pop_front() as Callable).call()
	return _todo.is_empty()


# ---------------------------------------------------------------- the same sums as in the shaders

## what pizza.gdshaderinc reads from its pictures, read here
class Sight:
	var cover: PackedByteArray
	var state: PackedByteArray
	var round_: float
	static var spots := PackedByteArray()
	const N := Pizza.MAP

	func _init(p: Pizza) -> void:
		p._show()
		cover = p._cover
		state = p._img.state.get_data()
		round_ = p.dough.radius
		if spots.is_empty():
			var im: Image = preload("res://pizza/spots.png").get_image()
			if im.is_compressed():
				im.decompress()
			im.convert(Image.FORMAT_RGBA8)
			spots = im.get_data()                        # its first 128 lines are the picture itself

	## sauce in millimetres, the cheese's number, what lies there, and how much of the cheese is mozzarella
	func covers(uv: Vector2) -> Vector4:
		var x := clampf(uv.x * N - 0.5, 0.0, N - 1.001)
		var y := clampf(uv.y * N - 0.5, 0.0, N - 1.001)
		var i := (int(x) + N * int(y)) * 4
		var fx := x - int(x)
		var fy := y - int(y)
		var out := Vector4.ZERO
		for q in 4:
			out[q] = lerpf(lerpf(cover[i + q], cover[i + 4 + q], fx), lerpf(cover[i + N * 4 + q], cover[i + N * 4 + 4 + q], fx), fy) / 255.0
		return out

	func lace(uv: Vector2) -> float:
		var x := fposmod(uv.x * 128.0 - 0.5, 128.0)
		var y := fposmod(uv.y * 128.0 - 0.5, 128.0)
		var x0 := int(x) % 128
		var y0 := int(y) % 128
		var x1 := (x0 + 1) % 128
		var y1 := (y0 + 1) % 128
		return lerpf(lerpf(spots[(x0 + y0 * 128) * 4 + 3], spots[(x1 + y0 * 128) * 4 + 3], x - floorf(x)),
				lerpf(spots[(x0 + y1 * 128) * 4 + 3], spots[(x1 + y1 * 128) * 4 + 3], x - floorf(x)), y - floorf(y)) / 255.0

	func cheese(uv: Vector2, c: Vector4, melt: float) -> float:
		var run := smoothstep(0.10, 0.62, melt)
		if c.y <= 0.0:
			return 0.0
		var edge := c.z * (1.0 - c.z) * 4.0
		return maxf(0.0, c.y * 10.0 * run * (1.0 + 0.9 * edge) - 0.22 - 0.55 * (1.0 - lace(uv * 3.1)) * run)

	func stands(uv: Vector2, melt: float) -> float:
		var c := covers(uv)
		return c.x * 10.0 * (1.0 - 0.45 * melt) + cheese(uv, c, melt)

	## brown, molten, risen
	func baked(polar: Vector2) -> Vector3:
		var w := Pizza.AROUND
		var x := fposmod(polar.x * w - 0.5, float(w))
		var y := clampf(clampf(polar.y, 0.09, 0.91) * Pizza.OUT - 0.5, 0.0, Pizza.OUT - 1.001)
		var x0 := int(x) % w
		var x1 := (x0 + 1) % w
		var y0 := int(y)
		var fx := x - floorf(x)
		var fy := y - y0
		var out := Vector3.ZERO
		for q in 3:
			out[q] = lerpf(lerpf(state[(x0 + y0 * w) * 3 + q], state[(x1 + y0 * w) * 3 + q], fx), lerpf(state[(x0 + y0 * w + w) * 3 + q], state[(x1 + y0 * w + w) * 3 + q], fx), fy) / 255.0
		return out

	func at(p: Vector2) -> Vector3:
		return baked(Vector2(atan2(p.y, p.x) / TAU, p.length() / round_))


static func _uv(p: Vector2) -> Vector2:
	return p / Pizza.WIDE + Vector2(0.5, 0.5)


func _take_body(p: Pizza, see: Sight) -> void:
	var a := p._mesh.surface_get_arrays(0)
	var raw: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var raw_n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var up: PackedVector3Array = (a[Mesh.ARRAY_CUSTOM0] as PackedFloat32Array).to_byte_array().to_vector3_array()
	var up_n: PackedVector3Array = (a[Mesh.ARRAY_CUSTOM1] as PackedFloat32Array).to_byte_array().to_vector3_array()
	body.uv = a[Mesh.ARRAY_TEX_UV]
	body.uv2 = a[Mesh.ARRAY_TEX_UV2]
	body.col = a[Mesh.ARRAY_COLOR]
	body.t = a[Mesh.ARRAY_INDEX]
	body.v.resize(raw.size())
	body.n.resize(raw.size())
	for i in raw.size():
		var s := see.baked(body.uv2[i])
		var r := smoothstep(0.0, 1.0, s.z)
		var q := raw[i].lerp(up[i], r)
		q.y += see.stands(body.uv[i], s.y) * 0.001 * (1.0 - body.col[i].b)
		body.v[i] = q
		body.n[i] = raw_n[i].lerp(up_n[i], r).normalized()


func _take_underside() -> void:
	var w := Pizza.SPOKES + 1
	var mid := body.dot(Vector3.ZERO, Vector3.DOWN, Vector2(0.5, 0.5), Vector2.ZERO, Color(0, 0, 1, UNDER))
	var from := body.v.size()
	for s in w:
		var q := body.v[(Pizza.ALL - 1) * w + s] * Vector3(1, 0, 1)
		body.dot(q, Vector3.DOWN, _uv(Vector2(q.x, q.z)), body.uv2[(Pizza.ALL - 1) * w + s], Color(0, 0, 1, UNDER))
	for s in Pizza.SPOKES:
		body.side(mid, from + s, from + s + 1, Vector3.DOWN)


## Everything that lies on it, without the things: [kind, is it a food, its skin (v, n, uv, t), where its middle is, how done it was, what it is to
## eat, seat, highest point, spot, how brown and molten it was there, its paint if it is no food, and that in words]
static func take_along(p: Pizza) -> Array:
	var out := []
	var all := Morsels.at(p.dough.kitchen)
	for id: int in p.laid:
		var l: Array = p.laid[id]
		var o: Variant = l[0]
		if not is_instance_valid(o) or o.skin.mesh == null:
			continue
		var src: Array = o.skin.mesh.surface_get_arrays(0)
		if o is Egg:                                         # its own shape is made by its paint, no knife can go through that
			var body_: Array = (o as Egg).solid()
			src[Mesh.ARRAY_VERTEX] = body_[0]
			src[Mesh.ARRAY_NORMAL] = body_[1]
			src[Mesh.ARRAY_TEX_UV] = body_[2]
			src[Mesh.ARRAY_INDEX] = body_[3]
		var b := all.bite(o).duplicate(true) if all else {kind = o.kind, grams = o.mass * 1000.0, size = o.wide() * 2.0, done = 0.0, brown = 0.0, black = 0.0, dry = 0.0, gave = 0.0, fine = 0.0, how = "", tastes = {}, soaked = {}, mix = {}, heat = 20.0}
		var plain := o is Food and not o is Turnover
		out.append([o.kind, plain, [src[Mesh.ARRAY_VERTEX], src[Mesh.ARRAY_NORMAL], src[Mesh.ARRAY_TEX_UV], src[Mesh.ARRAY_INDEX]], (o as Food).mid if plain else Vector3.ZERO, p._done(o), b, l[1], l[2], l[3], l[4], null if plain else _egg_paint() if o is Egg else o.skin.material_override, {"egg": 1} if o is Egg else _told(o.skin.material_override) if o is Turnover else {}])
	return out


## a paint in words, for a friend who comes later
static func _told(m: ShaderMaterial) -> Dictionary:
	var out := {}
	for u in m.shader.get_shader_uniform_list():
		var v: Variant = m.get_shader_parameter(u.name)
		if v != null and not v is Object:
			out[u.name] = v
	return out


static func _egg_paint() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://pizza/egg_cut.gdshader")
	return m


static func _paint_of(kind: String, food: bool, told := {}) -> Material:
	if told.has("egg"):
		return _egg_paint()
	if told:
		var m := ShaderMaterial.new()
		m.shader = Turnover.LOOKS
		for k: String in told:
			m.set_shader_parameter(k, told[k])
		return m
	if food:
		return Foods.look(kind, true)
	var card: Dictionary = Cards.all.get(kind, {})
	return Paint.mat(card.get("paint", Cards.FOOD_PAINT if card.get("food", false) else Cards.KIT_PAINT), 0.0, card.get("tint", Color.WHITE))


func _take_laid(p: Pizza, see: Sight, there: Array) -> void:
	for th: Array in there:
		var paint: Material = th[10] if th[10] else _paint_of(th[0], th[1], th[11] if th.size() > 11 else {})
		var look := p._look_like(paint, th[0] if th[1] else "")
		if look == "":
			look = "own|" + str(th[0])
			p.looks[look] = paint
		else:
			p.looks[look] = (p._heaps[look][0] as MeshInstance3D).material_override
		var spot: Vector2 = th[8]
		var s := see.at(spot)
		var was: Vector2 = th[9]
		was = Vector2(int(was.x * 80.0), int(was.y * 80.0)) / 80.0
		var molten := maxf(0.0, s.y - was.y) / maxf(0.05, 1.0 - was.y)
		var top: float = clampf(th[7] / Pizza.TALL, 0.0, 1.0) * 60.0
		var shift := (p._lifts(spot) * 1000.0 * smoothstep(0.0, 1.0, s.z) + maxf(0.0, see.stands(_uv(spot), s.y) + 1.6 - top)) * 0.001
		var small := 0.10 * molten
		var seat := Transform3D(Basis.from_scale(Vector3(1.0 - small, 1.0, 1.0 - small)), Vector3(spot.x * small, shift, spot.y * small)) * (th[6] as Transform3D)
		var src: Array = th[2]
		var q := Patch.new()
		q.v = seat * (src[0] as PackedVector3Array)
		q.n = Transform3D((th[6] as Transform3D).basis, Vector3.ZERO) * (src[1] as PackedVector3Array)
		q.uv = src[2]
		q.t = src[3]
		q.uv2.resize(q.v.size())
		q.uv2.fill(_uv(spot) + 2.0 * Vector2(int(was.x * 80.0 + 0.5), int(was.y * 80.0 + 0.5)))
		q.col.resize(q.v.size())
		q.col.fill(Color(clampf(shift / HIGH, 0.0, 1.0), top / 60.0, clampf(th[4], 0.0, 1.0), 1.0))
		if th[1]:
			q.own = Transform3D(Basis(), th[3]) * (src[0] as PackedVector3Array)
		var far := 0.0
		for c in q.v:
			far = maxf(far, Vector2(c.x, c.z).distance_squared_to(spot))
		things.append([look, q, spot, sqrt(far) + 0.0002, p.baked_bite(th[5], s, was), 1.0])


func _take_strewn(p: Pizza, see: Sight, kind: String) -> void:
	var s: Dictionary = p.strewn[kind]
	if s.n > 0:
		var k: Dictionary = Strewn.KINDS[kind]
		var src: Array = Strewn.shape(kind).surface_get_arrays(0)
		var from: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
		var ways: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
		var soft: Vector3 = k.get("soft", Vector3(0, 1, 0))
		var shred: bool = k.part == ""
		var uvs: PackedVector2Array = src[Mesh.ARRAY_TEX_UV]
		if shred:
			uvs = uvs.duplicate()
			uvs.fill(Vector2(int(Strewn.KINDS.size() - 1) * 8.0 + 4.0, 104.0) / Strewn.PICTURE)
		var one := Pizza.strewn_bite(kind, s.ml / s.n)
		for i: int in s.n:
			var tr: Transform3D = s.seats[i]
			var note: Color = s.notes[i]
			var c: Color = s.late[i]
			var uv := Vector2(note.r, note.g)
			var spot := (uv - Vector2(0.5, 0.5)) * Pizza.WIDE
			var is_ := see.at(spot)
			var now := Vector2(is_.x * 1.25, is_.y) if c.a > 0.5 else Vector2(maxf(0.0, is_.x - c.g * 1.15 - 0.04) * 1.25, c.r)
			var bite := p.baked_bite(one, Vector3(now.x / 1.25, now.y, is_.z), Vector2.ZERO)
			var own := note.a if shred else fposmod(sin(uv.dot(Vector2(127.1, 311.7))) * 43758.5453, 1.0)
			var runs := smoothstep(0.05 + 0.15 * own, 0.45 + 0.15 * own, now.y) if shred else soft.y * smoothstep(0.05 + 0.10 * own, 0.40 + 0.14 * own, now.y)
			if runs > 0.97:
				things.append(["strewn", null, spot, 0.0, bite, 1.0])
				continue
			var done := smoothstep(0.08, 0.75, now.y)
			var molten := see.stands(uv, is_.y)
			var q := Patch.new()
			q.v.resize(from.size())
			q.uv = uvs
			q.t = src[Mesh.ARRAY_INDEX]
			q.uv2.resize(from.size())
			q.uv2.fill(Vector2(runs, STREWN.find(kind)))
			q.col.resize(from.size())
			q.n = Transform3D(tr.basis.orthonormalized(), Vector3.ZERO) * ways
			var lift: float
			if shred:
				lift = molten * 0.6 - 4.0 * runs
			else:
				var foot := note.a * 60.0
				lift = note.b * 40.0 * smoothstep(0.0, 1.0, is_.z) + lerpf(clampf(molten - foot - 1.2, -foot * 0.6 * done, 12.0) * done, molten - foot - 1.6, runs)
			var far := 0.0
			for j in from.size():
				var x := from[j]
				var high := clampf(x.y / 0.006, 0.0, 1.0)
				if soft.y > 0.0 and not shred:
					x *= 1.0 + 0.30 * sin(x.dot(Vector3(170.0, 120.0, 210.0)) + own * 40.0)
				var by := 1.0 if shred else (1.0 - soft.z * done) * (1.0 + 0.22 * sin(runs * 3.1416 * 0.7))
				x = Vector3(x.x * by, x.y, x.z * by)
				if soft.x > 0.0 and not shred:                     # wilts() in strewn.gdshader
					var away := Vector2(x.x, x.z).length()
					x.y += soft.x * done * (away * away * lerpf(-9.0, 15.0, own) + 0.0011 * sin(x.x * 430.0 + own * 9.0) * sin(x.z * 380.0 + own * 5.0) * smoothstep(0.002, 0.010, away))
				x = tr.basis * x
				if not shred:
					x.y *= 1.0 - 0.92 * runs
				x += tr.origin + Vector3(0, lift * 0.001, 0)
				q.v[j] = x
				q.col[j] = Color(own, high, clampf(now.x / 1.25, 0.0, 1.0), clampf(now.y, 0.0, 1.0))
				far = maxf(far, Vector2(x.x - spot.x, x.z - spot.y).length_squared())
			things.append(["strewn", q, spot, sqrt(far) + 0.0002, bite, 1.0])


# ---------------------------------------------------------------- the knife

## Two pieces: what lies before the upright plane  dir.dot(place) = d, and what lies behind it. [] if one of them would be nothing
func split(dir: Vector2, d: float) -> Array:
	while not work():
		pass
	var a := PizzaPiece.new()
	var b := PizzaPiece.new()
	if not _split_rim(dir, d, a, b):
		return []
	var way := Vector3(dir.x, 0, dir.y)
	var two := body.split(way, d)
	if two[0] == null or two[1] == null:
		return []
	a.body = two[0]
	b.body = two[1]
	_wall(a.body, b.body, two[2], two[3], way, d)
	a.ridge = ridge
	b.ridge = ridge
	for th: Array in things:
		var off := dir.dot(th[2]) - d
		if th[1] == null or absf(off) >= th[3]:
			(b if off > 0.0 else a).things.append(th)
			continue
		var bits: Array = (th[1] as Patch).split(way, d)
		if bits[0] == null or bits[1] == null:
			(a if bits[0] else b).things.append(th)
			continue
		var food: bool = not (th[1] as Patch).own.is_empty()
		var push := 0.0002 if food else -0.0003                 # what lies deep in the cheese is not seen through it
		bits[0].close(bits[2], way, food, push)
		bits[1].close(bits[3], -way, food, push)
		var va: float = bits[0].holds_from(th[2])
		var vb: float = bits[1].holds_from(th[2])
		var share := va / maxf(va + vb, 1e-15)
		a.things.append([th[0], bits[0], th[2], th[3], th[4], th[5] * share])
		b.things.append([th[0], bits[1], th[2], th[3], th[4], th[5] * (1.0 - share)])
	a._measure()
	b._measure()
	a.sauce = sauce * a.area / (a.area + b.area)
	b.sauce = sauce - a.sauce
	a.poured = poured
	b.poured = poured
	return [a, b]


func _split_rim(dir: Vector2, d: float, a: PizzaPiece, b: PizzaPiece) -> bool:
	var over: Array[Vector2] = []
	for i in rim.size():
		var p := rim[i]
		var q := rim[(i + 1) % rim.size()]
		var sp := dir.dot(p) - d
		var sq := dir.dot(q) - d
		(b if sp > 0.0 else a).rim.append(p)
		if (sp > 0.0) != (sq > 0.0):
			var m := p.lerp(q, sp / (sp - sq))
			a.rim.append(m)
			b.rim.append(m)
			over.append(m)
	if over.size() < 2 or over[0].distance_to(over[-1]) < 0.004:
		return false
	for c: Array in cuts:
		var sp := dir.dot(c[0]) - d
		var sq := dir.dot(c[1]) - d
		if (sp > 0.0) == (sq > 0.0):
			(b if sp > 0.0 else a).cuts.append(c)
		else:
			var m: Vector2 = (c[0] as Vector2).lerp(c[1], sp / (sp - sq))
			(b if sp > 0.0 else a).cuts.append([c[0], m])
			(b if sq > 0.0 else a).cuts.append([m, c[1]])
	a.cuts.append([over[0], over[-1]])
	b.cuts.append([over[0], over[-1]])
	return true


func _measure() -> void:
	area = 0.0
	middle = Vector2.ZERO
	for i in range(1, rim.size() - 1):
		var x := (rim[i] - rim[0]).cross(rim[i + 1] - rim[0]) * 0.5
		area += x
		middle += (rim[0] + rim[i] + rim[i + 1]) / 3.0 * x
	middle = middle / area if absf(area) > 1e-9 else rim[0] if rim else Vector2.ZERO
	area = absf(area)


## The inside that the cut shows, on both parts. Seen from the side it is what lies between the table and the skin; at its ends the round rim
## hangs over a little. `ea`, `eb`: where the cut went through the skin
func _wall(a: Patch, b: Patch, ea: PackedInt32Array, eb: PackedInt32Array, way: Vector3, d: float) -> void:
	var top := PackedInt32Array()
	for k in range(0, ea.size(), 2):
		if a.col[ea[k]].a > 0.9 and a.col[ea[k + 1]].a > 0.9:
			top.append_array([ea[k], ea[k + 1]])
	for e: Array in [[a, ea], [b, eb]]:                          # the knife has pressed it down a little
		var seen := {}
		for i: int in e[1]:
			var p: Patch = e[0]
			if p.col[i].a > 0.9 and not seen.has(i):
				seen[i] = true
				p.v[i].y -= minf(0.0011, p.v[i].y * 0.10)
	var along := way.cross(Vector3.UP).normalized()
	for line in a.chains(top):
		var s := PackedFloat32Array()
		var h := PackedFloat32Array()
		for i in line:
			s.append(a.v[i].dot(along))
			h.append(maxf(0.0, a.v[i].y))
		if s[0] > s[-1]:
			s.reverse()
			h.reverse()
		var lo := 0
		var hi := 0
		for i in s.size():
			if s[i] < s[lo] or s[i] == s[lo] and i < lo:
				lo = i
			if s[i] >= s[hi]:
				hi = i
		if hi <= lo:
			continue
		ridge = [Vector2(along.x, along.z), s, h, lo, hi]
		var columns := s.duplicate()
		columns.sort()
		var first := -1
		var was := -INF
		for x in columns:
			if x - was < 0.0004 and x < s[hi]:
				continue
			was = x
			var up := _along(s, h, lo, hi, x)
			var down := 0.0
			if x < s[0]:
				down = minf(up, _along(s, h, lo, 0, x))
			elif x > s[-1]:
				down = minf(up, _along(s, h, hi, s.size() - 1, x))
			var at := along * x + way * d
			var c := Color(up / HIGH, down / HIGH, 0.0, WALL)
			var uv := _uv(Vector2(at.x, at.z))
			for side: Array in [[a, way], [b, -way]]:
				side[0].dot(at + Vector3.UP * down, side[1], uv, Vector2(x, down), c)
				side[0].dot(at + Vector3.UP * up, side[1], uv, Vector2(x, up), c)
				if first >= 0:
					var i: int = side[0].v.size() - 4
					side[0].side(i, i + 1, i + 3, side[1])
					side[0].side(i, i + 3, i + 2, side[1])
			first = 1


## how high the skin is at this place on the last cut
func high_at(p: Vector2) -> float:
	return _along(ridge[1], ridge[2], ridge[3], ridge[4], p.dot(ridge[0])) if ridge else 0.01


## how high the line is at x, on its way from its point number i to number j
static func _along(s: PackedFloat32Array, h: PackedFloat32Array, i: int, j: int, x: float) -> float:
	var step := 1 if j > i else -1
	while i != j:
		var n := i + step
		if (s[i] <= x and x <= s[n]) or (s[n] <= x and x <= s[i]):
			var w := s[n] - s[i]
			return lerpf(h[i], h[n], (x - s[i]) / w) if absf(w) > 1e-7 else maxf(h[i], h[n])
		i = n
	return h[j]


## where a line  dir.dot(p) = d  goes in and out of its outline: two places along the line, or [] if it only shaves something off
func through(dir: Vector2, d: float) -> PackedFloat32Array:
	var along := dir.orthogonal()
	var lo := INF
	var hi := -INF
	var before := 0.0
	var behind := 0.0
	for i in rim.size():
		var sp := dir.dot(rim[i]) - d
		var q := rim[(i + 1) % rim.size()]
		var sq := dir.dot(q) - d
		before = minf(before, sp)
		behind = maxf(behind, sp)
		if (sp > 0.0) != (sq > 0.0):
			var x := along.dot(rim[i].lerp(q, sp / (sp - sq)))
			lo = minf(lo, x)
			hi = maxf(hi, x)
	return PackedFloat32Array([lo, hi]) if hi - lo > 0.02 and minf(-before, behind) > 0.008 else PackedFloat32Array()


# ---------------------------------------------------------------- to be drawn

## [look, its mesh seen from the middle of this piece], the body first
func meshes() -> Array:
	var at := Vector3(middle.x, 0, middle.y)
	var out := [["body", body.mesh(at)]]
	var all := {}
	for th: Array in things:
		if th[1]:
			if not all.has(th[0]):
				all[th[0]] = Patch.new()
			all[th[0]].add(th[1])
	for look: String in all:
		out.append([look, all[look].mesh(at)])
	return out


## its outline as a body for the physics, points around its middle
func hull() -> PackedVector3Array:
	var out := PackedVector3Array()
	var last := Vector2.INF
	for p in rim:
		var q := p - middle
		q -= q.normalized() * 0.0012
		if q.distance_to(last) < 0.006:
			continue
		last = q
		out.append(Vector3(q.x, 0.0, q.y))
		out.append(Vector3(q.x * 0.97, 0.013, q.y * 0.97))
	return out
