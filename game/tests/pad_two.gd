extends "res://tests/pad.gd"
## A friend with a controller at somebody else's cart. Two of these run at once, see tests/pad_two.sh: `host` only looks on, `friend` comes and works.


func _ready() -> void:
	process_priority = 1000
	_early()
	get_tree().root.add_child.call_deferred(main)
	await wait(0.3)
	k = main.kitchen
	Settings.keep = false
	var friend := "friend" in OS.get_cmdline_user_args()
	if friend:
		await wait(2.0)
		main.go("127.0.0.1")
	else:
		main.start()
	for i in 200:
		if k.cooks.size() >= 2 and k.flat and k.my_cook():
			break
		await wait(0.1)
	f = k.flat
	c = k.my_cook()
	print("COOKS ", k.cooks.size())
	await wait(1.5)
	if friend:
		await _works()
	else:
		await _looks_on()
	get_tree().quit()


func _works() -> void:
	h.c = c
	var was := c.place
	left(Vector2(0, 1))
	await wait(0.5)
	left(Vector2.ZERO)
	print("WALKED %.2f" % c.place.distance_to(was))
	var had: Array[Item] = []
	for kind: String in ["knife", "ladle", "salt_cellar", "bowl", "jug", "board"]:
		for it in k.items:
			if had.size() < 2 and it.kind == kind and it.inside == null and it.holders.is_empty() and it.global_position.y > 0.7 and absf(it.global_position.x) < 1.6 and absf(it.global_position.z) < 0.7:
				await before(it)
				if await takes(had.size(), it):
					had.append(it)
					print("TOOK ", kind)
	if had.size() < 2:
		print("WRONG nothing to take, ", had)
		return
	await wait(1.0)
	print("HOLDS %d %d" % [had[0].id, had[1].id])
	await _free_place()
	await squeeze(1)
	await wait(1.0)
	f.look_to(Vector3(0.3, 1.0, -6.0))
	await wait(0.2)
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	await wait(3.0)
	print("FREE ", c.hands[0].held == null and c.hands[1].held == null)
	for it in had:
		print("AT %d %s %s" % [it.id, it.kind, it.global_position.snappedf(0.01)])
	await wait(1.0)


func _looks_on() -> void:
	var said := ""
	while k.cooks.size() >= 2:
		for p: int in k.cooks:
			if p != k.me():
				var a: Hand = k.cooks[p].hands[0]
				var b: Hand = k.cooks[p].hands[1]
				var s := "SEES %d %d" % [a.held.id if a.held else 0, b.held.id if b.held else 0]
				if s != said:
					print(s)
				said = s
		var at := "".join(k.items.filter(func(it: Item) -> bool: return it.inside == null).map(func(it: Item) -> String: return "|%d %s" % [it.id, it.global_position.snappedf(0.01)]))
		await wait(0.1)
		if k.cooks.size() < 2:
			print("LAST ", at)
