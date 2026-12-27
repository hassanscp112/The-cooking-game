extends "res://evening/tests/film.gd"
## Pictures of buying in the shop of boards, to look at them large:
##   xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 res://market/tests/film_buy.tscn -- OUT_DIR

const AT := Vector2(-5.5, -32)

var s: Stall
var r: StandInShop


func press(sec := 0.05) -> void:
	k.flat.grip = true
	await wait(sec)
	k.flat.grip = false


func opens(shop: String) -> void:
	if r:
		r.queue_free()
	r = StandInShop.build(k, shop, Vector3(AT.x, Clearing.high(AT), AT.y), 0.0)
	var m: Market = k.get_node("Market")
	for o: String in m.stalls.keys():
		m.close_stall(o)
	s = m.open_stall(shop, r)
	await see("warm", AT + Vector2(0, 0.3), Vector3(AT.x, 1.0, AT.y - 1.0), 1.6)


func pick(id: String) -> void:
	var p := s.stock[id] as int
	var at := k.thing(p).global_position
	var q := r.to_local(at)
	await see("w", AT + Vector2(q.x * 0.35, clampf(q.z, -0.15, 1.2)), at, 0.2)
	await press()


func story() -> void:
	e.gifts.everything = false
	(k.get_node("Pantry") as Pantry).only(["carrot"])
	e.coins = 60
	e.purse.tell(60)
	await opens("grocery")
	await see("1_shop", AT + Vector2(0, 0.6), Vector3(AT.x, 0.85, AT.y - 1.0), 0.5)
	await see("1_left", AT + Vector2(0.3, 0.2), Vector3(AT.x - 1.6, 0.9, AT.y - 0.2), 0.5)
	await see("1_right", AT + Vector2(-0.3, 0.2), Vector3(AT.x + 1.6, 0.9, AT.y - 0.2), 0.5)
	await see("1_sack", AT + Vector2(-0.8, 0.9), s.wares["lentils"].origin + Vector3(0, 0.15, 0), 0.5)
	await see("1_sack2", AT + Vector2(-1.2, -0.1), s.wares["flour"].origin + Vector3(0, 0.15, 0), 0.5)
	await see("2_counter", AT + Vector2(0.1, 0.05), s.table.spot_on() + Vector3(0.1, 0, -0.2), 0.5)
	await pick("honey")
	await wait(0.7)
	await shot("3_hand")
	await see("w", AT + Vector2(0.1, 0.05), s.table.spot_on(), 0.3)
	await press()
	await wait(1.2)
	await see("4_weighed", AT + Vector2(0.1, 0.05), s.table.spot_on() + Vector3(0.1, 0, -0.2), 0.5)
	await see("4_close", AT + Vector2(0.1, -0.25), s.table.spot_on() + Vector3(0.0, 0.06, 0.0), 0.3)
	await see("w", AT + Vector2(0.1, 0.05), s._pouch.global_position + Vector3.UP * 0.05, 0.3)
	await press()
	await wait(0.30)
	await shot("5_purse")
	await wait(0.35)
	await shot("5_tip")
	await wait(0.35)
	await shot("5_pours")
	await wait(0.4)
	await shot("5_more")
	await wait(1.6)
	await see("6_paid", AT + Vector2(0.1, 0.05), s.table.spot_on() + Vector3(0.1, 0, -0.2), 0.5)
	k.get_node("Gather").act("wear", [39510])
	await wait(0.5)
	for id: String in ["tomato", "cucumber", "oil", "black_pepper", "lemon", "chili"]:
		await pick(id)
		if id == "oil":
			await wait(0.3)
			await shot("7_hops")
		await wait(0.7)
	await see("w", AT + Vector2(0.1, 0.05), s.table.spot_on(), 0.3)
	await press()
	await wait(1.2)
	await see("8_basket", AT + Vector2(0.1, 0.05), s.table.spot_on() + Vector3(0.1, 0.05, -0.2), 0.5)
	await see("w", AT + Vector2(0.1, 0.05), s._pouch.global_position + Vector3.UP * 0.05, 0.3)
	await press()
	await wait(1.3)
	await shot("9_pours")
	await wait(1.6)
	await opens("gear")
	await see("a_gear", AT + Vector2(0.3, 0.2), Vector3(AT.x - 1.6, 0.9, AT.y - 0.2), 0.5)
	e.coins = 90
	e.purse.tell(90)
	await pick("mortar")
	await wait(0.7)
	await see("w", AT + Vector2(0.1, 0.05), s.table.spot_on(), 0.3)
	await press()
	await wait(1.2)
	await see("b_tag", AT + Vector2(0.1, 0.05), s.table.spot_on() + Vector3(0.1, 0, -0.2), 0.5)
	e.gifts.deliver("mortar")
	e.gifts.deliver("tea")
	e.gifts.deliver("pan")
	e.gifts.deliver("bowls")
	e.gifts.deliver("bowls_2")
	e.gifts.deliver("manqal")
	e.gifts.deliver("flour")
	e.gifts._comes(0, "sack_1")
	e.gifts.lay("sack_1")
	await see("c_at_cart", Vector2(4.4, 5.2), Vector3(5.2, 0.3, 7.8), 0.8)
	await see("c_from_cart", Vector2(1.4, 1.6), Vector3(4.6, 0.4, 7.7), 0.8)
	await see("c_from_road", Vector2(9.6, 9.4), Vector3(5.6, 0.4, 7.9), 0.8)
