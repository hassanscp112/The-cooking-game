extends "res://tests/run.gd"
## Checks the rules of the soup without a screen:
##   godot --headless --fixed-fps 60 res://tests/soup.tscn

var l: Liquids


func _ready() -> void:
	OnTable.before()
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	OnTable.ladle(k, 0.08)
	OnTable.loose(k)
	OnTable.soup(k)
	l = k.get_node("Liquids")
	l.stew.steams = false                                    # these tests count every drop
	await wait(0.2)
	l.brews[thing("ladle").id].parts.clear()                # it comes full out of the big pot
	l.brews[thing("ladle").id].bits.clear()
	l.brews[thing("ladle").id]._sum = -1.0
	var all := [_hollows, _colours, _melting, _soaking, _brimful, _snatched, _slopping, _whirling, _foods, _boiling_away, _sticking, _more_or_less_fire, _grains_swim, _leblebi, _lumps, _dry_pot, _egg_in_soup, _cream_splits, _dissolves, _falls_apart, _honey_and_oil, _ladle_to_bowl, _jug_to_pot, _too_full, _swimming, _pieces, _weight, _own_pieces, _by_hand, _fresh, _eating, _the_bucket, _dipping, _dipping_out, _throwing_out, _jugs_fill_up, _water_in_soup, _back_again, _things_go]
	var only := OS.get_cmdline_user_args()
	for t: Callable in all:
		if only and String(t.get_method()) not in only:
			continue
		await t.call()
		if held():
			k.release(k.flat.hand())
		if t == _things_go:                                  # there is no pot any more
			break
		k.tidy()
		OnTable.soup(k)
		await wait(0.6)
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


func ml(it: Item) -> float:
	return l.brews[it.id].amount()


## everything there is, in the vessels and on its way
func all_of_it() -> float:
	var s := 0.0
	for b: Brew in l.brews.values():
		s += b.amount()
	for f: Array in l._falling:
		s += Brew.amount_of(f[2])
	return s


func all_pieces() -> int:
	return 16 + 18 + 15 + 13


func _hollows() -> void:
	for v in l._vessels:
		var h := Hollow.of(v)
		check("%s: a sensible size" % v.kind, h.room > (100.0 if v.kind == "glass" else 150.0) and h.room < {cauldron = 30000.0, bigpot = 45000.0}.get(v.kind, 14000.0), h.room)
		check("%s: upright it keeps all" % v.kind, h.keeps(0.0) > h.room * 0.99, h.keeps(0.0))
		var last := h.room + 1.0
		for i in 13:
			var now := h.keeps(deg_to_rad(i * 10.0))
			check("%s: tipped further it keeps less (%d)" % [v.kind, i * 10], now <= last + h.room * 0.01, [last, now])
			last = now
		check("%s: upside down it is empty" % v.kind, last < h.room * 0.03, last)
		check("%s: half full is lower than full" % v.kind, h.level(h.room * 0.5, 0.0) < h.level(h.room, 0.0) - minf(0.01, h.brim.y * 0.2))


func _colours() -> void:
	var b := Brew.new({broth = 1000.0}, 90.0)
	var gold := b.colour()
	b.add({beet = 300.0}, 10.0)
	check("beetroot makes it red", b.colour().g < gold.g * 0.6 and b.colour().r > 0.3, b.colour())
	check("and cooler", b.heat < 75.0 and b.heat > 65.0, b.heat)
	var red := b.colour()
	b.add({cream = 600.0}, 10.0)
	check("cream makes it lighter", b.colour().get_luminance() > red.get_luminance() * 1.3, b.colour())
	var out := b.take(500.0)
	check("nothing gets lost", absf(b.amount() + Brew.amount_of(out) - 1900.0) < 0.01)
	var red_ := Brew.new({broth = 330.0, tomato = 40.0}, 80.0)
	check("tomato soup is orange red, not blood", red_.colour().g > red_.colour().r * 0.40 and red_.colour().g < red_.colour().r * 0.62, red_.colour())
	check("one sees bits of food in it", red_.pulp() > 0.5, red_.pulp())
	check("but milk and oil are smooth", Brew.new({cream = 200.0}, 20.0).pulp() == 0.0 and Brew.new({oil = 200.0}, 20.0).pulp() == 0.0)


func _melting() -> void:
	var b := Brew.new({"water": 1000.0, "~salt": 10.0}, 90.0)
	check("salt takes no room", absf(b.amount() - 1000.0) < 0.01 and absf(b.strong("~salt") - 10.0) < 0.01, b.everything())
	var out := b.take(250.0)
	check("a quarter of the soup has a quarter of the salt", absf(float(out["~salt"]) - 2.5) < 0.001 and absf(b.strong("~salt") - 10.0) < 0.01, [out, b.everything()])
	b.add({water = 750.0}, 20.0)
	check("water makes it weaker", absf(b.strong("~salt") - 5.0) < 0.01, b.strong("~salt"))
	var pot := thing("pot")
	var bowl := thing("bowl", 1)
	var was := l.taste(pot).hash()
	l.season(pot, {"~salt": 30.0, "~sweet": 5.0})
	var t := l.taste(pot)
	check("whoever eats it tastes the salt", absf(t.melted.salt - 30000.0 / ml(pot)) < 0.05 and t.melted.has("sweet") and t.hash() != was, t.melted)
	var had := ml(pot)
	l.season(pot, {"@3": 1, "#carrot": 2})
	l.fill(pot, {nonsense = 20.0}, 20.0)
	check("but only what dissolves or flows goes in that way", ml(pot) == had and l.brews[pot.id].pieces() == 62, l.brews[pot.id].everything())
	l.fill(bowl, {cream = 100.0}, 15.0)
	var t_: Surface = l.top_of(pot)
	t_.froths(Vector2(0.2, 0.1), 1.0)
	t_.froths(Vector2(0.2, 0.1), 1.0)
	check("bubbles lie where something was poured in", t_._poured.z > 0.2, t_._poured)
	check("somebody fills a bowl by hand", absf(ml(bowl) - 100.0) < 0.1 and l.brews[bowl.id].heat < 30.0, l.brews[bowl.id].everything())
	l.turn(bowl, "cream", "broth", 30.0)
	l.turn(bowl, "beet", "broth", 30.0)
	check("one liquid becomes another, never more than there is", absf(l.brews[bowl.id].parts.cream - 70.0) < 0.1 and absf(l.brews[bowl.id].parts.broth - 30.0) < 0.1 and absf(ml(bowl) - 100.0) < 0.1, l.brews[bowl.id].everything())
	l.season(bowl, {"~salt": 1.0})
	l.steam_off(bowl, "cream", 50.0)
	check("what boils away leaves its salt", absf(ml(bowl) - 50.0) < 0.1 and absf(l.brews[bowl.id].strong("~salt") - 20.0) < 0.1, l.brews[bowl.id].everything())
	l.brews[bowl.id] = Brew.new({"water": 0.4, "~salt": 4.0}, 20.0)
	l.brews[bowl.id].take(9.0)
	check("an empty one has no salt left", l.brews[bowl.id].everything().is_empty(), l.brews[bowl.id].everything())


## a stand-in for whatever stands in a pot like stones
class Stones extends Node:
	var pot: Item
	var ml := 1500.0
	func displaces(v: Item) -> Vector2:
		return Vector2(ml, 0.09) if v == pot else Vector2.ZERO


func _soaking() -> void:
	var pot := thing("pot")
	l.season(pot, {"~salt": 60.0})
	var had := ml(pot)
	var got := l.soak(pot, 700.0)
	check("rice drinks, and salt and colour come along", absf(ml(pot) - had + 700.0) < 0.1 and absf(float(got["~salt"]) - 60.0 * 700.0 / had) < 0.01 and got.broth > 600.0, got)
	check("the pieces stay", l.brews[pot.id].pieces() == 62)
	await wait(0.3)
	var high := l.top_of(pot).high
	var s := Stones.new()
	s.pot = pot
	l._solids.append(s)
	await wait(0.3)
	check("between stones the same soup stands higher", l.top_of(pot).high > high + 0.012, [high, l.top_of(pot).high])
	check("and nothing is lost by it", absf(ml(pot) - had + 700.0) < 1.0, ml(pot))
	s.ml = 6000.0
	await wait(4.0)
	check("too many of them, and it runs over", ml(pot) < had - 900.0, [had, ml(pot)])
	l._solids.erase(s)
	s.free()


## Hassan's picture of 0.6: stirred in a full pot, the water lay on the rim like a sheet of glass
func _brimful() -> void:
	var pot := thing("pot")
	l.brews[pot.id] = Brew.new({"water": Hollow.of(pot).room * 0.95}, 60.0)
	var rim := pot.global_position.y + Hollow.of(pot).brim.y
	var top := l.top_of(pot)
	var worst := -1.0
	var deepest := 1.0
	for i in 90:
		l.flows[pot.id].turn = 7.0
		await get_tree().process_frame
		worst = maxf(worst, top.high + (maxf(top.high_at(Vector2.RIGHT, top.flow), 0.0) + top.slosh.length()) * top.wide - rim)
		deepest = minf(deepest, top.high_at(Vector2.ZERO, top.flow))
	check("a full pot can be stirred and its edge stays under the rim", worst < 0.001, worst)
	check("the middle goes down instead", deepest < -0.2, deepest)


## Water hung through the bottom of a bowl that was snatched from the table: its top only leaned, and with little in it there is no room for that
func _snatched() -> void:
	var bowl := thing("bowl")
	var was := bowl.global_transform
	var h := Hollow.of(bowl)
	bowl.freeze = true
	for much: float in [30.0, 90.0, 200.0, h.room * 0.9]:
		l.brews[bowl.id] = Brew.new({"water": much}, 20.0)
		var top := l.top_of(bowl)
		var worst := -1.0
		var leaned := 0.0
		for i in 80:
			var t := i / 60.0
			bowl.global_transform = Transform3D(was.basis.rotated(Vector3.RIGHT, 0.15 * sin(t * 9.0)), was.origin + Vector3(0.25 * sin(t * 11.0), 0.3 + 0.1 * sin(t * 13.0), 0.2 * sin(t * 7.0)))
			top.place(bowl, h, much, 1.0 / 60.0)
			leaned = maxf(leaned, top.slosh.length())
			for k in 24:
				var at := bowl.to_local(top.global_transform * Vector3(cos(TAU * k / 24.0), 0.0, sin(TAU * k / 24.0)))
				worst = maxf(worst, maxf(Vector2(at.x, at.z).length() - h.at(at.y), h.bottom - at.y))
		check("a snatched bowl keeps its %d ml inside" % much, worst < 0.005 and leaned > 0.03, [worst, leaned])
	bowl.global_transform = was
	bowl.freeze = false
	await wait(0.2)


## somebody stirs: so many rounds a second, for so long
func _stirred(v: Item, rounds: float, secs: float) -> void:
	var f: Flow = l.flows[v.id]
	var t := 0.0
	while t < secs:
		var p := Vector2.from_angle(-t * TAU * rounds) * 0.45
		f.push(p, Vector2(p.y, -p.x) * TAU * rounds, get_process_delta_time())
		await get_tree().process_frame
		t += get_process_delta_time()
	f.leave()


## Hassan: "make it spill if its full and you violently spin"
func _slopping() -> void:
	var pot := thing("pot")
	var room := Hollow.of(pot).room
	l.top_of(pot)
	for full: float in [0.65, 0.96]:
		l.brews[pot.id] = Brew.new({"water": room * full, "~salt": 50.0, "#carrot": 9}, 60.0)
		l.flows[pot.id].turn = 0.0
		await wait(0.3)
		var had := ml(pot)
		await _stirred(pot, 1.0, 3.0)
		check("a calm stir spills nothing (%.0f %% full)" % (full * 100.0), ml(pot) == had, [had, ml(pot)])
		l.flows[pot.id].turn = 0.0
		await wait(1.0)
		await _stirred(pot, 2.4, 2.0)
		if full < 0.7:
			check("a pot that isn't full can be stirred like mad", ml(pot) == had, [had, ml(pot)])
			continue
		var lost := had - ml(pot)
		check("a full one slops over", lost > 300.0 and lost < 1500.0, lost)
		await _stirred(pot, 2.4, 9.0)
		check("until there is room enough", ml(pot) > room * 0.70 and ml(pot) < room * 0.80, ml(pot) / room)
		check("the salt went with it", absf(l.brews[pot.id].strong("~salt") - 50000.0 / had) < 0.1, l.brews[pot.id].strong("~salt"))
	var bowl := thing("bowl", 1)
	l.brews[pot.id] = Brew.new({"water": room * 0.96}, 60.0)
	bowl.global_position = pot.global_position + Vector3(0.27, 0.0, 0.0)
	l.brews[bowl.id] = Brew.new()
	var all := all_of_it()
	await _stirred(pot, 2.4, 3.0)
	await wait(0.5)
	check("what goes over beside a bowl may land in it, and nothing comes out of nowhere", all_of_it() < all and ml(bowl) <= all - all_of_it() + 1500.0, [all - all_of_it(), ml(bowl)])


func _whirling() -> void:
	var bowl := thing("bowl", 1)
	await stand(0.0)
	aside()
	await wait(0.1)
	bowl.global_transform = Transform3D(Basis(), Vector3(0.08, 1.003, 0.32))      # on free wood: a bowl that leans on something is not brimful
	bowl.linear_velocity = Vector3.ZERO
	await wait(0.3)
	l.brews[bowl.id] = Brew.new({"broth": 740.0}, 60.0)
	await pick(bowl, Vector3(0, 0.04, 0))
	check("a full bowl in the hand", held() == bowl and ml(bowl) > 735.0, [held(), ml(bowl)])
	var c := k.my_cook()
	c.place = Vector2(0, 6.0)
	await wait(0.6)
	var had := ml(bowl)
	for way in [PI, -PI]:                                    # a look over the shoulder and back
		for i in 20:
			c.yaw += way / 20.0
			await get_tree().process_frame
		await wait(0.7)
	check("looking behind oneself quickly spills nothing", ml(bowl) == had, [had, ml(bowl)])
	k.flat.walk = Vector2(0, 1)
	await wait(1.0)
	k.flat.walk = Vector2(0, -1)
	await wait(1.0)
	k.flat.walk = Vector2.ZERO
	await wait(0.6)
	check("walking loses a sip at most, it was nearly brimful", ml(bowl) > had - 20.0, [had, ml(bowl)])
	had = ml(bowl)
	for i in 120:
		c.yaw += 0.2
		await get_tree().process_frame
	check("whirling round does", ml(bowl) < had - 60.0 and ml(bowl) > Hollow.of(bowl).room * 0.68, [had, ml(bowl)])
	l.brews[bowl.id] = Brew.new({"broth": Hollow.of(bowl).room * 0.7}, 60.0)
	await wait(1.0)
	had = ml(bowl)
	for i in 120:
		c.yaw += 0.2
		await get_tree().process_frame
	check("but not with a bowl that isn't full", ml(bowl) == had, [had, ml(bowl)])


func _ladle_to_bowl() -> void:
	await stand(0.1)
	var pot := thing("pot")
	var ladle := thing("ladle")
	var bowl := thing("bowl", 1)
	var before := all_of_it()
	await pick(ladle, Vector3(0, 0.25, 0.237))
	await look(pot, Vector3(0, 0.14, 0))
	k.flat.grip = true
	await wait(0.4)
	check("over the soup the ladle stirs", k.flat.state == FlatHands.STIR, k.flat.job)
	for i in 60:
		await get_tree().process_frame
		k.flat.drag += Vector2.from_angle(i * 0.1) * 0.012
	check("the soup goes round", absf(l.flows[pot.id].turn) > 1.0, l.flows[pot.id].turn)
	k.flat.grip = false
	await wait(0.7)
	check("the ladle comes up full", ml(ladle) > Hollow.of(ladle).room * 0.85, ml(ladle))
	await look(bowl, Vector3(0, 0.05, 0))
	var pieces: int = l.brews[ladle.id].pieces()
	check("with pieces in it", pieces > 0 and pieces + l.brews[pot.id].pieces() == all_pieces(), [pieces, all_pieces()])
	check("and is still full over the bowl", ml(ladle) > Hollow.of(ladle).room * 0.8, ml(ladle))
	k.flat.grip = true
	await wait(0.4)
	check("there it pours", k.flat.state == FlatHands.WORK and k.flat.job == "pour", [k.flat.state, k.flat.job])
	await drag(Vector2(0, 0.5), 0.6)
	await wait(1.4)
	check("one pull empties it", ml(ladle) < Hollow.of(ladle).room * 0.06, ml(ladle))
	check("into the bowl", ml(bowl) > Hollow.of(ladle).room * 0.8, ml(bowl))
	check("the pieces too", l.brews[bowl.id].pieces() == pieces and l.brews[ladle.id].pieces() == 0, l.brews[bowl.id].bits)
	await wait(1.0)
	check("and they are seen in there", l.bits.all.filter(func(b: Bits.Bit) -> bool: return b.home == bowl.id and not b.falls).size() == pieces)
	check("and nothing is lost on the way", absf(all_of_it() - before) < 6.0, all_of_it() - before)
	k.flat.grip = false
	await wait(0.4)
	for left: float in [1500.0, 700.0]:                       # boiled down or nearly eaten up
		l.brews[pot.id].take(l.brews[pot.id].amount() - left)
		l.brews[ladle.id].take(9999.0)
		await wait(0.2)
		await look(pot, Vector3(0, 0.14, 0))
		k.flat.grip = true
		await wait(0.9)
		k.flat.grip = false
		await wait(0.7)
		check("with only %d ml in the pot the ladle still gets some" % left, ml(ladle) > left * 0.12, ml(ladle))
	k.flat.grip = false
	await wait(0.4)


func _jug_to_pot() -> void:
	await stand(-0.2)
	var pot := thing("pot")
	var jug := thing("jug")
	l.brews[jug.id] = Brew.new({beet = 3060.0}, 18.0)         # something one can see
	var had := ml(pot)
	var gold: Color = l.brews[pot.id].colour()
	var before := all_of_it()
	await pick(jug, Vector3(0, 0.1, 0))
	await look(pot, Vector3(0, 0.14, 0))
	check("a jug that is carried spills nothing", ml(jug) > 3059.0, ml(jug))
	k.flat.grip = true
	await wait(0.4)
	await drag(Vector2(0, 0.42), 0.5)
	await wait(1.5)
	check("it runs into the pot", ml(pot) > had + 100.0, ml(pot) - had)
	check("and all of it", absf(all_of_it() - before) < 1.0, all_of_it() - before)
	check("the soup turns red", l.brews[pot.id].colour().g < gold.g * 0.9, l.brews[pot.id].colour())
	await drag(Vector2(0, -0.6), 0.3)
	await wait(0.6)
	var now := ml(jug)
	await wait(0.4)
	check("upright again it stops", absf(ml(jug) - now) < 0.5 and now > 300.0, [now, ml(jug)])
	k.flat.grip = false
	await wait(0.4)


func _too_full() -> void:
	var bowl := thing("bowl", 1)
	l.brews[bowl.id] = Brew.new({broth = Hollow.of(bowl).room + 200.0}, 50.0)
	await wait(5.0)
	check("a bowl runs over down to its rim", ml(bowl) < Hollow.of(bowl).room + 3.0 and ml(bowl) > Hollow.of(bowl).room * 0.95, ml(bowl))


func _swimming() -> void:
	await stand(0.1)
	var pot := thing("pot")
	for n in 2:
		await pick(thing(["onion", "carrot"][n]))
		await look(pot, Vector3(0, 0.14, 0))
		await click()
	await wait(1.5)
	var top: float = l.tops[pot.id].high
	for n in 2:
		var o := thing(["onion", "carrot"][n])
		var mid := o.global_transform * o.skin.mesh.get_aabb().get_center()
		check("the %s swims" % o.kind, inside(o, pot) and absf(mid.y - top) < 0.04, [mid.y - top, o.global_position - pot.global_position, o.inside, o.holders, o.linear_velocity])
	var given := ml(pot)
	await pick(thing("ladle"), Vector3(0, 0.25, 0.237))
	await look(pot, Vector3(0, 0.14, 0))
	k.flat.grip = true
	await wait(0.4)
	for i in 300:
		await get_tree().process_frame
		k.flat.drag += Vector2.from_angle(i * 0.16) * 0.02
	check("stirred hard, both stay in", inside(thing("onion"), pot) and inside(thing("carrot"), pot))
	check("they give their colour away", l.brews[pot.id].parts.has("onion") and l.brews[pot.id].parts.has("carrot") and ml(pot) > given, l.brews[pot.id].parts)
	k.flat.grip = false
	await wait(0.5)


## food that was cut first: pieces with numbers of their own
func _pieces() -> void:
	var pot := thing("pot")
	var heap: Array[Food] = []
	for kind: String in ["mushroom", "meat"]:
		var f: Food = thing(kind)
		var axis := Vector3.UP if Foods.ALL[kind].axis == 1 else Vector3.BACK
		var s: Vector2 = f.lump.along(axis)
		var piece: Food = k.get_node("Cuts")._split(f, axis, (s.x + s.y) * 0.5, k.new_id(), true, 1)
		check("the %s falls in two" % kind, piece != null and piece.id >= 1000)
		heap.append_array([f, piece])
	for i in heap.size():
		heap[i].global_position = pot.global_position + Vector3(0.04 * cos(i * 2.4), 0.30, 0.04 * sin(i * 2.4))
		heap[i].linear_velocity = Vector3.ZERO
		await wait(0.4)
	await wait(1.0)
	var top: float = l.tops[pot.id].high
	for f in heap:
		var mid := f.global_transform * f.skin.mesh.get_aabb().get_center()
		var over_floor := mid.y - pot.global_position.y - Hollow.of(pot).bottom
		check("a piece of %s %s" % [f.kind, "swims" if f.kind == "mushroom" else "lies on the bottom"], inside(f, pot) and (absf(mid.y - top) < 0.04 if f.kind == "mushroom" else over_floor > 0.0 and over_floor < 0.05), [f.id, mid.y - top, over_floor, f.afloat])
	await wait(6.0)
	for kind: String in ["mushroom", "meat"]:
		check("%s gives its own colour away" % kind, l.brews[pot.id].parts.has(kind), l.brews[pot.id].parts)
	# cooked food stays cooked: when it's cut again, and for somebody who comes late
	var done := heap[2]
	var all := Morsels.at(k)
	var share: float = all.of(done).done
	check("the meat gets done, and looks it", share > 0.015 and absf(done._paint.get_shader_parameter("cooked") - share) < 0.02, share)
	var side: Vector2 = done.lump.along(Vector3.RIGHT)
	var bit: Food = k.get_node("Cuts")._split(done, Vector3.RIGHT, (side.x + side.y) * 0.5, k.new_id(), true, 1)
	check("a slice of it is as well done", bit != null and absf(all.of(bit).done - share) < 0.01, [share, all.of(bit).done])
	done._paint.set_shader_parameter("cooked", 0.0)
	l.unpack(l.pack())
	all.unpack(all.pack())
	check("who comes late sees that too", done._paint.get_shader_parameter("cooked") > 0.015)


## Hassan: "They shouldn't spin. I want to feel that they're actually in the soup, that they are heavy"
func _weight() -> void:
	var pot := thing("pot")
	l.brews[pot.id] = Brew.new({"water": 5500.0}, 20.0)       # in less than that the meat is a heap that looks out, and a carrot may lie on it
	throw_in("meat", 4)
	await wait(1.0)
	throw_in("carrot", 5)
	await wait(1.0)
	throw_in("onion", 4)
	await wait(5.0)
	var all: Array = l.bits._in.get(pot.id, []).filter(func(b: Bits.Bit) -> bool: return b.thing != null)
	check("all of them are in there", all.size() == 13, all.size())
	var flat := Hollow.of(pot).bottom
	for b: Bits.Bit in all:
		var o: Item = b.thing
		var up := o.global_position.y - pot.global_position.y
		check("%s %d can be seen" % [o.kind, o.id], o.visible)
		if o.kind == "meat":
			check("meat %d sank" % o.id, b.under and b.y < flat + 0.07, [b.y, b.flat, up])
		else:
			check("%s %d swims, most of it in the soup" % [o.kind, o.id], not b.under and absf(b.y - (l.tops[pot.id].high - pot.global_position.y)) < 0.055, [b.y, l.tops[pot.id].high - pot.global_position.y, b.flat, b.tip, b.p, b.lies, b.close.map(func(c: Bits.Bit) -> Array: return [c.thing.kind if c.thing else "", c.y, c.flat, c.p])])
	var was := {}
	for b: Bits.Bit in all:
		was[b] = (b.thing as Item).global_transform
	await wait(6.0)
	var turned := 0.0
	var moved := 0.0
	for b: Bits.Bit in all:
		var t: Transform3D = (b.thing as Item).global_transform
		turned = maxf(turned, t.basis.orthonormalized().get_rotation_quaternion().angle_to((was[b] as Transform3D).basis.orthonormalized().get_rotation_quaternion()))
		moved = maxf(moved, t.origin.distance_to((was[b] as Transform3D).origin))
	check("in still soup nothing turns", turned < 0.06, turned)
	check("and nothing goes anywhere", moved < 0.006, moved)
	await _stirred(pot, 0.8, 3.0)
	var at := {}
	for b: Bits.Bit in all:
		at[b] = b.p
	await wait(0.5)
	var far := {"meat": 0.0, "carrot": 0.0}
	for b: Bits.Bit in all:
		if far.has(b.thing.kind):
			far[b.thing.kind] = maxf(far[b.thing.kind], b.p.distance_to(at[b]))
	check("stirred, the light ones go along and the heavy ones less", far.carrot > 0.03 and far.meat < far.carrot, far)
	await wait(9.0)
	for b: Bits.Bit in all:
		if b.thing.kind == "meat":
			check("meat %d lies down again, or on another one" % b.thing.id, b.y < flat + 0.09, b.y)
	# the pot is turned: what is in it turns with it
	for b: Bits.Bit in all:
		was[b] = pot.global_transform.affine_inverse() * (b.thing as Item).global_transform
	pot.freeze = true
	for i in 30:
		pot.global_basis = pot.global_basis.rotated(Vector3.UP, 0.03)
		await get_tree().process_frame
	await wait(1.0)
	var off := 0.0
	for b: Bits.Bit in all:
		off = maxf(off, (pot.global_transform.affine_inverse() * (b.thing as Item).global_transform).origin.distance_to((was[b] as Transform3D).origin))
	check("a pot that is turned takes its pieces along", off < 0.06, off)
	pot.freeze = false
	# a hard boil jostles them, but none of them trembles or goes round
	l.brews[pot.id].heat = 100.0
	l.bits.wake(pot.id)
	var path := {}
	var round_ := {}
	for b: Bits.Bit in all:
		path[b] = 0.0
		round_[b] = b.yaw
	for i in 300:
		for b: Bits.Bit in all:
			was[b] = b.place
		l.bits.swim(pot, l.brews[pot.id], 1.0 / 60.0, 1.0)
		await get_tree().process_frame
		for b: Bits.Bit in all:
			path[b] += b.place.distance_to(was[b])
	var most := 0.0
	var spun := 0.0
	for b: Bits.Bit in all:
		most = maxf(most, path[b] / 5.0)
		spun = maxf(spun, absf(b.yaw - round_[b]))
	check("boiling makes none of them tremble", most < 0.05, most)
	check("and none turns", spun < 0.2, spun)


## what a cook cut comes up with the ladle, goes into the bowl and can be eaten. No physics while it swims
## cuts one into so many pieces and lets them fall into the pot on the cart
	# who points at the outside of the pot means the pot, not the meat behind its wall
	var more: Array[Item] = []
	for i in 2:
		var big := k.make("meat", k.new_id(), Transform3D(Basis(), pot.global_position + Vector3(0.05 - 0.1 * i, 0.3, -0.04)))
		big.settle()
		more.append(big)
		await wait(0.5)
	await wait(1.5)
	await stand(0.0)
	var in_it := []
	for side in [-0.06, 0.0, 0.06]:
		for high in [0.05, 0.08, 0.10, 0.12]:
			await look_at_place(func() -> Vector3: return pot.global_position + Vector3(side, high, -0.145))
			if k.flat.over and k.flat.over.inside == pot:
				in_it.append([side, high, k.flat.over])
	check("pointing at the outside of the pot means the pot", in_it.is_empty(), in_it)
	for big in more:                                         # nobody tidies them up, they are no cut pieces
		k.vanish(big)


func throw_in(kind: String, n: int) -> void:
	var pot := thing("pot")
	var heap: Array[Food] = [thing(kind)]
	for i in n - 1:
		var f: Food = heap[0]
		var s: Vector2 = f.lump.along(Vector3.BACK)
		heap.append(k.get_node("Cuts")._split(f, Vector3.BACK, s.x + (s.y - s.x) / (float(n) - i), k.new_id(), true, 1))
	for i in heap.size():
		heap[i].freeze = false                                # one from the crate lies there like stone
		heap[i].global_position = pot.global_position + Vector3(0.05 * cos(i * 2.4), 0.24 + 0.03 * i, 0.05 * sin(i * 2.4))
		heap[i].reset_physics_interpolation()
		heap[i].linear_velocity = Vector3.ZERO


func _own_pieces() -> void:
	var pot := thing("pot")
	l.brews[pot.id].bits.clear()                             # only the cook's own
	var heap: Array[Food] = [thing("carrot")]
	for i in 7:
		var f: Food = heap[0]
		var s: Vector2 = f.lump.along(Vector3.BACK)
		heap.append(k.get_node("Cuts")._split(f, Vector3.BACK, s.x + (s.y - s.x) / (8.0 - i), k.new_id(), true, 1))
	heap = heap.filter(func(f: Food) -> bool: return f != null)
	check("a carrot in slices", heap.size() == 8, heap.size())
	for i in heap.size():
		heap[i].global_position = pot.global_position + Vector3(0.05 * cos(i * 2.4), 0.24 + 0.03 * i, 0.05 * sin(i * 2.4))
		heap[i].reset_physics_interpolation()
		heap[i].linear_velocity = Vector3.ZERO
	await wait(2.0)
	check("all of them swim, and none is physics any more", heap.all(func(f: Food) -> bool: return f.afloat and f.freeze and f.collision_mask == 0 and l._swims.get(f.id) == pot.id), l._swims)
	check("the soup counts them", l.taste(pot).pieces.get("carrot", 0) == 8, l.taste(pot).pieces)
	check("nobody has to tell where they are", heap.all(func(f: Food) -> bool: return f.quiet > 1.0))
	await stand(0.1)
	var ladle := thing("ladle")
	var bowl := thing("bowl", 1)
	await pick(ladle, Vector3(0, 0.25, 0.237))
	await look(pot, Vector3(0, 0.14, 0))
	k.flat.grip = true
	await wait(0.4)
	for i in 40:
		await get_tree().process_frame
		k.flat.drag += Vector2.from_angle(i * 0.12) * 0.012
	k.flat.grip = false
	await wait(0.7)
	var up: Array[int] = l.bits.of_things(ladle.id)
	check("the ladle brings some of them up", up.size() > 0, up)
	var seen := up.all(func(i: int) -> bool: return k.thing(i).visible and k.thing(i).global_position.distance_to(ladle.global_position) < 0.09)
	check("one sees them in it", seen, up.map(func(i: int) -> Vector3: return k.thing(i).global_position - ladle.global_position))
	await look(bowl, Vector3(0, 0.05, 0))
	k.flat.grip = true
	await wait(0.4)
	await drag(Vector2(0, 0.5), 0.6)
	await wait(1.6)
	k.flat.grip = false
	await wait(0.4)
	var there: Array[int] = l.bits.of_things(bowl.id)
	there.sort()
	up.sort()
	check("and pours them into the bowl", there == up, [up, there, l._swims])
	check("where they lie in the soup", there.all(func(i: int) -> bool: return k.thing(i).global_position.distance_to(bowl.global_position) < 0.11), there.map(func(i: int) -> Vector3: return k.thing(i).global_position - bowl.global_position))
	check("whoever eats it tastes carrot", l.taste(bowl).pieces.get("carrot", 0) == up.size() and l.taste(bowl).parts.has("carrot"), l.taste(bowl))
	k.release(k.flat.hand())
	OnTable.ladle(k, 0.08)                                         # out of the way: let go of here it may fall across the bowl
	await wait(0.4)
	# carried, the pieces go along
	aside()
	await pick(bowl, Vector3(0, 0.04, 0))
	check("the bowl is no heavier for the physics", bowl.cargo.is_empty(), bowl.cargo)
	k.my_cook().place.x -= 0.4
	await wait(0.8)
	check("carried, they stay in it", there.all(func(i: int) -> bool: return k.thing(i).global_position.distance_to(bowl.global_position) < 0.11))
	# tipped out over the table they are things again
	await put(-0.55, -0.35)
	await wait(0.6)
	check("put down, they are still in it", l.bits.of_things(bowl.id).size() == up.size(), l._swims)
	var one: int = there[0]
	l._send(bowl.id, -1, {l._name(one): 1}, 20.0)
	l._lose_bits(bowl, -1, {l._name(one): 1}, bowl.global_position + Vector3(0.2, 0.12, 0.0), Vector3(0.1, 0, 0))
	await wait(1.0)
	var o := k.thing(one)
	check("poured on the table it is a thing like any other", not o.afloat and o.inside == null and not o.freeze and o.visible and o.global_position.y > 0.9 and not l._swims.has(one), [o.afloat, o.inside, o.freeze, o.global_position])
	for i in 14:
		l.drink(bowl, 0.1)
	check("eaten up, they are gone", l.bits.of_things(bowl.id).is_empty() and there.slice(1).all(func(i: int) -> bool: return not k.thing(i).visible) and l.taste(bowl).is_empty(), l._swims)
	var p := l.pack()
	l.unpack(p)
	check("a late friend hears where they swim", l.pack().swims == p.swims and heap.any(func(f: Food) -> bool: return f.afloat), p.swims)
	k.tidy()
	await wait(0.5)
	check("tidied up, the carrot is whole and on the table", l._swims.is_empty() and not thing("carrot").afloat and thing("carrot").visible and thing("carrot").cuts == 0 and thing("carrot").global_position.y > 0.95, [l._swims, thing("carrot").global_position])


## a whole onion that fell in can be fished out again by hand. A slice can't: one points through it at the pot
func _by_hand() -> void:
	OnTable.ladle(k, 0.5)                                   # not where the onion is put down
	await wait(1.2)
	var pot := thing("pot")
	await stand(0.1)
	var onion := thing("onion")
	onion.global_position = pot.global_position + Vector3(0.06, 0.26, 0.02)
	onion.reset_physics_interpolation()
	await wait(1.0)
	check("a whole onion swims", onion.afloat and not onion.by_spoon and onion.collision_layer == Item.CARRIED, [onion.afloat, onion.by_spoon])
	for i in 12:                                             # behind the rim one can't see it
		if l.bits.things[onion.id].place.z > pot.global_position.z - 0.02:
			break
		await wait(0.3)
	await look_at_place(func() -> Vector3: return l.bits.things[onion.id].place + (pot.global_position - l.bits.things[onion.id].place).slide(Vector3.UP).limit_length(0.05) + Vector3.UP * 0.03 if l.bits.things.has(onion.id) else onion.global_position)      # not quite: it drifts about
	var b: Bits.Bit = l.bits.things.get(onion.id)
	var seen := [k.flat.over, k.flat._hit.get("position"), b.place if b else null, b.under if b else null, l.tops[pot.id].high]
	await click()
	check("the hand gets it out", held() == onion and not onion.afloat and onion.inside == null and not l._swims.has(onion.id), [held(), seen])
	await put(0.0, -0.35)
	await wait(0.5)
	check("and it lies on the table", not onion.afloat and onion.global_position.y > 0.95 and not k._lies_in(pot, onion), onion.global_position)
	await look(pot, Vector3(0.0, 0.09, -0.148))
	check("whoever points at the pot means the pot", k.flat.over == pot, k.flat.over)
	# in a bowl it goes with the bowl
	var bowl := thing("bowl", 1)
	l.brews[bowl.id] = Brew.new({"broth": 400.0}, 80.0)
	onion.global_position = bowl.global_position + Vector3(0, 0.16, 0)
	onion.reset_physics_interpolation()
	await wait(1.2)
	check("an onion in a bowl", onion.afloat and onion.inside == bowl, [onion.afloat, onion.inside])
	await pick(bowl, Vector3(0, 0.05, 0))
	# from the pot to the ladle and back in one breath: the friends only hear where it is in the end
	l._went.clear()
	for way: Array in [[pot.id, 6], [6, -1], [Liquids.HAND, pot.id], [pot.id, 6]]:
		l._send(way[0], way[1], {"@999": 1}, 20.0)
	check("only the whole way is told", l._went[999] == [pot.id, 6, 20.0] and not l._out.values().any(func(b: Array) -> bool: return b[0].has("@999")), l._went)
	l._went.clear()


## the pot on the cart starts with water, and what one throws in makes a golden broth of it
func _fresh() -> void:
	k.tidy()
	await wait(0.3)
	var pot := thing("pot")
	var b: Brew = l.brews[pot.id]
	check("the pot on the cart holds only water", b.parts.keys() == ["water"] and b.bits.is_empty() and l.taste(pot).parts.is_empty(), b.everything())
	check("the big one over the cooks' fire is empty", l.brews[Tripod.POT].everything().is_empty(), l.brews[Tripod.POT].everything())
	check("the one over the travelers' fire is full of soup", l.brews[CampTripod.BIG].parts.has("broth") and l.brews[CampTripod.BIG].heat > 80.0, l.brews[CampTripod.BIG].heat)
	var was := b.amount()
	var clear := b.cloud()
	var carrot := thing("carrot")
	carrot.global_position = pot.global_position + Vector3(0, 0.25, 0)
	carrot.reset_physics_interpolation()
	await wait(1.0)
	for i in 100:
		l._cook(1.0)
	check("a carrot colours it", b.parts.get("carrot", 0.0) > 30.0 and b.parts.get("broth", 0.0) > 700.0, b.parts)
	check("golden, not green or grey", b.colour().r > b.colour().g and b.colour().g > b.colour().b * 1.5, b.colour())
	check("one still sees through it a little", b.cloud() > clear + 0.05 and b.cloud() < 0.5, b.cloud())
	check("and there is only as much more as came out of the carrot", absf(b.amount() - was - b.parts.carrot) < 0.1, b.amount() - was)


## every food the larder knows gives the soup its own colour, and nothing in the pot is unknown to the larder
func _foods() -> void:
	for kind: String in Brew.KINDS:
		check("%s has a taste" % kind, Larder.has(kind) or kind == "food")
	var seen := {}
	for kind: String in ["carrot", "onion", "potato", "beetroot", "tomato", "pumpkin", "spinach", "peas", "lentils", "mushroom", "walnut", "chicken", "rice"]:
		var b := Brew.new({water = 3000.0}, 100.0)
		b.add({kind: 100.0}, 100.0)                      # about 400 grams of it
		b.enrich(100.0 * Liquids.RICH * Broths.rich(kind))
		seen[kind] = b.colour()
	check("beetroot is red", seen.beetroot.r > seen.beetroot.g * 2.5, seen.beetroot)
	check("tomato too, but warmer", seen.tomato.r > seen.tomato.g * 1.8 and seen.tomato.b < seen.beetroot.b, seen.tomato)
	check("spinach is green", seen.spinach.g > seen.spinach.r * 1.2 and seen.spinach.g > seen.spinach.b * 2.0, seen.spinach)
	check("rice stays pale", seen.rice.b > 0.45, seen.rice)
	for a: String in seen:
		for b: String in seen:
			if a < b:
				var d := Vector3(seen[a].r - seen[b].r, seen[a].g - seen[b].g, seen[a].b - seen[b].b).length()
				check("%s and %s look different" % [a, b], d > 0.05, d)


func _boiling_away() -> void:
	var pot := thing("pot")
	l.stew.steams = true
	l.brews[pot.id] = Brew.new({"water": 2000.0, "broth": 1000.0, "carrot": 40.0, "~salt": 24.0}, 100.0)
	var b: Brew = l.brews[pot.id]
	var thin := b.thick()
	var gold := b.colour()
	var salt := b.strong("~salt")
	await wait(0.3)
	for i in 60:
		l._cook(1.0)
	var lost := 3040.0 - b.amount()
	check("a minute on full fire takes a good cup of water", lost > 120.0 and lost < 400.0, lost)
	check("nothing dissolved goes with it", absf(float(b.melted["~salt"]) - 24.0) < 0.01 and b.strong("~salt") > salt * 1.05, b.melted)
	check("nor any carrot", absf(float(b.parts.carrot) - 40.0) < 0.01)
	for i in 2400:
		l._cook(1.0)
	check("in the end only the good of it is left", b.amount() > 200.0 and b.amount() < 500.0 and b.thick() > thin * 3.0, b.parts)
	check("and it is darker", b.colour().get_luminance() < gold.get_luminance() * 0.8, [gold, b.colour()])
	l.fill(pot, {water = 2000.0}, 20.0)
	await wait(0.2)
	check("water makes it mild again", b.strong("~salt") < 12.0, b.strong("~salt"))
	b.heat = 100.0
	l.brews[pot.id].add({spinach = 60.0}, 100.0)
	for i in 20:
		l._cook(1.0)
	check("spinach is still green after twenty seconds", b.parts.spinach > 40.0, b.parts)
	for i in 160:
		l._cook(1.0)
	check("but not after three minutes", b.parts.get("spinach", 0.0) < 10.0 and b.parts.old_green > 45.0, b.parts)
	l.stew.steams = false


## the big pot up and down on its chain, the small one half off its coals
func _more_or_less_fire() -> void:
	var big: Hung = thing("cauldron")
	var pot := thing("pot")
	check("it hangs in the middle, where it simmers", big.lift == 0.0 and l.fire_under(big) > Liquids.SIMMERS and l.fire_under(big) < 0.6, l.fire_under(big))
	for way: Array in [["up", -0.6, Hung.HIGH], ["down", 1.1, Hung.LOW], ["up a little", -0.13, Hung.LOW + Hung.LINK]]:
		var at := OnTable.by("fire", Vector2(0.0, 3.24))
		await stand(at.x, at.y)
		k.my_cook().yaw = 0.0
		await look(big, Vector3(0, 0.62, 0))
		check("by its handle one lifts it", k.flat.job == "lift", k.flat.job)
		k.flat.grip = true
		await wait(0.8)
		await drag(Vector2(0, way[1]), 1.0)
		await wait(0.8)
		k.flat.grip = false
		await wait(1.0)
		check("%s it goes, into the next link" % way[0], absf(big.lift - float(way[2])) < 0.002, [big.lift, way[2]])
		check("the pot is where the chain ends", absf(big.global_position.y - (Tripod.PIVOT - Hung.LONG + big.lift + Clearing.FIRE.y)) < 0.01, big.global_position)
	var got := {}
	for at: float in [Hung.HIGH, 0.0, Hung.LOW]:
		big.lift = at
		big._lift_to = at
		l.brews[big.id].heat = 99.0
		for i in 240:
			l._warm(big, l.brews[big.id], 1.0)
		got[at] = [l.brews[big.id].heat, l.boils(big)]
	check("high up it only stays warm", got[Hung.HIGH][0] < 90.0 and got[Hung.HIGH][0] > 60.0 and got[Hung.HIGH][1] == 0.0, got)
	check("in the middle it simmers", got[0.0][0] > 97.0 and got[0.0][1] > 0.1 and got[0.0][1] < 0.5, got)
	check("down in the flames it boils hard", got[Hung.LOW][1] > 0.9, got)
	var data := big.pack()
	big.calm()
	big.unpack(data)
	check("who comes later finds it as it hangs", absf(big.lift - Hung.LOW) < 0.001, big.lift)
	var spoon := thing("ladle")
	spoon.global_transform = big.global_transform * big.leaning(spoon, Vector3.FORWARD)
	await wait(0.5)
	check("a ladle left in it hangs with it", spoon.inside == big and spoon in big.cargo, spoon.inside)
	big.unpack(data)
	check("who comes later looks for it where the others have it", spoon.inside == null and big.cargo.is_empty(), big.cargo)
	await wait(0.5)
	check("and still finds it in here, if it is", spoon.inside == big and big.cargo.size() == 1, big.cargo)
	OnTable.ladle(k, 0.5)
	k.tidy()
	await wait(1.0)
	check("tidied up it hangs in the middle again", absf(big.lift) < 0.002, big.lift)
	await stand(0.1)
	var home := pot.global_position
	await pick(pot, Vector3(0.15, 0.1, 0))
	await look_at_place(func() -> Vector3: return home + Vector3(-0.30, -Embers.TALL, 0.05))
	await click()
	await wait(1.5)
	var off := Vector2(pot.global_position.x - Embers.BEDS[0].x, pot.global_position.z - Embers.BEDS[0].z).length()
	check("beside the coals the pot stands half over them", held() == null and off > 0.08 and off < 0.13 and pot.global_basis.y.y > 0.995, [held(), off, pot.global_basis.y.y])
	check("and gets half the heat", l.fire_under(pot) > 0.3 and l.fire_under(pot) < 0.7, l.fire_under(pot))
	k.tidy()
	await wait(0.5)


func _sticking() -> void:
	var pot := thing("pot")
	var f: Flow = l.top_of(pot).flow
	l.brews[pot.id] = Brew.new({"water": 2500.0, "carrot": 40.0}, 100.0)
	for i in 120:
		l._cook(1.0)
	check("thin soup never sticks", l.stew.stuck.get(pot.id, 0.0) == 0.0, l.stew.stuck)
	l.brews[pot.id] = Brew.new({"water": 1200.0, "lentils": 200.0, "potato": 150.0, "mush": 150.0}, 100.0)
	var thick: float = l.brews[pot.id].thick()
	check("this is a thick one", thick > 0.8, thick)
	var stir := func(secs: int) -> void:
		for i in secs * 2:
			f.push(Vector2(0.5, 0.0), Vector2(0.0, -2.5), 0.05)
			f.wild = 0.4
			l._cook(0.5)
		f.leave()
	for i in 6:
		for j in 14:
			l._cook(1.0)
		stir.call(3)
	check("stirred now and then it stays good", l.stew.stuck.get(pot.id, 0.0) < 0.1 and not l.brews[pot.id].parts.has("burnt"), [l.stew.stuck, l.brews[pot.id].parts])
	for i in 30:
		l._cook(1.0)
	var caught: float = l.stew.stuck.get(pot.id, 0.0)
	check("left alone for half a minute it catches", caught > 0.3 and caught < Stew.BLACK, caught)
	stir.call(5)
	check("in time a good stir saves it", l.stew.stuck.get(pot.id, 0.0) < 0.05 and l.brews[pot.id].parts.get("burnt", 0.0) < 4.0, [l.stew.stuck, l.brews[pot.id].parts])
	for i in 70:
		l._cook(1.0)
	var bad: float = l.stew.stuck.get(pot.id, 0.0)
	check("after a minute the bottom is black", bad > 0.95, bad)
	var good_part: Brew = Brew.new(l.brews[pot.id].take(600.0), 90.0)
	check("the top can still be poured off", good_part.parts.get("burnt", 0.0) * 6.0 / 600.0 < 0.12, good_part.parts)
	stir.call(12)
	var share: float = Dish.of(k, pot).burnt
	check("stirring it in spoils the soup", share > 0.25 and l.stew.stuck.get(pot.id, 0.0) < 0.1, [share, l.stew.stuck])
	check("and it is darker", l.brews[pot.id].colour().get_luminance() < good_part.colour().get_luminance() * 0.8)
	l.stew.stuck[pot.id] = 0.6
	var w := l.pack()
	l.stew.stuck.clear()
	l.unpack(w)
	check("who comes later finds the same bottom", absf(float(l.stew.stuck.get(pot.id, 0.0)) - 0.6) < 0.001)
	l.stew.stuck.clear()
	k.tidy()
	await wait(0.2)
	check("and it is clean again with the kitchen", l.stew.stuck.is_empty(), l.stew.stuck)


func _grains_swim() -> void:
	var pot := thing("pot")
	var bowl := thing("bowl", 1)
	var g := Grains.at(k)
	l.brews[pot.id] = Brew.new({"water": 2400.0, "broth": 200.0}, 100.0)
	g.give(pot, Lot.handful({"lentils": 200.0, "~salt": 5.0}), Vector2.ZERO, 0.03)
	var b: Brew = l.brews[pot.id]
	l._cook(0.5)
	check("a handful of lentils swims in the soup", g.ml(pot) < 1.0 and absf(b.grams_of("lentils") - 200.0) < 1.0, [g.ml(pot), b.loose])
	check("with the salt that was in it", absf(float(b.melted.get("~salt", 0.0)) - 5.0) < 0.05, b.melted)
	check("they take up room", absf(b.amount() - 2600.0 - 200.0 / Brew.DENSE) < 2.0, b.amount())
	var was := b.amount()
	check("raw they are raw", Dish.of(k, pot).raw > 0.9, Dish.of(k, pot))
	for i in 40:
		l._cook(1.0)
	check("they have drunk", b.water_in("lentils") > 250.0, b.loose)
	check("which makes the soup no more and no less", absf(b.amount() - was) < 3.0, [was, b.amount()])
	check("and are still a bit hard", b.done_of("lentils") > 0.4 and b.done_of("lentils") < 0.9, b.done_of("lentils"))
	for i in 24:
		l._cook(1.0)
	check("after a minute they are done", b.done_of("lentils") > 0.95 and b.done_of("lentils") < 1.3, b.done_of("lentils"))
	check("and the soup is golden from them", b.parts.get("lentils", 0.0) > 50.0 and b.colour().r > b.colour().b * 2.0, [b.parts, b.colour()])
	var dish := Dish.of(k, pot)
	check("whoever eats it finds lentils in it, done", dish.right > 0.95 and dish.kinds.get("lentils", 0.0) > 0.15 and dish.fills > 0.1, dish)
	check("tasting it says so too", l.taste(pot).parts.get("lentils", 0.0) > 0.15, l.taste(pot).parts)
	l._pass(pot.id, bowl.id, b.take(400.0), b.heat)
	var c: Brew = l.brews[bowl.id]
	check("a ladle full has its share of them", absf(c.grams_of("lentils") / c.amount() - b.grams_of("lentils") / b.amount()) < 0.002 and absf(c.done_of("lentils") - b.done_of("lentils")) < 0.01, [c.loose, b.loose])
	var all: float = b.grams_of("lentils") + c.grams_of("lentils")
	check("none got lost", all > 190.0 and all <= 200.5, all)
	var thin := b.thick()
	for i in 150:
		l._cook(1.0)
	check("boiled much too long they fall to pieces and it gets thick", b.grams_of("lentils") < 60.0 and b.thick() > thin + 0.25, [b.loose, thin, b.thick()])
	var w := l.pack()
	var before := b.everything()
	b.loose.clear()
	l.unpack(w)
	check("a friend who comes later finds as many", absf(l.brews[pot.id].grams_of("lentils") - before["%lentils"]) < 0.01, l.brews[pot.id].loose)
	# much rice in little water is no soup: that is cooked as a heap
	l.brews[pot.id] = Brew.new({"water": 700.0}, 100.0)
	g.give(pot, Lot.handful({"rice": 300.0}), Vector2.ZERO, 0.05)
	l._cook(0.5)
	check("rice for a rice pot stays a heap", g.ml(pot) > 250.0 and l.brews[pot.id].loose.is_empty(), [g.ml(pot), l.brews[pot.id].loose])
	g.grab(pot, 5000.0, Vector2.ZERO, 1.0)
	l.brews[pot.id] = Brew.new({"water": 1500.0}, 100.0)
	g.give(pot, Lot.handful({"rice": 80.0}), Vector2.ZERO, 0.05)
	l._cook(0.5)
	check("a little of it swims", l.brews[pot.id].grams_of("rice") > 79.0, l.brews[pot.id].loose)
	g.give(pot, Lot.handful({"rice": 500.0}), Vector2.ZERO, 0.05)
	l._cook(0.5)
	check("and joins the heap if much more comes", l.brews[pot.id].loose.is_empty() and absf(g.lot(pot).grams() - 580.0) < 2.0, [l.brews[pot.id].loose, g.lot(pot).parts])
	g.grab(pot, 5000.0, Vector2.ZERO, 1.0)
	l.brews[pot.id] = Brew.new({"water": 1500.0}, 18.0)
	g.give(pot, Lot.handful({"rice": 80.0}), Vector2.ZERO, 0.05)
	l._cook(0.5)
	check("in cold water it is only washed", l.brews[pot.id].loose.is_empty() and g.ml(pot) > 50.0, [l.brews[pot.id].loose, g.ml(pot)])
	g.grab(pot, 5000.0, Vector2.ZERO, 1.0)


## whole chickpeas in water, a pot full of them, and long on the fire
func _leblebi() -> void:
	var pot := thing("pot")
	var g := Grains.at(k)
	l.brews[pot.id] = Brew.new({"water": 2200.0}, 18.0)
	g.give(pot, Lot.handful({"chickpeas": 700.0}), Vector2.ZERO, 0.05)
	l._cook(0.5)
	check("in cold water chickpeas lie on the bottom", l.brews[pot.id].loose.is_empty() and g.ml(pot) > 600.0, [l.brews[pot.id].loose, g.ml(pot)])
	l.brews[pot.id].heat = 100.0
	l._cook(0.5)
	var b: Brew = l.brews[pot.id]
	check("when it boils all of them swim, and they are many", b.grams_of("chickpeas") > 699.0 and g.ml(pot) < 1.0, [b.loose, g.ml(pot)])
	for i in 20:
		l._cook(1.0)
	check("they take their time", Dish.of(k, pot).raw > 0.3, Dish.of(k, pot))
	for i in 90:
		l._cook(1.0)
	var d := Dish.of(k, pot)
	check("then they are soft, and still whole", d.raw < 0.05 and b.done_of("chickpeas") > 0.95 and b.grams_of("chickpeas") > 699.0, [b.loose, d])
	check("they have drunk and are bigger", b.water_in("chickpeas") > 600.0 and Swarm.shape_of("chickpeas", 1.0).x > Swarm.shape_of("chickpeas", 0.0).x * 1.25, b.loose)
	check("and have made golden broth of the water", b.colour().get_luminance() > 0.35 and b.colour().r > b.colour().b * 1.3, [b.parts, b.colour()])
	check("one that can still be spooned", b.thick() > 0.08 and b.thick() < 0.75, b.thick())
	l.season(pot, {"~salt": 20.0})
	(k.parts.filter(func(p: Node) -> bool: return p is Strew)[0] as Strew)._lands(pot, "turmeric", 2.0, pot.global_position)
	d = Dish.of(k, pot)
	check("turmeric makes it yellow", Judge.shade(d.colour) in ["yellow", "orange"], [d.colour, Judge.shade(d.colour)])
	for id: String in ["leblebi", "leblebi_gold"]:
		var said := Judge.judge(d, {want = Wishes.ALL[id].want})
		check("who asks for it is happy: " + id, said.asked and said.good, [said, d])
	for i in 120:
		l._cook(1.0)
	check("two minutes too long and they are whole all the same", b.grams_of("chickpeas") > 690.0, b.loose)
	# and the ones out of the mortar's bowls
	l.brews[pot.id] = Brew.new({"water": 2200.0}, 100.0)
	l.season(pot, Loads.whole("chickpea", 100.0))
	b = l.brews[pot.id]
	check("cooked ones out of a bowl swim there as well", absf(b.grams_of("chickpeas") - 50.0) < 0.1 and b.done_of("chickpeas") > 0.99, b.loose)


func _lumps() -> void:
	var pot := thing("pot")
	var g := Grains.at(k)
	var f: Flow = l.top_of(pot).flow
	var out := []
	for stirred in [true, false]:
		l.brews[pot.id] = Brew.new({"water": 1500.0, "broth": 900.0}, 100.0)
		f.wild = 0.6 if stirred else 0.0
		for i in 20:                                         # it runs in slowly
			g.give(pot, Lot.handful({"flour": 4.0}), Vector2.ZERO, 0.03)
			f.wild = 0.6 if stirred else 0.0
			l._cook(0.5)
		for i in 10:
			f.wild = 0.6 if stirred else 0.0
			l._cook(0.5)
		out.append([l.brews[pot.id].grams_of("lump"), l.brews[pot.id].thick(), Dish.of(k, pot).lumps])
	check("flour stirred in makes it smooth and thick", out[0][0] < 12.0 and out[0][1] > 0.25, out)
	check("without stirring there are lumps, and it is thinner", out[1][0] > 35.0 and out[1][1] < out[0][1] - 0.05, out)
	check("whoever eats it notices", out[1][2] > out[0][2] + 0.15, out)
	f.wild = 0.0


## `secs` of cooking, stirred this wildly
func cook(pot: Item, secs: float, wild := 0.0) -> void:
	for i in int(secs * 2.0):
		l.top_of(pot).flow.wild = wild
		l._cook(0.5)


func _egg_in_soup() -> void:
	var pot := thing("pot")
	var all := Morsels.at(k)
	var fry := k.get_node("Frying")
	l.brews[pot.id] = Brew.new({"water": 1500.0, "broth": 900.0}, 98.0)
	l.top_of(pot).flow.wild = 0.0
	var shell := k.make("egg", k.new_id(), Transform3D(Basis(), pot.global_position + Vector3.UP * 0.3))
	fry.open_egg(shell, pot, pot.global_position + Vector3.UP * 0.12, false)
	await wait(0.6)
	var e: SoftEgg
	for it in k.items:
		if it is SoftEgg:
			e = it
	check("an egg opened into hot soup stays an egg and swims", e != null and e.afloat and e.inside == pot)
	check("raw as yet", e and all.of(e).done < 0.2 and Dish.of(k, pot).bad == "raw", Dish.of(k, pot))
	for i in 60:
		if e and all.of(e).done > 0.95:
			break
		await wait(0.5)
	check("left alone it gets done", e and all.of(e).done > 0.95, all.of(e).done if e else 0.0)
	cook(pot, 3.0, 0.6)
	check("a set one can be stirred", is_instance_valid(e) and k.thing(e.id) == e and l.brews[pot.id].grams_of("egg_white") == 0.0)
	check("and is good to eat", Dish.of(k, pot).bad == "" and Dish.of(k, pot).kinds.has("soft_egg"), Dish.of(k, pot))
	l.top_of(pot).flow.wild = 0.0
	check("a second one", l.egg_in(pot, pot.global_position + Vector3.UP * 0.12))
	await wait(0.4)
	cook(pot, 1.0, 0.6)
	await wait(0.3)
	var b: Brew = l.brews[pot.id]
	check("stirred while it is raw it becomes ribbons", absf(b.grams_of("egg_white") - Egg.WHITE) < 1.5 and absf(b.grams_of("egg_yolk") - Egg.YOLK) < 1.5 and k.items.filter(func(o: Item) -> bool: return o is SoftEgg).size() == 1, b.loose)
	l.brews[pot.id].heat = 30.0
	check("in lukewarm soup it runs out", not l.egg_in(pot, pot.global_position + Vector3.UP * 0.12))
	l.brews[pot.id] = Brew.new({"water": 1500.0, "egg_white": 36.0, "egg_yolk": 18.0}, 40.0)
	cook(pot, 2.0, 0.5)
	check("and mixes in", l.brews[pot.id].parts.get("egg_white", 0.0) > 35.0)
	l.brews[pot.id].heat = 90.0
	cook(pot, 6.0, 0.5)
	check("until the soup gets hot", l.brews[pot.id].grams_of("egg_white") > 34.0 and not l.brews[pot.id].parts.has("egg_yolk"), l.brews[pot.id].everything())


func _cream_splits() -> void:
	var pot := thing("pot")
	var soup := {"water": 1200.0, "broth": 900.0, "cream": 500.0}
	l.brews[pot.id] = Brew.new(soup, 90.0)
	cook(pot, 20.0)
	check("cream in a gentle soup stays cream", l.brews[pot.id].grams_of("cream") == 0.0 and l.brews[pot.id].parts.cream > 499.0)
	var had := ml(pot)
	l.season(pot, {"~sour": 60.0})
	cook(pot, 20.0)
	var b: Brew = l.brews[pot.id]
	check("lemon splits it into flakes", b.grams_of("cream") > 180.0 and b.parts.get("cream", 0.0) < 100.0, b.everything())
	check("nothing gets lost by it", absf(ml(pot) - had) < had * 0.04, [had, ml(pot)])
	l.brews[pot.id] = Brew.new({"water": 1200.0, "tomato": 60.0, "cream": 500.0}, 95.0)
	cook(pot, 20.0)
	check("tomatoes don't", l.brews[pot.id].grams_of("cream") == 0.0)
	l.brews[pot.id] = Brew.new(soup, 99.0)
	l._rolls[pot.id] = 1.0
	for i in 2:
		cook(pot, 40.0)
		l.brews[pot.id].heat = 99.0
		l._rolls[pot.id] = 1.0
		check("boiling hard for long does it, too (%d)" % i, (l.brews[pot.id].grams_of("cream") > 5.0) == (i == 1), l.brews[pot.id].everything())


## Hassan: "They don't like go in and dissolve or whatever they do in the soup"
func _dissolves() -> void:
	var pot := thing("pot")
	var all := Morsels.at(k)
	l.brews[pot.id] = Brew.new({"water": 3000.0}, 97.0)
	throw_in("tomato", 3)
	throw_in("meat", 2)
	await wait(1.5)
	var of_it := func(kind: String) -> Array: return k.items.filter(func(o: Item) -> bool: return o is Food and o.kind == kind and o.afloat)
	var tomatoes: Array = of_it.call("tomato")
	var meat: Array = of_it.call("meat")
	check("tomato and meat are in the soup", tomatoes.size() == 3 and meat.size() == 2, [tomatoes.size(), meat.size(), k.items.filter(func(o: Item) -> bool: return o.kind == "tomato" and o is Food and not o.afloat).map(func(o: Item) -> Array: return [o.id, o.mass, o.global_position - pot.global_position, o.freeze])])
	check("nothing has dissolved yet", tomatoes.all(func(o: Item) -> bool: return all.of(o).melted < 0.02))
	for o: Item in tomatoes + meat:
		all.tell(o, {done = 0.9})
	for i in 12:
		l.brews[pot.id].heat = 97.0
		cook(pot, 2.0, 0.0)
		await get_tree().process_frame
	await wait(0.3)
	var least := 9.0
	for o: Item in tomatoes:
		least = minf(least, all.of(o).melted)
	check("a tomato melts into it", least > 0.10, least)
	check("and gets smaller", tomatoes.all(func(o: Item) -> bool: return (o as Food).worn.x < 0.97), tomatoes.map(func(o: Item) -> Vector3: return (o as Food).worn))
	check("the soup gets thicker by it", float(l.brews[pot.id].parts.get("mush", 0.0)) > 0.5, l.brews[pot.id].parts)
	check("meat does not dissolve", meat.all(func(o: Item) -> bool: return all.of(o).melted == 0.0))


func _falls_apart() -> void:
	var pot := thing("pot")
	var all := Morsels.at(k)
	l.brews[pot.id] = Brew.new({"water": 1500.0, "broth": 1500.0}, 60.0)
	var onion := thing("onion") as Food
	onion.global_position = pot.global_position + Vector3(0, 0.10, 0)
	onion.reset_physics_interpolation()
	await wait(1.0)
	check("an onion swims", onion.afloat)
	var size := onion.volume()
	var mass := onion.mass
	var of_it := func() -> Array: return k.items.filter(func(o: Item) -> bool: return o is Food and o.kind == "onion" and o.afloat)
	all.tell(onion, {done = 1.0})
	cook(pot, 6.0, 0.7)
	check("one that is just right holds together", of_it.call().size() == 1)
	all.tell(onion, {done = 1.7})
	cook(pot, 6.0, 0.0)
	check("so does a soft one, if nobody stirs", of_it.call().size() == 1)
	for i in 6:
		cook(pot, 1.0, 0.7)
		await wait(0.1)
	var some: Array = of_it.call()
	var sum := 0.0
	for o: Item in some:
		sum += o.volume()
	check("stirred, it falls to pieces", some.size() > 2, some.size())
	check("that are as much as before", absf(sum - size) < size * 0.03, [size, sum])
	check("and are as soft", some.all(func(o: Item) -> bool: return all.of(o).done > 1.6 and l._given.has(o.id)))
	for i in 140:
		if of_it.call().is_empty():
			break
		cook(pot, 1.0, 0.8)
		await wait(0.05)
	check("in the end nothing but crumbs is left", of_it.call().is_empty(), of_it.call().size())
	await wait(0.5)
	var b: Brew = l.brews[pot.id]
	check("they swim in the soup and thicken it", b.grams_of("onion") + float(b.parts.get("onion", 0.0)) > mass * 300.0 and b.parts.get("mush", 0.0) > 5.0, b.everything())
	check("and count as onion", Dish.of(k, pot).kinds.get("onion", 0.0) > 0.08, Dish.of(k, pot).kinds)


func _honey_and_oil() -> void:
	check("honey folds, soup does not", Brew.new({"honey": 100.0}).folds() > 0.95 and Brew.new({"honey": 30.0, "water": 70.0}).folds() == 0.0 and Brew.new({"broth": 100.0}).folds() == 0.0)
	check("oil is clear fat", Brew.new({"oil": 20.0, "broth": 500.0}).grease() == 20.0)
	var s := Stream.new()
	add_child(s)
	var falls := []
	for how: float in [0.0, 1.0]:
		s.folds = how
		s.floor_y = func(_p: Vector3) -> float: return 0.0
		var t := 0.0
		s.pour(Vector3(0, 0.3, 0), Vector3.ZERO, 40.0, 0.006, Vector3.RIGHT, 0.02)
		while t < 3.0 and s._knots:
			s.frame(1.0 / 60.0)
			t += 1.0 / 60.0
		falls.append(t)
	s.queue_free()
	check("honey takes its time to come down", falls[0] < 0.35 and falls[1] > falls[0] * 2.2 and falls[1] < 1.2, falls)


func _dry_pot() -> void:
	var pot := thing("pot")
	var all := Morsels.at(k)
	l.brews[pot.id] = Brew.new({"oil": 20.0}, 20.0)
	await wait(14.0)
	check("an empty pot over the coals gets hot", all.iron_of(pot) > 0.55, all.iron_of(pot))
	var onion := thing("onion")
	onion.global_position = pot.global_position + Vector3(0, 0.05, 0)
	onion.reset_physics_interpolation()
	await wait(9.0)
	var m := all.of(onion)
	check("an onion in it gets brown, not black", m.brown > 0.25 and m.brown < 0.95, m.brown)
	l.fill(pot, {"water": 8.0}, 18.0)
	await wait(2.0)
	check("a sip of water is gone at once", l.brews[pot.id].parts.get("water", 0.0) < 0.5, l.brews[pot.id].parts)
	l.fill(pot, {"water": 1200.0}, 18.0)
	await wait(0.1)
	var b: Brew = l.brews[pot.id]
	check("a jug of it boils up", l.iron.wild(pot) > 0.5 and b.heat > 25.0, [l.iron.wild(pot), b.heat])
	check("and takes the brown along", b.parts.get("glaze", 0.0) > 2.0, b.parts)
	await wait(3.5)
	check("then it is a soup like any other", l.iron.wild(pot) == 0.0 and onion.afloat, [l.iron.wild(pot), onion.afloat])
	k.tidy()
	await wait(0.2)
	l.brews[pot.id] = Brew.new({}, 20.0)
	all._iron.clear()
	await wait(0.5)
	l.fill(pot, {"water": 600.0}, 18.0)
	await wait(0.1)
	check("in a cool pot nothing hisses", l.iron.wild(pot) == 0.0, l.iron._burst)


func _eating() -> void:
	var bowl := thing("bowl", 1)
	check("an empty bowl tastes of nothing", l.taste(bowl).is_empty())
	l.brews[bowl.id] = Brew.new({"broth": 400.0, "cream": 100.0, "#meat": 2, "#carrot": 3}, 80.0)
	await wait(0.1)
	var t := l.taste(bowl)
	check("a full one does", absf(t.amount - 500.0 / Hollow.of(bowl).room) < 0.02 and t.heat > 0.6 and absf(t.parts.broth - 0.8) < 0.01, t)
	check("and says which pieces", t.pieces == {"meat": 2, "carrot": 3}, t.pieces)
	l.drink(bowl, 0.1)
	await wait(0.2)
	check("a mouthful makes it less", absf(l.taste(bowl).amount - t.amount + 0.1) < 0.01, l.taste(bowl).amount)
	for i in 12:
		l.drink(bowl, 0.1)
	check("until it is empty", l.taste(bowl).is_empty(), l.taste(bowl))


## on the ground beside the stream, fetched full and poured into the big pot
func _the_bucket() -> void:
	var b := thing("bucket")
	var home := b.global_position
	check("the bucket stands on the ground by the water", absf(home.y - Clearing.high(Vector2(home.x, home.z))) < 0.02 and b.global_basis.y.y > 0.99, home)
	check("and near it", Vector2(home.x, home.z).distance_to(Places.ground("trough").at) < 1.6, home)
	await stand(home.x, home.z + 0.65)
	k.my_cook().yaw = 0.0
	await pick(b, Vector3(0, 0.1, 0))
	await wait(0.5)
	check("it is taken by its handle", held() == b)
	var up := b.global_transform
	var palm := k.flat.hand().global_position
	check("which lies in the hand over it", palm.y - up.origin.y > 0.15 and Vector2(palm.x - up.origin.x, palm.z - up.origin.z).length() < 0.06, palm - up.origin)
	await _dip_it(b)
	check("a click on the water fills it", ml(b) > Hollow.of(b).room * 0.9 and l.brews[b.id].parts.keys() == ["water"], [ml(b), Hollow.of(b).room])
	check("and it comes out upright", b.global_basis.y.y > 0.97 and b.global_position.y - b.deep() > WaterTrough.TOP, [b.global_basis.y.y, b.global_position.y])
	var had := ml(b)
	k.my_cook().place = Vector2(-1.8, -7.6)
	await wait(1.0)
	k.my_cook().place = OnTable.by("fire", Vector2(0, 3.0))
	await wait(1.0)
	check("carried round the cart it keeps its water", ml(b) > had * 0.95, [had, ml(b)])
	var big := thing("cauldron")
	var was: float = l.brews[big.id].amount()
	var warm: float = l.brews[big.id].heat
	await look(big, Vector3(0, 0.3, 0))
	k.flat.grip = true
	await wait(0.5)
	check("over the big pot it pours", k.flat.job == "pour", k.flat.job)
	await drag(Vector2(0, 0.7), 0.8)
	await wait(2.0)
	var into: float = l.brews[big.id].parts.get("water", 0.0)
	check("the water runs into the big pot", into > 1000.0, [into, was, ml(big), ml(b)])
	check("and cools it", l.brews[big.id].heat < warm - 2.0, [warm, l.brews[big.id].heat])
	k.flat.grip = false
	await wait(0.6)
	await look_at_place(func() -> Vector3: return OnTable.beside("fire", Vector3(0.9, 0.05, 2.6)))
	await click()
	await wait(0.8)
	check("it can be put on the ground anywhere", held() == null and b.global_position.y < 0.15 and b.global_basis.y.y > 0.97, [held(), b.global_transform])
	await wait(2.5)
	check("and stays there", Vector2(b.global_position.x, b.global_position.z).distance_to(OnTable.by("fire", Vector2(0.9, 2.6))) < 0.5, b.global_position)


## goes to the trough with what is in the hand, and clicks on the water
func _dip_it(_v: Item) -> void:
	var c := k.my_cook()
	c.place = Places.ground("trough").cook
	c.yaw = 0.0
	await wait(0.3)
	await look_at_place(func() -> Vector3: return Places.at("trough") * Vector3(0, WaterTrough.TOP, 0))
	await click()
	await wait(3.6)


func _dipping() -> void:
	for kind: String in ["bowl", "ladle", "jug"]:
		var v := thing(kind, 1 if kind == "bowl" else 0)
		var full: float = ml(v)
		await stand(-0.2)
		await pick(v, Vector3(0, 0.25, 0.237) if kind == "ladle" else Vector3(0, 0.1 if kind == "jug" else 0.04, 0))
		check("the %s is in the hand" % kind, held() == v, held())
		await _dip_it(v)
		var b: Brew = l.brews[v.id]
		check("the %s comes out full of water" % kind, b.parts.get("water", 0.0) > Hollow.of(v).room * 0.6, [full, b.parts, Hollow.of(v).room])
		check("and what was in it before is washed out", b.amount() - b.parts.get("water", 0.0) < 0.12 * Hollow.of(v).room, b.parts)
		check("it stays whole and upright (%s)" % kind, held() == v and v.global_basis.y.y > 0.9, v.global_basis.y.y)
		await stand(-0.2)
		k.release(k.flat.hand())
		k.tidy()
		await wait(0.6)


## water makes the soup thinner, lighter in colour and cooler. Over the fire it gets hot again
func _water_in_soup() -> void:
	var pot := thing("pot")
	var b: Brew = l.brews[pot.id]
	b.parts = {"broth": 5000.0}
	b._sum = -1.0
	b.heat = 96.0
	var thick := b.thick()
	var boil: float = l.boil_of(pot) if l.has_method("boil_of") else -1.0
	b.add({"water": 1500.0}, 12.0)
	check("water makes it thinner", b.thick() < thick * 0.95, [thick, b.thick()])
	check("and cooler", b.heat < 80.0, b.heat)
	var cold := b.heat
	await wait(8.0)
	check("over the coals it warms up again", b.heat > cold + 1.0, [cold, b.heat, boil])


## a big gulp out of a pot, with what swims in there
func _dipping_out() -> void:
	thing("ladle").global_position += Vector3(0.55, 0.0, 0.95)       # out of the way of the bowl
	thing("tasting_spoon").global_position = Vector3(-2.2, 0.05, 1.4)      # so near to the bowl that it may count as lying in it, and then the bowl pours
	var big := thing("cauldron")
	var pot := thing("pot")
	for way: Array in [["bowl", pot], ["bucket", big], ["jug", big], ["pot", big]]:
		var v := thing(way[0], 1 if way[0] == "bowl" else 0)      # the first one is full of nuts
		var from: Item = way[1]
		await stand(0.0)
		if v is Bucket:
			await stand(v.global_position.x, v.global_position.z + 0.65)
		aside()
		await pick(v, {bowl = Vector3(0, 0.04, 0), bucket = Vector3(0, 0.1, 0), jug = Vector3(0, 0.1, 0), pot = Vector3(0.15, 0.1, 0)}[way[0]])
		l.brews[v.id].take(99999.0)
		l.brews[v.id].bits.clear()
		check("the empty %s is in the hand" % way[0], held() == v, held())
		if from == big:
			var c := k.my_cook()
			c.place = Vector2(2.2, 0.5)
			await wait(0.2)
			c.place = Vector2(big.global_position.x, big.global_position.z + 0.95)          # where the tripod is open
			await wait(0.3)
		var had := ml(from)
		var all: int = l.brews[from.id].pieces()
		await look(from, Vector3(0, 0.16 if from == pot else 0.30, 0))
		check("over the %s it wants to go in (%s)" % [from.kind, way[0]], k.flat.job == "dip out", k.flat.job)
		await click()
		var least := 1.0
		for i in 34:
			await wait(0.1)
			if i % 3 == 0 and v is Bucket:
				print("     %.1f s: %.0f ml, up %.2f, lip %.3f over the soup, least %.2f" % [i * 0.1, ml(v), v.global_basis.y.y, l.lip_of(v)[0].y - l.tops[from.id].high, k.flat._job._least if k.flat.job == "dip out" else -9.0])
			if i > 25:
				least = minf(least, v.global_basis.y.y)
		check("one click fills the %s" % way[0], ml(v) > Hollow.of(v).room * 0.75, [ml(v), Hollow.of(v).room])
		check("the soup comes out of the %s" % from.kind, absf(had - ml(from) - ml(v)) < 0.06 * ml(v) + 20.0, [had, ml(from), ml(v)])
		check("its pieces too (%s)" % way[0], l.brews[v.id].pieces() > 0 and l.brews[v.id].pieces() + l.brews[from.id].pieces() == all, [all, l.brews[v.id].pieces(), l.brews[from.id].pieces()])
		check("it comes out upright (%s)" % way[0], held() == v and least > 0.97 and v.global_position.y + 0.02 > k.rim_of(from), [least, v.global_position.y, k.rim_of(from)])
		if v is Bucket:
			await _empty_it(v)
			var gulps := 1                                   # and on, until the big pot is empty
			while l.wet(from) and gulps < 8:
				gulps += 1
				l.brews[v.id].take(99999.0)
				l.brews[v.id].bits.clear()
				k.my_cook().place = Vector2(2.2, 0.5)
				await wait(0.2)
				k.my_cook().place = Vector2(from.global_position.x, from.global_position.z + 0.95)          # where the tripod is open
				await wait(0.3)
				await look(from, Vector3(0, 0.20, 0))
				await click()
				await wait(4.0)
				print("     gulp %d: %.0f ml, %.0f ml and %d pieces are left" % [gulps, ml(v), ml(from), l.brews[from.id].pieces()])
			check("the big pot is empty after a few of them", not l.wet(from) and l.brews[from.id].pieces() == 0 and gulps < 6, [gulps, ml(from), l.brews[from.id].pieces()])
		if held():
			k.release(k.flat.hand())
		k.tidy()
		OnTable.soup(k)
		await wait(0.6)


## stands beside the cart and keeps pressing at the ground
func _empty_it(v: Item) -> void:
	var c := k.my_cook()
	c.place = Vector2(2.6, 1.6)
	await wait(0.4)
	await look_at_place(func() -> Vector3: return Vector3(3.2, Clearing.high(Vector2(3.2, 1.45)), 1.45))
	check("at the ground the %s can be emptied" % v.kind, k.flat.job == "empty", k.flat.job)
	var had := ml(v)
	await click()
	await wait(1.8)
	check("a short click spills nothing (%s)" % v.kind, ml(v) > had * 0.98 - 1.0, [had, ml(v)])
	check("it only puts the %s down" % v.kind, held() == null and v.global_position.y < 0.2, v.global_position)
	await pick(v, Vector3(0.15, 0.1, 0) if v.kind == "pot" else Vector3(0, 0.1 if v is Bucket else 0.03, 0))      # a pot by its rim, or it is the meat in the middle
	await look_at_place(func() -> Vector3: return Vector3(3.2, Clearing.high(Vector2(3.2, 1.45)), 1.45))
	k.flat.grip = true
	var t := 0.0
	while t < 6.0 and (ml(v) > 2.0 or l.brews[v.id].pieces() or l.bits.of_things(v.id)):
		await wait(0.1)
		t += 0.1
	print("     the %s is empty after %.1f s" % [v.kind, t])
	check("a few seconds later the %s is empty" % v.kind, t < 4.6, [t, ml(v), l.brews[v.id].pieces()])
	k.flat.grip = false
	await wait(0.8)
	check("and hangs upright in the hand again (%s)" % v.kind, held() == v and v.global_basis.y.y > 0.95, v.global_basis.y.y)


func _throwing_out() -> void:
	var pot := thing("pot")
	await throw_in("carrot", 6)
	await wait(1.5)
	var own := l.bits.of_things(pot.id).size()
	check("own pieces swim in the pot", own == 6, own)
	await stand(0.0)
	await pick(pot, Vector3(0.15, 0.1, 0))
	check("the pot is in both hands", held() == pot, held())
	await _empty_it(pot)
	check("nothing is left in it", taste_of(pot).is_empty() and l.bits.of_things(pot.id).is_empty(), taste_of(pot))
	# and the next meal: water from the stream
	await _dip_it(pot)
	check("the pot takes fresh water from the stream", ml(pot) > 5000.0 and l.brews[pot.id].parts.water > ml(pot) - 5.0, l.brews[pot.id].parts)
	var bowl := thing("bowl", 1)
	k.release(k.flat.hand())
	k.tidy()
	OnTable.soup(k)
	await wait(0.6)
	l.brews[bowl.id].add({"broth": 300.0, "#carrot": 2}, 70.0)
	await stand(0.0)
	aside()
	await pick(bowl, Vector3(0, 0.04, 0))
	await _empty_it(bowl)


## the ladle lies over there, not across the bowl
func aside() -> void:
	var it := thing("ladle")
	it.global_position = Vector3(-0.35, it.global_position.y, 0.56)
	it.linear_velocity = Vector3.ZERO
	it.reset_physics_interpolation()


func taste_of(v: Item) -> Dictionary:
	return l.taste(v)


func _jugs_fill_up() -> void:
	var jug := thing("jug")
	var full := ml(jug)
	await stand(0.0)
	await pick(jug, Vector3(0, 0.1, 0))
	l.brews[jug.id].take(2500.0)
	await wait(3.0)
	check("in the hand a jug stays as it is", held() == jug and absf(ml(jug) - full + 2500.0) < 5.0, [full, ml(jug)])
	await look_at_place(func() -> Vector3: return Vector3(-0.3, Kitchen.TOP, 0.42))
	await click()
	await wait(9.0)
	check("on the table it fills up again", held() == null and absf(ml(jug) - full) < 5.0 and l.brews[jug.id].parts.size() == 1, [held(), full, l.brews[jug.id].parts])
	l.brews[jug.id].take(99999.0)
	l.brews[jug.id].add({water = 1000.0}, 12.0)
	await wait(4.0)
	check("one with water in it stays a jug of water", l.brews[jug.id].parts.keys() == ["water"], l.brews[jug.id].parts)


## Things may be taken away or brought at any time, whatever is in them
func _things_go() -> void:
	var pot := thing("pot")
	await throw_in("carrot", 4)
	await wait(1.0)
	var swim := l.bits.of_things(pot.id)
	k.remove_item(swim[0])
	await wait(0.3)
	check("a piece that is taken away swims no more", l.bits.of_things(pot.id).size() == swim.size() - 1, l.bits.of_things(pot.id))
	await wait(8.0)
	check("and its number is forgotten", not l._swims.has(swim[0]) and not l._given.has(swim[0]), l._swims)
	var bowl := thing("bowl", 1)
	l.brews[bowl.id].add({"broth": 300.0, "#carrot": 2}, 70.0)
	await wait(0.5)
	var old := bowl.id
	k.remove_item(old)
	var one := Item.new()                                    # and a new one in the same moment
	one.setup("bowl", k.new_id(), Transform3D(Basis(), Vector3(0.3, Kitchen.TOP + 0.01, 0.2)), k)
	k.add_item(one)
	await wait(0.5)
	check("a new bowl is empty, the old one is gone", not l.brews.has(old) and l.brews.has(one.id) and l.brews[one.id].empty(), l.brews.keys())
	old = pot.id
	k.remove_item(old)
	await wait(0.5)
	check("without its pot a piece is a loose thing again", swim.slice(1).all(func(i: int) -> bool: return not k.thing(i).afloat), swim)
	check("and nothing remembers the pot", not l.tops.has(old) and not l.flows.has(old) and not l.pack().brews.has(old))


func _back_again() -> void:
	var pot := thing("pot")
	l.brews[pot.id].add({beet = 900.0}, 20.0)
	k.tidy()
	await wait(0.2)
	check("tidied up, the pot is as it was", l.brews[pot.id].parts.keys() == ["water"] and l.brews[pot.id].pieces() == 0 and absf(ml(pot) - 6400.0) < 1.0, l.brews[pot.id].parts)
	var p := l.pack()
	l.brews[pot.id].take(3000.0)
	l.unpack(p)
	check("a friend who comes later gets the same pot", absf(ml(pot) - 6400.0) < 1.0, ml(pot))
