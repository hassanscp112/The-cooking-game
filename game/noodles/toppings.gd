class_name Toppings
extends Node
## What lies on top of the noodles in a bowl: slices, half an egg, leaves. Each stays just where a cook laid it, leans on what is
## under it or on the bowl's wall, and is carried along with the bowl. No physics: nothing slides off by itself.

const WIDEST := 0.13             # a bowl, not a pot: in a pot everything swims
const SINK := 0.0035             # so deep a thing settles into the noodles
const FALL := 0.16               # seconds until it lies there

class Laid:
	var v := 0                     # number of the bowl
	var at := Transform3D()        # its box in the bowl's own space: middle, x across, y up, z along
	var half := Vector3.ZERO       # half the size of that box
	var own := Transform3D()       # from its box to its own zero
	var crest := 0.0               # how high the noodles were then: it goes up and down with them
	var from := Transform3D()      # where it came from, in the bowl's space
	var t := 0.0

var kitchen: Kitchen
var noodles: Noodles
var laid := {}                   # number of the thing -> Laid


## can one lay things in this?
func takes(v: Item) -> bool:
	return v != null and v.round_part() < WIDEST and v.is_vessel() and noodles.in_it(v) != null


## and is this something to lay there?
func fits(v: Item, it: Item) -> bool:
	if not it.card.get("food", false) or it is Dough or it is NoodleBundle or it.card.has("bulk") or it.is_vessel():
		return false
	var h: Vector3 = box_of(it)[0]
	return maxf(h.x, maxf(h.y, h.z)) < v.round_part() * 1.05


# ---------------------------------------------------------------- how a thing lies

## its box, thinnest side up, the flat face of a half on top: [half its size, from its box to its own zero]
static func box_of(it: Item) -> Array:
	var half: Vector3
	var turn := Basis()
	var mid := Vector3.ZERO
	if it is Food:
		half = it._half
		turn = it._turn
		mid = it.heart()
		if it.is_heap():
			var hb := Basis(turn.x, turn.y, turn.x.cross(turn.y)).orthonormalized()
			return [Vector3(half.x, half.y, half.z), Transform3D(hb, mid).affine_inverse()]
	elif it.has_method("box"):
		var b: Array = it.call("box")
		half = b[0]
		return [half, (b[1] as Transform3D).affine_inverse() if b[1] is Transform3D else Transform3D((b[1] as Basis).inverse())]
	else:
		var a := it.skin.transform * it.skin.mesh.get_aabb()
		half = a.size * 0.5
		mid = a.get_center()
	var up := half.min_axis_index()
	var long := half.max_axis_index()
	if long == up:
		long = (up + 1) % 3
	var third := 3 - up - long
	var y := Heap._axis(turn, up)
	if it is Food:
		var c := mid
		for i in 3:                                           # the middle of its box, not of its weight
			mid += Heap._axis(turn, i) * _middle(it._pts, Heap._axis(turn, i), c)
		if _wide_below(it._pts, y):
			y = -y
	var z := Heap._axis(turn, long)
	var b := Basis(y.cross(z), y, z).orthonormalized()
	return [Vector3(half[third], half[up], half[long]), Transform3D(b, mid).affine_inverse()]


static func _middle(pts: PackedVector3Array, way: Vector3, from: Vector3) -> float:
	var lo := INF
	var hi := -INF
	for q in pts:
		var d := (q - from).dot(way)
		lo = minf(lo, d)
		hi = maxf(hi, d)
	return (lo + hi) * 0.5 if pts else 0.0


## half an egg, half an onion: is its wide flat face on the other side than `y`?
static func _wide_below(pts: PackedVector3Array, y: Vector3) -> bool:
	var lo := INF
	var hi := -INF
	var c := Vector3.ZERO
	for q in pts:
		lo = minf(lo, q.dot(y))
		hi = maxf(hi, q.dot(y))
		c += q / pts.size()
	var up := 0.0
	var down := 0.0
	for q in pts:
		var d := q - c
		var r := (d - y * d.dot(y)).length()
		if q.dot(y) > lerpf(lo, hi, 0.88):
			up = maxf(up, r)
		elif q.dot(y) < lerpf(lo, hi, 0.12):
			down = maxf(down, r)
	return down > up * 1.25


# ---------------------------------------------------------------- how high it is there

## the top of the noodles at a place in the bowl, or of the broth if that is higher, or the bowl's wall
func ground(v: Item, p: Vector2) -> float:
	var b := noodles.in_it(v)
	var h := Hollow.of(v)
	var r := p.length()
	var y := -INF
	if b:
		y = b.crest(r)
	if h:
		if r > h.brim.x:
			return h.brim.y
		var w := h.wall
		for i in range(1, w.size()):
			if r > float(w[i - 1][0]) and r <= float(w[i][0]):
				y = maxf(y, lerpf(w[i - 1][1], w[i][1], (r - float(w[i - 1][0])) / maxf(0.0001, float(w[i][0]) - float(w[i - 1][0]))))
	return y


## and with what lies there already. `but`: not this one
func top(v: Item, p: Vector2, but := -1) -> float:
	var y := ground(v, p)
	for id: int in laid:
		var l: Laid = laid[id]
		if l.v != v.id or id == but:
			continue
		var n := l.at.basis.y
		if n.y < 0.2:
			continue
		var d := Vector3(p.x - l.at.origin.x, 0, p.y - l.at.origin.z)
		d.y = -(d.x * n.x + d.z * n.z) / n.y                    # on its middle plane
		var q := Vector2(d.dot(l.at.basis.x) / maxf(l.half.x, 0.001), d.dot(l.at.basis.z) / maxf(l.half.z, 0.001))
		var far := q.length_squared()
		if far < 1.0:
			y = maxf(y, l.at.origin.y + _up(l, v) + d.y + l.half.y * (1.0 - 0.3 * far))
	return y


func _up(l: Laid, v: Item) -> float:
	var b := noodles.in_it(v)
	return b.crest(0.0) - l.crest if b else 0.0


## Where it comes to lie over this place: in the bowl's own space, for its box. `yaw`: which way its long side points
func place_for(v: Item, it: Item, p: Vector2, yaw: float, half: Vector3) -> Transform3D:
	var h := Hollow.of(v)
	var room := (h.brim.x if h else v.round_part()) - minf(half.x, half.z) * 0.75
	p = p.limit_length(maxf(0.0, room))
	var x := Vector2(cos(yaw), -sin(yaw))                    # across, seen from above: x and z
	var z := Vector2(sin(yaw), cos(yaw))
	# what is under it: a plane through it, as a stiff thing would find it
	var sum := 0.0
	var mx := 0.0
	var mz := 0.0
	var qx := 0.0
	var qz := 0.0
	var n := 0
	var spots := []
	for i in 5:
		for k in 5:
			var u := Vector2(i - 2, k - 2) * 0.46
			if u.length() > 1.0:
				continue
			var s := Vector2(u.x * half.x, u.y * half.z)
			var y := top(v, p + x * s.x + z * s.y, it.id)
			spots.append(Vector3(s.x, y, s.y))
			sum += y
			mx += s.x * y
			mz += s.y * y
			qx += s.x * s.x
			qz += s.y * s.y
			n += 1
	var mean := sum / n
	var slope := Vector2(mx / maxf(qx, 1e-9), mz / maxf(qz, 1e-9)).limit_length(0.62)
	var most := -INF
	for s: Vector3 in spots:
		most = maxf(most, s.y - mean - slope.x * s.x - slope.y * s.z)
	var bx := Vector3(x.x, slope.x, x.y).normalized()
	var bz := Vector3(z.x, slope.y, z.y).normalized()
	var by := bz.cross(bx).normalized()
	bx = by.cross(bz).normalized()
	return Transform3D(Basis(bx, by, bz), Vector3(p.x, mean + minf(most, 0.012) - SINK, p.y) + by * half.y)


# ---------------------------------------------------------------- laying it down, the same for everybody

## `at`: from place_for
func lay(it: Item, v: Item, at: Transform3D) -> void:
	for h in it.holders.duplicate():
		kitchen._unhold(h.cook.peer, h.number)
	if it.inside:
		it.inside.cargo.erase(it)
	it.ride(null)
	var l := Laid.new()
	var b := box_of(it)
	l.v = v.id
	l.at = at
	l.half = b[0]
	l.own = b[1]
	var crest := noodles.in_it(v)
	l.crest = crest.crest(0.0) if crest else at.origin.y
	l.from = v.global_transform.affine_inverse() * it.global_transform
	laid[it.id] = l
	it.inside = v
	it.afloat = true
	it.settle()
	if it.has_method("set_wet"):
		it.call("set_wet", true)


## it is a loose thing again
func loose(id: int) -> void:
	laid.erase(id)
	var o := kitchen.thing(id)
	if o and o.afloat:
		o.afloat = false
		o.inside = null
		o.settle()
		o.reset_physics_interpolation()


## everything that lies in this bowl, the first one first
func on(v: Item) -> Array[Item]:
	var out: Array[Item] = []
	for id: int in laid:
		if laid[id].v == v.id and kitchen.thing(id):
			out.append(kitchen.thing(id))
	return out


func _process(dt: float) -> void:
	if _late:
		_catch_up(dt)
	for id: int in laid.keys():
		var l: Laid = laid[id]
		var o := kitchen.thing(id)
		var v := kitchen.thing(l.v)
		if o == null:
			laid.erase(id)
			continue
		if v == null or not o.holders.is_empty() or o.inside != v or not o.afloat:      # taken out again, or its bowl is gone
			if o.inside == v and v:
				o.inside = null
			o.afloat = false
			o.settle()
			laid.erase(id)
			continue
		var at := v.drawn()
		if at.basis.y.y < 0.35:                               # tipped over
			loose(id)
			continue
		var to := l.at
		to.origin.y += _up(l, v)
		to = to * l.own
		if l.t < 1.0:
			l.t = minf(1.0, l.t + dt / FALL)
			var far := l.from.origin.distance_to(to.origin)
			var s := l.t * l.t * (3.0 - 2.0 * l.t)
			var way := l.from.orthonormalized().interpolate_with(to, s)
			way.origin.y += 4.0 * s * (1.0 - s) * minf(far * 0.25, 0.05)
			to = way
			if l.t >= 1.0:
				_lands(o, v)
		o.global_transform = (at * to).orthonormalized()


func _lands(o: Item, v: Item) -> void:
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	Sfx.play("soft", o.global_position, clampf(0.18 + o.mass * 2.0, 0.2, 0.5), randf_range(0.9, 1.15))
	if soups and soups.wet(v):
		Sfx.play("plop", o.global_position, clampf(0.08 + o.mass * 1.5, 0.1, 0.35), 1.25)
	var b := noodles.in_it(v)
	if b:
		b.nudge(o.mass)


## what falls into the bowl or is tipped into it lies on the noodles too. Whoever moves the piece says so
func _physics_process(_dt: float) -> void:
	if Engine.get_physics_frames() % 2:
		return
	for b in kitchen.items:
		if not b is NoodleBundle or b.on == 0:
			continue
		var v := kitchen.thing(b.on)
		if not takes(v):
			continue
		var inv := v.global_transform.affine_inverse()
		for o in kitchen.items:
			if o.freeze or o.inside or o.carrier or o.holders or o.afloat or not o.mine() or not o.card.get("food", false):
				continue
			var p := inv * o.global_position
			if p.y > v.card.solid[0].wall[-1][1] + 0.05 or p.y < -0.01 or Vector2(p.x, p.z).length() > float(v.card.solid[0].wall[-1][0]) or o.linear_velocity.y > 0.3:
				continue
			if not fits(v, o):
				continue
			var half: Vector3 = box_of(o)[0]
			if p.y - half.y < top(v, Vector2(p.x, p.z)) + 0.008:
				var f := inv.basis * o.global_basis.z
				noodles.say("top", [o.id, v.id, place_for(v, o, Vector2(p.x, p.z), atan2(f.x, f.z), half)])


# ---------------------------------------------------------------- for a friend who comes late

func pack() -> Array:
	var out := []
	for id: int in laid:
		out.append([id, laid[id].v, laid[id].at, laid[id].crest])
	return out


func unpack(all: Array) -> void:
	_late = all.duplicate()
	_wait = 6.0


var _late := []                  # what a friend told me and isn't there yet: cut pieces come later than the rest
var _wait := 0.0


func _catch_up(dt: float) -> void:
	_wait -= dt
	for w: Array in _late.duplicate():
		var o := kitchen.thing(w[0])
		var v := kitchen.thing(w[1])
		if o and takes(v):
			_late.erase(w)
			lay(o, v, w[2])
			laid[w[0]].t = 1.0
			laid[w[0]].crest = w[3]
	if _wait <= 0.0:
		_late.clear()
