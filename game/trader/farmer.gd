class_name Farmer
extends Neighbour
## The one who fills the shops of the village. Every morning it comes out of the yard by the hay barn, its horse on a rope and behind that the big cart full of boxes,
## stops before the grocery and then beside the butcher's, and carries in one box after the other. What is missing on the shelves it puts there by hand.
## Where it is at which second says farmer_way.gd; here is only how that looks. At night the cart lies on its shafts in the yard, empty.
## The horse, the rope, the leather (tack.gd) and the cart belong to it and go where it goes.

const KIND := "farmer"
const STRIDE := Carrier.STRIDE                               # metres a second at a pace of 1, measured
const HELD := Vector3(0.0, -0.255, -0.400)                   # a box before its chest, seen from there
const PATIENT := 5.0                                         # seconds it waits for somebody who stands in its way, then it goes on slowly,
const VERY := 90.0                                           # and for a cart that stands there
const ROPE := 1.15
const MOST := 24                                             # so many pieces one sees on their way from its hand, more lie there with the last of them
const STROKES := 6                                           # so often its hand goes into the box at most
const WIDE := 1.5                                            # so far beside the middle of its way the others of the village pass it

var rounds: Rounds
var cart := GoodsCart.new(GoodsCart.BIG)
var horse := Horse.new(41)
var rope := Rope.new()
var tack := Tack.new()
var _at := 0.0                                               # so many metres along its round
var _fast := 0.0                                             # and how fast that goes
var _leads := false                                          # the rope is in its hand
var _carried := -1                                           # the box in its hands
var _held := 0.0                                             # 0: that stands on the cart, 1: before its chest
var _filled := false                                         # what is in that box is on the shelves already
var _blocked := 0.0
var _last := 0.0                                             # where on the line this walk ends
var _goods := []                                             # what it puts on the shelves now: [[shelf, [where each goes]], ...]
var _waits_for := 0.0                                        # those lie in its box so long already


func _init(number_ := 0) -> void:
	super(number_)
	cart.name = "FarmersCart"
	horse.name = "FarmersHorse"


func _enter_tree() -> void:
	super()
	Neighbour.carts.append(self)


func _exit_tree() -> void:
	super()
	Neighbour.carts.erase(self)


## the first time, and when everything is different: another game, a friend's
func sets_out() -> void:
	if cart.get_parent() == null:
		cart.kitchen = kitchen
		rounds.add_child(cart)
		horse.ground = ground
		rounds.add_child(horse)
		horse.dress("dun", ["Packs", "Blanket"])
		horse.led = _horse_goes
		horse.supple = 0.04
		horse.reined = true
		horse.pace = FarmerWay.LEADS
		horse.stepped.connect(func(n: int, hard: float) -> void: _hoof((horse.global_transform * horse.bones.sole[n]).origin, 0.45 * hard))
		tack.cart = cart
		tack.horse = horse
		rounds.add_child(tack)
		rope.long = ROPE
		rope.ground = ground
		rope.tied = func() -> Vector3: return horse.global_transform * horse.bones.place[horse.bones.at.cord]
		rope.custom_aabb = AABB(Vector3(40, -10, -10), Vector3(160, 40, 150))      # its own is only for the camp
		rounds.add_child(rope)
	var l := _line()
	var p := l.walker(0.0)
	lives_at(_v(p), l.horse_turned(0.0))
	door = home
	door_yaw = home_yaw - PI
	begin()


func _line() -> CartLine:
	return FarmerWay.line()


## it is there from the first light until its round is done
func _is_day() -> bool:
	return CartLine.secs() < _line().plan[-1].t1 + 4.0


func begin() -> void:
	inside = not _is_day()
	_gives_all()
	_carried = -1
	_held = 0.0
	_fast = 0.0
	if inside:
		_at = 0.0
		_leads = false
		cart.rest = 1.0
		_loads(99)
	else:
		_is_there_already()
	_all_go(0.0)
	_shows()
	_live()


# ------------------------------------------------------------ where it would be by now

func _is_there_already() -> void:
	var l := _line()
	var secs := CartLine.secs()
	var i := l.now(secs)
	var w: Dictionary = l.plan[i] if i >= 0 and i < l.plan.size() else {}
	_at = l.metres(secs)
	_fast = 0.0
	_leads = w.get("what", "") != "fills"
	_gives_all()
	_carried = -1
	_held = 0.0
	cart.rest = 0.0
	_loads(i)
	_all_go(0.0)
	var at := l.walker(_at)
	var facing := l.horse_turned(_at)
	if not _leads:
		var s: Dictionary = FarmerWay.stops(w.shop)[w.stop]
		var b := cart.global_transform * GoodsCart.beside(cart.kind, w.box)
		at = Vector2(b.x, b.z)
		facing = _to_box(w.box)
		if secs > w.out + FarmerWay.TAKES and secs < w.back + s.far / FarmerWay.WALKS:
			_carried = w.box
			_held = 1.0
			var far: float = (secs - w.out - FarmerWay.TAKES) * FarmerWay.WALKS if secs < w.fill else s.far if secs < w.back else s.far - (secs - w.back) * FarmerWay.WALKS
			at = _along(s.way, far)
			facing = s.face if far >= s.far else Body.yaw_to(_v(_along(s.way, far + 0.3) - at) * (1.0 if secs < w.back else -1.0))
			_filled = secs >= w.fill
	stand_at(_v(at), facing)
	_hands()
	horse.stand_at(_v(l.puller(_at)), l.horse_turned(_at))
	rope.held = _rope_end if _leads else _rope_on_shaft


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
	return Body.yaw_to(cart.global_basis * Vector3(-signf(GoodsCart.beside(cart.kind, i).x), 0, 0))


## What is in each box at this point of its round: goods for the shops until they have been brought, and in all others one food each, which it takes home again.
## At night they are empty
func _loads(now_: int) -> void:
	var p := _line().plan
	var l := {}
	for i in p.size():
		if p[i].what == "fills":
			l[p[i].box] = _goods_of(p[i].shop, p[i].stop) if i > now_ or i == now_ and CartLine.secs() < p[i].fill else []
	var all := Worth.for_sale("grocery").filter(func(id: String) -> bool: return Foods.has(id))
	for b in cart.size():
		cart.load(b, [] if inside else l[b] if l.has(b) else ["ware_" + all[(b * 7 + b / 7) % all.size()]])


## three things of those that lie where this box goes
func _goods_of(shop: String, stop: int) -> Array:
	var s: Stall = rounds.market().stalls.get(shop)
	var out := []
	for place: String in FarmerWay.stops(shop)[stop].places:
		var shelf: Shelf = s.at_place(place) if s else null
		if shelf and not shelf.kind in out:
			out.append(shelf.kind)
	return out.slice(0, 3)


# ------------------------------------------------------------ the cart and the horse

func _all_go(dt: float) -> void:
	var l := _line()
	cart.goes(l.axle(_at), l.turned(_at))
	if dt == 0.0 and horse.bones:
		horse.stand_at(_v(l.puller(_at)), l.horse_turned(_at))


## Horse.led: it is between the shafts, wherever those are
func _horse_goes(_dt: float) -> void:
	var l := _line()
	var p := l.puller(_at)
	horse.speed = _fast
	horse.yaw = l.horse_turned(_at)
	horse._turning = angle_difference(horse.yaw, l.horse_turned(_at + 0.3)) * _fast / 0.3 if _fast > 0.05 else 0.0
	horse.position.x = p.x
	horse.position.z = p.y


func _shows() -> void:
	var near := _near or cart.visible == false and not inside
	cart.hides(not _near)
	horse.visible = near and not inside and _near
	horse.process_mode = Node.PROCESS_MODE_INHERIT if horse.visible else Node.PROCESS_MODE_DISABLED
	rope.visible = horse.visible
	rope.process_mode = horse.process_mode


func _hoof(at: Vector3, loud: float) -> void:
	var eyes := get_viewport().get_camera_3d()
	if eyes and eyes.global_position.distance_to(at) < 25.0:
		var p := Vector2(at.x, at.z)
		Sfx.play("plank_hoof" if VillageBridges.underfoot(p) else "clop" if Stable.on_stones(p) else "hoof", at, loud)


func _rope_end() -> Vector3:
	return global_transform * puppet.joint("hand_R") + global_basis * Vector3(0, -0.03, -0.02)


## while it works it is laid round the end of the left shaft
func _rope_on_shaft() -> Vector3:
	return cart.global_transform * Vector3(-0.404, 0.965, -3.08)


func _process(dt: float) -> void:
	super(dt)
	_shows()
	if inside or not _near:
		return
	var was := _at
	if _leads and walking():
		_at = _line().led_to(Vector2(spot.x, spot.z), _at, _last)
	_fast = lerpf(_fast, (_at - was) / maxf(dt, 0.001), 1.0 - exp(-10.0 * dt)) if _leads and walking() else move_toward(_fast, 0.0, dt * 2.0)
	_all_go(dt)
	_rolls((_at - was) / maxf(dt, 0.001), dt)
	if _goods and not _putting:                              # it was called away
		_waits_for += dt
		if _waits_for > 6.0:
			_gives_all()


var _creaks := 0.0

## wheels of wood on stones and earth: now and then they creak
func _rolls(v: float, dt: float) -> void:
	if v < 0.2:
		return
	_creaks -= dt * v
	if _creaks <= 0.0:
		_creaks = _luck.randf_range(0.9, 2.2)
		_heard("wood", cart.global_position + Vector3.UP * 0.5, _luck.randf_range(0.10, 0.20))


func _heard(sound: String, at: Vector3, loud: float) -> void:
	var eyes := get_viewport().get_camera_3d()
	if eyes and eyes.global_position.distance_to(at) < 20.0:
		Sfx.play(sound, at, loud, _luck.randf_range(0.75, 0.95))


# ------------------------------------------------------------ the others on the road

## with the horse behind it there is no bend round anybody
func _gives_way(dt: float) -> void:
	if not _leads:
		super(dt)


func _at_most(fast: float) -> float:
	if not _leads:
		return super(fast)
	if kitchen == null:
		return fast
	var on := 0.0                                            # how long it waits for what is there
	var l := _line()
	for c: Cook in kitchen.cooks.values():
		for d: float in [0.9, 1.5, 2.1, 2.7]:                # before the horse, and before itself
			if c.place.distance_to(l.puller(_at + d)) < 0.62 or d < 2.0 and c.place.distance_to(l.walker(_at + d - 0.2)) < 0.50:
				on = maxf(on, PATIENT)
	if on == 0.0 and Engine.get_process_frames() % 6 == 0:
		_shut = false
		for b: Vector3 in kitchen.blocks:
			for d: float in [1.6, 2.4]:
				if b.z > 0.3 and not cart._blocks.has(b) and Vector2(b.x, b.y).distance_to(l.puller(_at + d)) < b.z + 0.15:
					_shut = true
	if _shut:
		on = maxf(on, VERY)
	_blocked = _blocked + get_process_delta_time() if on else maxf(0.0, _blocked - get_process_delta_time() * 0.5)
	return fast if on == 0.0 else 0.0 if _blocked < on else minf(fast, 0.35)


var _shut := false


## where a place is beside its way: metres along it, and so far to the right. Empty: nowhere near
func _beside(p: Vector2) -> Array:
	if inside or p.distance_squared_to(Vector2(cart.global_position.x, cart.global_position.z)) > 200.0:
		return []
	var l := _line()
	var best := -1.0
	var least := INF
	var d := maxf(0.0, _at - 4.2)
	while d < minf(_at + (7.5 if _leads else 1.8), l.long()):
		var q := l.puller(d).distance_squared_to(p)
		if q < least:
			least = q
			best = d
		d += 0.25
	if best < 0.0 or least > 9.0:
		return []
	var r := _right(best)
	return [best, (p - l.puller(best)).dot(r)] if absf((p - l.puller(best)).dot(Vector2(r.y, -r.x))) < 0.5 else []


func _right(d: float) -> Vector2:
	var along := (_line().puller(d + 0.2) - _line().puller(d - 0.2)).normalized()
	return Vector2(-along.y, along.x)


## Neighbour.carts: whoever is about to step in front of it waits
func lets_by_for(who: Neighbour) -> bool:
	if who == self or not _leads or _fast < 0.1:
		return false
	var here := _beside(Vector2(who.spot.x, who.spot.z))
	if here.is_empty() or absf(here[1]) < 0.9:
		return false
	var least := minf(1.2, absf(here[1]) - 0.04)
	var far := minf(who._gone + 1.0 + who.speed * who.speed * 0.2, who._way.get_baked_length()) if who._way else 0.0
	var d := who._gone
	while d < far:
		d += 0.3
		var p := who._way.sample_baked(minf(d, far))
		var b := _beside(Vector2(p.x, p.z))
		if b and absf(b[1]) < least:
			return true
	return false


## and whoever comes along there steps to its edge
func steps_off_for(who: Neighbour) -> float:
	if who == self or who._way == null:
		return 0.0
	var d := minf(who._gone + Neighbour.STEP, who._way.get_baked_length())
	var p := who._way.sample_baked(d)
	var b := _beside(Vector2(p.x, p.z))
	if b.is_empty() or absf(b[1]) >= 1.25:
		return 0.0
	var h := who._heading(d)
	var r := _right(b[0])
	var same := r.dot(Vector2(cos(h), -sin(h)))
	if absf(same) < 0.6:                                     # it only crosses
		return 0.0
	for side: float in [1.0, -1.0] if b[1] >= 0.0 else [-1.0, 1.0]:
		if Clearing.room_at(_line().puller(b[0]) + r * side * WIDE) > 0.15:
			return (side * WIDE - b[1]) * signf(same)
	return 0.0


func _goes_with(who: Villager) -> bool:
	return who is Keeper                                      # it works beside them


# ------------------------------------------------------------ its hands

func _carry_things() -> void:
	super()
	if _carried < 0:
		return
	var from := cart.global_transform * GoodsCart.place(cart.kind, _carried)
	var to := _same_way(global_transform * _before(), from)
	var k := smoothstep(0.0, 1.0, _held)
	var q := from.interpolate_with(to, k)
	q.origin += Vector3.UP * 0.12 * sin(PI * _held)
	cart.takes(_carried, q)


## before its chest, its long side across
func _before() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 0.0), by_chest(HELD))


## a box has no front: turned half round it is the same, and nearer
static func _same_way(t: Transform3D, like: Transform3D) -> Transform3D:
	return t if t.basis.x.dot(like.basis.x) > 0.0 else Transform3D(t.basis * Basis(Vector3.UP, PI), t.origin)


func _hands() -> void:
	hands[0].jump(_on_rope if _leads else _on_box.bind(0) if _carried >= 0 else hang.bind(0))
	hands[1].jump(_on_box.bind(1) if _carried >= 0 else hang.bind(1))
	_bears()


func _bears() -> void:
	lean = Vector3(-0.07, 0, 0) if _carried >= 0 else Vector3.ZERO
	close = Vector2(0.92, 0.35) if _leads else Vector2(0.45, 0.45) if _carried >= 0 else Vector2(0.35, 0.35)


## the rope in its right hand, before its shoulder, the horse's head right behind that
func _on_rope() -> Transform3D:
	return grip(0, Vector3(0.34, 1.04 + 0.012 * sin(_phase * TAU), -0.14), Vector3(0.05, 0.12, -1), Vector3(-1, 0, 0))


func _at_shaft() -> Transform3D:
	var p := mine(_rope_on_shaft())
	return grip(0, p + Vector3(-0.02, 0.05, 0.0), (p - arm_root(0)).normalized(), Vector3(0, -1, 0))


func _box_here() -> Transform3D:
	return global_transform.affine_inverse() * cart.boxes[maxi(_carried, 0)].global_transform


func _on_box(s: int) -> Transform3D:
	var k: float = Puppet.SIGN[s]
	var t := _box_here()
	var side := 1.0 if t.basis.x.x > 0.0 else -1.0
	return grip(s, t * Vector3(k * side * (GoodsCart.HALF.x + 0.030), 0.045, side * 0.07), Vector3(-k * 0.10, -0.25, -1), Vector3(-k, 0.10, 0))


## with only one hand on it: that is under it, and it leans against the chest
func _under_box() -> Transform3D:
	var t := _box_here()
	return grip(1, t * Vector3(0, -GoodsCart.HALF.y - 0.03, 0) + Vector3(0.02, 0, -0.06), Vector3(0.35, 0.05, -1), Vector3(0, 1, 0))


func _in_box() -> Transform3D:
	var t := _box_here()
	return grip(0, t.origin + Vector3(0.05, 0.13, 0.02), Vector3(-0.35, -0.85, -0.45), Vector3(-0.7, -0.5, 0.2))


## towards a place on a shelf, as far as its arm is long
func _to_shelf(at: Vector3) -> Transform3D:
	var p := mine(at) + Vector3.UP * 0.08
	var root := arm_root(0)
	var to := p - root
	return grip(0, root + to.limit_length(puppet.arm_length() * 0.90), to.normalized() + Vector3(0, -0.3, 0), Vector3(-0.2, -1, 0))


# ------------------------------------------------------------ one thing after the other

func _live() -> void:
	var run := new_run()
	_putting = false
	await get_tree().process_frame
	while is_inside_tree() and run == _run:
		if inside:                                           # the cart lies in the yard. Suddenly everybody is there, when nobody looks
			if not await _until(_is_day, run): return
			if not await _until(_nobody_looks, run): return
			inside = false
			_is_there_already()
			_shows()
			if not await rest(1.0, run): return
		await _day(run)
		if run != _run or not is_inside_tree(): return
		if not _is_day():
			await _goes_to_bed(run)


func _nobody_looks() -> bool:
	var l := _line()
	return _unseen(_v(l.walker(_at))) and _unseen(_v(l.puller(_at))) and _unseen(_v(l.axle(_at)))


func _day(run: int) -> void:
	var l := _line()
	var secs := CartLine.secs()
	var i := l.now(secs)
	if i >= l.plan.size():
		if _at < l.long() - 0.3:
			await _leads_on({to = l.long(), fast = FarmerWay.LEADS, t1 = secs + 1.0}, run)
		else:
			await rest(0.5, run)
		return
	_loads(i)
	if i < 0:
		await _waits(l.plan[0].t0, run)
	elif l.plan[i].what == "goes":
		await _leads_on(l.plan[i], run)
	else:
		await _brings_in(l.plan[i], run)


## before the first of it: looks about, pats the horse
func _waits(until: float, run: int) -> void:
	while CartLine.secs() < until and is_inside_tree() and run == _run:
		tilt = Vector3(0.05, _luck.randf_range(-0.7, 0.7), 0)
		if not await rest(minf(2.0, (until - CartLine.secs() + 0.1) * TEMPO), run): return
	tilt = Vector3.ZERO


## the rope into its hand, or round the shaft
func _rope_to(hand: bool, run: int) -> bool:
	if _leads == hand:
		return true
	if hand:
		see(_rope_on_shaft)
		hands[0].go(_at_shaft, 0.35)
		if not await rest(0.45 * TEMPO, run): return false
		_leads = true
		rope.take(_rope_end)
		close.x = 0.92
		hands[0].go(_on_rope, 0.4)
		_bears()
		see(null)
		return await rest(0.4 * TEMPO, run)
	hands[0].go(_at_shaft, 0.4)
	see(_rope_on_shaft)
	if not await rest(0.5 * TEMPO, run): return false
	_leads = false
	_fast = 0.0
	rope.take(_rope_on_shaft)
	_heard("soft", _rope_on_shaft(), 0.4)
	hangs(0, 0.35)
	_bears()
	see(null)
	return await rest(0.3 * TEMPO, run)


func _leads_on(w: Dictionary, run: int) -> void:
	var l := _line()
	if _carried >= 0:                                        # late: that box first
		if not await _puts_down(run): return
	if not _leads:
		if not await _to_cheek(run): return
	_last = w.to
	var points := []
	var d := _at + 0.5
	while d < _last - 0.3:
		points.append(_v(l.walker(d)))
		d += 0.5
	points.append(_v(l.walker(_last)))
	walk(points, l.horse_turned(_last))
	var t := 0.0
	while walking():
		t += get_process_delta_time()
		var late := l.metres(CartLine.secs()) - _at if CartLine.secs() < w.t1 - 1.0 else _last - _at
		var soft := minf(clampf(0.25 + t / 1.3, 0.25, 1.0), clampf(0.25 + left_to_go() / 1.3, 0.25, 1.0))      # a horse needs a moment
		pace = w.fast / STRIDE * clampf(1.0 + late * 0.25, 0.5, 1.45) * soft
		await get_tree().process_frame
		if not is_inside_tree() or run != _run: return
	_at = _last
	if not await _arrived(run): return
	await _until(func() -> bool: return CartLine.secs() >= w.t1, run)


## it walks through these and is there at this second of the day, or as soon as it can
func _walks(points: Array, facing: float, goal: float, run: int) -> bool:
	walk(points, facing)
	while walking():
		pace = clampf(left_to_go() / maxf(0.2, goal - CartLine.secs()), FarmerWay.WALKS * 0.6, FarmerWay.WALKS * 1.5) / STRIDE
		await get_tree().process_frame
		if not is_inside_tree() or run != _run: return false
	return await _arrived(run)


func _from_cart(p: Vector3) -> Vector3:
	return cart.global_transform * p


func _in_cart() -> Vector3:
	return cart.global_transform.affine_inverse() * Vector3(spot.x, cart.global_position.y, spot.z)


## what of this way, seen from the cart, is still before it
func _rest_from(list: Array) -> Array:
	var me := _in_cart()
	me.y = 0.0
	var best := 1
	var least := INF
	for i in range(1, list.size()):
		var q := Geometry3D.get_closest_point_to_segment(me, list[i - 1], list[i])
		if q.distance_to(me) < least - 0.01:
			least = q.distance_to(me)
			best = i
	return list.slice(best).map(_from_cart)


## back to where it leads the horse from
func _to_cheek(run: int) -> bool:
	var l := _line()
	if spot.distance_to(_v(l.walker(_at))) > 0.25:
		var list := Array(FarmerWay.round_the_horse(0 if _in_cart().x > 0.0 else 20))
		list.reverse()
		if not await _walks(_rest_from(list), l.horse_turned(_at), CartLine.secs() + FarmerWay._long(PackedVector3Array(list)) / FarmerWay.WALKS, run): return false
	return await _rope_to(true, run)


## from where it is now to beside this box
func _to_side(box: int) -> Array:
	var me := _in_cart()
	var to := GoodsCart.beside(cart.kind, box)
	if me.z < -2.2:                                          # it is still by the horse
		return _rest_from(Array(FarmerWay.round_the_horse(box)))
	if me.x * to.x < 0.0:                                    # on the other side: round behind it
		return [Vector3(-signf(to.x) * 1.25, 0, 1.75), Vector3(signf(to.x) * 1.25, 0, 1.75), to].map(_from_cart)
	return [_from_cart(to)]


## what of this way is still before it
func _rest_of(way: PackedVector2Array, back: bool) -> Array:
	var list := Array(way)
	if back:
		list.reverse()
	var me := Vector2(spot.x, spot.z)
	var best := 1
	var least := INF
	for i in range(1, list.size()):
		var q := Geometry2D.get_closest_point_to_segment(me, list[i - 1], list[i])
		if q.distance_to(me) < least - 0.01:
			least = q.distance_to(me)
			best = i
	return list.slice(best).map(_v)


func _brings_in(w: Dictionary, run: int) -> void:
	var l := _line()
	var i := l.plan.find(w)
	var s: Dictionary = FarmerWay.stops(w.shop)[w.stop]
	if not await _rope_to(false, run): return
	if _carried >= 0 and _carried != w.box:                  # late: the one before first
		if not await _puts_down(run): return
	if _carried < 0 and CartLine.secs() < w.back:
		_filled = false
		if not await _walks(_to_side(w.box), _to_box(w.box), w.out, run): return
		if not await _takes(w.box, run): return
	if _carried >= 0 and not _filled:
		if not await _walks(_rest_of(s.way, false), s.face, w.fill - 0.3, run): return
		if not await _until(func() -> bool: return CartLine.secs() >= w.fill, run): return
		if not await _fills(w, run): return
	if _carried >= 0:
		if not await _walks(_rest_of(s.way, true), _to_box(w.box), maxf(CartLine.secs(), w.back) + s.far / FarmerWay.WALKS, run): return
		if not await _puts_down(run): return
	if i + 1 < l.plan.size() and l.plan[i + 1].what == "goes":
		if not await _to_cheek(run): return
	await _until(func() -> bool: return CartLine.secs() >= w.t1, run)


## a box off the cart
func _takes(box: int, run: int) -> bool:
	see(func() -> Vector3: return cart.boxes[box].global_position)
	lean = Vector3(0.20, 0, 0)
	_carried = box
	_held = 0.0
	reaching = true
	for s in 2:
		hands[s].go(_on_box.bind(s), 0.45)
	close = Vector2(0.45, 0.45)
	if not await rest(0.55 * TEMPO, run): return false
	_heard("wood", cart.boxes[box].global_position, 0.45)
	reaching = false
	lean = Vector3(-0.07, 0, 0)
	if not await _goes_over(1.0, 0.7, run): return false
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
	var q := _from_cart(GoodsCart.beside(cart.kind, _carried))
	if spot.distance_to(Vector3(q.x, 0, q.z)) > 0.35:
		if not await _walks(way_to(q), _to_box(_carried), CartLine.secs() + 1.0, run): return false
	lean = Vector3(0.20, 0, 0)
	if not await _goes_over(0.0, 0.55, run): return false
	_heard("wood", cart.boxes[_carried].global_position, 0.5)
	cart.stands(_carried)
	_carried = -1
	for s in 2:
		hangs(s, 0.4)
	_bears()
	return await rest(0.2 * TEMPO, run)


# ------------------------------------------------------------ onto the shelves

## the host asks: has it that box in its hands, before everybody's eyes, and not emptied yet?
func brings(shop: String, stop: int) -> bool:
	if not visible or inside or _filled and not _putting or _carried < 0:
		return false
	var l := _line()
	var i := l.now(CartLine.secs())
	return i >= 0 and i < l.plan.size() and l.plan[i].what == "fills" and l.plan[i].shop == shop and l.plan[i].stop == stop


## These are in its box and go onto their shelves now: [[shelf, [where each goes]], ...]. Everybody knows they are there, one only doesn't see them yet
func puts_in(list: Array) -> void:
	_goods.append_array(list)
	_waits_for = 0.0


func _gives_all() -> void:
	for g: Array in _goods:
		_lands(g[0], g[1].size())
	_goods.clear()


static func _lands(s: Variant, n: int) -> void:
	if is_instance_valid(s):
		s.coming -= n
		s.show_it()


var _putting := false


func _fills(w: Dictionary, run: int) -> bool:
	_filled = true
	_putting = true
	if kitchen.host():
		rounds.fills(w.shop, w.stop)
	var end := Engine.get_physics_frames() / 60.0 + FarmerWay.FILLS - 0.5
	hands[1].go(_under_box, 0.25)
	if not await rest(0.25 * TEMPO, run): return false
	var strokes := 0
	var all := 0
	for g: Array in _goods:
		all += g[1].size()
	var gone := 0
	var n := mini(_goods.size(), STROKES)
	var each := (FarmerWay.FILLS - 1.0) / maxi(n, 1)
	while _goods and strokes < STROKES:
		strokes += 1
		var g: Array = _goods.pop_front()
		if not await _stroke(g, clampf(each, 0.5, 1.1), ceili(MOST / float(maxi(n, 1))), run): return false
		gone += g[1].size()
		cart.left(w.box, 1.0 - 0.9 * gone / maxi(all, 1))
	if strokes == STROKES:
		_gives_all()
	hands[0].go(_on_box.bind(0), 0.3)
	hands[1].go(_on_box.bind(1), 0.3)
	see(null)
	_putting = false
	want_yaw = FarmerWay.stops(w.shop)[w.stop].face
	if strokes == 0:                                         # nothing was missing there: it only looks
		tilt = Vector3(-0.15, 0.3, 0)
	if not await rest(0.25 * TEMPO, run): return false
	nod()
	tilt = Vector3.ZERO
	while Engine.get_physics_frames() / 60.0 < end:
		await get_tree().process_frame
		if not is_inside_tree() or run != _run: return false
	return true


## its hand into the box, and with what it has there to the shelf
func _stroke(g: Array, secs: float, most: int, run: int) -> bool:
	var s: Shelf = g[0]
	var to: Array = g[1]
	var mid := Vector3.ZERO
	for t: Transform3D in to:
		mid += t.origin / to.size()
	see(mid)
	want_yaw = Body.yaw_to(Vector3(mid.x, 0, mid.z) - spot)
	close.x = 0.15
	hands[0].go(_in_box, secs * 0.30)
	if not await rest(secs * 0.36 * TEMPO, run):
		_lands(s, to.size())
		return false
	close.x = 0.6
	hands[0].go(_to_shelf.bind(mid), secs * 0.34)
	if not await rest(secs * 0.30 * TEMPO, run):
		_lands(s, to.size())
		return false
	close.x = 0.1
	var n := mini(to.size(), most)
	var from := global_transform * puppet.joint("hand_R") + Body.dir(yaw) * 0.06
	for i in n:
		var first := to.size() * i / n
		var many := to.size() * (i + 1) / n - first
		var at: Transform3D = to[first]
		Toss.at(kitchen).go(s.kind, Transform3D(at.basis, from + Vector3(_luck.randf_range(-0.03, 0.03), _luck.randf_range(-0.03, 0.01), _luck.randf_range(-0.03, 0.03))), func() -> Transform3D: return at, 0.03 * i, func() -> void:
			_lands(s, many)
			if i % 3 == 0:
				Sfx.play("soft", at.origin, 0.30, randf_range(0.9, 1.15)))
	return await rest(secs * 0.34 * TEMPO, run)


## Its round is done: it waits until nobody looks, and is gone, with horse and goods. The cart lies there
func _goes_to_bed(run: int) -> void:
	see(null)
	while not _nobody_looks():
		tilt = Vector3(0.05, _luck.randf_range(-0.6, 0.6), 0)
		if not await rest(1.0, run): return
	tilt = Vector3.ZERO
	inside = true
	_at = 0.0
	_leads = false
	cart.rest = 1.0
	_loads(99)
	_all_go(0.0)
	_shows()
	stand_at(home, home_yaw)
	hands[0].jump(hang.bind(0))
	_bears()
