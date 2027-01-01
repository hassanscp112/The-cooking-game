extends EasyJob
## At the counter of a shop: look at it and hold, and everything you have with you is bought. The hands lay it onto the balance, the basket goes there as it is, one
## hand pours coins out of the cooks' purse, the plank tips over and pulls the bell. Then the basket is back on your arm.
## Let go on the way, and it stays as far as it is. A short press only lays it down, the next one pays. A short press on something on the tray takes it back.
## How the purse is held and how the coins fall, stall.gd shows on every device.

enum { COME, LAY, STAND, WEIGH, PAY, SHORT, DOWN, WEAR, TAKE, ASIDE, END }

const FAST := [16.0, 110.0]      # coins a second, for little and for much
const LONG := 1.1                # seconds that even much takes

var _m: Market
var _s: Stall
var _g: Gather
var _mine := {}                  # what this cook has and hasn't paid -> how many
var _due := 0                    # coins for all of it, when it began
var _step := END
var _p := 0.0                    # seconds in this step
var _halt := false               # let go: not further than this
var _only_lays := false
var _short := false
var _sold := false
var _n := 0                      # what Stall.sales was
var _says := ""
var _no := ""
var _point: Item                 # right on this thing on the tray you pressed
var _want: Item
var _fetch: Trug                 # nothing is to be paid, only this basket stands there
var _way := {}                   # hand -> [thing, where it goes]
var _hand_pays := 0
var _hand_basket := 0
var _basket: Trug                # stands on the tray and is yours
var _again := {}                 # hand -> what it takes off the tray again when it is paid: nobody leaves their honey there
var _k := 0.0
var _least := INF
var _run := 0.0
var _speed := 16.0


func title() -> String:
	return "pay"


func glass() -> String:
	return "look"


func knocks() -> int:
	return 2


func far() -> float:
	return 3.2


func in_passing() -> bool:
	return _step == COME or t < 1.0


func spot() -> Variant:
	return _s.before() if is_instance_valid(_s) else null


func fits_place(_held: Item, hit: Dictionary) -> bool:
	var c := f.cook
	_m = c.kitchen.get_node_or_null("Market") as Market
	_s = _m.shop_of(c) if _m and not c.sits.is_valid() else null
	if hit and hit.collider is Trug and hit.collider.worn == c.peer:      # your own basket only hangs in front of it
		hit = {}
	if _s == null or hit and hit.collider is Item and hit.collider.shelved and not hit.collider is Trug:
		return false
	var from := c.camera.project_ray_origin(f.at)
	var way := c.camera.project_ray_normal(f.at)
	var long: float = from.distance_to(hit.position) if hit else 3.0
	if not _s.meant(from, way, long) or _s.by_cart and _s.aimed(from, way, long) != "":      # on the trader's cart the boxes stand right beside the scale
		return false
	_g = _m.gather()
	_mine = _s.carries(c)
	_sold = false
	_fetch = null
	if _mine.is_empty() and _s.left() == 0:                  # all is paid. A friend's basket that still stands there one can take
		_fetch = _aims_at(hit) as Trug if _g and _g.trug_of(c.peer) == null and _free_basket() >= 0 else null
		return _fetch != null
	return c.place.distance_to(_s.before()) < far()


## what on the tray you look right at
func _aims_at(hit: Dictionary) -> Item:
	var on: Variant = hit.get("collider")
	if on is Item and (not on.shelved or on is Trug) and _s.over_tray(on.global_position) and f._near(on.global_position):
		return on
	var t := _s.basket()
	if t and f._near(t.global_position):                     # one looks through its handle, that has no body
		var b := t.global_transform
		if off(b * Vector3(0, 0.12, 0), b * Vector3(0, Trug.HANDLE, 0)) < 0.09:
			return t
	return null


# ------------------------------------------------------------ what the ring says

func _all() -> Dictionary:
	return Stall.together(_s.carries(f.cook), _s.on_tray)


func _on_now() -> bool:
	return f.state == FlatHands.WORK and f._job == self


func word() -> String:
	return _says if _on_now() or not is_instance_valid(_s) else "Take the basket" if is_instance_valid(_fetch) else _for(Stall.worth(_all()) - _s.inside)


static func _for(n: int) -> String:
	return "Buy for 1 coin" if n == 1 else "Buy for %d coins" % n


func why_not() -> String:
	if _on_now() or not is_instance_valid(_s):               # the trader may have left with its shop
		return _no
	if is_instance_valid(_fetch):
		return ""
	if _s.payer not in [0, f.cook.kitchen.me()]:
		return "One moment"
	if _jar() == null and _free_basket() < 0:
		return "Your hands are full"
	var more := Stall.worth(_all()) - _s.inside - _m.purse()
	return "1 coin short" if more == 1 else "%d coins short" % more if more > 0 else ""


func part() -> float:
	if not is_instance_valid(_s) or _sold or _on_now() and _s.sales != _n:
		return 1.0
	var all := float(maxi(_due, _s.sum()) if _on_now() else Stall.worth(_all()))
	return clampf(0.5 * _s.sum() / all + 0.5 * _s.inside / all, 0.0, 0.999) if all > 0.0 else 0.0


## the hand that holds the cooks' own clay jar: it pays out of that one
func _jar() -> Hand:
	for h in f.cook.hands:
		if h.held and h.held.kind == "jar":
			return h
	return null


## a hand that has nothing in it, or only what goes onto the balance anyway. -1: none
func _free_basket() -> int:
	for n: int in [0, 1]:
		var it := f.cook.hands[n].held
		if it == null or _s.ware_of(it.kind) in _mine:
			return n
	return -1


# ------------------------------------------------------------ and how it goes

func begin(_it: Item, _at: Vector3) -> void:
	_no = why_not()
	_says = word()
	_short = _no.ends_with("short")
	t = 0.0
	_p = 0.0
	_k = 0.0
	_run = 0.0
	_least = INF
	_halt = false
	_only_lays = false
	_sold = false
	_n = _s.sales
	_want = null
	_basket = null
	_again = {}
	_due = Stall.worth(_all())
	_way = {}
	f._bare = true
	_point = _aims_at(f._hit)
	if _point and f.hand().held and f.other().held == null:
		f._lead_with(1 - f.lead)
	_go(COME if _no == "" or _short else END)
	if is_instance_valid(_fetch):
		_wear(_fetch)


func _go(to: int) -> void:
	if OS.has_environment("TRACE"):
		print("STEP %.2f %s after %.2f" % [t, ["COME", "LAY", "STAND", "WEIGH", "PAY", "SHORT", "DOWN", "WEAR", "TAKE", "ASIDE", "END"][to], _p])
	_step = to
	_p = 0.0


func frame(dt: float, _drag: Vector2) -> Transform3D:
	t += dt
	_p += dt
	_on_it(dt)
	return _pose(f.hand(), dt)


func left(dt: float) -> Variant:
	return [_pose(f.other(), dt), _pace_of(f.other())]


func second(dt: float) -> Variant:
	var h := f.other()
	return [_pose(h, dt), 0.14] if _way.has(h.number) or h == _jar() and _step in [PAY, SHORT] else null


func _on_it(dt: float) -> void:
	if _s.sales != _n:                                       # paid
		_n = _s.sales
		_sold = true
		_mine = _s.carries(f.cook)
		_lift(false)
		_go(DOWN)
	match _step:
		COME:
			if _point and t < PRESS and not _halt and not _only_lays:      # a short press takes it back
				return
			var to_go := f.cook.place.distance_to(_s.before())
			if to_go < _least - 0.02:
				_least = to_go
				_p = 0.0
			if t > 0.10 and to_go < 0.24 or t > 0.4 and _p > 0.2 or t > 2.5:      # there, or something is in the way
				if _short:
					_hand_pays = _payer()
					_lift(true, true)
					_go(SHORT)
				else:
					_more()
		LAY:
			_lay()
		STAND:
			if _p > 0.34:
				_go(WEIGH)
		ASIDE:
			if _p > 0.34:
				_more()
		WEIGH:                                               # the host has to see it first
			if _s.left() > 0 and _s.carries(f.cook).is_empty() or _p > 1.0:
				_mine = _s.carries(f.cook)
				_more()
		PAY:
			_pay(dt)
		SHORT:
			if _p > 1.1:
				_lift(false)
				_go(END)
		DOWN:
			if _p > 0.16:
				_after()
		WEAR:
			if _p > 0.34:
				_after()
		TAKE:
			_take_again()


## what comes next
func _more() -> void:
	_way = {}
	if _halt:
		_go(END)
		return
	var other := _s.basket()
	if other and other != _basket and not _mine.is_empty() and _s.left() == 0:      # a friend's, and paid: it makes room
		_hand_basket = maxi(_free_basket(), 0)
		var p := _s.before() + Vector2(_s._toward.z, -_s._toward.x) * 0.75
		_g.act("lay", [other.id, Transform3D(Basis(Vector3.UP, f.cook.yaw), Vector3(p.x, Clearing.high(p), p.y)), false])
		_basket = other
		_go(ASIDE)
		return
	if other == null or other == _basket or _s.left() == 0:
		var beside := 0.0
		if _g and _g.trug_of(f.cook.peer) and _trug_has():
			beside = 0.15
		for n in 2:
			var h := f.cook.hands[n]
			if h.held and _s.ware_of(h.held.kind) in _mine and not (n == 1 and h.held == f.cook.hands[0].held):
				if Market.paid_kind(_s.ware_of(h.held.kind)):
					_again[n] = Market.paid_kind(_s.ware_of(h.held.kind))
				_way[n] = [h.held, _place_on_tray(h, Vector2(beside, (0.10 if n else -0.10) if _both_have() else 0.0))]
		if _way:
			_go(LAY)
			return
		if beside > 0.0:
			_basket = _g.trug_of(f.cook.peer)
			_hand_basket = 1 if f.cook.hands[1].held == null else 0      # the arm it hangs on sets it down, and the other one is at the purse already
			_hand_pays = _payer()
			var side := -0.10 if not _s.on_tray.is_empty() else 0.0
			_g.act("lay", [_basket.id, Transform3D(Basis(Vector3.UP.cross(_s._toward), Vector3.UP, _s._toward), _s.on_tray_at(side, 0.0)), false])
			_go(STAND)
			return
	if _only_lays or _s.left() == 0:
		_go(END)
		return
	_hand_pays = _payer()
	_speed = clampf(_m.owing(_s) / LONG, FAST[0], FAST[1])
	_lift(true)
	_go(PAY)


func _trug_has() -> bool:
	return _g.trug_of(f.cook.peer).things.any(func(e: Dictionary) -> bool: return _s.ware_of(e.kind) in _mine)


func _both_have() -> bool:
	var h := f.cook.hands
	return h[0].held != null and h[1].held != null and h[0].held != h[1].held and _s.ware_of(h[0].held.kind) in _mine and _s.ware_of(h[1].held.kind) in _mine


func _payer() -> int:
	var j := _jar()
	if j:
		return j.number
	return 0 if f.cook.hands[0].held == null else 1


func _lift(up: bool, empty := false) -> void:
	if _jar():
		if empty:
			_s.tell("short")
	elif up or _s.payer == f.cook.kitchen.me():
		_m.lift(_s, up, empty)


## the hands lay down what they have
func _lay() -> void:
	for n: int in _way.keys():
		var h := f.cook.hands[n]
		var it: Item = _way[n][0]
		if not is_instance_valid(it) or h.held != it:
			_way.erase(n)
			continue
		var to: Transform3D = _way[n][1]
		if it.global_position.distance_to(to.origin) < 0.012 and _p > 0.2 or _p > 0.7:
			h.turned()
			it.follow(0.0)
			if h == f.hand():
				f._let_go_left()
			f.cook.kitchen.release(h)
			f.cook.kitchen.knock(it, "wood", clampf(0.25 + it.mass * 0.16, 0.25, 0.6))
			_way.erase(n)
	if _way.is_empty():
		if _g and _g.trug_of(f.cook.peer) and _trug_has():
			_more()
		else:
			_go(WEIGH)


func _pay(dt: float) -> void:
	if _halt:
		_lift(false)
		_go(END)
		return
	_k = move_toward(_k, 1.0, dt * 3.2)
	if _s.runs() if _jar() == null else _k > 0.8:
		_run += dt * _speed
		var n := mini(int(_run), mini(_m.owing(_s), _m.purse()))
		if n > 0:
			_run -= int(_run)
			_m.pay(_s, n)
			Sfx.buzz(8)
	if _p > 4.0 or _p > 0.5 and _m.purse() == 0 and _m.owing(_s) > 0:      # a friend has just spent it
		_lift(false)
		_go(END)


## Everything is paid: the basket comes back onto the arm, and today's cut into the hand
func _after() -> void:
	if not _mine.is_empty() and not _halt:
		_more()
		return
	if _basket and is_instance_valid(_basket) and _basket.worn == 0 and _g.trug_of(f.cook.peer) == null:
		_wear(_basket)
	elif _again:
		_go(TAKE)
	else:
		_go(END)


func _wear(t: Trug) -> void:
	_basket = t
	_hand_basket = 0 if f.cook.hands[0].held == null else 1
	_g.act("wear", [t.id])
	_go(WEAR)


## what the hands had laid down is theirs now, and they take it again: one after the other, or both at once
func _take_again() -> void:
	for n: int in _again.keys():
		var h := f.cook.hands[n]
		if h.held:
			_again.erase(n)
		elif h.reach_to == null or not is_instance_valid(h.reach_to) or h.reach_to.kind != _again[n]:
			for it in f.cook.kitchen.items:                  # the keeper has just handed it over
				if it.kind == _again[n] and it.holders.is_empty() and _s.over_tray(it.global_position) and f.cook.hands[1 - n].reach_to != it:
					var g := f._comes_to(h, it, it.global_transform, it.global_position)
					h.grip = it.global_transform.affine_inverse() * g[0]
					h.use = g[1]
					h.reach_to = it
					_p = minf(_p, 0.3)
					break
		elif h.aim.origin.distance_to((h.reach_to.global_transform * h.grip).origin) < 0.035 or _p > 0.7:
			f.cook.kitchen.grab(h, h.reach_to, h.grip)
			f.cook.kitchen.shift(h, h.use, 0.2, true)
			_again.erase(n)
	if _again.is_empty() or _p > 1.2:
		_go(END)


## where this hand is now, or what it holds
func _pose(h: Hand, dt: float) -> Transform3D:
	if h.held:
		if _way.has(h.number):
			var to: Transform3D = _way[h.number][1]
			return to.translated(Vector3.UP * 0.12 * (1.0 - smoothstep(0.08, 0.30, _p)))
		if h == _jar() and _step in [PAY, SHORT]:
			return _s.over_it(f.cook, Purse.MOUTH, smoothstep(0.0, 1.0, _k if _step == PAY else minf(1.0, _p * 3.2)))
		return f._in_hand(dt, h)
	if h.number == _hand_pays and _jar() == null and (_step in [PAY, SHORT, DOWN] or _step in [STAND, WEIGH] and not _only_lays and _hand_basket != _hand_pays):
		var n := _s.neck()
		return h.clasp(n[0], n[1], Stall.THICK)
	h.push = 0.0
	if h.number == _hand_basket and is_instance_valid(_basket) and _step in [STAND, WEAR, ASIDE]:
		h.mood = "fist"
		return _basket.global_transform * _basket.easy_grip(h.side, Vector3(0, Trug.HANDLE, 0), _basket.global_basis.inverse() * f._arm(_basket.global_position, h.side))
	if _step == TAKE and _again.has(h.number) and is_instance_valid(h.reach_to):
		h.mood = "reach"
		h.near = smoothstep(0.0, 0.25, _p)
		return h.reach_to.global_transform * h.grip
	h.mood = "rest"
	return f.cook.rest_place(h.number)


func pace() -> float:
	return _pace_of(f.hand())


func _pace_of(h: Hand) -> float:
	if h.held:
		return 0.14 if _way.has(h.number) else 0.28
	return 0.09 if _step in [PAY, SHORT] and h.number == _hand_pays else 0.12 if _step in [STAND, WEAR, TAKE, ASIDE] else 0.25


## a free place for it on the tray, near this one: to the right, towards you
func _place_on_tray(h: Hand, at: Vector2) -> Transform3D:
	var it := h.held
	var want := _s.on_tray_at(at.x, at.y)
	var b := f._lies(it, h.use, h.side, want, true)
	var shapes := f._outline(it)
	var low := INF
	for s: Array in shapes:
		low = minf(low, -ShapeMath.reach(s[0], Transform3D(b, Vector3.ZERO) * (s[1] as Transform3D), Vector3.DOWN))
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1 | Item.LAYER
	q.exclude = f._own()
	q.motion = Vector3.DOWN * 0.40
	var best := Transform3D(b, want + Vector3.UP * (0.003 - low))
	for i in 40:
		var p := at + Vector2.from_angle(i * 2.39996) * 0.045 * sqrt(i)
		p = p.clamp(Vector2.ONE * (0.06 - _s.half), Vector2.ONE * (_s.half - 0.06))
		var from := _s.on_tray_at(p.x, p.y) + Vector3.UP * (0.33 - low)
		var free := 1.0
		for s: Array in shapes:
			q.shape = s[0]
			q.transform = Transform3D(b, from) * (s[1] as Transform3D)
			free = minf(free, f._space().cast_motion(q)[0])
		if free > 0.75 and free < 1.0:                       # nothing lies there yet
			return Transform3D(b, from + Vector3.DOWN * (0.40 * free - 0.002))
	return best


func stands() -> Variant:
	return _s.before() if _step not in [END, WEAR, TAKE] and is_instance_valid(_s) and not (_step == COME and _point and t < PRESS) else null


func work_at() -> Vector3:
	if not is_instance_valid(_s):
		return looks()
	var tray := _s.on_tray_at(0.0, 0.0) + Vector3.UP * 0.10
	var to := _s.bowl_at() + Vector3.UP * 0.05 if _step in [PAY, SHORT, DOWN] else tray
	return tray.lerp(_s.bowl_at(), 0.5).lerp(to, 0.65)


func near() -> float:
	return 0.86


func end(_moved: float, seconds: float) -> void:
	if _step == END:
		return
	if seconds >= PRESS:
		_halt = true
	elif is_instance_valid(_point) and _step == COME:
		if _point is Trug:
			if _g.trug_of(f.cook.peer) == null:
				_wear(_point)
				return
		else:
			_want = _point
		_go(END)
	else:
		_only_lays = not _mine.is_empty()


func grabs() -> Item:
	return _want if is_instance_valid(_want) else null


func busy() -> bool:
	return _step != END and t < 9.0


func lost() -> bool:
	return not is_instance_valid(_s) or _step == END and _p > 0.12


func forget() -> void:
	if is_instance_valid(_s) and is_instance_valid(_m) and _step != END:
		_lift(false)
	_step = END
	for h: Hand in f.cook.hands:
		if h.held == null:
			h.push = 0.0
