extends "res://tests/wood.gd"
## Baskets, and everything that grows:   godot --headless --fixed-fps 60 res://tests/gather.tscn

var g: Gather


func _tests() -> Array[Callable]:
	g = k.get_node("Gather")
	return [_grows, _bare_hand, _wear, _pick, _click_one, _full, _tip, _put_in, _hang, _from_hook, _ground, _swap, _on_your_back, _beside, _late, _truffle, _walnuts, _hazel, _strew, _over_again]


func mine() -> Trug:
	return g.trug_of(k.me())


func patch(kind: String) -> WildPatch:
	for p in g.patches:
		if p.kind == kind:
			return p
	return null


func left_in(p: WildPatch) -> int:
	return p.there.count(1)


func count(kind: String) -> int:
	return k.items.filter(func(it: Item) -> bool: return it.kind == kind).size()


func to_plant(p: WildPatch, n: int) -> void:
	var m := p.middle(n)
	var from := Vector2(m.x, m.z)
	var best := from
	for i in 12:                                             # from a side where one can stand
		var q := k.room_for(from, from + Vector2.from_angle(i * TAU / 12.0) * 0.75)
		if q.distance_to(from) < 1.0 and q.distance_to(from) > 0.5:
			best = q
			break
	k.my_cook().place = best
	await look(m)
	await look(m)


## the first one that still stands
func first(p: WildPatch) -> int:
	return p.there.find(1)


func _grows() -> void:
	var bad_ones := []
	for p in g.patches:
		if p.plants.is_empty():
			bad_ones.append(p.name)
		for t in p.plants:
			var low := t.origin.y - Clearing.high(Vector2(t.origin.x, t.origin.z))
			if p.kind not in ["sumac", "oyster_mushroom"] and (low < -0.05 or low > 0.08):
				bad_ones.append([p.name, low])
	check("everything grows, on the ground", g.patches.size() >= 9 and bad_ones.is_empty(), bad_ones)
	var p := patch("chanterelle")
	var was := p.plants.duplicate()
	g.grow(2)
	check("the next morning it stands elsewhere", p.plants != was)
	g.grow(1)
	check("and the same day is the same for everybody", p.plants == was)


func _bare_hand() -> void:
	var p := patch("chanterelle")
	var n := left_in(p)
	await to_plant(p, first(p))
	check("a mushroom can be picked", f.job == "take" and f._job.get_script().resource_path.ends_with("gather_pick.gd"), f.job)
	await press()
	await wait(0.6)
	await calm()
	check("one click, one mushroom in the hand", f.hand().held != null and f.hand().held.kind == "chanterelle" and left_in(p) == n - 1, [f.hand().held, n, left_in(p)])
	if f.hand().held:
		check("it is real food", f.hand().held is Food)


func _wear() -> void:
	var t := k.thing(Gather.TRUGS[0]) as Trug
	check("two baskets hang at the cart, two at the pantry", g.trugs().size() == 4 and t.hooked and not g.free_hook(0) and not g.free_hook(1))
	if f.hand().held:                                        # straight into the hanging basket
		await stand(t.global_position, 0.75, Vector2(0.6, -1))
		await look(t.global_position + Vector3.UP * 0.12)
		check("what you hold goes into it", f.job == "put" and f._job.get_script().resource_path.ends_with("gather_basket.gd"), f.job)
		await press()
		await wait(0.6)
		await calm()
		check("and lies in it", t.things.size() == 1 and f.hand().held == null, [t.things.size(), f.hand().held])
	await stand(t.global_position, 0.75, Vector2(0.6, -1))
	await look(t.global_transform * Vector3(0, Trug.HANDLE - 0.01, 0))
	await press()
	await wait(0.7)
	await calm()
	if mine() == null:                                       # you took out what lay in it: hold its side
		check("taken by its side", false, [f.job, f.over])
		return
	check("it hangs on your arm", mine() == t and f.hand().held == null and not t.hooked)
	check("at the left side, not far", t.global_position.distance_to(k.my_cook().head) < 1.3, t.global_position.distance_to(k.my_cook().head))
	check("its hook is free", g.free_hook(0))


func _pick() -> void:
	var p := patch("mint")
	var t := mine()
	var had := t.things.size()
	var n := left_in(p)
	await to_plant(p, first(p))
	f.grip = true
	for i in 200:                                            # there and back over the patch
		f.drag = Vector2(0.007 if i % 100 < 50 else -0.007, 0.0)
		await get_tree().process_frame
	f.grip = false
	await wait(0.8)
	await calm()
	var got := t.things.size() - had
	check("holding and moving picks many", got >= 4 and left_in(p) == n - got, [got, n, left_in(p)])
	check("all have landed", t.things.all(func(e: Dictionary) -> bool: return not e.air) and g._air.is_empty())
	check("nobody is left in the hand", f.hand().held == null and f.state == FlatHands.FREE, f.state)
	var ok := true
	for e in t.things:
		var at: Vector4 = e.at
		ok = ok and Vector2(at.x / Trug.AX, at.z / Trug.AZ).length() < 1.05 and at.y < Trug.HIGHEST
	check("they lie inside the basket", ok, t.things.map(func(e: Dictionary) -> Vector4: return e.at.snapped(Vector4.ONE * 0.01)))


func _click_one() -> void:
	var p := patch("sorrel")
	var t := mine()
	var had := t.things.size()
	await to_plant(p, first(p))
	await press()
	await wait(1.2)
	check("one click, a handful in the basket", t.things.size() > had + 1 and t.things.size() <= had + 5, [had, t.things.size()])


func _full() -> void:
	var t := mine()
	var safe := 0
	while t.room("penny_bun") and safe < 60:
		t.add("penny_bun")
		safe += 1
	check("a basket holds a good deal, but not everything", t.things.size() > 12 and safe < 60, t.things.size())
	var p := patch("penny_bun")
	var n := left_in(p)
	await to_plant(p, first(p))
	await press(0.8)
	await wait(0.6)
	await calm()
	check("a full one takes no more: the next is in your hand", left_in(p) == n - 1 and f.hand().held != null, [n, left_in(p), f.hand().held])
	if f.hand().held:
		k.remove_item(f.hand().held.id)
		await wait(0.1)
	while t.things.size() > 9:
		t.pop("penny_bun" if t.things.any(func(e: Dictionary) -> bool: return e.kind == "penny_bun") else "")


## places on the cook's side of the counter, the ones with most room first
## where most room is on the table for cutting: only there one empties a basket
func bare_table() -> Array:
	var all := []
	for i in 13:
		for off: float in [-0.20, -0.10, 0.0]:
			var p := Places.on_table("cutting", -0.60 + i * 0.10, off, Kitchen.TOP)
			var room := 0.80 - absf(-0.60 + i * 0.10)
			for it in k.items:
				if it.kind != "board" and absf(it.global_position.y - Kitchen.TOP) < 0.3:
					room = minf(room, Vector2(it.global_position.x - p.x, it.global_position.z - p.z).length() - it.wide())
			all.append([room, p])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return all.map(func(a: Array) -> Vector3: return a[1])


func _tip() -> void:
	var t := mine()
	var kinds := t.things.map(func(e: Dictionary) -> String: return e.kind)
	for p: Vector3 in bare_table().slice(0, 12):             # coals or a slate may stand there
		k.my_cook().place = Vector2(p.x, p.z).move_toward(Places.stand("cutting"), 0.62)
		await look(p)
		if f.job == "pour":
			break
	check("over the table it can be tipped out", f.job == "pour", [f.job, f.over])
	var before := k.items.size()
	f.grip = true
	var low := INF
	var hands := 0.0
	for i in 40:
		await get_tree().process_frame
		if i == 3:
			f.grip = false
		if i > 28:                                            # tipped over by now
			for p: Vector3 in [Vector3(0.15, 0.14, 0), Vector3(-0.15, 0.14, 0), Vector3(0.115, 0.28, 0), Vector3(-0.115, 0.28, 0), Vector3(0, 0.372, 0)]:
				low = minf(low, (t.global_transform * p).y)
			for h in k.my_cook().hands:
				hands = maxf(hands, h.shown.origin.distance_to(t.global_transform * Vector3(0, 0.15, 0)))
	check("tipped out it hangs over the table, not in it", low > Kitchen.TOP, low - Kitchen.TOP)
	check("both hands hold it", hands < 0.36, hands)
	await wait(1.4)
	await calm()
	check("one click empties it", t.things.is_empty() and k.items.size() == before + kinds.size(), [t.things.size(), k.items.size() - before, kinds.size()])
	check("it is on your arm again", mine() == t and f.state == FlatHands.FREE)
	await wait(1.0)
	var fell := []
	for it in k.items.slice(before):
		if it.global_position.y < Kitchen.TOP - 0.05:
			fell.append([it.kind, it.global_position])
	check("everything stays on the table", fell.is_empty(), fell)


func _put_in() -> void:
	var t := mine()
	await wait(0.3)
	for it: Item in k.items.filter(func(i: Item) -> bool: return i.kind == "mint"):       # one of them may lie under the others
		await look(it.drawn() * (it.skin.mesh.get_aabb().get_center()))
		await press()
		await wait(0.7)
		await calm()
		if f.hand().held:
			break
	check("one of them in the hand", f.hand().held != null, f.hand().held)
	if f.hand().held == null:
		return
	k.my_cook().place = Vector2(0.1, -2.0)
	k.my_cook().pitch = -1.3
	await wait(1.0)
	check("it can go back into the basket on your arm", f.job == "put", [f.job, f.over])
	await press()
	await wait(0.8)
	check("and does", t.things.size() == 1 and f.hand().held == null, [t.things.size(), f.hand().held])
	k.my_cook().pitch = -1.3
	await wait(1.0)
	await press()
	await wait(0.7)
	await calm()
	check("and out again, by hand", t.things.is_empty() and f.hand().held != null, [t.things.size(), f.hand().held])
	if f.hand().held:
		k.remove_item(f.hand().held.id)


func _hang() -> void:
	var t := mine()
	await stand(g.hooks[0].global_position, 0.9, Vector2(0.7, -1))
	await look(g.hooks[0].to_global(Vector3(0, 0, 0.2)))
	check("its hook takes it back", f.job == "put", [f.job, f.over])
	await press()
	await wait(0.8)
	await calm()
	check("it hangs there again", mine() == null and t.hooked and t.global_position.distance_to(g.hung(0).origin) < 0.01, t.global_position)


func _from_hook() -> void:
	var t := k.thing(Gather.TRUGS[0]) as Trug
	t.things.clear()
	for i in 5:
		t.add("chanterelle")
	await wait(0.1)
	var c := t.at_ray(t.global_position + Vector3.UP, Vector3.DOWN)
	await stand(t.global_position, 0.7, Vector2(0.5, -1))
	await look(t.global_transform * t.place(c) * (Gather.model("chanterelle").mid as Vector3))
	await press()
	await wait(0.7)
	await calm()
	check("out of a hanging basket one takes things like out of a crate", f.hand().held != null and f.hand().held.kind == "chanterelle" and t.things.size() == 4, [f.hand().held, t.things.size()])
	if f.hand().held:
		k.remove_item(f.hand().held.id)


func _ground() -> void:
	var t := k.thing(Gather.TRUGS[0]) as Trug
	await stand(t.global_position, 0.8, Vector2(0.6, -1))
	await look(t.global_transform * Vector3(0, Trug.HANDLE - 0.01, 0))
	await press()
	await wait(0.7)
	await calm()
	check("with things in it, its handle puts it on your arm", mine() == t, [f.job, f.over, f.hand().held])
	k.my_cook().place = Vector2(0, 7.6)
	await look(Vector3(0, 0, 8.3))
	check("the ground takes it", f.job == "put", [f.job, f.over, f._hit.get("position")])
	await press()
	await wait(0.8)
	await calm()
	var at := t.global_position
	check("it stands on the ground", mine() == null and not t.hooked and absf(at.y - Clearing.high(Vector2(at.x, at.z))) < 0.05, [at, Clearing.high(Vector2(at.x, at.z))])
	check("with all that was in it", t.things.size() == 4, t.things.size())


func _swap() -> void:
	var t := k.thing(Gather.TRUGS[0]) as Trug
	var u := k.thing(Gather.TRUGS[1]) as Trug
	await stand(u.global_position, 0.8, Vector2(1, -0.2))
	await look(u.global_position + Vector3.UP * 0.05)
	await press()
	await wait(0.7)
	await calm()
	check("the other one on your arm", mine() == u)
	k.my_cook().place = Vector2(-2.5, 8)
	var takes := []
	for deep: float in [-1.0, -1.15, -1.3]:                  # it hangs before your eyes then, and still you mean the ground
		k.my_cook().pitch = deep
		await wait(0.5)
		if f.job == "take":
			takes.append([deep, f.over])
	check("looking down past an empty basket on your arm never takes hold of it", u.things.size() > 0 or takes.is_empty(), takes)
	await stand(t.global_position, 0.8, Vector2(0.3, 1))
	await look(t.global_transform * Vector3(0, Trug.HANDLE - 0.01, 0))
	await press()
	await wait(0.8)
	await calm()
	check("two baskets change places", mine() == t and u.worn == 0 and not u.hooked, [mine(), u.worn])


## how far behind your back it is, metres
func behind(t: Trug) -> float:
	var c := k.my_cook()
	return (c.facing().inverse() * (t.global_position - Vector3(c.place.x, t.global_position.y, c.place.y))).z


## what takes both arms: the basket hangs behind you so long, and nobody has to put it down
func _on_your_back() -> void:
	var t := mine()
	var tw: Twigs = (k.get_node("Woods") as Woods).twigs
	for i in 5:                                              # a mushroom may stand in the first ones
		var p := tw.at[i * Twigs.EACH + 1].origin
		await go(Vector2(p.x, p.z + 0.7))
		await look(p)
		if f.over == tw.knob:
			break
	check("sticks, not a place for the basket", f.job == "take" and f.over == tw.knob, [f.job, f.over])
	await press()
	await calm()
	await wait(0.9)
	var a := f.hand().held as Armful
	check("the first click takes them, with a basket on your arm", a != null and a.parts.size() == Twigs.EACH, a)
	check("the basket is still yours, and hangs behind you", mine() == t and behind(t) > 0.15, [mine(), behind(t)])
	k.my_cook().pitch = -0.6
	await wait(0.3)
	check("where you don't see it", not k.my_cook().camera.is_position_in_frustum(t.global_transform * Vector3(0, 0.1, 0)))
	await drop_all()
	await wait(1.2)
	check("with free arms it comes back to your left one", mine() == t and behind(t) < 0.1, behind(t))
	for it: Item in k.items.duplicate():
		if it is WoodPiece or it is Armful:
			k.remove_item(it.id)
	await wait(0.2)


## looking down, you find what is in it. But never before a plant or a stick you want to take
func _beside() -> void:
	var t := mine()
	var c := k.my_cook()
	var tw: Twigs = (k.get_node("Woods") as Woods).twigs
	var side := func() -> float: return (c.camera.global_transform.affine_inverse() * (t.global_transform * Vector3(0, 0.1, 0))).x
	c.place = Vector2(-2.5, 8)
	c.pitch = -1.3
	await wait(1.2)
	var free: float = side.call()
	for i in 5:                                              # a mushroom may stand in the first ones
		var p := tw.at[i * Twigs.EACH + 1].origin
		await go(Vector2(p.x, p.z + 0.5))
		await look(p)
		if f.over == tw.knob:
			break
	await wait(0.8)
	var stick: float = side.call()
	check("it waits at your side while you look at sticks", stick < -0.25 and free > stick + 0.1, [free, stick])


func _late() -> void:
	var t := mine()
	if t == null:
		check("a basket to look at", false)
		return
	var kinds := t.things.map(func(e: Dictionary) -> String: return e.kind)
	var data := t.pack()
	t.things.clear()
	t.unpack(data)
	check("late friends see the same in it", kinds == t.things.map(func(e: Dictionary) -> String: return e.kind) and mine() == t, kinds)
	var all: Dictionary = bytes_to_var(var_to_bytes(g.pack()))
	var n := left_in(patch("mint"))
	g.grow(1)
	check("(it grew again)", left_in(patch("mint")) != n)
	g.unpack(all)
	check("and the same plants gone", left_in(patch("mint")) == n, [n, left_in(patch("mint"))])


## the hazel by the pond. Without the fishing part nobody knows what to do with a stick, and it is only a bush
func _hazel() -> void:
	var h := g.hazel
	check("the hazel stands by the pond", h != null and absf(h.global_position.y - Clearing.high(Vector2(h.global_position.x, h.global_position.z))) < 0.01)
	var c := k.my_cook()
	var where := c.place
	var off := mine()                                              
	var p := h.stands(0).origin
	c.place = Vector2(p.x, p.z) + Vector2(p.x - h.global_position.x, p.z - h.global_position.z).normalized() * 0.62
	await look(h.stands(0) * Vector3(0, 1.15, 0))
	if not HazelBush.gives():
		check("without fishing it is only a bush", f.job != "take" and h.there.count(1) == 3, [f.job, f._hit])
		c.place = where
		return
	check("a rod can be taken", f.job == "take" and h.at_ray(c.camera.project_ray_origin(f.at), c.camera.project_ray_normal(f.at), c.place) == 0, [f.job, f._hit])
	await press(0.1)                                                  # a click is enough, holding is not needed
	await wait(0.35)
	check("it bends first", h.there[0] == 1 and not h.rods[0].global_transform.is_equal_approx(h.stands(0)), h.there)
	await calm()
	var it := k.my_cook().hands[1].held
	check("it breaks off and is in both hands", h.there[0] == 0 and it != null and it.kind == "hazel_stick" and k.my_cook().hands[0].held == it, [h.there, it])
	check("the bush keeps the other two, the taken one is gone", h.there.count(1) == 2 and not h.rods[0].visible)
	check("the basket hangs on your back", off == null or mine() == off and behind(off) > 0.15, behind(off) if off else 0.0)
	var all: Dictionary = bytes_to_var(var_to_bytes(g.pack()))
	g.unpack(all)
	check("a late friend sees two rods", h.there.count(1) == 2 and not h.rods[0].visible and h.rods[1].visible)
	g._do_break(1, 0, 990001, h.stands(0), g.day)
	check("the same one doesn't break twice", k.thing(990001) == null)
	g.grow(g.day + 1)
	check("next morning it stands there again", h.there.count(1) == 3 and h.rods[0].visible)
	var pond: Node = k.get_node_or_null("Fishing")                    # and what it is for
	var fork: Variant = null
	if pond:
		for r: Variant in pond.rods:
			if r.wound < 0.0 and fork == null:
				fork = r
	if it and fork:
		var id := it.id
		var at: Vector3 = fork.home * Vector3(0, 0, -0.55)
		c.place = k.room_for(Vector2(fork.home.origin.x, fork.home.origin.z), Vector2(at.x, at.z) + Vector2(0.9, 0.0))
		await look(at)
		check("the stick fits an empty fork at the pond", f.job == "stand", [f.job, f._hit])
		await press()
		await wait(1.0)
		await calm()
		check("there it is a rod without a line", fork.wound == 0.0 and k.thing(id) == null and f.hand().held == null, [fork.wound, f.hand().held])
		it = null
	if it:
		k.release(c.hands[1])
		k.release(c.hands[0])
		k.remove_item(it.id)
	c.place = where


func _strew() -> void:
	k.my_cook().place = Vector2(-0.95, -0.85)
	var tilts := {}
	for what: String in ["thyme", "sumac", "mint"]:
		var one := k.make(what, k.new_id(), Transform3D(Basis(), Vector3(-0.95, Kitchen.TOP + 0.06, -0.10)))
		await wait(0.5)
		await look(one.global_position)
		await press()
		await wait(0.6)
		tilts[what] = [f.hand().held == one, snappedf(acos(one.global_basis.y.y), 0.01), f.hand().held.kind if f.hand().held else ""]
		if what != "mint":
			k.vanish(one)
	check("carried upright", tilts.values().all(func(e: Array) -> bool: return e[0] and e[1] < 0.78), tilts)
	var it: Item = f.hand().held
	if it == null:
		return
	var strew := k.get_node("Strew") as Strew
	check("nothing falls while you only carry it", f.hand().held == it and strew.falls.is_empty(), [f.hand().held, strew.falls])
	var pot: Item
	for i in k.items:
		if i.kind == "pot" and (pot == null or absf(i.global_position.z) < absf(pot.global_position.z)):      # the one on the counter
			pot = i
	k.my_cook().place = Vector2(pot.global_position.x, -1.0)
	await look(pot.global_position + Vector3.UP * 0.1)
	check("over the pot its leaves can be strewn", f.job == "strew", f.job)
	var had := left_of(it)
	var number := it.id
	await press(1.5)
	await wait(0.5)
	await calm()
	check("some leaves have gone into the soup", is_instance_valid(it) and left_of(it) < had - 1.0 and left_of(it) > 0.0, left_of(it) if is_instance_valid(it) else -1)
	check("and it got thinner", is_instance_valid(it) and it.skin.scale.x < 0.99)
	await press(6.0)
	await wait(0.5)
	await calm()
	check("until all of them have", f.hand().held == null and k.thing(number) == null, f.hand().held)


func left_of(it: Item) -> float:
	return g.strews(it).left


func _over_again() -> void:
	k.tidy()
	await wait(0.5)
	check("starting over: all baskets hang there empty", g.trugs().size() == 4 and g.trugs().all(func(t: Trug) -> bool: return t.hooked and t.things.is_empty()))
	check("and everything grows again", left_in(patch("mint")) == patch("mint").plants.size())


func _truffle() -> void:
	var p := patch("truffle")
	check("truffles are rare", p != null and p.plants.size() >= 2 and p.plants.size() <= 4, p.plants.size() if p else 0)
	var i := 0
	await to_plant(p, i)
	check("cracked earth can be scraped", f.job == "take" and p.closed(i), f.job)
	await press()
	await wait(1.2)
	await calm()
	check("a click scrapes some of it away", p.open[i] >= 2 and p.open[i] < 6 and p.there[i] == 1, p.open[i])
	await to_plant(p, i)
	await press(3.0)
	await wait(0.6)
	await calm()
	var t := mine()
	check("holding digs it out", p.there[i] == 0, [p.open[i], p.there[i]])
	check("and it is in the basket or in the hand", t != null and t.things.any(func(e: Dictionary) -> bool: return e.kind == "truffle") or f.hand().held != null and f.hand().held.kind == "truffle")
	if f.hand().held:
		k.remove_item(f.hand().held.id)


func _walnuts() -> void:
	var p := patch("walnut")
	var tree := Gather.trunk(p.at)
	var n := p.plants.size()
	var lying := left_in(p)
	k.my_cook().place = Vector2(tree.x, tree.y - tree.z - 0.75)
	await look(Vector3(tree.x, Clearing.high(k.my_cook().place) + 1.4, tree.y - tree.z))
	check("the old tree can be shoved", f.job == "shove", [f.job, f._hit])
	var t := mine()
	var had := t.things.size() if t else 0
	await press()
	await wait(3.5)
	await calm()
	var caught := (t.things.size() if t else 0) - had
	check("nuts rain down", p.plants.size() == n + WildPatch.NUTS and p._air.is_empty(), [p.plants.size(), n, p._air.size()])
	check("they lie there, or in a basket", left_in(p) + caught == lying + WildPatch.NUTS, [left_in(p), caught, lying])
	var ok := true
	for x in p.plants:
		ok = ok and Vector2(x.origin.x - tree.x, x.origin.z - tree.y).length() > tree.z
	check("none lies inside the tree", ok)
	await look(Vector3(tree.x, Clearing.high(k.my_cook().place) + 1.4, tree.y - tree.z))
	await press(2.2)
	await wait(3.0)
	await calm()
	check("holding shoves again and again, until none are left up there", p.shakes.size() >= 3 and p.plants.size() == n + WildPatch.NUTS * WildPatch.SHAKES, [p.shakes.size(), p.plants.size()])
	var all: Dictionary = bytes_to_var(var_to_bytes(g.pack()))
	var was := p.plants.duplicate()
	var there := p.there.duplicate()
	g.unpack(all)
	check("a late friend finds the same nuts", p.plants == was and p.there == there)
	for i in p.plants.size():
		if p.there[i] and Clearing.room_at(Vector2(p.plants[i].origin.x, p.plants[i].origin.z)) > 0.3:
			await to_plant(p, i)
			check("a nut can be picked up", f.job == "take", f.job)
			break
