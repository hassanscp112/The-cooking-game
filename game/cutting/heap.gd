class_name Heap
extends Node
## Many cut pieces carried at once: a pile on the flat of a knife, or in a hand. Nobody has to bring them one by one.
##
## A pile is the cargo of what the hand holds: the knife, or in an empty hand the first piece itself. Its pieces lie on each
## other in a mound and stay there however the hand turns, until they are tipped out. This knows nothing of mouse or fingers.
##
## Playing together: whoever piles things up tells the others which piece sits where; from then on it travels with the knife
## or the hand by itself and needs no more messages until it falls out.

const MOST := 60                          # pieces, so that a slow phone is not buried when they all fall into the pot
const ROOM := {knife = 1500.0e-6}          # cubic metres that stay up there: a whole piece of beef in slices
const HAND := 800.0e-6
const BIT := 45.0e-6                      # up to this size it is a loose bit, whatever it was
const CHUNK := 350.0e-6                 # and up to this if it was cut off something: a thick slice of beef
const STUB := 80.0e-6                    # and so much of the food itself still goes with its slices when they are chopped
const HOP := 0.15                         # seconds a piece takes to its place
const CELL := 0.008
const WIDE := 36

## no more pieces fit on it
func is_full(base: Item) -> bool:
	return base.cargo.size() >= MOST or piles.has(base.id) and piles[base.id].full > float(ROOM.get(base.kind, HAND)) * 0.97


class Pile:
	var base: Item
	var frame: Transform3D                 # the flat place it stands on, in the base's own space: y up, z along the blade
	var reach: Vector2                     # how far from the middle a piece may lie: across, along
	var high := PackedFloat32Array()       # a rough map of how high it is by now
	var full := 0.0                        # cubic metres
	var card := {}                         # the base's own card, to give back
	var all: Array[Item] = []              # everything on it

var kitchen: Kitchen
var piles := {}                            # number of the base -> Pile, only mine
var last_pot: Item                         # where I tipped the last ones, and when: the next ones most likely belong there too
var last_at := -1000000
var _hops := {}                            # number of a piece -> [from, to, seconds]
var _new := {}                             # number of the base -> pieces the others have not heard of
var _greet := 0.0
var _gone := []                            # what fell out in this frame
var _rng := RandomNumberGenerator.new()


## wide enough for pieces, and open: no kettle, no bottle, no pot with its lid on
static func pot(v: Item) -> bool:
	return v.is_vessel() and v.round_part() > 0.06 and not v.has_meta("shut")


## A tray that stands there for what is cut: whatever is swept, tipped or shaken into a pot goes onto this one as well
static func takes(v: Item) -> bool:
	return v != null and v.card.has("takes") and v.global_basis.y.y > 0.95


## a pot or such a tray, that nobody has in their hands. The tray in your own left hand too
static func goal(v: Item) -> bool:
	return v != null and (pot(v) or takes(v)) and (v.holders.is_empty() or in_hand(v)) and v.inside == null and v.carrier == null


## the tray that you carry in your left hand yourself: what goes onto it is in your hand from then on
static func in_hand(v: Item) -> bool:
	return v != null and v.card.has("left") and v.holders.size() == 1 and v.holders[0].cook == v.kitchen.my_cook()


## does this thing lie on that tray?
static func lies_on(o: Item, v: Item) -> bool:
	var p := v.global_transform.affine_inverse() * o.global_position
	var t: Vector3 = v.card.tray
	return absf(p.x) < t.x + 0.012 and absf(p.z) < t.z + 0.012 and p.y > 0.0 and p.y < float(v.card.get("heaped", 0.06)) + t.y


## the tray that takes things under this place, or null
func tray_at(p: Vector3) -> Item:
	for v in kitchen.items:
		if v.card.has("takes") and goal(v):
			var q := v.global_transform.affine_inverse() * p
			if absf(q.x) < 0.19 and absf(q.z) < 0.19 and q.y > -0.02 and q.y < 0.40:
				return v
	return null


func used(v: Item) -> void:
	last_pot = v
	last_at = Time.get_ticks_msec()


func just_used(v: Item) -> bool:
	return is_instance_valid(last_pot) and v == last_pot and Time.get_ticks_msec() - last_at < 180000


# ---------------------------------------------------------------- what can lie in a pile

## something cut that is small enough to be swept up with others, and lies there loose
func loose(it: Item) -> bool:
	var o := it as Food
	return o != null and o.holders.is_empty() and o.inside == null and o.carrier == null and bit(o)


## the same, without asking where it is. What is still being cut keeps the number of the whole vegetable
func bit(o: Food) -> bool:
	return o.seeds or o.cuts + int(o.root != o.id) > 0 and (o.volume() <= BIT or o.root != o.id and o.volume() <= CHUNK)


## so thin or small that nobody would think of slicing it any further
func slice(o: Food) -> bool:
	return bit(o) and (o.volume() <= BIT or o.thin() < 0.026) and not whole(o)


## a loose bit that no blade goes through: an empty peel, single seeds
func whole(o: Food) -> bool:
	return o.seeds or o.traits.get("never", false)


## what is left of a food when the rest of it is in slices: too thick for one, too little to go on slicing. It is chopped with them
func stub(o: Food) -> bool:
	return o.cuts > 0 and o.root == o.id and o.volume() <= STUB and o.holders.is_empty() and o.inside == null and o.carrier == null


## the nearest loose piece around a place, seen from above. Not one that swims in a pot
func near(p: Vector3, far: float) -> Food:
	var best: Food = null
	for it in kitchen.items:
		if it is Food and absf(it.global_position.y - p.y) < 0.12 and loose(it):
			var d: float = Vector2(it.global_position.x - p.x, it.global_position.z - p.z).length() - it.reach() * 0.75
			if d < far:
				far = d
				best = it
	return best if best and kitchen.vessel_at(best.global_position, best) == null else null


## is there a loose piece that is an empty peel, or that isn't
func any_near(p: Vector3, far: float, husk: bool) -> bool:
	return kitchen.items.any(func(it: Item) -> bool: return it is Food and it.traits.get("husk", false) == husk and absf(it.global_position.y - p.y) < 0.12 and loose(it) \
			and Vector2(it.global_position.x - p.x, it.global_position.z - p.z).length() - it.reach() * 0.75 < far)


func loaded(it: Item) -> bool:
	return it != null and piles.has(it.id) and not it.cargo.is_empty()


# ---------------------------------------------------------------- piling up

func _pile(base: Item) -> Pile:
	if piles.has(base.id):
		return piles[base.id]
	var p := Pile.new()
	p.base = base
	p.high.resize(WIDE * WIDE)
	if base is Food:                                          # in the hollow of a hand, around the first piece: it lies there on its flat side, and the others on it like it
		var h: Vector3 = base._half
		var up := h.min_axis_index()
		var long := h.max_axis_index()
		if long == up:
			long = (up + 1) % 3
		var y := _axis(base._turn, up)
		if (base.global_basis * y).y < 0.0:
			y = -y
		var z := _axis(base._turn, long)
		var lies := Basis(y.cross(z), y, z).orthonormalized()
		p.frame = Transform3D(lies, base.heart() - y * h[up])
		p.reach = Vector2(0.034, 0.038)
		_raise(p, Vector2.ZERO, Vector2(h[3 - up - long], h[long]).max(Vector2.ONE * 0.012), 0.0, 0.0, h[up] * 2.0)
		p.full = base.volume()
		p.card = base.card
		base.card = base.card.duplicate()
		base.card.carry = lies.inverse().get_euler() * 180.0 / PI
	else:                                                     # on the flat of the blade: its side is up
		var s: Dictionary = base.card.solid[0]
		var h: Vector3 = s.half
		p.frame = Transform3D(Basis(Vector3.DOWN, Vector3.RIGHT, Vector3.BACK), (s.box as Vector3) + Vector3(h.x + 0.001, 0, 0.008))      # a little nearer to the handle: the tip is narrow
		p.reach = Vector2(h.y * 0.55, h.z * 0.86)
		p.card = base.card
		base.card = base.card.duplicate()
		base.card.carry = Vector3(5, 0, 90)                    # from now on it is carried flat
	base.piled = true
	piles[base.id] = p
	return p


## Onto the pile with it. False: there is no more room, or it isn't mine to take
func add(base: Item, o: Food) -> bool:
	var off := o.inside if in_hand(o.inside) else null       # off the tray in your left hand
	if o == base or not (loose(o) or stub(o) or off and bit(o)) or base.cargo.size() >= MOST:
		return false
	var p := _pile(base)
	var room: float = ROOM.get(base.kind, HAND)
	if p.full > 0.0 and p.full + o.volume() > room:
		return false
	p.full += o.volume()
	if off:
		off.cargo.erase(o)
	o.set_boss(kitchen.me())
	if o.ops and Mincer.last_of(o) < 2:                       # swept up, its chips don't stay in order
		kitchen.get_node("Cuts").mincer.loosen([o] as Array[Food], 1.1)
	var from := base.global_transform.affine_inverse() * o.global_transform
	base.cargo.append(o)
	o.inside = base
	o._slid = 0.0
	o._slide = 0.0
	o.seat = from
	o.settle()
	p.all.append(o)
	var to := _place(p, o)
	_hops[o.id] = [from, to, 0.0]
	_new.get_or_add(base.id, []).append(o)
	Sfx.play("soft", o.global_position, 0.22, _rng.randf_range(0.95, 1.25))
	return true


## how it lies on its flat side, turned the way it is turned now
static func _flat_down(o: Item) -> Basis:
	if not o is Food:
		return Basis(Vector3.UP, o.global_rotation.y)
	var f: Food = o
	var up := f.global_basis * _axis(f._turn, f._half.min_axis_index())
	up = -up if up.y < 0.0 else up
	var axis := up.cross(Vector3.UP)
	return (Basis(axis.normalized(), up.angle_to(Vector3.UP)) * f.global_basis).orthonormalized() if axis.length() > 0.001 else f.global_basis.orthonormalized()


## the lowest free place near the middle
func _place(p: Pile, o: Food) -> Transform3D:
	# its thinnest side up, its longest along the blade, and nothing quite straight
	var h: Vector3 = o._half
	var up := h.min_axis_index()
	var long := h.max_axis_index()
	if long == up:
		long = (up + 1) % 3
	var third := 3 - up - long
	var neat := p.base is Food                               # a few pieces in a hand lie the same way: they never stand across each other
	var yaw := (0.22 if neat else 0.5) * _rng.randf_range(-1.0, 1.0) if h[long] > h[third] * 1.3 else _rng.randf_range(-PI, PI)
	var half := Vector2(h[third], h[long])
	var room := Vector2(maxf(0.004, p.reach.x - half.x * 0.25), maxf(0.006, p.reach.y - half.length() * 0.95)) if p.base.kind == "knife" \
		else Vector2(maxf(0.004, p.reach.x - half.x * 0.25), maxf(0.006, p.reach.y - half.y * 0.55))
	var least := INF
	var at := Vector2.ZERO
	var base_y := 0.0
	for k in 14:
		var c := Vector2(_rng.randfn(0.0, 0.5), _rng.randfn(0.0, 0.5)).limit_length(1.0) * room
		var y := _height(p, c, half, yaw)
		var cost := y + (c / room).length() * 0.010
		if cost < least:
			least = cost
			at = c
			base_y = y
	_raise(p, at, half, yaw, base_y, h[up] * 2.0)
	var own := Basis()                                       # the piece's box: up, along and across, in its own space
	var b := Basis(_axis(o._turn, third), _axis(o._turn, up), _axis(o._turn, long))
	if b.determinant() < 0.0:
		b.x = -b.x
	own = b.orthonormalized().inverse()
	var lean := minf(0.30, 0.012 / maxf(half.y, 0.01) + base_y * 2.0) * (0.25 if neat else 1.0)
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, _rng.randfn(0.0, lean)) * Basis(Vector3.BACK, _rng.randfn(0.0, lean))
	return p.frame * Transform3D(turn * own, Vector3(at.x, base_y + h[up], at.y)).orthonormalized()


static func _axis(b: Basis, i: int) -> Vector3:
	return b.x if i == 0 else b.y if i == 1 else b.z


func _height(p: Pile, c: Vector2, half: Vector2, yaw: float) -> float:
	var most := 0.0
	var all := 0.0
	var n := 0
	var s := sin(yaw)
	var k := cos(yaw)
	for i in 13:                                              # its middle and two rings
		var a := TAU * i / 6.0 + (0.5 if i > 6 else 0.0)
		var r := 0.0 if i == 0 else 0.5 if i < 7 else 0.85
		var q := Vector2(cos(a) * half.x, sin(a) * half.y) * r
		var y := p.high[_cell(c + Vector2(q.x * k + q.y * s, q.y * k - q.x * s))]
		most = maxf(most, y)
		all += y
		n += 1
	return lerpf(all / n, most, 0.62)


static func _cell(q: Vector2) -> int:
	return clampi(int(q.x / CELL + WIDE * 0.5), 0, WIDE - 1) + WIDE * clampi(int(q.y / CELL + WIDE * 0.5), 0, WIDE - 1)


func _raise(p: Pile, c: Vector2, half: Vector2, yaw: float, from: float, thick: float) -> void:
	var s := sin(yaw)
	var k := cos(yaw)
	var big := half.length()
	var lo := Vector2i(((c - Vector2.ONE * big) / CELL).floor()) + Vector2i.ONE * WIDE / 2
	var hi := Vector2i(((c + Vector2.ONE * big) / CELL).ceil()) + Vector2i.ONE * WIDE / 2
	for z in range(maxi(0, lo.y), mini(WIDE, hi.y + 1)):
		for x in range(maxi(0, lo.x), mini(WIDE, hi.x + 1)):
			var d := (Vector2(x, z) + Vector2.ONE * (0.5 - WIDE * 0.5)) * CELL - c
			var q := Vector2(d.x * k - d.y * s, d.x * s + d.y * k) / half
			var r := q.length_squared()
			if r < 1.0:
				p.high[x + WIDE * z] = maxf(p.high[x + WIDE * z], from + thick * (1.0 - 0.25 * r))


# ---------------------------------------------------------------- falling out

## it leaves the pile from where it is, this fast. `into`: the pot it is meant for, or null
func drop(o: Item, v: Vector3, into: Item) -> void:
	var base := o.inside
	if in_hand(into):                                          # nothing falls onto a tray that you hold: it lies there and goes with it
		if base and piles.has(base.id):
			piles[base.id].all.erase(o)
		_hops.erase(o.id)
		var p := o.global_position + v * 0.12
		lay(into, o, seat_on(into, o, into.global_basis.inverse() * _flat_down(o), p))
		return
	if base:
		base.cargo.erase(o)
		if piles.has(base.id):
			piles[base.id].all.erase(o)
	_hops.erase(o.id)
	o.inside = null
	o.settle()
	o.reset_physics_interpolation()
	o.linear_velocity = v
	o.angular_velocity = Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * (2.5 if into else 1.2)
	o._last_v = v
	o.quiet = 0.0
	kitchen._still[o.id] = false
	_gone.append([o.id, o.global_transform, v])
	kitchen.left.emit(o, base, into)


func _ready() -> void:
	kitchen.cooks_changed.connect(func() -> void: _greet = 1.0)


func _process(dt: float) -> void:
	if _greet > 0.0:
		_greet -= dt
		if _greet <= 0.0:                                     # somebody came in while I was piling things up: say it all once more
			for id: int in piles:
				_new[id] = piles[id].base.cargo.duplicate() if is_instance_valid(piles[id].base) else []
	for id: int in _hops.keys():
		var o := kitchen.thing(id)
		var h: Array = _hops[id]
		if o == null or o.inside == null and o.carrier == null:
			_hops.erase(id)
			continue
		h[2] += dt / HOP
		var s := smoothstep(0.0, 1.0, minf(1.0, h[2]))
		o.seat = (h[0] as Transform3D).interpolate_with(h[1], s)
		var base := o.inside if o.inside else o.carrier
		o.seat.origin += base.global_basis.inverse() * Vector3.UP * (float(h[3]) if h.size() > 3 else 0.05) * 4.0 * s * (1.0 - s)
		if h[2] >= 1.0:
			_hops.erase(id)
	for id: int in piles.keys():
		var p: Pile = piles[id]
		if not is_instance_valid(p.base) or p.base.holders.is_empty() or not p.base.mine() or p.base.cargo.is_empty():
			_end(id)
	_tell()


## Onto the tray in your left hand, from where it is now to `seat` (seen from the tray). What lies in it comes along. `arc`: so high it goes over things
func lay(tray: Item, o: Item, seat: Transform3D, with: Array[Item] = [], arc := 0.05) -> void:
	var inv := tray.global_transform.affine_inverse()
	var on := seat * (inv * o.global_transform).affine_inverse()
	for q: Item in [o] + with:
		var from := inv * q.global_transform
		if q.inside:
			q.inside.cargo.erase(q)
		q.set_boss(kitchen.me())
		tray.cargo.append(q)
		q.inside = tray
		q._slid = 0.0
		q._slide = 0.0
		q.seat = from
		q.settle()
		var to := (on * from).orthonormalized()
		if from.origin.distance_to(to.origin) < 0.01:            # a hand has laid it there
			q.seat = to
		else:
			_hops[q.id] = [from, to, 0.0, arc]
		_new.get_or_add(tray.id, []).append(q)
	Sfx.play("soft" if o is Food else o.card.sound, o.global_position, 0.25, _rng.randf_range(0.95, 1.2))


## Where this thing lies on a tray, seen from the tray: turned like `b` (seen from it too), near to `p` (in the world), where the wood is free. Is there no
## such place, then on top of what is lowest
static func seat_on(tray: Item, o: Item, b: Basis, p: Vector3) -> Transform3D:
	var t: Vector3 = tray.card.tray
	var own := _box(o, Transform3D(b, Vector3.ZERO))
	var there: Array[AABB] = []
	for q in tray.cargo:
		if q != o:
			there.append(_box(q, q.seat).grow(-0.003))
	var want := tray.global_transform.affine_inverse() * p
	var c := own.get_center()
	var room := Vector2(maxf(0.0, t.x - own.size.x * 0.5), maxf(0.0, t.z - own.size.z * 0.5))
	var least := INF
	var at := Vector2.ZERO
	var high := 0.0
	for k in 70:
		var q := (Vector2(want.x, want.z) + Vector2.from_angle(k * 2.39996) * 0.024 * sqrt(k)).clamp(-room, room)
		var y := t.y
		for a in there:
			if absf(a.get_center().x - q.x) < (a.size.x + own.size.x) * 0.5 and absf(a.get_center().z - q.y) < (a.size.z + own.size.z) * 0.5:
				y = maxf(y, a.end.y)
		var cost := (y - t.y) * 6.0 + q.distance_to(Vector2(want.x, want.z))
		if cost < least:
			least = cost
			at = q
			high = y
	return Transform3D(b, Vector3(at.x - c.x, high - own.position.y + 0.0005, at.y - c.z))


static func _box(o: Item, t: Transform3D) -> AABB:
	if o is Food:                                             # its card tells how it grew, not what is left of it
		var out := AABB(t * (o as Food)._pts[0], Vector3.ZERO)
		for q: Vector3 in (o as Food)._pts:
			out = out.expand(t * q)
		return out
	return t * o.skin.mesh.get_aabb() if o.skin and o.skin.mesh else t * AABB(Vector3(-0.03, 0, -0.03), Vector3(0.06, 0.05, 0.06))


## the knife is a knife again
func _end(id: int) -> void:
	var p: Pile = piles[id]
	piles.erase(id)
	if is_instance_valid(p.base):
		p.base.piled = false
		if p.card:
			p.base.card = p.card
	for o in p.all:                                           # let go of all at once: they lie where they were
		if is_instance_valid(o) and o.mine() and o.inside == null and o.holders.is_empty():
			o.quiet = 0.0
			kitchen._still[o.id] = false
			_gone.append([o.id, o.global_transform, Vector3.ZERO])


# ---------------------------------------------------------------- telling the others

func _tell() -> void:
	var there := kitchen.linked() and not kitchen.multiplayer.get_peers().is_empty()
	for id: int in _new:
		var ids := PackedInt32Array()
		var seats: Array[Transform3D] = []
		for o: Variant in _new[id]:
			if is_instance_valid(o) and o.inside:
				ids.append(o.id)
				seats.append(_hops[o.id][1] if _hops.has(o.id) else o.seat)
		if there and ids:
			_hear_pile.rpc(id, ids, seats)
	_new.clear()
	if there and _gone:
		_hear_gone.rpc(_gone)
	_gone = []


@rpc("any_peer", "reliable")
func _hear_pile(base_id: int, ids: PackedInt32Array, seats: Array[Transform3D]) -> void:
	var who := multiplayer.get_remote_sender_id()
	var base := kitchen.thing(base_id)
	if base == null or not kitchen.cooks.has(who) or ids.size() != seats.size() or ids.size() > MOST:
		return
	for i in ids.size():
		var o := kitchen.thing(ids[i])
		if o == null or o == base or not seats[i].is_finite() or o.holders:
			continue
		var other := o.inside if o.inside else o.carrier
		if other == base and o.seat.origin.distance_to(seats[i].origin) < 0.004:      # I know
			continue
		if other and other != base and other.holders and o.boss < who:      # two hands at the same piece: everybody lets the same one have it
			continue
		if o.inside:
			o.inside.cargo.erase(o)
			o.inside = null
		if kitchen.host() and o.boss != who:                     # I gave it to somebody a moment ago, and that is still on its way to them: this comes after it
			kitchen._say_boss.rpc(o.id, who)
		o.set_boss(who)
		o.ride(base)
		_hops[o.id] = [o.seat, seats[i], 0.0]


@rpc("any_peer", "reliable")
func _hear_gone(what: Array) -> void:
	var who := multiplayer.get_remote_sender_id()
	for w: Variant in what:
		if not (w is Array) or w.size() != 3 or not (w[0] is int and w[1] is Transform3D and w[2] is Vector3) or not w[1].is_finite() or not w[2].is_finite():
			return
		var o := kitchen.thing(w[0])
		if o and o.boss == who:
			_hops.erase(o.id)
			o.ride(null)
			o.global_transform = (w[1] as Transform3D).orthonormalized()
			o.reset_physics_interpolation()
			o.hear(w[1], w[2])
