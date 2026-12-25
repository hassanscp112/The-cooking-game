class_name Shawarma
extends Node3D
## Shawarma, both kinds. Everything that happens to the rolls and to the shaved meat, and that friends must hear of, goes through here.
## A roll sits in a Seat: the lying one on the shared spit (spit/spit.gd), the standing one in the tower. The knife, the browning and the strips are the
## same for both; a Seat only knows which way its roll points, where its fire is and where the strips fall.

const FIRST := 37000                         # numbers nobody else gives away
const STEP := 0.5                            # seconds until every place of a roll was cooked once
const TELL := 0.6
const FALLS := 6.5                           # the strips fall a little slower than real ones, so that you can see them
const PAN := Vector2(0.318, 0.070)           # half of the pan's floor; the same numbers are in tools/art/shawarma.py
const FULL := 1500.0                         # grams a pan holds
const MIX := [[[0, 7], [2, 1]], [[1, 11], [2, 1]]]      # what the rolls are made of that stand there at first: red meat with tail fat, and chicken

enum { KNIFE }

var kitchen: Kitchen
var here := true
var seats: Array[Seat] = []
var _t := 0.0
var _clock := 0
var _tell := 0.0
var _told := 0
var _smoke := Steam.new()
var _fly := Strips.new(56)                   # strips in the air, and the ribbons that still hang on a blade
var _falling: Array[Dictionary] = []
var _settling: Array[Dictionary] = []
var _ribbons := {}                           # who shaves -> Ribbon


## where a roll is
class Seat:
	extends RefCounted
	var number := 0
	var roll := Roll.new()
	var frame: Node3D                        # doesn't turn. Z runs along the roll, X looks away from the cook
	var way := 1.0                           # the knife goes to +Z or to -Z
	var tip := 1.0                           # and its tip to this side
	var from := deg_to_rad(98.0)             # between these directions round the roll a cook can cut, seen from the frame
	var to := deg_to_rad(168.0)
	var fire := Vector2(0, -1)               # the way to the embers, in the frame
	var body := StaticBody3D.new()           # for whoever points at the meat
	var shape := CylinderShape3D.new()
	var pan: Node3D
	var pile := StripPile.new(PAN)
	var heap := Strips.new(170)
	var rises := PackedFloat32Array()
	var owed := 0.0                          # fat that has not dripped yet, grams

	func angle() -> float:
		return roll.turned_

	## a place on or over the roll, in the world: `s` along it from its first slice, `a` round it as the frame sees it, `d` from its middle
	func point(s: float, a: float, d: float) -> Vector3:
		return frame.global_transform * Vector3(cos(a) * d, sin(a) * d, s - Roll.LONG * 0.5)

	func side(a: float) -> Vector3:
		return frame.global_basis * Vector3(cos(a), sin(a), 0.0)

	func along() -> Vector3:
		return frame.global_basis.z

	## the other way round: [s, a, d]
	func where(p: Vector3) -> Vector3:
		var q := frame.global_transform.affine_inverse() * p
		return Vector3(q.z + Roll.LONG * 0.5, fposmod(atan2(q.y, q.x), TAU), Vector2(q.x, q.y).length())


## the roll as the spit knows it
class Load:
	extends Node3D
	var roll: Roll

	func turned(a: float, _dt: float) -> void:
		roll.turned_ = a

	func heavy() -> float:
		return roll.kinds.size() * 0.42

	func wide() -> float:
		return Roll.WIDE


## what is just being peeled off
class Ribbon:
	extends RefCounted
	var seat := 0
	var got := Roll.Shaved.new()
	var long := 0.0
	var most := 0.11                         # it breaks when it is this long
	var miss := 0.0
	var age := 9.0
	var at := Vector3.ZERO                   # [s, a, d] of the blade, a in the roll's own space
	var number := 0


func _ready() -> void:
	var sm := _smoke.material_override as ShaderMaterial
	sm.shader = preload("res://kebab/smoke.gdshader")
	sm.set_shader_parameter("lamp", Color(2.6, 2.0, 1.5))                  # fat smoke, lit by its own embers
	_smoke.top_level = true
	_smoke.custom_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 8, 40))
	add_child(_smoke)
	_fly.top_level = true
	_fly.custom_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 6, 40))
	add_child(_fly)
	_begin.call_deferred()


## the spit has to stand first
func _begin() -> void:
	var spit := kitchen.get_node_or_null("Spit") as Spit
	if spit and spit.is_free():
		_lying(spit)
	for s in seats:
		if s.roll.kinds.is_empty():
			while s.roll.kinds.size() < Roll.SLICES:
				for k: Array in MIX[s.number % 2]:
					s.roll.press(k[0], k[1])
			_rises(s)
			for n in 122:                                              # it has been turning for a while when you come
				var a := n * 0.21
				for c in Roll.SECTORS:
					s.roll.cook(STEP, s.rises, s.fire.rotated(-a))
	kitchen.make("long_knife", FIRST + KNIFE, _rest())


func _rest() -> Transform3D:
	var t := kitchen.get_node_or_null("Spit") as Node3D
	var at := t.global_transform * Vector3(-0.62, 0.375, 0.300) if t else Vector3(0, Kitchen.TOP, 0)
	return Transform3D((t.global_basis if t else Basis()) * Basis(Vector3.UP, PI * 0.5 + 0.06) * Basis(Vector3.BACK, PI * 0.5), at)


func _lying(spit: Spit) -> void:
	var s := Seat.new()
	var l := Load.new()
	l.roll = s.roll
	l.add_child(s.roll)
	spit.put_on(l)
	s.frame = spit.frame
	_seat(s)
	s.pan = _put_pan(spit, Transform3D(Basis(), Vector3(0, 0.352, 0.292)))
	s.pan.add_child(s.heap)


func _seat(s: Seat) -> void:
	s.number = seats.size()
	s.rises.resize(Roll.RINGS)
	seats.append(s)
	s.shape.height = Roll.LONG
	s.shape.radius = Roll.WIDE
	var c := CollisionShape3D.new()
	c.shape = s.shape
	c.basis = Basis(Vector3.RIGHT, PI * 0.5)
	s.body.add_child(c)
	s.body.collision_layer = 1
	s.body.collision_mask = 0
	s.frame.add_child(s.body)


func _put_pan(on: Node3D, at: Transform3D) -> Node3D:
	var p := Paint.part("res://shawarma/shawarma.glb", "Pan")
	p.material_override = Paint.mat("res://shawarma/shawarma.png")
	p.transform = at
	on.add_child(p)
	return p


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


## the roll that this body belongs to, or null
func seat_of(o: Object) -> Seat:
	for s in seats:
		if s.body == o:
			return s
	return null


# ------------------------------------------------------------ every frame

func _process(dt: float) -> void:
	if not here:
		return
	_t = minf(_t + dt, STEP)
	while _t >= STEP / Roll.SECTORS:
		_t -= STEP / Roll.SECTORS
		_clock += 1
		for s in seats:
			if _clock % Roll.SECTORS == 0:
				_rises(s)
			_cook(s)
	_air(dt)
	_smokes(dt)
	if kitchen.host() and _friends():
		_tell += dt
		if _tell > TELL:
			_tell = 0.0
			_told = (_told + 1) % (Roll.SECTORS * maxi(1, seats.size()))
			var s := seats[_told / Roll.SECTORS]
			_say_sector.rpc(s.number, _told % Roll.SECTORS, s.roll.cuts, s.roll.pack_sector(_told % Roll.SECTORS))


## the heat along the roll
func _rises(s: Seat) -> void:
	var low := s.fire.angle()
	for i in Roll.RINGS:
		s.rises[i] = Heat.at(kitchen, s.point(i * Roll.GAP, low, Roll.WIDE))


func _cook(s: Seat) -> void:
	var drops := s.roll.cook(STEP, s.rises, s.fire.rotated(-s.angle()))
	s.roll.paint.set_shader_parameter("hot", s.roll.hot)
	s.roll.paint.set_shader_parameter("to_fire", s.frame.global_basis * Vector3(s.fire.x, s.fire.y, 0.0))
	if drops.is_empty():
		return
	s.owed += drops[0]
	if s.owed > 0.7:
		s.owed = randf_range(-0.3, 0.1)
		var p := s.point(drops[1] * Roll.GAP, -PI * 0.5, Roll.WIDE * 0.96)
		var spit := kitchen.get_node_or_null("Spit") as Spit
		if spit:
			spit.drip(p)


func _smokes(dt: float) -> void:
	var from := []
	var loud := 0.0
	for s in seats:
		if s.roll.hot < 0.15:
			continue
		loud += s.roll.hot
		for k in 2:
			from.append([s.point(s.roll.long() * (0.27 + 0.46 * k), PI * 0.5, Roll.WIDE * 0.9), 0.20, clampf(s.roll.hot * 2.6, 0.0, 1.0)])
		Sfx.hold("shawarma_%d" % s.number, "sizzle", s.point(s.roll.long() * 0.5, 0.0, 0.0), clampf(0.10 + s.roll.hot * 0.35, 0.0, 0.5))
	_smoke.frame(from, dt)
	_smoke.visible = not from.is_empty()


# ------------------------------------------------------------ shaving

## bits of a stroke, five numbers each: from and to along the roll, the direction round it in its own space, how far the blade is from its middle at both ends
func shave(s: Seat, steps: PackedFloat32Array) -> void:
	_shave(s.number, steps, kitchen.me())
	if _friends():
		_say_shave.rpc(s.number, steps)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_shave(n: int, steps: PackedFloat32Array) -> void:
	if n < 0 or n >= seats.size() or steps.size() > 200:
		return
	for x in steps:
		if not is_finite(x) or absf(x) > 100.0:
			return
	_shave(n, steps, multiplayer.get_remote_sender_id())


func _shave(n: int, steps: PackedFloat32Array, who: int) -> void:
	var s := seats[n]
	var r: Ribbon = _ribbons.get(who)
	if r == null or r.seat != n:
		r = Ribbon.new()
		r.seat = n
		_ribbons[who] = r
	for i in range(0, steps.size() - 4, 5):
		var got := s.roll.cut(steps[i], steps[i + 1], steps[i + 2], steps[i + 3], steps[i + 4])
		var went := absf(steps[i + 1] - steps[i])
		r.at = Vector3(steps[i + 1], steps[i + 2], steps[i + 4])
		r.age = 0.0
		if got.volume > 0.0:
			r.got.add(got)
			r.miss = 0.0
		else:
			r.miss += went
		if r.got.volume > 0.0:
			r.long += went
			if r.long > r.most or r.miss > Roll.GAP * 2.5:
				_break(s, r)
	var spot := s.point(r.at.x, r.at.y + s.angle(), r.at.z)
	Sfx.hold("shave_%d" % who, "shave", spot, 0.5)


## The end of a ribbon in the world: X goes on along the cut, Y looks out of the roll
func _edge(s: Seat, r: Ribbon) -> Transform3D:
	var a := r.at.y + s.angle()
	var y := s.side(a)
	var x := s.along() * s.way
	var b := Basis(x, y, x.cross(y)) * Basis(Vector3.BACK, -0.35)                 # the blade's back lifts it off the meat
	return Transform3D(b, s.point(r.at.x, a, r.at.z + 0.004))


## the numbers of a ribbon as long as it is now
func _line(r: Ribbon) -> PackedFloat32Array:
	var seed := fmod(r.number * 0.618034 + 0.21, 1.0)
	return PackedFloat32Array([r.long, clampf(r.got.wide, 0.018, 0.090), r.long / 0.052, r.got.brown, r.got.chicken, r.got.fat, r.got.raw, seed])


## it tears off, and into two or three strips
func _break(s: Seat, r: Ribbon) -> void:
	var one := _line(r)
	var e := _edge(s, r)
	var grams := r.got.grams()
	r.number += 1
	r.got = Roll.Shaved.new()
	r.long = 0.0
	r.miss = 0.0
	r.most = 0.085 + 0.055 * fmod(r.number * 0.414, 1.0)
	if one[Strips.LONG] < 0.02 or grams < 3.0:
		return
	var n := clampi(roundi(one[Strips.WIDE] / 0.029), 1, 3)
	for j in n:
		var c := one.duplicate()
		var luck := fmod(one[Strips.SEED] * (7.0 + j * 3.0) + s.roll.cuts * 0.137, 1.0)
		c[Strips.SEED] = luck
		c[Strips.WIDE] = one[Strips.WIDE] / n * lerpf(0.9, 1.15, luck)
		c[Strips.LONG] = one[Strips.LONG] * lerpf(0.82, 1.08, fmod(luck * 5.0, 1.0))
		c[Strips.BROWN] = clampf(one[Strips.BROWN] * lerpf(0.85, 1.15, fmod(luck * 9.0, 1.0)), 0.0, 1.25)
		var at := e * Transform3D(Basis(), Vector3(0, 0, (j - (n - 1) * 0.5) * one[Strips.WIDE] / n)) * Strips.end_of(c).affine_inverse()
		_let_fall(s, c, at, luck)
	Sfx.play("crust", e.origin, 0.10 + 0.15 * one[Strips.BROWN], randf_range(1.1, 1.4))


func _let_fall(s: Seat, c: PackedFloat32Array, at: Transform3D, luck: float) -> void:
	if s.pile.grams > FULL or _falling.size() > 44:
		return
	var p := s.pan.global_transform.affine_inverse() * at.origin
	var to := Vector2(clampf(p.x + (luck - 0.5) * 0.09, -PAN.x + 0.03, PAN.x - 0.03), (fmod(luck * 17.0, 1.0) - 0.5) * PAN.y * 1.3)
	var end := s.pan.global_transform * Vector3(to.x, s.pile.top(to.x, to.y) + 0.012, to.y)
	var up := 0.15 + 0.35 * fmod(luck * 23.0, 1.0)
	var t := (up + sqrt(maxf(0.01, up * up + 2.0 * FALLS * (at.origin.y - end.y)))) / FALLS
	var v := (end - at.origin) / t
	v.y = up
	var spin := (at.basis.z * lerpf(-3.0, -9.0, luck) + at.basis.x * lerpf(-3.0, 3.0, fmod(luck * 31.0, 1.0)))
	_falling.append({s = c, seat = s.number, at = at, v = v, spin = spin, t = 0.0, end = t, to = to})


func _air(dt: float) -> void:
	var n := 0
	var i := 0
	while i < _falling.size():
		var f := _falling[i]
		f.t += dt
		var a: Transform3D = f.at
		var spin: Vector3 = f.spin
		var now := Transform3D(Basis(spin.normalized(), spin.length() * f.t) * a.basis, a.origin + f.v * f.t + Vector3.DOWN * FALLS * 0.5 * f.t * f.t)
		if f.t >= f.end:
			_falling.remove_at(i)
			_land(seats[f.seat], f, now)
			continue
		_fly.put(n, now, f.s)
		n += 1
		i += 1
	for who: int in _ribbons:
		var r: Ribbon = _ribbons[who]
		r.age += dt
		if r.age > 0.35 and r.long > 0.0:                                  # the knife has stopped: what hangs there drops
			_break(seats[r.seat], r)
		if r.long > 0.012 and r.got.volume > 0.0 and n < _fly.room():
			var one := _line(r)
			_fly.put(n, _edge(seats[r.seat], r) * Strips.end_of(one).affine_inverse(), one)
			n += 1
	_fly.show_only(n)
	for k in range(_settling.size() - 1, -1, -1):                          # they give way a little as they come down
		var w := _settling[k]
		w.t += dt / 0.13
		var s: Seat = seats[w.seat]
		if w.t >= 1.0 or w.i >= s.pile.places.size():
			if w.i < s.pile.places.size():
				s.heap.move(w.i, s.pile.places[w.i])
			_settling.remove_at(k)
			continue
		s.heap.move(w.i, (w.from as Transform3D).interpolate_with(s.pile.places[w.i], w.t * (2.0 - w.t)))


func _land(s: Seat, f: Dictionary, now: Transform3D) -> void:
	if s.heap.many >= s.heap.room():
		return
	var t := s.pile.add(f.s, f.to.x, f.to.y)
	var i := s.pile.strips.size() - 1
	s.heap.put(i, t, f.s)
	s.heap.show_only(i + 1)
	var from := s.pan.global_transform.affine_inverse() * now
	s.heap.move(i, from)
	_settling.append({seat = s.number, i = i, from = from, t = 0.0})
	Sfx.play("soft", now.origin, randf_range(0.05, 0.12), randf_range(1.2, 1.6))


# ------------------------------------------------------------ friends

## the host says how one part of a roll after the other is getting on. Only while both have seen the same cuts, or the cut would close again
@rpc("authority", "unreliable", "call_remote", 4)
func _say_sector(n: int, c: int, cuts: int, b: PackedByteArray) -> void:
	if n < seats.size() and seats[n].roll.cuts == cuts:
		seats[n].roll.unpack_sector(c, b)


func pack() -> Array:
	return [here, seats.map(func(s: Seat) -> Array: return [s.roll.pack(), s.pile.pack()])]


func unpack(w: Array) -> void:
	here = w[0]
	for i in mini(seats.size(), w[1].size()):
		var s := seats[i]
		s.roll.unpack(w[1][i][0])
		s.pile.unpack(w[1][i][1])
		_show_pile(s)


func _show_pile(s: Seat) -> void:
	for i in mini(s.pile.strips.size(), s.heap.room()):
		s.heap.put(i, s.pile.places[i], s.pile.strips[i])
	s.heap.show_only(mini(s.pile.strips.size(), s.heap.room()))
