extends "res://evening/tests/film.gd"
## People who order one meal and no other, in the running game: their slips on the counter, then a real burger for the one who wants a burger, and its answer.
##   xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 res://evening/tests/film_ordered.tscn -- OUT_DIR [how high the picture is] [nearly: it forgets the onion]

class Griller extends "res://tests/burger.gd":
	func _enter_tree() -> void:
		pass
	func _ready() -> void:
		pass

const WHO := [["wanderer", "burger_onion"], ["lantern", "margherita"], ["nest", "tea_mint"], ["door", "shakshuka"]]


func story() -> void:
	var a := OS.get_cmdline_user_args()
	var high := int(a[1]) if a.size() > 1 else 720
	get_window().size = Vector2i(high * 16 / 9, high)
	var ids := []
	for w: Array in WHO:
		g.next_kind = w[0]
		var m := g.call_one()
		ids.append(m)
		await get_tree().process_frame
		await get_tree().process_frame
		var o := Orders.order(w[1])
		e.slips[m].merge({want = {order = o}, order = o, say = o.name + "."}, true)
		e._slip(m, o.name + ".", w[0], e.slips[m].spot, "", "", o)
	var t := 0.0
	while t < 60.0 and not ids.all(func(m: int) -> bool: return e._seen[m].slip and g.who[m].state == "waiting"):
		await wait(0.2)
		t += 0.2
	await see("counter", Vector2(0.0, -1.0), Vector3(0.0, 1.0, 0.55))
	for i in ids.size():
		var p := e.slip_place(ids[i]).origin
		await see("slip_%d_%s" % [i, WHO[i][1]], Vector2(p.x, -0.45), p + Vector3.UP * 0.05)
	var cook := Griller.new()
	cook.main = main
	cook.k = k
	cook.f = k.flat
	cook.b = k.get_node("Burger")
	add_child(cook)
	var all := cook.burger()
	if "nearly" in a:
		k.vanish(all.pop_at(3))
	for it in all:
		it.freeze = it != all[0]                             # until it lies on the pile: otherwise it falls into the pot
		if it is Patty:
			Morsels.at(k).season(it, {salt = 1.0})
	var p := e.slip_place(ids[0]).origin
	all[0].global_position = Vector3(p.x + 0.02, Kitchen.TOP + 0.012, Places.front("bowls"))
	await wait(0.4)
	for i in range(1, all.size()):
		cook.b.towers.put(all[0], cook.b.towers.arrange(all[0], [all[i]] as Array[Item], Vector2(sin(i * 2.4), cos(i * 1.7)) * 0.006))
		await wait(0.12)
	await see("served", Vector2(p.x, -0.30), p + Vector3(0.0, 0.03, -0.06), 0.3)
	t = 0.0
	while t < 60.0 and not e._seen.get(ids[0], {}).has("said"):
		await wait(0.2)
		t += 0.2
	print("said: ", e.slips.get(ids[0], {}).get("line"), " right ", e.slips.get(ids[0], {}).get("right"), " coins ", e.coins_in(ids[0]), " after ", t)
	await see("answer", Vector2(p.x, -0.45), p + Vector3.UP * 0.05, 2.5)      # until it has finished writing
	await see("answer_far", Vector2(0.0, -1.0), Vector3(0.0, 1.0, 0.55))
