class_name Traveler
extends Body
## A traveler who comes out of the forest to eat: sits down by the fire, takes a bowl, tastes, shows what it thinks, and goes on its way.
## Guests (guests.gd) tells every device the same few things: arrive, come for a bowl, take, leave. The rest happens here.

signal seated
signal took(bowl: Item)
signal sip(part: float)                    # drinks this share of a full bowl
signal swallowed(bits: Array)              # these pieces are gone into the dark
signal thinks(face: String)
signal finished(what: String)              # has tasted it and says so with this face; later "empty", or "half" when it leaves the rest
signal spits                               # and this is where it goes
signal puffs(smoke: bool)                  # out of the hood: smoke, or steam
signal lays                                # its slip of paper lies on the counter
signal pays                                # its coins do
signal unloads                              # what it brought on its back stands on the ground
signal feeds(from: Vector3)                  # throws a stick on the fire, out of its hand there
signal gathered                            # it is at its place round a big tray
signal pulls(place: Vector2)               # and takes a handful from there, see feast.gd
signal unties                                # a gift from far away stands on the counter, and its hands are at the knot, see fame/bundles.gd
signal helps(what: String, child: int)      # itself from the pot over the fire: "dips", "tastes", "pours", or "child" when that one had a sip, see cup.gd
signal gone

const COUNTER := 1.0                       # height of the table
const LIVELY := 1.75                       # how much faster than a figure's own pace they all walk,
const TEMPO := 1.5                         # and how much quicker they do everything else than it is written below. Hassan: "fast and funky"
const STIR := 0.62                         # seconds for one turn with a spoon
const LATE := 200.0                        # who waits so long for its food nods off, seconds. The sleeper needs less
const FAR := 7.0                           # metres from the eyes: nobody sees any more whether it throws a shade,
const CALM := 3.2                          # and whether somebody who only sits there moves in every picture or in every other one
const FORWARD := 0.34                      # as far as it bends to take something
static var BEFORE: float:                    # so far in front of the counter it stands (z)
	get:
		return Places.front("before")

var number := 0                            # the same for all players
var kind := ""                             # which figure, see figure.gd
var belly := 0.0
var _lips := Vector3(0, 0.035, -0.135)      # from the head's joint
var face := Face.new()
var fire := Vector3.INF                    # what it warms its hands at
var cook := Callable()                     # gives the place of a cook's eyes, or null
var bowl: Item                             # what it holds: a bowl, a glass
var ware: Dictionary = Ware.WAYS.sip       # how that is held, see ware.gd
var how := "sip"                           # sip, bite or scoop
var seat_spot := {}                        # see Paths.seats(), `at` fits its own legs
var seat_no := -1
var taken := Callable()                    # does somebody else still sit there?
var state := "away"
var had: Array[String] = []                # what it has eaten already. The host's to know
var parent := 0                            # a child (little.gd) came with this one: its number,
var big: Traveler                          # and itself,
var kids: Array[Traveler] = []             # and these came with it
var hand := 1                              # a child goes at this hand of its parent: 0 the right one, 1 the left
var along := 1.0                           # and sits on this side of it along the log, see Paths.small_seat()
var fed := false                           # has eaten. The host's to know
var rests := false                         # and sits by the fire until its family has, too
var goes := false                          # has eaten and only brings the bowl back and pays: its seat is free
var sets_off := false                      # it goes, with all who belong to it
var stays := 0.0                           # sits on for so many seconds, though it has eaten
var goes_on := false                       # without having eaten: the camp breaks up, see Guests.goes_on()
var brisk := false                         # somebody else is waiting for a place by the fire
var eats := "all"                          # spits, half, all or bounce: what it does with its food. Comes with the taste
var why := ""                              # and the face of the first bite
var minds := false                         # and it isn't for one of its kind: a small bowl, an egg
var pat := 0.0                             # a hand that pats or knocks, so far off, metres
var waited := 0.0                          # for its food, since it sat down
var asleep := false
var sipped := 0                            # how many of the sips, bites or handfuls after the first one are down
var laid := false                          # its slip lies on the counter
var _slept := false
var _sheet: Node3D                         # the slip, as long as it has it in its hand
var _sheet_way := Way.new()
var _slip := Callable()                    # where it goes
var gift := ""                              # what that is, for Guests
var leads := {}                            # it walks before a horse and a cart: {way: Callable(from) -> points, there: Callable -> does the cart stand?, leave: Callable, horse: what it looks at then}. See journey/kitchen_comes.gd
var load_ := {}                             # something big on its back: {node, place: Callable -> where it goes}. See carry()
var _load_way := Way.new()
var _load_box := AABB()
var _load_turn := Basis()
var _ropes: Array[MeshInstance3D] = []
var offers := {}                           # a gift from far away: {node, at: where it goes, in the world, wide: how far its sides are from its middle; then open, bare: does nothing lie on the cloth any more?, folds, gone}. See fame/bundles.gd
var _gift: Node3D                          # as long as it has that in its hands
var _gift_way := Way.new()
var _gift_big := 1.0
var _stick: Node3D                         # for the fire, in its right hand
var cup: Cup                               # its own, with some of the pot over the fire in it, see cup.gd
var pot_said := {}                         # and what it thinks of that: {face, good, kids}. From the host
var _bowl_way := Way.new()
var _turn := Basis()                       # how the bowl itself was turned when it got it: that stays, only its hands don't care
var feast := {}                            # it eats from one big tray with others: {tray, food, edge, low}, see feast.gd
var given := false                         # out of a cook's hand, not from the counter
var _plate := Way.new()                    # the saucer in its left hand, if there is one
var _spoon_way := Way.new()
var _saucer: Node3D
var _spoon: MeshInstance3D
var _bits: Array[Item] = []                # what its fingers bring up from a plate,
var _lump: Node3D                          # or a bit of it that isn't a thing of its own
var _heap := false                         # none of it is
var _holding := false
var _tip := Soft.new(0.0, 1.1, 0.9)
var _tip_to := 0.0
var _steady := Soft.new(Vector3.ZERO, 2.4, 0.9)
var _run := 0
var _luck := RandomNumberGenerator.new()
var _pitch_of_it := 1.0                    # small ones sound lighter
var _hush := 0.0
var _since := 0.0                          # its last movement, seconds
var _shaded := true
var _bare := false                         # helmet and visor out of the way
var _elbows := 0.0
var _hemmed := [0.0, 0.0]                  # somebody is close on its right, its left: 1, and that elbow stays in
var _tight := [false, false]
var _looked := 0.0                         # seconds since it looked who is beside it
var _tucks := 0.0                           # it turns round between others, the bowl close to its chest: 1
var _off := 0.0
var _fallen := false                       # a loose visor
var _visor := 0.0
var _visor_speed := 0.0
var _moved: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]


func _init(number_ := 1) -> void:
	number = number_
	process_priority = -1                                    # before the soup, or the soup in its bowl comes one picture late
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
	pace = float(Figure.of(kind, "pace")) * sqrt(legs) * LIVELY
	hurry = 1.5
	puppet.clothes.fit(Figure.of(kind, "back"), Figure.of(kind, "skirt"), Figure.of(kind, "thigh"))
	puppet.clothes.room = Vector2(float(Figure.of(kind, "round")) - 0.07, float(Figure.of(kind, "flies")) - 0.09)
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
	before_hands = _move_bowl
	for w: Way in [hands[0], hands[1], _bowl_way, _plate, _spoon_way, _sheet_way, _load_way, _gift_way]:
		w.quick = TEMPO
	_pitch_of_it = clampf(1.0 + (0.80 - puppet.tall_leg) * 0.7, 0.85, 1.35)
	stepped.connect(func(s: int, hard: float) -> void: _hear("boot", puppet.foot[s].origin, 1.1 * hard))
	sat.connect(_heard_sitting)
	state = "here"


func _process(dt: float) -> void:
	if visible and puppet:
		if state == "waiting":
			waited += dt
		_since += dt
		if _spares():
			return
		_armour(_since)
		frame(_since)
		_rustle(_since)
		_since = 0.0


## ten of them at the fire are a lot of work for a weak phone
func _spares() -> bool:
	var eyes := get_viewport().get_camera_3d()
	if eyes == null:
		return false
	var off := eyes.global_position.distance_squared_to(global_position)
	if _shaded == (off > FAR * FAR):
		_shaded = not _shaded
		for m: MeshInstance3D in puppet.bones.find_children("*", "MeshInstance3D", true, false):
			if m != face:
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _shaded else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return state in ["waiting", "resting"] and sitting >= 1.0 and not _holding and off > CALM * CALM and _since < 0.08 and (Engine.get_process_frames() + number) % 2 == 0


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


func _dark() -> void:
	face.say("")


func _show(what: String) -> void:
	face.say(what)
	_hear("ember", puppet.joint("head"), 1.3)


# ------------------------------------------------------------ timing

func new_run() -> int:
	_run += 1
	_slept = asleep
	asleep = false
	_fallen = false
	_bare = false
	bows = 0.0
	if is_instance_valid(_stick):                                    # drops it, there is something better to do
		_stick.queue_free()
	if is_instance_valid(cup):
		cup.away()
	cup = null
	return _run


## waits, and says whether this is still what it should be doing
func rest(secs: float, run: int) -> bool:
	await get_tree().create_timer(secs / TEMPO, true, false, false).timeout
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
	if feast and is_instance_valid(feast.tray):
		return feast.tray.global_position + Vector3(0, 0.03, 0)
	return bowl.global_position + Vector3(0, 0.03, 0) if is_instance_valid(bowl) else null


# ------------------------------------------------------------ the bowl in its hands

func _move_bowl(dt: float) -> void:
	_elbows = move_toward(_elbows, 1.0 if _bare or state == "paying" and reaching else 0.85 if how == "scoop" and _holding else 0.0, dt * 3.5)
	_tucks = move_toward(_tucks, 1.0 if walking() and (spot.z < 2.2 or absf(angle_difference(yaw, want_yaw)) > 0.5) else 0.0, dt * 4.0)
	_looked += dt
	if _looked > 0.3:
		_looked = 0.0
		for s in 2:
			_tight[s] = berth != null and not walking() and berth.beside(self, s)
	for s in 2:                                                      # out to the sides on the way to the hood, or the arms go through the cape
		var k: float = Puppet.SIGN[s]
		_hemmed[s] = move_toward(_hemmed[s], 1.0 if _tight[s] else 0.0, dt * 3.0)
		puppet.elbow[s] = Vector3(k * 0.40, -0.90, 0.35).lerp(Vector3(k * 1.05, -0.60, -0.15), smoothstep(0.0, 1.0, _elbows) * (1.0 - (0.9 if feast else 0.5) * float(_hemmed[s])))      # round a fish they kneel closer than on a log
	gives = Feast.gives_way(self) if feast else 0.0
	if is_instance_valid(_sheet):
		_sheet.global_transform = global_transform * _sheet_way.frame(dt)
	if load_ and is_instance_valid(load_.node):
		load_.node.global_transform = global_transform * _load_way.frame(dt)
		_pull_ropes()
	if is_instance_valid(_gift):
		_gift.global_transform = global_transform * _gift_way.frame(dt).scaled_local(Vector3.ONE * _gift_big)
	if is_instance_valid(_stick):
		_stick.global_transform = global_transform * _in_fist()
	if is_instance_valid(cup):
		cup.frame(dt)
	if _lump and feast:
		_move_bits()
	if not _holding:
		return
	_tip.follow(_tip_to, dt)
	if is_instance_valid(_saucer):
		_plate.frame(dt)                                         # first: the rest stands on it
	_bowl_way.frame(dt)
	if not is_instance_valid(bowl):
		return
	var turned := Transform3D(_turn, Vector3.ZERO)
	var t := global_transform * _bowl_way.now * turned
	bowl.global_transform = t
	bowl.hear(t, Vector3.ZERO)
	for o in bowl.cargo:
		if o not in _bits:
			o.global_transform = t * o.seat
			o.hear(o.global_transform, Vector3.ZERO)
	if _bits or _lump:
		_move_bits()
	if is_instance_valid(_saucer):
		_saucer.global_transform = global_transform * _plate.now * turned
		if is_instance_valid(_spoon):
			_spoon.global_transform = global_transform * _spoon_way.frame(dt)


func _carry() -> Transform3D:
	if how == "bite":
		return _food_up()
	return _on_saucer() if is_instance_valid(_saucer) else _before_chest()


## in front of the chest; the arms soften the steps
func _before_chest() -> Transform3D:
	var c := puppet.joint("chest")
	var b := Basis(Vector3.UP, puppet.turn[puppet.at.chest].get_euler().y * 0.7)
	var want := Vector3(c.x * 0.5, lerpf(c.y, puppet.rest[puppet.at.chest].y - 0.02, 0.5 if sitting == 0.0 else 0.0) - 0.075 * puppet.small, c.z) + b * Vector3(0, 0, (-0.335 + 0.05 * _tucks) * puppet.small - belly)
	if (_steady.now as Vector3) == Vector3.ZERO:
		_steady.jump(want)
	return Transform3D(b * Basis(Vector3.RIGHT, _tip.now), _steady.follow(want, get_process_delta_time()))


## at the dark opening of the hood
func _at_lips() -> Transform3D:
	var n := puppet.neck
	var b := n * Basis(Vector3.RIGHT, _tip.now)
	var lip := puppet.joint("head") + n * _lips
	return Transform3D(b, lip - b * Vector3(0, ware.high, ware.wide))


func _away_from_me() -> Transform3D:
	var c := puppet.joint("chest")
	return Transform3D(Basis(Vector3.RIGHT, -0.10), Vector3(0.05, c.y - 0.10 * puppet.small, c.z - 0.52 * puppet.small))


func _on(place: Vector3) -> Transform3D:
	return global_transform.affine_inverse() * Transform3D(Basis(), place)


## both hands round the bowl from the sides
func _on_bowl(s: int) -> Transform3D:
	var t: Transform3D = _bowl_way.now if _holding else (_there() if is_instance_valid(bowl) else _carry())
	var k: float = Puppet.SIGN[s]
	var o := puppet.small
	return t * grip(s, Vector3(k * (ware.wide + 0.034 * o), 0.028 * o, 0.072 * o), Vector3(-k * 0.30, -0.10, -1.0), Vector3(-k, 0.42, 0.0))


## only one hand, under it
func _under_bowl(s: int) -> Transform3D:
	var k: float = Puppet.SIGN[s]
	var o := puppet.small
	return _bowl_way.now * grip(s, Vector3(k * (ware.wide + 0.011 * o), -0.028 * o, 0.085 * o), Vector3(-k * 0.55, 0.05, -1.0), Vector3(-k * 0.15, 1, 0.0))


# ------------------------------------------------------------ a glass on a saucer: left hand under it, right hand at the glass

func _on_saucer() -> Transform3D:
	return _plate.now * Ware.rest(bowl, _saucer).affine_inverse() if is_instance_valid(bowl) else _plate.now


func _saucer_at_chest() -> Transform3D:
	var c := _before_chest()                                         # but it stays level when the glass tips
	return Transform3D(c.basis * Basis(Vector3.RIGHT, -float(_tip.now)), c * Vector3(-0.045, 0.015, 0.055))


func _saucer_on_knee() -> Transform3D:
	var p := puppet.joint("knee_L")
	return Transform3D(Basis(), p + Vector3(0.012, lap - 0.036 * puppet.small, 0.055 * puppet.small))


func _under_saucer() -> Transform3D:
	var t: Transform3D = _plate.now if _holding or not is_instance_valid(_saucer) else _there() * Ware.rest(bowl, _saucer)
	return t * grip(1, Vector3(-0.058, -0.022, 0.082), Vector3(0.55, 0.05, -1.0), Vector3(0.15, 1, 0.0))


## from the side: on the table and on its knee there is no room below
func _beside_saucer() -> Transform3D:
	var t: Transform3D = _plate.now if _holding or not is_instance_valid(_saucer) else _there() * Ware.rest(bowl, _saucer)
	return t * grip(1, Vector3(-0.088, 0.020, 0.062), Vector3(0.42, -0.10, -1.0), Vector3(1, -0.25, 0.0))


func _at_glass() -> Transform3D:
	var t: Transform3D = _bowl_way.now if _holding or not is_instance_valid(bowl) else _there()
	return t * grip(0, Vector3(ware.wide + 0.036 * puppet.small, ware.high * 0.62, 0.078 * puppet.small), Vector3(-0.40, -0.06, -1.0), Vector3(-1, 0.10, 0.0))


func _spoon_on_saucer() -> Transform3D:
	return _on_saucer() * Transform3D(_turn, Vector3.ZERO) * Ware.rest(bowl, _spoon) if is_instance_valid(bowl) else _spoon_way.now


## round and round on the bottom of the glass
func _spoon_in_glass(began: float) -> Transform3D:
	var a := maxf(0.0, _t - began) * TAU / STIR
	var up := Vector3(0.20 + 0.10 * cos(a), 1.0, 0.16 + 0.10 * sin(a)).normalized()
	var e := Ware.ends(_spoon)
	var along: Vector3 = (e[1] - e[0]).normalized()
	var b := Basis(Quaternion(along, up))
	return _bowl_way.now * Transform3D(b, Vector3(0.010 * cos(a), 0.018, 0.010 * sin(a)) - b * e[0])


func _at_spoon() -> Transform3D:
	var e := Ware.ends(_spoon)
	var top := _spoon_way.now * (e[0] as Vector3).lerp(e[1], 0.90)
	return grip(0, top + Vector3(0.050, 0.020, 0.090) * puppet.small, Vector3(-0.42, -0.22, -1.0), Vector3(-1, -0.35, 0.1))


# ------------------------------------------------------------ food in the hand: the bitten end looks at the hood

## so that this point of the food is there, and its length goes that way
func _food_at(point: Vector3, there: Vector3, to_mouth: Vector3, up: Vector3) -> Transform3D:
	var s := Ware.shape(bowl)
	var a: Vector3 = (s.from - s.to).normalized()
	var b := Basis.looking_at(to_mouth, up) * Basis.looking_at(a, s.up).inverse()
	return Transform3D(b, there - b * point)


func _food_up() -> Transform3D:
	if not is_instance_valid(bowl):
		return _bowl_way.now
	var c := _before_chest()
	var s := Ware.shape(bowl)
	return _food_at((s.from as Vector3).lerp(s.to, 0.75), c * (Vector3(0.0 if _both_hands() else 0.07, 0.03, 0.03) * puppet.small), c.basis * Vector3(0, 0.62, 0.78), c.basis * Vector3(0, 0.78, -0.62))


## the bitten end in the dark of the hood
func _food_in() -> Transform3D:
	if not is_instance_valid(bowl):
		return _bowl_way.now
	var s := Ware.shape(bowl)
	var n := puppet.neck
	return _food_at((s.from as Vector3).lerp(s.to, minf(Ware.eaten(bowl), 0.9)), puppet.joint("head") + n * (_lips + Vector3(0, 0.03, 0.035)), n * Vector3(0, 0.30, 0.95), n * Vector3(0, 0.95, -0.30))


func _both_hands() -> bool:
	return is_instance_valid(bowl) and Ware.shape(bowl).half > 0.055


## round the end that is eaten last, or with something wide one hand on each side
func _on_food(s: int) -> Transform3D:
	if not is_instance_valid(bowl):
		return hands[s].now
	var k: float = Puppet.SIGN[s]
	var o := puppet.small
	var t: Transform3D = _bowl_way.now if _holding else _there()
	var f := Ware.shape(bowl)
	var p := t * (f.from as Vector3).lerp(f.to, 0.72 if _both_hands() else 0.86)
	if not _holding and given:                                       # the cook's hand is above it: from below
		return grip(s, p + Vector3(k * (f.half * 0.8 if _both_hands() else 0.0), -0.042 * o, 0.078 * o), Vector3(-k * 0.20, 0.10, -1.0), Vector3(-k * 0.2, 1, 0.1))
	if not _holding:                                                 # it lies there: from above
		return grip(s, p + Vector3(k * (f.half * 0.8 if _both_hands() else 0.0), 0.075 * o, 0.075 * o), Vector3(-k * 0.25, -0.62, -1.0), Vector3(-k * 0.3, -1, 0.35))
	if _both_hands():
		return grip(s, p + Vector3(k * (f.half * 0.92 + 0.012), -0.018 * o, 0.070 * o), Vector3(-k * 0.22, 0.10, -1.0), Vector3(-k, 0.35, 0.0))
	return grip(s, p + Vector3(k * (f.half + 0.030 * o), -0.020 * o, 0.074 * o), Vector3(-k * 0.42, 0.10, -1.0), Vector3(-k, 0.10, 0.0))


# ------------------------------------------------------------ food on a plate: left hand under it, the right one brings it up

func _to_plate(turn: float) -> Transform3D:
	var c := cos(turn) * float(ware.wide) * 0.35
	var o := puppet.small
	return _bowl_way.now * grip(0, Vector3(0.102 * o + c, float(ware.high) + 0.030 * o, 0.045 * o + sin(turn) * float(ware.wide) * 0.25), Vector3(-0.90, -0.36, -0.25), Vector3(-0.20, -0.75, 0.60))      # from the side: no wrist can come from straight above a plate in its lap


func _fingers_in() -> Transform3D:
	var n := puppet.neck
	return grip(0, puppet.joint("head") + n * (_lips + Vector3(0.060, -0.055, -0.090) * puppet.small), n * Vector3(-0.42, 0.42, 0.85), n * Vector3(-0.35, 0.90, -0.10))


## between its fingertips
func _pinch() -> Vector3:
	var h: Transform3D = hands[0].now
	return h * (puppet.wrist(0, Vector3(0, 0, -1), Vector3(-1, 0, 0)).inverse() * Vector3(-0.030, 0, -0.100) * puppet.small)


func _move_bits() -> void:
	var p := global_transform * _pinch()
	for i in _bits.size():
		var o := _bits[i]
		if is_instance_valid(o):
			o.global_transform = Transform3D(o.global_basis, p + Vector3(cos(i * 2.4), 0.4 * i, sin(i * 2.4)) * 0.012 * minf(i, 3) - o.global_basis * o.shapes_middle())
			o.hear(o.global_transform, Vector3.ZERO)
	if _lump:
		_lump.global_position = p


## the next ones it takes: from the top of the heap. The same on every device
func _pick(share: float) -> void:
	var there := bowl.cargo.filter(func(o: Variant) -> bool: return is_instance_valid(o) and o.skin.visible and not Ware.shrinks(o))      # what gets smaller by itself is eaten bit by bit
	there.sort_custom(func(a: Item, b: Item) -> bool: return a.seat.origin.y > b.seat.origin.y + 0.004 or (absf(a.seat.origin.y - b.seat.origin.y) <= 0.004 and a.id < b.id))
	_bits.assign(there.slice(0, clampi(ceili(there.size() * share), 1, 6)))
	if _bits.is_empty() and (_heap or not Ware.holds(bowl)):
		_lump = _handful()
		_lump.top_level = true
		add_child(_lump)


func _handful() -> Node3D:
	for p in bowl.kitchen.parts:
		var some: Node3D = p.handful(bowl) if p.has_method("handful") else null
		if some:
			return some
	return _lump_of(Ware.lump_of(bowl, ware.lump))


func _lump_of(c: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _bit_mesh()
	m.material_override = _bit_paint(c)
	return m


static var _bit: ArrayMesh


## a small uneven ball
static func _bit_mesh() -> ArrayMesh:
	if _bit == null:
		var ball := SphereMesh.new()
		ball.radius = 0.015
		ball.height = 0.026
		ball.radial_segments = 7
		ball.rings = 4
		var a := ball.get_mesh_arrays()
		var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i in points.size():
			points[i] *= 1.0 + 0.22 * sin(points[i].x * 410.0 + points[i].y * 290.0) * cos(points[i].z * 370.0)
		a[Mesh.ARRAY_VERTEX] = points
		_bit = ArrayMesh.new()
		_bit.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return _bit


func _bit_paint(c: Color) -> Material:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	m.metallic_specular = 0.0
	return m


## what it had between its fingers is gone, or lies in the bowl again
func _bits_gone(eaten_up: bool) -> void:
	if eaten_up and _bits:
		for o in _bits:
			if is_instance_valid(o):
				o.skin.visible = false
		swallowed.emit(_bits.duplicate())
	_bits.clear()
	if _lump:
		_lump.queue_free()
		_lump = null


## the hands where they belong on what it holds
func _on_it(s: int) -> Transform3D:
	if feast:
		return Feast.rests(self, s)
	if how == "bite":
		return _on_food(s) if s == 0 or _both_hands() else (on_knee(1) if sitting > 0.6 else hang(1))
	if how == "scoop":
		if s == 1 or float(ware.high) <= 0.03:                            # a flat plate by its rim: above it the hand would be in the food
			return _under_bowl(s)
		return _to_plate(0.6) * Transform3D(Basis(), Vector3(0, 0.02, 0.02))
	if is_instance_valid(_saucer):
		return _at_glass() if s == 0 else _under_saucer()
	return _on_bowl(s)


## close to itself again: before the chest, or with a glass on its knee
func _keep_close(secs: float, high := Vector3.ZERO, on_knee_ := false) -> void:
	if is_instance_valid(_saucer):
		_plate.go(_saucer_on_knee if on_knee_ else _saucer_at_chest, secs, high)
		if _bowl_way.goal != Callable(_carry):
			_bowl_way.go(_carry, secs)
	else:
		_bowl_way.go(_carry, secs, high)


func _push_away(secs: float) -> void:
	(_plate if is_instance_valid(_saucer) else _bowl_way).go(_away_from_me, secs)


## two turns with the little spoon, and back onto the saucer with it
func _stir(run: int) -> bool:
	hands[0].go(_at_spoon, 0.45)
	if not await rest(0.45, run): return false
	_spoon_way.go(_spoon_in_glass.bind(_t + 0.35), 0.5, Vector3(0, 0.05, 0))
	tilt = Vector3(-0.34, 0, 0)
	if not await rest(0.5, run): return false
	for i in 4:
		_hear("clink", _bowl_way.now.origin, 0.35)
		if not await rest(STIR * TEMPO * 0.5, run): return false
	_spoon_way.go(_spoon_on_saucer, 0.45, Vector3(0, 0.06, 0))
	if not await rest(0.45, run): return false
	hands[0].go(_at_glass, 0.35)
	return await rest(0.35, run)


## `way`: how it is eaten, if that isn't the usual way for such a thing
## where it stands or is held now, as if it looked the same way as this one: so the hands never cross, however the cook holds it
func _there() -> Transform3D:
	var t := global_transform.affine_inverse() * bowl.global_transform
	if how == "bite":
		return t
	var up := t.basis.y.normalized()
	var x := up.cross(Vector3.BACK).normalized()
	return Transform3D(Basis(x, up, x.cross(up)), t.origin)


func _about(it: Item, way := "") -> void:
	sipped = 0
	bowl = it
	_turn = Basis()
	ware = Ware.of(it, way)
	how = ware.how
	_saucer = Ware.part(it, "saucer")
	_spoon = Ware.part(it, "spoon") as MeshInstance3D


func _reach_for(it: Item, secs: float) -> void:
	_about(it)
	reaching = true
	see(_at_bowl)
	close = Vector2(0.12, 0.12)
	if how == "bite":
		hands[0].go(_on_food.bind(0), secs, Vector3(0, 0.05, 0))
		if _both_hands():
			hands[1].go(_on_food.bind(1), secs * 1.12, Vector3(0, 0.05, 0), 0.05)
		return
	hands[0].go(_at_glass if _saucer else _on_bowl.bind(0), secs, Vector3(0, 0.05, 0))
	hands[1].go((_under_saucer if given else _beside_saucer) if _saucer else _on_bowl.bind(1), secs * 1.12, Vector3(0, 0.05, 0), 0.05)


func _have() -> void:
	close = Vector2(0.42, 0.42)
	_steady.jump(Vector3.ZERO)
	_tip.jump(0.0)
	_tip_to = 0.0
	var here := _there()
	_turn = here.basis.inverse() * (global_basis.inverse() * bowl.global_basis)
	_holding = true
	if _saucer:
		var under := here * Ware.rest(bowl, _saucer)
		_plate.jump(func() -> Transform3D: return under)
		_bowl_way.jump(_carry)
		if _spoon:
			_spoon_way.jump(_spoon_on_saucer)
		hands[1].go(_under_saucer, 0.45)
	else:
		_bowl_way.jump(func() -> Transform3D: return here)      # until it hears how it tastes
		if how == "bite":
			for s in 2:
				hands[s].go(_on_it.bind(s), 0.45)
	_hear("grab", _bowl_way.now.origin, 0.8)
	took.emit(bowl)


## puts the bowl down there, in the world
func _put_down(place: Vector3, secs := 0.7) -> void:
	_tip_to = 0.0
	reaching = true
	if is_instance_valid(_saucer):
		_plate.go(func() -> Transform3D: return _on(place) * Ware.rest(bowl, _saucer) if is_instance_valid(bowl) else _plate.now, secs, Vector3(0, 0.06, 0))
		hands[1].go(_beside_saucer, secs * 0.6)
	else:
		_bowl_way.go(_on.bind(place), secs, Vector3(0, 0.06, 0))


func _let_go() -> void:
	reaching = false
	_holding = false
	_bits_gone(false)
	if is_instance_valid(bowl) and is_instance_valid(_saucer):      # everything where it belongs, whoever has it now
		for p: Variant in [_saucer, _spoon]:
			if is_instance_valid(p):
				p.global_transform = bowl.global_transform * Ware.rest(bowl, p)
	bowl = null
	_saucer = null
	_spoon = null


func hands_free(secs := 0.6, wait := 0.0) -> void:
	for s in 2:
		hands[s].go((on_knee if sitting > 0.6 else on_thigh if kneeling > 0.6 else hang).bind(s), secs, Vector3.ZERO, wait + 0.07 * s)
	close = Vector2(0.35, 0.35)


# ------------------------------------------------------------ what it does

func belongs_on(number: int, seat_: Dictionary) -> void:
	seat_no = number
	seat_spot = seat_.duplicate()
	seat_spot.at += dir(seat_.face) * (behind - BEHIND)
	log_under = seat_spot.get("log", {})


## where it stands for something at this place on the counter, if nobody else stands there
static func before(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, -1.3, 1.3), 0, BEFORE)


var berth: Berth                           # gives everybody room, see there. Without it a body simply walks

func walk(points: Array, facing := INF) -> void:
	if berth:
		berth.walk(self, points, facing)
	else:
		super(points, facing)


## to the counter, as near to this place as somebody is willing to let it. `live`: how far along the counter that is now, if it may still change
func walk_up(p: Vector3, points := [], live := Callable(), reach := Berth.REACH) -> void:
	if points.is_empty() and seat_spot and spot.distance_to(seat_spot.at) < 0.3:       # first away from the log it sat on
		points = [seat_spot.stand]
	if berth:
		berth.walk(self, points, 0.0, p.x, live, reach)
	else:
		super.walk(points + Paths.way(points[-1] if points else spot, before(p)), 0.0)


func walking() -> bool:
	return super() or berth != null and berth.waits(self)


func left_to_go() -> float:
	return berth.far(self) if berth and berth.waits(self) else super()


## a light on a long tip stays over the table, and out of the face of its child beside it
func looks_round() -> float:
	if Figure.of(kind, "juts") > 0.0 and (feast or sitting > 0.0 and kids):
		return 0.30
	return super()


## a family turns like a line of people, slowly enough for whoever is at its end
func turns_round() -> float:
	return 0.60 if holds_hands() else 1.0


## short arms: a shoulder that swings back takes the hand out of the other one
func twists() -> float:
	return 0.25 if holds_hands() else 1.0


func holds_hands() -> bool:
	return kids.any(func(k: Variant) -> bool: return is_instance_valid(k) and not k._free)


func _at_most(fast: float) -> float:
	return berth.at_most(self, fast) if berth else fast


func stand_at(p: Vector3, facing: float) -> void:
	super(p, facing)
	if berth:
		berth.forget(self)


## Whoever sits gets up for the counter when there is room for it
func _gets_up_for_counter(run: int) -> bool:
	if berth and not await _until(func() -> bool: return berth.same.gets_up(self), run): return false
	return not is_down() or await _get_up(run)


## does it stand there already, or near enough to reach what it wants?
func _is_before(p: Vector3) -> bool:
	return berth.reaches(self, p.x) if berth else absf(spot.z - BEFORE) < 0.06 and absf(spot.x - p.x) < 0.1 and not walking()


## out of the forest, along these points, and down on its seat. With a `slip` it goes to the counter first and lays its wish there:
## slip() gives the place, sheet() the paper itself
func arrive(points: Array, slip := Callable(), sheet := Callable()) -> void:
	var run := new_run()
	state = "coming"
	if berth and not berth.may_come(self):
		visible = false
		if not await _until(berth.may_come.bind(self), run): return
	visible = true
	if kids:
		if not await _with_kids(points, run): return
		points = []
	if leads:
		if not await _lead(run): return
		points = []
		state = "coming"
	if load_:
		if not await _deliver(points, run): return
		points = []
		state = "coming"
	if slip.is_valid():
		if not await _order(points, slip, sheet, run): return
		points = []
	if not await _until_free(run): return
	see(func() -> Variant: return cook.call() if left_to_go() < 5.5 and cook.is_valid() else null)
	walk(points + Paths.way(points[-1] if points else spot, seat_spot.stand) + [seat_spot.at], seat_spot.face)
	if not await _arrived(run): return
	await _take_seat(run)


## somebody still eats on its seat: it stays where it is, at the counter, and watches the cooks
func _until_free(run: int) -> bool:
	if not taken.is_valid() or not taken.call():
		return true
	var was := state
	if not _holding:
		state = "waiting"
	see(cook if cook.is_valid() else null)
	if berth:
		berth.aside(self)
	var side := 1.0
	while taken.call():
		side = -side
		lean = Vector3(0.05, 0, 0.07 * side)                             # from one foot to the other
		tilt = Vector3(0, 0, -0.08 * side)
		if not await rest(_luck.randf_range(0.8, 1.6), run): return false
	lean = Vector3.ZERO
	tilt = Vector3.ZERO
	state = was
	return true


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
	state = "resting" if rests else "waiting"
	seated.emit()
	if not _holding:
		if float(Figure.of(kind, "visor_falls")) != 0.0:
			await _visor_falls(run)
		_pass_time(run)


# ------------------------------------------------------------ with its children

const STROLLS := 1.12                      # with a child at its hand it is in less of a hurry

func _with_kids(points: Array, run: int) -> bool:
	state = "together"
	hurry = STROLLS
	walk(points)
	take_hands()
	if not await _until(func() -> bool: return left_to_go() < 0.9, run): return false
	hurry = 1.5
	bows = 0.0
	state = "coming"
	return true


func here() -> Array:
	return kids.filter(func(k: Variant) -> bool: return is_instance_valid(k))


func take_hands() -> void:
	bows = 0.0
	for k in here():
		bows = maxf(bows, _too_tall_for(k))
		hands[k.hand].go(_for_a_child.bind(k.hand), 0.35)
		if k.hand == 0:
			close.x = 0.62
		else:
			close.y = 0.62


const ITS_PALM := 0.030                    # from the child's wrist to where the hands meet,
const MY_PALM := 0.075                     # and from the grown-up's
const REACH := 0.97                        # an arm is never quite straight
const SPARE_ARM := 0.05                    # and the child's keeps so much: its shoulder goes up and down a lot from one picture to the next

var met: Array[Vector3] = [Vector3.INF, Vector3.INF]         # where its hand meets a child's in this picture, in the world

## where their two hands meet, in the world: as low as this arm reaches, as high as the other. In a bend one of them is a bit ahead or has
## turned already, so it is never further from either shoulder than that arm is long. The child makes its step of this picture after its
## parent, and then puts its hand where this one is
func meet(s: int) -> Vector3:
	var high := 0.70
	var kid: Little = null
	for k in here():
		if k.hand == s:
			kid = k
			high = k.puppet.rest[k.puppet.at.arm_R].y + k.puppet.arm_length() * 0.55 + k.global_position.y - global_position.y     # the road is lower at its side
	var a := arm_root(s)
	var p := Vector3(a.x + Puppet.SIGN[s] * 0.10, clampf(a.y - puppet.arm_length() * 0.90 - 0.07, high - 0.14, high), a.z - 0.02)
	p.z -= 0.085 * sin(TAU * _phase) * clampf(speed, 0.0, 1.0)
	p = global_transform * p
	if kid:
		var mine := global_transform * a + global_basis * _down(s) * MY_PALM
		var there_ := kid.global_transform if kid._free else kid.will_be(_since)
		var its := there_ * (kid.arm_root(1 - s) + kid.up() * ITS_PALM)
		for i in 4:
			p = its + (p - its).limit_length(kid.puppet.arm_length() - SPARE_ARM)
			p = mine + (p - mine).limit_length(puppet.arm_length() * REACH)
	met[s] = p
	return p


## so much it has to go down in the knees for their hands to meet, also where the road is a hand lower and both bounce
func _too_tall_for(k: Little) -> float:
	var mine := puppet.rest[puppet.at.arm_R]
	var its := k.puppet.rest[k.puppet.at.arm_R]
	var far := puppet.arm_length() * REACH + k.puppet.arm_length() - SPARE_ARM + MY_PALM + ITS_PALM
	var aside := k.apart() - absf(mine.x) - absf(its.x)
	var lower := maxf(0.0, _high - k._high) + 0.08 * minf(1.0, absf(_turn_speed) / 1.3)      # (and in a quick bend the arms are stretched)
	return clampf(mine.y - its.y + 0.12 + lower - sqrt(far * far - aside * aside), 0.0, 0.16)


## this way its fingers point, down to the child's
func _down(s: int) -> Vector3:
	return Vector3(Puppet.SIGN[s] * 0.30, -1.0, -0.12).normalized()


func _for_a_child(s: int) -> Transform3D:
	var along := _down(s)
	return grip(s, global_transform.affine_inverse() * meet(s) - along * MY_PALM, along, Vector3(Puppet.SIGN[s] * 0.15, 0, 1))


## to where the way begins, and there it waits until everybody is there
func _calls_kids(way: Array, run: int) -> bool:
	sets_off = false
	var behind_it := way[0] - (way[1] - way[0]).normalized() * 0.55 as Vector3      # the last bit straight on: in between its children, if they stand there already
	walk(_to(behind_it) + [way[0]] if spot.distance_to(way[0]) > 0.9 else _to(way[0]), yaw_to(way[1] - way[0]))
	if not await _arrived(run): return false
	var since := _t
	see(func() -> Variant:
		var late := here().filter(func(k: Traveler) -> bool: return not k.is_beside())
		return late[0].global_transform * late[0].puppet.joint("head") if late else null)
	if not await _until(func() -> bool: return here().all(func(k: Traveler) -> bool: return k.is_beside()) or _t - since > 30.0, run): return false
	see(null)
	take_hands()
	if not await rest(0.45, run): return false
	hurry = STROLLS
	sets_off = true                                                  # (from now on they need room for all of them)
	walk(way.slice(1))
	return true


## it stands beside its parent, ready to go
func is_beside() -> bool:
	return is_instance_valid(big) and state == "leaving" and not is_down() and not walking() and spot.distance_to(big.spot) < 0.75


## a hand on the hood of the one beside it
func _pats(run: int) -> bool:
	var near := here().filter(func(k: Traveler) -> bool: return k.sitting >= 1.0 and k.spot.distance_to(spot) < 0.8)
	if near.is_empty():
		return true
	var kid: Traveler = near[_luck.randi() % near.size()]
	var s := 0 if (global_transform.affine_inverse() * kid.global_position).x > 0.0 else 1
	see(func() -> Variant: return kid.global_transform * kid.puppet.joint("head") if is_instance_valid(kid) else null)
	pat = 0.07                                          # (without leaning over: hats are wide)
	hands[s].go(_on_hood.bind(kid, s), 0.65, Vector3(0, 0.10, -0.06))
	if not await rest(0.72, run): return false
	for i in 3:
		pat = 0.0
		if not await rest(0.16, run): return false
		if is_instance_valid(kid):
			kid.patted()
		pat = 0.05
		if not await rest(0.20, run): return false
	pat = 0.0
	lean = Vector3.ZERO
	hands_free(0.7)
	return await rest(0.7, run)


func _on_hood(kid: Traveler, s: int) -> Transform3D:
	if not is_instance_valid(kid):
		return on_knee(s)
	var k: float = Puppet.SIGN[s]
	var top := global_transform.affine_inverse() * (kid.global_transform * (kid.puppet.joint("head") + kid.puppet.neck * Vector3(0, float(Figure.of(kid.kind, "top")) + 0.02, 0.0)))
	return grip(s, top + Vector3(-k * 0.085, 0.030 + pat, 0.02), Vector3(k, -0.12, -0.10), Vector3(k * 0.1, -1, 0))


func patted() -> void:
	pass


# ------------------------------------------------------------ something big, tied up with rope

## It has this on its back when it comes. `node`: its zero is the ground under its middle. `place()`: where it is to stand, in the world
func carry(node: Node3D, place: Callable) -> void:
	load_ = {node = node, place = place}
	node.visible = true
	_load_box = _box_of(node, Basis())
	_load_turn = Basis(Vector3.UP, PI * 0.5) if _load_box.size.x < _load_box.size.z else Basis()      # its flat side against the back
	_load_turn = Basis(Vector3.RIGHT, -_slope(node, _load_turn)) * _load_turn
	_load_box = _box_of(node, _load_turn)
	_load_way.jump(_on_back)
	for s in 2:
		hands[s].jump(_on_strap.bind(s))
	close = Vector2(0.9, 0.9)
	for i in 4:
		var r := MeshInstance3D.new()
		r.mesh = _rope()
		r.top_level = true
		add_child(r)
		_ropes.append(r)


## all its corners when it is turned so
static func _corners(node: Node3D, turned: Basis) -> PackedVector3Array:
	var out := PackedVector3Array()
	for m: MeshInstance3D in ([node] if node is MeshInstance3D else []) + node.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D()
		var n: Node3D = m
		while n != node:
			t = n.transform * t
			n = n.get_parent()
		for s in m.mesh.get_surface_count():
			out.append_array(Transform3D(turned) * t * (m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	return out


static func _box_of(node: Node3D, turned: Basis) -> AABB:
	var all := _corners(node, turned)
	var out := AABB(all[0], Vector3.ZERO) if all else AABB()
	for p in all:
		out = out.expand(p)
	return out


## A sack is narrower at the top. Tipped by so much, radians, its side lies along the back
static func _slope(node: Node3D, turned: Basis) -> float:
	var box := _box_of(node, turned)
	var near := [INF, INF]                                                   # its side at the back: below, above
	for p in _corners(node, turned):
		var up := (p.y - box.position.y) / box.size.y
		if absf(p.x - box.get_center().x) < 0.17 and (up < 0.40 or up > 0.60 and up < 0.90):
			near[int(up > 0.5)] = minf(near[int(up > 0.5)], p.z)
	return clampf(atan2(near[1] - near[0], box.size.y * 0.55), 0.0, 0.32) if near[1] < INF and near[0] < INF else 0.0


static var _rope_mesh: Mesh

static func _rope() -> Mesh:
	if _rope_mesh == null:
		var c := CylinderMesh.new()
		c.top_radius = 0.011
		c.bottom_radius = 0.011
		c.height = 1.0
		c.radial_segments = 5
		c.rings = 0
		c.cap_top = false
		c.cap_bottom = false
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.36, 0.27, 0.16)
		m.roughness = 1.0
		m.metallic_specular = 0.0
		c.material = m
		_rope_mesh = c
	return _rope_mesh


## as it hangs on the back: across, up, away from it
func _load_size() -> Vector3:
	return _load_box.size


func _on_back() -> Transform3D:
	var c := puppet.joint("chest")
	var turn: Basis = puppet.turn[puppet.at.chest]
	var size := _load_size()
	var mid := _load_box.get_center()
	var low := maxf(-0.06 - size.y * 0.5, 0.34 - c.y)                        # not on the ground, whatever its height
	var hang_ := Vector3(-mid.x, low - (mid.y - size.y * 0.5), float(Figure.of(kind, "behind")) + 0.01 + size.z * 0.5 - mid.z)
	return Transform3D(turn, c) * Transform3D(_load_turn, hang_)


func _on_strap(s: int) -> Transform3D:
	var k: float = Puppet.SIGN[s]
	var turn: Basis = puppet.turn[puppet.at.chest]
	return grip(s, puppet.joint("chest") + turn * Vector3(k * 0.135, -0.055, -0.195), turn * Vector3(-k * 0.25, 0.95, 0.10), turn * Vector3(-k * 0.55, 0.0, 0.85))


## one rope over each shoulder: from the hand up, and down to what hangs there
func _pull_ropes() -> void:
	var turn: Basis = puppet.turn[puppet.at.chest]
	var c := puppet.joint("chest")
	var size := _load_size()
	var node := global_transform.affine_inverse() * (load_.node as Node3D).global_transform
	for s in 2:
		var k: float = Puppet.SIGN[s]
		var over := c + turn * Vector3(k * 0.125, 0.115, 0.03)
		var fist: Vector3 = hands[s].now.origin + turn * Vector3(-k * 0.03, 0.06, 0.02)
		var knot := node * (_load_turn.inverse() * (_load_box.get_center() + Vector3(k * minf(size.x * 0.3, 0.16), size.y * 0.30, -size.z * 0.5)))
		_span(_ropes[s * 2], fist, over)
		_span(_ropes[s * 2 + 1], over, knot)


func _span(r: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var y := b - a
	var x := y.cross(Vector3(0.31, 0.22, 0.93)).normalized()
	r.global_transform = global_transform * Transform3D(Basis(x, y, x.cross(y).normalized()), (a + b) * 0.5)


## with all that on its back down the road, sets it down, and then it is a guest like everybody else
func _deliver(points: Array, run: int) -> bool:
	state = "bringing"
	var quick := pace
	pace *= 0.86
	lean = Vector3(0.40, 0, 0)
	var there := func() -> Vector3: return (load_.place.call() as Transform3D).origin
	see(func() -> Variant: return there.call() if left_to_go() < 6.0 else null)
	var from: Vector3 = points[-1] if points else spot
	var p: Vector3 = there.call()
	var stand := Paths.beside(p, _load_size().z * 0.5 + 0.46, from)
	if load_.node.has_meta("straight"):                                       # nothing so wide turns round while it slides off
		var to_be: Transform3D = load_.place.call()
		stand = p - to_be.basis.z.normalized() * (_load_size().z * 0.5 + 0.46)
	walk(points + Paths.way(from, stand), yaw_to(stand - p))                  # its back to the place
	if not await _arrived(run):
		pace = quick
		return false
	pace = quick
	see(null)
	tilt = Vector3(-0.1, 0.5, 0)                                             # over its shoulder: is there room?
	if not await rest(0.45, run): return false
	tilt = Vector3(-0.2, 0, 0)
	shift = Vector3(0, -0.16, 0.05)                                          # down in the knees,
	lean = Vector3(0.22, 0, 0)
	if not await rest(0.40, run): return false
	_load_way.go(_to_ground, 0.55, Vector3(0, 0.03, 0.05))                       # and off its back
	if not await rest(0.56, run): return false
	(load_.node as Node3D).global_transform = load_.place.call()
	load_ = {}
	for r in _ropes:
		r.queue_free()
	_ropes.clear()
	unloads.emit()
	close = Vector2(0.2, 0.2)
	shift = Vector3.ZERO
	lean = Vector3(-0.22, 0, 0)                                              # oh, that back
	tilt = Vector3(0.25, 0, 0)
	shrug = Vector2(0.04, 0.04)
	for s in 2:
		hands[s].go(_on_hip.bind(s), 0.5)
	_hear("leather", puppet.joint("hips"), 0.8)
	if not await rest(0.95, run): return false
	shrug = Vector2.ZERO
	lean = Vector3.ZERO
	tilt = Vector3.ZERO
	hands_free(0.5)
	return true


## A horse on a rope behind it, and a cart behind that: it walks before them to where the cart is to stand, waits for it, and gives the horse a pat
func _lead(run: int) -> bool:
	state = "bringing"
	var quick := pace
	pace *= 0.80
	walk(leads.way.call(spot))                                       # (the horse goes where it went)
	if not await _arrived(run):
		pace = quick
		return false
	pace = quick
	see(leads.horse)
	if not await _until(leads.there, run): return false
	if not await rest(0.35, run): return false
	(leads.leave as Callable).call()
	hands_free(0.5)
	tilt = Vector3(-0.15, 0, 0)
	if not await rest(0.55, run): return false
	tilt = Vector3.ZERO
	leads = {}
	unloads.emit()
	return await rest(0.30, run)


func _to_ground() -> Transform3D:
	return global_transform.affine_inverse() * (load_.place.call() as Transform3D)


## both hands in the small of its back
func _on_hip(s: int) -> Transform3D:
	var k: float = Puppet.SIGN[s]
	var h := puppet.joint("hips")
	return grip(s, h + Vector3(k * 0.20, 0.10, 0.04), Vector3(-k * 0.55, -0.25, 0.75), Vector3(-k * 0.8, 0, -0.5))


# ------------------------------------------------------------ its wish on a slip of paper, and coins

func _order(points: Array, slip: Callable, sheet: Callable, run: int) -> bool:
	_slip = slip
	var there: Vector3 = (slip.call() as Transform3D).origin      # a guess: the host is still thinking about it
	see(func() -> Variant: return cook.call() if left_to_go() < 5.5 and cook.is_valid() else null)
	walk_up(there, points, func() -> float: return (slip.call() as Transform3D).origin.x)
	if not await _until(func() -> bool: return left_to_go() < 4.2, run): return false
	var now: Vector3 = (slip.call() as Transform3D).origin
	if now.distance_to(there) > 0.1 and berth == null:
		walk_up(now)
	hands[0].go(_in_bag, 0.45)
	if not await rest(0.50, run): return false
	_sheet = sheet.call()
	_sheet.visible = true
	_sheet_way.jump(_sheet_in_bag)
	_sheet_way.go(_reading, 0.55)
	hands[0].jump(_at_sheet)
	close = Vector2(0.65, close.y)
	_hear("rustle", _sheet_way.now.origin, 0.8)
	see(func() -> Variant: return _sheet.global_position if is_instance_valid(_sheet) else null)      # reads it once more
	if not await _arrived(run): return false
	now = (slip.call() as Transform3D).origin
	if not _is_before(now):                                          # somebody else has laid his there meanwhile
		walk_up(now)
		if not await _arrived(run): return false
	state = "ordering"
	if not await _up_to(_slip.call().origin, run): return false
	if not await Moods.knocks(self, run): return false
	lean = Vector3(0.20, 0, 0)
	reaching = true
	_sheet_way.go(_sheet_down, 0.50, Vector3(0, 0.04, 0))
	if not await rest(0.55, run): return false
	_sheet = null
	laid = true
	lays.emit()
	see(cook if cook.is_valid() else null)
	close = Vector2(0.10, close.y)
	hands[0].go(_on_sheet.bind(0.030), 0.12)                             # and a pat on it
	if not await rest(0.16, run): return false
	hands[0].go(_on_sheet.bind(-0.004), 0.10)
	if not await rest(0.28, run): return false
	reaching = false
	lean = Vector3.ZERO
	if offers and not await _offer(run): return false
	if not await _down_from(run): return false
	tilt = Vector3(-0.28, 0, 0)
	hands_free(0.5)
	if not await rest(0.30, run): return false
	tilt = Vector3.ZERO
	state = "coming"
	return true


## the slip as it will lie, seen from where it stands before the counter
func _flat_sheet() -> Transform3D:
	var at := _slip.call() as Transform3D
	var is_there := absf(spot.z - BEFORE) < 0.06 and absf(spot.x - at.origin.x) < (Berth.REACH if berth else 0.1)
	return Transform3D(Basis(), spot if is_there else before(at.origin)).affine_inverse() * at


func _sheet_down() -> Transform3D:
	return global_transform.affine_inverse() * (_slip.call() as Transform3D)


## upright before its chest, the writing to itself
func _reading() -> Transform3D:
	var c := puppet.joint("chest")
	return Transform3D(Basis(Vector3.RIGHT, 0.95) * _flat_sheet().basis, Vector3(c.x + 0.05 * puppet.small, c.y - 0.06 * puppet.small, c.z - 0.34 * puppet.small - belly))


func _sheet_in_bag() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, 0.95) * _flat_sheet().basis, _in_bag().origin + Vector3(0, -0.05, -0.08))


## the hand at the edge that is nearest to it, thumb on top. It goes along with the paper
func _at_sheet() -> Transform3D:
	var flat := _flat_sheet().basis
	return _sheet_way.now * Transform3D(flat.inverse(), Vector3.ZERO) * grip(0, Vector3(0.030 * puppet.small, 0.022 * puppet.small, 0.050 + 0.100 * puppet.small), Vector3(-0.22, -0.16, -1.0), Vector3(-0.35, -1, 0.1))


func _on_sheet(high: float) -> Transform3D:
	return global_transform.affine_inverse() * Transform3D(Basis(Vector3.UP, yaw), (_slip.call() as Transform3D).origin) * grip(0, Vector3(0.030, 0.030, 0.100) * puppet.small + Vector3(0, high, 0), Vector3(-0.22, -0.16, -1.0), Vector3(-0.35, -1, 0.1))


# ------------------------------------------------------------ what it has carried here from very far away, see fame/bundles.gd

const BESIDE_GIFT := 0.22                   # so far to its side both hands still lay it down well

## Out of its bag with both hands, down beside its slip, and the knot open: then it lies there for the cooks
func _offer(run: int) -> bool:
	var at: Transform3D = offers.at
	tilt = Vector3(-0.16, -0.28, 0)                                       # down at its bag
	see(null)
	hands[0].go(_in_bag, 0.42)
	if absf(spot.x - at.origin.x) > BESIDE_GIFT:                          # as near as the others at the counter let it
		walk_up(at.origin, [], Callable(), BESIDE_GIFT)
	if not await rest(0.48, run): return false
	_gift = offers.node
	_gift.visible = true
	_gift_big = 0.45                                                      # it was pressed flat in there
	create_tween().tween_property(self, "_gift_big", 1.0, 0.40)
	_gift_way.jump(_gift_in_bag)
	_gift.global_transform = global_transform * _gift_in_bag()            # or it would stand on the counter for one picture
	_gift_way.go(_gift_at_chest, 0.62)
	hands[0].jump(_on_gift.bind(0))
	hands[1].go(_on_gift.bind(1), 0.50)
	close = Vector2(0.35, 0.35)
	tilt = Vector3.ZERO
	_hear("rustle", _gift_way.now.origin, 1.0)
	see(func() -> Variant: return _gift.global_position if is_instance_valid(_gift) else at.origin)
	if not await _until(func() -> bool: return not _gift_way.busy() and left_to_go() < 0.02, run): return false
	if not await rest(0.20, run): return false
	lean = Vector3(FORWARD, 0, 0)
	reaching = true
	_gift_way.go(_gift_down, 0.62, Vector3(0, 0.07, 0))
	if not await rest(0.66, run): return false
	if is_instance_valid(_gift):
		_gift.global_transform = at
	_gift = null
	_hear("soft", global_transform.affine_inverse() * at.origin, 1.0)
	for s in 2:
		hands[s].go(_at_knot.bind(s), 0.24, Vector3(0, 0.03, 0))
	if not await rest(0.28, run): return false
	close = Vector2(0.9, 0.9)
	if not await rest(0.16, run): return false
	_hear("rustle", global_transform.affine_inverse() * at.origin, 0.9)
	unties.emit()
	for s in 2:
		hands[s].go(_at_corner.bind(s), 0.40, Vector3(0, 0.02, 0))
	if not await rest(0.44, run): return false
	close = Vector2(0.15, 0.15)
	see(cook if cook.is_valid() else null)
	if not await rest(0.30, run): return false
	reaching = false
	lean = Vector3.ZERO
	return true


## the empty cloth goes back into its bag
func _takes_cloth(run: int) -> bool:
	var at: Transform3D = offers.at
	if absf(spot.x - at.origin.x) > BESIDE_GIFT:
		walk_up(at.origin, [], Callable(), BESIDE_GIFT)
		if not await _arrived(run): return false
	see(func() -> Variant: return at.origin)
	lean = Vector3(FORWARD, 0, 0)
	reaching = true
	for s in 2:
		hands[s].go(_at_corner.bind(s), 0.40, Vector3(0, 0.05, 0))
	if not await rest(0.44, run): return false
	close = Vector2(0.8, 0.8)
	if not await rest(0.10, run): return false
	_hear("rustle", global_transform.affine_inverse() * at.origin, 0.8)
	(offers.folds as Callable).call()
	_gift = offers.node
	_gift_big = 1.0
	create_tween().tween_property(self, "_gift_big", 0.45, 0.42)
	_gift_way.jump(_gift_down)
	_gift_way.go(_gift_in_bag, 0.60, Vector3(0, 0.05, 0))
	hands[0].go(_in_bag, 0.60, Vector3(0, 0.05, 0))
	hands[1].go(hang.bind(1), 0.60)
	reaching = false
	lean = Vector3.ZERO
	if not await rest(0.64, run): return false
	_gift = null
	(offers.gone as Callable).call()
	offers = {}
	return true


func _gift_in_bag() -> Transform3D:
	return Transform3D(Basis(), _in_bag().origin + Vector3(-0.02, -0.10, -0.09))


func _gift_at_chest() -> Transform3D:
	var c := puppet.joint("chest")
	return Transform3D(Basis(), Vector3(c.x, c.y - 0.20 * puppet.small, c.z - 0.30 * puppet.small - belly))


func _gift_down() -> Transform3D:
	return global_transform.affine_inverse() * (offers.at as Transform3D) if offers else _gift_way.now


## from both sides, a little below its middle
func _on_gift(s: int) -> Transform3D:
	var k: float = Puppet.SIGN[s]
	var o := puppet.small
	return _gift_way.now * grip(s, Vector3(k * (float(offers.get("wide", 0.1)) * _gift_big + 0.022 * o), 0.040 * _gift_big, 0.060 * o), Vector3(-k * 0.35, -0.10, -1.0), Vector3(-k, 0.30, 0.0))


func _at_knot(s: int) -> Transform3D:
	var k: float = Puppet.SIGN[s]
	var o := puppet.small
	return _gift_down() * grip(s, Vector3(k * 0.045, 0.150, 0.080 * o), Vector3(-k * 0.40, -0.45, -1.0), Vector3(-k * 0.5, -1, 0.0))


## the two corners that are nearest to it
func _at_corner(s: int) -> Transform3D:
	var k: float = Puppet.SIGN[s]
	var o := puppet.small
	return _gift_down() * grip(s, Vector3(k * 0.135, 0.045 * o, 0.115 + 0.070 * o), Vector3(-k * 0.20, -0.35, -1.0), Vector3(-k * 0.25, -1, 0.1))


## in the bag at its belt, under the cloak
func _in_bag(_s := 0) -> Transform3D:
	var h := puppet.joint("hips")
	return grip(0, h + Vector3(0.165, 0.10, -0.03) * puppet.small, Vector3(-0.15, -1.0, -0.25), Vector3(-1, 0, 0.1))


## up behind its shoulder, where its door is
func _at_door() -> Transform3D:
	var c := puppet.joint("chest")
	return grip(1, c + puppet.turn[puppet.at.chest] * Vector3(-0.205, 0.40, 0.06 + pat), Vector3(0.25, 1.0, 0.25), Vector3(0.3, 0, -1))


## flat on top of the nest on its hood
func _on_nest() -> Transform3D:
	var turn: Basis = puppet.turn[puppet.at.head]
	return grip(0, puppet.joint("head") + turn * Vector3(0.13, 0.375 + pat, -0.06), turn * Vector3(-1.0, 0.10, 0.1), turn * Vector3(-0.15, -1, 0))


## The counter is no trouble for a grown-up. Whoever can't see over it (little.gd) first has to get up there, and down again
func _up_to(_place: Vector3, _run_: int) -> bool:
	return true


func _down_from(_run_: int) -> bool:
	return true


## coins beside what it ate from. `at` gives the place. Whoever ate on the log comes to the counter for it
func pay(at: Callable) -> void:
	var run := new_run()
	state = "paying"
	if not _is_before(at.call()):
		if is_down() and not await _gets_up_for_counter(run): return
		walk_up(at.call())
		if not await _arrived(run): return
	see(at)
	hands[0].go(_in_bag, 0.42)
	if not await rest(0.46, run): return
	_hear("leather", puppet.joint("hips"), 0.5)
	close = Vector2(1.0, 0.35)
	if not await rest(0.14, run): return
	if not await _up_to(at.call(), run): return
	lean = Vector3(0.18, 0, 0)
	reaching = true
	hands[0].go(_over.bind(at), 0.45, Vector3(0, 0.14, 0))
	if not await rest(0.48, run): return
	close = Vector2(0.0, 0.35)
	if not await rest(0.07, run): return
	pays.emit()
	if not await rest(0.25, run): return
	reaching = false
	lean = Vector3.ZERO
	if offers.get("open", false) and (offers.bare as Callable).call():
		if not await _takes_cloth(run): return
	see(cook if cook.is_valid() else null)
	if not await _down_from(run): return
	hands_free(0.6)
	state = "paid"


## above the place for its coins, and so high that the hand doesn't go through its slip, which stands behind it
func _over(at: Callable) -> Transform3D:
	return global_transform.affine_inverse() * Transform3D(Basis(Vector3.UP, yaw), at.call()) * grip(0, Vector3(0.020 * puppet.small, 0.165, 0.070 * puppet.small), Vector3(-0.15, -0.15, -1.0), Vector3(-0.2, -1, 0.1))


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
	if sitting > 0.0:
		rise()
	else:
		unkneel()
	return await _until(func() -> bool: return not is_down(), run)


## what somebody does who waits for food by a fire
func _pass_time(run: int) -> void:
	while await rest(_luck.randf_range(1.2, 2.6), run):
		breath = 1.0
		if waited > float(Figure.of(kind, "sleepy")) * LATE and not stays:
			await _doze(run)
			return
		if kids and _luck.randf() < 0.35:
			if not await _pats(run): return
			continue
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


## the fire is low, and here lies a stick. `made`: what it looks like, long along its y
func stoke(made: Node3D) -> void:
	var run := new_run()
	breath = 1.0
	shrug = Vector2.ZERO
	see(fire)
	lean = Vector3(0.10, 0, 0)
	if not await rest(0.9, run):
		made.queue_free()
		return
	see(func() -> Variant: return global_transform * _on_ground().origin)      # over there
	lean = Vector3(0.16, -0.10, -0.42)
	hands[1].go(on_knee.bind(1), 0.5)
	hands[0].go(_on_ground, 0.55, Vector3(0.10, 0, 0))
	close = Vector2(0.05, 0.35)
	if not await rest(0.62, run):
		made.queue_free()
		return
	close = Vector2(0.85, 0.35)
	_stick = made
	add_child(_stick)
	_stick.top_level = true
	_hear("rustle", hands[0].now.origin, 0.7)
	if not await rest(0.12, run): return
	see(fire)
	lean = Vector3(0.10, 0.18, 0)
	hands[0].go(_swing_back, 0.55, Vector3(0.06, 0, 0))
	if not await rest(0.70, run): return
	lean = Vector3(0.26, -0.12, 0)
	hands[0].go(_swing_out, 0.24)
	if not await rest(0.20, run): return
	close = Vector2(0.0, 0.35)
	var from := _stick.global_position
	_stick.queue_free()
	_stick = null
	_hear("rustle", hands[0].now.origin, 0.8)
	feeds.emit(from)
	if not await rest(0.45, run): return
	lean = Vector3(-0.06, 0, 0)                                          # and there it flares up
	hands_free(0.8)
	if not await rest(1.0, run): return
	lean = Vector3.ZERO
	_pass_time(run)


func _on_ground() -> Transform3D:
	var h := puppet.joint("hips")
	return grip(0, Vector3(h.x + 0.37, 0.33, h.z - 0.14), Vector3(0.15, -1, -0.25), Vector3(-0.2, -0.3, 1))


func _swing_back() -> Transform3D:
	var h := puppet.joint("hips")
	return grip(0, h + Vector3(0.36, 0.10, 0.02), Vector3(0.1, -0.7, -0.7), Vector3(-1, 0, 0))


func _swing_out() -> Transform3D:
	var c := puppet.joint("chest")
	return grip(0, Vector3(c.x + 0.16, c.y - 0.06, c.z - 0.50), Vector3(0, 0.35, -1), Vector3(-1, 0, 0))


## across the palm, most of it on the thumb's side
func _in_fist() -> Transform3D:
	return hands[0].now * Transform3D(puppet.wrist(0, Vector3(0, 0, -1), Vector3(-1, 0, 0)).inverse(), Vector3.ZERO) * Transform3D(Basis(), Vector3(-0.034, 0.10, -0.075))


## sound asleep by the fire, until there is something to eat
func _doze(run: int) -> void:
	see(null)
	lean = Vector3(0.05, 0, 0.04)
	tilt = Vector3(-0.30, 0, 0.10)
	hands_free(1.0)
	if not await rest(1.6, run): return
	tilt = Vector3(0.05, 0, 0)                                           # no, no, it is awake
	lean = Vector3.ZERO
	if not await rest(1.0, run): return
	tilt = Vector3(-0.46, 0.05, 0.16)
	lean = Vector3(0.10, 0, 0.07)
	shrug = Vector2(-0.02, -0.02)
	if not await rest(1.1, run): return
	asleep = true
	face.say("asleep")
	breath = 0.0
	var deep := 0
	while run == _run:
		_hear("snore", puppet.joint("head"), 0.8)
		tilt.x = -0.38                                                       # in,
		shrug = Vector2(0.020, 0.020)
		if not await rest(2.0, run): return
		tilt.x = -0.48                                                       # and out
		shrug = Vector2(-0.018, -0.018)
		if not await rest(2.6, run): return
		deep += 1
		if deep % 4 == 0:                                                    # tips over a little, and comes back
			lean.z = 0.22
			tilt.z = 0.30
			if not await rest(1.4, run): return
			lean.z = -0.05
			tilt.z = -0.10
			if not await rest(0.8, run): return
			lean.z = 0.07
			tilt.z = 0.16


## food! At once wide awake
func _startle(run: int) -> bool:
	_dark()
	_hear("rustle", puppet.joint("chest"), 1.2)
	breath = 1.0
	lean = Vector3(-0.12, 0, 0)
	tilt = Vector3(0.20, 0, 0)
	shrug = Vector2(0.08, 0.08)
	if not await rest(0.32, run): return false
	lean = Vector3.ZERO
	tilt = Vector3.ZERO
	shrug = Vector2.ZERO
	return await rest(0.20, run)


func _to_fire(s: int) -> Transform3D:
	var k: float = Puppet.SIGN[s]
	var c := puppet.joint("chest")
	var flutter := 0.012 * sin(_t * 1.7 + s * 1.3)
	return grip(s, c + Vector3(k * 0.15, -0.12 + flutter, -0.42) * puppet.small, Vector3(-k * 0.12, 0.42, -1), Vector3(-k * 0.1, -0.5, -1))


## a bowl stands on the counter, at `place`: gets up and goes there
func fetch(it: Item, place: Vector3) -> void:
	var run := new_run()
	state = "fetching"
	breath = 1.0
	lean = Vector3.ZERO
	tilt = Vector3.ZERO
	see(func() -> Variant: return it.global_position if is_instance_valid(it) else null)
	given = false
	if _slept and not await _startle(run): return
	if is_down() and not await _gets_up_for_counter(run): return
	walk_up(place)
	if not await _arrived(run): return
	state = "at_counter"
	if is_instance_valid(it) and not await _up_to(it.global_position, run): return
	if not is_instance_valid(it): return                     # somebody has cleared it away: see Guests._keep_bowls
	lean = Vector3(0.20, 0, 0)
	_reach_for(it, 0.75)
	if not await rest(0.95, run) or not is_instance_valid(it): return
	_have()


## where it wants something that a cook holds out to it, before its chest
func wants_at() -> Vector3:
	var c := puppet.joint("chest")
	return global_transform * (c + Vector3(0.0, -0.12 * puppet.small, -minf(0.42, puppet.arm_length() * 0.80)))


## can it take something there without getting up?
func reaches(p: Vector3) -> bool:
	var q := global_transform.affine_inverse() * p - puppet.joint("chest")
	return q.z < 0.0 and q.length() < puppet.arm_length() * 0.92 + FORWARD * 0.40 * puppet.small


## bends as far forward as its arms are short of it
func _lean_to(it: Item) -> void:
	if is_instance_valid(it):
		var q := global_transform.affine_inverse() * it.global_position - puppet.joint("chest")
		lean = Vector3(clampf((q.length() - puppet.arm_length() * 0.80) / 0.40 + lean.x, 0.10, FORWARD), 0, 0)


## a cook holds something out to it: both hands close round it first, only then does the cook's hand let go
func accept(it: Item) -> void:
	var run := new_run()
	state = "taking"
	given = true
	_dark()
	breath = 1.0
	shrug = Vector2.ZERO
	tilt = Vector3.ZERO
	_lean_to(it)
	_reach_for(it, 0.42)
	if not await rest(0.25, run): return
	_lean_to(it)
	if not await rest(0.32, run): return
	close = Vector2(0.42, 0.42)
	if not await rest(0.16, run): return
	if is_instance_valid(it):
		_have()


## puts its hands out when a cook comes near with a bowl
func invite(on: bool) -> void:
	if on:
		var run := new_run()
		see(cook if cook.is_valid() else null)
		if _slept and not await _startle(run): return
		tilt = Vector3.ZERO
		breath = 1.0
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
	return grip(s, c + Vector3(k * 0.12, -0.13, -0.40) * puppet.small, Vector3(-k * 0.1, 0.1, -1), Vector3(-k * 0.35, 1, 0.1))


## the first taste: smells it, lifts it into the dark, and for a moment nothing happens at all. `away`: on its seat, it is crowded here
func taste(what: String, way := "", eats_ := "all", minds_ := false, away := false) -> void:
	var run := new_run()
	state = "tasting"
	_said = false
	minds = minds_
	why = what
	eats = eats_
	lean = Vector3.ZERO
	if way and way != how and bowl:
		_about(bowl, way)
		for s in 2:
			hands[s].go(_on_it.bind(s), 0.6)
	_keep_close(0.75, Vector3(0, 0.05, 0))
	if away and not is_down():
		if not await rest(0.45, run) or not await _down_from(run) or not await _until_free(run): return
		see(null)
		walk(Paths.way(spot, seat_spot.stand) + [seat_spot.at], seat_spot.face)
		if not await _arrived(run): return
		await _take_seat(run)
		if run != _run: return
		state = "tasting"
		see(cook if cook.is_valid() else null)
	if not await rest(0.85, run): return
	_heap = Ware.no_pieces(bowl)
	reaching = false
	lean = Vector3(0.14, 0, 0)                                       # smells it
	see(null)
	tilt = Vector3(-0.38, 0, 0.0)
	if not await rest(0.75, run): return
	lean = Vector3.ZERO
	if not await Moods.peers(self, run): return
	if is_instance_valid(_spoon) and not await _stir(run): return
	if not await _eat(-1, run): return
	see(null)
	if not await rest(0.55, run): return                             # nothing moves
	await _react(what, run)


## one sip, bite or handful: -1 is the first one, to taste
func _eat(i: int, run: int) -> bool:
	var part: float = ware.first if i < 0 else ware.sips[i]
	match how:
		"bite":
			return await _bite(run, part, i == ware.sips.size() - 1)
		"scoop":
			var left := 0.0
			for k in range(maxi(i, 0), ware.sips.size()):
				left += ware.sips[k]
			return await _scoop(run, part, part / (left + (part if i < 0 else 0.0)), i)
	return await _drink(run, ware.tip if i < 0 else ware.tips[i], part)


func _bite(run: int, part: float, last: bool) -> bool:
	tilt = Vector3(0.05, 0, 0)
	_bare = true
	_bowl_way.go(_food_in, 0.45)
	if not await rest(0.45, run): return false
	tilt = Vector3(-0.10, 0, 0)
	if not await rest(0.12, run): return false
	_hear(ware.sound, puppet.joint("head"), ware.loud)
	Ware.bite_off(bowl, 1.0 if last else minf(Ware.eaten(bowl) + part, 0.92))
	sip.emit(part)
	if last:                                                         # all of it, and the hand comes out empty
		bowl.skin.visible = false
		if not await rest(0.12, run): return false
		_let_go()
		hands_free(0.7, 0.1)
	else:
		_bowl_way.go(_carry, 0.42)                                       # and pulls it off
	tilt = Vector3(0.16, 0, 0.05)
	_bare = false
	if not await rest(0.30, run): return false
	return await _chew(5 if last else 3, run)


## `share`: how much of what is still there
func _scoop(run: int, part: float, share: float, i: int) -> bool:
	hands[0].go(_to_plate.bind(i * 2.1), 0.36, Vector3(0, 0.03, 0))
	close = Vector2(0.18, close.y)
	tilt = Vector3(-0.22, 0, 0)
	if not await rest(0.36, run): return false
	close = Vector2(0.55, close.y)
	_pick(share)
	if _lump or Ware.big_ones(bowl):                                 # what lies beside a steak is eaten together with it
		Ware.less(bowl, Ware.eaten(bowl) + (1.0 - Ware.eaten(bowl)) * share)
	_hear(ware.sound, _pinch(), ware.loud)
	if not await rest(0.12, run): return false
	hands[0].go(_fingers_in, 0.42, Vector3(0.02, 0, -0.05))
	tilt = Vector3(-0.04, 0, 0)
	_bare = true
	if not await rest(0.42, run): return false
	_bits_gone(true)
	sip.emit(part)
	if not await rest(0.10, run): return false
	hands[0].go(_on_it.bind(0), 0.45)
	_bare = false
	return await _chew(3, run)


func _chew(times: int, run: int) -> bool:
	for i in times:
		tilt = Vector3(-0.055, 0, 0.03 if i % 2 else -0.03)
		if i % 2 == 0:
			_hear("chew", puppet.joint("head"), 0.7)
		if not await rest(0.15, run): return false
		tilt = Vector3(0.030, 0, 0)
		if not await rest(0.15, run): return false
	tilt = Vector3.ZERO
	_hear("gulp", puppet.joint("head"), 0.8)
	return true


func _drink(run: int, tip: float, part: float) -> bool:
	tilt = Vector3(0.06, 0, 0)
	_bare = true
	_bowl_way.go(_at_lips, 0.55)
	if not await rest(0.5, run): return false
	_tip_to = tip
	tilt = Vector3(0.20 + tip * 0.25, 0, 0)
	_hear(ware.sound, puppet.joint("head"), ware.loud)
	if not await rest(0.35, run): return false
	sip.emit(part)
	if not await rest(0.55 + tip * 0.5, run): return false
	_hear("gulp", puppet.joint("head"), 1.1)
	_tip_to = 0.0
	tilt = Vector3.ZERO
	_bowl_way.go(_carry, 0.55)
	_bare = false
	return await rest(0.55, run)


func _react(what: String, run: int) -> void:
	_said = true
	_show(what)
	thinks.emit(what)
	if not await Moods.react(self, what, run): return
	if minds and not await Moods.minds(self, run): return
	if eats == "spits" and not await Moods.spit(self, run): return
	see(cook if cook.is_valid() else null)
	if not await _down_from(run): return
	_keep_close(0.6)
	if not await rest(0.6, run): return
	state = "tasted"
	finished.emit(what)


## a child's head is almost as big as a grown-up's, its hands are not
func _hood() -> float:
	return 1.0 if puppet.small == 1.0 else (puppet.small + 0.9) * 0.5


## how high the top of its hood is, in the world: a child's is lower, and so is everybody's who sits
func top() -> float:
	return global_position.y + puppet.joint("head").y + 0.40 * _hood()


## its hand at the hood where a jaw would be
func _at_jaw(s := 0) -> Transform3D:
	var h := puppet.joint("head")
	return Transform3D(puppet.wrist(s, Vector3(-0.40, 0.90, -0.10), Vector3(-1.0, 0, 0.25)), h + puppet.neck * Vector3(0.200, -0.135, -0.105) * _hood())


func _fan(s := 0) -> Transform3D:
	var h := puppet.joint("head")
	var w := sin(_t * 21.0)
	return Transform3D(Basis(Vector3.UP, 0.40 * w) * puppet.wrist(s, Vector3(-0.55, 0.9, -0.1), Vector3(-0.75, 0, 0.65)),
			h + puppet.neck * Vector3(0.30 + 0.025 * w, -0.13, -0.20 - 0.03 * w) * _hood())      # from the side, the face stays free


var _said := true                # what it tasted last

## The next thing comes before it has shown what it thinks: for a friend whose game is a little behind. Then at least the face, now
func say_it() -> void:
	if not _said:
		_said = true
		_show(why)
		thinks.emit(why)


## back to its seat with the bowl, to eat the rest in peace
func settle_down() -> void:
	say_it()
	var run := new_run()
	state = "settling"
	if not await _until_free(run): return
	see(null)
	walk(Paths.way(spot, seat_spot.stand) + [seat_spot.at], seat_spot.face)
	if not await _arrived(run): return
	_dark()
	await _take_seat(run)
	if run == _run:
		await eat_up()


func eat_up() -> void:
	say_it()
	var run := new_run()
	state = "eating"
	see(fire)
	var glass := is_instance_valid(_saucer)
	if how == "bite":
		for s in 2:
			hands[s].go(_on_it.bind(s), 0.7)
	if glass:                                                        # it rests on one knee, a hand on the other
		_keep_close(0.8, Vector3(0, 0.03, 0), true)
		hands[1].go(_beside_saucer, 0.8)
		hands[0].go(on_knee.bind(0), 0.9, Vector3.ZERO, 0.3)
	var left: float = 1.0 - ware.first
	for i: int in ware.sips.size():
		if eats == "half" and left < 0.60:
			state = "done"
			if not await Moods.ends(self, eats, why, run): return
			finished.emit("half")
			return
		left -= ware.sips[i]
		if i < sipped:                                                 # a friend who came later: that is down already
			continue
		if how == "scoop" and not _heap and Ware.holds(bowl) and bowl.cargo.all(func(o: Variant) -> bool: return not is_instance_valid(o) or not o.skin.visible):
			break                                                       # one onion in a bowl is gone after a bite
		if not await _idle(_luck.randf_range(ware.pause.x, ware.pause.y) * (0.5 if brisk else 1.0), run): return
		if glass:
			hands[0].go(_at_glass, 0.5)
			if not await rest(0.5, run): return
		if not await _eat(i, run): return
		sipped = i + 1
		if glass:
			hands[0].go(on_knee.bind(0), 0.7)
		see(fire)
	state = "done"
	if not await Moods.ends(self, eats, why, run): return
	if eats == "bounce" and not await Moods.drops_off(self, run): return
	finished.emit("empty")


## a pause between two sips. A long one is not spent like a statue
func _idle(secs: float, run: int) -> bool:
	while secs > 5.0:
		var some := _luck.randf_range(2.5, 4.0)
		secs -= some
		if not await rest(some, run): return false
		match _luck.randi_range(0, 3):
			0:
				see(cook if cook.is_valid() else null)
			1:
				see(null)
				tilt = Vector3(0.18, _luck.randf_range(-0.3, 0.3), 0)        # up into the trees
			2:
				breath = 2.4
				see(fire)
			3:
				see(_at_bowl)
				tilt = Vector3.ZERO
	if not await rest(secs, run): return false
	tilt = Vector3.ZERO
	breath = 1.0
	return true


## carries the bowl back to the counter, to `place` in the world
func bring_back(place: Vector3) -> void:
	var run := new_run()
	_bits_gone(false)
	state = "returning"
	see(null)
	_tip_to = 0.0
	tilt = Vector3.ZERO
	breath = 1.0
	if is_instance_valid(_saucer):
		_keep_close(0.6)
		hands[1].go(_under_saucer, 0.6)
		hands[0].go(_at_glass, 0.6)
	elif how == "scoop":                                                 # with both hands again
		how = "sip"
		for s in 2:
			hands[s].go(_on_bowl.bind(s), 0.6)
	if is_down() and not await _gets_up_for_counter(run): return
	var off: float = (_slip.call() as Transform3D).origin.x - place.x if _slip.is_valid() else INF
	if berth and absf(off) < Berth.REACH:                            # where it can also pay, without another step
		walk_up(place + Vector3(off * 0.5, 0, 0), [], Callable(), Berth.REACH - absf(off) * 0.5)
	else:
		walk_up(place)
	if not await _arrived(run): return
	state = "giving"
	see(_at_bowl)
	if not await _up_to(place, run): return
	lean = Vector3(0.20, 0, 0)
	_put_down(place, 0.8)
	if not await rest(0.9, run): return
	close = Vector2(0.05, 0.05)
	if not await rest(0.12, run): return
	if is_instance_valid(bowl):
		Sfx.hit(bowl.card.sound, "wood", place, 0.40, bowl.mass)
	_let_go()
	lean = Vector3.ZERO
	if not await _down_from(run): return
	hands_free(0.6)
	state = "gave"


## a cook takes the empty bowl out of its hands
func relieved() -> void:
	new_run()
	_let_go()
	lean = Vector3.ZERO
	hands_free(0.6)
	state = "gave"


## has it at once, without the reaching
func catch_up(it: Item, way := "") -> void:
	_about(it, way)
	for s in 2:
		hands[s].go(_on_it.bind(s), 0.3)
	_have()
	_keep_close(0.4)


## away down the road
func leave(way: Array) -> void:
	var run := new_run()
	state = "leaving"
	breath = 1.0
	lean = Vector3.ZERO
	if goes_on and not await _wish_away(run): return
	if eats == "bounce" and why and sitting == 0.0 and not await Moods.hop(self, run): return
	if is_down() and not await _get_up(run): return
	see(cook if cook.is_valid() else null)
	tilt = Vector3(-0.30, 0, 0)                                      # a nod to the cook
	if not await rest(0.45, run): return
	tilt = Vector3.ZERO
	if not await rest(0.35, run): return
	see(null)
	if kids:
		if not await _calls_kids(way, run): return
	else:
		walk(_to(way[0]) + way.slice(1))
	if not await _until(func() -> bool: return left_to_go() < 6.0, run): return
	_dark()
	if not await _until(func() -> bool: return not walking(), run): return
	visible = false
	state = "away"
	gone.emit()


## it has its wish in its hand already, and goes on without having laid it down: back into the bag with it. Whatever else its hands were doing is over, too
func _wish_away(run: int) -> bool:
	reaching = false
	if not is_instance_valid(_sheet):
		if not is_down():
			hands_free(0.5)
		return true
	_sheet_way.go(_sheet_in_bag, 0.45)
	if not await rest(0.5, run): return false
	if is_instance_valid(_sheet):
		_sheet.visible = false
	_sheet = null
	hands_free(0.5)
	return true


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
	feast = {}
	if sitting > 0.5:
		state = "waiting"
		_pass_time(run)
	else:
		if is_down() and not await _get_up(run): return
		if not await _until_free(run): return
		walk(Paths.way(spot, seat_spot.stand) + [seat_spot.at], seat_spot.face)
		if not await _arrived(run): return
		await _take_seat(run)


## for a friend who comes in the middle of it: straight to where it is by now, with what it has in its hands. Guests lets it go on from there.
func skip_to(where: Vector3, facing: float, sits: bool, face_: String, has: Item = null, way := "") -> void:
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
	if has:
		_about(has, way)
		_heap = Ware.no_pieces(has)
		_holding = true
		close = Vector2(0.42, 0.42)
		if _saucer:
			_plate.jump(_saucer_on_knee if sits else _saucer_at_chest)
		_bowl_way.jump(_carry)
		if _spoon:
			_spoon_way.jump(_spoon_on_saucer)
		for s in 2:
			hands[s].jump(_on_it.bind(s))


## stays a while longer: back to its seat with empty hands
func stay() -> void:
	var run := new_run()
	state = "staying"
	waited = 0.0
	_dark()
	see(null)
	if is_down() and not await _get_up(run): return
	walk(Paths.way(spot, seat_spot.stand) + [seat_spot.at], seat_spot.face)
	if not await _arrived(run): return
	await _take_seat(run)


func wait_here() -> void:
	state = "resting" if rests else "waiting"
	_pass_time(new_run())
