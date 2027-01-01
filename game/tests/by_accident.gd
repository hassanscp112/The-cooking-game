extends "res://tests/camp.gd"
## Nobody packs or unpacks the camp by accident (Hassan, 2027-01-01). Stands all round the carts and the tripod, points at everything that can be seen from there,
## and says wherever a press would do something with the camp instead of cooking:
##   godot --headless --fixed-fps 60 res://tests/by_accident.tscn -- cooking journey          (the same with KITCHEN=1, and half, arrives, first)

const GRID := Vector2i(22, 15)

var at_sign := 0


## every place where a cook stands: [where, what one looks at]
func _stances() -> Array:
	var out := []
	var beds := [OpenCart.PARKED if not t.train.there() else t.cart.global_transform]
	if t.train.there():
		beds.append(t.train.cart().cart.global_transform)
	for bed: Transform3D in beds:
		for x: float in [-1.9, -1.2, -0.5, 0.2, 0.9, 1.6]:
			for s: float in [-1.0, 1.0]:
				out.append([bed * Vector3(x, 0, s * (OpenCart.HALF.y + 0.42)), bed * Vector3(x * 0.95, 1.0, 0)])
				out.append([bed * Vector3(x, 0, s * (OpenCart.HALF.y + 1.3)), bed * Vector3(x * 0.9, 1.3, 0)])
		for z: float in [-0.5, 0.0, 0.5]:
			out.append([bed * Vector3(-OpenCart.HALF.x - 1.1, 0, z), bed * Vector3(-OpenCart.HALF.x - 0.3, 1.0, 0)])
			out.append([bed * Vector3(-OpenCart.HALF.x - 2.0, 0, z), bed * Vector3(-OpenCart.HALF.x - 0.3, 0.9, 0)])
	var fire := Clearing.FIRE
	for i in 12:
		for far_: float in [1.15, 1.7, 2.6]:
			out.append([fire + Basis(Vector3.UP, TAU * i / 12.0) * Vector3(0, 0, far_), fire + Vector3.UP * (0.7 if i % 2 else 1.1)])
	return out.filter(func(o: Array) -> bool: return k.way_for(Vector2(o[0].x, o[0].z), Vector2(o[0].x, o[0].z), 0.0).distance_to(Vector2(o[0].x, o[0].z)) < 0.05)


func _outlined() -> Array:
	var out := t._outlines.keys().filter(func(q: Array) -> bool: return t._outlines[q].visible).map(func(q: Array) -> String: return "%s at %s" % q)
	return out


## Look around from everywhere. Gives back {what would happen -> [how often, over what, from where]} for all that belongs to the camp
func scan() -> Dictionary:
	var out := {}
	var mine := [t.pot, t.poles]
	var places := _stances()
	var all := 0
	at_sign = 0
	for o: Array in places:
		c.stride = Stride.new()
		c.place = Vector2(o[0].x, o[0].z)
		c.stride.feet = Clearing.high(c.place)
		await see(o[1], 0.12)
		await frames(2)
		var size := f.at * 2.0
		for y in GRID.y:
			for x in GRID.x:
				f.at = Vector2((x + 0.5) / GRID.x, (y + 0.5) / GRID.y) * size
				f._see()
				all += 1
				var on_: Variant = f._hit.get("collider")
				if on_ == t.board.body:
					at_sign += 1
					if f._job is EasyJob and not job_() in ["a_sign.gd", "a_kitchen_haul.gd"]:
						out["%s over the sign" % job_()] = [out.get("%s over the sign" % job_(), [0])[0] + 1, o[0]]
				elif f._job is EasyJob:
					var over_: String = "nothing" if on_ == null else on_.kind if on_ is Item else "ground or wood"
					var key := "%s over %s" % [(f._job as EasyJob).word(), over_ if not on_ in mine else over_ + " (its own)"]
					if not out.has(key):
						out[key] = [0, o[0], o[1]]
					out[key][0] += 1
		f.at = size * 0.5
		f._see()
		await frames(2)
		for l: String in _outlined():
			out["outline of %s" % l] = [out.get("outline of %s" % l, [0])[0] + 1, o[0]]
	print("looked %d times from %d places, %d times at the sign" % [all, places.size(), at_sign])
	return out


func _say(out: Dictionary) -> void:
	var keys_ := out.keys()
	keys_.sort()
	for key: String in keys_:
		print("  %-60s %4d  %s" % [key, out[key][0], out[key].slice(1)])


## the evening goes on: nobody wants to go anywhere. And then the sign is turned, by hand
func cooking() -> void:
	await frames(20)
	check("the sign says CAMP", not t.packing and t.board._a == 0.0, [t.packing, t.board._a])
	check("nothing is outlined", _outlined().is_empty(), _outlined())
	check("there is no row of steps", t.steps().filter(func(o: Dictionary) -> bool: return o.part < 1.0).is_empty(), t.steps())
	var out := await scan()
	_say(out)
	check("while one cooks nothing of the camp comes between", out.is_empty(), "%d kinds" % out.size())
	await by_hand(true)
	out = await scan()
	_say(out)
	var steals := out.keys().filter(func(q: String) -> bool: return not q.ends_with("ground or wood") and not q.ends_with("nothing") and not q.ends_with("(its own)") and not q.begins_with("outline"))
	check("and while one packs every loose thing is still a loose thing", steals.is_empty(), steals)
	check("there is something to pack", out.has("Pack the tripod over ground or wood"), out.keys())
	await board_()
	await by_hand(false)
	check("nothing is outlined any more", _outlined().is_empty(), _outlined())
	await see(leg_())
	await frames(3)
	check("and a leg of the tripod is only a leg", not f._job is EasyJob, job_())


## One walks up to the sign and holds
func by_hand(road: bool) -> void:
	c.stride = Stride.new()
	var by := t.cart.global_transform * (CampSign.AT + Vector3(-0.25, 0, -1.3))
	c.place = Vector2(by.x, by.z)
	c.stride.feet = Clearing.high(c.place)
	await secs(0.2)
	await see(t.board.global_position)
	await frames(3)
	check("the sign has its ring", job_() == "a_sign.gd", [job_(), f._hit.get("collider"), f._hit.get("position")])
	print("  it says: ", f._job.word() if f._job is EasyJob else "")
	var secs_ := await hold(t.board.global_position, func() -> bool: return t.packing == road)
	check("turned in one short hold", secs_ > 0.3 and secs_ < 2.0, [snappedf(secs_, 0.01), how()])
	check("and nothing jumped", smooth(), fastest)
	await secs(1.2)
	check("it hangs still and says %s" % ("ROAD" if road else "CAMP"), absf(t.board._a - float(road)) < 0.01 and t.packing == road, [t.board._a, t.packing])
	check("the hands are empty", f.hand().held == null and f.other().held == null and f.state == FlatHands.FREE, how())


## Hassan's own one: the cutting board lies right over the hook for the cauldron, and its outline goes all round it. From everywhere it is the board that one takes
func board_() -> void:
	var it := k.thing(0)
	var was := it.global_transform
	var bed := t.cart.global_transform
	if Vector2((bed.affine_inverse() * was.origin).x, 0).x > -OpenCart.HALF.x:                # once there is a kitchen it lies there
		return
	var miss := 0
	var all := 0
	for from: Array in [[Vector3(-1.9, 0, -1.25), 0.0], [Vector3(-3.0, 0, 0), 0.0], [Vector3(-2.3, 0, 1.3), 0.0], [Vector3(-3.2, 0, -0.8), 0.0]]:
		var q := bed * (from[0] as Vector3)
		c.stride = Stride.new()
		c.place = Vector2(q.x, q.z)
		for x: float in [-0.13, 0.0, 0.13]:
			for z: float in [-0.17, 0.0, 0.17]:
				await see(was * Vector3(x, 0.02, z), 0.1)
				await frames(2)
				if f._hit.get("collider") != it:
					continue
				all += 1
				if f.job != "take":
					miss += 1
					print("  MISS from ", from[0], " at ", Vector2(x, z), " ", f.job, " ", job_())
	check("the cutting board over the cauldron's hook can be taken from everywhere", all > 12 and miss == 0, [miss, all])
	await see(was.origin)
	await frames(3)
	await press()
	await secs(0.5)
	check("and it is in the hand", f.hand().held == it or f.other().held == it, how())
	check("nobody has packed anything", t.pot.where == "chain" and t.poles.where == "stand", how())
	for h: Hand in c.hands:
		if h.held:
			k.release(h)
	it.global_transform = was
	it.reset_physics_interpolation()
	await secs(0.3)


## The pot is on the cart already, and then one rather stays. And a friend turns the sign while somebody packs
func half() -> void:
	await by_hand(true)
	c.place = Vector2(0.9, -2.6)
	await see(leg_())
	await press(6.0)
	check("the pot is on the cart", t.pot.where == "cart" and t.poles.where == "stand", how())
	await by_hand(false)
	await sets_up_()
	check("it is a camp again", t.stands() and t.pot.where == "chain" and Journey.warm() and not t.something_away(), how())
	await turn_(true)
	c.place = Vector2(0.9, -2.6)
	await see(leg_())
	f.grip = true
	await secs(1.0)
	check("somebody packs", job_() == "a_travel_pack.gd" and f.state == FlatHands.WORK, how())
	t.act("sign", [false])
	await secs(1.0)
	check("the sign is turned back: they stop", f.state != FlatHands.WORK or not f._job.on, how())
	f.grip = false
	await secs(1.0)
	check("and nothing is held or lost", t.pot.holders.is_empty() and t.poles.holders.is_empty(), how())
	await sets_up_()


## At a new place nothing shows before the sign is turned. And whoever drives on turns it by driving
func arrives() -> void:
	await _gone(Vector2(8.4, 9.0), Vector2(0, 1))
	t.act("sign", [true])
	await frames(5)
	check("ROAD at a new place", t.packing and not t.home(), t.packing)
	check("nothing is outlined", _outlined().is_empty() and not t.rolls._ghost.visible, _outlined())
	var out := await scan()
	_say(out)
	check("and nothing shows", out.is_empty(), out.keys())
	await by_hand(false)
	await secs(0.2)
	check("now one sees where the tripod goes", _outlined() == ["poles at stand"] or t.rolls._ghost.visible, _outlined())
	await _on_seat(0)
	f.walk = Vector2(0, -1)
	await secs(0.8)
	f.walk = Vector2.ZERO
	check("the driver drives on, and it says ROAD", t.packing and t.v > 0.2, [t.packing, t.v, t.holds_us()])
	await secs(3.0)


## The first evening: nothing has to be turned, and nothing can be
func first() -> void:
	var fire := (k.get_node("Journey") as Journey).fire
	fire.unpack({stones = 2, kindled = true, burns = true, poles = 0.0})
	t._begin()
	await frames(10)
	check("the poles lie beside the fire, and their outline stands over it", t.poles.where == "" and "poles at stand" in _outlined() and not t.packing, [how(), _outlined()])
	var by := t.cart.global_transform * (CampSign.AT + Vector3(-0.25, 0, -1.3))
	c.place = Vector2(by.x, by.z)
	await see(t.board.global_position)
	await frames(3)
	check("the sign waits", job_() == "a_sign.gd" and f._job.why_not() == "First set up this camp", [job_(), f._job.why_not() if f._job is EasyJob else ""])
	await hold(t.board.global_position, func() -> bool: return t.packing, 1.5)
	check("and can't be turned", not t.packing, t.packing)
	c.place = Vector2(0.9, -2.9)
	var secs_ := await hold(t.spot() + Vector3.UP, func() -> bool: return t.stands() and t.pot.where == "chain", 12.0)
	check("the tripod stands in one hold", secs_ > 0.0, [secs_, how()])
	await frames(5)
	check("now the sign can be turned", t.sign_waits() == "", t.sign_waits())


# ------------------------------------------------------------ pictures: OUT=folder ... -- looks journey

func looks() -> void:
	var dir := OS.get_environment("OUT")
	main.hud.visible = true
	hour(float(OS.get_environment("HOUR")) if OS.has_environment("HOUR") else 16.0)
	var bed := t.cart.global_transform
	for shot: Array in [["by", Vector3(2.0, 0, -1.55), CampSign.AT], ["cooks", Vector3(1.2, 0, -1.35), Vector3(1.5, 1.0, -0.4)], ["far", Vector3(0.9, 0, -4.2), Vector3(1.2, 0.9, 0)], ["front", Vector3(4.4, 0, -2.6), Vector3(1.9, 0.9, 0)]]:
		var q := bed * (shot[1] as Vector3)
		c.stride = Stride.new()
		c.place = Vector2(q.x, q.z)
		await see(bed * (shot[2] as Vector3), 0.4)
		await secs(0.5)
		await _snap(dir + "/%s.png" % shot[0], Vector3.INF, Vector3.ZERO)
	var q := bed * Vector3(2.0, 0, -1.55)
	c.stride = Stride.new()
	c.place = Vector2(q.x, q.z)
	await see(t.board.global_position)
	f.grip = true
	for i in 7:
		await secs(0.14)
		await _snap(dir + "/turn%d.png" % i, Vector3.INF, Vector3.ZERO)
	f.grip = false
	await secs(1.2)
	await _snap(dir + "/road.png", Vector3.INF, Vector3.ZERO)
	await see(leg_())
	await secs(0.3)
	await _snap(dir + "/pack.png", Vector3.INF, Vector3.ZERO)


# ------------------------------------------------------------ film: --write-movie OUT.avi --fixed-fps 30 ... -- film sign journey

## All through the cook's own eyes: the cutting board is taken, the tripod is looked at, the sign is turned, the board is taken again, the tripod is packed, and the
## sign says CAMP again
func film_sign() -> void:
	var it := k.thing(0)
	var was := it.global_transform
	await go_to(from_cart(c.head).x, -2.2, was.origin)
	await go_to(-2.55, -1.35, was.origin)
	roll(true)
	await secs(0.5)
	await _takes(it, was)
	await go_to(-0.2, -2.7, leg_())
	await see(leg_(), 0.5)
	await secs(1.2)
	await go_to(2.0, -2.2, t.board.global_position)
	await hold(t.board.global_position, func() -> bool: return t.packing)
	await secs(1.3)
	await go_to(-2.55, -1.35, was.origin)
	await _takes(it, was)
	await go_to(-0.2, -2.7, leg_())
	await pack_()
	await secs(0.6)
	await go_to(2.0, -2.2, t.board.global_position)
	await hold(t.board.global_position, func() -> bool: return not t.packing)
	await secs(1.0)
	await go_to(0.3, -2.9, t.spot() + Vector3.UP)
	await sets_up_()
	await secs(1.0)
	roll(false)


func _takes(it: Item, was: Transform3D) -> void:
	await see(was.origin + was.basis.x * 0.1, 0.5)
	await secs(0.5)
	print("TAKES ", f.job, " ", job_())
	await press()
	await secs(0.9)
	await see(was.origin, 0.3)
	await press()
	await secs(0.9)
	print("LAID ", it.holders, " ", it.global_position.distance_to(was.origin))
