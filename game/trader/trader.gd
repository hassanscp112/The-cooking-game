class_name Trader
extends Carter
## The one with the small cart. Now and then it comes by the camp: pulls the cart along the road, lets it down beside the camp so that its boxes are low towards it,
## and sells from it until the afternoon. Where it is at which second says trader_way.gd; that it comes, and when it goes, says the host, see rounds.gd. While it
## sells there is a KeeperTrader in its place.

const KIND := "trader"
const DOWN := 0.45                                           # seconds: the cart down on its legs, and up again

var stand: CartStand
var keeper: KeeperTrader
var _sells := false                                          # it has let go of the cart
var _down := 0.0


func _init(number_ := 0) -> void:
	super(number_)
	cart = GoodsCart.new(GoodsCart.SMALL)
	cart.name = "TradersCart"


func _enter_tree() -> void:
	super()
	add_to_group("passes")                                   # the gates of the road open for it


func _line() -> CartLine:
	return TraderWay.line()


## It is a day on which it comes, and it has these goods with it. `left`: so much is in its boxes when it goes on
func comes_with(goods: Array) -> void:
	if cart.get_parent() == null:
		cart.kitchen = kitchen
		rounds.add_child(cart)
		cart.add_to_group("passes")
	_no_stand()
	stand = CartStand.new(cart, goods)
	cart.add_child(stand)
	stand.shows(true)
	var l := _line()
	lives_at(_v(l.puller(0.0)), l.turned(0.0))
	door = home
	door_yaw = home_yaw - PI
	begin()


func _no_stand() -> void:
	_no_keeper()
	if stand:
		stand.queue_free()
		stand = null


func _no_keeper() -> void:
	if keeper:
		keeper.queue_free()
		keeper = null


## nothing is known of it today, or it is far away again
func stays_away() -> void:
	_no_stand()
	inside = true
	cart.hides(true)
	new_run()


func _is_day() -> bool:
	return stand != null and not _line().plan.is_empty() and CartLine.secs() < _line().plan[-1].t1 + 4.0


func _hides() -> bool:
	return inside or keeper != null


func begin() -> void:
	inside = not _is_day()
	_no_keeper()
	_fast = 0.0
	if inside:
		cart.hides(true)
		return
	_is_there_already()
	_live()


func _is_there_already() -> void:
	var l := _line()
	var secs := CartLine.secs()
	var i := l.now(secs)
	_at = l.metres(secs)
	_fast = 0.0
	_sells = i >= 0 and i < l.plan.size() and l.plan[i].what == "sells"
	_leads = not _sells
	_down = 1.0 if _sells else 0.0
	cart.down = _down
	_all_go(0.0)
	if _sells:
		_at_its_place()
	else:
		stand_at(_v(l.puller(_at)), l.turned(_at))
	_hands()
	cart.hides(not _near)


func _at_its_place() -> void:
	var p := _from_cart(CartStand.KEEPER)
	stand_at(Vector3(p.x, 0, p.z), cart.yaw + PI * 0.5)
	if keeper == null and rounds.is_open():
		keeper = KeeperTrader.at(stand, kitchen)
		rounds.has_keeper(keeper)


func _cart_stands() -> bool:
	return stand != null and not inside and not _leads and absf(_at - _line().at.stand) < 0.05 and cart.down > 0.95


## the host asks: does it stand where it sells, behind its scale?
func is_there() -> bool:
	return _cart_stands() and _sells


## and everybody, before it is opened: wherever the cart is on this device, now it stands there
func has_to_be_there() -> void:
	if not _cart_stands():
		begin()
		_at = _line().at.stand
		_leads = false
		_sells = true
		_down = 1.0
		cart.down = 1.0
		_all_go(0.0)


func _process(dt: float) -> void:
	super(dt)
	if inside:
		cart.hides(true)
		return
	cart.hides(not _near)
	if keeper or not _near:
		return
	_down = move_toward(_down, 0.0 if _leads else 1.0, dt / DOWN)
	cart.down = smoothstep(0.0, 1.0, _down)
	_goes_along(dt)


# ------------------------------------------------------------ its hands

func _hands() -> void:
	for s in 2:
		hands[s].jump(_on_shaft.bind(s) if _leads else hang.bind(s))
	_bears()


func _bears() -> void:
	lean = Vector3(0.20, 0, 0) if _leads else Vector3.ZERO
	close = Vector2(0.92, 0.92) if _leads else Vector2(0.35, 0.35)


func _on_shaft(s: int) -> Transform3D:
	var k: float = Puppet.SIGN[s]
	var t := global_transform.affine_inverse() * cart.global_transform
	var along := (t.basis * Vector3(0, 0, -1)).normalized()
	return grip(s, t * (cart.kind.grip * Vector3(k, 1, 1)) + Vector3(k * 0.012, 0.055, 0.045), (Vector3(-k * 0.30, -0.80, -0.35) + along * 0.25).normalized(), Vector3(-k, -0.35, 0.10))


# ------------------------------------------------------------ one thing after the other

func _live() -> void:
	var run := new_run()
	await get_tree().process_frame
	if CartLine.secs() < 3.0 + _line().plan[0].t0 and not _nobody_looks():      # somebody is standing just there: it waits behind the bend until they look away
		inside = true
		if not await _until(_nobody_looks, run): return
		inside = false
		_is_there_already()
	while is_inside_tree() and run == _run:
		await _day(run)
		if run != _run or not is_inside_tree(): return
		if not _is_day():
			if not await _waits_unseen(run): return
			inside = true
			cart.hides(true)
			return


func _day(run: int) -> void:
	var l := _line()
	var secs := CartLine.secs()
	var i := l.now(secs)
	if i >= l.plan.size():
		if _at < l.long() - 0.3:
			await _leads_on({to = l.long(), fast = TraderWay.PULLS, t1 = secs + 1.0}, run)
		else:
			await rest(0.5, run)
	elif i < 0:
		await rest(0.5, run)
	elif l.plan[i].what == "goes" or rounds.today.camp.get("left", -1.0) >= 0.0:      # also while it packs up
		await _leads_on(l.plan[i] if l.plan[i].what == "goes" else l.plan[i + 1], run)
	else:
		await _stands(run)


## lets the cart down and goes round its shafts to the scale. There somebody takes over who looks just the same
func _stands(run: int) -> void:
	if _leads:
		_leads = false
		_fast = 0.0
		_heard("wood", cart.grip(0), 0.5)
		if not await rest(0.5 * TEMPO, run): return
		for s in 2:
			hangs(s, 0.45)
		_bears()
		if not await rest(0.5 * TEMPO, run): return
	if not _sells:
		if not await _walks(_rest_from(Array(TraderWay.round_the_shafts())), cart.yaw + PI * 0.5, CartLine.secs() + 4.5, run): return
		_sells = true
	if not await _until(rounds.is_open, run): return
	if keeper == null:
		_at_its_place()
	await _until(func() -> bool: return not rounds.is_open(), run)


func _gets_ready(run: int) -> bool:
	if _leads:
		return true
	_no_keeper()
	visible = _near
	if _sells:
		_hands()
		if not await rest(0.4, run): return false
		var list := Array(TraderWay.round_the_shafts())
		list.reverse()
		if not await _walks(_rest_from(list), cart.yaw, CartLine.secs() + 4.5, run): return false
		_sells = false
	see(null)
	for s in 2:
		hands[s].go(_on_shaft.bind(s), 0.45)
	lean = Vector3(0.42, 0, 0)
	close = Vector2(0.92, 0.92)
	if not await rest(0.55 * TEMPO, run): return false
	_leads = true
	_heard("wood", cart.grip(0), 0.45)
	_bears()
	return await rest(0.5 * TEMPO, run)
