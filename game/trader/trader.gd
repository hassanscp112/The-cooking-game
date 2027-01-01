class_name Trader
extends Neighbour
## The one with the handcart. Comes from the unfinished bridge at the first light, lets the cart down before the grocery and then before the butcher's, and carries
## in one box after the other; what was missing on the shelves flies onto them out of it. Now and then it goes on to the camp and sells from the cart (stand.gd).
## Where it is at which second says way.gd; here is only how that looks. What it wears on its head is the cover of its cart.

const KIND := "trader"
const STRIDE := Carrier.STRIDE                               # metres a second at a pace of 1, measured
const HELD := Vector3(0.0, -0.255, -0.400)                   # a box before its chest, seen from there
const PATIENT := 5.0                                         # seconds it waits for somebody who stands in its way, then it goes on slowly

var rounds: Rounds
var cart := Handcart.new()
var _at := 0.0                                               # so many metres along the way of the day
var _pulls_it := false                                       # its hands are on the shafts
var _carried := -1                                           # the box in its hands
var _held := 0.0                                             # 0: that stands on the cart, 1: before its chest
var _goal := INF                                             # when it has to be where it goes now, in seconds of the day
var _filled := false                                         # what is in that box is on the shelves already
var _blocked := 0.0
var _step0 := 0.0                                            # where on the line this walk began, and where it ends
var _step1 := 0.0
var _long := 1.0


func _init(number_ := 0) -> void:
	super(number_)
	cart.name = "Handcart"


## the first time, and when everything is different: another game, a friend's
func sets_out() -> void:
	if cart.get_parent() == null:
		cart.kitchen = kitchen
		rounds.add_child(cart)
	var l := _line()
	var p := TraderWay.puller(l, 0.0)
	lives_at(Vector3(p.x, 0, p.y), TraderWay.turned(l, 0.0))
	door = home
	door_yaw = home_yaw - PI
	begin()


func _line() -> Dictionary:
	return TraderWay.line(rounds.camp())


## it is on its way or at work, from the first light until it is back at the bridge
func _is_day() -> bool:
	var p := rounds.plan()
	return not p.is_empty() and TraderWay.secs() < p[-1].t1 + 4.0


func begin() -> void:
	inside = not _is_day()
	cart.hides(inside)
	_carried = -1
	_held = 0.0
	if not inside:
		_is_there_already()
	_live()


# ------------------------------------------------------------ where it would be by now

func _is_there_already() -> void:
	var p := rounds.plan()
	var l := _line()
	var secs := TraderWay.secs()
	var i := TraderWay.now(p, secs)
	_at = TraderWay.metres(p, secs)
	_pulls_it = i >= 0 and i < p.size() and p[i].what == "pulls"
	cart.down = 0.0 if _pulls_it else 1.0
	cart.out = i >= 0 and i < p.size() and p[i].what == "sells"
	_carried = -1
	_held = 0.0
	_loads(i)
	_cart_goes()
	var at := TraderWay.puller(l, _at)
	var facing := TraderWay.turned(l, _at)
	if i >= 0 and i < p.size() and p[i].what == "fills":
		var w: Dictionary = p[i]
		var s: Dictionary = TraderWay.stops(w.shop)[w.stop]
		var b := cart.global_transform * Handcart.beside(w.box)
		at = Vector2(b.x, b.z)
		facing = _to_box(w.box)
		if secs > w.out + TraderWay.TAKES and secs < w.t1 - 1.0:
			_carried = w.box
			_held = 1.0
			var far: float = (secs - w.out - TraderWay.TAKES) * TraderWay.WALKS if secs < w.fill else s.far if secs < w.back else s.far - (secs - w.back) * TraderWay.WALKS
			at = _along(s.way, far)
			facing = s.face if far >= s.far else Body.yaw_to(_v(_along(s.way, far + 0.3) - at) * (1.0 if secs < w.back else -1.0))
			_filled = secs >= w.fill
	elif i >= 0 and i < p.size() and p[i].what == "sells":
		var b := cart.global_transform * Stand.KEEPER
		at = Vector2(b.x, b.z)
		facing = Body.yaw_to(cart.global_basis * Stand.LOOKS)
	stand_at(_v(at), facing)
	_hands()


static func _v(p: Vector2) -> Vector3:
	return Vector3(p.x, 0, p.y)


static func _along(way: PackedVector2Array, far: float) -> Vector2:
	for i in range(1, way.size()):
		var d := way[i - 1].distance_to(way[i])
		if far <= d:
			return way[i - 1].lerp(way[i], maxf(far, 0.0) / maxf(d, 0.001))
		far -= d
	return way[-1]


func _to_box(i: int) -> float:
	return Body.yaw_to(cart.global_basis * Vector3(-1.0 if i < 4 else 1.0, 0, 0))


## What is in each box at this point of the day: goods for the shops until they have been brought, then what goes on to the camp
func _loads(now_: int) -> void:
	var p := rounds.plan()
	var l := {}
	for i in p.size():
		if p[i].what == "fills" and (i > now_ or i == now_ and TraderWay.secs() < p[i].fill):
			l[p[i].box] = _goods(p[i].shop, p[i].stop)
	for b in Handcart.BOXES:
		cart.load(b, l.get(b, rounds.goods(b) if rounds.camp() and now_ < p.size() else []))


## three things of those that lie where this box goes
func _goods(shop: String, stop: int) -> Array:
	var s: Stall = rounds.market().stalls.get(shop)
	var out := []
	for place: String in TraderWay.stops(shop)[stop].places:
		var shelf: Shelf = s.at_place(place) if s else null
		if shelf and not shelf.kind in out and Worth.ware(shelf.id).get("cut", false) == false:
			out.append(shelf.kind)
	return out.slice(0, 3)


func _cart_goes() -> void:
	var l := _line()
	cart.goes(TraderWay.axle(l, _at), TraderWay.turned(l, _at))


# ------------------------------------------------------------ every picture

func _process(dt: float) -> void:
	super(dt)
	if inside:
		cart.hides(true)
		return
	cart.hides(not visible)
	if not visible:
		return
	if _pulls_it and walking():
		_at = lerpf(_step0, _step1, clampf(_gone / _long, 0.0, 1.0))
	cart.down = move_toward(cart.down, 0.0 if _pulls_it else 1.0, dt / 0.45)
	_cart_goes()


## with the cart behind it there is no bend round anybody
func _gives_way(dt: float) -> void:
	if not _pulls_it:
		super(dt)


func _at_most(fast: float) -> float:
	fast = super(fast)
	if not _pulls_it or kitchen == null:
		return fast
	var ahead := Body.dir(yaw)
	var on := false
	for c: Cook in kitchen.cooks.values():
		var to := Vector3(c.place.x, 0, c.place.y) - spot
		on = on or to.dot(ahead) > 0.0 and to.dot(ahead) < 1.9 and absf(to.cross(ahead).y) < 0.75
	_blocked = _blocked + get_process_delta_time() if on else maxf(0.0, _blocked - get_process_delta_time() * 0.5)
	return fast if not on else 0.0 if _blocked < PATIENT else minf(fast, 0.35)


func _carry_things() -> void:
	super()
	if _carried < 0:
		return
	var from := cart.global_transform * Handcart.place(_carried)
	var to := global_transform * _before()
	var q := from.interpolate_with(_same_way(to, from), smoothstep(0.0, 1.0, _held))
	q.origin.y += 0.16 * sin(PI * _held)
	cart.boxes[_carried].global_transform = q


## before its chest, its long side across
func _before() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 0.0), by_chest(HELD))


## a box has no front: turned half round it is the same, and nearer
static func _same_way(t: Transform3D, like: Transform3D) -> Transform3D:
	return t if t.basis.x.dot(like.basis.x) > 0.0 else Transform3D(t.basis * Basis(Vector3.UP, PI), t.origin)


# ------------------------------------------------------------ its hands

func _hands() -> void:
	for s in 2:
		hands[s].jump(_on_shaft.bind(s) if _pulls_it else _on_box.bind(s) if _carried >= 0 else hang.bind(s))
	_bears()


func _bears() -> void:
	lean = Vector3(0.24, 0, 0) if _pulls_it else Vector3(-0.07, 0, 0) if _carried >= 0 else Vector3.ZERO
	close = Vector2(0.92, 0.92) if _pulls_it else Vector2(0.45, 0.45) if _carried >= 0 else Vector2(0.35, 0.35)


func _on_shaft(s: int) -> Transform3D:
	var k: float = Puppet.SIGN[s]
	var t := global_transform.affine_inverse() * cart.global_transform
	var along := (t.basis * Vector3(0, 0, -1)).normalized()
	return grip(s, t * (Handcart.GRIP * Vector3(k, 1, 1)) + Vector3(k * 0.012, 0.055, 0.045), (Vector3(-k * 0.30, -0.80, -0.35) + along * 0.25).normalized(), Vector3(-k, -0.35, 0.10))


func _on_box(s: int) -> Transform3D:
	var k: float = Puppet.SIGN[s]
	var t := global_transform.affine_inverse() * cart.boxes[maxi(_carried, 0)].global_transform
	var side := 1.0 if t.basis.x.x > 0.0 else -1.0
	return grip(s, t * Vector3(k * side * (Handcart.HALF.x + 0.030), 0.045, side * 0.07), Vector3(-k * 0.10, -0.25, -1), Vector3(-k, 0.10, 0))


# ------------------------------------------------------------ one thing after the other

func _day(run: int) -> void:
	var p := rounds.plan()
	var i := TraderWay.now(p, TraderWay.secs())
	if i >= p.size():
		if _at < p[-1].to - 0.3:
			await _pulls({to = p[-1].to, t1 = TraderWay.secs() + 1.0}, run)
		return
	_loads(i)
	if i < 0:
		await _waits(p[0].t0, run)
	elif p[i].what == "pulls":
		await _pulls(p[i], run)
	elif p[i].what == "fills":
		await _brings_in(p[i], run)
	else:
		await _sells(p[i], run)


## before the first of it: looks about
func _waits(until: float, run: int) -> void:
	_lets_go()
	while TraderWay.secs() < until and is_inside_tree() and run == _run:
		tilt = Vector3(0.05, _luck.randf_range(-0.7, 0.7), 0)
		if not await rest(minf(2.0, (until - TraderWay.secs() + 0.1) * TEMPO), run): return
	tilt = Vector3.ZERO


func _takes_shafts() -> void:
	_pulls_it = true
	for s in 2:
		hands[s].go(_on_shaft.bind(s), 0.5)
	_bears()


func _lets_go() -> void:
	_pulls_it = false
	for s in 2:
		hangs(s, 0.5)
	_bears()


func _pulls(w: Dictionary, run: int) -> void:
	var l := _line()
	if _carried >= 0:                                        # late: that box first
		if not await _puts_down(run): return
	if not _pulls_it:
		var q := TraderWay.puller(l, _at)
		if spot.distance_to(_v(q)) > 0.25:
			if not await _walks(_to_shafts(), TraderWay.turned(l, _at), TraderWay.secs() + 2.0, run): return
		lean = Vector3(0.35, 0, 0)
		_hear("wood", Vector3(0, 0.8, 0), 0.5)
		_takes_shafts()
		if not await rest(0.6, run): return
	_step0 = _at
	_step1 = w.to
	var points := []
	var d := _step0 + 0.5
	while d < _step1 - 0.3:
		points.append(_v(TraderWay.puller(l, d)))
		d += 0.5
	points.append(_v(TraderWay.puller(l, _step1)))
	see(null)
	walk(points, TraderWay.turned(l, _step1))
	_long = left_to_go()
	var p := rounds.plan()
	while walking():
		var late := TraderWay.metres(p, TraderWay.secs()) - _at if TraderWay.secs() < w.t1 - TraderWay.TURNS else _step1 - _at
		pace = TraderWay.PULLS / STRIDE * clampf(1.0 + late * 0.25, 0.5, 1.5)
		await get_tree().process_frame
		if not is_inside_tree() or run != _run: return
	_at = _step1
	await _arrived(run)
	await _until(func() -> bool: return TraderWay.secs() >= w.t1, run)


## it walks through these and is there at this second of the day, or as soon as it can
func _walks(points: Array, facing: float, goal: float, run: int) -> bool:
	walk(points, facing)
	while walking():
		pace = clampf(left_to_go() / maxf(0.2, goal - TraderWay.secs()), TraderWay.WALKS * 0.6, TraderWay.WALKS * 1.5) / STRIDE
		await get_tree().process_frame
		if not is_inside_tree() or run != _run: return false
	return await _arrived(run)


## round the shafts: from where it is now to between them
func _to_shafts() -> Array:
	var q := cart.global_transform.affine_inverse() * Vector3(spot.x, cart.global_position.y, spot.z)
	var list := Array(TraderWay.round_the_shafts(1 if q.x > 0.0 else 5))
	list.reverse()
	return list.slice(1).map(func(v: Vector3) -> Vector3: return cart.global_transform * v)


## from where it is now to beside this box
func _to(box: int) -> Array:
	var q := cart.global_transform.affine_inverse() * Vector3(spot.x, cart.global_position.y, spot.z)
	var side := 1.0 if box < 4 else -1.0
	var list := []
	if absf(q.x) < 0.5 and q.z < -1.0:                       # still between the shafts
		list = Array(TraderWay.round_the_shafts(box)).slice(1)
	elif q.x * side < 0.0:                                   # it stands on the other side: round behind it
		list = [Vector3(-side * 1.02, 0, 1.45), Vector3(side * 1.02, 0, 1.45), Handcart.beside(box)]
	else:
		list = [Handcart.beside(box)]
	return list.map(func(v: Vector3) -> Vector3: return cart.global_transform * v)


## what of this way is still before it
func _rest_of(way: PackedVector2Array, back: bool) -> Array:
	var list := Array(way)
	if back:
		list.reverse()
	var me := Vector2(spot.x, spot.z)
	var best := 0
	var least := INF
	for i in range(1, list.size()):
		var q := Geometry2D.get_closest_point_to_segment(me, list[i - 1], list[i])
		if q.distance_to(me) < least - 0.01:
			least = q.distance_to(me)
			best = i
	return list.slice(maxi(best, 0)).map(func(v: Vector2) -> Vector3: return _v(v))


func _brings_in(w: Dictionary, run: int) -> void:
	var s: Dictionary = TraderWay.stops(w.shop)[w.stop]
	if _pulls_it:
		_hear("wood", Vector3(0, 0.3, -0.3), 0.6)
		_lets_go()
		if not await rest(0.7, run): return
	if _carried >= 0 and _carried != w.box:                  # late: the one before first
		if not await _puts_down(run): return
	if _carried < 0 and TraderWay.secs() < w.back:
		_filled = false
		if not await _walks(_to(w.box), _to_box(w.box), w.out, run): return
		if not await _takes(w.box, run): return
	if TraderWay.secs() < w.back or not _filled:
		if not await _walks(_rest_of(s.way, false), s.face, w.fill - 0.3, run): return
		if not await _until(func() -> bool: return TraderWay.secs() >= w.fill, run): return
		if not await _fills(w, s, run): return
	if _carried >= 0:
		if not await _walks(_rest_of(s.way, true), _to_box(w.box), w.back + s.far / TraderWay.WALKS, run): return
		if not await _puts_down(run): return
	await _until(func() -> bool: return TraderWay.secs() >= w.t1 or TraderWay.now(rounds.plan(), TraderWay.secs()) != rounds.plan().find(w), run)


## a box off the cart
func _takes(box: int, run: int) -> bool:
	see(func() -> Vector3: return cart.boxes[box].global_position)
	lean = Vector3(0.34, 0, 0)
	_carried = box
	_held = 0.0
	reaching = true
	for s in 2:
		hands[s].go(_on_box.bind(s), 0.5)
	close = Vector2(0.45, 0.45)
	if not await rest(0.7, run): return false
	_hear("wood", mine(cart.boxes[box].global_position), 0.45)
	reaching = false
	lean = Vector3(-0.07, 0, 0)
	if not await _goes_over(1.0, 0.6, run): return false
	see(null)
	return true


## the box in its hands between the cart and its chest
func _goes_over(to: float, secs: float, run: int) -> bool:
	while _held != to:
		_held = move_toward(_held, to, get_process_delta_time() / secs)
		await get_tree().process_frame
		if not is_inside_tree() or run != _run: return false
	return true


## and back to its place
func _puts_down(run: int) -> bool:
	var q := cart.global_transform * Handcart.beside(_carried)
	if spot.distance_to(Vector3(q.x, 0, q.z)) > 0.35:
		if not await _walks(way_to(q), _to_box(_carried), TraderWay.secs() + 1.0, run): return false
	lean = Vector3(0.30, 0, 0)
	if not await _goes_over(0.0, 0.45, run): return false
	_hear("wood", mine(cart.boxes[_carried].global_position), 0.5)
	cart.boxes[_carried].transform = Handcart.place(_carried)
	_carried = -1
	for s in 2:
		hangs(s, 0.4)
	_bears()
	return await rest(0.3, run)


## the host asks: has it that box in its hands, before everybody's eyes, and not emptied yet?
func brings(shop: String, stop: int) -> bool:
	if not visible or inside or _filled or _carried < 0:
		return false
	var p := rounds.plan()
	var i := TraderWay.now(p, TraderWay.secs())
	return i >= 0 and i < p.size() and p[i].what == "fills" and p[i].shop == shop and p[i].stop == stop


## where things come out of its box, null if it isn't there to be seen
func mouth() -> Variant:
	return cart.boxes[_carried].global_position + Vector3.UP * 0.07 if visible and not inside and _carried >= 0 else null


func _fills(w: Dictionary, s: Dictionary, run: int) -> bool:
	var mid := Vector3.ZERO
	var stall: Stall = rounds.market().stalls.get(w.shop)
	for place: String in s.places:
		var shelf: Shelf = stall.at_place(place) if stall else null
		mid += (shelf.middle() if shelf else global_position) / s.places.size()
	see(mid)
	lean = Vector3(0.16, 0, 0)
	if not await rest(0.25, run): return false
	_filled = true
	if kitchen.host():
		rounds.fills(w.shop, w.stop)
	var t := 0.0
	while t < 1.0:
		t += get_process_delta_time() / (TraderWay.FILLS - 0.6)
		if came > 0:
			cart.left(w.box, 1.0 - t * clampf(came / 12.0, 0.0, 1.0))
		tilt = Vector3(-0.10, 0.5 * sin(t * 9.0), 0)
		await get_tree().process_frame
		if not is_inside_tree() or run != _run: return false
	came = 0
	tilt = Vector3.ZERO
	lean = Vector3(-0.07, 0, 0)
	_show("pleased")
	nod()
	if not await rest(0.3, run): return false
	see(null)
	_dark()
	return true


var came := 0                                                # so many pieces have just gone out of its box, see Stall.on_brought()


func _sells(w: Dictionary, run: int) -> void:
	await rest(1.0, run)


## back at the bridge: lets the cart down, and waits until nobody looks
func _goes_to_bed(run: int) -> void:
	_lets_go()
	cart.out = false
	see(null)
	var l := _line()
	var q := TraderWay.axle(l, _at)
	while not (_unseen(spot) and _unseen(_v(q))):
		tilt = Vector3(0.05, _luck.randf_range(-0.6, 0.6), 0)
		if not await rest(1.0, run): return
	tilt = Vector3.ZERO
	inside = true
	_at = 0.0
	cart.hides(true)
	var p := TraderWay.puller(l, 0.0)
	stand_at(_v(p), TraderWay.turned(l, 0.0))
