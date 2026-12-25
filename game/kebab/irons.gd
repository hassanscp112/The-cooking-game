class_name Irons
extends Node
## Pieces of food on the skewers: tomatoes, onions, peppers, lamb with white fat between. What goes on and comes off, how every side of a
## piece browns over the coals, when a tomato bursts and when it is so soft that it falls. Also what became of food that lies in the coals.
## A child of the Manqal; everybody works it out by the same rules, the host decides how done something is and when it falls.

const THICK := 0.060             # no wider than this to each side of the iron: the next skewer lies 9 cm away
const BIT := 1.2e-6              # cubic metres: smaller than this it only splits
const POPS := 1.06               # a juicy thing bursts when it is this done
const DROPS := 1.93              # and falls when it is this soft
const STEADY := 0.38             # the heat that comes to a piece over good coals, all sides together
const ASHES := 6.0               # seconds that a thin slice of coal keeps its shape in the fire; what is thick keeps it longer

var kitchen: Kitchen
var manqal: Manqal
var sears := {}                  # number of a piece -> Sear
var _tell := 0.0


## how brown a piece is on each side of its box: +x +y +z -x -y -z, see cooking/browning.gd
class Sear:
	var brown := PackedFloat32Array()
	var wet := PackedFloat32Array()
	var shown := -1.0
	var told := -1.0
	var hot := 0.0
	var owed := 0.0                # fat that has not dripped yet
	var popped := false
	var coal := 0.0                # seconds it has been nothing but coal

	func _init(was := 0.0) -> void:
		brown.resize(6)
		brown.fill(was)
		wet.resize(6)
		wet.fill(1.0 if was < 0.05 else 0.0)

	func sum() -> float:
		var s := 0.0
		for b in brown:
			s += b
		return s


func sear(it: Item) -> Sear:
	if not sears.has(it.id):
		var m := Morsels.at(kitchen)
		sears[it.id] = Sear.new(m.of(it).brown if m else 0.0)      # it has been in a pan before
	return sears[it.id]


# ------------------------------------------------------------ on and off

## Can this piece go on to this iron, and how would it sit there? [its place in the skewer's space, how much of the iron it takes], or [] if not
func seat_on(s: Skewer, it: Food) -> Array:
	if it.volume() < BIT or not s.spears():
		return []
	var box := it.box()
	var half: Vector3 = box[0]
	var b := s.global_basis.inverse() * it.global_basis
	var axes: Basis = b * (box[1] as Basis)
	var most := half.max_axis_index()
	var pick := most
	var mid := half.x + half.y + half.z - half[most] - half[half.min_axis_index()]
	if half[most] < mid * 1.5:                               # a long piece always goes on lengthwise: across the iron it would make a plus sign
		for i in 3:
			if absf(axes[i].z) > absf(axes[pick].z):
				pick = i
	var d := axes[pick].normalized()
	var to := Vector3(0, 0, signf(d.z) if d.z != 0.0 else 1.0)
	if absf(d.dot(to)) < 0.9999:
		b = Basis(Quaternion(d, to)) * b
	b = b.orthonormalized()
	var c := b * it.heart()
	var lo := INF
	var hi := -INF
	var out := 0.0
	for q in it._pts:
		var r := b * q
		lo = minf(lo, r.z)
		hi = maxf(hi, r.z)
		out = maxf(out, Vector2(r.x - c.x, r.y - c.y).length())
	var from := s.end()
	if out > THICK or from + hi - lo > Skewer.TIP + 0.004:
		return []
	return [Transform3D(b, Vector3(-c.x, -c.y, -from - hi)), hi - lo]


func thread(s: Skewer, it: Food) -> bool:
	var at := seat_on(s, it)
	if at.is_empty():
		return false
	_thread(kitchen.me(), s.id, it.id, at[0], at[1])
	if manqal._friends():
		_say_thread.rpc(s.id, it.id, at[0], at[1])
	return true


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_thread(s: int, id: int, seat: Transform3D, long: float) -> void:
	if seat.is_finite() and is_finite(long):
		_thread(multiplayer.get_remote_sender_id(), s, id, seat, clampf(long, 0.0, 0.2))


func _thread(who: int, sid: int, id: int, seat: Transform3D, long: float) -> void:
	var s := kitchen.thing(sid) as Skewer
	var it := kitchen.thing(id)
	if s == null or it == null or it.inside or it.holders:
		return
	it.set_boss(who)
	s.pieces.add(it, seat, long)
	Sfx.play("squish" if it.traits.sound in ["meat", "soft", "wet"] else "knife_crisp", it.global_position, 0.35, randf_range(1.1, 1.4))


## These come off. `where`: for each its number, its place in the world and how it moves
func let_go(s: Skewer, where: Array) -> void:
	_let_go(kitchen.me(), s.id, where)
	if manqal._friends():
		_say_let_go.rpc(s.id, where)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_let_go(s: int, where: Array) -> void:
	if where.size() <= 40:
		_let_go(multiplayer.get_remote_sender_id(), s, where)


func _let_go(who: int, sid: int, where: Array) -> void:
	var s := kitchen.thing(sid) as Skewer
	if s == null:
		return
	for n: Array in where:
		var it := s.pieces.drop(n[0])
		if it == null or not (n[1] as Transform3D).is_finite():
			continue
		it.set_boss(who)
		it.global_transform = n[1]
		it.reset_physics_interpolation()
		if it.mine():
			it.fly(n[2], Vector3.ZERO)


# ------------------------------------------------------------ over the coals

## what is on this skewer cooks for `dt` seconds
func roast(s: Skewer, dt: float) -> void:
	for it in s.pieces.things():
		var done := _bake(it, dt, 1.0, s)
		if done > DROPS and Larder.line(it.kind).wet >= 80.0 and kitchen.host():
			let_go(s, [[it.id, it.global_transform, Vector3.DOWN * 0.1]])


## seconds until a piece this thick is done over good coals: a cube of lamb about as long as a kebab
static func secs(kind: String, thick: float) -> float:
	return 18.0 + 0.25 * Larder.time(kind, thick) + 600.0 * minf(thick, 0.06)


## Gives back how done it is
func _bake(it: Item, dt: float, more: float, s: Skewer = null) -> float:
	var m := Morsels.at(kitchen)
	var done := m.of(it).done if m else 0.0
	var mid: Vector3 = it.global_transform * (it.heart() if it is Food else it.shapes_middle())
	if Heat.at(kitchen, mid) < 0.03:
		if sears.has(it.id):
			sears[it.id].hot = 0.0
		return done
	var a := sear(it)
	var l := Larder.line(it.kind)
	var half := Vector3.ONE * it.wide() * 0.6
	var turn := it.global_basis
	if it is Food:
		half = it.box()[0]
		turn = it.global_basis * (it.box()[1] as Basis)
	var heats := PackedFloat32Array()
	var mean := 0.0
	a.hot = 0.0
	for k in 6:
		var n: Vector3 = turn[k % 3] * (1.0 if k < 3 else -1.0)
		var h := Heat.at(kitchen, mid + n * half[k % 3] * 0.6) * clampf(0.62 - 0.48 * n.y, 0.04, 1.0) * more
		if s and absf(n.dot(s.global_basis.z)) > 0.8:
			h *= 0.8                                              # its neighbours keep the heat off
		heats.append(minf(h, 1.0))
		a.hot = maxf(a.hot, h)
		mean += h / 6.0
	Browning.step(a.brown, a.wet, heats, dt * (0.55 - 0.0015 * float(l.fat)))                       # what is full of fat fries slowly in it
	_show(it, a)
	a.owed += dt * a.hot * float(l.fat) * 0.009
	if a.owed > 0.55:
		a.owed = randf_range(-0.2, 0.1)
		manqal.coals.speck(1, manqal.to_local(mid) + Vector3.DOWN * half[half.min_axis_index()], Vector3.ZERO, 1.5, 0.0042)
	if kitchen.host() and m:
		var thick := m.thickness(it)
		m.cook(it, mean / STEADY * Larder.time(it.kind, thick) / secs(it.kind, thick), dt, "coals")
		var now := m.of(it)
		m.tell(it, {brown = a.sum() / 6.0, black = Browning.share(a.brown, Browning.DARK + 0.07), dry = minf(1.0, now.dry + dt * a.hot / 70.0) if now.done > 1.0 else now.dry,
				heat = lerpf(now.heat(m.now), 20.0 + 75.0 * minf(a.hot * 1.3, 1.0), 1.0 - exp(-dt / 10.0))})
		if now.done > POPS and l.wet >= 80.0 and not a.popped:
			_pop(it.id)
			if manqal._friends():
				_say_pop.rpc(it.id)
	return done


func _show(it: Item, a: Sear) -> void:
	var now := a.sum()
	if absf(now - a.shown) > 0.04 and it.has_method("set_brown"):
		a.shown = now
		it.call("set_brown", a.brown)


@rpc("authority", "reliable", "call_remote", 4)
func _say_pop(id: int) -> void:
	_pop(id)


## its skin bursts: juice runs into the coals
func _pop(id: int) -> void:
	var it := kitchen.thing(id)
	if it == null:
		return
	sear(it).popped = true
	var p := manqal.to_local(it.global_position)
	Sfx.play("splat", it.global_position, 0.30, 1.5)
	Sfx.play("hiss", it.global_position, 0.55, 1.1)
	for i in 6:
		manqal.coals.speck(1, p, Vector3(randf_range(-0.3, 0.3), randf_range(0.1, 0.7), randf_range(-0.3, 0.3)), 1.5, 0.0045)


## how hot it is on this skewer, for the smoke and the sizzling: [heat, how much of it burns]
func hot(s: Skewer) -> Vector2:
	var out := Vector2.ZERO
	for e in s.pieces.all:
		if sears.has(e.id):
			var a: Sear = sears[e.id]
			out.x = maxf(out.x, a.hot)
			out.y = maxf(out.y, Browning.share(a.brown, Browning.DARK + 0.07))
	return out


# ------------------------------------------------------------ what lies in the coals

func in_coals(dt: float) -> void:
	for it in kitchen.items.duplicate():
		if not it is Food or it.inside or it.holders or it.carrier or it.shelved:
			continue
		var p := manqal.to_local(it.global_position)
		if absf(p.x) > Manqal.HALF.x or absf(p.z) > Manqal.HALF.z or p.y > 0.21 or p.y < 0.02:
			continue
		_bake(it, dt, 1.7)
		if not sears.has(it.id):
			continue
		var a: Sear = sears[it.id]
		a.coal = a.coal + dt if a.sum() > 5.4 else 0.0
		if a.coal > ASHES * maxf(1.0, Morsels.at(kitchen).thickness(it) / 0.012) and kitchen.host():
			sears.erase(it.id)
			kitchen.vanish(it, true)


# ------------------------------------------------------------ friends

func _process(dt: float) -> void:
	if not kitchen.host() or not manqal._friends():
		return
	_tell += dt
	if _tell < Manqal.TELL:
		return
	_tell = 0.0
	var ids := PackedInt32Array()
	var b := PackedByteArray()
	for id: int in sears.keys():
		var a: Sear = sears[id]
		if kitchen.thing(id) == null:
			sears.erase(id)
		elif absf(a.sum() - a.told) > 0.05 and ids.size() < 40:
			a.told = a.sum()
			ids.append(id)
			b.append_array(_small(a))
	if ids:
		_say_sears.rpc(ids, b)


static func _small(a: Sear) -> PackedByteArray:
	var b := PackedByteArray()
	for k in 6:
		b.append(int(clampf(a.brown[k] / Browning.COAL, 0.0, 1.0) * 255.0))
	for k in 6:
		b.append(int(clampf(a.wet[k], 0.0, 1.0) * 255.0))
	return b


@rpc("authority", "reliable", "call_remote", 4)
func _say_sears(ids: PackedInt32Array, b: PackedByteArray) -> void:
	if b.size() != ids.size() * 12:
		return
	for i in ids.size():
		var it := kitchen.thing(ids[i])
		if it:
			var a := sear(it)
			for k in 6:
				a.brown[k] = b[i * 12 + k] / 255.0 * Browning.COAL
				a.wet[k] = b[i * 12 + 6 + k] / 255.0
			_show(it, a)


func pack() -> Array:
	var ids := PackedInt32Array()
	var b := PackedByteArray()
	for id: int in sears:
		if kitchen.thing(id):
			ids.append(id)
			b.append_array(_small(sears[id]))
	return [ids, b]


func unpack(w: Array) -> void:
	sears.clear()
	_say_sears(w[0], w[1])


func tidy() -> void:
	sears.clear()


## everything that is on a skewer is where it belongs, at once (for tests that let minutes go by in one frame)
func seat() -> void:
	for it in kitchen.items:
		if it is Skewer:
			(it as Skewer).pieces.carry(1.0, it.global_transform)
