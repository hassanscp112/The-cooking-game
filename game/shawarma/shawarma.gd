class_name Shawarma
extends Node3D
## Shawarma, both kinds. Everything that happens to the rolls and to the shaved meat, and that friends must hear of, goes through here.
## A roll sits in a Seat: the lying one on the shared spit (spit/spit.gd), the standing one in the tower. The knife, the browning and the strips are the
## same for both; a Seat only knows which way its roll points, where its fire is and where the strips fall.

const FIRST := 35500                         # numbers nobody else gives away, see "Numbers" in the README
const STEP := 0.5                            # seconds until every place of a roll was cooked once
const TELL := 0.6
const FALLS := 6.5                           # the strips fall a little slower than real ones, so that you can see them
const DROP := 6.0                            # grams of fat that run together before some of it falls: two or three drops a second from a roll in full heat
const PAN := Vector2(0.318, 0.070)           # half of the pan's floor; the same numbers are in tools/art/shawarma.py
const MOST := 7                              # pieces a ribbon falls into
const FULL := 1500.0                         # grams a pan holds
const MIX := [[[0, 7], [2, 1]], [[1, 11], [2, 1]]]      # what the rolls are made of that stand there at first: red meat with tail fat, and chicken

const AT_FIRST := 40.0                       # seconds the rolls have turned when a game begins: golden, and nothing is burnt
const GOOD_FIRE := 0.66                      # the heat that rises to them from a good fire

const STACKS := 100                          # the numbers of the stacks that lie ready begin here
const SOON := 0.45                           # seconds until the next one lies there
## beside the spit at the cook's right, and at both sides of the tower: red meat and chicken, and which way the stump is turned
const STUMPS := [["Spit", Vector3(1.02, 0, 0.66), 0.4], ["Spit", Vector3(1.47, 0, 0.50), 2.1], ["Tower", Vector3(-0.66, 0, 0.04), 1.0], ["Tower", Vector3(0.68, 0, 0.10), 3.3]]

var kitchen: Kitchen
var here := true
var seats: Array[Seat] = []
var topping := Topping.new()
var _bundles := {}                       # number of a flatbread -> WrapFilling: the meat in it
const FAT := Color(0.55, 0.28, 0.10)      # what runs out of it into the bread
var _t := 0.0
var _clock := 0
var _tell := 0.0
var _told := 0
var _smoke := Wisps.new()
var _fly := Strips.new(72)                   # strips in the air, and the ribbons that still hang on a blade
var _falling: Array[Dictionary] = []
var _settling: Array[Dictionary] = []
var _lies := [-1, -1, -1, -1]                # the numbers of the stacks that lie ready
var _taken := [0.0, 0.0, 0.0, 0.0]
var _beside := {}                            # what stands round the spit and the tower -> that one: point there to put something back
var _next := STACKS
var _less := {}                              # and the same for its pan
var _rests: Array[Transform3D] = []          # where the long knives lie: at the spit, at the tower
var _odd := {}                               # seat -> seconds it has not been like the host's
var _ribbons := {}                           # who shaves -> Ribbon
var _theirs: Array[Node] = []                # what of mine stands at the spit and at the tower, and goes with me
var _blocks: Array[Vector3] = []


## where a roll is
class Seat:
	extends RefCounted
	var number := 0
	var roll := Roll.new()
	var on: Turner                           # what turns it
	var frame: Node3D                        # doesn't turn. Z runs along the roll, X looks away from the cook
	var way := 1.0                           # the knife goes to +Z or to -Z
	var from := deg_to_rad(98.0)             # between these directions round the roll a cook can cut, seen from the frame
	var to := deg_to_rad(168.0)
	var fire := Vector2(0, -1)               # the way to the embers, in the frame
	var body := StaticBody3D.new()           # for whoever points at the meat
	var shape := CylinderShape3D.new()
	var pan: Node3D
	var pan_body := StaticBody3D.new()       # for whoever points into the pan
	var pile := StripPile.new(PAN)
	var heap := Strips.new(230)                 # the newest ones: what lies under them nobody sees
	var rises := PackedFloat32Array()
	var owed := 0.0                          # fat that has not dripped yet, grams
	var load_ := Load.new()                  # the roll as the spit knows it
	var aside := Node3D.new()                # the frame it has while something else is on the bar
	var coming := []                         # slices that go on as soon as the roll has given way: [number of their stack, how many, seconds to go]
	var away := false                        # it lies there, and nobody shaves it
	var moves := 0                           # how often it went there or came back. Who has heard of fewer of them believes the other one
	var from_ := Transform3D()               # it is on its way from here
	var way_ := 1.0                          # and so far: 1 it is there

	## the roll sits on its bar
	func turns() -> bool:
		return on.load_ == load_

	func angle() -> float:
		return roll.turned_

	## a place on or over the roll, in the world: `s` along it from its first slice, `a` round it as the frame sees it, `d` from its middle
	func point(s: float, a: float, d: float) -> Vector3:
		return frame.global_transform * Vector3(cos(a) * d, sin(a) * d, s - Roll.LONG * 0.5)

	func side(a: float) -> Vector3:
		return frame.global_basis * Vector3(cos(a), sin(a), 0.0)

	func along() -> Vector3:
		return frame.global_basis.z

	func stands() -> bool:
		return on is ShawarmaTower

	## the other way round: [s, a, d]
	func where(p: Vector3) -> Vector3:
		var q := frame.global_transform.affine_inverse() * p
		return Vector3(q.z + Roll.LONG * 0.5, fposmod(atan2(q.y, q.x), TAU), Vector2(q.x, q.y).length())


## the roll as the spit knows it
## (`Seat.on` is what turns it)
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
	var most := 0.04                         # it breaks when it is this long
	var miss := 0.0
	var heard := 0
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
	topping.name = "Topping"
	topping.kitchen = kitchen
	topping.shawarma = self
	add_child(topping)
	kitchen.child_entered_tree.connect(_new_thing)
	for it in kitchen.items:
		_new_thing(it)
	_begin.call_deferred()


## a cart that has no shawarma any more: spit and tower may stay
func _exit_tree() -> void:
	for s in seats:
		if is_instance_valid(s.on) and s.on.is_inside_tree() and s.turns():      # it may have gone first, with the roll on it
			s.on.take_off()
		for n: Variant in [s.load_, s.body, s.pan]:
			if is_instance_valid(n):
				n.queue_free()
	for n in _theirs:
		if is_instance_valid(n):
			n.queue_free()
	for b in _blocks:
		kitchen.blocks.erase(b)


## the stumps with the meat are a part of spit and tower when a cook moves those, see moves/: [x and z, how wide]
func station_reaches(station: String) -> Array:
	var out := []
	for i in STUMPS.size():
		if STUMPS[i][0].to_lower() == station and kitchen.has_node(STUMPS[i][0]):
			var p := _stump(i).origin
			out.append([Vector2(p.x, p.z), 0.19])
	return out


func station_moved(station: String, by: Transform3D) -> void:
	if station in ["spit", "tower"]:
		for i in _rests.size():
			var was: Vector3 = _rests[i].origin
			if was.distance_to(by.affine_inverse() * (kitchen.get_node(station.capitalize()) as Node3D).global_position) < 1.9:
				_rests[i] = by * _rests[i]
		_blocks.clear()
		for i in STUMPS.size():
			if kitchen.has_node(STUMPS[i][0]):
				var p := _stump(i).origin
				_blocks.append(Vector3(p.x, p.z, 0.30))


## spit and tower have to stand first
func _begin() -> void:
	if not is_inside_tree():
		return
	var spit := kitchen.get_node_or_null("Spit") as Spit
	var tower := kitchen.get_node_or_null("Tower") as ShawarmaTower
	if spit:
		_knife(0, spit, Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.06) * Basis(Vector3.BACK, PI * 0.5), Vector3(-0.62, 0.375, 0.300)))
		_put_pan(_seat(spit), Vector3(0, 0.352, 0.292))
	if tower:
		_knife(1, tower, Transform3D(Basis(), ShawarmaTower.KNIFE))
		var s := _seat(tower)
		s.way = -1.0
		s.from = deg_to_rad(112.0)
		s.to = deg_to_rad(248.0)
		s.fire = Vector2(1, 0)
		_put_pan(s, ShawarmaTower.PAN)
	for s in seats:
		fresh_roll(s.number, 1 if s.stands() else 0, AT_FIRST)
	for i in STUMPS.size():
		var at := kitchen.get_node_or_null(STUMPS[i][0]) as Turner
		if at == null:
			continue
		var m := at.still(Spit.FILE, "Stump_%d" % (i % 2 + 1), at, Transform3D(Basis(Vector3.UP, STUMPS[i][2]), STUMPS[i][1]))
		var b := StaticBody3D.new()
		ShapeMath.add_bodies([{can = 0.0, to_y = 0.47, r = 0.19}], b)
		b.collision_layer = 1
		b.collision_mask = 0
		b.transform = m.transform
		at.add_child(b)
		_theirs.append_array([m, b])
		_beside[b] = at
		_blocks.append(Vector3(m.global_position.x, m.global_position.z, 0.30))
		kitchen.blocks.append(_blocks[-1])
		_lay(i, FIRST + STACKS + i, false)
	for t: Turner in [spit, tower]:
		if t:
			_beside[t.stones] = t
			_beside[t.wheel] = t
	_next = STACKS + STUMPS.size()
	_as_kept()


## `mix`: which line of MIX, -1 for an empty bar. It has been turning over a good fire for so many seconds, whatever burns there just now
func fresh_roll(n: int, mix: int, seconds: float) -> void:
	var s := seats[n]
	s.roll.clear()
	while mix >= 0 and s.roll.kinds.size() < Roll.SLICES:
		for k: Array in MIX[mix]:
			s.roll.press(k[0], k[1])
	s.roll.at_once()
	s.rises.fill(GOOD_FIRE)
	for k in int(seconds / STEP):
		for c in Roll.SECTORS:
			s.roll.cook(STEP, s.rises, s.fire.rotated(-k * 0.21))
	_rises(s)


func _knife(i: int, by: Turner, rest: Transform3D) -> void:
	_rests.append(by.global_transform * rest)
	kitchen.make("long_knife", FIRST + i, _rests[-1]).shelve(true)


func _seat(on: Turner) -> Seat:
	var s := Seat.new()
	s.load_.roll = s.roll
	s.load_.add_child(s.roll)
	add_child(s.aside)
	if on.is_free():
		on.put_on(s.load_)
	else:                                                                  # it comes when the bar is free
		s.aside.visible = false
		s.aside.add_child(s.load_)
	s.on = on
	s.frame = on.frame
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
	return s


func _put_pan(s: Seat, at: Vector3) -> void:
	s.pan = Paint.part("res://shawarma/shawarma.glb", "Pan")
	(s.pan as MeshInstance3D).material_override = Paint.mat("res://shawarma/shawarma.png")
	s.pan.position = at
	s.on.add_child(s.pan)
	s.pan.add_child(s.heap)
	ShapeMath.add_bodies([{box = Vector3(0, 0.014, 0), half = Vector3(PAN.x + 0.012, 0.016, PAN.y + 0.012)}], s.pan_body)
	s.pan_body.collision_layer = 1
	s.pan_body.collision_mask = 0
	s.pan.add_child(s.pan_body)


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


# ------------------------------------------------------------ slices

func _lay(i: int, id: int, rises: bool) -> void:
	if kitchen.get_node_or_null(STUMPS[i][0]) == null or kitchen.thing(id):
		return
	var it: Slices = kitchen.make("slices", id, _stump(i) * Transform3D(Basis(Vector3.UP, i * 2.0 + id), Vector3.ZERO))
	it.holds(Slices.ready_made(i % 2 == 1))
	it.shelve(true)
	_lies[i] = id
	if rises:
		var up := it.skin.position
		it.skin.position = up + Vector3.UP * 0.25
		it.create_tween().tween_property(it.skin, "position", up, 0.30).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		Sfx.play("soft", it.global_position, 0.5, 0.7)


func _stump(i: int) -> Transform3D:
	return (kitchen.get_node(STUMPS[i][0]) as Node3D).global_transform * Transform3D(Basis(), STUMPS[i][1] + Vector3(0, 0.471, 0))


@rpc("authority", "reliable", "call_local", 4)
func _say_lay(i: int, id: int) -> void:
	_lay(clampi(i, 0, STUMPS.size() - 1), id, true)


## The host sees to it that there is always a stack of each. Where food runs out nobody does: then one cuts the next one off a piece of meat oneself
## (cutting/sheets.gd), and lays it there
func _stock(dt: float) -> void:
	if Stock.counts:
		return
	for i in _lies.size():
		var it := kitchen.thing(_lies[i]) if _lies[i] >= 0 else null
		if _lies[i] < 0 or it and it.shelved:
			_taken[i] = 0.0
			continue
		_taken[i] += dt
		if _taken[i] < SOON:
			continue
		_taken[i] = 0.0
		_next = _next + 1 if _next < 499 else STACKS
		while kitchen.thing(FIRST + _next):
			_next += 1
		if _friends():
			_say_lay.rpc(i, FIRST + _next)
		else:
			_lay(i, FIRST + _next, true)


## One push: the roll gives way where it is thin, and the next `n` slices of this stack are part of it
func press(s: Seat, stack: Slices, n: int) -> void:
	_lands(s, INF)
	var long := _press(s.number, stack.id, n, -1)
	if _friends():
		_say_press.rpc(s.number, stack.id, n, long)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_press(seat: int, id: int, n: int, long: int) -> void:
	if seat >= 0 and seat < seats.size() and n > 0 and n <= Slices.MOST and long >= 0 and long <= Roll.SLICES:
		_lands(seats[seat], INF)
		_press(seat, id, n, long)


## gives back how many slices long the meat was that had been there, once it was pushed together
func _press(seat: int, id: int, n: int, long: int) -> int:
	var s := seats[seat]
	if kitchen.thing(id) as Slices == null or s.away:
		return s.roll.kinds.size()
	var was := s.roll.kinds.size()
	long = s.roll.squeeze(long)
	s.coming = [id, n, Roll.GIVES + 0.02 if long < was else 0.0]
	var at := s.point(s.roll.top(), 0.0, 0.0)
	Sfx.play("slap", at, 0.6, randf_range(0.75, 0.95))
	Sfx.play("squish", at, 0.5, randf_range(0.8, 1.0) * (0.8 if long < was else 1.0))
	s.roll.push(0.8)
	_lands(s, 0.0)
	return long


## what was pushed on lies there now
func _lands(s: Seat, dt: float) -> void:
	if s.coming.is_empty():
		return
	s.coming[2] -= dt
	if s.coming[2] > 0.0:
		return
	var stack := kitchen.thing(s.coming[0]) as Slices
	if stack:
		for k in stack.take(mini(s.coming[1], Roll.SLICES - s.roll.kinds.size())):
			s.roll.press(k, 1)
		s.roll.joins()
	s.coming = []


## does this stand beside a roll, so that one can put the knife and the slices back there?
func beside(o: Object) -> bool:
	return o in _beside or o is Slices and (o as Slices).shelved


## one of the two long knives that live here. The one of the kitchen goes back to its own rest
func is_mine(it: Item) -> bool:
	return it.kind == "long_knife" and it.id >= FIRST and it.id < FIRST + 100


## Where a thing of mine belongs, for somebody who points there. Either knife may lie at the spit and at the tower, but only one at each. Null: nowhere here
func home_of(it: Item, at: Vector3) -> Variant:
	if not it is Slices:
		for r in _rests:
			if r.origin.distance_to(at) < 1.9 and not kitchen.items.any(func(o: Item) -> bool: return o != it and is_mine(o) and o.holders.is_empty() and o.global_position.distance_to(r.origin) < 0.12):
				return r
		return null
	var kinds := (it as Slices).kinds
	if Stock.counts:
		var to := _stump_for(it, at)
		var on := on_stump(to) if to >= 0 else null
		return null if to < 0 else _stump(to) * Transform3D(Basis(), Vector3(0, on.kinds.size() * Roll.THICK if on else 0.0, 0))
	var best := 0
	for i in STUMPS.size():
		if _lies[i] >= 0 and i % 2 == int(kinds.count(Roll.CHICKEN) * 2 > kinds.size()) and (_lies[best] < 0 or best % 2 != i % 2 or
				_stump(i).origin.distance_to(at) < _stump(best).origin.distance_to(at)):
			best = i
	return _stump(best) * Transform3D(Basis(), Vector3(0, Slices.MOST * Roll.THICK, 0))


## the stack that lies ready there, or null
func on_stump(i: int) -> Slices:
	var s := kitchen.thing(_lies[i]) as Slices if _lies[i] >= 0 else null
	return s if s and s.shelved and s.holders.is_empty() else null


## The nearest stump that is free, or has a stack of the same meat on it with room for these too. -1: none
func _stump_for(it: Slices, at: Vector3) -> int:
	var best := -1
	for i in STUMPS.size():
		if not kitchen.has_node(STUMPS[i][0]):
			continue
		var on := on_stump(i)
		if on and (on.kinds.size() + it.kinds.size() > Slices.MOST or is_bird(on) != is_bird(it)):
			continue
		if best < 0 or _stump(i).origin.distance_to(at) < _stump(best).origin.distance_to(at):
			best = i
	return best


static func is_bird(s: Slices) -> bool:
	return s.kinds.count(Roll.CHICKEN) * 2 > s.kinds.size()


## On every device: these slices lie on that stump now, alone or on top of those that lay there
@rpc("any_peer", "reliable", "call_remote", 4)
func _say_rests(i: int, id: int) -> void:
	var s := kitchen.thing(id) as Slices
	if s == null or i < 0 or i >= STUMPS.size() or not kitchen.has_node(STUMPS[i][0]):
		return
	var on := on_stump(i)
	if on and on != s:
		on.holds((on.kinds + s.kinds).slice(0, Slices.MOST))
		if kitchen.host():
			kitchen.vanish(s, true)
		return
	_lies[i] = id
	s.global_transform = Transform3D(s.global_basis.orthonormalized(), _stump(i).origin)
	s.home = s.global_transform
	s.reset_physics_interpolation()
	s.shelve(true)


## and there it is now: slices become part of the stack that lies there
func laid(it: Item, h: Hand) -> void:
	if it is Slices and Stock.counts:
		var to := _stump_for(it, it.global_position)
		Sfx.play("slap", it.global_position, 0.4, 0.7)
		kitchen.release(h)
		if to >= 0:
			if _friends():
				_say_rests.rpc(to, it.id)
			_say_rests(to, it.id)
		return
	if it is Slices:
		Sfx.play("slap", it.global_position, 0.4, 0.7)
		kitchen.vanish(it, true)
		return
	Sfx.play("iron", it.global_position, 0.3)
	it.home = it.global_transform
	kitchen.release(h)


## the roll that this body belongs to and that turns on its bar, or null
## is this right at the meat on a spit, where the embers shine on it?
func at_spit(p: Vector3) -> bool:
	for s in seats:
		if s.turns() and not s.away:
			var w := s.where(p)
			if w.z < 0.10 and w.x > -0.05 and w.x < Roll.LONG + 0.25:
				return true
	return false


func seat_of(o: Object) -> Seat:
	var s := _owner(o)
	return s if s and not s.away and s.turns() else null


## The same for whoever comes with slices: stones, slab and wheel count too, one doesn't have to hit the bare bar
func seat_near(o: Object) -> Seat:
	var s := seat_of(o)
	if s == null and o in _beside and not o is Slices:
		for t in seats:
			if o == t.on.stones or o == t.on.wheel:
				s = t if not t.away and t.turns() else null
	return s


func _owner(o: Object) -> Seat:
	for s in seats:
		if s.body == o:
			return s
	return null


# ------------------------------------------------------------ making room for a whole animal

## Something else goes on the long spit: the roll lies down at this place, along its x, as high as a full roll's middle. There it neither cooks nor
## is it shaved. Whoever calls it, one device or all of them: friends hear of it, and twice is as good as once. False: there is no roll on the spit
func put_away(at: Transform3D) -> bool:
	var s := _lying()
	if s == null:
		return false
	if s.away:
		return true
	at = at.orthonormalized()
	at.origin -= at.basis.y * (Roll.WIDE - _lowest(s))                    # a thin one lies lower
	if _friends():
		_say_place.rpc(s.number, true, at, s.moves + 1)
	_place(s, true, at, s.moves + 1)
	return true


## it goes back on its bar. False: something else is still on it, or the roll is there already
func put_back() -> bool:
	var s := _lying()
	if s == null or not s.away or not s.on.is_free():
		return false
	_place(s, false, Transform3D(), s.moves + 1)
	if _friends():
		_say_place.rpc(s.number, false, Transform3D(), s.moves)
	return true


## does the roll lie beside the spit?
func is_away() -> bool:
	var s := _lying()
	return s != null and s.away


## the roll that lies beside the spit, if this is its body
func resting(o: Object) -> Seat:
	var s := _owner(o)
	return s if s and s.away else null


func _lying() -> Seat:
	for s in seats:
		if s.on is Spit:
			return s
	return null


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_place(n: int, away: bool, at: Transform3D, moves: int) -> void:
	if n < 0 or n >= seats.size() or not at.is_finite() or moves <= seats[n].moves:
		return
	_place(seats[n], away, at.orthonormalized(), moves)


func _place(s: Seat, away: bool, at: Transform3D, moves: int, soft := true) -> void:
	s.moves = moves
	s.from_ = s.load_.global_transform
	for who: int in _ribbons:                                             # what hangs on a blade falls before the roll goes
		var r: Ribbon = _ribbons[who]
		if r.seat == s.number and r.long > 0.0:
			_break(s, r)
	if away:
		if s.turns():
			s.on.take_off()
		if s.load_.get_parent() == null:
			s.aside.add_child(s.load_)
		s.aside.global_transform = Transform3D(Basis(at.basis.y.cross(at.basis.x), at.basis.y, at.basis.x), at.origin)
		s.load_.transform = Transform3D(Basis(Vector3.BACK, s.roll.turned_), Vector3.ZERO)
		s.frame = s.aside
	else:
		s.frame = s.on.frame
		_hang(s)
	s.away = away
	s.body.reparent(s.frame, false)
	s.way_ = 0.0 if soft else 1.0
	if soft:
		s.load_.global_transform = s.from_
		Sfx.play("soft", s.from_.origin, 0.6, 0.6)


## back on the bar, as soon as that is free
func _hang(s: Seat) -> void:
	if not s.on.is_free():
		return
	if s.load_.get_parent():
		s.load_.get_parent().remove_child(s.load_)
	s.on.put_on(s.load_)
	s.aside.visible = true


## from its middle to where it lies on
func _lowest(s: Seat) -> float:
	var most := Roll.LEAST
	for i in 9:
		most = maxf(most, s.roll.touch(s.roll.long() * i / 8.0, -PI * 0.5 - s.roll.turned_))
	return most


## lifted over and laid down, not switched
func _moves(s: Seat, dt: float) -> void:
	if not s.away and not s.turns() and s.on.is_free():                   # a friend's sheep still was on it
		s.from_ = s.load_.global_transform
		s.way_ = 0.0
		_hang(s)
	if s.way_ >= 1.0:
		return
	s.way_ = minf(1.0, s.way_ + dt / 0.65)
	var to := s.frame.global_transform * Transform3D(Basis(Vector3.BACK, s.roll.turned_), Vector3.ZERO)
	var k := smoothstep(0.0, 1.0, s.way_)
	var now := Transform3D(Basis(s.from_.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k)), s.from_.origin.lerp(to.origin, k) + Vector3.UP * 0.12 * sin(PI * k))
	s.load_.global_transform = to if s.way_ >= 1.0 else now
	if s.way_ >= 1.0:
		Sfx.play("wood", to.origin, 0.5, 0.7)


# ------------------------------------------------------------ every frame

func _process(dt: float) -> void:
	if not here:
		return
	for s in seats:
		_moves(s, dt)
		_lands(s, dt)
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
	if kitchen.host():
		_stock(dt)
	if kitchen.host() and _friends():
		_tell += dt
		if _tell > TELL:
			_tell = 0.0
			_told = (_told + 1) % (Roll.SECTORS * maxi(1, seats.size()))
			var s := seats[_told / Roll.SECTORS]
			_say_sector.rpc(s.number, _told % Roll.SECTORS, s.roll.cuts, s.roll.kinds.size(), s.roll.pack_sector(_told % Roll.SECTORS), s.pile.strips.size() if _calm(s) else -1, s.pile.grams)


## the heat along the roll
func _rises(s: Seat) -> void:
	var low := s.fire.angle()
	for i in Roll.RINGS:
		s.rises[i] = Heat.at(kitchen, s.point(i * Roll.GAP, low, Roll.WIDE))


func _cook(s: Seat) -> void:
	if s.away:
		s.rises.fill(0.0)
	var drops := s.roll.cook(STEP, s.rises, s.fire.rotated(-s.angle()))
	s.roll.paint.set_shader_parameter("hot", s.roll.hot)
	s.roll.paint.set_shader_parameter("to_fire", s.frame.global_basis * Vector3(s.fire.x, s.fire.y, 0.0))
	if drops.is_empty():
		return
	s.owed += drops[0]
	if s.owed > DROP:
		s.owed = randf_range(-0.5, 0.2) * DROP
		s.on.drip(s.point(drops[1] * Roll.GAP, -PI * 0.5, Roll.WIDE * 0.96))


func _smokes(dt: float) -> void:
	var from := []
	var loud := 0.0
	for s in seats:
		if s.roll.hot < 0.15:
			continue
		loud += s.roll.hot
		for k in 2:
			var up := s.point(s.roll.long() * (0.27 + 0.46 * k), PI * 0.5, Roll.WIDE * 0.9)
			if s.stands():
				up = s.point(s.roll.long() * (0.96 - 0.3 * k), 0.5 - k, Roll.WIDE * 0.9)
			from.append([up, 0.20, clampf(s.roll.hot * 2.6, 0.0, 1.0)])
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
	if s.away:
		return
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
	var t := Time.get_ticks_msec()
	if r.got.volume > 0.0 and t > r.heard:                 # one stroke of the blade after the other
		r.heard = t + randi_range(170, 260)
		Sfx.play("knife_saw", s.point(r.at.x, r.at.y + s.angle(), r.at.z), 0.45, lerpf(0.85, 1.15, clampf(r.got.brown, 0.0, 1.0)))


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


## Hassan: "mostly smaller (shorter) with some bigger ones". `luck`: 0 to 1
static func _breaks_at(luck: float) -> float:
	if luck < 0.74:
		return lerpf(0.024, 0.052, luck / 0.74)
	if luck < 0.93:
		return lerpf(0.058, 0.082, (luck - 0.74) / 0.19)
	return lerpf(0.105, 0.140, (luck - 0.93) / 0.07)


## it tears off, and into as many pieces as it weighs
func _break(s: Seat, r: Ribbon) -> void:
	var one := _line(r)
	var e := _edge(s, r)
	var grams := r.got.grams()
	r.number += 1
	r.got = Roll.Shaved.new()
	r.long = 0.0
	r.miss = 0.0
	r.most = _breaks_at(fmod(r.number * 0.618034, 1.0))
	if one[Strips.LONG] < 0.010 or grams < 1.5:
		return
	var side := clampi(roundi(one[Strips.WIDE] / 0.029), 1, 3)
	var n := clampi(roundi(grams / (Strips.grams(one) / side * 0.95)), 1, MOST)      # a thick one falls apart in layers
	for j in n:
		var c := one.duplicate()
		var luck := fmod(one[Strips.SEED] * (7.0 + j * 3.0) + j * 0.37, 1.0)
		c[Strips.SEED] = luck
		c[Strips.WIDE] = one[Strips.WIDE] / side * lerpf(0.9, 1.15, luck)
		c[Strips.LONG] = one[Strips.LONG] * lerpf(0.70, 1.15, fmod(luck * 5.0, 1.0))
		c[Strips.BROWN] = clampf(one[Strips.BROWN] * lerpf(0.85, 1.15, fmod(luck * 9.0, 1.0)), 0.0, 1.25)
		var at := e * Transform3D(Basis(), Vector3(0, 0.004 * (j / side), (j % side - (side - 1) * 0.5) * one[Strips.WIDE] / side)) * Strips.end_of(c).affine_inverse()
		_let_fall(s, c, at, luck)
	if one[Strips.LONG] > 0.045 or r.number % 3 == 0:
		Sfx.play("crust", e.origin, 0.10 + 0.15 * one[Strips.BROWN], randf_range(1.1, 1.4))


func _let_fall(s: Seat, c: PackedFloat32Array, at: Transform3D, luck: float) -> void:
	if _falling.size() >= _fly.room() - 6:
		return
	var p := s.pan.global_transform.affine_inverse() * at.origin
	var to := Vector2(clampf(p.x + (luck - 0.5) * (0.34 if s.stands() else 0.09), -PAN.x + 0.03, PAN.x - 0.03), (fmod(luck * 17.0, 1.0) - 0.5) * PAN.y * 1.3)
	var full := s.pile.grams > FULL                                        # then it falls over the side
	if full:
		to.y = PAN.y + 0.10 + 0.12 * fmod(luck * 17.0, 1.0)
	var end := s.pan.global_transform * Vector3(to.x, 0.0 if full else s.pile.top(to.x, to.y) + 0.012, to.y)
	if full:
		end.y = Clearing.high(Vector2(end.x, end.z)) + 0.01
	var up := 0.15 + 0.35 * fmod(luck * 23.0, 1.0)
	var t := (up + sqrt(maxf(0.01, up * up + 2.0 * FALLS * (at.origin.y - end.y)))) / FALLS
	var v := (end - at.origin) / t
	v.y = up
	var spin := (at.basis.z * lerpf(-3.0, -9.0, luck) + at.basis.x * lerpf(-3.0, 3.0, fmod(luck * 31.0, 1.0)))
	_falling.append({s = c, seat = s.number, at = at, v = v, spin = spin, t = 0.0, end = t, to = to, lost = full})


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
		if w.i >= s.pile.places.size():
			_settling.remove_at(k)
			continue
		var there: Transform3D = s.pile.places[w.i]
		s.heap.move(w.i % s.heap.room(), there if w.t >= 1.0 else (w.from as Transform3D).interpolate_with(there, w.t * (2.0 - w.t)))
		if w.t >= 1.0:
			_settling.remove_at(k)


func _land(s: Seat, f: Dictionary, now: Transform3D) -> void:
	if not f.lost:
		s.pile.add(f.s, f.to.x, f.to.y)
		var i := s.pile.strips.size() - 1
		var from := s.pan.global_transform.affine_inverse() * now
		s.heap.put(i % s.heap.room(), from, f.s)
		s.heap.show_only(mini(i + 1, s.heap.room()))
		_settling.append({seat = s.number, i = i, from = from, t = 0.0})
	Sfx.play("soft", now.origin, randf_range(0.05, 0.12), randf_range(1.2, 1.6))


# ------------------------------------------------------------ a handful

func pan_of(o: Object) -> Seat:
	for s in seats:
		if s.pan_body == o:
			return s
	return null


## the same, but a hand's breadth beside it counts, too
func pan_at(hit: Dictionary) -> Seat:
	var s := pan_of(hit.collider)
	if s or hit.collider is Item and not hit.collider is SpitWheel:
		return s
	for o in seats:
		if o.pan:
			var p := o.pan.to_local(hit.position)
			if absf(p.x) < PAN.x + 0.05 and absf(p.z) < PAN.y + 0.07 and absf(p.y) < 0.10:
				return o
	return null


## a place in the pan near this one where there is a lot
func best_in(s: Seat, at: Vector3) -> Vector3:
	var p := s.pan.to_local(at)
	var best := Vector2(clampf(p.x, -PAN.x + 0.05, PAN.x - 0.05), 0.0)
	var most := -INF
	for t in s.pile.places:
		var worth := t.origin.y - absf(t.origin.x - p.x) * 0.5
		if worth > most:
			most = worth
			best = Vector2(t.origin.x, t.origin.z)
	return s.pan.to_global(Vector3(best.x, s.pile.top(best.x, best.y), clampf(best.y, -0.03, 0.03)))


## Takes the strips round this place out of the pan. The thing it gives back lies there, for the hand to take
func scoop_up(s: Seat, at: Vector3) -> Shavings:
	var p := s.pan.to_local(at)
	var got := s.pile.take_near(Shavings.HANDFUL, Vector2(p.x, p.z))
	if got.is_empty():
		return null
	_show_pile(s)
	var id := kitchen.new_id()
	var place := Transform3D(Basis(Vector3.UP, randf() * TAU), at + Vector3.DOWN * 0.012)
	var b := Shavings.pack_strips(got)
	if _friends():
		_say_handful.rpc(s.number, id, place, s.pile.pack(), b)
	return _handful(id, place, b)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_handful(n: int, id: int, place: Transform3D, rest: PackedByteArray, b: PackedByteArray) -> void:
	if n < 0 or n >= seats.size() or kitchen.thing(id):
		return
	seats[n].pile.unpack(rest)
	_show_pile(seats[n])
	_handful(id, place, b).set_boss(multiplayer.get_remote_sender_id())


func _handful(id: int, place: Transform3D, b: PackedByteArray) -> Shavings:
	var it: Shavings = kitchen.make("shavings", id, place)
	it.heap(Shavings.read_strips(b))
	it.heat.set_heat(68.0, _now())
	Sfx.play("squish", place.origin, 0.35, randf_range(1.1, 1.3))
	return it


func _now() -> float:
	var m := Morsels.at(kitchen)
	return m.now if m else 0.0


## one heap comes on to another one
func join(from: Shavings, to: Shavings) -> void:
	if not is_instance_valid(from) or not is_instance_valid(to):
		return
	if _friends():
		_say_join.rpc(to.id, from.pack())
	_join(to, from.pack())
	kitchen.vanish(from)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_join(id: int, b: PackedByteArray) -> void:
	if kitchen.thing(id) is Shavings:
		_join(kitchen.thing(id), b)


func _join(to: Shavings, b: PackedByteArray) -> void:
	to.heap(Shavings.read_strips(b))
	Sfx.play("soft", to.global_position, 0.3, randf_range(0.9, 1.1))


# ------------------------------------------------------------ into a bread

func room_in(b: Flatbread, grams: float) -> bool:
	return b.roll.w < 0.9 and b.eaten <= 0.0 and WrapFilling.grams_in(b) + grams <= WrapFilling.MOST


## how high the meat lies in it
func high_in(b: Flatbread) -> float:
	return (_bundles[b.id] as WrapFilling).high() if _bundles.has(b.id) and is_instance_valid(_bundles[b.id]) else 0.0


## a handful goes into a bread. The one who does it says so, the bread tells everybody
func fill(from: Shavings, b: Flatbread) -> void:
	if not is_instance_valid(from) or not is_instance_valid(b):
		return
	var was := high_in(b)
	from.skin.visible = false
	b.put_in({place = Vector3(0, was, 0), length = WrapFilling.HALF.x * 2.0, width = WrapFilling.HALF.y * 2.0, thick = snappedf(WrapFilling.thick(from.grams()), 0.001),
			turn = 0.0, grams = snappedf(from.grams(), 0.1), bites = from.bites(_now()), own = from.pack(), by = "shawarma", what = "shawarma", dish = ["shawarma", "coals"]})
	kitchen.vanish(from)


func _new_thing(n: Node) -> void:
	if n is Flatbread and not n.filled.is_connected(_in_bread):
		n.filled.connect(_in_bread.bind(n))
		if n.filling:
			_in_bread(n)


## what is drawn in this bread
func bundle_of(b: Flatbread) -> WrapFilling:
	if not (_bundles.has(b.id) and is_instance_valid(_bundles[b.id])):
		var one := WrapFilling.new(b)
		b.skin.add_child(one)
		_bundles[b.id] = one
	return _bundles[b.id]


## salt and pieces out of a bowl on to what is in a bread, see strew/strew.gd
func strewn(on: Item, what: String, grams: float, place: Vector3) -> bool:
	return topping.strewn(on, what, grams, place)


## those pieces are drawn here where they lie, so the falling ones needn't stay
func keeps(on: Item, what: String) -> bool:
	return topping.is_piece(what) and topping.bread_of(on) != null


## something lies in this bread now, or it was emptied. For everybody
func _in_bread(b: Flatbread) -> void:
	if not (_bundles.has(b.id) and is_instance_valid(_bundles[b.id])) and not b.filling.any(func(e: Dictionary) -> bool: return e.get("by", "") == "shawarma"):
		return
	var one := bundle_of(b)
	var had := one.pile.strips.size()
	one.look()
	if one.pile.strips.size() > had:
		Sfx.play("soft", b.global_position, 0.35, randf_range(0.9, 1.1))
		for i in 3:
			b.soak(b.global_transform * b.over_it(Vector3(randf_range(-0.02, 0.02), 0, randf_range(-0.07, 0.07))).origin, 1.2, FAT)


## what it is to whoever eats it, see cooking/dish.gd
func eats(thing: Item) -> Dictionary:
	if not thing is Shavings:
		return {}
	var now := _now()
	return {what = "shawarma", how = "coals", bites = (thing as Shavings).bites(now), heat = (thing as Shavings).heat.heat(now)}


# ------------------------------------------------------------ friends

## The host says how one part of a roll after the other is getting on. Only while both have seen the same cuts, or a cut would close again.
## Who stays different for a while (two pressed or cut in the same moment) asks for the whole roll
@rpc("authority", "unreliable", "call_remote", 4)
func _say_sector(n: int, c: int, cuts: int, slices: int, b: PackedByteArray, pieces: int, grams: float) -> void:
	if n >= seats.size():
		return
	var r := seats[n].roll
	if pieces >= 0 and _calm(seats[n]):                                    # the same in the pans, too: a ribbon may have torn a moment later here
		_less[n] = 0 if pieces == seats[n].pile.strips.size() and absf(grams - seats[n].pile.grams) < 4.0 else _less.get(n, 0) + 1
		if _less[n] > 6:
			_less[n] = 0
			_ask_pile.rpc_id(1, n)
	if r.cuts == cuts and r.kinds.size() == slices:
		r.unpack_sector(c, b)
		_odd[n] = 0
		return
	_odd[n] = _odd.get(n, 0) + 1
	if _odd[n] > 6:
		_odd[n] = 0
		_ask.rpc_id(1, n)


@rpc("any_peer", "reliable", "call_remote", 4)
func _ask(n: int) -> void:
	if kitchen.host() and n >= 0 and n < seats.size():
		_say_roll.rpc_id(multiplayer.get_remote_sender_id(), n, seats[n].roll.pack())


@rpc("any_peer", "reliable", "call_remote", 4)
func _ask_pile(n: int) -> void:
	if kitchen.host() and n >= 0 and n < seats.size():
		_say_pile.rpc_id(multiplayer.get_remote_sender_id(), n, seats[n].pile.pack())


@rpc("authority", "reliable", "call_remote", 4)
func _say_roll(n: int, roll: PackedByteArray) -> void:
	if n < seats.size():
		var was := seats[n].roll.turned_
		seats[n].roll.unpack(roll)
		seats[n].roll.turned_ = was


@rpc("authority", "reliable", "call_remote", 4)
func _say_pile(n: int, pile: PackedByteArray) -> void:
	if n < seats.size():
		seats[n].pile.unpack(pile)
		_show_pile(seats[n])


## nothing is being shaved off it, and nothing falls
func _calm(s: Seat) -> bool:
	return not _falling.any(func(f: Dictionary) -> bool: return f.seat == s.number) and not _ribbons.values().any(func(r: Ribbon) -> bool: return r.seat == s.number and r.age < 0.6)


## what one can still shave off the rolls, for those who order
func ready_foods() -> Array:
	var out := []
	for s in seats:
		if s.roll.kinds.size() >= ENOUGH and not s.away:
			out.append("marinated_chicken" if s.roll.kinds.count(Roll.CHICKEN) * 2 > s.roll.kinds.size() else "marinated_beef")
	return out


const ENOUGH := 8                            # slices: a few wraps


## The save: where food runs out the rolls, what lies in the pans, and the stacks on their stumps stay as they were. Else all of it begins anew with the game
func keep() -> Dictionary:
	if not Stock.counts or seats.is_empty():
		return {}
	return {rolls = seats.map(func(s: Seat) -> PackedByteArray: return s.roll.pack()), pans = seats.map(func(s: Seat) -> PackedByteArray: return s.pile.pack()),
		stumps = range(STUMPS.size()).map(func(i: int) -> PackedByteArray: return on_stump(i).kinds if on_stump(i) else PackedByteArray())}


func kept(w: Dictionary) -> void:
	_kept = w if Stock.counts else {}
	if seats:
		_as_kept()


var _kept := {}                              # spit and tower may have to be built first


func _as_kept() -> void:
	var w := _kept
	_kept = {}
	for s in seats:
		if s.number < w.get("rolls", []).size():
			s.roll.unpack(w.rolls[s.number])
			s.pile.unpack(w.pans[s.number])
			_show_pile(s)
	for i in STUMPS.size() if w.has("stumps") else 0:
		if on_stump(i):
			if w.stumps[i].is_empty():
				kitchen.vanish(on_stump(i))
			else:
				on_stump(i).holds(w.stumps[i])


## who comes late asks for the rolls by itself: with them the kitchen would not fit into one message
func pack() -> Array:
	return [here, range(STUMPS.size()).map(func(i: int) -> int: return _lies[i] if on_stump(i) else -1), seats.map(func(s: Seat) -> Array: return [s.away, _lies_at(s), s.moves])]


## the place that was said for it
func _lies_at(s: Seat) -> Transform3D:
	if not s.away:
		return Transform3D()
	var f := s.aside.global_transform
	return Transform3D(Basis(f.basis.z, f.basis.y, -f.basis.x), f.origin)


func unpack(w: Array) -> void:
	here = w[0]
	_lies = w[1]
	for id: int in _lies:
		if kitchen.thing(id):
			kitchen.thing(id).shelve(true)
	for i in mini(seats.size(), w[2].size()):
		var at: Array = w[2][i]
		if at[2] >= seats[i].moves and at[0] != seats[i].away:
			_place(seats[i], at[0], at[1], at[2], false)
		seats[i].moves = maxi(seats[i].moves, at[2])
	if _friends() and not kitchen.host():                    # (the host unpacks too, when it opens a saved cart)
		for s in seats:
			_ask.rpc_id(1, s.number)
			_ask_pile.rpc_id(1, s.number)


## starting over: a full roll, an empty pan
func tidy() -> void:
	for it in kitchen.items.duplicate():
		if it is Slices and not it.shelved and it.holders.is_empty():
			kitchen.vanish(it, true)
	for s in seats:
		if s.away:
			_place(s, false, Transform3D(), s.moves + 1, false)
			if _friends():
				_say_place.rpc(s.number, false, Transform3D(), s.moves)
		s.pile.clear()
		_show_pile(s)
		fresh_roll(s.number, 1 if s.stands() else 0, AT_FIRST)
		if _friends():
			_say_roll.rpc(s.number, s.roll.pack())
			_say_pile.rpc(s.number, s.pile.pack())


func _show_pile(s: Seat) -> void:
	_settling = _settling.filter(func(w: Dictionary) -> bool: return w.seat != s.number)
	var n := s.pile.strips.size()
	for i in range(maxi(0, n - s.heap.room()), n):
		s.heap.put(i % s.heap.room(), s.pile.places[i], s.pile.strips[i])
	s.heap.show_only(mini(n, s.heap.room()))
