extends "res://tests/travel_play.gd"
## travel_play.gd with a few words more for riding alone, for two.sh:
##   saddle [N]        the host: somebody has brought it, and N things lie in each basket
##   mount             by hand: looks at the horse's back and clicks
##   trot X,Z X,Z ...  by the keys only, past these places, and then it stands. trot gallop X,Z ...: with Shift
##                     trot on X,Z ...: and goes on straight ahead
##   paces N X,Z X,Z   to and fro between the two until there are N cooks, and then goes on straight ahead
##   dismount          a jump
##   unhook SIDE       by hand: takes the basket of that side (0 left, 1 right) onto the arm.  hook SIDE: and hangs it back
##   empties           the host: bought foods have their crates, with room in them.  dry: the oil is used up, everybody says that
##   load SIDE         everybody: that basket is full of food.  unload: by hand, before the crates, and R
##   stock NAME        one line about what the camp has
##   ride NAME         one line about all of it, to compare the players

func _do(line: String) -> void:
	var w := line.split(" ", false)
	if w.is_empty():
		return
	var k := main.kitchen
	var r: Ride = k.get_node_or_null("Ride")
	var tick := main.get_tree().process_frame
	match w[0]:
		"saddle":
			while r.horse == null:
				await tick
			var e: Evening = k.get_node("Evening")
			e.gifts.owned.append("saddle")
			e.gifts.give(Worth.gift("saddle"), PackedInt32Array())
			for i in 10:
				await tick
			for i in 2:
				for n in (int(w[1]) if w.size() > 1 else 0):
					r.basket(i).add(["carrot", "onion", "tomato"][n % 3])
		"mount":
			await _points(Vector3(-0.95, 0, 0.1), func() -> Vector3: return r.horse.global_transform * r.horse.bones.carried("body", Vector3(0, 1.30, 0.10)), "ride")
			var n := 0
			while not k.my_cook().gets_out.is_valid() and n < 200:
				n += 1
				await tick
			if r.rider != k.me():
				print("STUCK: not on the horse, ", r.rider)
		"trot":
			for x: String in w.slice(1):
				if x not in ["gallop", "on"]:
					await _trots(r, x, "gallop" in w)
			if "on" in w:
				k.flat.walk = Vector2(0, -1)
				return
			k.flat.walk = Vector2(0, 1)
			while r.v > 0.0:
				await tick
			k.flat.walk = Vector2.ZERO
		"paces":
			var n := 0
			while k.cooks.size() < int(w[1]) or k.cooks.values().any(func(c: Cook) -> bool: return not c.is_inside_tree()):
				await _trots(r, w[2 + n % 2], false)
				n += 1
			k.flat.walk = Vector2(0, -1)
		"dismount":
			k.flat.hop = true
			await main.get_tree().create_timer(1.6).timeout
		"unhook", "hook":
			var i := int(w[1])
			var side := 1.0 - 2.0 * i
			if w[0] == "unhook":
				await _points(Vector3(side * 0.95, 0, 0.5), func() -> Vector3: return r.basket(i).global_position + Vector3.UP * 0.10, "take")
			else:
				await _points(Vector3(side * 0.95, 0, 0.55), func() -> Vector3: return r.horse.global_transform * r.horse.bones.carried("body", Vector3(0.27 * side, 1.25, 0.55)), "put")
			await main.get_tree().create_timer(1.0).timeout
		"empties":
			var e: Evening = k.get_node("Evening")
			e.gifts.owned.append_array(["food_tomato", "food_potato", "food_lentils", "food_oil"])
			e.gifts.give({id = "x", foods = ["tomato", "potato", "lentils", "oil"]}, PackedInt32Array())
			await main.get_tree().create_timer(0.8).timeout
			Stock.at(k).pantry().gets("potato", -12)
			Stock.at(k).pantry().gets("tomato", -19)
		"dry":
			Stock.at(k)._sets(Stock.at(k).place("oil"), 0.0)
		"load":
			var b := k.thing(Gather.SADDLE[int(w[1])]) as Trug
			b.things.clear()
			for kind: String in ["tomato", "tomato", "tomato", "potato", "potato", "tomato", "tomato", "tomato", "tomato", "onion", "bag_oil"]:
				b.add(kind)
			b._dirty = true
		"unload":
			var p: Vector3 = (Stock.at(k).place("tomato") as Node3D).global_position
			var c := k.my_cook()
			var q := Clearing.room_for(Vector2(p.x, p.z - 1.0), 0.0, true)
			for i in 40:
				c.place = q
				k.flat.look_to(p)
				await tick
			if k.flat.puts_back == null:
				print("STUCK: R says nothing before the crates")
			k.flat.back = true
			var n := 0
			while (n < 20 or k.flat.working()) and n < 900:
				n += 1
				await tick
			await main.get_tree().create_timer(1.0).timeout
		"stock":
			var st := Stock.at(k)
			var out := {}
			for id: String in ["tomato", "potato", "onion", "oil"]:
				out[id] = snappedf(st.has(id), 0.5)
			var mine: Array = Gather.SADDLE.map(func(id: int) -> Array: return (k.thing(id) as Trug).things.map(func(e: Dictionary) -> String: return e.kind) if k.thing(id) else [])
			print("STOCK ", JSON.stringify({at = w[1], has = out, bags = mine, way = st._way, open = st._open.size(), loose = k.items.filter(func(it: Item) -> bool: return it.kind.begins_with("bag_")).size()}))
		"ride":
			var to3 := func(p: Vector3) -> Array: return [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)]
			var cooks := {}
			for c: Cook in k.cooks.values():
				cooks[c.seat] = [c.sits.is_valid(), to3.call(c.head)]
			var bags := []
			for id: int in Gather.SADDLE:
				var b := k.thing(id) as Trug
				bags.append([k.cooks[b.worn].seat if b.worn else -1, b.hooked, b.hook, b.things.map(func(e: Dictionary) -> String: return e.kind), to3.call(b.global_position)] if b else [])
			var t: Travel = k.get_node("Travel")
			print("RIDE ", JSON.stringify({at = w[1], out = r.out, rider = k.cooks[r.rider].seat if r.rider else -1, v = snappedf(r.v, 0.01), home = r._going_home, saddled = r.saddled, horse = to3.call(r.horse.position), yaw = snappedf(r.horse.yaw, 0.001), cooks = cooks, bags = bags,
				sign = t.sign_waits(), cart = to3.call(t.cart.global_position), led = r.horse.led.is_valid(), clock = Time.get_unix_time_from_system()}))
		_:
			await super(line)


## stands there beside the horse, looks at it, and clicks as soon as it says so
func _points(from: Vector3, at: Callable, word: String) -> void:
	var k := main.kitchen
	var h: Horse = (k.get_node("Ride") as Ride).horse
	var c := k.my_cook()
	var n := 0
	while n < 300:
		n += 1
		var p := h.global_transform * from
		c.place = Vector2(p.x, p.z)
		var d: Vector3 = at.call() - c.head
		c.yaw = atan2(-d.x, -d.z)
		c.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		await main.get_tree().process_frame
		if n > 20 and k.flat.job == word:
			break
	if n >= 300:
		print("STUCK: it says ", k.flat.job, " and not ", word, " at ", c.place, " ", k.flat._hit.get("collider"))
	k.flat.grip = true
	for i in 4:
		await main.get_tree().process_frame
	k.flat.grip = false


func _trots(r: Ride, x: String, fast: bool) -> void:
	var f := main.kitchen.flat
	var to := Vector2(float(x.get_slice(",", 0)), float(x.get_slice(",", 1)))
	var n := 0
	while Vector2(r.horse.position.x, r.horse.position.z).distance_to(to) > 2.0 and n < 900:
		n += 1
		var d := to - Vector2(r.horse.position.x, r.horse.position.z)
		var off := angle_difference(r.horse.yaw, atan2(-d.x, -d.y))
		f.walk = Vector2(clampf(-off * 2.5, -1.0, 1.0) if absf(off) > 0.05 else 0.0, -1.0 if absf(off) < 1.0 else 0.0)
		f.sprint = fast and absf(off) < 0.5
		await main.get_tree().process_frame
	if n >= 900:
		print("STUCK at ", r.horse.position, " before ", to)
	f.sprint = false
