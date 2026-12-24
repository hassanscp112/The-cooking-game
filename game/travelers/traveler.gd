class_name Traveler
extends Body
## A traveler who comes out of the forest to eat: sits down by the fire, takes a bowl, tastes, shows what it thinks, and goes on its way.
## Guests (guests.gd) tells every device the same few things: arrive, come for a bowl, take, leave. The rest happens here.

signal seated
signal took(bowl: Item)
signal sip(part: float)                    # drinks this share of a full bowl
signal thinks(face: String)
signal finished(face: String)              # done with the bowl
signal gone

const COUNTER := 1.0                       # height of the table
const RIM := 0.0735                        # height of a bowl
const ROUND := 0.084

var kind := ""                             # which figure, see figure.gd
var belly := 0.0
var _mouth := "head"                      # which head drinks
var _lips := Vector3(0, 0.035, -0.135)      # from the head's joint
var face := Face.new()
var face2: Face                            # of a second head under the same cloak
var fire := Vector3.INF                    # what it warms its hands at
var cook := Callable()                     # gives the place of a cook's eyes, or null
var bowl: Item                             # what it holds
var seat_spot := {}                        # see Paths.seats(), `at` fits its own legs
var seat_no := -1
var state := "away"
var _bowl_way := Way.new()
var _holding := false
var _tip := Soft.new(0.0, 1.1, 0.9)
var _tip_to := 0.0
var _steady := Soft.new(Vector3.ZERO, 2.4, 0.9)
var _run := 0
var _luck := RandomNumberGenerator.new()
var _pitch_of_it := 1.0                    # small ones sound lighter
var _hush := 0.0
var _bare := false                         # helmet and visor out of the way
var _off := 0.0
var _fallen := false                       # a loose visor
var _visor := 0.0
var _visor_speed := 0.0
var _moved: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]


func _init(number := 1) -> void:
	_luck.seed = number * 7919


## `figure` has the bones Puppet knows; the rest it says about itself is in Figure.KINDS
func dress(figure: Skeleton3D, kind_: String) -> void:
	kind = kind_
	tired = Figure.of(kind, "tired")
	bottom = Figure.of(kind, "bottom")
	lap = Figure.of(kind, "lap")
	belly = Figure.of(kind, "belly")
	stoop = Figure.of(kind, "stoop")
	arms_out = Figure.of(kind, "arms")
	setup(figure)
	pace = float(Figure.of(kind, "pace")) * sqrt(legs)
	puppet.clothes.fit(Figure.of(kind, "back"), Figure.of(kind, "skirt"), Figure.of(kind, "thigh"))
	var h := BoneAttachment3D.new()
	figure.add_child(h)
	h.bone_name = "helm" if figure.has_meta("face") and puppet.at.has("helm") else "head"      # behind a slit it goes up with the helmet
	h.add_child(face)
	face.draw(Figure.of(kind, "faces"))
	if figure.has_meta("face"):
		face.mesh = figure.get_meta("face")
		face.position = puppet.rest[puppet.at.head] - puppet.rest[puppet.at[h.bone_name]]
		var box := face.mesh.get_aabb()
		_lips = box.get_center() - Vector3(0, 0.49 * box.size.y, 0)
	else:
		face.wide(Figure.of(kind, "face_wide"))
		face.transform = (Figure.of(kind, "face") as Transform3D) * Transform3D(Basis(Vector3.UP, PI))      # a flat picture looks to +Z, a traveler to -Z
		_lips = face.position - Vector3(0, 0.49 * float(Figure.of(kind, "face_wide")), 0)
	face.lights.connect(func(c: Color, much: float) -> void: Figure.shine(figure, c, much))
	if puppet.at.has("head2"):
		face2 = Face.new()
		face2.draw(Figure.of(kind, "faces"))
		face2.mesh = face.mesh
		face2.transform = face.transform
		var h2 := BoneAttachment3D.new()
		figure.add_child(h2)
		h2.bone_name = "head2"
		h2.add_child(face2)
	before_hands = _move_bowl
	_pitch_of_it = clampf(1.0 + (0.80 - puppet.tall_leg) * 0.7, 0.85, 1.2)
	stepped.connect(func(s: int, hard: float) -> void: _hear("boot", puppet.foot[s].origin, 1.1 * hard))
	sat.connect(_heard_sitting)
	state = "here"


func _process(dt: float) -> void:
	if visible and puppet:
		_armour(dt)
		frame(dt)
		_rustle(dt)


# ------------------------------------------------------------ what one hears of it

## only near ears: far ones would take the players away from things that matter
func _hear(what: String, at: Vector3, loud: float) -> void:
	var ears := get_viewport().get_camera_3d()
	var p := global_transform * at
	if ears and ears.global_position.distance_to(p) < 10.0:
		Sfx.play(what, p, loud, _pitch_of_it)


## a helmet goes up a little for drinking, and never so far that there is more to see than darkness
func _armour(dt: float) -> void:
	if not (puppet.at.has("helm") or puppet.at.has("visor")):
		return
	var was := _off
	_off = move_toward(_off, 1.0 if _bare else 0.0, dt * 3.0)
	if was != _off and (was == 0.0 or _off == 0.0):
		_hear("iron", puppet.joint("head"), 0.45)
	var e := smoothstep(0.0, 1.0, _off)
	puppet.helm = Transform3D(Basis(Vector3.RIGHT, 0.22 * e), Vector3(0, float(Figure.of(kind, "helm")) * e, 0))
	var shut: float = Figure.of(kind, "visor_falls")
	if shut == 0.0:
		puppet.visor = float(Figure.of(kind, "visor")) * e
		return
	if _fallen:                                                      # it drops, bounces once and lies
		_visor_speed += 22.0 * dt
		_visor += _visor_speed * dt
		if _visor >= 1.0:
			_visor = 1.0
			if _visor_speed > 1.0:
				_hear("iron", puppet.joint("head"), clampf(_visor_speed * 0.16, 0.2, 1.0))
			_visor_speed *= -0.28
	else:
		_visor_speed = 0.0
		_visor = move_toward(_visor, 0.0, dt * 3.2)
	puppet.visor = lerpf(float(Figure.of(kind, "visor")), shut, smoothstep(0.0, 1.0, _visor) if not _fallen else _visor)


## the visor falls shut over its nose, and it has to be pushed up again
func _visor_falls(run: int) -> void:
	_fallen = true
	if not await rest(0.25, run): return
	tilt = Vector3(-0.06, 0, 0)
	if not await rest(0.75, run): return                             # darkness. It thinks about that
	hands[0].go(_at_visor, 0.55, Vector3(0.05, 0, -0.08))
	close = Vector2(0.15, close.y)
	if not await rest(0.6, run): return
	_fallen = false
	_hear("iron", puppet.joint("head"), 0.25)
	tilt = Vector3(0.12, 0, 0)
	if not await rest(0.4, run): return
	tilt = Vector3.ZERO
	hands[0].go((on_knee if sitting > 0.6 else hang).bind(0), 0.7)


## under the edge of the visor, and up with it
func _at_visor() -> Transform3D:
	var p := puppet.joint("head") + puppet.neck * Vector3(0.11, lerpf(0.21, 0.07, _visor), lerpf(-0.13, -0.20, sin(PI * _visor)))
	return grip(0, p + Vector3(0.03, -0.07, 0.02), puppet.neck * Vector3(-0.25, 1, -0.25), puppet.neck * Vector3(-0.5, 0.1, 1))


## cloth sounds when it moves, as loud as it moves
func _rustle(dt: float) -> void:
	_hush -= dt
	var quick := 0.0
	for i in 4:
		var p := puppet.joint(["chest", "head", "hand_R", "hand_L"][i])
		quick = maxf(quick, p.distance_to(_moved[i]) / maxf(dt, 0.001))
		_moved[i] = p
	if quick > 0.4 and quick < 8.0 and _hush <= 0.0:
		_hush = 0.45
		_hear("rustle", puppet.joint("chest"), clampf(quick * 0.55, 0.15, 1.0) * (0.5 if walking() else 1.0))


func _heard_sitting() -> void:
	var p := puppet.joint("hips") - Vector3(0, bottom, 0)
	_hear("soft", p, 0.55)
	_hear("creak", p, 0.75)
	_hear("leather", p, 0.9)


## a second head has its own mind: what it says to what the first one thinks, and what it comes round to
const SECOND := {delighted = ["unsure", "delighted"], unsure = ["delighted", "unsure"], hot = ["delighted"], salty = ["delighted"], disgusted = ["disgusted"]}

func _second(what: String, run: int) -> void:
	look2 = _aside
	if not await rest(0.9, run): return
	for f: String in SECOND.get(what, []):
		face2.say(f)
		_hear("ember", puppet.joint("head2"), 0.9)
		tilt2 = Vector3(0.0, 0.0, 0.16 if f == "unsure" else -0.10)
		if not await rest(1.5, run): return
		look2 = cook
	tilt2 = Vector3.ZERO


## the second one's glance at the first: not so far round that nobody else sees its face
func _aside() -> Variant:
	return global_transform * (puppet.joint("head") + Vector3(0, 0, -0.20))


func _dark() -> void:
	face.say("")
	if face2:
		face2.say("")


func _show(what: String) -> void:
	face.say(what)
	if face2:
		_second(what, _run)
	_hear("ember", puppet.joint("head"), 1.3)


# ------------------------------------------------------------ timing

func new_run() -> int:
	_run += 1
	_mouth = "head"
	_fallen = false
	_bare = false
	return _run


## waits, and says whether this is still what it should be doing
func rest(secs: float, run: int) -> bool:
	await get_tree().create_timer(secs, true, false, false).timeout
	return is_inside_tree() and run == _run


func _arrived(run: int) -> bool:
	while is_inside_tree() and run == _run and (walking() or not turned()):
		await get_tree().process_frame
	return is_inside_tree() and run == _run


func _until(what: Callable, run: int) -> bool:
	while is_inside_tree() and run == _run and not what.call():
		await get_tree().process_frame
	return is_inside_tree() and run == _run


# ------------------------------------------------------------ things to look at

func see(what: Variant) -> void:
	if what == null:
		look = Callable()
	elif what is Callable:
		look = what
	else:
		look = func() -> Variant: return what


func _at_bowl() -> Variant:
	return bowl.global_position + Vector3(0, 0.03, 0) if is_instance_valid(bowl) else null


# ------------------------------------------------------------ the bowl in its hands

func _move_bowl(dt: float) -> void:
	if not _holding:
		return
	_tip.follow(_tip_to, dt)
	_bowl_way.frame(dt)
	if not is_instance_valid(bowl):
		return
	var t := global_transform * _bowl_way.now
	bowl.global_transform = t
	bowl.hear(t, Vector3.ZERO)
	for o in bowl.cargo:
		o.global_transform = t * o.seat
		o.hear(o.global_transform, Vector3.ZERO)


## in front of the chest; the arms soften the steps
func _carry() -> Transform3D:
	var c := puppet.joint("chest")
	var b := Basis(Vector3.UP, puppet.turn[puppet.at.chest].get_euler().y * 0.7)
	var want := Vector3(c.x * 0.5, lerpf(c.y, puppet.rest[puppet.at.chest].y - 0.02, 0.5 if sitting == 0.0 else 0.0) - 0.075, c.z) + b * Vector3(0, 0, -0.335 - belly)
	if (_steady.now as Vector3) == Vector3.ZERO:
		_steady.jump(want)
	return Transform3D(b * Basis(Vector3.RIGHT, _tip.now), _steady.follow(want, get_process_delta_time()))


## at the dark opening of the hood
func _at_lips() -> Transform3D:
	var n := puppet.neck2 if _mouth == "head2" else puppet.neck
	var b := n * Basis(Vector3.RIGHT, _tip.now)
	var lip := puppet.joint(_mouth) + n * _lips
	return Transform3D(b, lip - b * Vector3(0, RIM, ROUND))


func _away_from_me() -> Transform3D:
	var c := puppet.joint("chest")
	return Transform3D(Basis(Vector3.RIGHT, -0.10), Vector3(0.05, c.y - 0.10, c.z - 0.52))


func _on(place: Vector3) -> Transform3D:
	return global_transform.affine_inverse() * Transform3D(Basis(), place)


## both hands round the bowl from the sides
func _on_bowl(s: int) -> Transform3D:
	var t: Transform3D = _bowl_way.now if _holding else (global_transform.affine_inverse() * bowl.global_transform if is_instance_valid(bowl) else _carry())
	var k: float = Puppet.SIGN[s]
	return t * grip(s, Vector3(k * 0.118, 0.028, 0.072), Vector3(-k * 0.30, -0.10, -1.0), Vector3(-k, 0.42, 0.0))


## only one hand, under it
func _under_bowl(s: int) -> Transform3D:
	var k: float = Puppet.SIGN[s]
	return _bowl_way.now * grip(s, Vector3(k * 0.095, -0.028, 0.085), Vector3(-k * 0.55, 0.05, -1.0), Vector3(-k * 0.15, 1, 0.0))


func _reach_for(it: Item, secs: float) -> void:
	bowl = it
	reaching = true
	see(_at_bowl)
	hands[0].go(_on_bowl.bind(0), secs, Vector3(0, 0.05, 0))
	hands[1].go(_on_bowl.bind(1), secs * 1.12, Vector3(0, 0.05, 0), 0.05)
	close = Vector2(0.12, 0.12)


func _have() -> void:
	close = Vector2(0.42, 0.42)
	_steady.jump(Vector3.ZERO)
	_tip.jump(0.0)
	_tip_to = 0.0
	_bowl_way.now = global_transform.affine_inverse() * bowl.global_transform
	_holding = true
	_hear("grab", _bowl_way.now.origin, 0.8)
	took.emit(bowl)


## puts the bowl down there, in the world
func _put_down(place: Vector3, secs := 0.7) -> void:
	_tip_to = 0.0
	reaching = true
	_bowl_way.go(_on.bind(place), secs, Vector3(0, 0.06, 0))


func _let_go() -> void:
	reaching = false
	_holding = false
	bowl = null


func hands_free(secs := 0.6, wait := 0.0) -> void:
	for s in 2:
		hands[s].go((on_knee if sitting > 0.6 else hang).bind(s), secs, Vector3.ZERO, wait + 0.07 * s)
	close = Vector2(0.35, 0.35)


# ------------------------------------------------------------ what it does

func belongs_on(number: int, seat_: Dictionary) -> void:
	seat_no = number
	seat_spot = seat_.duplicate()
	seat_spot.at += dir(seat_.face) * (behind - BEHIND)


## out of the forest, along these points, and down on its seat
func arrive(points: Array) -> void:
	var run := new_run()
	state = "coming"
	visible = true
	see(func() -> Variant: return cook.call() if left_to_go() < 5.5 and cook.is_valid() else null)
	walk(points + Paths.way(points[-1] if points else spot, seat_spot.stand) + [seat_spot.at], seat_spot.face)
	if not await _arrived(run): return
	await _take_seat(run)


func _take_seat(run: int) -> void:
	see(null)
	tilt = Vector3(-0.25, 0.35, 0)                                   # one look back at where it will land
	if not await rest(0.35, run): return
	if not _holding:
		for s in 2:
			hands[s].go(on_knee.bind(s), 1.25, Vector3(0, 0, -0.10), 0.12 * s)
	tilt = Vector3.ZERO
	sit(seat_spot.high)
	if not await _until(func() -> bool: return sitting >= 1.0, run): return
	shrug = Vector2(0.025, 0.025)
	if not await rest(0.45, run): return
	shrug = Vector2(-0.012, -0.012)                                  # and lets the day go
	breath = 2.2
	state = "waiting"
	seated.emit()
	if not _holding:
		if float(Figure.of(kind, "visor_falls")) != 0.0:
			await _visor_falls(run)
		_pass_time(run)


## from where it stands, or first away from the log it sat on
func _to(there: Vector3) -> Array:
	if spot.distance_to(seat_spot.at) < 0.3:
		return [seat_spot.stand] + Paths.way(seat_spot.stand, there)
	return Paths.way(spot, there)


func _get_up(run: int) -> bool:
	if not _holding:
		close = Vector2(0.35, 0.35)
		for s in 2:
			hands[s].go(hang.bind(s), 1.2, Vector3(0, 0, -0.08), 0.25)
	_hear("leather", puppet.joint("hips"), 0.8)
	rise()
	return await _until(func() -> bool: return sitting <= 0.0, run)


## what somebody does who waits for food by a fire
func _pass_time(run: int) -> void:
	while await rest(_luck.randf_range(1.2, 2.6), run):
		breath = 1.0
		if face2:
			look2 = [cook, func() -> Variant: return fire, _aside][_luck.randi() % 3]
		match _luck.randi_range(0, 4):
			0, 1:                                                       # warms its hands
				see(fire)
				lean = Vector3(0.18, 0, 0)
				for s in 2:
					hands[s].go(_to_fire.bind(s), 0.9, Vector3(0, 0.05, 0), 0.1 * s)
				close = Vector2(0.05, 0.05)
				if not await rest(_luck.randf_range(2.4, 4.0), run): return
				lean = Vector3.ZERO
				hands_free(0.9)
			2, 3:                                                       # what is the cook doing over there?
				see(cook if cook.is_valid() else null)
				lean = Vector3(0.05, 0, _luck.randf_range(-0.10, 0.10))
				if not await rest(_luck.randf_range(2.0, 4.0), run): return
				lean = Vector3.ZERO
				see(null)
			4:                                                          # nods off, and catches itself
				see(null)
				tilt = Vector3(-0.42, 0.1, 0.10)
				if not await rest(2.2, run): return
				if float(Figure.of(kind, "visor_falls")) != 0.0:
					await _visor_falls(run)
					continue
				tilt = Vector3(0.10, 0, 0)
				if not await rest(0.5, run): return
				tilt = Vector3.ZERO


func _to_fire(s: int) -> Transform3D:
	var k: float = Puppet.SIGN[s]
	var c := puppet.joint("chest")
	var flutter := 0.012 * sin(_t * 1.7 + s * 1.3)
	return grip(s, Vector3(c.x + k * 0.15, c.y - 0.12 + flutter, c.z - 0.42), Vector3(-k * 0.12, 0.42, -1), Vector3(-k * 0.1, -0.5, -1))


## a bowl stands on the counter: gets up and goes there. `from`: where to stand
func fetch(it: Item, from: Vector3) -> void:
	var run := new_run()
	state = "fetching"
	breath = 1.0
	lean = Vector3.ZERO
	tilt = Vector3.ZERO
	see(func() -> Variant: return it.global_position if is_instance_valid(it) else null)
	if sitting > 0.0 and not await _get_up(run): return
	walk(_to(from), 0.0)
	if not await _arrived(run): return
	state = "at_counter"
	lean = Vector3(0.20, 0, 0)
	_reach_for(it, 0.75)
	if not await rest(0.95, run): return
	_have()


## a cook holds a bowl out to it
func accept(it: Item) -> void:
	new_run()
	state = "taking"
	breath = 1.0
	tilt = Vector3.ZERO
	lean = Vector3(0.12, 0, 0)
	_reach_for(it, 0.42)
	if not await rest(0.50, _run): return
	_have()


## puts its hands out when a cook comes near with a bowl
func invite(on: bool) -> void:
	if on:
		new_run()
		see(cook if cook.is_valid() else null)
		tilt = Vector3.ZERO
		lean = Vector3(0.14, 0, 0)
		close = Vector2(0.12, 0.12)
		for s in 2:
			hands[s].go(_begging.bind(s), 0.55, Vector3.ZERO, 0.06 * s)
	else:
		lean = Vector3.ZERO
		hands_free()
		_pass_time(new_run())


func _begging(s: int) -> Transform3D:
	var k: float = Puppet.SIGN[s]
	var c := puppet.joint("chest")
	return grip(s, Vector3(c.x + k * 0.12, c.y - 0.13, c.z - 0.40), Vector3(-k * 0.1, 0.1, -1), Vector3(-k * 0.35, 1, 0.1))


## the first taste: smells it, lifts it into the dark, and for a moment nothing happens at all
func taste(what: String) -> void:
	var run := new_run()
	state = "tasting"
	lean = Vector3.ZERO
	_bowl_way.go(_carry, 0.75, Vector3(0, 0.05, 0))
	if not await rest(0.85, run): return
	reaching = false
	lean = Vector3(0.14, 0, 0)                                       # smells it
	see(null)
	tilt = Vector3(-0.38, 0, 0.0)
	if not await rest(0.75, run): return
	lean = Vector3.ZERO
	if not await _drink(run, 0.5, 0.34): return
	see(null)
	if not await rest(0.55, run): return                             # nothing moves
	await _react(what, run)


func _drink(run: int, tip: float, part: float) -> bool:
	tilt = Vector3(0.06, 0, 0)
	_bare = true
	_bowl_way.go(_at_lips, 0.55)
	if not await rest(0.5, run): return false
	_tip_to = tip
	tilt = Vector3(0.20 + tip * 0.25, 0, 0)
	_hear("slurp", puppet.joint(_mouth), 0.6)
	if not await rest(0.35, run): return false
	sip.emit(part)
	if not await rest(0.55 + tip * 0.5, run): return false
	_hear("gulp", puppet.joint(_mouth), 1.1)
	_tip_to = 0.0
	tilt = Vector3.ZERO
	_bowl_way.go(_carry, 0.55)
	_bare = false
	return await rest(0.55, run)


func _react(what: String, run: int) -> void:
	_show(what)
	thinks.emit(what)
	match what:
		"delighted":
			shrug = Vector2(0.05, 0.05)
			tilt = Vector3(0.22, 0, 0)
			if not await rest(0.32, run): return
			see(cook if cook.is_valid() else null)
			tilt = Vector3(0.05, 0, 0)
			for i in 6:                                                 # sways like somebody who knows a song
				var k := 1.0 if i % 2 else -1.0
				lean = Vector3(-0.02, 0, 0.11 * k)
				tilt.z = -0.20 * k
				shift = Vector3(0.022 * k, -0.018 if sitting == 0.0 else 0.0, 0)
				shrug = Vector2(0.03, 0.0) if k > 0 else Vector2(0.0, 0.03)
				if not await rest(0.21, run): return
				shift.y = 0.0
				if not await rest(0.21, run): return
		"unsure":
			lean = Vector3(-0.05, 0, 0.05)
			tilt = Vector3(0.04, 0.0, 0.34)
			if not await rest(1.1, run): return
			tilt = Vector3(-0.26, 0, -0.26)                                # down to the bowl
			if not await rest(1.0, run): return
			see(cook if cook.is_valid() else null)
			tilt = Vector3(0, 0, 0.12)
			shrug = Vector2(0.055, 0.055)
			if not await rest(0.6, run): return
		"disgusted":
			lean = Vector3(-0.24, 0, 0)
			shift = Vector3(0, 0, 0.05)
			tilt = Vector3(0.14, 0.42, 0.1)                                # turns away, but never so far that its face can't be read
			shrug = Vector2(0.06, 0.06)
			_bowl_way.go(_away_from_me, 0.22)
			if not await rest(0.45, run): return
			for i in 5:
				lean.y = 0.09 if i % 2 else -0.09
				if not await rest(0.085, run): return
			lean.y = 0.0
			if not await rest(0.7, run): return
			tilt = Vector3(-0.20, 0.05, 0.20)
			if not await rest(0.8, run): return
		"hot":
			lean = Vector3(-0.16, 0, 0)
			tilt = Vector3(0.34, 0, 0)
			shrug = Vector2(0.06, 0.06)
			_bowl_way.go(_away_from_me, 0.20)
			hands[1].go(_under_bowl.bind(1), 0.15)
			hands[0].go(_fan, 0.28, Vector3(0, 0.05, -0.05))
			close = Vector2(0.0, 0.5)
			for i in 6:
				if sitting == 0.0:
					shuffle(i % 2)
				tilt = Vector3(0.22, 0.22 if i % 2 else -0.22, 0)
				if not await rest(0.32, run): return
			hands[0].go(_on_bowl.bind(0), 0.5)
			close = Vector2(0.42, 0.42)
		"salty":
			shrug = Vector2(0.085, 0.085)
			lean = Vector3(0.10, 0, 0)
			tilt = Vector3(-0.12, 0, 0)
			if not await rest(0.35, run): return
			for i in 9:
				tilt = Vector3(-0.05, (0.30 - 0.026 * i) * (1.0 if i % 2 else -1.0), 0.05)
				if not await rest(0.10, run): return
			tilt = Vector3(0.10, 0, 0.12)
			if not await rest(0.6, run): return
	lean = Vector3.ZERO
	shift = Vector3.ZERO
	shrug = Vector2.ZERO
	tilt = Vector3.ZERO
	see(cook if cook.is_valid() else null)
	_bowl_way.go(_carry, 0.6)
	if not await rest(0.6, run): return
	state = "tasted"
	finished.emit(what)


func _fan(s := 0) -> Transform3D:
	var h := puppet.joint("head")
	var w := sin(_t * 21.0)
	return Transform3D(Basis(Vector3.UP, 0.40 * w) * puppet.wrist(s, Vector3(-0.55, 0.9, -0.1), Vector3(-0.75, 0, 0.65)),
			h + puppet.neck * Vector3(0.30 + 0.025 * w, -0.13, -0.20 - 0.03 * w))      # from the side, the face stays free


## back to its seat with the bowl, to eat the rest in peace
func settle_down() -> void:
	var run := new_run()
	state = "settling"
	see(null)
	walk(Paths.way(spot, seat_spot.stand) + [seat_spot.at], seat_spot.face)
	if not await _arrived(run): return
	_dark()
	await _take_seat(run)
	if run == _run:
		await eat_up()


func eat_up() -> void:
	var run := new_run()
	state = "eating"
	see(fire)
	for part: float in [0.24, 0.22, 0.20]:
		if not await rest(_luck.randf_range(1.2, 2.2), run): return
		if face2:
			_mouth = "head2" if _mouth == "head" else "head"            # they take turns
		if not await _drink(run, 0.65 + (0.5 if part < 0.21 else 0.0), part): return
		see(fire)
	state = "done"
	finished.emit("empty")


## carries the bowl back to the counter, `from`: where to stand, `place`: where the bowl goes, both in the world
func bring_back(from: Vector3, place: Vector3) -> void:
	var run := new_run()
	state = "returning"
	see(null)
	_tip_to = 0.0
	if sitting > 0.0 and not await _get_up(run): return
	walk(_to(from), 0.0)
	if not await _arrived(run): return
	state = "giving"
	see(_at_bowl)
	lean = Vector3(0.20, 0, 0)
	_put_down(place, 0.8)
	if not await rest(0.9, run): return
	close = Vector2(0.05, 0.05)
	if not await rest(0.12, run): return
	if is_instance_valid(bowl):
		Sfx.hit(bowl.card.sound, "wood", place, 0.40, bowl.mass)
	_let_go()
	lean = Vector3.ZERO
	hands_free(0.6)
	state = "free"


## a cook takes the empty bowl out of its hands
func relieved() -> void:
	new_run()
	_let_go()
	lean = Vector3.ZERO
	hands_free(0.6)
	state = "free"


## has it at once, without the reaching
func catch_up(it: Item) -> void:
	bowl = it
	for s in 2:
		hands[s].go(_on_bowl.bind(s), 0.3)
	_have()
	_bowl_way.go(_carry, 0.4)


## away down the road
func leave(way: Array) -> void:
	var run := new_run()
	state = "leaving"
	breath = 1.0
	lean = Vector3.ZERO
	if sitting > 0.0 and not await _get_up(run): return
	see(cook if cook.is_valid() else null)
	tilt = Vector3(-0.30, 0, 0)                                      # a nod to the cook
	if not await rest(0.45, run): return
	tilt = Vector3.ZERO
	if not await rest(0.35, run): return
	see(null)
	walk(_to(way[0]) + way.slice(1))
	if not await _until(func() -> bool: return left_to_go() < 6.0, run): return
	_dark()
	if not await _until(func() -> bool: return not walking(), run): return
	visible = false
	state = "away"
	gone.emit()


## somebody took the bowl out of its hands
func robbed() -> void:
	var run := new_run()
	_let_go()
	_show("unsure")
	see(cook if cook.is_valid() else null)
	lean = Vector3(-0.10, 0, 0)
	shrug = Vector2(0.05, 0.05)
	close = Vector2(0.05, 0.05)
	if not await rest(1.6, run): return
	_dark()
	lean = Vector3.ZERO
	shrug = Vector2.ZERO
	hands_free(0.8)
	if sitting > 0.5:
		state = "waiting"
		_pass_time(run)
	else:
		walk(Paths.way(spot, seat_spot.stand) + [seat_spot.at], seat_spot.face)
		if not await _arrived(run): return
		await _take_seat(run)


## for a friend who comes in the middle of it: straight to where it is by now, with what it has in its hands. Guests lets it go on from there.
func skip_to(where: Vector3, facing: float, sits: bool, face_: String, has: Item = null) -> void:
	new_run()
	visible = true
	if sits:
		stand_at(seat_spot.at, seat_spot.face)
		seat = seat_spot.high
		sitting = 1.0
		puppet.clothes.fresh = true
		for s in 2:
			hands[s].jump(on_knee.bind(s))
	else:
		stand_at(where, facing)
	face.say(face_)
	if face2:
		face2.say(SECOND[face_][-1] if SECOND.has(face_) else "")
	if has:
		bowl = has
		_bowl_way.jump(_carry)
		_holding = true
		close = Vector2(0.42, 0.42)
		for s in 2:
			hands[s].jump(_on_bowl.bind(s))


func wait_here() -> void:
	state = "waiting"
	_pass_time(new_run())
