class_name Roaster
extends Node
## Meat on the floor of the oven: whole birds, legs, shoulders, a slab of beef, a big fish or a pumpkin. The parts of an animal keep their crust (animals/crust.gd)
## and look at the oven's heat from every side by themselves; other food browns as a whole, as in a pan. The hand puts it in and takes it out, no peel:
## input/jobs/bake_by_hand.gd and oven_pot.gd. Every device cooks for itself, the host's numbers count.

const WIDE := 0.18               # half as wide as this it goes through the mouth
const HIGH := 0.235
const LONG := 0.30
const LEAST := 0.021             # half as long: a clove or a slice of carrot nobody finds again in there
const STEP := 0.12
const TELL := 0.25
const INWARDS := 1.35            # hot all round, and nothing carries the heat away: it gets done sooner than on the spit
const THICK := 0.075             # what is thicker than this gets done in the same time, as on the spit
const BROWNS := 0.24             # and browns so much slower than over open embers: first done, then brown
const COOKS := 1.5               # other food: so much sooner it is done
const TANS := 0.075              # and so much slower than in a pan it browns

var oven: Oven
var fries := 0.0                 # kilos that have a crust and are hot
var steams := 0.0
var burnt := 0.0
var _next := 0
var _last := {}                  # number of a piece -> when it was looked at last, seconds
var _now := 0.0
var _tell := 0.0
var _told := 0
var _loud := 0.0
var _drip := 0.0
var _count := 0.0
static var haste := 1.0          # for tests


# ------------------------------------------------------------ what goes in, and how it lies

## no bread, no pizza: something one roasts
static func takes(it: Item) -> bool:
	if it == null or Peel.carries(it) or it is Catch:
		return false
	if it is Animal:
		return not it.card.has("flat")
	return it is Food and it.on_body == null and it.dice == null and not it.is_heap()


## How it lies in there: {b: how it is turned, seen from the oven, its shank to the mouth; lo, hi: the box round it, from its own zero}
static func lies(it: Item) -> Dictionary:
	if it is Animal:
		var mid: Vector3 = it.card.solid[0].box
		var half := AnimalPots.half(it)
		if half.z <= WIDE:                                     # a bird lies across, its side to the mouth
			return {b = Basis(Vector3.UP, PI * 0.5), lo = Vector3(mid.z - half.z, -float(it.card.low), -mid.x - half.x), hi = Vector3(mid.z + half.z, mid.y + half.y, -mid.x + half.x)}
		return {b = Basis(), lo = Vector3(mid.x - half.x, -float(it.card.low), mid.z - half.z), hi = mid + half}
	var f := it as Food
	var b := Basis()
	if it.card.has("lay"):
		b = Basis.from_euler((it.card.lay as Vector3) * PI / 180.0)
	elif it is Limb or f.lump != Foods.whole(f.kind):        # a piece lies on its broad side, a cut face up if it has one there; a whole leg with its skin up
		var half: Vector3 = f.box()[0]
		var turn := (f.box()[1] as Basis).orthonormalized()
		var up := turn[half.min_axis_index()]
		var long := turn[half.max_axis_index()]
		if half.min_axis_index() == half.max_axis_index():
			long = turn[(half.min_axis_index() + 1) % 3]
		if it is Limb and ((it as Limb).cut_side().dot(up) < 0.0) != (f.lump == Foods.whole(f.kind)):
			up = -up
		b = Basis(up.cross(long), up, long).transposed()
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for p in f._pts:
		lo = lo.min(b * p)
		hi = hi.max(b * p)
	if not it is Limb and hi.y - lo.y > (hi.z - lo.z) * 1.3:  # what grows upright lies down
		b = Basis(Vector3.RIGHT, PI * 0.5) * b
		var stood := [lo, hi]
		lo = Vector3(stood[0].x, -stood[1].z, stood[0].y)
		hi = Vector3(stood[1].x, -stood[0].z, stood[1].y)
	if it.card.has("lay") and hi.x - lo.x > hi.z - lo.z:     # a side of ribs goes in lengthwise
		b = Basis(Vector3.UP, PI * 0.5) * b
		var was := [lo, hi]
		lo = Vector3(was[0].z, was[0].y, -was[1].x)
		hi = Vector3(was[1].z, was[1].y, -was[0].x)
	var l := {b = b, lo = lo, hi = hi}
	if size(l) == Vector2.ZERO:                              # too high for the mouth: over on its side
		var side := {b = Basis(Vector3.BACK, PI * 0.5) * b, lo = Vector3(-hi.y, lo.x, lo.z), hi = Vector3(-lo.y, hi.x, hi.z)}
		if size(side) != Vector2.ZERO:
			return side
	return l


## half as wide and half as long as it is from above, or nothing if it doesn't go through the mouth
static func size(l: Dictionary) -> Vector2:
	var s: Vector3 = (l.hi - l.lo) * 0.5
	return Vector2(s.x, s.z) if s.x <= WIDE and s.z <= LONG and s.y * 2.0 <= HIGH and s.z >= LEAST else Vector2.ZERO


## its outline on the floor, as Peel.print_of says it
static func print_of(it: Item) -> Array:
	if not takes(it):
		return Peel.print_of(it, it.global_transform)
	var l := lies(it)
	var s: Vector3 = (l.hi - l.lo) * 0.5
	var b: Basis = it.global_basis.orthonormalized() * (l.b as Basis).inverse()
	var c: Vector3 = it.global_position + b * ((l.hi + l.lo) * 0.5)
	return outline(Vector2(c.x, c.z), Vector2(b.z.x, b.z.z), Vector2(s.x, s.z))


static func outline(c: Vector2, way: Vector2, s: Vector2) -> Array:
	var r := minf(s.x, s.y)
	if s.x > s.y:
		way = Vector2(way.y, -way.x)
	var off := way.normalized() * absf(s.y - s.x)
	return [c - off, c + off, r]


## the nearest free place for it, from here: how it will lie there in the world, or null
func place_for(it: Item, near: Vector3) -> Variant:
	var l := lies(it)
	var s := size(l)
	if s == Vector2.ZERO:
		return null
	var room := oven.room
	var others := oven.lying().filter(func(o: Item) -> bool: return o != it).map(func(o: Item) -> Array: return print_of(o))
	for v in oven.standing():
		var c := Vector2(v.global_position.x, v.global_position.z)
		others.append([c, c, v.round_part()])
	var first := room.to_local(near)
	var way := Vector2(room.global_basis.z.x, room.global_basis.z.z)
	for by in Oven.around():
		var p := first + by
		p.x = clampf(p.x, minf(-0.09 + s.x, 0.12), maxf(0.40 - s.x, 0.12))
		p.z = clampf(p.z, -0.42 + s.y, maxf(0.40 - s.y, -0.42 + s.y))
		if Vector2(absf(p.x) + s.x * 0.7, absf(p.z) + s.y * 0.7).length() > 0.47:      # it is round in there
			continue
		var w := room.to_global(Vector3(p.x, 0, p.z))
		var mine := outline(Vector2(w.x, w.z), way, s)
		if others.all(func(o: Array) -> bool: return Peel.between(mine, o) > 0.004):
			var mid: Vector3 = (l.lo + l.hi) * 0.5
			return room.global_transform * Transform3D(l.b, Vector3(p.x - mid.x, 0.001 - l.lo.y, p.z - mid.z))
	return null


# ------------------------------------------------------------ the heat

var _lie := []                                              # what lies in there, as it was when it last looked
var _looked := 1.0


func _process(dt: float) -> void:
	_now += dt
	var pieces: Array[Food] = []
	_looked += dt
	if _looked > 0.1:                                        # everything in the kitchen is asked for that
		_looked = 0.0
		_lie = oven.lying()
	for it: Variant in _lie:
		if not is_instance_valid(it) or not it.shelved or it.carrier or it.inside:
			continue
		if it is Animal:
			pieces.append_array((it as Animal).here())
		elif takes(it):
			pieces.append(it as Food)
	for f: Variant in _in_bowls:
		if is_instance_valid(f) and f.holders.is_empty():
			pieces.append(f)
	_count += dt
	if _count > 0.4:
		_count = 0.0
		_in_bowls = in_bowls()
		_gratins(0.4 * haste)
		_sum(pieces)
	_sizzle(dt)
	for id: int in _last.keys():
		if not pieces.any(func(f: Food) -> bool: return f.id == id):
			_last.erase(id)
			var l := oven.kitchen.thing(id) as Limb
			if l:
				l.set_fire(0.0)
	if pieces.is_empty():
		return
	_next = (_next + 1) % pieces.size()
	var f := pieces[_next]
	var secs: float = _now - float(_last.get(f.id, _now - STEP))
	if secs >= STEP:
		_last[f.id] = _now
		bake(f, minf(secs, 1.0) * haste)
	_tell += dt
	if _tell > TELL and oven.kitchen.host() and oven.kitchen.linked() and not multiplayer.get_peers().is_empty():
		_tell = 0.0
		_told = (_told + 1) % pieces.size()
		var l := pieces[_told] as Limb
		if l and l.crust.touched:
			_say_crust.rpc(l.id, l.crust.pack(), l.seared)


## what lies in a bowl or on a plate that somebody has put in here bakes as well
func in_bowls() -> Array:
	var out := []
	for v in oven.standing():
		if not v.card.has("pool"):                           # a pan looks after its own
			for o in oven.kitchen.riders(v):
				if o is Food and not o is Animal:
					out.append(o)
	return out


## cheese, olives, corn that were strewn over it
func _gratins(secs: float) -> void:
	var all := Morsels.at(oven.kitchen)
	if all == null or not oven.kitchen.host():
		return
	for v in oven.standing():
		if v.card.has("pool"):
			continue
		for o in oven.kitchen.riders(v):
			if o is Handful:
				bake_loose(o, secs)
			elif o is Dough and oven.hot > 0.3 and o.holders.is_empty() and not (o as Dough).taken() and o.linear_velocity.length() < 0.05:      # a sheet in a dish, a lid on a stew: food like all the rest in it
				(oven.kitchen.get_node("Bakery/Turnovers") as Turnovers).let_in.call_deferred(o)


func bake_loose(o: Handful, secs: float) -> void:
	var all := Morsels.at(oven.kitchen)
	var h := oven.heat_at(o.global_position + Vector3.UP * 0.01)
	var was := all.of(o)
	all.cook(o, h * COOKS, secs, "oven")
	all.tell(o, {brown = Browning.brown(was.brown, h, 0.0 if was.melted > 0.9 else 0.5, secs * TANS * 2.4), heat = lerpf(was.heat(all.now), 95.0, 1.0 - exp(-secs / 25.0))})
	all.tell(o, {black = smoothstep(Browning.DARK, Browning.COAL, all.of(o).brown)})


var _in_bowls := []


## so many seconds in the heat, wherever it lies
func bake(f: Food, secs: float) -> void:
	var all := Morsels.at(oven.kitchen)
	var l := f as Limb
	if l == null:
		if all and oven.kitchen.host():
			var h := oven.heat_at(f.global_transform * f.heart())
			var was: float = all.of(f).brown
			all.cook(f, h * COOKS, secs, "oven")
			all.tell(f, {brown = Browning.brown(was, h, 0.0, secs * TANS), how = "oven", heat = lerpf(all.of(f).heat(all.now), 95.0, 1.0 - exp(-secs / 40.0))})
			all.tell(f, {black = smoothstep(Browning.DARK, Browning.COAL, all.of(f).brown)})
		return
	var at_ := l.global_transform * Transform3D(l.form, -(l.form * l.mid))
	var a := l.on_body as Animal
	var heats := PackedFloat32Array()
	heats.resize(RoastCrust.PLACES)
	var open := {}
	var shut := PackedByteArray()
	shut.resize(RoastCrust.PLACES)
	for j in RoastCrust.ALONG:
		for i in range(j * RoastCrust.AROUND, (j + 1) * RoastCrust.AROUND, 2):
			var h := oven.heat_at(at_ * l.net.spot[i], at_.basis * l.net.face[i])
			var c := l.net.cover[i]
			if c >= 0 and a:
				if not open.has(c):
					open[c] = not is_instance_valid(a.limbs[c]) or a.limbs[c].on_body != a
				if not open[c]:
					h *= 0.12
					shut[i] = 1
					shut[i + 1] = 1
			heats[i] = sqrt(h)                                # hot air goes round it, a side away from the fire is not left pale
			heats[i + 1] = heats[i]
	l.crust.bake(heats, secs, INWARDS * maxf(1.0, l.net.most / THICK), BROWNS, shut)
	l.crust.show()
	l.sear(secs * 0.8, at_, oven.heat_at)
	var way := oven.room.to_global(Oven.BLAZE) - l.global_position
	l.set_fire(0.30 * oven.glow_at(l.global_position), way.normalized(), 0.5)
	if oven.kitchen.host() and l.crust.touched:
		l.judged("oven")
	_drip += l.crust.hot * secs * smoothstep(0.05, 0.30, l.crust.brown_all()) * sqrt(l.mass)
	if _drip > 1.6:                                          # fat runs down and hisses on the hot floor
		_drip = randf_range(-0.6, 0.2)
		var p := at_ * l.net.row[randi() % RoastCrust.ALONG]
		var soups := oven.kitchen.get_node_or_null("Liquids") as Liquids
		if soups:
			soups.puff(Vector3(p.x, oven.room.global_position.y + 0.01, p.z), 0.03, 0.25, 0.4)
		Sfx.play("hiss", p, 0.10, randf_range(1.2, 1.6))


@rpc("authority", "unreliable_ordered", "call_remote", 5)
func _say_crust(id: int, b: PackedByteArray, faces: PackedFloat32Array) -> void:
	var l := oven.kitchen.thing(id) as Limb
	if l and Array(faces).all(func(x: float) -> bool: return is_finite(x)):
		l.crust.unpack(b)
		l.take_seared(faces)


## what one hears, sees and smells of it from outside
func _sum(pieces: Array[Food]) -> void:
	fries = 0.0
	steams = 0.0
	burnt = 0.0
	var all := Morsels.at(oven.kitchen)
	for f in pieces:
		var brown := 0.0
		var black := 0.0
		if f is Limb:
			brown = (f as Limb).crust.brown_all()
			black = (f as Limb).crust.black_all()
		elif all:
			brown = all.of(f).brown
			black = all.of(f).black
		fries += oven.hot * smoothstep(0.02, 0.25, brown) * f.mass
		steams += oven.hot * minf(f.mass, 1.0) * 0.22 * (1.0 - 0.6 * smoothstep(0.3, 0.8, brown))
		burnt = maxf(burnt, smoothstep(0.10, 0.5, black))


func _sizzle(dt: float) -> void:
	_loud = lerpf(_loud, fries, 1.0 - exp(-2.0 * dt))
	if _loud > 0.03:
		Sfx.hold("oven roast", "sizzle", oven.room.to_global(Vector3(0.1, 0.06, 0.0)), clampf(0.05 + 0.15 * sqrt(_loud), 0.0, 0.5) * (0.35 if oven.shut() else 1.0))
