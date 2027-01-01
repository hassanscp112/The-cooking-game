class_name Travel
extends Acts
## The open cart: packed by the cooks, pulled by the horse, and driven by whoever sits on the bench, wherever they like. A piece of the
## kitchen, see part.gd. It belongs to the journey: while `Journey.on` is false it does nothing at all. The cart is the journey's own (journey/open_cart.gd)
## and moves with everything on it through Journey.carry(). At home in the camp all is as if this part were not there.
##
## The walking keys steer it while somebody sits on the bench: forward, a brake and back in its own track, left and right, and the sprinting key for a gallop
## (Hassan, 2026-12-30: "horse riding must be WASD, not auto drive horses, it will be an exploration game after all"). Without a key it comes to a stand.
## The driver's own machine draws the line the horses walk (coachman.gd, way.gd) and tells the others its last piece and one number, how far along it the cart
## is. Where the cart, its wheels, the horse and whoever sits on it are comes out of that, the same for everyone. The food cart that comes later is hooked on
## behind it, and the second horse goes beside the first: all of that is in train.gd (`train`), which does nothing as long as there is only one cart.
##   Travel.moving            true while it rolls

const TROT := 4.8                # metres a second: faster than one runs,
const GALLOP := 8.6
const TURNS := 1.5               # only left or right is held: in a tight bend, slowly
const BACKS := 1.5               # and back
const PUSH := 2.3                # how fast it gets faster at most,
const STOP := 2.4                # slower when nobody holds a key,
const BRAKE := 4.6               # and when they pull the reins
const EAGER := 4.0               # and how quickly it makes up its mind: nothing starts or stops with a jolt
const HORSE := OpenCart.HALF.x + 2.45              # its middle is so far before the cart's
const START := 2.6               # the cart's middle on its way in the beginning: there it stands as a kitchen
const TELL := 0.12               # seconds between two pieces of news
const APART := Vector3(0, 0, -5.50 - OpenCart.EDGE + OpenCart.HALF.y)     # where the tripod stands, seen from the cart: as in the camp
const DOWN := 0.55               # seconds until you sit, like on a log
const REACH := 2.7
const SEATS := 4
const LIES := Vector3(1.16, 0.95, -0.155 - OpenCart.HALF.y)      # the bundle on its two hooks at the cooks' side: its feet, its top is to the back
const POT := Vector3(-OpenCart.HALF.x - 0.67, 0.835, 0)          # the hook for the pot, under the end of the back board: there its handle hangs
const BENCH := 1.15                            # so high is the driver's board at the front,
const BENCH_X := OpenCart.HALF.x + 0.52        # and there it is
const SIT := OpenCart.HALF.y - 0.33            # so far in that no hood touches the cloth roof, and the knees still reach over the edge: `tests/travel.tscn -- heads journey roof`
## The driver in the middle, behind the horse. All others on the side of the bed, their legs over its edge (Hassan, 2026-12-29: "the player driver to be in the
## middle when he drives, and the others sit like the green guy")
const SEAT := [[Vector3(BENCH_X, BENCH, 0.0), -90.0], [Vector3(0.62, 1.0, SIT), 180.0], [Vector3(0.0, 1.0, SIT), 180.0], [Vector3(-0.62, 1.0, SIT), 180.0]]
const COMES := [Vector3(-OpenCart.HALF.x - 4.6, 0, 1.9), Vector3(1.2, 0, 2.3), Vector3(OpenCart.HALF.x + 3.3, 0, 2.3)]      # how the horse walks round the cart until it is before the shafts
const BACK := 1.75               # so far before them it turns round, and then it steps back in between
const STEPS_BACK := 1.4          # metres a second

const GRAIN := 0.1
const SOFT := 14                 # so many grains to both sides are mixed

static var moving := false

var journey: Journey
var cart: OpenCart
var wood: Planks
var poles: FoldTripod            # these two one takes in one's hands: each says itself where it is
var pot: Hung
var packing := false             # what the sign on the cart says, see sign.gd. true ROAD: things can be packed. false CAMP: they can be set up. Nothing else may begin
var board: CampSign
var camp_at := Vector2.INF       # where the poles stand when that is not in the camp
var horse: Horse
var way: TravelWay               # null: there is nowhere to go yet
var place: String:                # "camp" while it stands in its place there, or "road"
	get: return "camp" if home() else "road"
var coach := Coachman.new()
var s := START                   # how far the cart is, metres
var v := 0.0
var _push := 0.0                 # how fast v changes now
var _seen_v := 0.0               # the speed the cart leans by, where only the driver's news say it
var gait := 0                    # what the driver wants: 0 to stand, 1 to go, 2 to gallop, -1 to go back
var shaft := 0.0                 # how far somebody has lifted the shafts to the horse, 1: up there
var hitched := false             # the horse is in its harness
var reins := false               # and the reins lie on the bench, or a driver has them
var coil_of := 0                 # who has just taken the coiled reins off its collar
var seats := {}                  # who -> number of the seat
var _come := {}                  # who -> {t, from}
var _bench: Node3D
var _lifted := 0.0               # seconds since somebody last lifted the shafts
var _gap := 0.0                  # how far the horse still has to step back
var _spread_t := 0.0             # seconds since somebody last opened the poles
var _outlines := {}              # [thing, place] -> what it looks like there, to see through
var _shown := {}                 # and which of them were asked for in which picture, see shows()
var _glass: ShaderMaterial
var _has_reins := 0.0            # 0 they lie on the bench, 1 the driver has picked them up
var harness: Harness             # shafts, chains and reins
var dust: Dust                   # from under hooves and wheels
var _hears := {}                 # horse -> what listens to its hooves
var _rolls := 0.0                # metres until the wheels throw up some more
var _slows := 0.0                # how hard it brakes, 0..1
var _v_was := 0.0
var rolls: RollHome              # the last few metres back into its place, by hand, see roll_home.gd
var train: Train                 # the food cart behind it and the second horse, see train.gd
var _from := Transform3D()       # what `way` was made for: Journey.stand
var tight := 0.0                 # how hard the driver pulls the reins
var _way_of_tables := []         # where the cart's two tables were
var _rolled := false             # the cart is not where it is a kitchen
var _late := false               # what lies on the cart was on the road already when we came
var _fresh := false              # what we just heard is how it is right now
var _pose := Transform3D()
var _leans := Vector2.ZERO       # so far beside the middle of the track the hinge of the shafts is, where the ground is higher on one side
var _fits := Vector2.ZERO        # and so far from the track the horses go there, so that their collars are at the ends of the shafts uphill and downhill too
var _iron: ShaderMaterial
var _tilt := Soft.new(Vector2.ZERO, 1.5, 0.45)            # pitch and roll: it nods when it stops
var _was_yaw := 0.0
var _bend := 0.0                 # so far the shafts are turned away from the cart, to its left
var _knock := Vector2.ZERO
var _told := 0.0
var _off := 0.0                  # how far the host's number is from ours
var _blocks: Array[Vector3] = []
var _held_by := 0                # who had the reins a frame ago
var _still := false
var _wait := 0.0
var _stood := 0.0                # so many seconds already it stands
var _steers := 0.0               # where the driver holds the reins, -1 left, 1 right
var _land := {}                  # how high it is under the wheels, every GRAIN metres of the way
var _clank := 0.0
var _flick := 0.0
var _drove := 0.0                # seconds that you have driven yourself


func _ready() -> void:
	process_priority = -10                                    # before the cooks who sit on it


func _dress() -> void:
	journey = kitchen.get_node("Journey")
	Neighbour.lets_by = _lets_by
	Neighbour.steps_off = _steps_off
	var night: Night = null
	for n in kitchen.get_parent().get_children():
		if n is Clearing:
			night = n.night
	wood = Planks.new(night)
	_iron = Tripod.iron()
	if night:
		night.lit(_iron)
	cart = journey.cart
	_find_way()
	cart.add_to_group("passes")
	var tripod := kitchen.get_node("Tripod") as Tripod
	pot = tripod.pot
	poles = _mine_or_new("travel_poles", FoldTripod.NUMBER) as FoldTripod
	poles.place = poles_at
	pot.chain.visible = false
	pot.chain = poles.hung.get_child(0)
	pot.comes_off(pot_hook)
	for part: String in ["Poles", "Pole_Ends", "Heaps", "Lashing"]:      # from now on the ones one can carry stand there
		(tripod.get_node(part) as Node3D).visible = false
	_build_bench()
	_build_hooks()
	board = CampSign.new(night)
	cart.add_child(board)
	_glass = Grey.ghost().duplicate()
	_glass.set_shader_parameter("want", 1.0)
	for o: Array in [["poles", "stand", FoldTripod.whole(1.0)], ["poles", "cart", FoldTripod.whole(0.0)], ["pot", "chain", pot.skin.mesh], ["pot", "cart", pot.skin.mesh]]:
		var m := MeshInstance3D.new()
		m.name = "Outline_%s_%s" % [o[0], o[1]]
		m.mesh = o[2]
		m.material_override = _glass
		m.layers = 2
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.top_level = true
		m.visible = false
		add_child(m)
		_outlines[[o[0], o[1]]] = m
	horse = (kitchen.get_node("Stable") as Stable).ours
	harness = Harness.new(self, night)
	dust = Dust.new(night)
	add_child(dust)
	train = Train.new()
	train.name = "Train"
	train.kitchen = kitchen
	train.t = self
	add_child(train)
	rolls = RollHome.new()
	rolls.name = "Rolls"
	rolls.kitchen = kitchen
	rolls.t = self
	add_child(rolls)
	_begin()
	_place_all(0.0)
	add_child(harness)


## where the first cart stands in the camp: in the middle, or, once there is a kitchen, beside it as the storage
func base() -> Transform3D:
	return journey.stand * OpenCart.PARKED


func _find_way() -> void:
	_from = journey.stand
	_land.clear()
	way = null
	var at := base()
	way = TravelWay.straight(Vector2(at.origin.x, at.origin.z), Vector2(at.basis.x.x, at.basis.x.z), START, HORSE + 3.0, START)


## Its place in the camp has changed: the way begins there now
func _mind_way() -> void:
	if journey.stand != _from and home():
		_find_way()
		_pose = base()
		_tables(true)


## May things be packed? Not between the day the food cart is paid for and the day it stands
func may_pack() -> bool:
	return journey.kitchen_cart.stage < KitchenComes.PAID or journey.kitchen_cart.stage == KitchenComes.DONE


## a friend who comes late has made it already, from the list of all things
func _mine_or_new(kind: String, number: int) -> Item:
	return kitchen.thing(number) if kitchen.thing(number) else kitchen.make(kind, number, Transform3D(Basis(), Clearing.FIRE + CampFire.LIES))


## A board across, on two beams that come out of the bed. It is always there
func _build_bench() -> void:
	_bench = Node3D.new()
	_bench.name = "Bench"
	wood.box(_bench, Vector3(0.36, 0.04, 1.26), Vector3(BENCH_X, BENCH - 0.02, 0), 0.95)
	for z: float in [-0.44, 0.44]:
		wood.box(_bench, Vector3(1.10, 0.07, 0.06), Vector3(BENCH_X - 0.37, OpenCart.TOP - 0.095, z), 0.60)
		for x: float in [BENCH_X - 0.10, BENCH_X + 0.10]:
			wood.box(_bench, Vector3(0.05, BENCH - OpenCart.TOP + 0.04, 0.05), Vector3(x, (BENCH + OpenCart.TOP) * 0.5 - 0.05, z), 0.62)
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	var bs := CollisionShape3D.new()
	bs.shape = BoxShape3D.new()
	bs.shape.size = Vector3(0.36, 0.06, 1.26)
	bs.position = Vector3(BENCH_X, BENCH - 0.03, 0)
	b.add_child(bs)
	_bench.add_child(b)
	cart.add_child(_bench)


## Iron for what hangs on the cart: two hooks for the poles, one for the pot
func _build_hooks() -> void:
	var r := []
	for x: float in [-0.80, 0.80]:
		var last := Vector3(x, 0.955, -0.055 - OpenCart.HALF.y)
		r.append([Vector3(x, 0.955, -0.02 - OpenCart.HALF.y), last, 0.011])
		for i in 7:                                            # a bow under the bundle
			var a := PI * (0.02 + 0.80 * i / 6.0)
			var p := Vector3(x, LIES.y - 0.118 * sin(a), LIES.z + 0.118 * cos(a))
			r.append([last, p, 0.011])
			last = p
	var h := POT
	r.append([Vector3(h.x, 0.955, 0), Vector3(h.x, h.y + 0.055, 0), 0.009])
	var from := Vector3(h.x, h.y + 0.055, 0)
	for i in 6:                                              # and one for the handle, open to the back
		var a := PI * (0.5 + 1.25 * (i + 1) / 6.0)
		var p := h + Vector3(cos(a) * 0.026, sin(a) * 0.026 + 0.028, 0)
		r.append([from, p, 0.009])
		from = p
	var m := MeshInstance3D.new()
	m.name = "Hooks"
	m.mesh = Pieces.rods(r)
	m.material_override = _iron
	m.layers = 2
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cart.add_child(m)
	_hooks = [m]


var _hooks: Array[Node3D] = []


## everything as it is in a camp nobody has left yet
func _begin() -> void:
	s = START
	v = 0.0
	if way:
		_find_way()
	gait = 0
	shaft = 0.0
	hitched = false
	reins = false
	coil_of = 0
	packing = false
	board.jump(false)
	camp_at = Vector2.INF
	harness.jump()
	_off = 0.0
	_pose = base()
	train.begin()
	rolls.begin()
	as_told(true)


## The fire says how far one is with the first evening (journey/campfire.gd): the poles stand and the pot hangs, or both still lie beside the ring
func as_told(at_first := false) -> void:
	if cart == null or place != "camp" or journey.fire == null or journey.fire.packed:
		return
	if not at_first and stands() == (journey.fire.poles >= 1.0):
		return
	if journey.fire.poles >= 1.0:
		_ever = true
		poles.lay("stand")
		poles.spread = 1.0
		poles.open = 1.0
		poles.global_transform = poles_at("stand")
		pot.top = spot() + Vector3.UP * Tripod.PIVOT
		pot.hang("chain")
	else:
		_ever = false
		var f := Clearing.FIRE
		poles.lay("")
		poles.open = 0.0
		_put_down(poles, Transform3D(Basis(Vector3.UP, 0.15) * Basis(Vector3.RIGHT, PI * 0.5), f + CampFire.LIES + Vector3(0, 0.03, -1.15)))
		pot.hang("")
		_put_down(pot, Transform3D(Basis(Vector3.UP, 0.5), Vector3(f.x + CampFire.STANDS.x, Clearing.high(Vector2(f.x + CampFire.STANDS.x, f.z + CampFire.STANDS.z)) + 0.01, f.z + CampFire.STANDS.z)))


func _put_down(it: Item, at: Transform3D) -> void:
	it.global_transform = at
	it.home = at
	it.hear(at, Vector3.ZERO)
	it.reset_physics_interpolation()
	it.quiet = 0.0


var _ever := false               # the pot has hung over the fire here


func _undress() -> void:
	Neighbour.lets_by = Callable()
	Neighbour.steps_off = Callable()
	_everybody_down()
	moving = false
	for b in _blocks:
		kitchen.blocks.erase(b)
	_blocks.clear()
	_tables(true)
	var tripod := kitchen.get_node_or_null("Tripod") as Tripod
	if tripod:
		if is_instance_valid(pot):
			pot.chain = tripod.get_node("Chain")
			pot.chain.visible = true
			pot.top = tripod.position + Vector3(0, Tripod.PIVOT, 0)
			pot.comes_off(Callable())
		for part: String in ["Poles", "Pole_Ends", "Heaps", "Lashing"]:
			(tripod.get_node(part) as Node3D).visible = true
	if is_instance_valid(horse):
		_horse_home()
		horse.reset_physics_interpolation()
	kitchen.remove_item(FoldTripod.NUMBER)
	if is_instance_valid(train):
		train.over()
	for h: Variant in _hears:
		if is_instance_valid(h):
			(h as Horse).stepped.disconnect(_hears[h])
	_hears.clear()
	for n: Node in [_bench, board, harness, dust, train, rolls] + _hooks + _outlines.values():
		if is_instance_valid(n):
			n.queue_free()
	_hooks.clear()
	_outlines.clear()
	cart = null
	board = null
	train = null
	rolls = null
	journey = null


## is the cart where it is a kitchen?
func home() -> bool:
	return way == null or s <= START + 0.0005


## it has come back and stands where it stood
func is_home() -> void:
	s = START
	v = 0.0
	_push = 0.0
	_off = 0.0
	packing = false
	camp_at = Vector2.INF
	_find_way()
	_pose = base()


## the tripod stands, open
func stands() -> bool:
	return cart != null and poles.where == "stand" and poles.spread >= 1.0


## everything is on its hook: the horse comes
func loaded() -> bool:
	return poles.where == "cart" and pot.where == "cart"


## the journey begins and ends without asking us
func _look_up() -> bool:
	if Journey.on:
		var j := kitchen.get_node("Journey") as Journey
		if cart != null and not is_instance_valid(cart) or cart != null and (j.cart != cart or not is_instance_valid(poles) or not is_instance_valid(pot)):
			_undress()
		if cart == null and j.cart and kitchen.get_node_or_null("Stable") and _the_pot():
			_dress()
	elif cart != null:
		_undress()
	return cart != null


## the one that hangs over the fire, or null. Never as a Hung: one that has been taken away is no Hung any more
func _the_pot() -> Variant:
	var t := kitchen.get_node_or_null("Tripod") as Tripod
	return t.pot if t and is_instance_valid(t.pot) else null


# ------------------------------------------------------------ the horse

## Where a horse stands before the cart, and which way it looks. `n`: which of them, see Train.beside: alone it is in the middle, two stand left and right of it.
## The rail they pull at turns with them (journey/open_cart.gd), so they are side by side in every bend
func _harness_at(more := 0.0, n := 0) -> Array:
	if way == null:
		return [base() * Vector3(HORSE + more, 0, 0), -PI / 2]
	var p := way.at(s + HORSE + more)
	var yaw := _horse_yaw(s)
	return [Vector3(p.x + _fits.x, 0, p.y + _fits.y) + Basis(Vector3.UP, yaw).x * train.beside(n, more), yaw]


## It looks where the shafts look: from their hinge to its middle, so it never stands askew between them. On the side of a hill the cart leans, and the hinge with it
func _horse_yaw(far: float) -> float:
	var a := way.at(far + OpenCart.AXLES)
	var b := way.at(far - OpenCart.AXLES)
	var d := way.at(far + HORSE) - ((a + b) * 0.5 + (a - b).normalized() * OpenCart.HALF.x + _leans)
	return Horse.yaw_to(Vector3(d.x, 0, d.y))


## The shafts are as long as they are: where the cart or the horse stands on a slope, its middle has to be a little nearer or further than on flat ground.
## How far from its place on the track that is
func _fitting(hinge: Vector3) -> Vector2:
	var p := way.at(s + HORSE)
	var yaw := _horse_yaw(s)
	var d := Vector2(-sin(yaw), -cos(yaw))
	var collar := Vector2(-Harness.TIP.z, Harness.TIP.y)
	var flat := _reach(collar.y - 0.80) - collar.x            # the hinge is 0.80 high
	var loins := horse.bones.rest[horse.bones.at.body]        # a horse leans with the ground about them
	var round_it := Vector2(-loins.z, loins.y)
	var far := 0.0
	for n in train.many():
		var q := p - d.orthogonal() * train.beside(n, 0.0)
		var steep := atan2(Clearing.high(q + d * 0.6) - Clearing.high(q - d * 0.6), 1.2)
		var at := round_it + (collar - round_it).rotated(steep)
		far += (_reach(Clearing.high(q) + at.y - hinge.y) - at.x - flat) / train.many()
	return Vector2(hinge.x, hinge.z) + d * (HORSE - OpenCart.HALF.x + far) - p


static func _reach(up: float) -> float:
	return sqrt(maxf(0.0, Vector2(OpenCart.TIP.x, OpenCart.TIP.y).length_squared() - up * up))


## It comes when all is on the cart, walks round it and steps back between the shafts. If it isn't needed after all it goes back to its place
func _call_horse(come: bool) -> void:
	var stable := kitchen.get_node("Stable") as Stable
	var in_front := harnessed()
	horse.led = Callable()
	horse.supple = 0.14
	stable.goes(horse)
	horse.pace = 4.4 if come else 2.4
	horse.brisk = 2.2 if come else 0.7
	if home() and journey.stand != Transform3D.IDENTITY:     # from beside the kitchen
		_gap = (Train.AHEAD if train.two() or train.pole > 0.0 else BACK) if come else _gap
		var way_ := train.first_walks(come, in_front)
		horse.walk(way_[0], way_[1])
	elif not come and not home():
		horse.walk(_leads_home(horse, Places.at("horse").origin), Places.at("horse").basis.get_euler().y)
	elif come:
		var to := _harness_at(BACK)
		_gap = BACK
		horse.walk(COMES.map(func(p: Vector3) -> Vector3: return p + OpenCart.PARKED.origin) + [to[0]], to[1])
	else:
		var at := Places.at("horse")
		var back := COMES.duplicate()
		back.reverse()
		horse.walk(([Vector3(OpenCart.HALF.x + 4.0, 0, OpenCart.PARKED.origin.z), Vector3(OpenCart.HALF.x + 4.5, 0, 0.9)] if in_front else []) + back + [at.origin], at.basis.get_euler().y)
	_calls = 1 if come else -1


## From somewhere near the camp a horse goes out of the shafts and then the shortest way to its place that has room for it
func _leads_home(h: Horse, to: Vector3) -> Array:
	var from := h.position
	var out := from - Basis(Vector3.UP, h.yaw).z * 1.5
	var eyes := Coachman.new()
	_around(Vector2(to.x + from.x, to.z + from.z) * 0.5, eyes)
	var cart_ := _pose.affine_inverse()
	var net := AStarGrid2D.new()
	var box := Rect2(Vector2(from.x, from.z), Vector2.ZERO).expand(Vector2(to.x, to.z)).grow(4.0)
	net.region = Rect2i(Vector2i.ZERO, Vector2i((box.size / 0.5).ceil()))
	net.cell_size = Vector2(0.5, 0.5)
	net.offset = box.position
	net.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	net.update()
	var free := func(q: Vector2) -> bool:
		var c := cart_ * Vector3(q.x, 0, q.y)
		return eyes.room(q) > -0.30 and not (absf(c.x) < OpenCart.HALF.x + 0.9 and absf(c.z) < OpenCart.HALF.y + 0.55)
	for x in net.region.size.x:
		for y in net.region.size.y:
			net.set_point_solid(Vector2i(x, y), not free.call(net.get_point_position(Vector2i(x, y))))
	var cell := func(p: Vector3) -> Vector2i: return Vector2i(((Vector2(p.x, p.z) - box.position) / 0.5).round()).clamp(Vector2i.ZERO, net.region.size - Vector2i.ONE)
	for p: Vector3 in [out, to]:
		net.set_point_solid(cell.call(p), false)
	var all := net.get_point_path(cell.call(out), cell.call(to), true)
	var way_: Array = [out]
	var here := Vector2(out.x, out.z)
	var i := 0
	while i < all.size():                                     # straight on as far as there is room
		var far := i
		for k in range(i + 1, all.size()):
			var n := ceili(here.distance_to(all[k]) / 0.4)
			if range(1, n).all(func(m: int) -> bool: return free.call(here.lerp(all[k], m / float(n)))):
				far = k
		here = all[far]
		way_.append(Vector3(here.x, 0, here.y))
		i = far + 1
	way_.append(to)
	return way_


var _calls := 0                  # it is on its way: 1 to the cart, -1 home


## it stands between the shafts, or steps in there
func harnessed() -> bool:
	return horse != null and horse.led.is_valid() and horse.led.get_object() == self        # (or somebody rides it, see ride/ride.gd)


## it stands there and waits for its harness
func ready_for_it() -> bool:
	return harnessed() and _gap <= 0.0


## `gap`: so far before its place it still waits
func _harness(at_once := false, gap := 0.0) -> void:
	(kitchen.get_node("Stable") as Stable).goes(horse)
	if at_once:
		_gap = gap
		var to := _harness_at(gap)
		horse.stand_at(to[0], to[1])
	horse.led = _lead
	horse.pace = 1.25
	horse.brisk = 0.7
	_calls = 0
	_step_v = 0.0
	if not horse.is_in_group("passes"):
		horse.add_to_group("passes")


func _horse_home() -> void:
	var stable := kitchen.get_node("Stable") as Stable
	horse.led = Callable()
	horse.supple = 0.14
	horse.pace = 1.25
	horse.brisk = 0.7
	horse.remove_from_group("passes")
	_calls = 0
	_gap = 0.0
	var at := Places.at("horse")
	stable.goes(horse)
	horse.stand_at(at.origin, at.basis.get_euler().y)
	stable.stays(horse)


func _mind_horse(dt: float) -> void:
	var on_it := int(poles.where == "cart") + int(pot.where == "cart")
	_begun = maxf(0.0, _begun - dt)
	var needs := way != null and not _horse_is_out() and (may_pack() or not home()) and not rolls.on and (on_it > 0 and packing or _begun > 0.0 or hitched or train.tied or not home())      # you begin to pack, and it sees that you are leaving: it is there when you are done
	wanted = needs
	if wanted and not harnessed() and _calls != 1:
		_call_horse(true)
	elif not wanted and _calls != -1 and (harnessed() or _calls == 1) and train.first_may_go():
		_call_horse(false)
	if _calls != 0 and not horse.walking():
		if _calls == 1:
			_harness()
		else:
			_horse_home()
	var to := train.first_goal(dt)
	if harnessed() and (_gap > 0.0 or to > 0.0):
		var was := _gap
		var on := Train.steps(_gap, _step_v, to, Train.STEPS if train.two() else STEPS_BACK, dt)
		_gap = on[0]
		_step_v = on[1]
		if _gap <= 0.0 and was > 0.0:
			horse.nod()
			Sfx.play("snort", horse.global_position + Vector3.UP * 1.4, 0.5)


var _step_v := 0.0               # how fast `_gap` changes: less than nothing, it steps back to the cart
var _begun := 0.0                # seconds left in which it believes that somebody is packing
var wanted := false              # something is on the cart: the horses come


# ------------------------------------------------------------ where poles and pot belong

## The poles at one of their places. `where`: "cart" or "stand"
func poles_at(where: String) -> Transform3D:
	if where == "cart":
		var back := poles.turn < 1.0                            # its top is to the back, or, if somebody brought it like that, to the front
		return cart.global_transform * Transform3D(Basis(Vector3.BACK, PI * (0.5 if back else -0.5)) * Basis(Vector3.UP, 0.4), LIES * Vector3(1 if back else -1, 1, 1))
	return Transform3D(yard().basis, spot() + Vector3.UP * FoldTripod.over(poles.open))


## Where the tripod stands, and its z is where the gap between its legs looks: to the cart, as in the camp
func yard() -> Transform3D:
	if home():
		return Transform3D(OpenCart.PARKED.basis, Clearing.FIRE)
	var p := spot()
	var d := _pose.origin - p
	return Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), p)


## where one looks to mean the empty hook for this one: [from, to], or [] if it has one already
func hook_line(it: Item) -> Array:
	if it.where == "cart":
		return []
	var at := cart.global_transform
	return [at * (POT + Vector3(0, -0.45, 0)), at * (POT + Vector3(0, 0.08, 0))] if it == pot else [at * Vector3(-0.85, LIES.y, LIES.z), at * Vector3(0.85, LIES.y, LIES.z)]


## the hook under the back board: seen from there the handle lies across the cart
func pot_hook() -> Transform3D:
	return cart.global_transform * Transform3D(Basis(Vector3.UP, PI * 0.5), POT)


## how the pot hangs at one of its places. `turn`: as the hands bring it
func pot_at(where: String, turn := 0.0) -> Transform3D:
	if where == "cart":
		var at := pot_hook()
		return Transform3D(Basis(Vector3.UP, at.basis.get_euler().y + turn), at.origin - Vector3.UP * Hung.BAIL)
	return Transform3D(Basis(Vector3.UP, turn), spot() + Vector3.UP * (Tripod.PIVOT - Hung.LONG))


## may this one go there now?
func fits_there(it: Item, where: String) -> bool:
	if cart == null or moving or gait > 0:
		return false
	match [it.kind, where]:
		["travel_poles", "stand"]:
			return stands_here()
		["travel_poles", "cart"], ["cauldron", "cart"]:
			return may_pack()
		["cauldron", "chain"]:
			return stands()
	return false


func _may_lay(_who: int, id: int, where: String, _turn: float, _at: Vector2) -> bool:
	var it := kitchen.thing(id)
	return it != null and it.holders.is_empty() and fits_there(it, where)


func _may_means(_who: int, _packs: bool) -> bool:
	return cart != null


## somebody really packs, or sets up
func _do_means(_who: int, packs: bool) -> void:
	_begun = 5.0 if packs else 0.0


## Something isn't where it is in a camp: there is something to set up
func something_away() -> bool:
	return not stands() or pot.where != "chain" or not home() or hitched or train.two()


## why the sign can't be turned now, in a few words. "": it can
func sign_waits() -> String:
	return "" if packing else "Fetch the horse first" if _horse_is_out() else "First put the new cart in its place" if not may_pack() else "Roll the cart to its place first" if rolls.on else "First set up this camp" if not _ever and home() else ""


## somebody rides it, or left it somewhere
func _horse_is_out() -> bool:
	var r := kitchen.get_node_or_null("Ride") as Ride
	return r != null and r.away()


func _may_sign(_who: int, road: bool) -> bool:
	return cart != null and (not road or sign_waits() == "")


## the sign has been turned over. Who just began to pack has stopped
func _do_sign(_who: int, road: bool) -> void:
	if cart == null:
		return
	packing = road
	board.says(road)
	if not road:
		_begun = 0.0


## it has come to its place, out of somebody's hands
func _do_lay(_who: int, id: int, where: String, turn: float, at: Vector2) -> void:
	var it := kitchen.thing(id)
	if cart == null or it == null or it.holders:
		return
	if it == pot:
		pot.hang(where, turn)
		pot.nudge(Vector2(0.10, 0.04))
		pot._nod.speed = Vector2(0.30, 0.12)
		Sfx.play("bail", it.global_position + Vector3.UP * 0.6, 1.0)
		if where == "cart":
			_tilt.speed += Vector2(-0.16, 0.0)                   # its weight pulls the back down
			Sfx.play("creak", it.global_position + Vector3.UP * 0.7, 0.4)
		elif home():
			_ever = true
	elif it == poles:
		camp_at = at if where == "stand" and not home() and at.is_finite() else Vector2.INF
		poles.lay(where, turn)
		_spread_t = 0.0
		if where == "cart":
			_tilt.speed += Vector2(0.0, -0.18)
			Sfx.play("wood_knock", it.global_transform * Vector3(0, 1.2, 0), 0.9, 0.85)
			Sfx.play("wood", it.global_transform * Vector3(0, 0.6, 0), 0.6)


## Show where this one goes. Ask for it in every picture: whoever packs or sets up does, see tripod_job.gd
func shows(it: Item, where: String) -> void:
	_shown[["poles" if it == poles else "pot", where]] = Engine.get_process_frames()


## The poles have an outline over the first fire already, before anybody takes them, and wherever the cart has stopped and somebody got off
func _outline() -> void:
	_glass.set_shader_parameter("want", 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.005))
	var next := train and train.roll and (train.roll.on or train.roll.plan and train.roll.goal() != 0)      # the food cart comes first, that has its own
	for key: Array in _outlines:
		var m: MeshInstance3D = _outlines[key]
		var it: Item = poles if key[0] == "poles" else pot
		var first: bool = key == ["poles", "stand"] and (not _ever and it.where == "" and home() or it.where == "cart" and not next and not moving and gait == 0 and not seats.values().has(0))
		m.visible = it.where != key[1] and (key[1] == "cart") == packing and (first and stands_here() or Engine.get_process_frames() - int(_shown.get(key, -9)) < 3)
		if not m.visible:
			continue
		if it == pot:
			m.global_transform = pot_at(key[1])
		else:
			m.global_transform = poles_at("cart") if key[1] == "cart" else Transform3D(poles_at("stand").basis, spot())
			var slope := FoldTripod.under(m.global_transform)
			if key[1] == "stand" and not slope.is_equal_approx(_outline_on):      # each foot on the ground there
				_outline_on = slope
				m.mesh = FoldTripod.whole(1.0, slope)


# ------------------------------------------------------------ the fire

func _mind_fire(dt: float) -> void:
	var fire := journey.fire
	if fire == null:
		return
	pot.top = poles.pivot()
	var way := yard().basis.x
	pot.square = atan2(-way.z, way.x)                         # its handle from pole to pole, as in the camp. By the poles, not by the cart: that may be parked sideways
	var up_here := stands() and home() and poles.open >= 1.0
	fire.gear(up_here, up_here and pot.where == "chain", _ever and not (up_here and pot.where == "chain"))
	if pot.where != "chain":                                 # nothing runs over on the way
		(kitchen.get_node("Liquids") as Liquids).calm(pot, 0.5)
	# let go halfway, they go on by themselves: they are too heavy to stand like that
	_spread_t += dt
	if poles.where == "stand" and poles.spread < 1.0 and _spread_t > 0.5:
		poles.spread = minf(1.0, poles.spread + dt * 2.2)
		if poles.spread >= 1.0:
			_feet_down()


## can the tripod stand here? In the camp not before there is a fire
func stands_here() -> bool:
	return journey != null and journey.fire != null and not rolls.on and rolls.plan == null and (journey.fire.burns if home() else poles.where == "stand" or _free_place().is_finite())


func _feet_down() -> void:
	Sfx.play("thud", spot(), 1.0)
	Sfx.play("rope", spot() + Vector3.UP * 1.9, 0.5)
	pot._free.speed += Vector2(0.5, 0.2)


## The tripod is folded, or the carts are away: whoever still waits for food goes on along the road, see Guests.goes_on(). With only the pot on the cart one may still
## change one's mind: a single click does that
func breaks_up() -> bool:
	return cart != null and way != null and _ever and (not home() or hitched or train.two() or packing and poles.where != "stand")


## and as soon as somebody holds the button for it nobody new sets off
func begins_to() -> bool:
	return _begun > 0.0 or breaks_up()


## nobody needs the counter any more: they are gone, or on their way
func nobody_eats() -> bool:
	return who_is_left() == ""


## who still does, in a few words
func who_is_left() -> String:
	var g := kitchen.get_node_or_null("Guests") as Guests
	return "" if g == null or g.nobody_left() else "Somebody is still bringing something" if g.who.values().any(func(o: Traveler) -> bool: return o.gift != "") else "Somebody is still eating"


## the counter with its slips and bowls goes along now, or doesn't it: the kitchen may stay at home
func takes_counter() -> bool:
	return not train.there() or train.two()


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
		for t: Table in [journey.kitchen_cart._store if journey.stand != Transform3D.IDENTITY else kitchen.tables[0], journey._tail]:
			_way_of_tables.append([t, t.at])
			t.at = Vector2(900, 900)


# ------------------------------------------------------------ driving

func ready_to_go() -> bool:
	return way != null and holds_us() == ""


## why the horse can't go yet, in a few words. "": it can
func holds_us() -> String:
	return "Roll the cart to its place first" if rolls.on else "Turn the sign on the cart to ROAD first" if not packing and not loaded() else "Pack the tripod first" if not loaded() else who_is_left() if home() and takes_counter() and not nobody_eats() else train.holds_us() if train.two() else "Harness the horse first" if not (hitched and reins and ready_for_it()) else ""


## what is still to be done until they can go, or until the camp stands at a new place: the row at the top, see ui/steps.gd
func steps() -> Array:
	if cart == null or journey == null or way == null or moving or rolls.on:
		return []
	var both := train.two()
	var on_it := [float(pot.where == "cart"), float(poles.where == "cart")]
	var roof: Dictionary = {of = "road", at = 25, mark = "roof", part = 1.0 - train.cart().high} if both else {}
	if both and not home():                                   # the first cart stands out there, and the kitchen still has to come
		return [] if train.hooked or train.cart().high > 0.0 or seats.values().has(0) else [{of = "road", at = 40, mark = "wheel", part = 0.9 * train.roll.part()}]
	if packing:
		var ready := 1.0 if ready_to_go() else (train.piece(0) + train.piece(1) + train.piece(2) + train.piece(3)) * 0.25 if both else 0.3 * float(hitched) + 0.6 * float(hitched and reins)
		return [{of = "road", at = 10, mark = "pot", part = on_it[0]}, {of = "road", at = 20, mark = "poles", part = on_it[1]}] + ([roof] if both else []) + [{of = "road", at = 30, mark = "strap", part = ready}]
	if seats.values().has(0) or home() and not journey.fire.packed:      # there the first fire has its own row, see journey.gd
		return []
	return ([{of = "camp", at = 30, mark = "roof", part = train.cart().high}] if both else []) + [{of = "camp", at = 40, mark = "poles", part = poles.open if poles.where == "stand" else 0.0}, {of = "camp", at = 50, mark = "pot", part = float(pot.where == "chain")}]


var _told_why := -9.0

## the driver pulls at the reins, but something is not done yet
func _says_why() -> void:
	var now := Time.get_ticks_msec() * 0.001
	if now - _told_why > 5.0:
		_told_why = now
		kitchen.say(holds_us() + ".", 3.0)


func driver() -> int:
	for who: int in seats:
		if seats[who] == 0:
			return who
	return 0


## the horse: exactly where the way is, or beside it when there are two
func _lead(_dt: float) -> void:
	var to := _harness_at(_gap)
	horse.speed = v if _gap <= 0.0 else _step_v
	horse.supple = 0.14 if train.paired() else 0.04           # alone it goes between the shafts, and they are at its flanks
	horse._turning = angle_difference(_horse_yaw(s), _horse_yaw(s + v * 0.2)) / 0.2 if v > 0.05 else 0.0
	horse.yaw = to[1]
	horse.position.x = to[0].x
	horse.position.z = to[0].z


func _process(dt: float) -> void:
	if not _look_up():
		return
	if _fresh:                                                # the first time after the news: exactly as it was told
		_fresh = false
	elif way:
		_drive(dt)
		rolls.goes(dt)
	_mind_way()
	_mind_horse(dt)
	_mind_shafts(dt)
	_place_all(dt)
	rolls.looks_for_it()
	train.follows(dt)
	_mind_fire(dt)
	_outline()
	_look_after(dt)
	_sounds(dt)
	board.goes(dt, v)
	_stand_in_the_way()


## Whose machine moves it: the driver's, and the host's while nobody drives
func _leads() -> bool:
	var who := driver()
	return who == kitchen.me() or who == 0 and kitchen.host()


## you would like to go on, and something is in the way
func stuck() -> bool:
	return _stuck > 0.6


var _stuck := 0.0


func _drive(dt: float) -> void:
	if rolls.on:                                              # it is moved by hand
		v = 0.0
		moving = false
		return
	if not _leads():
		_goes_along(dt)
		return
	var c := kitchen.my_cook()
	var keys := Vector2.ZERO
	var fast := false
	if driver() == kitchen.me() and kitchen.flat and _come.get(driver(), {t = 0.0}).t > DOWN * 0.9:
		if ready_to_go():
			keys = kitchen.flat.walk
			fast = kitchen.flat.sprint
		elif kitchen.flat.walk.y < -0.3:
			_says_why()
	_stood = _stood + dt if absf(v) < 0.03 else 0.0
	var to := 0
	var want := 0.0
	if keys.y < -0.3:
		to = 2 if fast else 1
		want = GALLOP if fast else TROT * minf(1.0, -keys.y * 1.1)
	elif keys.y > 0.3:
		if v < 0.03 and (_stood > 0.18 or v < 0.0):
			to = -1
			want = -BACKS
	elif absf(keys.x) > 0.3:
		to = 1
		want = TURNS
	_steers = lerpf(_steers, keys.x, 1.0 - exp(-9.0 * dt))
	if to != gait:
		act("rein", [to])
	if to != 0 and not packing:                               # off again, before anything was set up: the driver turns the sign as the cart starts
		act("sign", [true])
	if to > 0 and v > 1.0:                                    # you know how it goes: the picture of the keys may leave
		_drove += dt
		if _drove > 3.0:
			kitchen.flat.done["reins"] = true
	if to > 0 and absf(v) < 0.06 and coach.free < 0.5:        # there is no way on: the keys come up again and show how to get away from there
		_stuck = minf(_stuck + dt, 1.0)
	elif v < -0.6 or v > 1.0:
		_stuck = 0.0
	var brake := STOP
	var who := _someone_ahead() if v > 0.0 or want > 0.0 else INF
	if who < INF and _wait < 6.0:                             # it waits until they are out of its way, a step before them
		want = minf(want, 0.0)
		brake = clampf(v * v / maxf(0.4, 2.0 * (who - 2.0)), STOP, Coachman.SHIES * 0.7)
		_wait += dt
	else:
		_wait = maxf(0.0, _wait - dt * 0.5)
	if want > 0.0:
		_around()
		if v >= 0.0:
			if coach.take(way, s + HORSE):
				_changed()
			var most := coach.steer(keys.x, v, dt)
			if most < want:
				want = most
				brake = clampf(v * v / maxf(0.1, 2.0 * coach.free), Coachman.BRAKES * 1.4, Coachman.SHIES)
				v = minf(v, sqrt(2.0 * Coachman.SHIES * maxf(0.0, coach.free - 0.02)))
	elif keys.y > 0.3:
		brake = maxf(brake, BRAKE)
	elif v > 0.0:                                             # it rolls out, and can still be steered
		if coach.take(way, s + HORSE):
			_changed()
		coach.steer(keys.x, v, dt)
	var was := v
	_push += ((want - v) * EAGER * EAGER - 2.0 * EAGER * _push) * minf(dt, 0.05)
	_push = clampf(_push, -brake, PUSH if want >= 0.0 else 1.2)
	v += _push * dt
	if was * v < 0.0 or want == 0.0 and absf(v) < 0.05:       # it stands before it goes the other way
		v = 0.0
		_push = 0.0
	if v > 0.0:
		coach.grow(v * dt)
	s += v * dt
	if v < 0.0 and s <= _first():                             # further back it has never been
		s = _first()
		v = 0.0
		_push = 0.0
	moving = absf(v) > 0.02
	_seen_v = v
	_told += dt
	if kitchen.linked() and multiplayer.get_peers():
		if moving and _told > TELL:
			_told = 0.0
			var last := way.tell(coach.l - 11.0)
			_where.rpc(s, v, last[0], last[1])
		elif not moving and was != 0.0:                          # it stands: here, for everybody
			var last := way.tell(coach.l - 30.0)
			_stands.rpc(s, last[0], last[1])


## so far back it can go: its place in the camp, or the oldest piece of its track that is still known
func _first() -> float:
	return START + train.longer() if way.base <= 0.001 else way.base + 4.0 + train.longer()


## on every other machine it goes where the driver's news say, softly
func _goes_along(dt: float) -> void:
	s += v * dt
	var e := _off * (1.0 - exp(-6.0 * dt))
	s += e
	_off -= e
	moving = absf(v) > 0.02
	if not moving:
		v = 0.0
	_push = clampf((v - _seen_v) * 5.0, -Coachman.SHIES, PUSH)      # it leans here as it does for the driver, and stands straight in the end
	_seen_v += (v - _seen_v) * (1.0 - exp(-5.0 * dt))
	coach.sharp = Coachman.TWO if _long() else Coachman.SHARP
	_steers = lerpf(_steers, clampf(way.bend(s + HORSE) / coach.sharpest(v), -1.0, 1.0), 1.0 - exp(-6.0 * dt))


@rpc("any_peer", "unreliable_ordered")
func _where(far: float, fast: float, first: int, points: PackedVector2Array) -> void:
	if cart == null or way == null or multiplayer.get_remote_sender_id() != driver() or not is_finite(far) or not is_finite(fast):
		return
	match way.hear(first, points):
		0:                                                      # a piece of it was lost
			_ask_way.rpc_id(driver())
			return
		2:
			_changed()
	_heard(far + fast * 0.05, fast)


@rpc("any_peer", "reliable")
func _stands(far: float, first: int, points: PackedVector2Array) -> void:
	if cart == null or way == null or not is_finite(far) or not multiplayer.get_remote_sender_id() in [driver(), 1]:
		return
	if way.hear(first, points) == 0:
		_ask_way.rpc_id(multiplayer.get_remote_sender_id())
		return
	_changed()
	_heard(far, 0.0)


@rpc("any_peer", "reliable")
func _ask_way() -> void:
	if cart and way:
		_whole_way.rpc_id(multiplayer.get_remote_sender_id(), s, v, way.base, way.line)


@rpc("any_peer", "reliable")
func _whole_way(far: float, fast: float, from: float, points: PackedVector2Array) -> void:
	if cart == null or way == null or points.size() < 2 or not is_finite(far):
		return
	way.base = from
	way.line = points
	_changed()
	_heard(far, fast)


func _heard(far: float, fast: float) -> void:
	_off = far - s
	v = fast
	if absf(_off) > 6.0:
		s = far
		_off = 0.0


## The line goes another way than it did: what was looked up about the land there is wrong
func _changed() -> void:
	_land.clear()
	train.changed()


## two horses, two carts
func _long() -> bool:
	return train.hooked or train.paired()


## What stands around and isn't of the land: stations, crates, and whatever else a cook can't walk through
func _around(from := coach.p if coach.way == way else way.at(s + HORSE), into := coach) -> void:
	into.others.clear()
	for b in kitchen.blocks:
		if not b in _blocks and not b in train.horse_blocks and not (train.hooked and b in train._blocks) and from.distance_squared_to(Vector2(b.x, b.y)) < 200.0:
			into.others.append(b)
	if into == coach:                                         # who stands beside the road, also: one drives round them. Who walks waits, or the horses do
		for o in Villager.everybody:
			if o.visible and o.speed < 0.15 and from.distance_squared_to(Vector2(o.spot.x, o.spot.z)) < 200.0:
				into.others.append(Vector3(o.spot.x, o.spot.z, 0.34))
	into.wide = 0.10 if _long() else 0.0                      # two of them, and the straw
	into.sharp = Coachman.TWO if _long() else Coachman.SHARP
	into.tables.clear()
	for t in kitchen.tables:
		if from.distance_squared_to(t.at) < 200.0:
			into.tables.append(t)


## Is somebody at `q` where horses and carts are or will be in the next few seconds?
func _in_its_way(q: Vector2) -> bool:
	return _beside_it(q) < _strip()


## how far that is from the line they go along in the next few seconds. INF: they are past, or far away
func _beside_it(q: Vector2) -> float:
	var from := s - OpenCart.HALF.x - 1.1 - train.longer()
	var to := s + HORSE + 1.7 + clampf(v * 2.5, 0.0, 11.0)
	var least := INF
	while from < to:
		least = minf(least, q.distance_squared_to(way.at(from)))
		from += 0.5
	return sqrt(least) if least < 25.0 else INF


## half of the strip they need, with somebody's shoulders beside it: the second horse and the straw reach further out than the first cart
func _strip() -> float:
	return 1.5 if train.two() and train.hooked else 1.15


## Whoever of the village is about to step in front of the cart or into its side waits
func _lets_by(who: Neighbour) -> bool:
	if not _comes_near(who):
		return false
	var here := _beside_it(Vector2(who.spot.x, who.spot.z))
	var least := minf(_strip(), here - 0.04)                  # whoever stands close beside the road already lets them by there, and comes no nearer
	if here < 1.0:                                            # right before them: then rather quickly out of the way
		return false
	var d := who._gone
	var far := minf(d + 1.0 + who.speed * who.speed * 0.2, who._way.get_baked_length())
	while d < far:
		d = minf(d + 0.3, far)
		var p := who._way.sample_baked(d)
		if _beside_it(Vector2(p.x, p.z)) < least:
			return true
	return false


## Who already walks along there steps to the edge, on the side where it is nearer (see Neighbour.steps_off). Who only crosses walks on, and the horses wait
func _steps_off(who: Neighbour) -> float:
	if not _comes_near(who):
		return 0.0
	var d := minf(who._gone + Neighbour.STEP, who._way.get_baked_length())
	var p := who._way.sample_baked(d)
	var q := Vector2(p.x, p.z)
	if not _in_its_way(q) or not _in_its_way(Vector2(who.spot.x, who.spot.z)):
		return 0.0
	var at := way.near(q, s - 9.0, s + 16.0)
	var along := way.dir(at)
	var h := who._heading(d)
	var goes := Vector2(-sin(h), -cos(h))
	if absf(goes.dot(along)) < 0.6:
		return 0.0
	var left := Vector2(along.y, -along.x)
	var beside := (q - way.at(at)).dot(left)
	var best := 0.0
	for side: float in [1.0, -1.0] if beside >= 0.0 else [-1.0, 1.0]:
		var to := side * (_strip() + 0.2)
		if Clearing.room_at(way.at(at) + left * to) > 0.15:
			best = (to - beside) * signf(left.dot(Vector2(cos(h), -sin(h))))
			break
	return best


func _comes_near(who: Neighbour) -> bool:
	return way != null and not home() and who.spot.distance_squared_to(_pose.origin) < 400.0


## how far before the middle of the horses a cook on foot, a traveler, a child or one of the village is. INF: nobody
func _someone_ahead() -> float:
	var p := way.at(s + HORSE)
	var d := way.dir(s + HORSE)
	var there: Array[Vector2] = []
	for c: Cook in kitchen.cooks.values():
		if not seats.has(c.peer):
			there.append(c.place)
	for o in Villager.everybody:
		if o.visible and o.is_inside_tree():
			var q := Vector2(o.global_position.x, o.global_position.z)
			var goes := Vector2(-sin(o.yaw), -cos(o.yaw)) * o.speed
			there.append_array([q, q + goes * 0.5, q + goes])      # and where they are in a moment: horses see somebody coming from the side
	for n: Node3D in get_tree().get_nodes_in_group("passes"):
		if n != cart and n != horse and not train.has(n):
			there.append(Vector2(n.global_position.x, n.global_position.z))
	var half := 0.75 if train.many() == 1 else Train.PAIR + 0.40
	var least := INF
	for q in there:
		var far := (q - p).dot(d)
		if far > 0.6 and far < 3.4 + v and absf((q - p).cross(d)) < half:
			least = minf(least, far)
	return least


func _may_rein(who: int, to: int) -> bool:
	return to >= -1 and to <= 2 and seats.get(who, -1) == 0 and (to == 0 or ready_to_go())


## the driver wants something else of them now, see `gait`
func _do_rein(who: int, to: int) -> void:
	if to > gait and to > 0:
		_flick = 1.0
		harness.flick = 0.0
		Sfx.play("snap", _pose * Vector3(BENCH_X + 0.3, 1.2, 0), 0.5 if to == 1 else 0.8, 0.8)
		if horse and to == 1 and absf(v) < 0.5:
			horse.nod()
	elif to < gait and who and absf(v) > 0.5:
		Sfx.play("leather", _pose * Vector3(BENCH_X, 1.1, 0), 0.4)
	gait = to


# ------------------------------------------------------------ shafts and reins

func _may_lift(_who: int, _much: float) -> bool:
	return ready_for_it() and not hitched and not train.two()


## somebody lifts the shafts to the horse's collar
func _do_lift(_who: int, much: float) -> void:
	if not hitched and is_finite(much):
		shaft = clampf(much, 0.0, 1.0)
		_lifted = 0.0


func _may_hitch(_who: int, done: bool) -> bool:
	return not train.two() and done != hitched and not moving and gait == 0 and (ready_for_it() if done else home())


func _do_hitch(_who: int, done: bool) -> void:
	hitched = done
	if not done:
		reins = false
	shaft = 1.0
	_lifted = 0.0
	Sfx.play("leather", _pose * Vector3(OpenCart.HALF.x + 2.9, 1.1, 0), 0.9)
	Sfx.play("chain", _pose * Vector3(OpenCart.HALF.x + 2.6, 1.0, 0), 0.8, 1.1)
	if horse and done:
		horse.shake()


## nobody holds them: they sink to the ground
func _mind_shafts(dt: float) -> void:
	_lifted += dt
	if rolls.who:
		shaft = move_toward(shaft, RollHome.LIFTED, dt * 2.6)
		_lifted = 0.0
	elif hitched:
		shaft = float(not train.two())                         # with two they are a pole, see train.gd
	elif shaft > 0.0 and _lifted > 0.30:
		shaft = maxf(0.0, shaft - dt * 1.6)
		if shaft == 0.0:
			Sfx.play("wood_knock", _pose * Vector3(OpenCart.HALF.x + 2.9, 0.1, 0), 0.7, 0.8)
	if not harnessed():                                      # it isn't there any more
		hitched = false
		reins = false
	if coil_of and not kitchen.cooks.has(coil_of):
		coil_of = 0


func _may_reins(_who: int, back: bool) -> bool:
	return back != reins and (hitched or train.two() and ready_for_it()) and not moving


func _may_coil(_who: int, takes: bool) -> bool:
	return (hitched or train.two() and ready_for_it()) and not reins and (coil_of == 0 if takes else true)


func _do_coil(who: int, takes: bool) -> void:
	coil_of = who if takes else 0
	if takes:
		Sfx.play("rope", harness.coil(), 0.7)


## the reins fly from its collar to the bench
func _do_reins(_who: int, back: bool) -> void:
	reins = back
	coil_of = 0
	if back:
		Sfx.play("whoosh", horse.global_position + Vector3.UP * 1.3, 0.35, 1.5)
		Sfx.play("leather", _pose * Vector3(BENCH_X, 1.2, 0), 0.6)


func _may_open(_who: int, much: float) -> bool:
	return poles.where == "stand" and much >= 0.0 and much <= 1.0


func _do_open(_who: int, much: float) -> void:
	if poles.where != "stand" or not is_finite(much):
		return
	_spread_t = 0.0
	if much >= 1.0 and poles.spread < 1.0:
		_feet_down()
	elif much < 1.0 and poles.spread >= 1.0:
		Sfx.play("creak", spot() + Vector3.UP, 0.6)
	poles.spread = clampf(much, 0.0, 1.0)


# ------------------------------------------------------------ what one sees

## where the tripod stands, on the ground
func spot() -> Vector3:
	if home():
		return Clearing.FIRE
	var p := camp_at if camp_at.is_finite() else _free_place()
	if not p.is_finite():
		var q := _pose * APART
		p = Vector2(q.x, q.z)
	return Vector3(p.x, Clearing.high(p), p.y)


## The best place for the tripod, with the cart where it is now: at the cooks' side of it as in the camp, or a bit further along, or behind it, and only when all
## that is full at the other side. INF: there is none
func _free_place() -> Vector2:
	if moving or _free_for == s:
		return _free_at
	_free_for = s
	_free_at = Vector2.INF
	_around()
	for p in _places():
		var q3 := _pose * Vector3(p.x, 0, p.y)
		var q := Vector2(q3.x, q3.z)
		if coach.room(q) + Coachman.LOW > 1.75 and _level(q):
			_free_at = q
			break
	return _free_at


static var _tries: Array[Vector2] = []


## where it is looked for, seen from the cart, the best first: the less one has to run with poles and pot the better
static func _places() -> Array[Vector2]:
	if _tries.is_empty():
		for i in range(-13, 8):
			for k in range(-13, 14):
				var p := Vector2(i, k) * 0.5
				if absf(p.y) < 3.7 and (p.x > -4.4 or absf(p.y) > 2.0):      # there is the cart, and the way past it
					continue
				_tries.append(p)
		var cost := func(p: Vector2) -> float:
			return p.distance_to(Vector2(0.4, -2.2)) + p.distance_to(Vector2(-3.0, 0)) + (3.5 if p.y > 0.5 else 0.0) + 0.9 * p.distance_to(Vector2(APART.x, APART.z))
		_tries.sort_custom(func(a: Vector2, b: Vector2) -> bool: return cost.call(a) < cost.call(b))
	return _tries


func _level(q: Vector2) -> bool:
	var h := Clearing.high(q)
	return Clearing.wet(q, h) <= 0.0 and range(8).all(func(i: int) -> bool: return absf(Clearing.high(q + Vector2.from_angle(i * TAU / 8.0) * 1.1) - h) < FoldTripod.STEEP * 0.9)


var _outline_on := Vector3.ZERO
var _free_at := Vector2.INF
var _free_for := -INF


## The land under the four wheels, front left first, as soft as the bed takes it: every bump is spread over almost three metres. Straight from the land the
## seat was thrown about with up to ten metres a second squared
func _ground(far: float) -> PackedFloat32Array:
	var out := PackedFloat32Array([0, 0, 0, 0])
	var all := 0.0
	var mid := roundi(far / GRAIN)
	var soft := lerpf(SOFT, SOFT * 2.8, smoothstep(2.5, GALLOP, absf(v)))      # softer the faster it goes
	for i in range(mid - ceili(soft), mid + ceili(soft) + 1):
		if not _land.has(i):
			var a := way.at(i * GRAIN + OpenCart.AXLES)
			var b := way.at(i * GRAIN - OpenCart.AXLES)
			var side := (a - b).normalized().orthogonal() * -0.74
			_land[i] = [a - side, a + side, b - side, b + side].map(func(p: Vector2) -> float: return Clearing.high(p))
		var u := (i * GRAIN - far) / (soft * GRAIN)
		var w := pow(maxf(0.0, 1.0 - u * u), 2.0)
		all += w
		for n in 4:
			out[n] += _land[i][n] * w
	for n in 4:
		out[n] /= all
	return out


## the same where no way was drawn, as soft, along where it stands
func _ground_under(a: Vector2, b: Vector2, side: Vector2) -> PackedFloat32Array:
	var out := PackedFloat32Array([0, 0, 0, 0])
	var d := (a - b).normalized()
	var all := 0.0
	for i in range(-6, 7):
		var w := pow(1.0 - (i / 7.0) * (i / 7.0), 2.0)
		all += w
		var k := 0
		for p: Vector2 in [a - side, a + side, b - side, b + side]:
			out[k] += Clearing.high(p + d * i * 0.2) * w
			k += 1
	for k in 4:
		out[k] /= all
	return out


func _place_all(dt: float) -> void:
	if way == null:
		_pose = base()
		_leans = Vector2.ZERO
		_fits = Vector2.ZERO
		_bend = 0.0
		_tables(true)
		cart.reset_physics_interpolation()
		return
	var a := way.at(s + OpenCart.AXLES)
	var b := way.at(s - OpenCart.AXLES)
	if rolls.on:
		var p := rolls.pose()
		a = Vector2(p.x, p.y) + Vector2.from_angle(p.z) * OpenCart.AXLES
		b = a - Vector2.from_angle(p.z) * OpenCart.AXLES * 2.0
	var d := (a - b).normalized()
	var side := Vector2(-d.y, d.x) * 0.74
	var h := _ground(s) if not rolls.on else _ground_under(a, b, side)
	var up_front := (h[0] + h[1]) * 0.5
	var up_back := (h[2] + h[3]) * 0.5
	var part := _knock * (1.0 - exp(-7.0 * dt))               # a knock is spread too: it rocks, it doesn't jolt
	_knock -= part
	_tilt.speed += part
	_tilt.follow(Vector2(_push * 0.014, 0.0), dt)
	var t: Vector2 = _tilt.now
	var x := Vector3(d.x * OpenCart.AXLES * 2, up_front - up_back, d.y * OpenCart.AXLES * 2).normalized()
	var z := Vector3(side.x * 2, (h[1] + h[3] - h[0] - h[2]) * 0.5, side.y * 2).normalized()
	var y := z.cross(x).normalized()
	z = x.cross(y)
	_pose = Transform3D(Basis(x, y, z), Vector3((a.x + b.x) * 0.5, (up_front + up_back) * 0.5, (a.y + b.y) * 0.5))
	if rolls.on and rolls.path:                               # and onto it again
		_pose = _pose.interpolate_with(base(), smoothstep(1.2, 0.0, rolls.path.long() - rolls.l))
	if place == "camp" and s < START + 0.8:                     # out of the camp's flat ground softly onto the real one
		_pose = base().interpolate_with(_pose, smoothstep(START, START + 0.8, s))
	var root := _pose * (cart.get_node("Shafts") as Node3D).position
	_leans = Vector2.ZERO if rolls.on else Vector2(root.x, root.z) - (a + b) * 0.5 - d * OpenCart.HALF.x
	_fits = _fits.lerp(Vector2.ZERO if rolls.on or not harnessed() else _fitting(root), 1.0 - exp(-(2.0 + 2.5 * absf(v)) * dt))
	_tables(home())
	if home():
		if _rolled:
			journey.carry(journey.stand)
		_rolled = false
	else:
		_rolled = true
		journey.carry(_pose * Transform3D(Basis(Vector3.BACK, t.x) * Basis(Vector3.RIGHT, t.y), Vector3.ZERO) * OpenCart.PARKED.affine_inverse(), _late)
		_late = false
	var at := [a + side, a - side, b + side, b - side]
	for i in 4:                                                # each wheel goes over its own bumps, the bed floats above them
		var w := cart.wheels[i]
		w.rotation.z = -(s - START + rolls.spun) / OpenCart.WHEEL
		var under := (cart.global_transform * Vector3(w.position.x, 0, w.position.z)).y
		w.position.y = OpenCart.WHEEL + (0.0 if home() else clampf(Clearing.high(at[(i + 1) % 2 + (i / 2) * 2]) - under, -0.05, 0.05))
	# whoever sits on it turns with it and looks where they looked. The driver turns with the horses: they are before them in every bend
	var yaw := atan2(-d.x, -d.y)
	var bend := 0.0 if home() else rolls.bend if rolls.on else angle_difference(yaw, _horse_yaw(s))
	if dt > 0.0:
		var c := kitchen.my_cook()
		if c and seats.has(c.peer) and _mine(c):
			c.yaw += angle_difference(_was_yaw, yaw) + (bend - _bend if seats[c.peer] == 0 else 0.0)
	_was_yaw = yaw
	_bend = bend
	cart.reset_physics_interpolation()


## where a driver has the reins, or where they lie. `side`: 1 right
func rein_end(side: float) -> Vector3:
	var lies := cart.global_transform * rein_lies(side)
	var c: Cook = kitchen.cooks.get(driver())
	if c and _has_reins > 0.0:
		var h := c.hands[0 if side > 0.0 else 1]
		if h.held == null:
			return lies.lerp(h.shown.origin, smoothstep(0.0, 0.25, _has_reins))
	return lies


## on the bench, seen from the cart
static func rein_lies(side: float) -> Vector3:
	return Vector3(BENCH_X + 0.08, BENCH + 0.02, 0.13 * side)


## nobody walks through it, and as it comes it pushes you aside
func _stand_in_the_way() -> void:
	for b in _blocks:
		kitchen.blocks.erase(b)
	_blocks.clear()
	if not home():
		for x: float in [-OpenCart.HALF.x - 0.4, -1.32, -0.66, 0.0, 0.66, 1.32]:
			_block(_pose * Vector3(x, 0, 0), 0.88 if x > -OpenCart.HALF.x else 0.5)
	if harnessed():
		for x: float in [-0.55, 0.05, 0.60]:
			_block(horse.global_transform * Vector3(0, 0, x), 0.46)
	else:                                                     # the bench at the front
		for z: float in [-0.42, 0.0, 0.42]:
			_block(cart.global_transform * Vector3(BENCH_X, 0, z), 0.42)
	if poles.where == "stand" and poles.open > 0.9 and not home():
		for i in 3:
			_block(poles.global_transform * (poles._legs[i].position), 0.16)
	kitchen.blocks.append_array(_blocks)


func _block(p: Vector3, r: float) -> void:
	_blocks.append(Vector3(p.x, p.z, r + 0.0001 * _blocks.size()))       # each its own number, so that nobody else's is taken away


## Dust: a hoof throws up a little, more the faster it goes, and the wheels draw a trail
func _whirl(dt: float) -> void:
	for n in train.many():
		var h := train.horse_of(n)
		if h and not _hears.has(h):
			_hears[h] = func(foot: int, _hard: float) -> void: _hoof(h, foot)
			h.stepped.connect(_hears[h])
	var fast := absf(v)
	_slows = move_toward(_slows, 1.0 if gait == -1 else smoothstep(1.5, 3.5, (_v_was - v) * signf(v) / maxf(dt, 0.001)) if fast > 0.3 else 0.0, dt * 3.5)
	_v_was = v
	if fast < 2.0 or home():
		return
	_rolls -= fast * dt
	if _rolls < 0.0:
		_rolls = randf_range(0.35, 0.7) * lerpf(1.6, 0.8, _slows)
		var side := signf(randf() - 0.5)
		var p := _pose * Vector3(-OpenCart.AXLES - 0.25 if randf() < 0.7 else OpenCart.AXLES - 0.25, 0, side * 0.74)
		_cloud(p, 0.16 + 0.05 * fast + 0.12 * _slows, 0.10 * fast)


func _hoof(h: Horse, foot: int) -> void:
	var fast := absf(h.speed)
	if fast > 1.8 and h.led.is_valid():
		_cloud(h.global_transform * h.bones.sole[foot].origin, 0.10 + 0.035 * fast, 0.12 * fast)


func _cloud(p: Vector3, wide: float, much: float) -> void:
	var q := Vector2(p.x, p.z)
	if Clearing.wet(q, Clearing.high(q)) > 0.0:
		return
	p.y = Clearing.high(q) + 0.02
	dust.puff(p, wide * (0.75 if Stable.on_stones(q) else 1.0), minf(0.75, much) * (0.40 if Stable.on_stones(q) else 1.0))


## how wheels sound here: on earth and stones, or rumbling over the hollow planks of a bridge
static func wheels(key: String, at: Vector3, loud: float) -> void:
	var hollow := VillageBridges.underfoot(Vector2(at.x, at.z)) != ""
	Sfx.hold(key + ("_planks" if hollow else ""), "plank_wheels" if hollow else "barrow_roll", at + Vector3.UP * 0.2, loud, 2.4)


func _sounds(dt: float) -> void:
	_flick = maxf(0.0, _flick - dt * 2.2)
	_whirl(dt)
	if absf(v) < 0.05:
		return
	var much := minf(1.3, absf(v) / TROT)
	wheels("travel_wheels", _pose.origin, 0.35 + 0.55 * much)
	_clank -= dt * absf(v) * 0.6
	if _clank < 0.0:                                         # something on it always knocks a little
		_clank = randf_range(1.8, 5.0)
		_knock += Vector2(randf_range(-0.05, 0.05), randf_range(-0.09, 0.09)) * (0.4 + much)
		Sfx.play(["creak", "wood", "copper", "leather"].pick_random(), _pose * Vector3(randf_range(-1, 1), 0.7, 0), 0.10 + 0.14 * much, 0.9)


# ------------------------------------------------------------ sitting on it

## where one sits, in the world
func seat_at(i: int) -> Transform3D:
	return cart.global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(SEAT[i][1]) + (_bend if i == 0 else 0.0)), SEAT[i][0])


## is this something of the cart?
func is_cart(what: Object) -> bool:
	return what == journey._body or what == _bench.get_child(-1)


## the free seat nearest to this place, or -1
func seat_near(p: Vector3, who := 0) -> int:
	var best := -1
	var least := 0.72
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
	return i >= 0 and i < SEATS and (i == 0 or poles.where != "stand") and not seats.values().has(i) and kitchen.cooks.has(who)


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
	c.steers = false
	c.lap = Callable()
	c.on_log = {}
	if c.local:                                                # down beside it, and the eyes come from where they are
		var was := c.head
		var side := 1.0 if i > 0 or (c.facing() * Vector3.FORWARD).dot(cart.global_basis.z) > -0.1 else -1.0      # the driver to where they look, so on either side of the horse
		var p := at.origin + cart.global_basis.z * side * (0.85 if i > 0 else 1.05)
		c.place = kitchen.room_for(c.place, Vector2(p.x, p.z), Clearing.high(Vector2(p.x, p.z)))
		c.stride.feet = Clearing.high(c.place)
		c.stride.standing = true
		c.stride.v = way.dir(s) * v
		c._bend = was - Vector3(c.place.x, Cook.TALL + c.stride.feet, c.place.y)
		c._bend_v = Vector3.ZERO
		if kitchen.flat:
			kitchen.flat._bend_was = c._bend
			if i == 0 and packing and not home() and (not train.two() or train.hooked) and not kitchen.flat.done.has("sign"):      # until you have turned it yourself
				kitchen.say("Turn the sign on the cart to set up camp.", 4.0)


## how far the look of these hands passes the line from `a` to `b`, metres. What stands before it hides it
static func off(hands: FlatHands, a: Vector3, b: Vector3, most := 7.0) -> float:
	var from := hands.cook.camera.project_ray_origin(hands.at)
	var far := minf(most, from.distance_to(hands._hit.position) + 0.30) if hands._hit else most
	var p := Geometry3D.get_closest_points_between_segments(from, from + hands.cook.camera.project_ray_normal(hands.at) * far, a, b)
	return p[0].distance_to(p[1])


func _mine(c: Cook) -> bool:
	return c.sits.is_valid() and c.sits.get_object() == self


func _look_after(dt: float) -> void:
	var drives: bool = driver() != 0 and reins and _come.has(driver()) and _come[driver()].t > DOWN * 0.7
	_has_reins = move_toward(_has_reins, float(drives), dt / (0.75 if drives else 0.35))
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
		c.lap = rein_place if seats[who] == 0 and reins else Callable()
		c.steers = seats[who] == 0 and (ready_to_go() or absf(v) > 0.02)
		_under(c, who)
		var n: Dictionary = _come[who]
		n.t += dt
		if n.t > DOWN * 0.8 and not n.knocked:
			n.knocked = true
			_tilt.speed += Vector2(0.03 if seats[who] > 0 else -0.10, 0.10 * signf(SEAT[seats[who]][0].z))
			Sfx.play("wood", c.head + Vector3.DOWN * 0.8, 0.6, 0.8)
			Sfx.play("creak", c.head + Vector3.DOWN * 0.8, 0.35)
		if c.local and not c.gets_out.is_valid() and n.t > DOWN and (kitchen.flat == null or c.steers or kitchen.flat.walk.length() < 0.3):
			c.gets_out = func() -> void: act("hop", [])


## Where the driver's hand has the reins, in the world. First it goes down to the bench and picks them up. `side`: 1 right
func rein_place(side: float) -> Transform3D:
	var t := seat_at(0)
	var up := sin(PI * minf(1.0, _flick)) * 0.07
	var pull := maxf(_slows, maxf(0.0, _steers * side) * 0.8)    # both hands come to the belly to brake, the one on that side to turn
	var turned := Basis(Vector3.UP, side * 0.22) * Basis(Vector3.BACK, -side * 1.05)
	var drives := Transform3D(turned, Vector3(side * (0.15 + 0.05 * pull), 0.585 + up + 0.035 * pull, -0.53 - up * 0.4 + 0.15 * pull - 0.05 * maxf(0.0, -_steers * side)))
	var picks := Transform3D(turned, Vector3(side * 0.13, 0.055, -0.08))
	return t * picks.interpolate_with(drives, smoothstep(0.25, 1.0, _has_reins))


func _everybody_down() -> void:
	for who: int in seats:
		var c: Cook = kitchen.cooks.get(who)
		if is_instance_valid(c) and _mine(c):
			c.sits = Callable()
			c.gets_out = Callable()
			c.steers = false
			c.lap = Callable()
			c.on_log = {}
	seats.clear()
	_come.clear()


func _exit_tree() -> void:
	Neighbour.lets_by = Callable()
	Neighbour.steps_off = Callable()
	moving = false
	_everybody_down()
	if is_instance_valid(horse):
		horse.led = Callable()
		horse.supple = 0.14


func pack() -> Dictionary:
	if cart == null:
		return {}
	return {train = train.pack(), rolls = rolls.pack(), seats = seats.duplicate(), s = s, v = v, gait = gait, way = [way.base, way.line.slice(maxi(0, way.line.size() - 400))] if way else [], shaft = shaft, hitched = hitched, reins = reins, ever = _ever, here = harnessed() and _gap <= 0.0, waits = harnessed(), gap = _gap, calls = _calls,
		gear = {poles = [poles.where, poles.turn, poles.spread], pot = [pot.where, pot.turn]}, packing = packing, camp_at = camp_at, lies = journey.lies()}


func unpack(w: Dictionary) -> void:
	if not _look_up() or not w.has("seats") or not w.has("gear"):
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
	for k: String in ["s", "v", "gait", "shaft", "hitched", "reins"]:
		set(k, w[k])
	_ever = w.ever
	packing = w.get("packing", false)
	board.jump(packing)
	camp_at = w.get("camp_at", Vector2.INF)
	_mind_way()
	if journey.stand != _from:                                # told in the middle of the way
		_find_way()
	if way and w.way and w.s > START + 0.0005:
		way.line = w.way[1]
		way.base = w.way[0]
		_changed()
	train.unpack(w.get("train", {}))
	rolls.unpack(w.get("rolls", {}))
	_off = 0.0
	_fresh = true
	_late = not home() and not journey.rolls()
	journey.told = w.get("lies", {}) if _late else {}
	for what: String in w.gear:
		var it: Item = {poles = poles, pot = pot}.get(what)
		var to: Array = w.gear[what]
		if it == null or it.holders:
			continue
		if it == pot:
			pot.hang(to[0], to[1])
		else:
			it.call("lay", to[0], to[1])
	if w.gear.has("poles") and poles.where == "stand":
		poles.spread = w.gear.poles[2]
	poles.open = poles.spread
	coil_of = 0
	if hitched or not home() or w.here:
		if not ready_for_it():
			_harness(true)
	elif w.get("waits", false):                              # it stands a few steps before its place
		if not harnessed():
			_harness(true, w.gap)
	elif harnessed() and w.calls != 1:                       # on its way there it is left alone: it walks by itself for everybody
		_horse_home()
	harness.jump()
