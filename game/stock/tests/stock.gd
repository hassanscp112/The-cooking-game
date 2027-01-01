extends "res://evening/tests/save.gd"
## Food that runs out: crates, sacks, jars and bowls, the save, and what comes back:
##   godot --headless --fixed-fps 60 res://stock/tests/stock.tscn -- [_crates ...]

var p: Pantry
var j: Journey
var st: Stock


func tests() -> Array[Callable]:
	super()
	return [_endless, _sets_off, _crates, _sacks_and_jars, _strews, _bought, _nothing_left, _every_way] + ([_pictures] if OS.get_environment("SHOTS") else []) + [_clean_up]


## a picture of every crate: full, half full and with two in it. SHOTS=DIR and a screen
func _pictures() -> void:
	var into := OS.get_environment("SHOTS")
	p.bring(Pantry.lines().keys())
	(k.get_node("Day") as Day).set_to(11.0, 1)
	await wait(1.0)
	main.set_process(false)
	main.title_cam.fov = 50.0
	main.title_cam.make_current()
	main.view.use_camera(main.title_cam)
	for c_: Pantry.Crate in p.crates.duplicate() if not OS.has_environment("BOWLS") else []:
		if c_.heap == null:
			continue
		for n: int in [c_.heap.size(), maxi(c_.heap.size() / 2, 1), 2]:
			p.gets(c_.kind, n - c_.left)
			var at := c_.global_position + Vector3.UP * 0.06
			main.title_cam.look_at_from_position(at + Vector3(0.10, 0.52, 0.42), at)
			RenderingServer.render_loop_enabled = true
			for i in 3:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%02d.png" % [into, c_.kind, n])
			RenderingServer.render_loop_enabled = false
	for b: String in ["salt_cellar", "pepper_bowl", "turmeric_bowl", "sumac_bowl", "scallions", "tea_tin", "sugar_bowl", "cardamom", "noomi", "cinnamon", "flour_dish", "onion_bowl", "pickle_bowl"]:
		if not Cards.all.has(b):
			continue
		var it := k.make(b, k.new_id(), Transform3D(Basis(), Vector3(3.0, 1.2, 3.0)))
		it.freeze = true
		for q: float in [1.0, 0.7, 0.35, 0.05, 0.0]:
			Stock.at(k).level[it.id] = Stock.full(it) * q
			await wait(0.05)
			main.title_cam.look_at_from_position(it.position + Vector3(0.04, 0.24, 0.20), it.position + Vector3.UP * 0.02)
			RenderingServer.render_loop_enabled = true
			for i in 3:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/~%s_%d.png" % [into, b, 9 - int(q * 9)])
			RenderingServer.render_loop_enabled = false
		k.remove_item(it.id)
	main.set_process(true)
	c.camera.make_current()
	main.view.use_camera(c.camera)


func again() -> void:
	RenderingServer.render_loop_enabled = false              # a picture is drawn only when one is taken
	p = k.get_node("Pantry")
	j = k.get_node("Journey")
	g = k.get_node("Guests")
	g.crowd.on = false


## what lies in this crate to be seen: the painted ones, and real ones
func seen(kind: String) -> Array:
	var cr := p.crate(kind)
	var hidden := 0
	for i in maxi(cr.left - 1, 0):
		hidden += int(cr.left > cr.heap.under[i])
	return [cr.painted.visible_instance_count + hidden, k.items.filter(func(it: Item) -> bool: return it.kind == kind and it.shelved).size()]


func _endless() -> void:
	main.to_front()
	await wait(0.1)
	Saved.start_new(true)
	await start_again()
	again()
	check("without a journey nothing runs out", not Stock.counts and p.left("carrot") == 1000 and not p.crate("carrot").counted)


func _sets_off() -> void:
	main.to_front()
	await wait(0.1)
	Saved.start_new(false, true)
	await start_again()
	again()
	await wait(0.5)
	check("on a journey it does", Stock.counts and Journey.on)
	print("  on the cart: ", p.crates.map(func(c_: Pantry.Crate) -> String: return "%s %d" % [c_.kind, c_.left]))
	for it in k.items:
		if it.card.has("refills") or it.card.has("dry") or it.card.has("grains") or l._own.has(it.id):
			print("  has something in it: ", it.kind, " ", it.id)
	for c_ in p.crates:
		check("in the crate of %s lies what one begins with, and one of them is real" % c_.kind, c_.counted and c_.left == mini(Pantry.AT_FIRST.get(c_.kind, 1000), c_.heap.size()) and seen(c_.kind) == [c_.left - 1, 1], [c_.left, seen(c_.kind)])


## Takes them by hand until it is empty, and puts one back
func _crates() -> void:
	var cr := p.crate("onion")
	var full := cr.left
	var took := []
	for i in full + 1:
		var it := cr.gives(cr.global_position)
		if it == null:
			break
		took.append(it)
		it.shelve(false)
		it.grab(c.hands[1], it.global_transform) if it.has_method("grab") else null
		await wait(0.3)
		it.release() if it.has_method("release") else null
		it.global_position = Vector3(2.0 + 0.1 * (i % 5), 1.0, 3.0)
		if i in [0, 4]:
			check("one less after each", cr.left == full - 1 - i and seen("onion") == [cr.left - 1, 1], [cr.left, seen("onion")])
	check("then it is empty", took.size() == full and cr.left == 0 and cr.gives(cr.global_position) == null and seen("onion")[1] == 0, [took.size(), cr.left])
	await wait(2.0)
	check("and stays empty", cr.left == 0 and seen("onion") == [0, 0], seen("onion"))
	took[0].global_transform = Transform3D(Basis(), cr.global_position + Vector3.UP * 0.15)
	took[0].linear_velocity = Vector3.ZERO
	await wait(2.5)
	check("one that is put back is in it again", cr.left == 1 and seen("onion") == [0, 1], [cr.left, seen("onion")])


## A sack, a jar and a bowl get emptier, and stay so until somebody fills them
func _sacks_and_jars() -> void:
	p.bring(["oil", "lentils", "black_pepper", "honey"])
	e.gifts.kits.give("jug")
	await wait(1.5)
	st = Stock.at(k)
	for id: String in ["oil", "lentils", "black_pepper", "salt", "honey"]:
		var it := st.place(id) as Item
		check("%s: it is full" % id, it != null and absf(st.left(it) - Stock.full(it)) < Stock.full(it) * 0.02 and st.room(id) < st.most(id) * 0.02, [it, st.has(id), st.most(id)])
	check("water never runs out", not Stock.runs_out(thing("jug")))
	var oil := st.place("oil") as Item
	l.fill(oil, {oil = -0.0001}, 18.0)
	l.brews[oil.id].parts["oil"] = 100.0
	var sack := st.place("lentils") as Item
	Grains.at(k).grab(sack, 600.0, Vector2.ZERO, 0.08)
	var was := st.has("lentils")
	await wait(6.0)
	check("no oil comes back by itself", absf(st.has("oil") - 100.0) < 1.0, st.has("oil"))
	check("and no lentils", was < 1300.0 and absf(st.has("lentils") - was) < 2.0, [was, st.has("lentils")])
	check("with this much oil one can still cook, with a drop one can't", "oil" in l.stocked() and st.enough("oil"))
	l.brews[oil.id].parts["oil"] = 20.0
	check("not any more", not "oil" in l.stocked() and not st.enough("oil"))
	st.gets("oil", 200.0)
	st.gets("lentils", 300.0)
	await wait(0.5)
	check("filled up: so much more is in them", absf(st.has("oil") - 220.0) < 2.0 and absf(st.has("lentils") - was - 300.0) < 6.0, [st.has("oil"), st.has("lentils") - was])


## salt falls until the bowl is empty
func _strews() -> void:
	var it := st.place("salt") as Item
	var full := Stock.full(it)
	check("there is salt for a good while", full > 200.0 and full < 500.0, full)
	st.level[it.id] = 9.0
	it.shelve(false)
	it.freeze = true
	var t := 0.0
	while t < 6.0:
		it.global_transform = Transform3D(Basis(Vector3.RIGHT, 1.5), Vector3(2.0, 1.3, 3.0))
		k.get_node("Strew")._trickle(it, it.card, 1.0 / 60)
		t += 1.0 / 60
		if t > 0.5 and t < 0.52:
			check("less and less is in it", st.left(it) < 8.5 and st.left(it) > 5.0, st.left(it))
		await get_tree().process_frame
	check("then nothing falls any more", st.left(it) == 0.0 and not k.get_node("Strew").falls.has(it.id), st.left(it))
	it.freeze = false
	k.go_home(it)
	st.gets("salt", 250.0)
	check("and somebody fills it again", absf(st.left(it) - 250.0) < 0.1, st.left(it))


## What one buys comes with an empty crate or an empty sack
func _bought() -> void:
	e.gifts.owned.append_array([Worth.BOUGHT + "tomato", Worth.BOUGHT + "peas", Worth.BOUGHT + "turmeric"])
	for id: String in ["tomato", "peas", "turmeric"]:
		e.gifts.give(Worth.gift(Worth.BOUGHT + id), PackedInt32Array())
	await wait(1.5)
	check("a new crate, and nothing in it", p.crate("tomato") != null and p.left("tomato") == 0 and seen("tomato") == [0, 0], [p.left("tomato"), seen("tomato")])
	check("a new sack and a new bowl, and nothing in them", st.place("peas") != null and st.has("peas") == 0.0 and st.has("turmeric") == 0.0, [st.has("peas"), st.has("turmeric")])
	check("nobody wishes for it yet", not st.enough("tomato") and not st.enough("peas"))
	st.gets("tomato", 4)
	st.gets("peas", 500.0)
	await wait(0.5)
	check("filled for the first time", p.left("tomato") == 4 and seen("tomato") == [3, 1] and absf(st.has("peas") - 500.0) < 8.0, [p.left("tomato"), seen("tomato"), st.has("peas")])


## Nothing in any crate, sack or bowl, and no coins: whoever comes wishes for something that the forest gives for nothing
func _nothing_left() -> void:
	e.coins = 0
	for cr in p.crates:
		if cr.counted:
			for it: Item in k.items.duplicate():
				if it.kind == cr.kind:
					k.vanish(it)
			p.gets(cr.kind, -cr.left)
	for id: String in Worth.WARES:
		for it in st.vessels(id):
			st._sets(it, 0.0)
	await wait(0.5)
	var can := e.can()
	check("nothing is left", can.foods.all(func(f: String) -> bool: return f in ["spoon"]), can.foods)
	check("but soup one can always cook", "soup" in can.makes, can.makes)
	var r := RandomNumberGenerator.new()
	var odd := {}
	var what := {}
	for day in [1, 4, 30]:
		for who: String in ["lantern", "wanderer", "sleeper", "nest", "miller", "door", "kid_egg", "kid_pot", "kid_light", "kid_pillow", "kid_bee", "kid_spoon"]:
			for i in 60:
				var w := Wishes.pick(who, can.merged({day = day, last = {}, recent = [], big = {}}, true), r)
				what[w.id] = true
				if w.want.get("has", []) or w.want.get("what", ["soup"]).all(func(m: String) -> bool: return m not in can.makes):
					odd[w.id] = w
	check("and nobody asks for what isn't there", odd.is_empty(), odd)
	check("nobody orders a meal by its name either", Orders.open("wanderer", can).is_empty(), Orders.open("wanderer", can))
	print("       they wish for: ", what.keys())
	# the forest's mushrooms
	var m := k.make("mushroom", k.new_id(), Transform3D(Basis(), Vector3(0.3, 1.1, 0.0))) as Item
	await wait(0.3)
	can = e.can()
	check("mushrooms out of the forest are enough", "mushroom" in can.foods and "fried" not in can.makes or k.has_node("Frying"), [can.foods, can.makes])
	k.vanish(m)


## what every way of cooking needs has the right names: with all foods each of them can be done, and with none only soup and fish
func _every_way() -> void:
	main.to_front()
	await wait(0.1)
	Saved.start_new(true, false)
	await start_again()
	again()
	await wait(0.5)
	var can := e.can()
	var all: Array = can.foods + Worth.WARES.keys().map(func(id: StringName) -> String: return String(id))
	check("with everything there each can be made", can.makes.all(func(w: String) -> bool: return Worth.can_make(w, all)) and Worth.NEEDS.keys().all(func(w: String) -> bool: return w in can.makes), can.makes)
	check("with nothing only soup, and fish out of the pond", can.makes.filter(func(w: String) -> bool: return Worth.can_make(w, [])) == ["soup", "masgouf"], can.makes.filter(func(w: String) -> bool: return Worth.can_make(w, [])))
