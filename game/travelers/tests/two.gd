extends Node
## One of the players in the check two.sh: OUT_FILE host | orders | friend SECONDS_LATER
## fish: the host, three of them share a grilled carp (only where game/seafood/ is)
## orders: the host as well, but they lay down slips and pay, and are of the kinds that do something of their own
## Everyone writes down where the travelers are, what they do and which face they show, four times a second.

static var QUICK := float(OS.get_environment("QUICK")) if OS.has_environment("QUICK") else 3.0      # so many times as fast as the game

var main := Main.new()
var g: Guests
var served: Array[int] = []
var book: FileAccess
var next := 0
var _kinds := []


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Engine.time_scale = QUICK
	book = FileAccess.open(a[0], FileAccess.WRITE)
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.5).timeout
	g = main.kitchen.get_node_or_null("Guests")
	if g == null:
		g = Guests.new()
		g.name = "Guests"
		g.kitchen = main.kitchen
		main.kitchen.add_child(g)
		main.kitchen.parts.append(g)
	if "orders" in a:                                        # the real game has it on for everybody, see main.gd
		main.kitchen.get_node("Evening").on = true
		_kinds = ["door", "lantern", "sleeper"]
	if a[1] == "fish":
		main.start()
		(load("res://travelers/tests/things.gd") as GDScript).grilled(main.kitchen)      # before anybody is there: only the host makes it
		while main.kitchen.cooks.size() < 2:
			await get_tree().process_frame
		for i in 3:
			_call()
		while g.who:
			await get_tree().process_frame
		await get_tree().create_timer(3.0).timeout
	elif a[1] in ["host", "orders"]:
		main.start()
		while main.kitchen.cooks.size() < 2:
			await get_tree().process_frame
		_call()
		await get_tree().create_timer(3.0).timeout
		_call()
		await _serve(0, 0.5)
		await _serve(1, 0.55 if _kinds else 1.0)
		_call()
		await _bread()
		while g.who:
			await get_tree().process_frame
		await get_tree().create_timer(3.0).timeout
	else:
		await get_tree().create_timer(float(a[2]), true, false, true).timeout
		main.go("127.0.0.1")
		while not Net.online:
			await get_tree().process_frame
		while Net.online:
			await get_tree().process_frame
	print("found their way alone: ", g.berth.same.lonely)
	book.close()
	get_tree().quit()


func _call() -> void:
	g.next_kind = _kinds[(g._next - 1) % 3] if _kinds else ""
	g.call_one()


func _serve(i: int, heat: float) -> void:
	while g.who.is_empty() or not g.who.values().any(func(t: Traveler) -> bool: return t.state == "waiting"):
		await get_tree().process_frame
	var b: Item
	for it in main.kitchen.items:
		if it.kind == "bowl" and not it.id in served:
			b = it
			served.append(it.id)
			break
	b.global_transform = Transform3D(Basis(), Vector3(0.30 - 0.5 * i, 1.003, 0.47))
	b.reset_physics_interpolation()
	var soup: Node = main.kitchen.get_node("Liquids")
	var room := Hollow.of(b).room
	soup.brews[b.id] = Brew.new({"broth": room * 0.44, "onion": room * 0.12, "carrot": room * 0.1, "beef": room * 0.1, "~salt": room * 0.0068} if _kinds else {"broth": room * 0.6, "onion": room * 0.15}, 20.0 + 80.0 * heat)
	soup._changed = true                                     # so the friends hear of it


## the third gets a loaf
func _bread() -> void:
	while not g.who.values().any(func(t: Traveler) -> bool: return t.state == "waiting"):
		await get_tree().process_frame
	for it in main.kitchen.items:
		if it.kind == "loaf_1":
			it.global_transform = Transform3D(Basis(), Vector3(0.75, 1.003, 0.47))
			it.reset_physics_interpolation()
			return


func _process(_dt: float) -> void:
	var now := int(Time.get_unix_time_from_system() * 4.0)
	if g == null or now == next or not book.is_open():
		return
	next = now
	for n: int in g.who:
		var t: Traveler = g.who[n]
		if not t.visible:
			continue
		var b := t.bowl.global_position if t._holding and is_instance_valid(t.bowl) else Vector3.ZERO
		book.store_line("%d %d %s %.3f %.3f %.3f %.3f %.3f %s" % [now, n, t.state, t.spot.x, t.spot.z, b.x, b.y, b.z, t.face.shown if t.face.shown else "-"])
	var e: Node = main.kitchen.get_node_or_null("Evening")
	if e:
		for n: int in e.slips:
			if e.papers.has(n):
				var p: Vector3 = e.paper_of(n).global_position
				book.store_line("%d slip%d - %.3f %.3f %.3f %.3f 0 %s" % [now, n, p.x, p.y, p.z, e.slips[n].spot, (e.slips[n].line as String).replace(" ", "_") if e.slips[n].line else "-"])
		var heaps := 0
		for h: int in e.purse.heaps:
			heaps += e.purse.heaps[h][1]
		book.store_line("%d coins - 0 0 0 %d 0 -" % [now, heaps + e.coins])
	for it in main.kitchen.items:
		if it.kind == "carp_open":
			book.store_line("%d fish%d - %.3f %.3f %.3f %.3f 0 -" % [now, it.id, it.global_position.x, it.global_position.y, it.global_position.z, it.left()])
		if it.kind == "loaf_1":
			book.store_line("%d loaf%d - %.3f %.3f %.3f %.3f 0 -" % [now, it.id, it.global_position.x, it.global_position.y, it.global_position.z, 1.0 - Ware.eaten(it)])
		if it.kind == "bowl":
			var full: float = main.kitchen.get_node("Liquids").taste(it).get("amount", 0.0)
			book.store_line("%d bowl%d - %.3f %.3f %.3f %.3f 0 -" % [now, it.id, it.global_position.x, it.global_position.y, it.global_position.z, full])
