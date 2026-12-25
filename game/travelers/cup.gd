class_name Cup
extends Node3D
## A little wooden dipper out of a traveler's own bag. With it whoever waits for its food helps itself from the pot over the campfire: gets up,
## dips, tastes, and sits down with it, or tips the rest into the fire. Who goes, when, and what they think of it is decided in
## evening/side_pot.gd. Like moods.gd this only sets the goals in body.gd; seconds are before Traveler.TEMPO.
##
## Whatever comes in between (its own food, a cook with a bowl): Traveler.new_run() puts the cup back into the bag, and nothing is left over.

const MODEL := "res://evening/art/evening.glb"
const FIST := Vector3(0, 0.118, 0.205)                       # on the handle, seen from the middle of its foot
const LONG := Vector3(0, 0.42, 0.91)                         # which way the handle goes
const LIP := Vector2(0.043, 0.049)                           # its rim: so far out, so high
const FAR := 0.86                                            # so far from the middle of the fire one stands to dip,
const STEP := Paths.POT + 0.08                               # and from here one steps up to it
const OUT := 0.12                                            # one dips on one's own side of the pot
const SIPS := 4                                              # until it is empty

var way := Way.new()                                         # where it is, seen from whoever has it
var full := 0.0
var colour := Color(0.5, 0.32, 0.16)
var _t: Traveler
var _tip := Soft.new(0.0, 1.3, 0.9)
var _tip_to := 0.0
var _wet: MeshInstance3D
var _going := 0.0                                            # on its way back into the bag, by itself


func _init(who: Traveler) -> void:
	_t = who
	top_level = true
	process_priority = 1
	var wood := Paint.part(MODEL, "Dipper")
	wood.material_override = Paint.mat("res://evening/art/rail.png", 0.0, Color(1.55, 1.32, 1.02))
	wood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wood)
	_wet = Paint.part(MODEL, "Sip")
	var m := StandardMaterial3D.new()
	m.roughness = 0.35
	m.metallic_specular = 0.4
	_wet.material_override = m
	_wet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wet.visibility_range_end = 4.0                          # from the cart nobody looks into it
	_wet.visible = false
	add_child(_wet)
	way.quick = Traveler.TEMPO


## its goals move with the body: before the hands look where they have to be
func frame(dt: float) -> void:
	_tip.follow(_tip_to, dt)
	global_transform = _t.global_transform * way.frame(dt)


func fill(much: float, with := colour) -> void:
	full = much
	colour = with
	_wet.visible = much > 0.04
	_wet.position.y = 0.013 + 0.030 * much
	_wet.scale = Vector3.ONE * lerpf(0.62, 1.0, much)
	(_wet.material_override as StandardMaterial3D).albedo_color = Color(with.r, with.g, with.b)


## something better came: the hand lets it slip into the bag, and has already forgotten it
func away() -> void:
	if _going == 0.0:
		_going = 0.001
		fill(0.0)
		way.go(_bag, 0.32)


func _process(dt: float) -> void:
	if _going > 0.0:
		_going += dt
		frame(dt)
		if not way.busy():
			queue_free()


# ------------------------------------------------------------ where it is held

## how it is turned: the handle goes this way round (0 to its owner, 1.57 to the right) and is lifted so much
static func _turned(round_: float, lifted := 0.0) -> Basis:
	return Basis(Vector3.UP, round_) * Basis(Vector3.RIGHT, -lifted)


## the wrist at the handle, the thumb towards the cup, the arm coming the easiest way
func fist() -> Transform3D:
	var thumb := (way.now.basis * -LONG).normalized()
	var p := way.now * FIST
	var ahead := p - _t.arm_root(0) + Vector3(-0.12, 0, -0.06)
	var along := ahead - thumb * ahead.dot(thumb)
	along = along.normalized() if along.length_squared() > 0.0001 else Vector3(-1, 0, 0)
	var palm := thumb.cross(along)
	return _t.grip(0, p - (along * 0.075 + palm * 0.034) * _t.puppet.small, along, palm)


func _bag() -> Transform3D:
	return Transform3D(_turned(0.9, 1.0), _t._in_bag().origin + Vector3(-0.02, -0.16, -0.10))


func _before_chest() -> Transform3D:
	var c := _t.puppet.joint("chest")
	return Transform3D(_turned(1.0), Vector3(c.x - 0.02, c.y - 0.17 * _t.puppet.small, c.z - 0.34 * _t.puppet.small - _t.belly))


func _lap() -> Transform3D:
	var c := _t.puppet.joint("chest")
	return Transform3D(_turned(1.15), Vector3(c.x - 0.02, c.y - 0.145 * _t.puppet.small, c.z - 0.35 * _t.puppet.small - _t.belly))


func _lips(who: Traveler, round_: float) -> Transform3D:
	var n := who.puppet.neck * Basis(Vector3.RIGHT, _tip.now)
	return Transform3D(n * _turned(round_), who.puppet.joint("head") + who.puppet.neck * who._lips - n * Vector3(0, LIP.y, LIP.x))


func _own_lips() -> Transform3D:
	return _lips(_t, 1.45)


## held out to a child beside it, the handle towards its parent
func _small_lips(kid: Traveler) -> Transform3D:
	if not is_instance_valid(kid):
		return _lap()
	var here := kid.global_transform.affine_inverse() * (_t.global_transform * _t.arm_root(0))
	return _t.global_transform.affine_inverse() * (kid.global_transform * _lips(kid, atan2(here.x, here.z)))


## over the pot, `low` metres below its rim. The deeper, the steeper the handle, or the hand would touch the hot rim
func _over(pot: Item, low: float) -> Transform3D:
	if not is_instance_valid(pot):
		return _before_chest()
	var up: Vector3 = pot.global_position + Vector3(0, _rim(pot) - low, 0)
	var p := _t.global_transform.affine_inverse() * up
	p.z += OUT
	return Transform3D(_turned(0.22, lerpf(0.25, 0.80, clampf(low / 0.17, 0.0, 1.0))), p)


static func _rim(pot: Item) -> float:
	return float(pot.card.solid[0].wall[-1][1])


## how deep the soup stands below the rim. Never deeper than the handle is long
static func depth(pot: Item) -> float:
	var soup := pot.kitchen.get_node_or_null("Liquids") as Liquids
	var top := soup.top_at(pot, pot.global_position).y if soup else -INF
	return clampf(pot.global_position.y + _rim(pot) - top + 0.030, 0.04, 0.17)


func _over_fire() -> Transform3D:
	var c := _t.puppet.joint("chest")
	return Transform3D(Basis(Vector3.RIGHT, -_tip.now) * _turned(0.35), Vector3(c.x + 0.05, c.y - 0.42 * _t.puppet.small, c.z - 0.47 * _t.puppet.small))


# ------------------------------------------------------------ what one does with it

## where one stands round the fire, in degrees like the poles of the tripod
static func place(angle: float, far := FAR) -> Vector3:
	var a := deg_to_rad(angle)
	return Clearing.FIRE * Vector3(1, 0, 1) + Vector3(sin(a), 0, -cos(a)) * far


## Goes to the pot, from the log or from the road, and helps itself. What it thinks of it comes from the host in the meantime, as t.pot_said
static func go(t: Traveler, pot: Item, angle: float) -> void:
	var run := t.new_run()
	t.state = "helping"
	t.pot_said = {}
	t.breath = 1.0
	t.lean = Vector3.ZERO
	t.shrug = Vector2.ZERO
	t.tilt = Vector3.ZERO
	t.see(func() -> Variant: return pot.global_position + Vector3(0, 0.3, 0) if is_instance_valid(pot) else null)
	if t.is_down() and not await t._get_up(run): return
	var at := place(angle)
	t.walk(Paths.way(t.spot, place(angle, STEP)) + [at], Body.yaw_to(Clearing.FIRE - at))
	if not await t._until(func() -> bool: return t.left_to_go() < 1.3, run): return
	t.hands[0].go(t._in_bag, 0.45)
	if not await t.rest(0.47, run): return
	var cup := takes(t)
	cup.way.jump(cup._bag)
	cup.way.go(cup._before_chest, 0.55, Vector3(0, 0, -0.06))
	t._hear("rustle", cup.way.now.origin, 0.7)
	if not await t._arrived(run): return
	if not is_instance_valid(pot) or not await _dips(t, cup, pot, run): return
	t.helps.emit("dips", 0)
	if not await _tastes(t, cup, run): return
	var said := t.pot_said
	if not said.get("good", false):
		if not await _no(t, cup, said, run): return
	t._dark()
	t.see(null)
	t.walk([place(angle, STEP)] + Paths.way(place(angle, STEP), t.seat_spot.stand) + [t.seat_spot.at], t.seat_spot.face)
	if not is_instance_valid(t.cup):
		t.hands_free(0.5)
		if not await t._arrived(run): return
		await t._take_seat(run)
		return
	t.hands[1].go(t.hang.bind(1), 0.5)
	if not await t._arrived(run): return
	if not await _sits(t, run): return
	for one: Array in said.get("kids", []):
		if not await _shares(t, cup, one[0], one[1], run): return
	await holds(t, run)


## out of the bag, into its right hand
static func takes(t: Traveler) -> Cup:
	var cup := Cup.new(t)
	t.add_child(cup)
	t.cup = cup
	t.hands[0].jump(cup.fist)
	t.close = Vector2(0.85, t.close.y)
	return cup


static func _dips(t: Traveler, cup: Cup, pot: Item, run: int) -> bool:
	t.lean = Vector3(0.24, 0, 0)
	t.reaching = true
	t.tilt = Vector3(-0.20, 0, 0)                                    # looks in
	cup.way.go(cup._over.bind(pot, -0.09), 0.50, Vector3(0, 0.05, 0))
	if not await t.rest(0.52, run): return false
	if not is_instance_valid(pot): return false
	cup.way.go(cup._over.bind(pot, depth(pot)), 0.36)
	if not await t.rest(0.34, run): return false
	if is_instance_valid(pot):
		var soup := pot.kitchen.get_node_or_null("Liquids") as Liquids
		if soup and soup.wet(pot):
			cup.fill(1.0, soup.brews[pot.id].colour())
	t._hear("drip", cup.way.now.origin, 0.8)
	if not await t.rest(0.14, run): return false
	cup.way.go(cup._over.bind(pot, -0.11), 0.42)
	if not await t.rest(0.36, run): return false
	t._hear("wood_knock", cup.way.now.origin, 0.35)                  # a tap on the rim, so that it doesn't drip
	return true


static func _tastes(t: Traveler, cup: Cup, run: int) -> bool:
	t.lean = Vector3.ZERO
	t.reaching = false
	t.tilt = Vector3.ZERO
	cup.way.go(cup._before_chest, 0.55)
	if not await t.rest(0.50, run): return false
	t.see(func() -> Variant: return cup.global_position if is_instance_valid(cup) else null)
	t.tilt = Vector3(-0.12, 0, 0)
	t.lean = Vector3(0.10, 0, 0)                                     # blows on it, once, twice, until it is known what it tastes of
	for i in 2:
		t._hear("breath", t.puppet.joint("head"), 0.7)
		t.shrug = Vector2(0.03, 0.03)
		if not await t.rest(0.26, run): return false
		t.shrug = Vector2.ZERO
		if not await t.rest(0.24, run): return false
	var since := t._t
	if not await t._until(func() -> bool: return not t.pot_said.is_empty() or t._t - since > 4.0, run): return false
	t.lean = Vector3.ZERO
	t.see(null)
	if t.pot_said.get("face", "") == "":                             # somebody has just emptied the pot
		return true
	if not await _sips(t, cup, 0.62, run): return false
	if not await t.rest(0.30, run): return false                     # nothing moves
	t._show(t.pot_said.face)
	t.helps.emit("tastes", 0)
	if not t.pot_said.good:
		return true
	t.see(t.cook if t.cook.is_valid() else null)
	for i in 3:                                                      # that is good: up and down on its toes, the cup held still
		t.shrug = Vector2(0.03, 0.05)
		t.tilt = Vector3(0.12, 0, 0.16 if i % 2 else -0.16)
		t.shift = Vector3(0, 0.02, 0)
		if not await t.rest(0.19, run): return false
		t.shift = Vector3(0, -0.05, 0)
		t.shrug = Vector2.ZERO
		if not await t.rest(0.17, run): return false
	t.shift = Vector3.ZERO
	t.tilt = Vector3.ZERO
	return await t.rest(0.30, run)


## one sip. `left`: so much is in it afterwards
static func _sips(t: Traveler, cup: Cup, left: float, run: int) -> bool:
	t.tilt = Vector3(0.06, 0, 0)
	t._bare = true
	cup.way.go(cup._own_lips, 0.48)
	if not await t.rest(0.46, run): return false
	cup._tip_to = lerpf(1.05, 0.55, left)
	t.tilt = Vector3(0.20, 0, 0)
	t._hear("slurp", t.puppet.joint("head"), 0.8)
	if not await t.rest(0.40, run): return false
	cup.fill(left)
	cup._tip_to = 0.0
	t.tilt = Vector3.ZERO
	cup.way.go(cup._lap if t.sitting > 0.6 else cup._before_chest, 0.50)
	t._bare = false
	return await t.rest(0.42, run)


## no, thank you: shakes itself, and the rest goes into the fire. Its cup it keeps
static func _no(t: Traveler, cup: Cup, said: Dictionary, run: int) -> bool:
	if said.get("face", ""):
		t.shrug = Vector2(0.06, 0.06)
		if not await Moods._shudder(t, 5, 0.17, run): return false
		t.shrug = Vector2.ZERO
		t.see(t.cook if t.cook.is_valid() else null)
		for i in 4:                                                  # so that the cook sees it, too
			t.tilt = Vector3(-0.06, 0.34 if i % 2 else -0.34, 0)
			if not await t.rest(0.20, run): return false
		t.tilt = Vector3(-0.15, 0, 0)
		t.see(t.fire)
		t.lean = Vector3(0.14, 0, 0)
		cup.way.go(cup._over_fire, 0.42)
		if not await t.rest(0.40, run): return false
		cup._tip_to = 1.9
		if not await t.rest(0.28, run): return false
		cup.fill(0.0)
		t.helps.emit("pours", 0)
		if not await t.rest(0.45, run): return false
		cup._tip_to = 0.0
	else:
		t.shrug = Vector2(0.06, 0.06)
		t.tilt = Vector3(0, 0, 0.18)
		if not await t.rest(0.6, run): return false
		t.shrug = Vector2.ZERO
	t.lean = Vector3.ZERO
	t.tilt = Vector3.ZERO
	return await _puts_away(t, cup, run)


static func _puts_away(t: Traveler, cup: Cup, run: int) -> bool:
	cup.way.go(cup._bag, 0.45)
	if not await t.rest(0.42, run): return false
	t._hear("rustle", cup.way.now.origin, 0.6)
	cup.queue_free()
	t.cup = null
	t.hands_free(0.5)
	return true


## Traveler._take_seat() with something in one hand
static func _sits(t: Traveler, run: int) -> bool:
	t.tilt = Vector3(-0.25, 0.35, 0)
	if not await t.rest(0.35, run): return false
	t.hands[1].go(t.on_knee.bind(1), 1.25, Vector3(0, 0, -0.10))
	t.cup.way.go(t.cup._lap, 1.0)
	t.tilt = Vector3.ZERO
	t.sit(t.seat_spot.high)
	if not await t._until(func() -> bool: return t.sitting >= 1.0, run): return false
	t.waited = 0.0                                                   # with a cup in the hand waiting begins anew
	t.state = "resting" if t.rests else "waiting"
	t.seated.emit()
	return await t.rest(0.40, run)


## its child gets the next sip out of the same cup, and makes its own face
static func _shares(t: Traveler, cup: Cup, small: int, face: String, run: int) -> bool:
	var found := t.here().filter(func(k: Traveler) -> bool: return k.number == small and k.state in ["waiting", "resting"] and k.sitting >= 1.0 and not k._holding)
	if found.is_empty():
		return true
	var kid: Traveler = found[0]
	var side := (t.global_transform.affine_inverse() * kid.global_position).x
	t.see(func() -> Variant: return kid.global_transform * kid.puppet.joint("head") if is_instance_valid(kid) else null)
	t.lean = Vector3(0.10, clampf(-side, -0.4, 0.4), clampf(side, -1, 1) * 0.12)
	cup.way.go(cup._small_lips.bind(kid), 0.75, Vector3(0, 0.06, -0.08))
	if not await t.rest(0.72, run): return false
	if is_instance_valid(kid) and kid.state in ["waiting", "resting"]:
		drinks_from(kid, cup, face)
		cup._tip_to = 0.7
		if not await t.rest(0.50, run): return false
		cup.fill(maxf(0.0, cup.full - 0.25))
		t.helps.emit("child", small)
	cup._tip_to = 0.0
	if not await t.rest(0.20, run): return false
	cup.way.go(cup._lap, 0.60)
	t.lean = Vector3.ZERO
	if not await t.rest(0.9, run): return false                      # and?
	t.see(null)
	return true


static func drinks_from(kid: Traveler, cup: Cup, face_: String) -> void:
	var run := kid.new_run()
	kid.see(func() -> Variant: return cup.global_position if is_instance_valid(cup) else null)
	kid.lean = Vector3(0.12, 0, 0)
	kid.tilt = Vector3(0.18, 0, 0)
	kid._hear("slurp", kid.puppet.joint("head"), 0.7)
	if not await kid.rest(0.75, run): return
	kid.lean = Vector3.ZERO
	kid.tilt = Vector3.ZERO
	kid.see(kid.cook if kid.cook.is_valid() else null)
	if not await kid.rest(0.35, run): return
	kid._show(face_)
	if face_ in ["delighted", "pleased"]:
		for i in 4:
			kid.shrug = Vector2(0.05, 0.0) if i % 2 else Vector2(0.0, 0.05)
			kid.tilt = Vector3(0.05, 0, 0.25 if i % 2 else -0.25)
			if not await kid.rest(0.20, run): return
	else:
		if not await Moods._shudder(kid, 5, 0.2, run): return
	kid.shrug = Vector2.ZERO
	kid.tilt = Vector3.ZERO
	if not await kid.rest(1.0, run): return
	kid._dark()
	kid.see(null)
	kid._pass_time(run)


## sits by the fire with it, sips now and then, and when it is empty it goes into the bag
static func holds(t: Traveler, run: int) -> void:
	var cup := t.cup
	t.hands[1].go(t.on_knee.bind(1), 0.5)
	while cup.full > 0.05:
		t.see(t.fire if t._luck.randf() < 0.5 else t.cook if t.cook.is_valid() else null)
		if not await t.rest(t._luck.randf_range(3.0, 6.5), run): return
		t.see(null)
		if not await _sips(t, cup, maxf(0.0, cup.full - 0.62 / (SIPS - 1)), run): return
	t._hear("gulp", t.puppet.joint("head"), 0.9)
	if not await t.rest(0.7, run): return
	if not await _puts_away(t, cup, run): return
	t._pass_time(run)


## somebody who joins late, or comes back to a saved evening, finds it sitting there with its cup
static func sits_with(t: Traveler, much: float, with: Color) -> void:
	if t.sitting < 1.0 or t._holding or t.state not in ["waiting", "resting"]:
		return
	var run := t.new_run()
	var cup := takes(t)
	cup.way.jump(cup._lap)
	t.hands[0].jump(cup.fist)
	cup.fill(much, with)
	holds(t, run)
