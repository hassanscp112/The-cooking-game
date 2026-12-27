class_name Travel
extends Acts
## The open cart goes from one camping place to the next: packed by hand, pulled by the horse, ridden by the cooks, unpacked by hand. A piece of the
## kitchen, see part.gd. It belongs to the journey: while `Journey.on` is false it does nothing at all. The cart is the journey's own (journey/open_cart.gd)
## and moves with everything on it through Journey.carry(). At home in the camp all is as if this part were not there.
##
## The host drives: it keeps one number, how far along its way (way.gd) the cart is, and tells it. Where the cart, its wheels, the horse and whoever
## sits on it are comes out of that number, the same for everyone. More wagons are more numbers behind the first, see `behind`.
##   Travel.moving            true while it rolls
##   arrived(place)           it stands at another place

signal arrived(place: String)

const WALK := 1.35               # metres a second, one flick of the reins
const TROT := 2.75               # and two
const PUSH := 0.75               # how fast it gets faster, and slower
const STOP := 1.5
const HORSE := 4.05              # its middle is so far before the cart's
const CLEAR := 2.0               # and it needs so much of the way before that again
const START := 2.6               # the cart's middle on its way in the beginning: there it stands as a kitchen
const TELL := 0.12               # seconds between two pieces of news
const APART := Vector3(0, 0, -5.33)     # where the tripod stands, seen from the cart: as in the camp
const DOWN := 0.42               # seconds until you sit, like on a log
const REACH := 2.7
const SEATS := 4
const CARRY := 2.5              # seconds the poles need from the cart to their place
const LIES := Vector3(-0.05, 0.97, -0.71)      # the bundle on its pegs outside the cooks' side: its middle
const POT := Vector3(-1.97, 0.36, 0)           # and the pot: its foot. It hangs under the back board
const BENCH := 0.97                            # the board for two that slides out over the shafts
const SEAT := [[Vector3(2.12, BENCH, -0.35), -90.0], [Vector3(2.12, BENCH, 0.35), -90.0], [Vector3(-0.45, 1.0, 0.42), 180.0], [Vector3(-1.15, 1.0, 0.42), 180.0]]
const WEDGE := Vector3(-0.98 - 0.42 * 0.94, 0.0, -0.69)
const ROPE := Vector3(0.95, 2.02, -0.74)       # the rope of the cloth roof: where it comes down
const COMES := [Vector3(-6.2, 0, 1.9), Vector3(1.2, 0, 2.3), Vector3(3.0, 0, 1.0)]      # how the horse walks round the cart into its shafts, seen from the cart

static var moving := false

var journey: Journey
var cart: OpenCart
var wood: Planks
var poles: FoldTripod
var horse: Horse
var way: TravelWay
var place := "camp"
var s := START                   # how far the cart is, metres
var v := 0.0
var gait := 0                    # 0 it stands, 1 walks, 2 trots
var wedged := true
var standing := 1                # 1: the poles stand on the ground, 0: they lie on the cart
var spread := 1.0                # how far they are open, as it was told
var hung := true                 # the pot is on the hook
var seats := {}                  # who -> number of the seat
var _come := {}                  # who -> {t, from}
var _wedge := 1.0                # as one sees it
var _lift := 1.0                 # 0 on the cart, 1 at its place on the ground
var _pot_t := 1.0                # the same for the pot
var _pot: Node3D
var _wedge_node: MeshInstance3D
var _bench: Node3D
var sail_to := 1.0               # where the sail is going, as it was told; journey.sail is where it is
var _sail_was := 1.0
var tug := 0.0                   # how far my hand has pulled the rope
var _rope: MeshInstance3D
var _fold := 0.0                 # 0 a kitchen, 1 ready for the road
var _yoke := 0.0                 # how far the shafts are up at the horse
var _way_of_tables := []         # where the cart's two tables were
var _rolled := false             # the cart is not where it is a kitchen
var _late := false               # what lies on the cart was on the road already when we came
var _fresh := false              # what we just heard is how it is right now
var _pose := Transform3D()
var _tilt := Soft.new(Vector2.ZERO, 1.5, 0.45)            # pitch and roll: it nods when it stops, and leans back onto the wedge
var _was_yaw := 0.0
var _told := 0.0
var _off := 0.0                  # how far the host's number is from ours
var _blocks: Array[Vector3] = []
var _reins: Array[Rope] = []
var _held_by := 0                # who had the reins a frame ago
var _still := false
var _wait := 0.0
var _clank := 0.0
var _flick := 0.0


func _ready() -> void:
	process_priority = -10                                    # before the cooks who sit on it


func _dress() -> void:
	journey = kitchen.get_node("Journey")
	var night: Night = null
	for n in kitchen.get_parent().get_children():
		if n is Clearing:
			night = n.night
	wood = Planks.new(night)
	way = TravelWay.to_the_meadow()
	cart = journey.cart
	cart.add_to_group("passes")
	poles = FoldTripod.new(wood)
	add_child(poles)
	poles.open = 1.0
	poles.chain = 1.0
	_pot = Node3D.new()                                      # where the real pot is while it isn't over the fire, with the soup in it
	add_child(_pot)
	var w := PrismMesh.new()
	w.size = Vector3(0.24, 0.20, 0.16)
	w.left_to_right = 1.0                                    # steep towards the wheel
	_wedge_node = wood.put(self, w, Vector3.ZERO, 1.15)
	_bench = Node3D.new()                                    # rests on two bars that slide with it
	wood.box(_bench, Vector3(0.38, 0.04, 1.40), Vector3(0, BENCH - 0.02, 0), 0.95)
	for z: float in [-0.20, 0.20]:
		wood.box(_bench, Vector3(0.90, 0.05, 0.05), Vector3(-0.30, BENCH - 0.065, z), 0.65)
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	var bs := CollisionShape3D.new()
	bs.shape = BoxShape3D.new()
	bs.shape.size = Vector3(0.38, 0.06, 1.40)
	bs.position.y = BENCH - 0.03
	b.add_child(bs)
	_bench.add_child(b)
	cart.add_child(_bench)
	var rope := CylinderMesh.new()
	rope.top_radius = 0.011
	rope.bottom_radius = 0.014
	rope.height = 1.0
	rope.radial_segments = 6
	rope.rings = 1
	_rope = wood.put(self, rope, Vector3.ZERO, 1.3)
	sail_to = journey.sail
	_sail_was = sail_to
	for side: float in [-1.0, 1.0]:
		var r := Rope.new()
		r.long = 2.35
		r.ground = func(p: Vector3) -> float: return Clearing.high(Vector2(p.x, p.z))
		r.tied = _bit.bind(side)
		r.held = _rein_end.bind(side)
		r.visible = false
		_reins.append(r)
	horse = (kitchen.get_node("Stable") as Stable).ours
	_begin()
	_place_all(0.0)
	for r in _reins:
		add_child(r)


## everything as it is in a camp nobody has left yet
func _begin() -> void:
	place = "camp"
	s = START
	v = 0.0
	gait = 0
	wedged = true
	standing = 1
	spread = 1.0
	hung = true
	_wedge = 1.0
	_lift = 1.0
	_pot_t = 1.0
	_fold = 0.0
	_yoke = 0.0
	_off = 0.0
	_pose = Transform3D()


func _undress() -> void:
	_everybody_down()
	moving = false
	for b in _blocks:
		kitchen.blocks.erase(b)
	_blocks.clear()
	_tables(true)
	var tripod := kitchen.get_node_or_null("Tripod") as Tripod
	if tripod:
		tripod.pot.rides = Callable()
	if is_instance_valid(horse):
		_horse_home()
		horse.reset_physics_interpolation()
	for n: Node in [poles, _pot, _wedge_node, _bench, _rope] + _reins:
		if is_instance_valid(n):
			n.queue_free()
	_reins.clear()
	cart = null
	journey = null


## is the cart where it is a kitchen?
func home() -> bool:
	return place == "camp" and s <= START + 0.0005


## the journey begins and ends without asking us
func _look_up() -> bool:
	if Journey.on and VillageLand.there():
		var j := kitchen.get_node("Journey") as Journey
		if cart != null and not is_instance_valid(cart) or cart != null and j.cart != cart:
			_undress()
		if cart == null and j.cart and kitchen.get_node_or_null("Stable") and kitchen.get_node_or_null("Tripod"):
			_dress()
	elif cart != null:
		_undress()
	return cart != null


# ------------------------------------------------------------ the horse

func _harness_at() -> Array:
	var p := way.at(s + HORSE)
	var d := way.dir(s + HORSE)
	return [Vector3(p.x, 0, p.y), Horse.yaw_to(Vector3(d.x, 0, d.y))]


## it comes when the poles are on the cart, and goes back to its place when the kitchen stands again
func _call_horse(come: bool) -> void:
	var stable := kitchen.get_node("Stable") as Stable
	horse.led = Callable()
	stable.goes(horse)
	horse.pace = 2.4
	var to := _harness_at()
	if come:
		horse.walk(COMES.map(func(p: Vector3) -> Vector3: return p + Vector3(0, 0, -0.17)) + [to[0]], to[1])
	else:
		var at := Places.at("horse")
		var back := COMES.duplicate()
		back.reverse()
		horse.walk([Vector3(5.6, 0, 1.2), Vector3(4.6, 0, 2.6)] + back.slice(1) + [at.origin], at.basis.get_euler().y)
	_calls = 1 if come else -1


var _calls := 0                  # it is on its way: 1 to the cart, -1 home


func harnessed() -> bool:
	return horse != null and horse.led.is_valid()


func _harness() -> void:
	(kitchen.get_node("Stable") as Stable).goes(horse)
	var to := _harness_at()
	if not harnessed():
		horse.stand_at(to[0], to[1])
	horse.led = _lead
	horse.pace = 1.25
	_calls = 0
	if not horse.is_in_group("passes"):
		horse.add_to_group("passes")


func _horse_home() -> void:
	var stable := kitchen.get_node("Stable") as Stable
	horse.led = Callable()
	horse.pace = 1.25
	horse.remove_from_group("passes")
	_calls = 0
	var at := Places.at("horse")
	stable.goes(horse)
	horse.stand_at(at.origin, at.basis.get_euler().y)
	stable.stays(horse)


func _mind_horse() -> void:
	var wanted := standing == 0 or not home()
	if wanted and not harnessed() and _calls != 1:
		_call_horse(true)
	elif not wanted and _calls != -1 and (harnessed() or _calls == 1):
		_call_horse(false)
	if _calls != 0 and not horse.walking():
		if _calls == 1:
			var to := _harness_at()
			if horse.position.distance_to(Vector3(to[0].x, horse.position.y, to[0].z)) < 0.25:
				horse.position = Vector3(to[0].x, horse.position.y, to[0].z)
				horse.led = _lead
			_harness()
			Sfx.play("leather", _pose * Vector3(2.4, 0.9, 0), 0.8)
			horse.shake()
		else:
			_horse_home()


# ------------------------------------------------------------ poles and pot: here or over the fire

func _mind_fire() -> void:
	var fire := journey.fire
	if fire == null:
		return
	var away := not home() or standing == 0 or spread < 1.0 or not hung or _pot_t < 1.0 or poles.open < 1.0
	if away != fire.packed and (away or fire.packed):
		fire.pack_up(away)
	poles.visible = away
	var pot := (kitchen.get_node("Tripod") as Tripod).pot
	pot.rides = _pot_place if away else Callable()
	if away:                                                 # nothing runs over on the way
		(kitchen.get_node("Liquids") as Liquids).calm(pot, 0.5)


func _pot_place() -> Transform3D:
	return _pot.global_transform


## can the tripod be folded up? Not before there is one
func stands_here() -> bool:
	return journey != null and journey.fire != null and (journey.fire.up or journey.fire.packed)


## nobody is here for soup, and nobody is coming to the cart
func nobody_eats() -> bool:
	var g := kitchen.get_node_or_null("Guests")
	return g == null or g.who.is_empty()


## while the cart is away nobody runs into the counter that was there
func _tables(back: bool) -> void:
	if back == _way_of_tables.is_empty():
		return
	if back:
		for t: Array in _way_of_tables:
			if is_instance_valid(t[0]):
				t[0].at = t[1]
		_way_of_tables.clear()
	else:
		for t: Table in [kitchen.tables[0], journey._tail]:
			_way_of_tables.append([t, t.at])
			t.at = Vector2(900, 900)


# ------------------------------------------------------------ driving

func ready_to_go() -> bool:
	return not sail_out() and not wedged and standing == 0 and not hung and _lift <= 0.0 and _wedge <= 0.0 and harnessed() and place == "camp"


func driver() -> int:
	for who: int in seats:
		if seats[who] == 0:
			return who
	return 0


## the horse: exactly where the way is, so its shafts never bend
func _lead(_dt: float) -> void:
	var p := way.at(s + HORSE)
	var d := way.dir(s + HORSE)
	var yaw := Horse.yaw_to(Vector3(d.x, 0, d.y))
	horse.speed = v
	horse._turning = angle_difference(horse.yaw, Horse.yaw_to(Vector3(way.dir(s + HORSE + v * 0.1).x, 0, way.dir(s + HORSE + v * 0.1).y))) / 0.1 if v > 0.05 else 0.0
	horse.yaw = yaw
	horse.position.x = p.x
	horse.position.z = p.y


func _process(dt: float) -> void:
	if not _look_up():
		return
	if _fresh:                                                # the first time after the news: exactly as it was told
		_fresh = false
	else:
		_drive(dt)
	_mind_horse()
	_unfold(dt)
	_mind_fire()
	_place_all(dt)
	_look_after(dt)
	_sounds(dt)
	_stand_in_the_way()


func _drive(dt: float) -> void:
	var end := way.long - HORSE - CLEAR
	var want: float = [0.0, WALK, TROT][gait]
	if gait > 0:
		want = minf(want, sqrt(2.0 * 0.55 * maxf(0.0, end - s)) + 0.04)
	if kitchen.host():
		if gait > 0 and seats.is_empty():                       # nobody is on it: it waits for you
			act("rein", [0])
		elif gait == 2 and driver() == 0:
			act("rein", [1])
		if gait > 0 and _someone_ahead() and _wait < 6.0:
			want = 0.0
			_wait += dt
		else:
			_wait = maxf(0.0, _wait - dt * 0.5)
	elif _still:                                              # the host's horse waits for somebody
		want = 0.0
	v = move_toward(v, want, dt * (PUSH if want > v else STOP))
	s = minf(s + v * dt, end)
	if not kitchen.host():
		var e := _off * (1.0 - exp(-3.0 * dt))
		s += e
		_off -= e
	moving = v > 0.02
	if kitchen.host():
		if place == "camp" and s > end - 0.05:
			act("arrive", ["meadow"])
		_told += dt
		if _told > TELL and kitchen.linked() and multiplayer.get_peers() and (moving or gait > 0):
			_told = 0.0
			_where.rpc(s, v, _wait > 0.0 and want == 0.0)


@rpc("authority", "unreliable_ordered")
func _where(far: float, fast: float, waits: bool) -> void:
	if cart == null:
		return
	_off = far + fast * 0.05 - s
	_still = waits
	if absf(_off) > 4.0:
		s = far
		v = fast
		_off = 0.0


## a cook on foot, a traveler or a child right before the horse
func _someone_ahead() -> bool:
	var p := way.at(s + HORSE)
	var d := way.dir(s + HORSE)
	var there: Array[Vector2] = []
	for c: Cook in kitchen.cooks.values():
		if not seats.has(c.peer):
			there.append(c.place)
	for n: Node3D in get_tree().get_nodes_in_group("passes"):
		if n != cart and n != horse:
			there.append(Vector2(n.global_position.x, n.global_position.z))
	return there.any(func(q: Vector2) -> bool:
		var far := (q - p).dot(d)
		return far > 0.6 and far < 2.2 + v * 0.8 and absf((q - p).cross(d)) < 0.75)


func _do_arrive(_who: int, where: String) -> void:
	place = where
	gait = 0
	v = 0.0
	moving = false
	if horse:
		horse.shake()
	Sfx.play("snort", cart.global_position + cart.global_basis.x * HORSE + Vector3.UP * 1.4, 0.7)
	arrived.emit(where)


func _may_rein(who: int, to: int) -> bool:
	return to >= 0 and to <= 2 and seats.get(who, -1) == 0 and (to == 0 or ready_to_go())


func _do_rein(who: int, to: int) -> void:
	if to > gait:
		_flick = 1.0
		Sfx.play("snap", _pose * Vector3(2.4, 1.2, 0), 0.5, 0.8)
		if horse and to == 1:
			horse.nod()
	elif to < gait and who:
		Sfx.play("leather", _pose * Vector3(1.4, 1.1, 0), 0.6)
	gait = to


# ------------------------------------------------------------ the two moves

func _may_wedge(_who: int, down: bool) -> bool:
	return down != wedged and not moving and gait == 0


func _do_wedge(_who: int, down: bool) -> void:
	wedged = down
	if down:
		_tilt.speed += Vector2(0.55, 0.0)                       # it settles back onto it
		Sfx.play("wood_knock", wedge_at(), 1.1, 0.8)
		Sfx.play("creak", _pose * Vector3(0, 0.7, 0), 0.5)
	else:
		_tilt.speed += Vector2(-0.35, 0.0)
		Sfx.play("scrape", wedge_at(), 0.6)


func _may_stand(_who: int, up: int) -> bool:
	return up != standing and not moving and stands_here() and not sail_out() and (up == 0 and spread < 0.05 and not hung or up == 1 and wedged)


func _do_stand(_who: int, up: int) -> void:
	standing = up
	spread = 0.0
	Sfx.play("wood", _pose * LIES, 0.7)


## does the sail still reach over the fire?
func sail_out() -> bool:
	return journey.roofed() and (journey.sail > 0.0 or sail_to > 0.0)


## only over a tripod that stands: poles and sail never cross
func _may_sail(_who: int, much: float) -> bool:
	return journey.roofed() and not moving and gait == 0 and wedged and standing == 1 and _lift >= 1.0 and spread >= 1.0 and much >= 0.0 and much <= 1.0


func _do_sail(_who: int, much: float) -> void:
	if (much > 0.5) != (sail_to > 0.5):
		Sfx.play("creak", rope_at(0.0), 0.5)
	sail_to = much


## the rope one pulls the sail with, 0 up at the roof, 1 its end
func rope_at(k: float) -> Vector3:
	return cart.global_transform * ROPE + Vector3.DOWN * k * (0.72 + 0.34 * tug)


func _may_open(_who: int, much: float) -> bool:
	return standing == 1 and stands_here() and much >= 0.0 and much <= 1.0


func _do_open(_who: int, much: float) -> void:
	spread = much
	hung = much >= 1.0


# ------------------------------------------------------------ what one sees

func spot() -> Vector3:
	var p := _pose * APART
	return Vector3(p.x, Clearing.high(Vector2(p.x, p.z)), p.z)


func wedge_at() -> Vector3:
	return _pose * WEDGE


func _unfold(dt: float) -> void:
	_wedge = move_toward(_wedge, float(wedged), dt / 0.30)
	var road := standing == 0 or not home() and not wedged
	var had := _fold
	_fold = move_toward(_fold, float(road and _lift < 0.6), dt / 0.55)
	if had > 0.0 and had < 1.0 and _fold in [0.0, 1.0]:
		Sfx.play("wood_knock", _pose * Vector3(1.7, 0.9, 0), 0.8)
	if journey.sail != _sail_was:                              # somebody else has set it, a saved table for one: so it stays
		sail_to = journey.sail
	if journey.roofed() and journey.sail != sail_to:
		var had_sail := journey.sail
		journey.sail = move_toward(had_sail, sail_to, dt / 0.8)
		Sfx.hold("travel_sail", "leather", cart.global_position + Vector3.UP * 2.2, 0.4, 2.0)
		if journey.sail == 0.0 or journey.sail == 1.0:
			Sfx.play("rope" if journey.sail == 0.0 else "thud", cart.global_transform * Vector3(0, 2.0, -0.8), 0.7)
	_sail_was = journey.sail
	_yoke = move_toward(_yoke, float(harnessed()), dt / 0.5)
	_lift = move_toward(_lift, float(standing), dt / CARRY)
	var was := poles.open
	var to := spread if standing == 1 and _lift >= 1.0 and (hung or _pot_t <= 0.0) and (spread >= poles.open or poles.chain <= 0.0) else poles.open
	poles.open = lerpf(poles.open, to, 1.0 - exp(-14.0 * dt))
	if absf(poles.open - to) < 0.004:
		poles.open = to
	if poles.open == 1.0 and was < 1.0:                       # the feet bite into the ground
		Sfx.play("thud", spot(), 1.0)
		Sfx.play("rope", spot() + Vector3.UP * 1.9, 0.5)
	elif was == 1.0 and poles.open < 1.0:
		Sfx.play("creak", spot() + Vector3.UP, 0.5)
	var full := hung and poles.open >= 1.0
	if full and poles.chain == 0.0:
		Sfx.play("chain", spot() + Vector3.UP * 1.7, 0.9)
	if full:
		poles.chain = minf(1.0, poles.chain + dt / 0.55)
	elif _pot_t <= 0.0:
		if poles.chain == 1.0:
			Sfx.play("chain", spot() + Vector3.UP * 1.5, 0.7, 1.1)
		poles.chain = maxf(0.0, poles.chain - dt / 0.40)
	var before := _pot_t
	_pot_t = move_toward(_pot_t, 1.0 if full and poles.chain >= 1.0 else 0.0 if not hung else _pot_t, dt / 0.70)
	if _pot_t == 1.0 and before < 1.0:                       # it hangs: twice to and fro, and it is still
		poles.nudge(Vector2(0.62, 0.20))
		Sfx.play("bail", poles.hook(), 1.0)
	elif _pot_t == 0.0 and before > 0.0:
		Sfx.play("copper", _pose * POT, 0.7)


func _place_all(dt: float) -> void:
	var a := way.at(s + OpenCart.AXLES)
	var b := way.at(s - OpenCart.AXLES)
	var d := (a - b).normalized()
	var side := Vector2(-d.y, d.x) * 0.74
	var h := PackedFloat32Array()
	for p: Vector2 in [a - side, a + side, b - side, b + side]:
		h.append(Clearing.high(p))
	var up_front := (h[0] + h[1]) * 0.5
	var up_back := (h[2] + h[3]) * 0.5
	_tilt.follow(Vector2(0.012 if wedged else 0.0, 0.0), dt)
	var t: Vector2 = _tilt.now
	var x := Vector3(d.x * OpenCart.AXLES * 2, up_front - up_back, d.y * OpenCart.AXLES * 2).normalized()
	var z := Vector3(side.x * 2, (h[1] + h[3] - h[0] - h[2]) * 0.5, side.y * 2).normalized()
	var y := z.cross(x).normalized()
	z = x.cross(y)
	_pose = Transform3D(Basis(x, y, z), Vector3((a.x + b.x) * 0.5, (up_front + up_back) * 0.5, (a.y + b.y) * 0.5))
	if place == "camp" and s < START + 0.8:                     # out of the camp's flat ground softly onto the real one
		_pose = OpenCart.PARKED.interpolate_with(_pose, smoothstep(START, START + 0.8, s))
	_tables(home())
	if home():
		if _rolled:
			journey.carry(Transform3D.IDENTITY)
		_rolled = false
	else:
		_rolled = true
		journey.carry(_pose * Transform3D(Basis(Vector3.BACK, t.x) * Basis(Vector3.RIGHT, t.y), Vector3.ZERO) * OpenCart.PARKED.affine_inverse(), _late)
		_late = false
	for w in cart.wheels:
		w.rotation.z = -(s - START) / OpenCart.WHEEL
	var hp := way.at(s + HORSE)
	var shafts := cart.get_node("Shafts") as Node3D
	var to := cart.global_transform.affine_inverse() * Vector3(hp.x, Clearing.high(hp) + 0.95, hp.y) - shafts.position
	shafts.rotation = Vector3(0, -atan2(to.z, to.x), clampf(atan2(to.y, to.x), -0.3, 0.3)) * _yoke + Vector3(0, 0, -asin(0.36)) * (1.0 - _yoke)
	var fold := smoothstep(0.0, 1.0, _fold)
	(cart.get_node("Side_l") as Node3D).rotation.x = -PI * 0.985 * (1.0 - fold)
	_bench.position.x = lerpf(1.20, 2.12, fold)
	_bench.visible = _fold > 0.0
	(_bench.get_child(-1).get_child(0) as CollisionShape3D).disabled = _fold < 1.0
	for r in _reins:
		r.visible = _yoke >= 1.0
	# whoever sits on it turns with it and looks where they looked
	var yaw := atan2(-d.x, -d.y)
	if dt > 0.0:
		var c := kitchen.my_cook()
		if c and seats.has(c.peer) and _mine(c):
			c.yaw += angle_difference(_was_yaw, yaw)
	_was_yaw = yaw
	_rope.visible = journey.roofed()
	_rope.global_transform = Transform3D(Basis.from_scale(Vector3(1, rope_at(0.0).distance_to(rope_at(1.0)), 1)), rope_at(0.5))
	_place_wedge()
	_place_poles()
	_place_pot()
	cart.reset_physics_interpolation()


func _place_wedge() -> void:
	var e := smoothstep(0.0, 1.0, _wedge)
	var under := Transform3D(Basis(), WEDGE + Vector3(0, 0.10, 0))
	var hangs := Transform3D(Basis(Vector3.BACK, 1.2), Vector3(-1.44, 0.55, -0.50))       # on its peg at the back board
	var t := hangs.interpolate_with(under, e)
	t.origin += Vector3(-0.22, 0.0, -0.14) * sin(PI * e)
	_wedge_node.global_transform = _pose * t


## from the cart to its place it goes in a bow, and turns upright on the way
func _place_poles() -> void:
	var lies := cart.global_transform * Transform3D(Basis(Vector3.BACK, -PI / 2), LIES - Vector3((FoldTripod.LONG + FoldTripod.PAST) / 2, 0, 0))
	var turn := Basis(Vector3.UP, atan2(-_pose.basis.x.z, _pose.basis.x.x))      # as in the camp, so that the gap looks to the cart
	var stands := Transform3D(turn, spot())
	if _lift >= 1.0:
		poles.global_transform = stands
		return
	if _lift <= 0.0:
		poles.global_transform = lies
		return
	var e := smoothstep(0.0, 1.0, _lift)
	var q := Quaternion(lies.basis.orthonormalized()).slerp(Quaternion(stands.basis.orthonormalized()), smoothstep(0.15, 0.85, _lift))
	poles.global_transform = Transform3D(Basis(q), lies.origin.lerp(stands.origin, e) + Vector3.UP * 0.55 * sin(PI * e))


func _place_pot() -> void:
	var lies := cart.global_transform * Transform3D(Basis(), POT)
	if _pot_t <= 0.0:
		_pot.global_transform = lies
		return
	var end := poles.hook() - Vector3.UP * (Hung.LONG - (Tripod.CROSS - Tripod.PIVOT) - FoldTripod.CHAIN)
	var e := smoothstep(0.0, 1.0, _pot_t)
	var lean := poles.hook() - poles.to_global(Vector3(0, poles.high(), 0))
	var hangs := Transform3D(Basis(Quaternion(Vector3.DOWN, lean.normalized())) if lean.length() > 0.1 else Basis(), end)
	_pot.global_transform = Transform3D(lies.basis.orthonormalized().slerp(hangs.basis, e), lies.origin.lerp(hangs.origin, e) + Vector3.UP * 0.45 * sin(PI * clampf((e - 0.2) / 0.8, 0.0, 1.0)))      # low under the back board


## where the reins are tied: the ring at the side of its head
func _bit(side: float) -> Vector3:
	return horse.global_transform * horse.bones.carried("head", Vector3(0.13 * side, 1.40, -1.12))


func _rein_end(side: float) -> Vector3:
	var c: Cook = kitchen.cooks.get(driver())
	if c:
		var h := c.hands[0 if side > 0.0 else 1]
		if h.held == null:
			return h.shown.origin
	return cart.global_transform * Vector3(2.28, BENCH + 0.03, 0.10 * side)      # over the bench


## nobody walks through it, and as it comes it pushes you aside
func _stand_in_the_way() -> void:
	for b in _blocks:
		kitchen.blocks.erase(b)
	_blocks.clear()
	if not home():
		for x: float in [-2.0, -1.15, -0.4, 0.4, 1.15]:
			_block(_pose * Vector3(x, 0, 0), 0.80 if x > -1.5 else 0.5)
	if harnessed():
		for x: float in [-0.55, 0.05, 0.60]:
			_block(horse.global_transform * Vector3(0, 0, x), 0.46)
	if standing == 1 and poles.open > 0.9 and not home():
		for i in 3:
			_block(poles.global_transform * (poles._legs[i].position), 0.16)
	kitchen.blocks.append_array(_blocks)


func _block(p: Vector3, r: float) -> void:
	_blocks.append(Vector3(p.x, p.z, r + 0.0001 * _blocks.size()))       # each its own number, so that nobody else's is taken away


func _sounds(dt: float) -> void:
	_flick = maxf(0.0, _flick - dt * 2.2)
	if v < 0.05:
		return
	var much := v / TROT
	Sfx.hold("travel_wheels", "barrow_roll", _pose.origin + Vector3.UP * 0.2, 0.35 + 0.55 * much, 2.4)
	_clank -= dt * v
	if _clank < 0.0:                                         # something on it always knocks a little
		_clank = randf_range(1.8, 5.0)
		_tilt.speed += Vector2(randf_range(-0.05, 0.05), randf_range(-0.09, 0.09)) * (0.4 + much)
		Sfx.play(["creak", "wood", "copper", "leather"].pick_random(), _pose * Vector3(randf_range(-1, 1), 0.7, 0), 0.10 + 0.14 * much, 0.9)


# ------------------------------------------------------------ sitting on it

## where one sits, in the world
func seat_at(i: int) -> Transform3D:
	return cart.global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(SEAT[i][1])), SEAT[i][0])


## is this something of the cart?
func is_cart(what: Object) -> bool:
	return what == journey._body or what == _bench.get_child(-1)


## the free seat nearest to this place, or -1
func seat_near(p: Vector3, who := 0) -> int:
	var best := -1
	var least := 0.62
	for i in SEATS:
		if seats.values().has(i) and seats.get(who, -1) != i:
			continue
		var d := (seat_at(i).origin - p).length()
		if d < least:
			least = d
			best = i
	return best


func seat_place(who: int) -> Transform3D:
	var to := seat_at(seats[who])
	to.basis = Basis(Vector3.UP, to.basis.get_euler().y)       # the view never tips with the cart
	var c: Dictionary = _come.get(who, {})
	if c.is_empty() or c.t >= DOWN:
		return to
	var e := smoothstep(0.0, 1.0, c.t / DOWN)
	to.origin = (c.from as Vector3).lerp(to.origin, e) + Vector3.UP * 0.10 * sin(PI * e)
	return to


func _may_sit(who: int, i: int) -> bool:
	return i >= 0 and i < SEATS and (_fold > 0.5 or standing == 0) and not seats.values().has(i) and kitchen.cooks.has(who)


func _do_sit(who: int, i: int) -> void:
	if cart == null or not _may_sit(who, i):
		return
	var c: Cook = kitchen.cooks[who]
	_come[who] = {t = 0.0, from = c.head - Vector3(0, Cook.SITS + Cook.ON_LOG, 0), knocked = false}
	seats[who] = i
	_seat(who)


func _seat(who: int) -> void:
	var c: Cook = kitchen.cooks.get(who)
	if c:
		c.sits = seat_place.bind(who)
		c.gets_out = Callable()
		c.lap = rein_place if seats[who] == 0 else Callable()
		_under(c, who)


## what is under a cook, for the cloak that hangs over it
func _under(c: Cook, who: int) -> void:
	var t := seat_at(seats[who])
	var a := t * Vector3(-0.6, -0.05, 0.05)
	var b := t * Vector3(0.6, -0.05, 0.05)
	c.on_log = {a = [a.x, a.y, a.z], b = [b.x, b.y, b.z], r = 0.05}


func _do_hop(who: int) -> void:
	if not seats.has(who):
		return
	var i: int = seats[who]
	var at := seat_at(i)
	seats.erase(who)
	_come.erase(who)
	var c: Cook = kitchen.cooks.get(who)
	if c == null or not _mine(c):
		return
	c.sits = Callable()
	c.gets_out = Callable()
	c.lap = Callable()
	c.on_log = {}
	if c.local:                                                # down beside it, and the eyes come from where they are
		var was := c.head
		var p := at.origin + (cart.global_basis.z * signf(SEAT[i][0].z) * 0.92 if i < 2 else cart.global_basis.z * 0.85)
		c.place = kitchen.room_for(c.place, Vector2(p.x, p.z), Clearing.high(Vector2(p.x, p.z)))
		c.stride.feet = Clearing.high(c.place)
		c.stride.standing = true
		c.stride.v = way.dir(s) * v
		c._bend = was - Vector3(c.place.x, Cook.TALL + c.stride.feet, c.place.y)
		c._bend_v = Vector3.ZERO
		if kitchen.flat:
			kitchen.flat._bend_was = c._bend


func _mine(c: Cook) -> bool:
	return c.sits.is_valid() and c.sits.get_object() == self


func _look_after(dt: float) -> void:
	for who: int in seats.keys():
		var c: Cook = kitchen.cooks.get(who)
		if c == null:
			seats.erase(who)
			_come.erase(who)
			continue
		if not c.sits.is_valid():                              # came in with a late friend's news
			_come[who] = {t = DOWN, from = c.head, knocked = true}
			_seat(who)
		elif not _mine(c):
			if c.local:
				act("hop", [])
			continue
		_under(c, who)
		var n: Dictionary = _come[who]
		n.t += dt
		if n.t > DOWN * 0.8 and not n.knocked:
			n.knocked = true
			_tilt.speed += Vector2(0.10 if seats[who] > 1 else -0.10, 0.10 * signf(SEAT[seats[who]][0].z))
			Sfx.play("wood", c.head + Vector3.DOWN * 0.8, 0.6, 0.8)
			Sfx.play("creak", c.head + Vector3.DOWN * 0.8, 0.35)
		if c.local and not c.gets_out.is_valid() and n.t > DOWN and (kitchen.flat == null or kitchen.flat.walk.length() < 0.3):
			c.gets_out = func() -> void: act("hop", [])


## where the driver's hand has the reins, in the world. `side`: 1 right
func rein_place(side: float) -> Transform3D:
	var t := seat_at(0)
	var up := sin(PI * minf(1.0, _flick)) * 0.13
	return t * Transform3D(Basis(Vector3.UP, side * 0.25) * Basis(Vector3.BACK, -side * 1.1), Vector3(side * 0.15, 0.33 + up, -0.40 - up * 0.4))


func _everybody_down() -> void:
	for who: int in seats:
		var c: Cook = kitchen.cooks.get(who)
		if is_instance_valid(c) and _mine(c):
			c.sits = Callable()
			c.gets_out = Callable()
			c.lap = Callable()
			c.on_log = {}
	seats.clear()
	_come.clear()


func _exit_tree() -> void:
	moving = false
	_everybody_down()
	if is_instance_valid(horse):
		horse.led = Callable()


func pack() -> Dictionary:
	return {seats = seats.duplicate(), s = s, v = v, gait = gait, place = place, wedged = wedged, standing = standing, spread = spread, hung = hung, sail_to = sail_to}


func unpack(w: Dictionary) -> void:
	if not _look_up() or not w.has("seats"):
		return
	for who: int in seats.keys():
		if w.seats.get(who, -1) != seats[who]:
			_do_hop(who)
	for who: int in w.seats:
		if not seats.has(who):
			seats[who] = w.seats[who]
			if kitchen.cooks.has(who):
				_come[who] = {t = DOWN, from = kitchen.cooks[who].head, knocked = true}
				_seat(who)
	for k: String in ["s", "v", "gait", "place", "wedged", "standing", "spread", "hung"]:
		set(k, w[k])
	_off = 0.0
	_wedge = float(wedged)
	_lift = float(standing)
	poles.open = spread
	poles.chain = float(hung)
	_pot_t = float(hung)
	_fold = float(standing == 0 or not home() and not wedged)
	_fresh = true
	sail_to = w.get("sail_to", 1.0)
	if journey.roofed():
		journey.sail = sail_to
	_sail_was = journey.sail
	_late = not home() and not journey.rolls()
	if standing == 0 or not home():
		_harness()
		_yoke = 1.0
	elif harnessed() or _calls:
		_horse_home()
