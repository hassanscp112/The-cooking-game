extends "res://evening/tests/film.gd"
## Pictures of a gift on its way, to look at them large, about half a minute:
##   xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 res://evening/tests/film_gifts.tscn -- OUT_DIR [LOOK_ID]

var y: Gifts


func story() -> void:
	y = e.gifts
	var args := OS.get_cmdline_user_args()
	var id: String = args[1] if args.size() > 1 else "manqal"
	y.everything = false
	y._comes(1, "sack_1")
	y.lay("sack_1")
	y.slots[1].by = "door"
	g.next_kind = "wanderer"
	y.bring(0, id)
	var m := g.call_one(id)
	var t: Traveler = g.who[m]
	while t.global_position.distance_to(Gifts.spot(0).origin) > 4.6:
		await wait(0.2)
	await see("1_back", Vector2(t.global_position.x - 1.6, t.global_position.z - 1.4), t.global_position + Vector3(0, 0.9, 0), 0.05)
	while t.shift.y > -0.1:
		await wait(0.1)
	await see("1_down", Vector2(Gifts.spot(0).origin.x - 1.9, Gifts.spot(0).origin.z - 1.3), Gifts.spot(0).origin + Vector3(0, 0.6, 0), 0.05)
	while y.slots[0].how != "waits":
		await wait(0.1)
	await wait(0.6)
	var p := Gifts.spot(0).origin
	await see("2_two", Vector2(-1.7, 5.6), p + Vector3(-0.5, 0.3, 0))
	await see("3_note", Vector2(p.x + 0.3, p.z - 1.3), y.middle(0), 1.2)
	e.coins = 60
	e.purse.tell(60)
	var f := k.flat
	var j := e.purse.jar
	await see("jar_up", Vector2(j.global_position.x, 1.5), j.global_position + Vector3.UP * 0.1, 0.2)
	f.grip = true
	await wait(0.05)
	f.grip = false
	await wait(0.7)
	await see("4_jar", Vector2(p.x + 0.3, p.z - 1.2), y.middle(0), 0.6)
	f.grip = true
	await wait(1.0)
	await shot("5_pour")
	await wait(1.2)
	f.grip = false
	await wait(0.4)
	k.release(f.hand())
	await wait(0.6)
	y._paid(0, Worth.gift(id).price, 10, 1)
	await see("6_paid", Vector2(p.x + 0.3, p.z - 1.2), y.middle(0), 0.7)
	f.grip = true
	await wait(0.05)
	f.grip = false
	await wait(0.42)
	await shot("7_rope")
	await wait(1.4)
	await see("8_loose", Vector2(p.x + 0.3, p.z - 1.0), y.middle(0), 0.3)
	f.grip = true
	await wait(0.05)
	f.grip = false
	await wait(0.9)
	await see("9_carry", Vector2(p.x + 0.8, 5.0), Vector3(0.0, 1.0, 0.0), 0.5)
	var to := y.place(id).origin
	await see("a_flag", Vector2(to.x, to.z - 1.1) if absf(to.z) < 0.7 else Vector2(to.x * 0.72, to.z * 0.72 + 0.3), to, 0.5)
	f.grip = true
	await wait(0.05)
	f.grip = false
	await wait(0.95)
	await shot("b_cloth")
