extends "res://tests/moving.gd"
## What never runs out:   godot --headless --fixed-fps 60 res://tests/pantry.tscn
## (the hands and the walking come from tests/moving.gd)

var pantry: Pantry


func tests() -> Array[Callable]:
	pantry = k.get_node("Pantry")
	return [_pictures, _taking, _putting_back, _on_the_ground, _many, _starting_over, _eaten, _coming, _faces, _spoon, _sacks, _balls]


func crate(kind: String) -> Pantry.Crate:
	for c_ in pantry.crates:
		if c_.kind == kind:
			return c_
	return null


func full() -> bool:
	return pantry.crates.all(func(c_: Pantry.Crate) -> bool: return c_.ids.all(func(i: int) -> bool: return k.thing(i) and k.thing(i).shelved))


## in front of the lowest step, looking into this crate
func in_front(b: Pantry.Crate, high := 0.08) -> void:
	var t := k.table_at(Vector2(b.global_position.x, b.global_position.z))
	var here := t.out(Vector2(t.mine(Vector2(b.global_position.x, b.global_position.z)).x, -0.72))      # where one works at it
	await stand(here.x, here.y, b.global_position + Vector3.UP * high)


func from_crate(kind: String) -> Item:
	await in_front(crate(kind))
	await click()
	await wait(0.6)
	return f.hand().held


func _taking() -> void:
	check("every crate is full", full())
	check("no two parts of the kitchen took the same place in the pantry", shared_places().is_empty(), shared_places())
	for kind: String in ["carrot", "onion", "mushroom", "meat"]:
		var were := crate(kind).ids.duplicate()
		var it: Item = await from_crate(kind)
		check("takes one out of the crate: " + kind, it and it.kind == kind and not it.shelved and it.id in were, it)
		await wait(0.8)
		check("the next one lies there: " + kind, full() and crate(kind).ids != were, crate(kind).ids)
		if it:
			k.release(f.hand())
			await wait(0.3)


func _putting_back() -> void:
	var n := k.items.size()
	var it: Item = await from_crate("onion")
	await wait(0.8)
	check("one more than before", k.items.size() == n + 1, [n, k.items.size()])
	var id := it.id
	await in_front(crate("onion"), 0.10)
	await click()
	await wait(2.5)
	check("laid back into the crate it is part of the heap again", k.thing(id) == null and k.items.size() == n and full(), [n, k.items.size(), k.thing(id)])


func _on_the_ground() -> void:
	var it: Item = await from_crate("carrot")
	var id := it.id
	await stand(-1.0, 1.9, Vector3(-1.6, 0.0, 3.2))
	await click()
	await wait(1.5)
	check("put down on the ground it lies there", k.thing(id) == it and it.global_position.y < 0.6 and it.laid, it.global_position)
	it.laid = false
	it._lost = it.stays() - 0.3
	it.sleeping = false
	await wait(1.6)
	check("what only fell there and nobody wants is gone, there are more", k.thing(id) == null)
	var old := thing("carrot", 0) as Food
	old.global_position = Vector3(-1.6, 0.3, 2.2)
	old.sleeping = false
	await wait(1.0)
	old._lost = old.stays() - 0.3
	await wait(1.6)
	check("what lay on the table from the start comes home", is_instance_valid(old) and old.global_position.y > 0.9)


func _many() -> void:
	var seen := {}
	var ok := true
	for i in 40:
		var it := crate("carrot").gives(Vector3.ZERO)
		if it == null:
			await wait(0.5)
			it = crate("carrot").gives(Vector3.ZERO)
		if it == null or seen.has(it.id):
			ok = false
			continue
		seen[it.id] = true
		k.vanish(it)
		await wait(0.25)
	await wait(1.0)
	check("forty carrots later the crate is still full, and no number came twice", ok and full(), seen.size())
	var cuts := k.get_node("Cuts")
	var a := k.new_id()
	var o := thing("onion", 0) as Food
	var d := o.lump.along(Vector3.UP)
	var p: Food = cuts._split(o, Vector3.RIGHT, 0.0, a, true, 1)
	check("a cut onion is two things", p and p.id == a and cuts.knows(a), d)
	var rest: int = cuts.pack().size()
	k.remove_item(o.id)
	check("a piece whose other half is eaten is still told to friends", cuts.pack().size() == rest, rest)
	k.remove_item(a)
	check("and forgotten when all of it is eaten", cuts.pack().size() == rest - 1)
	check("its number is not given again", k.new_id() != a)


func _starting_over() -> void:
	var it: Item = await from_crate("mushroom")
	await stand(0.0, -1.00, Vector3(0.0, 1.0, 0.42))         # past the ladle that lies across the pot
	await click()
	await wait(1.0)
	check("a mushroom from the crate lies on the table", is_instance_valid(it) and it.global_position.y > 0.9 and not it.shelved and it.holders.is_empty(), it)
	var id := it.id
	k.remove_item(thing("meat", 0).id)
	k.tidy()
	await wait(1.0)
	check("starting over puts it back into the crate", k.thing(id) == null and full())
	var there := {}
	for i in k.items:
		there[i.id] = true
	check("and what was eaten lies on the table again", k._laid.all(func(p: Array) -> bool: return there.has(p[1])))


## a friend who comes now has to get the same table, also when half of something is eaten
func _eaten() -> void:
	var cuts := k.get_node("Cuts")
	var o := thing("carrot", 1) as Food
	var root := o.id
	var a := k.new_id()
	cuts._split(o, Vector3.BACK, 0.0, a, true, 1)
	var b := k.new_id()
	cuts._split(k.thing(a), Vector3.BACK, -0.04, b, true, 1)
	k.remove_item(root)
	var it: Item = await from_crate("meat")
	k.release(f.hand())
	await wait(0.6)
	var w: Dictionary = bytes_to_var(var_to_bytes(k.whole()))
	var want := _list(k)
	var other := Kitchen.new()
	other.view = k.view
	add_child(other)
	other.become(w)
	var got := _list(other)
	check("a friend who comes late has the same things", want == got, [want.size(), got.size(), _less(want, got), _less(got, want)])
	check("among them half a carrot whose rest is eaten", other.thing(a) and other.thing(b) and other.thing(root) == null)
	check("cut the same", other.thing(b) and absf((other.thing(b) as Food).volume() - (k.thing(b) as Food).volume()) < 1e-9)
	k.view.use_camera(k.my_cook().camera)
	other.queue_free()
	await wait(0.2)
	check("the beef too", is_instance_valid(it))


func _list(kk: Kitchen) -> Array:
	var out := []
	for i in kk.items:
		out.append("%d %s" % [i.id, i.kind])
	out.sort()
	return out


func _less(a: Array, b: Array) -> Array:
	return a.filter(func(x: String) -> bool: return x not in b)


## No little picture on the slate may hold a cross: a dot with arms of the same length to all four sides and nothing in the corners
func _pictures() -> void:
	var bad := []
	var all := Plugs.lines("chalk")
	for kind: String in all:
		var p: Array = all[kind].picture
		check("seven rows of seven: " + kind, p.size() == 7 and p.all(func(r: String) -> bool: return r.length() == 7))
		var on := func(x: int, y: int) -> bool: return y >= 0 and y < p.size() and x >= 0 and x < p[y].length() and p[y][x] == "#"
		for y in p.size():
			for x in 7:
				if on.call(x, y) and on.call(x - 1, y) and on.call(x + 1, y) and on.call(x, y - 1) and on.call(x, y + 1) \
						and not on.call(x - 1, y - 1) and not on.call(x + 1, y - 1) and not on.call(x - 1, y + 1) and not on.call(x + 1, y + 1):
					bad.append([kind, x, y])
	check("no picture holds a cross", bad.is_empty(), bad)


func _coming() -> void:
	var before := pantry._here.duplicate()
	check("in a test version everything is there", before.size() == Pantry.lines().size(), before)
	pantry.only(["carrot", "salt"])
	await wait(0.3)
	check("only two of them", pantry.has("carrot") and pantry.has("salt") and not pantry.has("onion") and pantry.crates.size() == 1 and k.items.all(func(i: Item) -> bool: return i.kind != "oil_cruet" or i.id < 1000) and thing("salt_cellar") != null)
	check("the crate that went took its onions along", k.items.all(func(i: Item) -> bool: return i.kind != "onion" or not i.shelved))
	pantry.bring("onion")
	pantry.bring(["oil", "potato"])
	await wait(1.2)
	check("three more come in a running game", pantry.has("onion") and crate("onion") and full() and thing("oil_cruet") and crate("potato"), pantry._here)
	pantry.bring("onion")
	check("twice is once", pantry.crates.size() == 3, pantry.crates.size())
	pantry.bring("no such food")
	check("what nobody has made is left out", pantry.crates.size() == 3 and not pantry.has("no such food"))
	var it: Item = await from_crate("potato") if crate("potato").global_position.x < 1.6 else crate("potato").gives(Vector3.ZERO)
	check("one can be taken out of the new crate", it and it.kind == "potato", it)
	var w: Dictionary = bytes_to_var(var_to_bytes(k.whole()))
	var other := Kitchen.new()
	other.view = k.view
	add_child(other)
	other.become(w)
	var his: Pantry = other.get_node("Pantry")
	check("a friend who comes late has the same ones", his._here == pantry._here and _list(k) == _list(other), [his._here, _less(_list(k), _list(other)), _less(_list(other), _list(k))])
	k.view.use_camera(k.my_cook().camera)
	other.queue_free()
	pantry.only(before)
	await wait(1.0)
	check("and everything is back", full() and pantry._here == before)


func _faces() -> void:
	var fine := {bad = "", raw = 0.0, over = 0.0, burnt = 0.0, muddy = 0.0, word = "good", kinds = {a = 1, b = 1, c = 1}}
	var ask := func(change: Dictionary) -> String: return Tasting.face_for(fine.merged(change, true))
	check("a good soup of three things is a joy", ask.call({}) == "delighted")
	check("raw meat is not", ask.call({bad = "raw"}) == "disgusted")
	check("nor far too much salt", ask.call({bad = "salt"}) == "salty")
	check("a hard carrot", ask.call({raw = 0.6}) == "hard")
	for word: String in ["bland", "salty", "sour", "bitter", "spicy", "sweet", "fatty", "smoky", "muddy", "good"]:
		check("a face for " + word, ask.call({word = word}) in Face.FACES, ask.call({word = word}))
		check("and a picture", Savour.PICTURES.has(Savour.about(fine.merged({word = word}, true))[0]), Savour.about(fine.merged({word = word}, true)))
	check("a hard carrot in a soup without salt needs both", Savour.about(fine.merged({raw = 0.6, word = "bland"}, true)) == PackedStringArray(["time", "salt"]))
	for n: String in Savour.PICTURES:
		for rows: Array in Savour.PICTURES[n]:
			check("thirteen by thirteen: " + n, rows.size() == Savour.DOTS and rows.all(func(r: String) -> bool: return r.length() == Savour.DOTS))


## with real clicks: dip in, see the face, salt it, see another one
func _spoon() -> void:
	var soups: Liquids = k.get_node("Liquids")
	soups.stew.steams = false
	var tasting := Tasting.at(k)
	var spoon := thing("tasting_spoon")
	var pot := thing("pot")
	await _taste(spoon, pot)
	check("plain water needs salt", _says(spoon) == "bland", _says(spoon))
	check("and something in it: the steam draws both", tasting._spoons[spoon.id].pictures == PackedStringArray(["food", "salt"]) and tasting._spoons[spoon.id].steam.visible, tasting._spoons[spoon.id].pictures)
	check("it stays where one can see it", k.my_cook().head.distance_to(spoon.global_transform * Tasting.HOLLOW) < 0.42, k.my_cook().head.distance_to(spoon.global_transform * Tasting.HOLLOW))
	check("level, or the soup would run out", (spoon.global_basis.y.normalized()).y > 0.97, spoon.global_basis.y)
	await wait(3.6)
	check("then it is an ordinary spoon again", not tasting.looking(spoon) and f.hand().held == spoon and not tasting._spoons[spoon.id].mesh.visible and not tasting._spoons[spoon.id].steam.visible)
	soups.season(pot, {"~salt": soups.brews[pot.id].amount() * 0.05})
	await _taste(spoon, pot)
	check("far too much salt is salty", _says(spoon) == "salty", _says(spoon))
	check("the steam says it too", "sea" in tasting._spoons[spoon.id].pictures, tasting._spoons[spoon.id].pictures)
	await click()
	await wait(0.6)
	check("another click puts an end to it", not tasting.looking(spoon) and f.hand().held == spoon)
	var full_: float = soups.brews[pot.id].amount()
	await stand(-0.35, -1.10, Vector3(-0.105, 0.95, -0.62))
	await click()
	await wait(1.0)
	check("and it can be laid down", f.hand().held == null and spoon.global_position.y > 0.9, spoon.global_position)
	check("tasting takes nothing worth talking about", absf(full_ - soups.brews[pot.id].amount()) < 5.0)


func _says(spoon: Item) -> String:
	return Tasting.at(k)._spoons.get(spoon.id, {word = "nothing"}).word


func _taste(spoon: Item, pot: Item) -> void:
	await stand(0.0, -1.10, spoon.global_position)
	if f.hand().held != spoon:
		await click()
		await wait(0.7)
	await stand(0.0, -1.10, pot.global_position + Vector3(0, 0.12, 0))
	check("over the pot it wants to taste", f.job == "taste", f.job)
	await click()
	await wait(2.6)


## lentils out of the sack on the low back of the wagon, over into the pot, all by clicks
func _sacks() -> void:
	var t := k.table_at(Vector2(-3.48, -0.42))
	var grains := Grains.at(k)
	var sacks: Array[Item] = [thing("lentil_sack"), thing("pea_sack"), thing("small_rice_sack"), thing("flour_sack")]
	check("four sacks stand on the wagon's low back, open side up", sacks.all(func(s: Item) -> bool: return s != null and absf(s.global_position.y - 0.50) < 0.01 and s.global_basis.y.y > 0.99), sacks.map(func(s: Item) -> Vector3: return s.global_position))
	var whole := thing("chickpea_sack")
	check("the fifth, with whole chickpeas, stands on the ground beside it", whole != null and Item.near_ground(whole.global_position, 0.03) and whole.global_basis.y.y > 0.97, whole)
	sacks.append(whole)
	check("full", sacks.all(func(s: Item) -> bool: return grains.ml(s) > 900.0), sacks.map(func(s: Item) -> float: return grains.ml(s)))
	var scoop := thing("sack_scoop")
	check("and a scoop lies there", absf(scoop.global_position.y - 0.50) < 0.03, scoop.global_position)
	var here := t.out(Vector2(-0.85, -0.80))
	var pot := thing("pot")
	for s in sacks:
		await stand(here.x, here.y, scoop.global_position + Vector3.UP * 0.03)
		if f.hand().held == null:
			await click()
			await wait(0.7)
		check("the scoop in the hand", f.hand().held == scoop, f.hand().held)
		await stand(here.x, here.y, s.global_position + Vector3.UP * 0.15)
		check("over the sack it wants to scoop: " + s.kind, f.job == "scoop", f.job)
		await click()
		await wait(1.0)
		var got := grains.ml(scoop)
		check("one click fills it", got > 60.0, got)
		await stand(0.0, -1.05, pot.global_position + Vector3.UP * 0.12)
		await click()
		await wait(2.2)
		check("and another empties it into the pot", grains.ml(scoop) < 5.0, [f.job, grains.ml(scoop)])
	var brew: Brew = (k.get_node("Liquids") as Liquids).brews[pot.id]
	check("all of it is in the soup", ["lentils", "peas", "rice", "flour", "chickpeas"].all(func(w: String) -> bool: return brew.everything().get("%" + w, 0.0) + brew.everything().get(w, 0.0) + brew.everything().get("%lump", 0.0) > 5.0), brew.everything())
	k.release(f.hand())
	await wait(6.0)
	check("the sacks are full again", sacks.all(func(s: Item) -> bool: return grains.ml(s) > 900.0), sacks.map(func(s: Item) -> float: return grains.ml(s)))


## what one pours lies there as single ones, goes over the lip one after the other, and none gets lost
func _balls() -> void:
	for kind: String in ["chickpeas", "peas", "rice", "lentils"]:
		await _pour_over(kind)


func _pour_over(kind: String) -> void:
	var g := Grains.at(k)
	var big := Balls.KINDS[kind].most > 0 as bool
	var scoop := thing("sack_scoop")
	var bowl := k.thing(31)                                  # on the cart
	await stand(0.0, -1.05, bowl.global_position)
	g.give(scoop, Lot.handful({kind: 200.0}), Vector2.ZERO, 0.04)
	scoop.freeze = true
	bowl.freeze = true
	var there := bowl.global_position + Vector3(0.055, 0.16, 0.0)      # its lip is over the middle
	scoop.global_transform = Transform3D(Basis(), there)
	await wait(0.6)
	var b: Balls = g.balls.get(scoop.id)
	check("single %s lie in the scoop" % kind, b != null and b.kind == kind and b.n > 100 and g.rolls(scoop) == big and (not big or b.n == ceili(g.ml(scoop) / b.ml)), b.n if b else -1)
	if b == null:
		return
	check("none over its edge", b._at.size() == b.n and range(b.n).all(func(i: int) -> bool: return Vector2(b._at[i].x, b._at[i].z).length() < 0.06 and (b._at[i].y > 0.0 or not big)), b.n)
	var fewer := 0
	var was := g.ml(scoop)
	var out := 0.0                                           # metres something stands out of the tipped scoop
	for i in 60:
		scoop.global_transform = Transform3D(Basis(Vector3.BACK, minf(i / 40.0, 1.0) * 2.3), there)
		await get_tree().process_frame
		await get_tree().physics_frame
		if i > 34 and not big and g.ml(scoop) > 1.0:
			out = maxf(out, g.lot(scoop).heap.highest() - g.lot(scoop).heap.rim.y)
		if g.ml(scoop) < was:
			fewer += 1
			was = g.ml(scoop)
	check("they go over the lip bit by bit", fewer > 8, fewer)
	check("nothing hangs out of it like a sack", out < 0.02, out)
	await wait(1.5)
	check("the scoop is empty", g.ml(scoop) < 0.5 and (b.n == 0 or not b.visible), [g.ml(scoop), b.n])
	var l := g.lot(bowl)
	var got := l.grams() if l else 0.0
	check("nearly all are in the bowl below", got > 120.0, got)
	var c: Balls = g.balls.get(bowl.id)
	check("as single ones", c != null and c.kind == kind and c.visible and (not big or g.rolls(bowl) and absi(c.n - ceili(g.ml(bowl) / c.ml)) < 2), [g.ml(bowl), c])
	g.grab(bowl, 9999.0, Vector2.ZERO, 1.0)
	await wait(0.3)
	check("and gone with them", not g.rolls(bowl) and (c == null or c.n == 0 or not c.visible))


## crates that stand in each other (a cheese or a pumpkin has none, so they may stand closer than two crates)
func shared_places() -> Array:
	var out := []
	var all: Array = (k.get_node("Pantry") as Pantry).crates
	for i in all.size():
		for j in i:
			var a: Pantry.Crate = all[i]
			var b: Pantry.Crate = all[j]
			var q := a.global_transform.affine_inverse() * b.global_position
			if absf(q.x) < (a.half.x + b.half.x) * 0.5 and absf(q.z) < (a.half.z + b.half.z) * 0.9 and absf(q.y) < 0.08:
				out.append([a.kind, b.kind])
	return out
