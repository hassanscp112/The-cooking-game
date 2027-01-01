extends "res://tests/moving.gd"
## The rules every food shares: tastes, salt, cooking times, what one piece remembers, and the summary of a dish.
##   godot --headless --fixed-fps 60 res://tests/taste.tscn
##   godot --headless res://tests/taste.tscn -- list          prints how a few soups and grilled things come out


func tests() -> Array[Callable]:
	return [_larder, _salt, _soups, _others, _times, _in_the_pot, _past_the_ladle, _crumbles, _fish, _bones, _dry_pot, _cut_in_two, _bowl, _plate, _late]


## a soup out of the kitchen's own numbers: `water` millilitres, {kind: grams} all cooked to `done`, and what is strewn in, in grams
static func soup(water: float, what: Dictionary, strewn := {}, done := 1.0, poured := {}) -> Dictionary:
	var parts := {water = water}
	var bites := []
	for k: String in what:
		var l := Larder.line(k)
		var m := Morsel.new()
		m.done = done
		m.gave = float(l.gives) * minf(done, 1.0)
		m.how = "pot"
		m.set_heat(80.0, 0.0)
		bites.append(m.bite(k, what[k], 0.03, 0.0))
		parts[k] = float(what[k]) * Liquids.JUICE / 1000.0 * minf(done, 1.0)
	var tastes := {}
	for k: String in strewn:
		Flavour.add(tastes, Flavour.of(k, strewn[k]))
	for t: String in tastes:
		parts["~" + t] = tastes[t]
	parts.merge(poured, true)
	return {parts = parts, bites = bites}


## the test must not wait for the soup's own code: this Brew takes any line
static func eat(s: Dictionary) -> Dictionary:
	var b := Loose.new()
	b.parts = s.parts
	b.heat = 70.0
	return Dish.sum({what = "soup", how = "pot", bites = s.bites, brew = b})


class Loose extends Brew:
	func broth() -> Dictionary:
		return Broths.of(parts)

	func amount() -> float:
		var all := 0.0
		for k: String in parts:
			all += 0.0 if k.begins_with("~") else float(parts[k])
		return all
	func empty() -> bool:
		return amount() < 0.5
	func colour() -> Color:
		return Color.WHITE
	func thick() -> float:
		return 0.2
	func cloud() -> float:
		return 0.5


static func told(d: Dictionary) -> String:
	var s := "%-8s salt %.2f " % [d.word, d.taste.salt]
	for t: String in Flavour.ALL:
		if t != "salt" and d.taste[t] >= 0.15:
			s += " %s %.1f" % [t, d.taste[t]]
	return s + "  muddy %.2f  fills %.1f%s" % [d.muddy, d.fills, "  BAD: " + d.bad if d.bad else ""]


func _larder() -> void:
	var lost := []
	for k: String in Foods.ALL.keys() + Brew.KINDS.keys() + Pantry.CRATES.map(func(c_: Array) -> String: return c_[0]):
		if not Larder.has(k):
			lost.append(k)
	check("every food and every liquid of the game has a line", lost.is_empty(), lost)
	var odd := []
	for k: String in Larder.ALL:
		for f: String in Larder.ALL[k]:
			if not Larder.PLAIN.has(f) and not Nature.WORDS.has(f):
				odd.append(k + "." + f)
		for w: String in ["tastes", "raw", "over"]:
			for t: String in Larder.line(k)[w]:
				if not t in Flavour.ALL or t == "fatty":
					odd.append(k + "." + t)
	check("and nothing in the lines is misspelt", odd.is_empty(), odd)


func _salt() -> void:
	var base := {carrot = 300.0, onion = 200.0, potato = 400.0}
	var words := {}
	for g: float in [0.0, 6.0, 15.0, 30.0, 45.0, 60.0, 110.0]:
		var d := eat(soup(2500.0, base, {salt = g}))
		words[g] = [d.word, d.bad]
	check("no salt is bland", words[0.0][0] == "bland", words)
	check("a good pinch for the whole pot is right", words[30.0] == ["good", ""], words)
	check("three times as much is too salty", words[60.0][0] == "salty" and words[60.0][1] == "", words)
	check("a whole bowl of it can't be eaten", words[110.0][1] == "salt")
	var boiled := eat(soup(600.0, base, {salt = 30.0}))
	check("boiled down it gets saltier by itself", boiled.word == "salty", told(boiled))
	var saved := eat(soup(2500.0, base, {salt = 60.0}, 1.0, {water = 5200.0}))
	check("and more water saves it", saved.word == "good", told(saved))


const SOUPS := {
	"carrot and onion": [2500.0, {carrot = 500.0, onion = 250.0}, {salt = 25.0}, {}, "good"],
	"potato, onion, cream": [2200.0, {potato = 700.0, onion = 200.0}, {salt = 28.0, black_pepper = 1.5}, {cream = 300.0}, "good"],
	"beetroot, beef, lemon": [2500.0, {beetroot = 500.0, beef = 500.0, onion = 200.0, lemon = 90.0}, {salt = 30.0}, {}, "good"],
	"pumpkin and chili": [2000.0, {pumpkin = 900.0, onion = 150.0, chili = 15.0}, {salt = 26.0}, {}, "good"],
	"red lentils, turmeric, lemon": [2500.0, {lentils = 500.0, onion = 250.0, garlic = 25.0, lemon = 60.0}, {salt = 30.0, turmeric = 4.0, cumin = 3.0}, {}, "good"],
	"chicken, rice, parsley": [2800.0, {chicken = 700.0, rice = 200.0, carrot = 200.0, parsley = 40.0}, {salt = 32.0}, {}, "good"],
	"fish and tomato": [2200.0, {carp = 700.0, tomato = 500.0, onion = 200.0, garlic = 20.0}, {salt = 30.0}, {}, "good"],
	"mushroom": [2200.0, {mushroom = 600.0, onion = 200.0, parsley = 30.0}, {salt = 24.0}, {cream = 200.0}, "good"],
	"spinach and garlic": [2200.0, {spinach = 500.0, potato = 400.0, garlic = 25.0}, {salt = 25.0}, {}, "good"],
	"bone broth": [3000.0, {bone = 600.0, onion = 200.0, carrot = 200.0}, {salt = 30.0}, {}, "good"],
	"six lemons": [2200.0, {lemon = 600.0, potato = 300.0}, {salt = 25.0}, {}, "sour"],
	"six lemons and honey": [2200.0, {lemon = 600.0, potato = 300.0}, {salt = 25.0}, {honey = 260.0}, "not sour"],
	"ten chilies": [2200.0, {chili = 200.0, potato = 300.0}, {salt = 25.0}, {}, "spicy"],
	"ten chilies and cream": [2200.0, {chili = 200.0, potato = 300.0}, {salt = 25.0}, {cream = 900.0, honey = 100.0}, "not spicy"],
	"a jar of honey": [2000.0, {carrot = 300.0}, {salt = 20.0}, {honey = 700.0}, "sweet"],
	"a cup of oil": [1500.0, {potato = 300.0}, {salt = 20.0}, {oil = 500.0}, "fatty"],
	"a jar of turmeric": [2200.0, {potato = 300.0}, {salt = 25.0, turmeric = 180.0}, {}, "bitter"],
	"everything at once": [1500.0, {lemon = 200.0, chili = 40.0, garlic = 80.0, carrot = 300.0, parsley = 150.0, beef = 300.0, walnut = 200.0}, {salt = 25.0, turmeric = 30.0, black_pepper = 12.0}, {honey = 140.0, cream = 300.0}, "muddy"],
	"water": [2000.0, {}, {}, {}, "bland"],
}


func _soups() -> void:
	for n: String in SOUPS:
		var s: Array = SOUPS[n]
		var d := eat(soup(s[0], s[1], s[2], 1.0, s[3]))
		var want: String = s[4]
		check(n + ": " + want, d.word == want if not want.begins_with("not ") else d.word != want.substr(4), told(d))


static func grilled(kind: String, grams: float, brown: float, tastes: Dictionary, mix := {}, done := 1.0) -> Dictionary:
	var m := Morsel.new()
	m.done = done
	m.brown = brown
	m.black = smoothstep(Browning.DARK, Browning.COAL, brown)
	m.how = "coals"
	m.tastes = tastes
	m.mix = mix
	m.set_heat(65.0, 0.0)
	return m.bite(kind, grams, 0.03, 0.0)


func _others() -> void:
	var minced := {lamb = 700.0, tail_fat = 150.0, onion = 130.0, salt = 11.0, black_pepper = 2.0, sumac = 2.0}
	var good_one := Dish.sum({bites = [grilled("lamb", 150.0, 0.6, {}, minced)]})
	check("a brown kebab is a kebab and good", good_one.what == "kebab" and good_one.word == "good" and good_one.bad == "", told(good_one))
	check("one can tell what is in it", good_one.kinds.has("lamb") and good_one.kinds.has("onion"), good_one.kinds)
	var coal := Dish.sum({bites = [grilled("lamb", 150.0, 1.2, {}, minced)]})
	check("black all over it can't be eaten", coal.bad == "burnt" and coal.burnt > 0.8, told(coal))
	var half := Dish.sum({bites = [grilled("lamb", 150.0, 0.5, {}, minced, 0.4)]})
	check("brown outside and raw inside it can't either", half.bad == "raw" and half.raw > 0.9, told(half))
	var fish := Dish.sum({bites = [grilled("carp", 400.0, 0.5, {salt = 4.0, sour = 8.0})]})
	check("grilled fish with salt and lemon is good", fish.word == "good", told(fish))
	var raw_veg := Morsel.new()
	var salad := Dish.sum({bites = [raw_veg.bite("cucumber", 100.0, 0.02, 0.0), raw_veg.bite("tomato", 100.0, 0.02, 0.0)]})
	check("cucumber and tomato need no fire", salad.what == "cold" and salad.cool and salad.right == 1.0 and salad.bad == "", told(salad))
	var tea := Dish.sum({what = "tea", how = "coals", bites = [], heat = 78.0, foam = 0.4, brew = null})
	check("nothing in it is no dish", tea.is_empty())


func _times() -> void:
	var secs := func(kind: String, thick: float, upto: float) -> float:
		var d := 0.0
		var t := 0.0
		while d < upto and t < 900.0:
			d = Larder.cook(kind, d, thick, 1.0, 0.25)
			t += 0.25
		return t
	var thin: float = secs.call("carrot", 0.005, 1.0)
	var thick: float = secs.call("carrot", 0.030, 1.0)
	check("thin slices are done sooner than thick ones", thin < thick * 0.4, [thin, thick])
	check("a carrot slice of 15 mm takes 45 seconds", absf(secs.call("carrot", 0.015, 1.0) - 45.0) < 1.0)
	check("fish falls apart long before beef does", secs.call("carp", 0.02, 1.8) < 0.3 * secs.call("beef", 0.02, 1.8), [secs.call("carp", 0.02, 1.8), secs.call("beef", 0.02, 1.8)])
	check("warm water cooks nothing", Larder.cook("carrot", 0.3, 0.01, Larder.boils(50.0), 10.0) == 0.3)
	var spinach := eat(soup(2000.0, {spinach = 600.0}, {salt = 22.0}, 2.0))
	check("spinach cooked to death is bitter", spinach.taste.bitter > 0.4, told(spinach))


func pot() -> Item:
	return thing("pot")


## `it` lies in this vessel and swims
func put_in(it: Item, v: Item) -> void:
	it.global_position = v.global_position + Vector3(0.03, 0.22, 0.02)
	it.linear_velocity = Vector3.ZERO
	it.sleeping = false
	await wait(1.2)


func _in_the_pot() -> void:
	var all := Morsels.at(k)
	var liquids: Liquids = k.get_node("Liquids")
	var carrot := thing("carrot", 0)
	check("a raw one costs nothing", all.of(carrot).fresh() and not all.all.has(carrot.id))
	liquids.brews[pot().id].heat = 97.0
	await put_in(carrot, pot())
	check("it swims", carrot.afloat and carrot.inside == pot(), [carrot.inside, carrot.global_position])
	var before := all.of(carrot).done
	await wait(10.0)
	var m := all.of(carrot)
	var want := 10.0 / Larder.time("carrot", all.thickness(carrot))
	check("it cooks as fast as its line says", absf(m.done - before - want) < want * 0.25, [m.done - before, want])
	check("it knows that it came out of a pot, and it is hot", m.how == "pot" and m.heat(all.now) > 60.0, [m.how, m.heat(all.now)])
	check("some of its taste is in the soup now", m.gave > 0.0 and absf(m.gave - 0.6 * m.done) < 0.02, [m.gave, m.done])


## salt that falls on the ladle's handle runs off it into the soup
func _past_the_ladle() -> void:
	var strew := k.parts.filter(func(p: Node) -> bool: return p is Strew)[0] as Strew
	var big := thing("cauldron")
	var ladle := thing("ladle")                                # the one that leans in there
	var bar: Dictionary = ladle.card.solid.filter(func(q: Dictionary) -> bool: return q.has("bar"))[0]
	var on := []
	for i in 21:                                               # wherever it leans over the soup
		var p := ladle.global_transform * (bar.bar as Vector3).lerp(bar.to, i / 20.0)
		if Vector2(p.x - big.global_position.x, p.z - big.global_position.z).length() < Hollow.of(big).brim.x - 0.03:
			on.append(strew._under(p + Vector3.UP * 0.06, thing("salt_cellar")).item)
	check("the ladle leans over the soup", on.size() > 3, on.size())
	check("salt that falls on its handle gets into the soup", on.all(func(o: Item) -> bool: return o == big), on)
	var board := thing("board")
	var there: Item = strew._under(board.global_position + Vector3.UP * 0.3, thing("salt_cellar")).item
	check("on the board, or what lies on it, it stays", there == board or there is Food, there)


## a pumpkin that boils for long and is stirred is a cream soup in the end, and none of its taste is lost on the way
func _crumbles() -> void:
	var v := pot()
	var l: Liquids = k.get_node("Liquids")
	var all := Morsels.at(k)
	var steams := l.stew.steams
	l.stew.steams = false
	l.brews[v.id] = Brew.new({water = 2500.0}, 99.0)
	var fresh := func(kind: String) -> Food: return k.make(kind, k.new_id(), Transform3D(Basis(), Vector3(0.0, 1.6, 0.0)))
	var big: Food = fresh.call("pumpkin")
	var keeps: Food = fresh.call("carrot")
	var carrot := keeps.id                                   # it may be gone at the end
	for it: Item in [big, keeps]:
		put_in(it, v)
	await wait(1.5)
	check("both swim", big.afloat and keeps.afloat and big.inside == v, [big.afloat, keeps.afloat])
	for it: Item in [big, keeps]:
		all.tell(it, {done = 1.0, gave = Larder.line(it.kind).gives})
		l._given[it.id] = 1.0
	l.brews[v.id].add({pumpkin = big.mass * Liquids.JUICE, carrot = keeps.mass * Liquids.JUICE}, 99.0)
	await wait(0.3)
	var sweet: float = Dish.of(k, v).taste.sweet
	var thin: float = l.brews[v.id].thick()
	var most := 0
	var secs := 0
	var firm := 0.0                                          # how done the carrot was when it was last seen whole
	var pieces := func() -> Array: return k.items.filter(func(i: Item) -> bool: return i.kind == "pumpkin" and i.inside == v)
	while secs < 900 and pieces.call():
		secs += 1
		l.brews[v.id].heat = 99.0
		for i in 4:
			l.flows[v.id].wild = 0.6                         # somebody stirs
			l.stew.step(0.25)
			all.now += 0.25
			all._in_pots(0.25)
		most = maxi(most, pieces.call().size())
		if k.thing(carrot):
			firm = all.of(keeps).done
		if secs % 5 == 0:
			await get_tree().physics_frame
	print("     a whole pumpkin is gone after %d seconds, at most %d pieces, thick %.2f to %.2f" % [secs, most, thin, l.brews[v.id].thick()])
	check("it breaks into pieces, but not into too many", most > 4 and most <= int(Stew.MANY) * 2, most)
	check("and they melt away", pieces.call().is_empty() and secs > 60 and secs < 420, [secs, pieces.call().size()])
	check("the soup is thick from it", l.brews[v.id].thick() > thin + 0.08, [thin, l.brews[v.id].thick()])
	var after: float = Dish.of(k, v).taste.sweet
	check("as sweet as before", absf(after - sweet) < 0.12 * sweet, [sweet, after])
	check("a carrot stays a carrot, unless it has cooked far too long as well", k.thing(carrot) != null and keeps.afloat or firm > float(Larder.line("carrot").falls) * 0.95, [k.thing(carrot), firm, Larder.line("carrot").falls])
	l.stew.steams = steams


## a carp cut across, into the soup: raw it makes ill, half a minute later it is right, and far too long and stirred it falls into flakes
func _fish() -> void:
	var v := pot()
	var l: Liquids = k.get_node("Liquids")
	var all := Morsels.at(k)
	var cuts := k.get_node("Cuts")
	var steams := l.stew.steams
	l.stew.steams = false
	l.brews[v.id] = Brew.new({"water": 3000.0, "~salt": 24.0}, 99.0)
	var f: Food = k.make("carp", k.new_id(), Transform3D(Basis(), Vector3(0.0, 1.7, 0.0)))
	var long := f.lump.along(Vector3.BACK)
	var steaks: Array[Food] = []
	for i in range(1, 9):                                         # the tail end goes to the cat
		var pc: Food = cuts._split(f, Vector3.BACK, lerpf(long.x, long.y, i / 9.0), k.new_id(), true, k.me())
		if pc:
			steaks.append(pc)
	print("     steaks: ", steaks.map(func(o: Food) -> String: return "%d g" % (o.mass * 1000.0)))
	check("a carp is cut across like a sausage", steaks.size() >= 6, steaks.size())
	for o: Food in [f, steaks[0]] + steaks.slice(4):              # they would lie across the pot
		if is_instance_valid(o):
			k.vanish(o)
	steaks = steaks.slice(1, 4)
	for o in steaks:
		put_in(o, v)
		await wait(0.8)
	await wait(1.5)
	check("the steaks swim in the pot", steaks.all(func(o: Food) -> bool: return is_instance_valid(o) and o.afloat and o.inside == v), steaks.map(func(o: Food) -> Array: return [o.global_position, o.afloat, o.inside]))
	var whole: Food = k.make("carp", k.new_id(), Transform3D(Basis(Vector3.RIGHT, 1.2), v.global_position + Vector3(0.0, 0.35, 0.02)))
	await wait(1.5)
	check("a whole one is too long for the pot", not whole.afloat, whole.global_position)
	k.vanish(whole)
	await wait(0.2)
	check("raw fish makes ill", Dish.of(k, v).bad == "raw", Dish.of(k, v))
	var cook := func(secs: int, wild: float) -> void:
		for s in secs:
			l.brews[v.id].heat = 99.0
			for i in 4:
				l.flows[v.id].wild = wild
				l.stew.step(0.25)
				all.now += 0.25
				all._in_pots(0.25)
			if s % 5 == 0:
				await get_tree().physics_frame
	var secs := 0
	while secs < 200 and Dish.of(k, v).bad == "raw":
		await cook.call(2, 0.0)
		secs += 2
	var d := Dish.of(k, v)
	print("     done after %d s: %s, done %s" % [secs, d.taste, steaks.map(func(o: Food) -> float: return snappedf(all.of(o).done, 0.01))])
	check("fish is quick", secs > 8 and secs < 90, secs)
	check("the soup tastes of it", d.taste.savoury > 0.8, d.taste)
	check("nothing fell apart while nobody stirred", steaks.all(func(o: Food) -> bool: return is_instance_valid(o) and o.inside == v))
	var before: float = d.taste.savoury
	await cook.call(90, 0.6)
	var left := k.items.filter(func(i: Item) -> bool: return i.kind == "carp" and i.inside == v)
	check("stirred for long it falls into flakes", l.brews[v.id].grams_of("carp") > 30.0 or l.brews[v.id].thick() > 0.3, [left.size(), l.brews[v.id].everything()])
	check("and they still taste of fish", Dish.of(k, v).taste.savoury > before * 0.7 and Dish.of(k, v).kinds.has("carp"), [before, Dish.of(k, v).taste, Dish.of(k, v).kinds])
	for i: Item in left:
		k.vanish(i)
	l.stew.steams = steams


## a marrow bone and a chicken leg make water into broth: brown, strong and a little fat. The bone never falls apart
func _bones() -> void:
	var v := pot()
	var l: Liquids = k.get_node("Liquids")
	var all := Morsels.at(k)
	var steams := l.stew.steams
	l.stew.steams = false
	l.brews[v.id] = Brew.new({water = 2500.0}, 99.0)
	var there: Array[Food] = []
	for kind: String in ["bone", "bone", "chicken", "chicken_bone"]:
		var f: Food = k.make(kind, k.new_id(), Transform3D(Basis(), Vector3(0.0, 1.7, 0.0)))
		there.append(f)
		put_in(f, v)
		await wait(0.7)
	await wait(1.0)
	check("bones and the leg swim in the pot", there.all(func(o: Food) -> bool: return o.afloat and o.inside == v), there.map(func(o: Food) -> Array: return [o.kind, o.global_position, o.afloat]))
	check("the leg is raw", Dish.of(k, v).bad == "raw", Dish.of(k, v))
	var secs := 0
	while secs < 400 and (all.of(there[0]).done < 1.0 or all.of(there[2]).done < 1.0):
		secs += 1
		l.brews[v.id].heat = 99.0
		for i in 4:
			l.flows[v.id].wild = 0.5
			l.stew.step(0.25)
			all.now += 0.25
			all._in_pots(0.25)
		if secs % 5 == 0:
			await get_tree().physics_frame
	var d := Dish.of(k, v)
	print("     broth after %d s: %s, colour %s, %s" % [secs, d.taste, d.colour.to_html(false), l.brews[v.id].everything()])
	check("a broth takes its time, but not for ever", secs > 60 and secs <= 200, secs)
	var alone := Flavour.feel(Flavour.of_liquid(l.brews[v.id].parts), l.brews[v.id].amount())
	check("the liquid alone is strong and a little fat", alone.savoury > 1.0 and alone.fatty > 0.15, alone)
	check("nobody gets ill from it", d.bad == "", d.bad)
	check("the bones are whole", there.all(func(o: Food) -> bool: return is_instance_valid(o) and o.inside == v))
	for i: Item in there:
		k.vanish(i)
	l.stew.steams = steams


## no soup in it: the pot is a pan. With water it stops browning
func _dry_pot() -> void:
	var all := Morsels.at(k)
	var liquids: Liquids = k.get_node("Liquids")
	var b: Brew = liquids.brews[pot().id]
	var had := b.amount()
	for o in k.items:
		if o.inside == pot():
			k.vanish(o)
	liquids.soak(pot(), had)
	var onion := thing("onion", 1)
	await put_in(onion, pot())
	check("without soup it lies on the bottom", not onion.afloat and k._lies_in(pot(), onion), [onion.afloat, onion.global_position])
	all._iron[pot().id] = Morsels.HOTTEST
	all._stirred[pot().id] = all.now + 99.0
	await wait(18.0)
	var m := all.of(onion)
	check("golden after a quarter of a minute, if somebody stirs", m.brown > 0.30 and m.brown < 0.60 and m.how == "pan", [m.brown, m.how])
	check("and nothing is burnt", m.black == 0.0)
	var d := Dish.of(k, onion)
	check("it tastes a little of the roast", d.taste.savoury > 0.0 and d.how == "pan", d.how)
	var brown := m.brown
	liquids.fill(pot(), {water = 1500.0}, 60.0)
	await wait(4.0)
	check("then water: it swims", onion.afloat, onion.global_position)
	check("and doesn't get browner", absf(all.of(onion).brown - brown) < 0.08, [brown, all.of(onion).brown])
	check("the iron is no hotter than the soup", all._iron[pot().id] <= 0.30, all._iron[pot().id])
	k.vanish(onion)


func _cut_in_two() -> void:
	var all := Morsels.at(k)
	var onion := thing("onion", 0) as Food
	all.tell(onion, {done = 0.7, how = "coals", brown = 0.4})
	all.season(onion, {salt = 3.0})
	var had := onion.mass
	var id := k.new_id()
	var piece: Food = k.get_node("Cuts")._split(onion, Vector3.UP, 0.03, id, true, 1)
	var a := all.of(onion)
	var b := all.of(piece)
	check("both halves are as well done as the whole", a.done == 0.7 and b.done == 0.7 and b.brown == 0.4 and b.how == "coals", [a.done, b.done])
	check("each has its share of the salt", absf(a.tastes.salt + b.tastes.salt - 3.0) < 0.001 and absf(b.tastes.salt / 3.0 - piece.mass / had) < 0.03, [a.tastes.salt, b.tastes.salt, piece.mass, had])


func _bowl() -> void:
	var liquids: Liquids = k.get_node("Liquids")
	var bowl := thing("bowl", 1)
	check("an empty bowl is no dish", Dish.of(k, bowl).is_empty())
	liquids.brews[bowl.id] = Brew.new({"broth": 260.0, "carrot": 12.0, "#carrot": 3}, 72.0)
	var d := Dish.of(k, bowl)
	check("a bowl of soup", d.what == "soup" and d.how == "pot" and absf(d.grams - 290.0) < 1.0 and absf(d.heat - 72.0) < 8.0, d)
	check("the carrots are in it", d.kinds.get("carrot", 0.0) > 0.05, d.kinds)
	for w: String in ["what", "how", "grams", "heat", "cool", "thick", "cloud", "colour", "raw", "right", "over", "burnt", "taste", "muddy", "kinds", "biggest", "bad", "parts"]:
		if not d.has(w):
			check("the summary has " + w, false)
	check("its shares are one", absf(d.raw + d.right + d.over + d.burnt - 1.0) < 0.001)
	var meat := thing("meat")
	check("raw meat by itself", Dish.of(k, meat).bad == "raw", told(Dish.of(k, meat)))


func _plate() -> void:
	var a := Dish.sum({bites = [grilled("lamb", 300.0, 0.6, {salt = 3.0})]})
	var b := Dish.sum({what = "rice", how = "pot", bites = [grilled("rice", 100.0, 0.0, {salt = 0.8})]})
	var p := Dish.plate([b, a])
	check("a plate is called after most of what is on it, and lists the rest", p.what == "kebab" and p.parts.size() == 2 and p.grams == 400.0, [p.what, p.grams])
	check("its salt is the average", absf(p.taste.salt - (a.taste.salt * 0.75 + b.taste.salt * 0.25)) < 0.001)


func _late() -> void:
	var all := Morsels.at(k)
	var onion := thing("onion", 1)
	all.tell(onion, {done = 1.3, how = "pan", brown = 0.5, mix = {onion = 1.0}})
	all.season(onion, {salt = 2.0})
	var s: Dictionary = bytes_to_var(var_to_bytes(all.pack()))
	all.tidy()
	check("everything clean is raw again", all.of(onion).fresh() and all.all.is_empty())
	all.unpack(s)
	var m := all.of(onion)
	check("who comes later knows the same", m.done == 1.3 and m.how == "pan" and m.brown == 0.5 and m.tastes.salt == 2.0 and m.mix.onion == 1.0, all.pack())
	all._please_season(onion.id, {salt = 5.0})
	check("nobody unknown can salt it", m.tastes.salt == 2.0)
