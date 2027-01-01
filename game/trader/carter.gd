class_name Carter
extends Neighbour
## Whoever goes through the land with a cart full of boxes: the farmer leads a horse before it (farmer.gd), the trader pulls it by hand (trader.gd). The way is one
## line and the clock says how far along it everything is, see cart_line.gd. Here is how that looks as long as the cart rolls: it waits for cooks and for other
## carts in its way, is a bit faster when it is late, and creaks.

const STRIDE := Carrier.STRIDE                               # metres a second at a pace of 1, measured
const WALKS := 1.30                                          # metres a second without the cart
const PATIENT := 5.0                                         # seconds it waits for somebody who stands in its way, then it goes on slowly,
const VERY := 90.0                                           # and for a cart that stands there

var rounds: Rounds
var cart: GoodsCart
var _at := 0.0                                               # so many metres along its line
var _fast := 0.0                                             # and how fast that goes
var _leads := false                                          # the cart goes along with it
var _blocked := 0.0
var _shut := false
var _last := 0.0                                             # where on the line this walk ends
var _creaks := 0.0
var _secs := 0.0                                             # the clock one picture ago
var _lost := 0.0                                             # seconds the clock has run ahead of what moves


func _line() -> CartLine:
	return null


## While a device loads the land its clock stands still, and then it runs faster until it agrees with the host's again. Nobody can walk that fast. So it hurries a bit
## where somebody looks, and where nobody does it is simply where it ought to be
func _process(dt: float) -> void:
	var now := CartLine.secs()
	_lost = clampf(_lost + now - _secs - dt, 0.0, 9.0) if absf(now - _secs) < 9.0 else 0.0
	_secs = now
	if _lost > 2.0 and not inside and _nobody_looks():
		_lost = 0.0
		begin()
	super(dt)


## what belongs to it and hasn't been brought into the land yet goes with it
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for n: Variant in _own():                            # without a type: it may be gone already
			if is_instance_valid(n) and n.get_parent() == null:
				n.free()


func _own() -> Array:
	return [cart]


## takes the rope or the shafts into its hands, if it hasn't yet
func _gets_ready(_run_: int) -> bool:
	return true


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


# ------------------------------------------------------------ while it rolls

## called every picture: how far along is it now?
func _goes_along(dt: float) -> void:
	var was := _at
	if _leads and walking():
		_at = _line().led_to(Vector2(spot.x, spot.z), _at, _last)
	_fast = lerpf(_fast, (_at - was) / maxf(dt, 0.001), 1.0 - exp(-10.0 * dt)) if _leads and walking() else move_toward(_fast, 0.0, dt * 2.0)
	_all_go(dt)
	_rolls((_at - was) / maxf(dt, 0.001), dt)


func _all_go(_dt: float) -> void:
	var l := _line()
	cart.goes(l.axle(_at), l.turned(_at))


## with a cart behind it there is no bend round anybody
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


func _leads_on(w: Dictionary, run: int) -> void:
	var l := _line()
	if not await _gets_ready(run): return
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


# ------------------------------------------------------------ and on foot round it

## it walks through these and is there at this second of the day, or as soon as it can
func _walks(points: Array, facing: float, goal: float, run: int) -> bool:
	walk(points, facing)
	while walking():
		pace = clampf(left_to_go() / maxf(0.2, goal - CartLine.secs()), WALKS * 0.6, WALKS * 1.5) / STRIDE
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


## Its work is done: it waits until nobody looks
func _waits_unseen(run: int) -> bool:
	see(null)
	while not _nobody_looks():
		tilt = Vector3(0.05, _luck.randf_range(-0.6, 0.6), 0)
		if not await rest(1.0, run): return false
	tilt = Vector3.ZERO
	return true


func _nobody_looks() -> bool:
	var l := _line()
	return _unseen(_v(l.walker(_at))) and _unseen(_v(l.puller(_at))) and _unseen(_v(l.axle(_at)))
