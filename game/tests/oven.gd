extends "res://tests/moving.gd"
## The oven's fire, its rake and its door, and pots and pans in it:
##   godot --headless --fixed-fps 60 res://tests/oven.tscn
## (pizza and bread in it: tests/pizza.tscn and dough/tests/bread.tscn. The hands and the walking come from tests/moving.gd)

const Try := preload("res://tests/oven_try.gd")
const Pot := preload("res://input/jobs/oven_pot.gd")

var o: Oven
var soups: Liquids


func tests() -> Array[Callable]:
	o = k.get_node("Oven")
	soups = k.get_node("Liquids")
	return [_stands, _wood, _rake, _falling, _door, _full_hands, _steam, _in_and_out, _hand_in, _what_fits, _cooks, _frying, _bread, _sings, _sounds, _late_friend, _tidy]


## a place in the oven, in the world
func at(x: float, y: float, z: float) -> Vector3:
	return o.room.to_global(Vector3(x, y, z))


## goes to a place in the oven's own space and looks at another one
func go(x: float, z: float, to: Vector3) -> void:
	var p := at(x, 0, z)
	await stand(p.x, p.z, to)
	await wait(0.4)
	await look(to)


func look(to: Vector3) -> void:
	for i in 12:
		f.look_to(to)
		await get_tree().process_frame


func fire(flame := 0.7, embers := 0.8, hot := 0.9) -> void:
	o.hearth.start()
	o.hearth.flame = flame
	o.hearth.embers = embers
	o.hot = hot


## everything about the oven's heat, so many seconds at once
func burn(secs: float) -> void:
	for i in int(secs / 0.1):
		o.hearth.burn(0.1)
		o._process(0.1)


func open() -> void:
	o.door.lean()
	await wait(0.1)


func close() -> void:
	o.door.global_transform = o.shut_place()
	o.door.shelve(true)
	await wait(0.1)


## a new one in the hands
func hold(kind: String) -> Item:
	var it := k.make(kind, k.new_id(), Transform3D(c.facing(), Vector3(c.place.x, 0.9, c.place.y) - c.facing().z * 0.5))
	it.freeze = true
	f._spot = Vector3.INF
	f._start_take(it)
	await wait(0.6)
	return it


func _stands() -> void:
	check("a real wood fire burns in it", o.hearth.wood.size() == 3 and o.burns > 0.3, [o.hearth.wood.size(), o.burns])
	check("the door leans outside", o.door.shelved and not o.shut() and not o.inside(o.door.global_position), o.room.to_local(o.door.global_position))
	check("it is hot in there, most of all beside the fire", o.heat_at(at(-0.05, 0.05, 0)) > o.heat_at(at(0.25, 0.05, 0)) + 0.05 and o.heat_at(at(0.25, 0.05, 0)) > 0.3, [o.heat_at(at(-0.05, 0.05, 0)), o.heat_at(at(0.25, 0.05, 0))])
	check("the heat doesn't go through the clay", Heat.at(k, at(-0.62, 0.1, 0.0)) == 0.0, Heat.at(k, at(-0.62, 0.1, 0.0)))
	check("some embers lie in the ash hole", o.ash > 0.3 and o._lumps.multimesh.get_instance_transform(0).basis.x.length() > 0.01, o.ash)


func _wood() -> void:
	var s: WoodStack = k.get_node("Woods").stacks[1]
	await stand(s.global_position.x, s.global_position.z + 1.0, s.global_position + Vector3.UP * 0.1)
	await wait(0.4)
	await look(s.global_position + Vector3.UP * 0.1)
	f.grip = true
	await wait(0.9)
	f.grip = false
	await wait(1.0)
	var a := f.hand().held as Armful
	check("an armful from the stack beside it", a != null and a.parts.size() > 3, a.parts.size() if a else 0)
	if a == null:
		return
	fire()
	o.hearth.wood.resize(1)
	o.hearth._build()
	var n := a.parts.size()
	await go(0.0, 1.35, at(0.0, 0.08, 0.35))
	check("in front of its mouth it wants the wood", f.job == "feed", f.job)
	await go(0.75, 1.15, at(0.46, 0.18, 0.15))
	check("beside it one can't throw wood through the wall", f.job != "feed", [f.job, o.room.to_local(f._hit.position) if f._hit else null])
	await go(0.0, 1.35, at(0.0, 0.08, 0.35))
	f.grip = true
	var clear := true
	for i in 90:
		await get_tree().process_frame
		for w in k.get_node("Woods")._air:
			var p := o.room.to_local(w.n.global_position)
			if p.z > 0.50 and p.z < 0.66 and (absf(p.x) > 0.13 or p.y < 0.0 or p.y > 0.22):
				clear = false
	f.grip = false
	await wait(1.2)
	check("it goes in, as much as there is room for", o.hearth.wood.size() == o.hearth.room() and a.parts.size() == n - 3, [o.hearth.wood.size(), a.parts.size()])
	check("through the mouth, not through the clay", clear)
	var was := o.hot
	o.hot = 0.3
	burn(60.0)
	check("the clay gets hot again", o.hot > 0.5, [o.hot, was])


func _rake() -> void:
	fire(0.6, 1.0, 0.95)
	o.ash = 0.4
	o.glow = 0.1
	var r := k.thing(Fire.RAKE)
	r.empty_out()
	await go(0.0, 1.9, at(0, 0, 0.6))
	r.global_position = at(0.3, 0.0, 1.0)
	f._spot = Vector3.INF
	f._start_take(r)
	await wait(0.8)
	check("the rake is in the hand", f.hand().held == r)
	await go(0.0, 1.45, at(0.0, 0.05, 0.3))
	check("it rakes in the oven too", f.job == "rake", f.job)
	f.grip = true
	await wait(0.5)
	var low := 9.0
	for i in 40:
		f.drag = Vector2(0, 0.02)
		await get_tree().process_frame
		var hand := o.room.to_local(f.hand().shown.origin)
		low = minf(low, hand.z)
	f.grip = false
	await wait(0.8)
	check("the hand stays outside of the oven", low > 0.60, low)
	check("embers are gone from the fire", o.hearth.embers < 0.75, o.hearth.embers)
	check("and glow in the ash hole", o.glow > 0.45 and o.ash > 0.5, [o.glow, o.ash])
	await look(at(0.0, 0.05, 0.3))
	var was := o.hearth.embers
	await click()
	await wait(1.6)
	check("a click does it by itself", o.hearth.embers < was - 0.15, [was, o.hearth.embers])
	check("it never goes out", o.hearth.embers > 0.1, o.hearth.embers)


func _falling() -> void:
	fire(0.7, 0.9, 1.0)
	o.hearth.wood.clear()
	o.hearth._build()
	burn(120.0)
	check("two minutes without wood it is still hot enough for bread", o.hot > 0.55 and o.burns < 0.35, [o.hot, o.burns])
	burn(400.0)
	check("then it is cool, but the fire never goes out", o.hot < 0.45 and o.burns >= 0.29, [o.hot, o.burns])
	fire(0.7, 0.9, 1.0)
	await close()
	burn(120.0)
	check("behind the door the flames sink and the heat stays", o.hot > 0.85 and o.burns < 0.3, [o.hot, o.burns])
	var left: float = o.hearth.wood[0].burnt if o.hearth.wood else 1.0
	check("and the wood waits", left < 0.35, left)
	await open()
	burn(30.0)
	check("with air it burns again", o.burns > 0.5, o.burns)


func _door() -> void:
	fire()
	await go(0.35, 1.45, o.door.global_position)
	check("the door can be taken", f.over == o.door, [f.job, f.over])
	await click()
	await wait(0.9)
	check("it is in the hand", f.hand().held == o.door)
	await go(0.0, 1.45, at(0.0, 0.08, 0.40))
	await click()
	await wait(1.0)
	check("a click and it stands in the mouth", o.shut() and f.hand().held == null and o.door.global_position.distance_to(o.shut_place().origin) < 0.002, o.room.to_local(o.door.global_position))
	check("no light comes out", not o._light.visible)
	check("now nothing can be thrown or raked in", not o.rakes(at(0, 0.05, 0.3)) and not o.hearth.means.call(at(0, 0.05, 0.3)))
	await look(o.door.global_position)
	await click()
	await wait(0.9)
	check("and out again", f.hand().held == o.door and not o.shut() and o._light.visible)
	await go(0.2, 1.45, at(0.0, -0.40, 0.60))
	await click()
	await wait(1.0)
	check("beside the mouth it goes back to its place", f.hand().held == null and o.door.global_position.distance_to(o.door.home.origin) < 0.03, o.room.to_local(o.door.global_position))
	await take(o.door)
	await stand(-1.0, 6.0, Vector3(-1.0, 0.0, 7.0))
	k.release(f.hand())
	await wait(3.5)
	check("lost somewhere it comes back by itself", o.door.global_position.distance_to(o.door.home.origin) < 0.03 and o.door.shelved, o.door.global_position)


func _full_hands() -> void:
	await close()
	await go(0.0, 1.45, at(0.0, 0.1, 0.55))
	await hold("wide_pot")
	check("both hands are full", f.cook.hands.all(func(h: Hand) -> bool: return h.held != null))
	await look(o.door.global_position)
	check("then one can still open it", f.job == "open", f.job)
	await click()
	await wait(1.2)
	check("a nudge and it leans outside", not o.shut() and o.door.global_position.distance_to(o.door.home.origin) < 0.01, o.room.to_local(o.door.global_position))
	check("the pot is still in both hands", f.hand().held != null and f.hand().held == f.other().held)
	k.vanish(f.hand().held)
	await wait(0.3)


func _steam() -> void:
	fire(0.7, 0.8, 0.9)
	await close()
	o._vapour_ = 0.0
	await open()
	check("dry air at first", o.steam() < 0.1, o.steam())
	check("water on the hot floor", o.takes_pour(null, at(0.1, 0.01, 0.1), 60.0, Color.WHITE) and o.steam() > 0.7, o.steam())
	check("not on its front", not o.takes_pour(null, at(0.1, 0.01, 0.62), 60.0, Color.WHITE))
	var was := o.steam()
	await close()
	burn(8.0)
	var kept := o.steam()
	await open()
	burn(8.0)
	check("the door keeps the steam, an open mouth doesn't", kept > was * 0.6 and o.steam() < 0.2, [was, kept, o.steam()])


func _in_and_out() -> void:
	fire()
	for kind: String in ["frypan", "wide_pot", "pot", "bowl"]:
		await go(0.0, 1.5, at(0.12, 0.05, 0.3))
		var it := await hold(kind)
		await look(at(0.12, 0.05, 0.3))
		check("%s: point into the mouth to put it in" % kind, f.job == "put", f.job)
		await click()
		var clay := 0.0
		for i in 80:
			await get_tree().process_frame
			var p := o.room.to_local(it.global_position)
			if p.z > 0.45 and p.z < 0.70:
				clay = maxf(clay, absf(p.x))
		await wait(0.4)
		var there := o.room.to_local(it.global_position)
		check("%s: it stands on the floor" % kind, it.holders.is_empty() and there.z < 0.3 and absf(there.y) < 0.02 and there.x > 0.0, there)
		check("%s: it went through the mouth" % kind, clay < 0.06, clay)
		check("%s: it gets hot there" % kind, o.heat_under(it) > 0.4, o.heat_under(it))
		check("%s: it stays there" % kind, absf(it.global_basis.y.y - 1.0) < 0.01)
		await go(0.0, 1.5, it.global_position + Vector3.UP * 0.03)
		check("%s: an empty hand can take it" % kind, f.job == "take" and f.over == it, [f.job, f.over])
		await click()
		await wait(1.4)
		check("%s: and it is outside" % kind, f.hand().held == it and not o.inside(it.global_position), o.room.to_local(it.global_position))
		if it.card.has("two"):
			check("%s: in both hands" % kind, f.other().held == it, f.other().held)
		k.vanish(it)
		await wait(0.4)


## bread and a flat dough go in without the peel too, and never land on the ground under the oven
func _hand_in() -> void:
	fire()
	await go(0.0, 1.5, at(0.12, 0.05, 0.3))
	for flat: bool in [false, true]:
		var name_ := "a flat dough" if flat else "a bun"
		for aim: Vector3 in [Vector3(0.12, 0.05, 0.1), Vector3(0.0, 0.0, 0.66)]:                 # into the mouth, or at its front edge
			var it: Item
			if flat:
				it = k.make("dough", k.new_id(), Transform3D(Basis(), at(0.0, 0.0, 1.0)))
				it.new = false
				it.mix = {flour = 160.0, water = 100.0}
				it.kneaded = 0.9
				it._weigh(it.grams() / Dough.DENSE * 1e-6)
				for i in it.N:
					it.x[i] *= 0.15 / it.radius
					it.z[i] *= 0.15 / it.radius
					it.v[i] *= pow(it.radius / 0.15, 2.0)
				it._dirty = true
				it._new_body()
			else:
				it = Try.bun(k, 260.0, 0.12, at(0.0, 0.0, 1.0))
			it.freeze = true
			f._spot = Vector3.INF
			f._start_take(it)
			await wait(0.7)
			await look(at(aim.x, aim.y, aim.z))
			check("%s in the hand: point into the oven to put it in" % name_, f.job == "put" and f.hand().held == it, [f.job, f._job.get_script().resource_path.get_file() if f._job else "-", o.room.to_local(f._hit.position) if f._hit else "-", f._hit.get("collider")])
			await click()
			await wait(1.9)
			var there := o.room.to_local(it.global_position)
			check("%s: it lies on the hot floor" % name_, it.holders.is_empty() and it.shelved and there.z < 0.36 and there.z > -0.1 and absf(there.y) < 0.03 and it in o.lying(), [there, it.shelved, it.holders.size()])
			check("%s: the hand is out again" % name_, f.hand().held == null and o.room.to_local(f.hand().global_position).z > 0.75, o.room.to_local(f.hand().global_position))
			k.vanish(it)
			await wait(0.3)


func _what_fits() -> void:
	var no := ["cauldron", "bigpot", "ladle", "bigladle", "bucket", "jug", "peel"]
	for it in k.items:
		if it.kind in no and Pot.goes_in(it):
			check("%s stays outside" % it.kind, false)
	check("what is too big, and what is no pot, stays outside", true)
	var lie := []
	for i in 6:
		var p: Variant = o.free_spot(at(0.1, 0, 0.2), 0.14)
		if p == null:
			break
		var b := Try.bun(k, 60.0, 0.0, p)
		b.shelve(true)
		b.global_position = p
		lie.append(b)
	check("full is full", lie.size() < 6 or o.free_spot(at(0.1, 0, 0.2), 0.165) == null, lie.size())
	for b in lie:
		k.vanish(b)
	await wait(0.1)


func _cooks() -> void:
	fire(0.75, 0.9, 1.0)
	var v := k.make("pot", k.new_id(), o.room.global_transform * Transform3D(Basis(), Vector3(0.12, 0.002, 0.1)))
	await wait(0.4)
	soups.fill(v, {water = 900.0}, 30.0)
	await wait(0.4)
	check("a pot of water in there: it warms", soups.fire_under(v) > 0.45, soups.fire_under(v))
	for i in 24:
		await wait(5.0)
		fire(0.75, 0.9, 1.0)
		if soups.boils(v) > 0.3:
			break
	check("and boils", soups.boils(v) > 0.3, [soups.brews[v.id].heat, soups.boils(v)])
	await close()
	await wait(4.0)
	check("behind the door its steam stays in there", o.steam() > 0.25, o.steam())
	await open()
	k.vanish(v)
	await wait(0.2)


func _frying() -> void:
	fire(0.75, 0.9, 1.0)
	var v := k.make("frypan", k.new_id(), o.room.global_transform * Transform3D(Basis(), Vector3(0.14, 0.002, 0.08)))
	await wait(0.4)
	var frying := k.get_node("Frying") as Frying
	var iron: Skillet = frying.irons.get(v.id)
	check("the frying pan knows that it stands in an oven", iron != null and iron.above > 0.4, iron.above if iron else null)
	soups.fill(v, {oil = 12.0}, 20.0)
	await wait(25.0)
	check("the iron gets hot and doesn't smoke", iron.heat > 0.45 and iron.heat < Skillet.SMOKES, iron.heat)
	var bits := []
	for i in 3:
		bits.append(k.make("mushroom", k.new_id(), v.global_transform * Transform3D(Basis(), Vector3(0.055 * (i - 1), 0.07, 0.01))))
	await wait(1.0)
	check("mushrooms lie in it", bits.all(func(b: Item) -> bool: return b.inside == v), bits.map(func(b: Item) -> Item: return b.inside))
	await wait(45.0)
	var all := Morsels.at(k)
	check("they get done in there without anybody turning them", bits.all(func(b: Item) -> bool: return all.of(b).done > 0.6), bits.map(func(b: Item) -> Array: return [snappedf(all.of(b).done, 0.01), snappedf(all.of(b).brown, 0.01), snappedf(all.of(b).black, 0.01)]))
	check("and nothing burns so soon", bits.all(func(b: Item) -> bool: return all.of(b).black < 0.1))
	for b in bits:
		k.vanish(b)
	k.vanish(v)
	await wait(0.2)


## the plan's way: raked out, the loaves in, the door in front. Its colour comes from how hot the dome was when one closed it
func _bread() -> void:
	var seen := {}
	for hot: float in [0.38, 0.85, 1.0]:
		fire(0.4, 0.3, hot)
		o.hearth.wood.clear()
		o.hearth._build()
		o._vapour_ = 0.0
		var b: Item = Try.bun(k, 260.0, 0.0, at(0.14, 0, 0.0))
		b.shelve(true)
		b.global_position = o.spot(at(0.14, 0, 0.0), 0.09)
		var place := b.global_position
		await close()
		var secs := 0.0
		var most := 0.0
		while secs < 200.0:
			await wait(1.0)
			secs += 1.0
			most = maxf(most, o.steam())
			for it in k.of("loaf"):
				if it.global_position.distance_to(place) < 0.1:
					b = it
			if is_instance_valid(b) and (b.baking as Crusting).heart >= Crusting.DONE:
				break
		seen[hot] = [secs, b.baking.sum_up(), most, o.hot]
		await open()
		k.vanish(b)
		await wait(0.1)
	check("a loaf behind the door in the falling oven is done in a minute or two", seen[0.85][0] > 15.0 and seen[0.85][0] < 100.0, seen)
	check("golden and not burnt", seen[0.85][1].x > 0.26 and seen[0.85][1].x < 0.6 and seen[0.85][1].y < 0.05, seen[0.85][1])
	check("out of a cooler oven it is paler, out of a hotter one darker, not coal", seen[0.38][1].x < seen[0.85][1].x - 0.08 and seen[1.0][1].x > seen[0.85][1].x + 0.05 and seen[1.0][1].y < 0.15, [seen[0.38][1], seen[1.0][1]])
	check("its own steam was in there", seen[0.85][2] > 0.2, seen[0.85][2])
	check("another one after it still gets done", seen[0.85][3] > 0.7, seen[0.85][3])


func _late_friend() -> void:
	o.hot = 0.66
	o.ash = 0.8
	o.glow = 0.7
	o._vapour_ = 0.5
	var p := o.pack()
	o.tidy()
	o.unpack(p)
	check("who comes later finds the same oven", absf(o.hot - 0.66) < 0.02 and absf(o.ash - 0.8) < 0.02 and absf(o.glow - 0.7) < 0.02 and absf(o.steam() - 0.5) < 0.05, p)
	var word := PackedFloat32Array([0.5, 0.9, 0.6, 0.0, 2.0])
	o._so_it_is(word)
	await wait(0.1)
	check("the host's word: the heat is right at once, the door may be on its way", absf(o.hot - 0.5) < 0.02 and not o.shut(), [o.hot, o.shut()])
	o._so_it_is(word)
	await wait(0.1)
	check("the second time the door goes where the host sees it", o.shut())
	word[4] = 1.0
	o._so_it_is(word)
	o._so_it_is(word)
	await wait(0.1)
	check("and back", not o.shut() and o.door.rests() == 1)


func _tidy() -> void:
	await close()
	o.hot = 0.2
	k.tidy()
	await wait(0.4)
	check("a new day: open, hot, the door outside", not o.shut() and o.hot > 0.7 and o.door.global_position.distance_to(o.door.home.origin) < 0.01, [o.shut(), o.hot])


## a loaf that has just come out crackles for a while, one that lies in there doesn't
func _sings() -> void:
	await open()
	fire(0.3, 0.8, 0.9)
	var l := k.make("loaf", k.new_id(), Transform3D(Basis(), at(0.12, 0.05, 0.10))) as Loaf
	l.shelve(true)
	l.baking.heart = 1.0
	o._count_steam(0.4)
	check("a loaf in the oven is still", o._sings.is_empty() and o._loaves.has(l.id), [o._loaves, o.lying().size()])
	l.global_position = at(0.0, 0.3, 1.3)
	o._count_steam(0.4)
	check("it crackles once it is out", o._sings.has(l.id), o._sings)
	for i in 60 * int(Oven.SINGS + 1.0):
		o._sounds(1.0 / 60.0)
	check("and then it is quiet again", o._sings.is_empty(), o._sings)
	k.vanish(l)


## a name without a recording is simply not heard, so nobody would notice
func _sounds() -> void:
	var name_ := RegEx.create_from_string("Sfx\\.(?:play|hold)\\((.*)")
	var word := RegEx.create_from_string("\"([a-z_]+)\"")
	var missing := []
	var heard := 0
	for dir in ["res://oven/", "res://tannour/", "res://roast/", "res://animals/", "res://pizza/", "res://input/jobs/"]:
		for file in ResourceLoader.list_directory(dir):
			if not file.ends_with(".gd") or dir.ends_with("jobs/") and not file.get_slice("_", 0) in ["oven", "tannour", "roast", "pizza", "animals", "carve", "ember"]:
				continue
			for m in name_.search_all(FileAccess.get_file_as_string(dir + file)):
				for one in word.search_all(m.get_string(1).get_slice(", ", 1 if m.get_string().contains("hold(") else 0)):
					heard += 1
					if not Sfx._kept.has(one.get_string(1)):
						missing.append(one.get_string(1))
	check("every sound of the oven, the tannour, the roast, the animals and the pizza has a recording", heard > 25 and missing.is_empty(), [heard, missing])
