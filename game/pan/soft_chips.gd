class_name SoftChips
extends RefCounted
## The chips of chopped food as they lie in a pan. Fresh from the knife they have hard edges, and a pan full of them looks like wood shavings: heat and
## fat make every one soft and round. Each keeps its own size, its cut faces and what was skin.
##
## A chip is taken as the planes of its faces, and its surface is where their sum of high powers is one: flat in the middle of a face, round where two meet.

const SHARP := 4.4               # the power: higher is sharper
const JUICY := 2.4               # the same for what melts: a tomato has no corners once it is warm
const SAME := 0.90               # faces that lie closer together than this (a cosine) are one
const LONG := 1.15              # half as long as this many times its size at most: a long thin one is a splinter of wood
const FULL := 1.10               # round ones look smaller

static var _ball := []           # the corners of the triangles of a cube with four squares on each side, pressed into a ball


static func can(d: Dice) -> bool:
	return not d.leaves


static func _make_ball() -> void:
	for axis in 3:
		for s: float in [-1.0, 1.0]:
			for u in 2:
				for v in 2:
					var q: Array[Vector3] = []
					for c: Vector2 in [Vector2(u, v), Vector2(u + 1, v), Vector2(u + 1, v + 1), Vector2(u, v + 1)]:
						var k := Vector3.ZERO
						k[axis] = s
						k[(axis + 1) % 3] = c.x - 1.0
						k[(axis + 2) % 3] = c.y - 1.0
						q.append(k)
					# cut each square so that the corner of the cube keeps its edge
					var odd := (u + v) % 2 == 0
					for t: Array in ([[q[0], q[1], q[2]], [q[0], q[2], q[3]]] if odd else [[q[1], q[2], q[3]], [q[1], q[3], q[0]]]):
						var out: Vector3 = t[0] + t[1] + t[2]
						if (t[1] - t[0]).cross(t[2] - t[0]).dot(out) > 0.0:       # the engine turns triangles the other way round
							t.reverse()
						_ball.append_array(t)


## as Dice.arrays(), no more than `most` of them, a little bigger instead. UV.y of a cut face: 0 in its middle, 1 at its edge
static func arrays(d: Dice, most: int, peeled := false, sharp := SHARP) -> Array:
	if _ball.is_empty():
		_make_ball()
	var corners := _ball.size()
	var all := d.chips.size()
	var some := mini(all, most)
	var grown := pow(float(all) / some, 1.0 / 3.0) * FULL
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var who := PackedVector2Array()
	var place := PackedVector3Array()
	var single := PackedVector4Array()
	for a: Variant in [p, n, uv, who, place, single]:
		a.resize(some * corners)
	var back: Array[Transform3D] = []
	for t in d.lead:
		back.append(t.affine_inverse())
	var k := 0
	for j in some:
		var i := j * all / some
		var c := d.chips[i]
		var off := back[d.row[i]] * d.seats[i]
		var mid := off * c.middle
		var turn := Transform3D(off.basis.orthonormalized(), Vector3.ZERO)
		var ways := PackedVector3Array()                     # the planes: which way, over how far it is there
		var skins := PackedVector2Array()
		var wide := Vector3.ONE * 0.0005
		for q in c.p:
			wide = wide.max((q - c.middle).abs())
		var from := 0
		for f in c.f:
			var m := Vector3.ZERO
			for x in f:
				m += c.n[from + x]
			m = m.normalized()
			var h := maxf(m.dot(c.p[from] - c.middle), 0.0004)
			var old := -1
			for x in ways.size():
				if ways[x].normalized().dot(m) > SAME:
					old = x
			if old < 0:
				ways.append(m / h)
				skins.append(c.uv[from])
			elif h > 1.0 / ways[old].length():
				ways[old] = ways[old].normalized() / h
			from += f
		wide = wide.min(Vector3.ONE * pow(c.volume, 1.0 / 3.0) * LONG)
		for x in range(0, corners, 6):                       # one square of its surface: all skin, or all cut
			var look := Vector2(-1.0, 0.0)
			var best := 0.0
			var heart: Vector3 = (_ball[x] + _ball[x + 1] + _ball[x + 2] + _ball[x + 3] + _ball[x + 4] + _ball[x + 5]) * wide
			for w in ways.size():
				if ways[w].dot(heart) > best:
					best = ways[w].dot(heart)
					look = skins[w]
			for y in 6:
				var go: Vector3 = _ball[x + y] * wide
				var sum := 0.0
				var out := Vector3.ZERO
				for w in ways:
					var e := w.dot(go)
					if e > 0.0:
						var e5 := pow(e, sharp - 1.0)
						sum += e5 * e
						out += w * e5
				var at := (go / maxf(pow(sum, 1.0 / sharp), 0.0001)).clamp(-wide, wide)      # its middle may lie outside of a bent one
				p[k] = mid + turn * (at * grown)
				n[k] = turn * out.normalized()
				var b: Vector3 = _ball[x + y]
				uv[k] = look
				if peeled or look.x < -0.5:
					uv[k] = Vector2(-1.0, (absf(b.x) + absf(b.y) + absf(b.z) - 1.0) * 0.5)
				who[k] = Vector2(d.row[i], 0.0)
				place[k] = c.middle + at
				single[k] = Vector4(mid.x, mid.y, mid.z, j)
				k += 1
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = p
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = who
	a[Mesh.ARRAY_CUSTOM0] = place.to_byte_array().to_float32_array()
	a[Mesh.ARRAY_CUSTOM1] = single.to_byte_array().to_float32_array()
	return a
