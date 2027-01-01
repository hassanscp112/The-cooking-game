class_name VillageLand
## The land behind the camp's east gate: the road through the wood, the brook and the village. world/clearing.gd asks here for every place that `has`
## says yes to, so a cook, a traveler or a dropped onion needs to know nothing about it. The numbers come from tools/art/village/build.py.

const FILE := "res://assets/village/village.json"
const OPENS := Vector2(38.0, 54.0)                           # over these x the wood ends, and from there on one sees far
static var _info := {}
static var _gate := Vector2.ZERO
static var _out := Vector2.ZERO
static var _ours := 0.0
static var _mm := PackedByteArray()
static var _wet := PackedByteArray()
static var _may := PackedByteArray()
static var _carts := PackedByteArray()
static var _near := {}                                       # squares of the land: the low walls and fences in each
static var _rooms := []                                      # what one can walk into: from the world into each, and how far its walls are
static var _storeys := []                                    # upper floors: [from the world into the house, how high the house stands, what its file says, what stands up there]


static func there() -> bool:                                 # a phone only has the clearing
	return not Phone.here() and ResourceLoader.exists(FILE)


static func info() -> Dictionary:
	if _info.is_empty() and there():
		_info = (load(FILE) as JSON).data
		_gate = Vector2(_info.gate[0], _info.gate[2])
		_out = Vector2(_info.out[0], _info.out[2])
		_ours = _info.ours
		_mm = Marshalls.base64_to_raw(_info.ground.mm)
		_wet = Marshalls.base64_to_raw(_info.ground.wet)
		_may = Marshalls.base64_to_raw(_info.walk.d)
		_carts = Marshalls.base64_to_raw(_info.carts.d)
		for b: Dictionary in _info.bars:
			_file_bar(b)
		for h: Dictionary in _info.houses:
			if h.get("open", h.get("shop", false)):
				for u: Dictionary in h.get("storeys", []):
					_storeys.append([house(h).affine_inverse(), float(h.at[1]), u, []])
				_furnish(h)
				_rooms.append([house(h).affine_inverse(), Vector2(h.inside[0], h.inside[1]) * 0.5 + Vector2.ONE * 0.1])
		for r: Array in _info.circles:
			_file(Vector4(r[0], r[1], r[2], r[3] if r.size() > 3 else INF), Rect2(r[0], r[1], 0, 0).grow(r[2] + Clearing.SHOULDER + 0.1))
	return _info


static func _file_bar(b: Dictionary) -> void:
	_file(b, Rect2(b.a[0], b.a[2], 0, 0).expand(Vector2(b.b[0], b.b[2])).grow(b.r + Clearing.SHOULDER + 0.1))


## the house of this name
static func about(called: String) -> Dictionary:
	for h: Dictionary in info().houses:
		if h.name == called:
			return h
	return {}


## where a house stands: its zero is on the floor in the middle, +z goes out of the front door
static func house(h: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(h.turn)), Vector3(h.at[0], h.at[1], h.at[2]))


const TOO_HIGH := 0.7                                        # what stands higher in a shop is a counter or a shelf: nobody climbs over it


const TREAD := 0.45                                          # so much higher than the feet a stair may be and still be under them: at a run they are a little behind
const UPSTAIRS := 0.8                                        # metres below an upper floor: from there on feet go by what stands up there and not by what stands below


## A house may have upper floors. Its file (tools/art/village/house_NAME.json) then says under `storeys`, in the house's frame and in metres over its ground floor:
## {floor: how high, inside: [x0, z0, x1, z1], well: [the hole the stairs come up through], stairs: [x0, z at the foot, x1, z at the top]}.
## The ground's table knows one height for each place, so whoever asks for these says how high the feet are

## how high the stairs or the upper floor are under these feet, -INF if there are none
static func deck(p: Vector2, feet: float) -> float:
	for u: Array in _storeys:
		var q: Vector3 = u[0] * Vector3(p.x, 0.0, p.y)
		var i: Array = u[2].inside
		if q.x < i[0] or q.x > i[2] or q.z < i[1] or q.z > i[3]:
			continue
		var s: Array = u[2].stairs
		var w: Array = u[2].well
		var hole: bool = q.x > w[0] and q.x < w[2] and q.z > w[1] and q.z < w[3]
		if not hole and u[1] + u[2].floor <= feet + TREAD:
			return u[1] + u[2].floor
		if q.x > s[0] and q.x < s[2] and q.z > minf(s[1], s[3]) and q.z < maxf(s[1], s[3]):
			var y: float = u[1] + u[2].floor * (q.z - s[1]) / (s[3] - s[1])
			if y <= feet + TREAD:
				return y
	return -INF


## the upper floor these feet are on, or nearly
static func _upstairs(p: Vector2, feet: float) -> Array:
	for u: Array in _storeys:
		if feet > u[1] + u[2].floor - UPSTAIRS:
			var q: Vector3 = u[0] * Vector3(p.x, 0.0, p.y)
			var i: Array = u[2].inside
			if q.x > i[0] - 0.3 and q.x < i[2] + 0.3 and q.z > i[1] - 0.3 and q.z < i[3] + 0.3:
				return u
	return []


## the counters and crates of a shop, from its own list (game/shops/<name>.json, "solid")
static func _furnish(h: Dictionary) -> void:
	var file := "res://shops/%s.json" % h.name
	if not ResourceLoader.exists(file):
		return
	var stands := house(h)
	var above: Array = _storeys.filter(func(u: Array) -> bool: return h.get("storeys", []).has(u[2]))
	for s: Array in (load(file) as JSON).data.solid:
		var m := Vector3(s[1][0], s[1][1], s[1][2])
		var box: bool = s[0] == "box"
		var half := Vector3(s[2][0], s[2][1], s[2][2]) if box else Vector3(s[2], s[3], s[2])
		var floor_ := 0.0
		var up: Array = []
		for u: Array in above:
			var st: Array = u[2].stairs
			if m.y - half.y > u[2].floor - 0.3:
				floor_ = u[2].floor
				up = u[3]
			elif m.x - half.x > st[0] and m.x < st[2] and m.z > minf(st[1], st[3]) and m.z < maxf(st[1], st[3]) and m.y - half.y < 0.1:
				floor_ = -9.0                                # stands under the stairs, where no feet get
		if floor_ < 0.0 or m.y - half.y - floor_ > 1.5:
			continue                                         # hangs over the heads
		var top: float = m.y + half.y if m.y + half.y - floor_ < TOO_HIGH else 50.0
		if not box:
			var c := stands * Vector3(m.x, top, m.z)
			if floor_ > 0.0:
				up.append(Vector4(c.x, c.z, half.x, c.y))
			else:
				_file(Vector4(c.x, c.z, half.x, c.y), Rect2(c.x, c.z, 0, 0).grow(half.x + Clearing.SHOULDER + 0.1))
			continue
		var r := minf(half.x, half.z)
		var along := Basis(Vector3.UP, s[3]) * (Vector3(half.x - r, 0, 0) if half.x > half.z else Vector3(0, 0, half.z - r))
		var a := stands * (Vector3(m.x, top - r, m.z) - along)
		var b := stands * (Vector3(m.x, top - r, m.z) + along)
		if floor_ > 0.0:
			up.append({a = [a.x, a.y, a.z], b = [b.x, b.y, b.z], r = r})
		else:
			_file_bar({a = [a.x, a.y, a.z], b = [b.x, b.y, b.z], r = r})


static func _file(what: Variant, box: Rect2) -> void:
	for x in range(floori(box.position.x / Clearing.HASH), floori(box.end.x / Clearing.HASH) + 1):
		for y in range(floori(box.position.y / Clearing.HASH), floori(box.end.y / Clearing.HASH) + 1):
			(_near.get_or_add(Vector2i(x, y), []) as Array).append(what)


## metres past the camp's east gate
static func ahead(p: Vector2) -> float:
	info()
	return (p - _gate).dot(_out)


## whether this place is one of the village's: everything past the gate, and the last step before it, where the camp's own table ends
static func has(p: Vector2) -> bool:
	if p.x < 14.0 or p.y < 20.0 and p.x < 40.0 or info().is_empty():
		return false
	var d := (p - _gate).dot(_out)
	return d > 0.0 or d > _ours and absf((p - _gate).cross(_out)) < 1.9


## metres to the nearest place where feet may go and carts may not: ripe wheat, lavender, beds, the stepped passage. Less than 0 inside, 6 and more far from all
static func cart_room(p: Vector2) -> float:
	if not has(p):
		return 100.0
	var c := _cells(p, _info.carts)
	var i := int(c.x)
	var j := i + int(c.y)
	var d := (lerpf(lerpf(_carts[i], _carts[i + 1], c.z), lerpf(_carts[j], _carts[j + 1], c.z), c.w) - 128.0) * 0.05
	return d if d < 6.0 else 100.0


## 0: in the wood, 1: in open land
static func open_at(p: Vector2) -> float:
	return smoothstep(OPENS.x, OPENS.y, p.x) if has(p) else 0.0


## whether this is in one of the houses, under its roof
static func indoors(p: Vector3) -> bool:
	if not has(Vector2(p.x, p.z)):
		return false
	for r: Array in _rooms:
		var q: Vector3 = r[0] * p
		if absf(q.x) < r[1].x and absf(q.z) < r[1].y and q.y > -0.5 and q.y < 5.5:
			return true
	return false


static func _cells(p: Vector2, t: Dictionary) -> Vector4:
	var u := clampf((p.x - t.x) / t.cell, 0.0, t.wide - 1.001)
	var w := clampf((p.y - t.z) / t.cell, 0.0, t.long - 1.001)
	return Vector4(int(w) * int(t.wide) + int(u), int(t.wide), fposmod(u, 1.0), fposmod(w, 1.0))


## up to the line where the two lands meet it is as high as the camp says, for up to there one sees the camp's ground
static func high(p: Vector2) -> float:
	var past := ahead(p) - float(_info.seam)
	if past < -0.5:
		return Clearing._look(p, false)
	return lerpf(Clearing._look(p, false), _high(p), clampf(past + 0.5, 0.0, 1.0)) if past < 0.5 else _high(p)


static func _high(p: Vector2) -> float:
	var c := _cells(p, info().ground)
	var i := int(c.x)
	var j := i + int(c.y)
	return lerpf(lerpf(_mm.decode_s16(i * 2), _mm.decode_s16(i * 2 + 2), c.z), lerpf(_mm.decode_s16(j * 2), _mm.decode_s16(j * 2 + 2), c.z), c.w) * 0.001


static func bed(p: Vector2) -> float:
	return high(p) - _deep(p)


static func _deep(p: Vector2) -> float:
	var c := _cells(p, info().ground)
	var i := int(c.x)
	var j := i + int(c.y)
	return lerpf(lerpf(_wet[i], _wet[i + 1], c.z), lerpf(_wet[j], _wet[j + 1], c.z), c.w) * 0.01


static func water_at(p: Vector2) -> float:
	return float(info().level) if _deep(p) > 0.01 else -INF


## the low walls and fences near here. `feet`: how high they are, upstairs other things are in the way
static func things(p: Vector2, feet := -INF) -> Array:
	info()
	var up := _upstairs(p, feet)
	if up:
		return up[3]
	return _near.get(Vector2i((p / Clearing.HASH).floor()), [])


## metres to the next place where no one may walk, minus if it is one
static func room_at(p: Vector2, feet := -INF) -> float:
	var up := _upstairs(p, feet)
	if up:
		var q: Vector3 = up[0] * Vector3(p.x, 0.0, p.y)
		var i: Array = up[2].inside
		return minf(minf(q.x - i[0], i[2] - q.x), minf(q.z - i[1], i[3] - q.z)) - Clearing.SHOULDER
	var c := _cells(p, info().walk)
	var i := int(c.x)
	var j := i + int(c.y)
	return lerpf(lerpf(_may.decode_s8(i), _may.decode_s8(i + 1), c.z), lerpf(_may.decode_s8(j), _may.decode_s8(j + 1), c.z), c.w) * float(info().walk.unit)
