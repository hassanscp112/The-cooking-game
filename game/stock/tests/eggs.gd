extends "res://stock/tests/unload.gd"
## Eggs and butter at the pan run out on a journey, and one brings more:
##   godot --headless --fixed-fps 60 res://stock/tests/eggs.tscn -- [_few ...]        SHOTS=dir and a screen: pictures of the nest and the pot at every level

var p: Pantry


func tests() -> Array[Callable]:
	super()
	var all: Array[Callable] = [_endless_game, _few, _laid_back, _brought, _new_ones, _kept]
	return all + ([_look_at_them] if OS.get_environment("SHOTS") else [])


func _with_pan(journey := true) -> void:
	await _begins(journey)
	y().give(Worth.gift("pan"), PackedInt32Array())
	p = st.pantry()
	await wait(1.0)


## how many real ones lie there
func real(kind: String) -> int:
	return k.items.filter(func(it: Item) -> bool: return it.kind == kind and it.shelved).size()


func _endless_game() -> void:
	await _with_pan(false)
	check("in the endless game they never run out", k.has_node("Frying") and not k.get_node("Frying").stores[0].crate.counted and p.others.is_empty() and real("egg") == 1)
	var it: Item = k.of("egg").filter(func(o: Item) -> bool: return o.shelved)[0]
	it.shelve(false)
	it.global_position += Vector3(0.5, 0.4, 0)
	await wait(1.5)
	check("the next egg is there", real("egg") == 1)


func _few() -> void:
	await _with_pan()
	for kind: String in ["egg", "dihn"]:
		var cr := p.crate(kind)
		check("%s: counted, full, one of them real" % kind, cr != null and cr.counted and cr.room() == 0 and real(kind) == 1 and st.has(kind) == {egg = 12, dihn = 10}[kind], [cr, real(kind)])
		var all := cr.left
		for i in all:
			var it := cr.gives(cr.global_position)
			if it == null:
				break
			it.shelve(false)
			k.vanish(it)
			await wait(0.15)
			if cr.left != all - 1 - i or real(kind) != mini(1, cr.left) or kind == "egg" and cr.painted.visible_instance_count > maxi(cr.left - 1, 0):
				check("one less after each", false, [i, cr.left, real(kind), cr.painted.visible_instance_count])
		await wait(2.0)
		check("%s: empty, and it stays so" % kind, cr.left == 0 and real(kind) == 0 and not st.enough(kind), [cr.left, real(kind)])
	check("without eggs and butter nobody asks for them", not e.can().foods.has("egg") and not e.can().foods.has("dihn"), e.can().foods)


func _laid_back() -> void:
	await _with_pan()
	p.gets("egg", -5)
	p.gets("dihn", -5)
	await wait(0.4)
	for kind: String in ["egg", "dihn"]:
		var cr := p.crate(kind)
		var was := cr.left
		var it := cr.gives(cr.global_position)
		await stand(cr.global_position.x, cr.global_position.z - 0.75, cr.places[0].origin)
		await wait(0.3)
		await click()
		await until(func() -> bool: return f.hand().held != null, 4.0)
		await wait(0.6)
		check("%s: taken by hand, one less" % kind, f.hand().held == it and cr.left == was - 1, [f.hand().held, it, cr.left, was])
		f.look_to(cr.global_position + Vector3.UP * 0.03)
		await wait(0.4)
		check("%s: it says put" % kind, f.job == "put", [f.job, f._hit.get("collider")])
		await click()
		await until(func() -> bool: return f.hand().held == null, 4.0)
		await wait(1.0)
		check("%s: and back in it" % kind, f.hand().held == null and cr.left == was and real(kind) == 1, [f.hand().held, cr.left, was])


## six eggs and a pot of butter come out of the basket
func _brought() -> void:
	await _with_pan()
	p.gets("egg", -11)
	p.gets("dihn", -9)
	await wait(0.4)
	for kind: String in ["egg", "bag_dihn"]:                 # they may stand far from each other
		var id := kind.trim_prefix("bag_")
		_fill({kind: 6 if kind == "egg" else 1})
		await _before([id], -0.9)
		check("%s: it says what R does" % id, main.hud._backs == "Unload the basket", main.hud._backs)
		await _presses()
		await wait(4.5)
		check("%s: all of it is there" % id, p.left(id) == {egg = 7, dihn = 10}[id] and real(id) == 1 and in_b().is_empty(), [p.left(id), in_b()])
	check("the empty pot is gone", st._open.is_empty() and not k.items.any(func(it: Item) -> bool: return it.kind == "bag_dihn"))
	p.gets("dihn", -6)                                       # the same out of the hand
	await wait(0.3)
	ga.act("lay", [b.id, ga.hung(0), true])
	await _before(["dihn"], -0.9)
	var it := k.make("bag_dihn", k.new_id(), Transform3D(Basis(), c.head + c.facing() * Vector3(0.2, -0.3, -0.4)))
	f._choose_grip(c.hands[0], it)
	k.grab(c.hands[0], it, c.hands[0].grip)
	await wait(0.5)
	check("a click on the pot: put", f.job == "put", [f.job, f._hit.get("collider")])
	await click()
	await until(func() -> bool: return not f.working(), 5.0)
	await wait(4.5)
	check("full again, no more than that, and the hand is empty", p.left("dihn") == 10 and c.hands[0].held == null, [p.left("dihn"), c.hands[0].held])


## what the trader brings of them: real ones, with a price
func _new_ones() -> void:
	await _with_pan()
	for id: String in ["ware_egg", "ware_dihn", "bag_dihn"]:
		check("there is a %s" % id, Cards.all.has(id), Cards.all.get(id))
	check("the shop knows that one can use them", m.has("egg") and m.has("dihn"))
	check("what they cost", Worth.ware("egg").price == 1 and Worth.ware("dihn").price == 2)


func _kept() -> void:
	await _with_pan()
	y().owned.append("pan")
	p.gets("egg", -7)
	p.gets("dihn", -4)
	await wait(0.4)
	e.save()
	var w := Saved.read()
	check("it is in the save", w.whole.parts.get("Pantry", {}).get("left", {}).get("egg", -1) == 5 or w.cart.parts.get("Pantry", {}).get("left", {}).get("egg", -1) == 5, w.cart.parts.get("Pantry"))
	main.to_front()
	await wait(0.5)
	await start_again()
	await wait(1.0)
	p = k.get_node("Pantry")
	check("five eggs and six spoons, as before", p.left("egg") == 5 and p.left("dihn") == 6 and real("egg") == 1 and real("dihn") == 1, [p.left("egg"), p.left("dihn"), real("egg"), real("dihn")])
	w.game = "older"
	Saved.write(w)
	e.open = false
	main.to_front()
	await wait(0.5)
	await start_again()
	await wait(1.0)
	check("also in another version of the game", p.left("egg") == 5 and p.left("dihn") == 6, [p.left("egg"), p.left("dihn")])
	main.to_front()
	await wait(0.3)
	Saved.start_new(false, true)
	await start_again()
	await wait(1.0)
	check("a new journey has no eggs: they come with a pan", p.others.is_empty() and p.crate("egg") == null, p.others)


func _look_at_them() -> void:
	var into := OS.get_environment("SHOTS")
	await _with_pan()
	main.set_process(false)
	main.title_cam.fov = 40.0
	main.view.use_camera(main.title_cam)
	main.title_cam.make_current()
	for kind: String in ["egg", "dihn"]:
		var cr := p.crate(kind)
		for n: int in [12, 11, 8, 7, 4, 1, 0] if kind == "egg" else [10, 7, 4, 2, 1, 0]:
			p.gets(kind, n - cr.left)
			await wait(0.4)
			var at := cr.global_position + Vector3.UP * 0.03
			for side in 2:
				main.title_cam.look_at_from_position(at + (Vector3(0.10, 0.30, -0.28) if side == 0 else Vector3(-0.20, 0.13, -0.20)) * (1.0 if kind == "egg" else 0.62), at)
				RenderingServer.render_loop_enabled = true
				for i in 3:
					await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/%s_%02d_%d.png" % [into, kind, n, side])
				RenderingServer.render_loop_enabled = false
	main.set_process(true)
