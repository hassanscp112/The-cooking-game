extends "res://evening/tests/film.gd"
## Everybody pays right before its own slip: ten slips, bowls and coins from where the cook stands, then real travelers who pay, seen from the side:
##   xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 res://evening/tests/film_pays.tscn -- OUT_DIR [table | pays | child]


func story() -> void:
	var what := OS.get_cmdline_user_args()
	k.get_node("Day").set_to(15.0, 3)
	if k.has_node("Cat"):
		k.get_node("Cat").visible = false
	e.papers.hidden = true
	if what.size() < 2 or "table" in what:
		await _table()
	if what.size() < 2 or "pays" in what:
		await _pays("wanderer", [])
	if what.size() < 2 or "child" in what:
		await _pays("wanderer", ["kid_spoon"])


func _table() -> void:
	var kinds := ["wanderer", "lantern", "sleeper", "door", "nest"]
	var bowls := k.items.filter(func(it: Item) -> bool: return it.kind == "bowl")
	for i in 10:
		var m := 200 + i
		e._wishes(m, kinds[i % 5])
		e._seen[m] = {slip = false, coins = false}
		e.lay_slip(m)
		e.slips[m].pays = [5, 8, 3, 10, 5, 13, 2, 6, 8, 5][i]
		if i < 4:
			bowls[i].global_transform = Transform3D(Basis(), Vector3(Evening.SPOTS[e.slips[m].spot] + 0.02, Kitchen.TOP + 0.003, Evening.SERVE_Z))
	e.set_process(false)
	await wait(1.0)
	for m in range(200, 205):
		e.lay_coins(m)
	await see("five", Vector2(0.15, -1.05), Vector3(0.15, 1.0, 0.50))
	for m in range(205, 210):
		e.lay_coins(m)
	await see("ten", Vector2(0.15, -1.05), Vector3(0.15, 1.0, 0.50))
	await see("ten_near", Vector2(0.40, -0.95), Vector3(0.40, 1.0, 0.60))
	await see("ten_left", Vector2(-0.35, -0.95), Vector3(-0.35, 1.0, 0.60))
	e._seen[200].coins = false                               # one more dish at the same slip
	e.slips[200].dish = 1
	e.lay_coins(200)
	await see("twice", Vector2(0.45, -0.95), Vector3(0.57, 1.0, 0.55))
	var f := k.flat
	f.look_to(e.purse.heaps[2001][0])
	await wait(0.3)
	print("the hand means ", f.job)
	f.grip = true
	await wait(0.05)
	f.grip = false
	for i in 6:
		await wait(0.10)
		await shot("sweep_%d" % i)
	await wait(2.0)
	await shot("swept")
	for m in range(200, 210):
		e.slips.erase(m)
		e._seen.erase(m)
	e.papers.clear()
	e.purse.clear()
	e.set_process(true)
	for i in 4:
		bowls[i].global_transform = Transform3D(Basis(), Vector3(0.7 + 0.25 * i, Kitchen.TOP + 0.003, -0.2))


func _pays(kind: String, kids: Array) -> void:
	g.next_kind = kind
	g.next_kids = kids
	var m := g.call_one()
	g.next_kids = []
	for i in 3000:
		if e.slips.has(m) and e._seen.get(m, {}).get("slip", false) and g.who.values().all(func(t: Traveler) -> bool: return t.state == "waiting"):
			break
		await get_tree().physics_frame
	var who: Traveler = g.who[m]
	if kids:
		for t: Traveler in g.who.values():
			if t is Little:
				who = t
				m = t.number
	print(kind, kids, " waits ", who.state, " spot ", e.slips[m].spot)
	e.slips[m].pays = 8
	var x: float = Evening.SPOTS[e.slips[m].spot]
	var c := k.my_cook()
	c.place = Vector2(x + 0.55, -0.1)                         # in the middle of the counter: nobody stands there, but one sees the hand from the side
	who.pay(e.coins_place.bind(m))
	var i := 0
	var name_ := "child" if kids else "pays"
	for j in 900:
		await get_tree().physics_frame
		if who.reaching or who.state != "paying":
			_through(who, e.slip_place(m))
			if j % 3 == 0:
				k.flat.look_to(Vector3(x, 1.08, 0.60))
				await shot("%s_%02d" % [name_, i])
				i += 1
				if i > 9:
					break
	print("laid at ", e.purse.heaps, " slip at ", e.slip_place(m).origin)
	await see(name_ + "_after", Vector2(x, -1.0), Vector3(x, 1.0, 0.5))


## does its arm go through its own slip? Measured as the middle of arm and hand, and 2 cm round it, against the sheet
func _through(t: Traveler, slip: Transform3D) -> void:
	var a: Array = ["arm_R", "elbow_R", "hand_R"].map(t.puppet.joint)
	a.append(a[2] + (a[2] - a[1]).normalized() * 0.10)
	var q := a.map(func(v: Vector3) -> Vector3: return slip.affine_inverse() * (t.global_transform * v))
	for i in 3:
		for k_ in 21:
			var p: Vector3 = q[i].lerp(q[i + 1], k_ / 20.0)
			if absf(p.x) < 0.085 and p.y < 0.105 and p.y > 0.0 and absf(p.z + 0.047 * (1.0 - p.y / 0.096)) < 0.02:
				print("through its slip: part ", i, " at ", p, " close ", t.close.x)
				break
