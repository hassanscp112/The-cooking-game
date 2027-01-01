class_name OnStation
## For the tests: any food on any cooking station, and time that goes by there without waiting for it. See tests/behaves.gd and tests/cook_play.gd

const ALL := ["pan", "pot", "dry", "skewer", "embers", "oven", "plate", "grill"]

var k: Kitchen
var tree: SceneTree
var all: Morsels
var soups: Liquids
var fry: Frying
var manqal: Manqal


func _init(of: Kitchen) -> void:
	k = of
	tree = of.get_tree()
	all = Morsels.at(k)
	soups = k.get_node("Liquids")
	fry = k.get_node("Frying")
	manqal = k.get_node("Manqal")


func wait(s: float) -> void:
	var t := 0.0
	while t < s:
		await tree.process_frame
		t += k.get_process_delta_time()


func pot() -> Item:
	for it in k.items:
		if it.kind == "pot":
			return it
	return null


## One food as the knife leaves it, high up in the air: whole, half, sliced, cubes or chopped. No more than `most` pieces
func pieces(kind: String, how: String, most := 5) -> Array[Item]:
	var up := Transform3D(Basis(), Vector3(0.0, Kitchen.TOP + 0.6, -0.1))
	var f := k.make(kind, k.new_id(), up) if kind != "noodles" else Noodles.make(k, up, {grams = 140.0})
	var out: Array[Item] = [f]
	if f is Food and how != "whole" and (f as Food).lump:
		var some: Array[Food] = []
		var upright: bool = f.traits.axis == 1
		if how == "chopped":
			some = InPan.chopped(k, f, 0.010, 0.010)
		elif how == "cubes":
			some = InPan.cut(k, f, 0.030, 1)
		else:
			some = InPan.cut(k, f, 0.010 if how == "sliced" else ((f as Food).box()[0].y if upright else (f as Food).box()[0].z))
		for i in range(most, some.size()):                       # a picture later: the cut still wants to look at them
			tree.process_frame.connect(func() -> void:
				if is_instance_valid(some[i]):
					k.vanish(some[i], false), CONNECT_ONE_SHOT)
		out.clear()
		out.assign(some.slice(0, most))
	return out


## the iron of that station: the pan, the plate that is there for burgers, or the grate of the grill
func iron(station: String) -> Item:
	if station == "grill":
		return k.get_node("Grill").grate
	return (k.get_node("Burger") as Burgers).plate if station == "plate" else InPan.pan(k)


## Lays them there. `heat`: of a pan. Gives back those that station takes, the others are gone
func put(station: String, some: Array[Item], heat := 0.6, oil := 10.0) -> Array[Item]:
	match station:
		"pan", "plate", "grill":
			var pan := iron(station)
			fry.irons[pan.id].heat = heat
			if oil > 0.0 and station != "grill":
				soups.fill(pan, {oil = oil}, 20.0)
			for i in some.size():
				_drop(some[i], pan.global_position + Vector3(0.05 * cos(i * 2.4), 0.05 + 0.02 * i, 0.05 * sin(i * 2.4)))
			await wait(1.2)
		"pot", "dry":
			var v := pot()
			soups.brews[v.id] = Brew.new({water = 2500.0} if station == "pot" else {oil = 15.0}, 99.0 if station == "pot" else 20.0)
			soups.stew.steams = false
			all._iron[v.id] = 0.0
			for i in some.size():
				_drop(some[i], v.global_position + Vector3(0.05 * cos(i * 2.4), 0.20 + 0.02 * i, 0.05 * sin(i * 2.4)))
				await wait(0.25)
			await wait(1.5)
		"skewer":
			manqal.coals.settled()
			var sk: Skewer = k.thing(Manqal.iron(0))
			if manqal.slot_of(sk.id) != 4:
				manqal._lay(sk.id, 4, 0.0)
			for o: Item in some.duplicate():
				if not o is Food or not manqal.irons.thread(sk, o as Food):
					some.erase(o)
					k.vanish(o, false)
			manqal.irons.seat()
			await wait(0.3)
		"embers":
			var cinders: Cinders = k.get_node("Mortars").cinders
			for i in some.size():
				if some[i] is Food:
					cinders.lay(some[i], cinders.place_for(some[i], Fire.PATCH + Vector3(0.08 * cos(i * 2.4), 0, 0.08 * sin(i * 2.4)), i * 1.3))
		"oven":
			var oven: Oven = k.get_node("Oven")
			oven.hearth.flame = 0.3
			oven.hearth.embers = 0.9
			oven.hot = 0.75
			for o: Item in some.duplicate():
				var to: Variant = oven.roaster.place_for(o, oven.room.to_global(Vector3(0.12, 0, 0.05))) if Roaster.takes(o) else null
				if to == null:
					some.erase(o)
					k.vanish(o, false)
					continue
				o.shelve(true)
				o.global_transform = to
				o.reset_physics_interpolation()
	return some


func _drop(o: Item, at: Vector3) -> void:
	o.set_boss(k.me())
	o.global_position = at
	o.reset_physics_interpolation()
	o.fly(Vector3.ZERO, Vector3.ZERO)


## one second goes by for what lies there
func second(station: String, some: Array[Item]) -> void:
	var fries := station in ["pan", "plate", "grill"]
	for i in 8 if fries else 4:
		step(station, some, 0.125 if fries else 0.25)
	if fries:
		fry._report()
		await wait(0.05)                                         # what comes out of the food has to get into the pan, and lies down there


func step(station: String, some: Array[Item], h: float) -> void:
	match station:
		"pan", "plate", "grill":
			for id: int in fry.irons:
				var iron: Skillet = fry.irons[id]
				iron.warm(iron.fire, h)
				iron.cook(h, fry.sears, k, fry._show)
		"pot", "dry":
			var v := pot()
			if station == "pot":
				soups.brews[v.id].heat = 99.5
				soups._rolls[v.id] = 0.3
				soups.stew.step(h)
			else:
				all._iron[v.id] = 0.62
				soups._cook(h)
			all.now += h
			all._in_pots(h)
		"skewer":
			manqal.coals.step(h * 0.4)
			manqal.coals.step(h * 0.6)
			manqal._cook(h)
		"embers":
			var cinders: Cinders = k.get_node("Mortars").cinders
			for o: Variant in some:
				if is_instance_valid(o) and o is Food and k.thing(o.id):
					cinders._bake(o, cinders.fire(), h)
		"oven":
			for o in some:
				k.get_node("Oven").roaster.bake(o as Food, h)


func turn() -> void:
	manqal.turn((1 << Manqal.PLACES) - 1, 1.0)
	for o: Dictionary in manqal.slots:
		o.roll = o.goal
	manqal._hold_skewers(0.0)
	manqal.irons.seat()


## nothing lies there any more
func clean(station: String) -> void:
	match station:
		"pan", "plate", "grill":
			var i: Skillet = fry.irons[iron(station).id]
			for b in i.t.bits.duplicate():
				if k.thing(b.id):
					k.vanish(k.thing(b.id), false)
			if i.brew:
				i.brew.parts.clear()
				i.brew.melted.clear()
			i.juice = 0.0
			i.due.clear()
			i.scorch = 0.0
			i.crusts.clear()
			i.specks = 0.0
			i.smoke = 0.0
		"pot", "dry":
			var v := pot()
			for it in k.items.duplicate():
				if it.card.get("food", false) and (it.inside == v or k._lies_in(v, it)):
					k.vanish(it, false)
			all._owed.erase(v.id)
			soups.brews[v.id] = Brew.new()


## where to look at it
func eye(station: String, some: Array[Item]) -> Vector3:
	match station:
		"pan", "plate", "grill":
			return iron(station).global_position
		"pot", "dry":
			return pot().global_position + Vector3.UP * 0.05
		"oven":
			return k.get_node("Oven").room.to_global(Vector3(0.12, 0.02, 0.05))
	return some[some.size() / 2].global_position
