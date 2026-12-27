extends Node
## Checks the horses without a screen, in the real kitchen:
##   godot --headless --fixed-fps 60 --path game res://horse/tests/run.tscn -- [_ours _food _visits _late_friend _lost]

var main := Main.new()
var k: Kitchen
var g: Guests
var s: Stable
var bad := 0
var good := 0


func _ready() -> void:
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	g = k.get_node("Guests")
	s = k.get_node("Stable")
	g.coming = false
	g.next_kids = []                                         # whoever has children by the hand brings no horse
	var only := OS.get_cmdline_user_args()
	for t: Callable in [_ours, _food, _visits, _late_friend, _lost]:
		if only.is_empty() or String(t.get_method()) in only:
			await t.call()
			for q: Traveler in g.who.values():
				q.queue_free()
			g.who.clear()
			s._away()
			await wait(0.3)
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


func wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout


func check(what: String, ok: bool, more: Variant = "") -> void:
	good += 1 if ok else 0
	bad += 0 if ok else 1
	if not ok or more:
		print("ok    " if ok else "WRONG ", what, "  ", more)


func _bring(kind: String, look := "grey") -> Traveler:
	g.next_kind = kind
	s.next_look = look
	var n := g.call_one()
	await wait(0.1)
	return g.who[n]


func _ours() -> void:
	var at := Places.at("horse")
	check("our horse stands at its place", s.ours.position.distance_to(at.origin) < 0.05)
	check("and in the way", k.blocks.filter(func(b: Vector3) -> bool: return Vector2(b.x, b.y).distance_to(Vector2(at.origin.x, at.origin.z)) < 0.9).size() == 3)
	var c := k.my_cook()
	c.head = s.ours.mouth() + Vector3(8, 0, 0)
	c.place = Vector2(8, 6)
	await wait(Stable.LONELY + 6.0)
	check("left alone it falls asleep", s.ours.feels() == "asleep", s.ours.feels())


func _food() -> void:
	var h := s.ours
	var id := 90000
	for what: String in Stable.LIKES + Stable.HATES + ["bowl"]:
		id += 1
		if not Cards.all.has(what):                              # comes with a part that isn't in this version
			print("      no %s yet" % what)
			continue
		var it := k.make(what, id, Transform3D(Basis(), h.mouth()))
		var many := k.items.size()
		s.offer(h, it)
		await wait(0.05)
		var gone := k.thing(id) == null
		check("%s: %s, %s" % [what, "eaten" if gone else "left", h.feels()], gone == (what in Stable.LIKES) and h.feels() == ("happy" if what in Stable.LIKES else "yuck" if what in Stable.HATES else "calm"), "" if many else "")
		if not gone:
			k.remove_item(id)
		await wait(3.5)


func _visits() -> void:
	for kind: String in (["door", "lantern", "wanderer"] if not OS.has_environment("ONLY") else [OS.get_environment("ONLY")]):
		await _visit(kind)


func _visit(kind: String) -> void:
	var blocks := k.blocks.size()
	var pot := k.items.filter(func(i: Item) -> bool: return i.kind == "pot")[0] as Item
	var pot_at := pot.global_position
	var t: Traveler = await _bring(kind, {door = "grey", lantern = "black", wanderer = "dun"}[kind])
	check("%s brings a horse" % kind, s.visit != null)
	await wait(0.5)
	check("and nothing on the counter moves", pot.global_position.distance_to(pot_at) < 0.002 and pot.linear_velocity.length() < 0.01, pot.global_position.distance_to(pot_at))
	var h := s.visit.horse
	var nums := Tests.Numbers.new(h)
	var seen := {rope = 0.0, near = INF, lag = 0.0, wall = INF, parked = INF}
	var gates := {}                                              # name -> [where, the gate, how far it stood open at the least while the horse was in it]
	for d: Dictionary in Clearing.camp().gates:
		gates[d.name] = [Vector2(d.at[0], d.at[2]), main.find_child("Way_" + d.name, true, false), INF]
	var through := func() -> void:
		for w: Array in gates.values():
			for z: float in [-1.3, 0.0, 0.9]:                        # nose, middle, tail
				var p := h.position + Basis(Vector3.UP, h.yaw) * Vector3(0, 0, z)
				if Vector2(p.x, p.z).distance_to(w[0]) < 2.4:
					w[2] = minf(w[2], w[1].open)
	var secs := 0.0
	var look := func() -> void:
		nums.look()
		if s.visit.rope.held.is_valid():
			seen.rope = maxf(seen.rope, s.visit._hand(t).distance_to(s.visit.rope.tied.call()))
			seen.lag = maxf(seen.lag, t.spot.distance_to(h.position))
		for z: float in [-1.1, -0.45, 0.1, 0.62]:
			var p := h.position + Basis(Vector3.UP, h.yaw) * Vector3(0, 0, z)
			seen.near = minf(seen.near, Vector2(p.x, p.z).distance_to(Vector2(t.spot.x, t.spot.z)))
			for r: Array in Clearing.camp().circles:
				seen.wall = minf(seen.wall, Vector2(r[0], r[1]).distance_to(Vector2(p.x, p.z)) - r[2])
	while s.visit and s.visit.stage == "coming" and secs < 40.0:
		look.call()
		through.call()
		await get_tree().process_frame
		secs += 1.0 / 60.0
	seen.parked = h.position.distance_to(Places.at("guest_horse").origin)
	check("%s: its horse is at its place" % kind, s.visit.stage == "here" and seen.parked < 0.12 and absf(wrapf(h.yaw - s.visit.facing(), -PI, PI)) < 0.05, "after %.1f s, %.2f m off" % [secs, seen.parked])
	check("and in the way", k.blocks.size() == blocks + 3)
	while t.state != "waiting" and secs < 60.0:
		await get_tree().process_frame
		secs += 1.0 / 60.0
	await wait(3.0)
	nums._soles = []                                             # not looked at while it stood there
	t.leave(Paths.way_out())
	var out := 0.0
	var took := -1.0
	while s.visit and out < 60.0:
		through.call()
		if is_instance_valid(t):
			look.call()
		else:
			nums.look()
		if OS.has_environment("TELL") and int(out * 60) % 20 == 0:
			print("ok    %.1f s: traveler %.2f m/s, horse %.2f of %.2f, rope %.2f %s, path %d" % [out, t.speed if is_instance_valid(t) else 0.0, h.speed, h.pace, s.visit._hand(t).distance_to(s.visit.rope.tied.call()) if is_instance_valid(t) else 0.0, s.visit.rope.held.is_valid(), h._path.size()])
		if took < 0.0 and s.visit.rope.held.is_valid():
			took = out
		await get_tree().process_frame
		out += 1.0 / 60.0
	check("%s takes it along" % kind, s.visit == null and took > 0.0, "rope after %.1f s, gone after %.1f s" % [took, out])
	check("both gates stand open while it goes through", gates.East[2] > 0.95 and gates.East[2] < INF and gates.West[2] > 0.95 and gates.West[2] < INF, [gates.East[2], gates.West[2]])
	check("the place is free again", k.blocks.size() == blocks)
	check("the rope is long enough", seen.rope < Visit.ROPE * 1.12, "%.2f m at most, horse %.1f m behind at most" % [seen.rope, seen.lag])
	check("it walks into nobody", seen.near > 0.55, "%.2f m" % seen.near)
	check("nor into a tree", seen.wall > 0.25, "%.2f m" % seen.wall)
	check("its hooves stay where they are", nums.slid < 30.0, nums.say())


## what a friend is told who comes in the middle of it
func _late_friend() -> void:
	var blocks := k.blocks.size()
	var t: Traveler = await _bring("nest")
	await wait(5.0)
	var was := s.visit.horse.position
	var told: Array = bytes_to_var(var_to_bytes(s.pack()))
	s.unpack(told)
	check("it comes from where it was", s.visit.horse.position.distance_to(was) < 0.05 and s.visit.stage == "coming" and s.visit.look == "grey")
	var secs := 0.0
	while s.visit.stage == "coming" and secs < 40.0:
		await get_tree().process_frame
		secs += 1.0 / 60.0
	check("and gets to its place", s.visit.stage == "here" and s.visit.horse.position.distance_to(Places.at("guest_horse").origin) < 0.12, s.visit.stage)
	told = bytes_to_var(var_to_bytes(s.pack()))
	s.unpack(told)
	check("it stands there for the next friend", s.visit.stage == "here" and k.blocks.size() == blocks + 3)
	s.unpack([])
	check("and there is none if there is none", s.visit == null and k.blocks.size() == blocks)
	t.state = "waiting"


## the traveler is suddenly not there any more
func _lost() -> void:
	var t: Traveler = await _bring("sleeper")
	await wait(4.0)
	g.who.clear()
	t.queue_free()
	await wait(0.2)
	check("it goes on alone", s.visit and s.visit.stage == "leaving" and not s.visit.rope.held.is_valid())
	var secs := 0.0
	while s.visit and secs < 60.0:
		await get_tree().process_frame
		secs += 1.0 / 60.0
	check("down the road", s.visit == null, "%.1f s" % secs)
