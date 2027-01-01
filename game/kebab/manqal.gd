class_name Manqal
extends Node3D
## Kebab, the Iraqi way: a long trough of coals on legs, the skewers that lie across it, the bowl of meat, the fan, the charcoal.
## It stands on the ground and is long enough for two or three cooks side by side. At their right it ends in a board for bread and sumac.
## A piece of the kitchen that brings itself, see core/plugs.gd. Everything about kebab that travels between friends goes through here.
##
## For others: heat_at() and heat_under() (pots and bread over it), add_coal(), drip() (fat from a roast), lay() and the skewers in `slots`.
## It can come and go in a running game (Kitchen.bring_part, drop_part), and it can be moved: stand_at().
## Zero is LEGS over the ground under the middle of the coals, -Z is the cook's side, +X (at the cook's left) the hot end.

const FIRST := 36000             # numbers nobody else gives away: under those of the crates, over those of the four seats
const HANDFUL := 185.0           # grams
const LEGS := 0.725              # these numbers are in tools/art/manqal.py too
const OFF := 0.22                # so far the middle of the coals is from the middle of the whole thing, whose other end is the board
const PLACES := 16               # irons lie side by side
const SKEWERS := 12              # so many there are; Butcher.RACK of them wait over the block
const APART := 0.090
const MID := (PLACES - 1) * 0.5
const RIM := 0.1945              # so high the irons lie
const GRIP := -0.233             # and there they leave their grips
const HALF := Vector3(0.77, 0.20, 0.228)
const BURNS := 0.0009            # on a journey charcoal is used up: after a day of glowing a full bed is down to its embers
const BED := 0.745               # half of the coals
const SHELF := -0.48             # the shelf between the legs
const BOARD := Rect2(-1.21, -0.24, 0.426, 0.48)      # the board: x and z
const BOARD_TOP := 0.194
const LAMP := Vector3(0.901, 0.822, 0.161)            # the flame
const HOOK := Vector3(0.81, 0.565, 0.186)            # the fan hangs here
const COOK_STEP := 0.25
const STEPS := 8
const TELL := 0.7

enum { BASIN, SKEWER = 1, FAN = 9, CHARCOAL = 10, BRAND = 11, WATER = 12, KNIFE = 13, SUMAC = 14, MORE = 20 }

var kitchen: Kitchen
var coals := Coals.new(2, BED)
var slots := []                  # PLACES of {id, roll, goal, wait, again}: who lies there and how far it is turned round
var board: KebabBoard
var _together := Many.new(PLACES)     # the irons in the notches
var butcher := Butcher.new()     # the block behind you, where the meat is made
var irons := Irons.new()         # tomatoes, onions and lumps of meat on the skewers
var wraps := Wraps.new()         # off the iron again, and what lies in a bread
var dusting := Dusting.new()     # sumac on the onion, to be seen
var _body := Trough.new()
var _lamp := OmniLight3D.new()
var _flame := MeshInstance3D.new()
var _blocks: Array[Vector3] = []
var _t := 0.0
var _next := 0
var _tell := 0.0
var _turn_told := 0
var _smoke := Wisps.new()
var _falling := []               # [Meat, speed, seconds since it landed]


## the trough itself, for whoever points at it
class Trough:
	extends StaticBody3D


func _ready() -> void:
	for i in PLACES:
		slots.append({id = -1, roll = 0.0, goal = 0.0, wait = false, again = 0.0, out = 0.0})
	for part: String in ["Manqal", "Manqal_Under"]:
		var m := Paint.part("res://kebab/manqal.glb", part)
		m.material_override = Paint.mat("res://kebab/manqal.png")
		m.layers = 1 if part == "Manqal" else 2                  # the coals shine on layer 1 only: their light doesn't go through the iron
		add_child(m)
	add_child(coals)
	var holes := Paint.part("res://kebab/manqal.glb", "Manqal_Holes")
	var hm := ShaderMaterial.new()
	hm.shader = preload("res://kebab/holes.gdshader")
	hm.set_shader_parameter("state", coals.picture())
	holes.material_override = hm
	holes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(holes)
	add_child(_together)
	_body.collision_layer = 1
	_body.collision_mask = 0
	var h := HALF
	for b: Array in [[Vector3(0, 0.045, 0), Vector3(h.x - 0.02, 0.045, h.z - 0.02)], [Vector3(0, 0.12, h.z - 0.008), Vector3(h.x, 0.07, 0.008)], [Vector3(0, 0.12, 0.008 - h.z), Vector3(h.x, 0.07, 0.008)],
			[Vector3(h.x - 0.008, 0.12, 0), Vector3(0.008, 0.075, h.z)], [Vector3(0.008 - h.x, 0.12, 0), Vector3(0.008, 0.075, h.z)],
			[Vector3(-0.225, SHELF - 0.012, 0), Vector3(0.98, 0.012, 0.21)], [Vector3(-0.97, SHELF + 0.13, 0.02), Vector3(0.14, 0.13, 0.13)]]:
		var c := CollisionShape3D.new()
		var x := BoxShape3D.new()
		x.size = b[1] * 2.0
		c.shape = x
		c.position = b[0]
		_body.add_child(c)
	add_child(_body)
	_light_lamp()
	board = KebabBoard.new()
	board.name = "Table_manqal"
	stand_at(Places.at("manqal"))
	kitchen.tables.append(board)
	kitchen.add_child(board)
	var sm := _smoke.material_override as ShaderMaterial
	sm.shader = preload("res://kebab/smoke.gdshader")
	_smoke.top_level = true
	add_child(_smoke)
	butcher.name = "Butcher"
	butcher.kitchen = kitchen
	add_child(butcher)
	irons.name = "Irons"
	irons.kitchen = kitchen
	irons.manqal = self
	add_child(irons)
	wraps.name = "Wraps"
	wraps.kitchen = kitchen
	wraps.manqal = self
	add_child(wraps)
	dusting.name = "Dusting"
	dusting.kitchen = kitchen
	dusting.manqal = self
	add_child(dusting)
	_bring()


func _exit_tree() -> void:
	for b in _blocks:
		kitchen.blocks.erase(b)


## The whole manqal goes to another place, with its coals, the irons in its notches, its lamp, its board and the fan on its hook. `ground`: the
## middle of it on the ground, -Z where the cooks stand. Every machine calls it, every frame if somebody pushes. Loose things on its board or its
## shelf are things like any others: on_it() says which, whoever moves it takes them along. Where they belong goes with it here
func stand_at(ground: Transform3D) -> void:
	var to := ground * Transform3D(Basis(), Vector3(OFF, LEGS, 0))
	var way := to * transform.affine_inverse()
	for it in kitchen.items if is_inside_tree() else []:
		if _is_on(it.home.origin):
			var there := it.shelved and it.global_position.distance_to(it.home.origin) < 0.02
			it.home = way * it.home
			if there and slot_of(it.id) < 0:
				it.global_transform = it.home
				it.reset_physics_interpolation()
	transform = to
	board.goes_to(transform)
	for b in _blocks:
		kitchen.blocks.erase(b)
	_blocks.clear()
	for x: float in [-0.60, -0.20, 0.20, 0.60]:
		var p := transform * Vector3(x, 0, 0)
		_blocks.append(Vector3(p.x, p.z, 0.44))
	kitchen.blocks.append_array(_blocks)
	reset_physics_interpolation()


## what goes along when a cook moves the manqal or the butcher's block, see moves/
func station_takes(station: String) -> Array:
	return [butcher] if station == "block" else []


func station_moved(station: String, by: Transform3D) -> void:
	if station == "manqal":
		for i in _blocks.size():                             # moves/ has already moved these
			var q := by * Vector3(_blocks[i].x, 0, _blocks[i].y)
			_blocks[i] = Vector3(q.x, q.z, _blocks[i].z)
		stand_at(Places.at("manqal"))
	elif station == "block":
		butcher.turn = butcher.table.turn + PI


func _is_on(place: Vector3) -> bool:
	var p := transform.affine_inverse() * place
	return p.x > BOARD.position.x - 0.03 and p.x < HOOK.x + 0.05 and absf(p.z) < 0.25 and p.y > SHELF - 0.03 and p.y < 0.75


## what lies loose on it and isn't in a notch or on its hook: bread, sumac, the charcoal
func on_it() -> Array[Item]:
	var out: Array[Item] = []
	for it in kitchen.items:
		if it.holders.is_empty() and it.inside == null and not it.shelved and slot_of(it.id) < 0 and _is_on(it.global_position):
			out.append(it)
	return out


func _light_lamp() -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_flame.mesh = q
	var s := ShaderMaterial.new()
	s.shader = preload("res://look/flame.gdshader")
	s.set_shader_parameter("grit", preload("res://assets/scans/stone.png"))
	s.set_shader_parameter("dots", Vector2(9, 13))
	_flame.material_override = s
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame.transform = Transform3D(Basis.from_scale(Vector3(0.030, 0.052, 0.030)), LAMP)
	add_child(_flame)
	_lamp.light_color = Color("ffc795")
	_lamp.omni_range = 2.8
	_lamp.omni_attenuation = 1.2
	_lamp.position = LAMP + Vector3(-0.05, 0.06, -0.06)
	add_child(_lamp)


## where the i-th skewer lies, in the world, turned by `roll`
func place_of(i: int, roll := 0.0) -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.BACK, roll), Vector3(slot_x(i), RIM, GRIP))


func _bring() -> void:
	var on := func(x: float, y: float, z: float, turn := 0.0) -> Transform3D:
		return transform * Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(x, y + 0.002, z))
	kitchen.make("basin", FIRST + BASIN, butcher.place(Butcher.BASIN))
	kitchen.make("water_bowl", FIRST + WATER, butcher.place(Vector2(-0.215, -0.225), 40.0))
	kitchen.make("sumac_bowl", FIRST + SUMAC, on.call(-1.150, BOARD_TOP, 0.175, 25))
	kitchen.make("knife", FIRST + KNIFE, butcher.place(Vector2(0.09, -0.235), 0.0, 0.014) * Transform3D(Basis(Vector3.UP, 1.42) * Basis(Vector3.BACK, PI / 2), Vector3.ZERO)).set_meta("elsewhere", true)      # not on the rest beside the board
	for i in SKEWERS:
		kitchen.make("skewer", iron(i), place_of(i))
		_put_away(i)
	kitchen.make("fan", FIRST + FAN, transform * Transform3D(Basis(Vector3.RIGHT, 0.05 - PI / 2), HOOK)).shelve(true)      # by the end of its stick, the leaf down
	kitchen.make("charcoal", FIRST + CHARCOAL, on.call(0.57, SHELF, -0.125, 20))
	kitchen.make("brand", FIRST + BRAND, Brand.in_fire()).shelve(true)


## the number of the i-th skewer
static func iron(i: int) -> int:
	return FIRST + (SKEWER + i if i < 8 else MORE + i - 8)


## a bare skewer where it belongs: the first ones across the trough, the rest on the rack over the block, so that there is room for whatever else is grilled
func _put_away(i: int) -> void:
	var it := kitchen.thing(iron(i))
	if i < SKEWERS - Butcher.RACK:
		_lay(it.id, i, 0.0)
	else:
		var was := slot_of(it.id)
		if was >= 0:
			slots[was].id = -1
		it.home = butcher.rack(i - SKEWERS + Butcher.RACK)
		it.global_transform = it.home
		it.reset_physics_interpolation()
		it.shelve(true)


## a good mixture, for tests
static func first_mix() -> Mix:
	return Mix.new({lamb = 900.0, tail_fat = 260.0, onion = 130.0, parsley = 40.0}, 1.0, 1.0, 0.5)


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


# ------------------------------------------------------------ what others may ask

func heat_at(place: Vector3, facing := Vector3.ZERO) -> float:
	var p := to_local(place)
	if p.y < 0.03 or p.y > 0.62 or absf(p.x) > HALF.x + 0.10 or absf(p.z) > HALF.z + 0.10:
		return 0.0
	var out := maxf(absf(p.x) - BED, absf(p.z) - Coals.HALF.y)
	return coals.rises(p.x, p.z) * (1.0 - smoothstep(0.22, 0.60, p.y)) * (1.0 - smoothstep(-0.02, 0.09, out)) * Heat.seen(facing, Vector3.DOWN)


## a pot that stands in the coals or on the edges
func heat_under(v: Item) -> float:
	return heat_at(v.global_position + Vector3.UP * 0.02) * 0.95


## charcoal for it, `glowing`: it burns already (0..1). `x`: where, metres from its middle, to +x it gets hottest
func add_coal(kg: float, glowing := 0.0, x := 0.0) -> void:
	_tip(x, 0.0, kg, glowing)
	if _friends():
		_say_tip.rpc(x, 0.0, kg, glowing)


## fat that drips into it from somewhere above, grams
func drip(place: Vector3, g: float) -> void:
	var p := to_local(place)
	if absf(p.x) < BED and absf(p.z) < Coals.HALF.y:
		coals.speck(1, p, Vector3.ZERO, 2.0, 0.0035 + 0.0015 * minf(g, 2.0))


## salt and spices that fall on to the meat, see input/jobs/sprinkle.gd
func strewn(thing: Item, what: String, grams: float, place := Vector3.ZERO) -> bool:
	if kitchen.parts.any(func(p: Node) -> bool: return p != self and p.has_method("keeps") and p.keeps(thing, what)):      # pickles in a bread: they are drawn piece by piece
		return false
	return butcher.strew(wraps.nearest(thing, place), what, grams, place)


## what it is to whoever eats it, see cooking/dish.gd
func eats(thing: Item) -> Dictionary:
	return wraps.eats(thing)


func eaten_from(thing: Item, share: float) -> void:
	wraps.eaten_from(thing, share)


## what a traveler's fingers take off a plate, see travelers/ware.gd
func handful(plate: Item) -> Node3D:
	return wraps.handful(plate)


## is this point of the world over the trough or at the grips? Gives its place in here, or INF
func spot(hit: Dictionary) -> Vector3:
	if hit.is_empty():
		return Vector3.INF
	var p := to_local(hit.position)
	var on: bool = hit.collider == _body or hit.collider is Skewer and slot_of(hit.collider.id) >= 0
	return p if on or absf(p.x) < HALF.x and absf(p.z) < HALF.z and p.y > 0.02 and p.y < 0.3 else Vector3.INF


## its outer walls and legs, below the rim: there an empty hand lifts all of it, see moves/
func side(hit: Dictionary) -> bool:
	if hit.is_empty() or hit.collider != _body:
		return false
	var p := to_local(hit.position)
	return p.y < 0.0 or p.y < RIM - 0.045 and absf(hit.normal.y) < 0.5 and to_local(hit.position + hit.normal * 0.1).length() > p.length()


static func slot_at(x: float) -> int:
	return clampi(roundi(x / APART + MID), 0, PLACES - 1)


static func slot_x(i: int) -> float:
	return (i - MID) * APART


func slot_of(id: int) -> int:
	for i in PLACES:
		if slots[i].id == id:
			return i
	return -1


## the empty place nearest to this one, or -1
func free_slot(x: float) -> int:
	var best := -1
	for i in PLACES:
		if slots[i].id < 0 and (best < 0 or absf(slot_x(i) - x) < absf(slot_x(best) - x)):
			best = i
	return best


# ------------------------------------------------------------ skewers on it

## Lays a skewer into a notch. The one who holds it says so, and lets go of it
func lay(s: Item, slot: int, roll := 0.0) -> void:
	_lay(s.id, slot, roll)
	if _friends():
		_say_lay.rpc(s.id, slot, roll)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_lay(id: int, slot: int, roll: float) -> void:
	if slot >= 0 and slot < PLACES and is_finite(roll):
		_lay(id, slot, roll)


func _lay(id: int, slot: int, roll: float) -> void:
	var it := kitchen.thing(id)
	if it == null:
		return
	if slots[slot].id >= 0 and slots[slot].id != id:
		slot = free_slot(slot_x(slot))
	if slot < 0:
		return
	var was := slot_of(id)
	if was >= 0:
		slots[was].id = -1
	slots[slot] = {id = id, roll = roll, goal = roll, wait = true, again = 0.0, out = 0.0}
	if it.shelved:
		it.shelve(false)
	if it is Skewer:
		it.meat.still = 0.0


## turns these over: a bit for every place. `way`: 1 or -1, as the hand went
func turn(which: int, way: float) -> void:
	_turn(which, way)
	if _friends():
		_say_turn.rpc(which, way)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_turn(which: int, way: float) -> void:
	_turn(which, signf(way))


func _turn(which: int, way: float) -> void:
	for i in PLACES:
		if which & (1 << i) and slots[i].id >= 0:
			slots[i].goal += PI * way
			var it := kitchen.thing(slots[i].id)
			if it is Skewer:
				it.meat.still = 0.0
			Sfx.play("iron", place_of(i).origin, 0.16, randf_range(1.2, 1.5))


## The iron in this notch is pulled out of its meat, `out` metres towards the cook, or slides back
func pull_out(id: int, out: float) -> void:
	_pull_out(id, out)
	if _friends():
		_say_pull_out.rpc(id, out)


@rpc("any_peer", "unreliable_ordered", "call_remote", 3)
func _say_pull_out(id: int, out: float) -> void:
	if is_finite(out):
		_pull_out(id, clampf(out, 0.0, 0.5))


func _pull_out(id: int, out: float) -> void:
	var i := slot_of(id)
	if i >= 0:
		slots[i].out = out


func _hold_skewers(dt: float) -> void:
	var lie: Array[Item] = []
	for i in PLACES:
		var s: Dictionary = slots[i]
		s.again = maxf(0.0, s.again - dt)
		if s.id < 0:
			continue
		var it := kitchen.thing(s.id)
		if it == null or not s.wait and not it.holders.is_empty():      # somebody took it
			s.id = -1
			continue
		if s.wait:
			if not it.holders.is_empty():
				continue
			s.wait = false
		if not it.shelved:
			it.shelve(true)
		if s.roll != s.goal:
			s.roll = move_toward(s.roll, s.goal, dt * PI / 0.24)
			if s.roll == s.goal:
				s.roll = fposmod(s.goal, TAU)
				s.goal = s.roll
		var up: float = 0.020 * absf(sin(s.roll))                       # it comes up on its edge
		var t := place_of(i, s.roll)
		t.origin.y += up
		it.global_transform = t.translated_local(Vector3(0, 0, s.out))
		if it is Skewer:
			lie.append(it)
	_together.show_these(lie)


# ------------------------------------------------------------ every frame

func _process(dt: float) -> void:
	coals.burns = BURNS if Stock.counts else 0.0
	coals.frame(dt)
	_hold_skewers(dt)
	_t = minf(_t + dt, COOK_STEP)
	while _t >= COOK_STEP / STEPS:                              # one skewer after the other, so that no picture has to wait for all of them
		_t -= COOK_STEP / STEPS
		_next = (_next + 1) % STEPS
		_cook(COOK_STEP, _next)
		if _next == 0:
			irons.in_coals(COOK_STEP)
	_fall(dt)
	_smokes(dt)
	var on := Night.lamp(0, Day.hour - 0.3)
	_flame.visible = on > 0.02
	_lamp.visible = _flame.visible
	_lamp.light_energy = 0.85 * on * (0.94 + 0.05 * sin(Time.get_ticks_msec() * 0.0071) + 0.03 * sin(Time.get_ticks_msec() * 0.0127))
	if kitchen.host() and _friends():
		_tell += dt
		if _tell > TELL:
			_tell = 0.0
			_tell_all()


## everything with meat on it that is near a fire, on the manqal, in a hand or on the way. `only`: just those whose number ends like this
func _cook(dt: float, only := -1) -> void:
	var all_food := Morsels.at(kitchen)
	for it in kitchen.items:
		if not it is Skewer or only >= 0 and it.id % STEPS != only:
			continue
		if it.pieces.all:
			irons.roast(it, dt)
		if it.meat.bare():
			continue
		var m: Meat = it.meat
		var t := it.global_transform
		var lies := slot_of(it.id) >= 0 and it.shelved
		var middle := t * Vector3(0, 0, -(Meat.START + Meat.LONG * 0.5))
		var camp := middle.distance_to(Clearing.FIRE) < 1.9
		var below := PackedFloat32Array()
		below.resize(Meat.CR)
		var way := Vector3.DOWN
		if lies or heat_at(middle) > 0.02:
			var p := to_local(t.origin)
			var along := (global_basis.inverse() * -t.basis.z)
			var high := 1.0 - smoothstep(0.22, 0.60, p.y)
			for r in Meat.CR:
				var q := p + along * (Meat.START + Meat.GAP * (r * 3 + 1))
				below[r] = clampf(coals.rises(q.x, q.z) * high * (1.0 - smoothstep(-0.02, 0.09, maxf(absf(q.x) - BED, absf(q.z) - Coals.HALF.y))), 0.0, 1.0)
		elif camp:
			way = (Clearing.FIRE + Vector3.UP * 0.25 - middle).normalized()
			for r in Meat.CR:
				below[r] = Heat.at(kitchen, t * Vector3(0, 0, -(Meat.START + Meat.GAP * (r * 3 + 1))))
		else:
			m.hot = 0.0
			continue
		var drops := m.cook(dt, below, (t.basis.inverse() * way).normalized())
		if all_food:
			m.warm_up(m.hot, dt, all_food.now)
		for r in drops.size():
			it.owed[r] += drops[r]
			if it.owed[r] > 0.55:
				it.owed[r] = randf_range(-0.25, 0.05)
				var at := t * Vector3(0, 0, -(Meat.START + Meat.GAP * (r * 3 + 1))) + Vector3.DOWN * 0.014
				coals.speck(1, to_local(at), Vector3.ZERO, 1.5, 0.0042)
		if kitchen.host() and it.holders.is_empty():
			var off := m.loose()
			if off.x >= 0:
				_break(it.id, off.x, off.y)
				if _friends():
					_say_break.rpc(it.id, off.x, off.y)


@rpc("authority", "reliable", "call_remote", 4)
func _say_break(id: int, lo: int, hi: int) -> void:
	_break(id, lo, hi)


## a piece lets go and drops into the coals
func _break(id: int, lo: int, hi: int) -> void:
	var it := kitchen.thing(id) as Skewer
	if it == null:
		return
	var m := it.meat.break_off(lo, hi)
	add_child(m)
	m.global_transform = it.global_transform
	_falling.append([m, 0.0, -1.0])
	Sfx.play("squish", it.global_transform * Vector3(0, 0, -Meat.START - Meat.GAP * lo), 0.5, 0.7)


func _fall(dt: float) -> void:
	for k in range(_falling.size() - 1, -1, -1):
		var f: Array = _falling[k]
		var m: Meat = f[0]
		var s := m.span()
		var mid := to_local(m.global_transform * Vector3(0, 0, -(s.x + s.y) * 0.5)) if f[2] < 0.0 else Vector3.ZERO
		if f[2] < 0.0:
			f[1] += 9.8 * dt
			m.position.y -= f[1] * dt
			if mid.y < coals.top(mid.x, mid.z) + 0.012 or mid.y < 0.05:
				f[2] = 0.0
				Sfx.play("hiss", m.global_position, 0.75, 0.9)
				for i in 5:
					coals.fat(mid.x + randf_range(-0.03, 0.03), lerpf(-0.12, 0.12, i / 4.0), 0.9)
		else:                                                        # it lies there, chars and falls to ash
			f[2] += dt
			var hot: float = clampf(coals.rises(to_local(m.global_position).x, 0.0) * 1.3, 0.25, 1.0)
			for i in m.brown.size():
				m.brown[i] = minf(1.25, m.brown[i] + dt * 0.22 * hot)
				m.wet[i] = 0.0
			m._new_skin = true
			if f[2] > 7.0:
				m.position.y -= dt * 0.02
			if f[2] > 9.5:
				m.queue_free()
				_falling.remove_at(k)


func _smokes(dt: float) -> void:
	var from := []
	var loud := 0.0
	for i in PLACES:
		var it := kitchen.thing(slots[i].id) as Skewer if slots[i].id >= 0 else null
		if it and it.pieces.all:
			var h := irons.hot(it)
			if h.x > 0.2:
				loud += h.x * 0.6
				from.append([it.global_transform * Vector3(0, 0.03, -lerpf(Meat.START, it.end(), 0.25 + 0.5 * fmod(i * 0.618, 1.0))), 0.07, clampf(h.x * 0.35 + 0.4 * h.y, 0.0, 1.0)])
		if it and it.meat.hot > 0.2 and not it.meat.bare():
			loud += it.meat.hot
			var s := it.meat.span()
			from.append([it.global_transform * Vector3(0, 0.02, -lerpf(s.x, s.y, 0.25 + 0.5 * fmod(i * 0.618, 1.0))), 0.07, clampf(it.meat.hot * 0.55 + 0.35 * it.meat.black, 0.0, 1.0)])
	if coals.glow > 0.02 and from.size() < 4:
		var wild := 0.0
		for w in coals.wild:
			wild = maxf(wild, w)
		if wild > 0.2:
			from.append([global_position + Vector3(0.0, 0.20, 0.0), 0.16, wild * 0.5])
	_smoke.frame(from, dt)
	_smoke.visible = not from.is_empty()
	if loud > 0.05:
		Sfx.hold("kebab", "sizzle", global_position + Vector3.UP * 0.2, clampf(0.12 + loud * 0.12, 0.0, 0.7))


# ------------------------------------------------------------ the coals

func light(x: float, z: float, dt: float) -> void:
	coals.light(x, z, dt)
	if _friends():
		_say_light.rpc(x, z, dt)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_light(x: float, z: float, dt: float) -> void:
	if is_finite(x + z + dt):
		coals.light(x, z, clampf(dt, 0.0, 0.5))


func blow(x: float, hard: float) -> void:
	coals.blow(x, hard)
	if _friends():
		_say_blow.rpc(x, hard)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_blow(x: float, hard: float) -> void:
	if is_finite(x + hard):
		coals.blow(x, clampf(hard, 0.0, 1.0))


func tip(x: float, z: float, kg: float) -> void:
	_tip(x, z, kg, 0.0)
	if _friends():
		_say_tip.rpc(x, z, kg, 0.0)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_tip(x: float, z: float, kg: float, glowing: float) -> void:
	if is_finite(x + z + kg + glowing):
		_tip(x, z, clampf(kg, 0.0, 5.0), clampf(glowing, 0.0, 1.0))


func _tip(x: float, z: float, kg: float, glowing: float) -> void:
	coals.tip(x, z, kg, glowing)


# ------------------------------------------------------------ squeezing

## a handful out of the bowl and on to the iron
func load_up(s: Skewer, b: Basin, at: float) -> void:
	_load(s.id, b.id, at)
	if _friends():
		_say_load.rpc(s.id, b.id, at)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_load(s: int, b: int, at: float) -> void:
	if is_finite(at):
		_load(s, b, at)


func _load(s: int, b: int, at: float) -> void:
	var k := kitchen.thing(s) as Skewer
	var from := kitchen.thing(b) as Basin
	if k == null or from == null:
		return
	k.meat.put(from.take(minf(HANDFUL, k.room())), at)
	Sfx.play("squish", k.global_transform * Vector3(0, 0, -at), 0.6, 0.9)


## some steps of a squeeze: [place along the iron, how hard, how far it moved], and marks: [place, side]
func squeeze(s: Skewer, steps: PackedFloat32Array, marks: PackedFloat32Array) -> void:
	_squeeze(s.id, steps, marks)
	if _friends():
		_say_squeeze.rpc(s.id, steps, marks)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_squeeze(s: int, steps: PackedFloat32Array, marks: PackedFloat32Array) -> void:
	if steps.size() > 60 or marks.size() > 8:
		return
	for x in steps + marks:
		if not is_finite(x) or absf(x) > 2.0:
			return
	_squeeze(s, steps, marks)


func _squeeze(s: int, steps: PackedFloat32Array, marks: PackedFloat32Array) -> void:
	var k := kitchen.thing(s) as Skewer
	if k == null:
		return
	for i in range(0, steps.size() - 2, 3):
		k.meat.squeeze(steps[i], clampf(steps[i + 1], 0.0, 1.0), steps[i + 2])
	for i in range(0, marks.size() - 1, 2):
		k.meat.mark(marks[i], signf(marks[i + 1]))
		Sfx.play("squish", k.global_transform * Vector3(0, 0, -marks[i]), 0.45)


# ------------------------------------------------------------ friends

## the host says how the coals are and who lies where, and how one skewer after the other is getting on
func _tell_all() -> void:
	var who := PackedInt32Array()
	var roll := PackedFloat32Array()
	for s: Dictionary in slots:
		who.append(-1 if s.wait else s.id)
		roll.append(s.goal)
	_say_state.rpc(coals.pack(), who, roll)
	for n in 2:
		_turn_told = (_turn_told + 1) % PLACES
		var it := kitchen.thing(slots[_turn_told].id) as Skewer if slots[_turn_told].id >= 0 else null
		if it and not it.meat.bare() and it.meat.hot > 0.0:
			_say_fire.rpc(it.id, it.meat.pack_fire())


@rpc("authority", "reliable", "call_remote", 4)
func _say_state(c: PackedByteArray, who: PackedInt32Array, roll: PackedFloat32Array) -> void:
	coals.unpack(c)
	if who.size() != PLACES or roll.size() != PLACES:
		return
	for i in PLACES:
		var it := kitchen.thing(who[i]) if who[i] >= 0 else null
		if it and slots[i].id != who[i] and it.holders.is_empty():
			var was := slot_of(who[i])
			if was >= 0:
				slots[was].id = -1
			slots[i] = {id = who[i], roll = roll[i], goal = roll[i], wait = true, again = 0.0, out = 0.0}


@rpc("authority", "reliable", "call_remote", 4)
func _say_fire(id: int, w: Array) -> void:
	var it := kitchen.thing(id) as Skewer
	if it:
		it.meat.unpack_fire(w)


func pack() -> Array:
	var who := []
	for s: Dictionary in slots:
		who.append([s.id, s.goal])
	return [coals.pack(), who, irons.pack(), wraps.pack(), dusting.pack()]


func unpack(w: Array) -> void:
	if w.size() != 5:                                      # a cart that was saved by an older version of the game
		return
	coals.unpack(w[0])
	for i in mini(PLACES, w[1].size()):
		slots[i] = {id = w[1][i][0], roll = w[1][i][1], goal = w[1][i][1], wait = true, again = 0.0, out = 0.0}
	irons.unpack(w[2])
	wraps.unpack(w[3])
	dusting.unpack(w[4])


## everything as at the start; only the host is asked
func tidy() -> void:
	for it: Item in kitchen.items.duplicate():             # meat without an iron was made here
		if it is Kebab and it.holders.is_empty():
			kitchen.vanish(it)
	_fresh()
	if _friends():
		_fresh.rpc()


@rpc("authority", "reliable", "call_remote", 4)
func _fresh() -> void:
	butcher.tidy()
	irons.tidy()
	wraps.tidy()
	dusting.tidy()
	coals.empty()
	for i in SKEWERS:
		var it := kitchen.thing(iron(i)) as Skewer
		if it and it.holders.is_empty():
			it.meat.clear()
			it.pieces.clear()
			_put_away(i)
	var b := kitchen.thing(FIRST + BASIN) as Basin
	if b:
		b.fill_with(Mix.new({}))
