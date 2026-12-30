extends "res://tests/moving.gd"
## Somebody who presses everything, as fast and as senselessly as friends do. A release build dies without a word where a check only
## prints SCRIPT ERROR, so whatever is printed here is a crash for a player:
##   godot --headless --fixed-fps 60 res://tests/monkey.tscn -- seed=3 secs=600 [host=2 | join=127.0.0.1]      (host=2: waits for two cooks)
##   tests/monkey.sh [SECS] [SEEDS..]      several seeds, and at the end every error once with how often it came
## Every step is printed with a number, the last ones before an error say how to get there.

var _dice := RandomNumberGenerator.new()
var _over_at := 0.0
var _steps := 0
var _did := {}                                               # how often each work was really begun


func tests() -> Array[Callable]:
	return [_all]


func old_table() -> bool:
	return false


var _sick := {}


## a place that is no number any more spreads from one thing to the next, and to friends: who had it first?
func _process(dt: float) -> void:
	super(dt)
	if k == null or _sick.size() > 6:
		return
	for it: Item in k.items:
		if is_instance_valid(it) and not _sick.has(it.id) and not (it.global_transform.is_finite() and it.linear_velocity.is_finite() and it._goal.is_finite()):
			_sick[it.id] = true
			print("NOT A NUMBER: %s %d %s goal %s v %s, held %s, inside %s, mine %s, shelved %s, freeze %s, dt %s" % [it.kind, it.id, it.global_transform, it._goal, it.linear_velocity, it.holders.map(func(h: Hand) -> int: return h.cook.peer), it.inside, it.mine(), it.shelved, it.freeze, dt])
	for who: Cook in k.cooks.values():
		if not _sick.has(who) and not (who.head.is_finite() and who.place.is_finite()):
			_sick[who] = true
			print("NOT A NUMBER: cook %d %s %s" % [who.peer, who.head, who.place])
		for h in who.hands:
			if not _sick.has(h) and not (h.aim.is_finite() and h.shown.is_finite() and h.grip.is_finite()):
				_sick[h] = true
				print("NOT A NUMBER: hand %d of %d, aim %s shown %s grip %s" % [h.number, who.peer, h.aim, h.shown, h.grip])


func arg(name_: String, or_: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(name_ + "="):
			return a.get_slice("=", 1)
	return or_


func _ready() -> void:
	process_priority = 1000
	_dice.seed = int(arg("seed", "1")) * 7919
	seed(_dice.randi())
	get_tree().root.add_child.call_deferred(main)
	await wait(0.5)
	k = main.kitchen
	main.mouse.set_process(false)
	if arg("join", ""):
		await wait(2.0)
		main.go(arg("join", ""))
		while k.my_cook() == null or k.cooks.size() < 2:
			await wait(0.1)
	else:
		main.start()
		while k.cooks.size() < int(arg("host", "1")):
			await wait(0.1)
	f = k.flat
	c = k.my_cook()
	await wait(1.0)
	var l := k.get_node_or_null("Liquids") as Liquids
	if l and arg("join", "") == "":                          # something to eat, to pour and to dip into
		for v: Item in k.items:
			if v.is_vessel() and l.brews.has(v.id) and _dice.randf() < 0.45:
				l.brews[v.id].add({water = Hollow.of(v).room * _dice.randf_range(0.2, 0.9)}, _dice.randf_range(20.0, 95.0))
	await _all()
	print("monkey: %d steps, %s" % [_steps, _did])
	get_tree().quit()


func say(what: String) -> void:
	_steps += 1
	print("%d %s  | %s %s + %s, %s over %s" % [_steps, what, FlatHands.WORDS[f.state], f.hand().held.kind if f.hand().held else "-", f.other().held.kind if f.other().held else "-", f.job, f.over.kind if is_instance_valid(f.over) else "-"])


func _all() -> void:
	var until := Time.get_ticks_msec() + int(float(arg("secs", "120")) * 1000.0)
	while Time.get_ticks_msec() < until:
		if k.my_cook() == null:
			print("monkey: no cook any more")
			return
		c = k.my_cook()
		if _dice.randf() < 0.45:
			await _purpose()
		else:
			await _step()
		if _steps > _tidy_at and arg("join", "") == "":
			_tidy_at = _steps + 300
			k.tidy()
			say("everything home")


var _tidy_at := 300
var _pairs := []                                             # [what was in the hand, what it could be used on], as found so far


## straight into the hand, wherever it was
func _give(h: Hand, it: Item) -> bool:
	if h.held:
		k.release(h)
	if not is_instance_valid(it) or it.inside or it.carrier or it.holders or it.card.has("hangs") or it.card.has("fixed") or it is Haul or it.global_position.y < -20.0 or it.get("on_body"):
		return false
	if it.shelved:
		it.shelve(false)
	h.grip = it.easy_grip(h.side, Vector3.ZERO, Vector3.BACK)
	k.grab(h, it, h.grip)
	if it.card.has("two"):
		var o: Hand = c.hands[1 - h.number]
		if o.held:
			k.release(o)
		o.grip = it.easy_grip(o.side, Vector3.RIGHT * o.side * it.wide(), Vector3.BACK)
		k.grab(o, it, o.grip)
	return h.held == it


## a tool in the hand, something else in the other one, and what the tool is for: that is begun, and then something comes in between
func _purpose() -> void:
	if f.state not in [FlatHands.FREE, FlatHands.CARRY]:
		await _step()
		return
	var known: Array = _some(_pairs) if _pairs and _dice.randf() < 0.6 else []
	var bare := _dice.randf() < 0.15
	var it: Item = thing(known[0]) if known and known[0] else _some(k.items)
	if known and known[0] == "":
		bare = true
	if not is_instance_valid(it):
		return
	var from := it.home.origin
	for h: Hand in [f.other(), f.hand()]:
		if h.held:
			k.release(h)
	if not bare and not _give(f.hand(), it):
		return
	if not bare and _dice.randf() < 0.6 and not it.card.has("two"):
		var also: Item = _some(k.items)
		if is_instance_valid(also) and not also.card.has("two") and also != it:
			_give(f.other(), also)
	await wait(0.1)
	for i in 14:
		var to: Item = null
		if known:
			to = _some(k.items.filter(func(o: Item) -> bool: return o.kind == known[1]))
		elif i < 9:
			to = _some(k.items.filter(func(o: Item) -> bool: return o != it and o.global_position.distance_to(from) < 1.6))
		else:
			to = _some(k.items)
		if not is_instance_valid(to) or not to.is_inside_tree() or to.global_position.y < -20.0:
			continue
		await _near_to(to.global_position)
		if f.job not in ["", "put", "take", "drop", "swap", "offer"]:
			break
	if f.job in ["", "put", "take", "drop", "swap"] and _dice.randf() < 0.8:
		return
	var pair := [f.hand().held.kind if f.hand().held else "", f.over.kind if is_instance_valid(f.over) else ""]
	if pair[1] and pair not in _pairs:
		_pairs.append(pair)
	for n in 1 + _dice.randi() % 3:
		if _dice.randf() < 0.6:
			await _click()
		else:
			await _press()
		await wait(_dice.randf_range(0.0, 1.2))
		var r := _dice.randf()
		if r < 0.35:
			say("swaps early")
			f.swap = true
		elif r < 0.41:
			say("puts it away early")
			f.back = true
		elif r < 0.48:
			say("throws early")
			f.hurl = true
			await wait(_dice.randf_range(0.02, 0.4))
			f.hurl = false
		elif r < 0.55:
			say("walks away early")
			f.walk = Vector2(0, 1)
			await wait(0.4)
			f.walk = Vector2.ZERO
		elif r < 0.65 and f.hand().held and not f.hand().held.card.has("two"):
			say("loses it early")
			k.release(f.hand())
		elif r < 0.72 and _eaten_up(f.over):
			say("the other is gone")
			k.vanish(f.over)
		elif r < 0.80:
			f.look = Vector2(_dice.randf_range(-0.8, 0.8), _dice.randf_range(-0.4, 0.4))
		await wait(_dice.randf_range(0.02, 0.5))


## a friend can have eaten it or used it up in any moment
func _eaten_up(it: Variant) -> bool:
	return is_instance_valid(it) and it is Food and not it is Animal and it.on_body == null and it.mine()


func _some(from: Array) -> Variant:
	return from[_dice.randi() % from.size()] if from else null


## a place to stand from which this one is near
func _near_to(p: Vector3) -> void:
	var a := _dice.randf() * TAU
	for i in 8:
		var q := Vector2(p.x, p.z) + Vector2.from_angle(a + i * PI / 4) * _dice.randf_range(0.65, 1.0)
		if k.room_for(q, q, Clearing.high(q)).distance_to(q) < 0.05:
			await stand(q.x, q.y, p)
			return
	await stand(p.x, p.z + 0.9, p)


func _step() -> void:
	var r := _dice.randf()
	if r < 0.30 or f.over == null and r < 0.45:               # to something else
		var it: Item = _some(k.items)
		if is_instance_valid(it) and it.is_inside_tree() and it.global_position.y > -20.0:
			await _near_to(it.global_position)
			say("to " + it.kind)
	elif r < 0.36:                                             # a look round
		f.look = Vector2(_dice.randf_range(-0.5, 0.5), _dice.randf_range(-0.3, 0.3))
		await wait(0.1)
	elif r < 0.40:
		f.walk = Vector2.from_angle(_dice.randf() * TAU)
		f.sprint = _dice.randf() < 0.3
		f.hop = _dice.randf() < 0.3
		say("walks")
		await wait(_dice.randf_range(0.2, 0.9))
		f.walk = Vector2.ZERO
	elif r < 0.62:
		await _click()
	elif r < 0.84:
		await _press()
	elif r < 0.87:
		say("puts it away")
		f.back = true
		await wait(0.05)
	elif r < 0.885:
		say("all orders")
		main.hud.orders.key(true)
		await wait(_dice.randf_range(0.02, 0.6))
		main.hud.orders.key(false)
	elif r < 0.92:
		say("swaps")
		f.swap = true
		await wait(0.05)
	elif r < 0.95:
		say("throws")
		f.hurl = true
		await wait(_dice.randf_range(0.02, 0.8))
		f.hurl = false
	elif r < 0.965:                                            # a friend takes it, or it is used up
		var h := f.hand() if _dice.randf() < 0.5 else f.other()
		if h.held and not h.held.card.has("two"):
			say("loses it")
			if _dice.randf() < 0.3 and _eaten_up(h.held):
				k.vanish(h.held)
			else:
				k.release(h)
	elif r < 0.98:
		f.turn += _dice.randf_range(-0.5, 0.5)
	else:
		await wait(_dice.randf_range(0.5, 3.0))
	if _dice.randf() < 0.5:                                    # often the next thing comes much too early
		await wait(_dice.randf_range(0.02, 0.7))


func _note() -> void:
	if f.job:
		_did[f.job] = _did.get(f.job, 0) + 1


func _click() -> void:
	say("clicks")
	_note()
	f.grip = true
	await wait(_dice.randf_range(0.02, 0.15))
	f.grip = false
	await wait(0.02)


## holds the button and moves about, and does something else in the middle of it now and then
func _press() -> void:
	say("presses")
	_note()
	f.grip = true
	var t := 0.0
	var long := _dice.randf_range(0.3, 2.5)
	var way := Vector2.from_angle(_dice.randf() * TAU) * _dice.randf_range(0.0, 1.6)
	var round_ := _dice.randf() < 0.4
	while t < long:
		var dt := get_process_delta_time()
		t += dt
		if f.working():
			f.drag += (way.rotated(t * 9.0) if round_ else way) * dt
		else:
			f.look += way * dt * 0.4
		if _dice.randf() < 0.01:
			way = Vector2.from_angle(_dice.randf() * TAU) * _dice.randf_range(0.0, 1.6)
		if _dice.randf() < 0.004:
			f.swap = true
		if _dice.randf() < 0.004:
			f.back = true
		if _dice.randf() < 0.002:
			f.walk = Vector2(0, 1)
		await get_tree().process_frame
	f.walk = Vector2.ZERO
	f.grip = false
	await wait(0.02)
