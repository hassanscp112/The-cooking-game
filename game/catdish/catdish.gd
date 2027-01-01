class_name CatDish
extends Node3D
## The place where the cats of the camp are fed: an old wide dish in a slice of tree trunk, on the ground beside the cart. Everything that is left
## over goes in there, by the same motions as into a pot. The cats eat it all up (bite), see "the dish" in cats/camp_cat.gd.
## It is there from the first morning like the cats, and it can be moved like a station.

const FILE := "res://catdish/dish.glb"
const DISH := 39805              # its number, the same for everybody
const WIDE := 0.246              # the inside of its rim,
const RIM := 0.130               # and how high that is over the ground
const WOOD := 0.345              # the slice round it
const FEET := 0.36               # so near one's feet get to the middle

var kitchen: Kitchen
var dish: CatBowl


func _ready() -> void:
	transform = Places.at("cat_dish")
	var wood := ShaderMaterial.new()
	wood.shader = preload("res://look/scan.gdshader")
	for i in 3:
		wood.set_shader_parameter("tile_" + "abc"[i], load("res://assets/scans/%s.png" % ["log_end", "bark", "moss"][i]))
	var s := Paint.part(FILE, "Slice")
	s.material_override = wood
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.layers = 2                                             # the fire's light on it is worked out in its picture
	add_child(s)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("no_put", true)                            # a knife or a glass goes beside it, never half on its rim
	ShapeMath.add_bodies([{wall = [[0.266, 0.0], [0.266, 0.074]], thick = 0.080, floor = 0.0, base = -0.02}], body)
	add_child(body)
	kitchen.blocks.append(Vector3(position.x, position.z, FEET))
	dish = kitchen.thing(DISH) as CatBowl if kitchen.thing(DISH) else kitchen.make("catdish", DISH, global_transform)
	for n in kitchen.get_parent().get_children():
		if n is Clearing:
			n.night.lit(wood)


## does it lie in there?
func holds(it: Item) -> bool:
	if it == dish or not it.holders.is_empty():
		return false
	if it.inside:
		return it.inside == dish
	var p := to_local(it.global_position)
	return Vector2(p.x, p.z).length() < WIDE + 0.03 and p.y > 0.0 and p.y < 0.60


## what lies in there isn't lost, however long the cats take (Item.stays)
func lies_safe(it: Item) -> bool:
	return holds(it)


## is it something to eat, and not a knife or a bowl that fell in?
static func scraps(it: Item) -> bool:
	return it is Food or it is Flatbread or it.card.get("food", false) or it.card.get("goes_in", false) and it.kind != "pot_weight"


# ------------------------------------------------------------ what the host's cats ask

const BITE := 0.015              # kilos a cat takes at once of something big
const SIP := 20.0                # millilitres
const MOST_BITES := 12           # nothing is so big that it takes longer
const BONES := ["bone", "chicken_bone"]      # nobody eats these in there: they are carried off
const FAR := 0.24                # what lies further from its mouth it pulls over first

var giver := 0                   # who put the last of it in
var fresh := 0.0                 # so long there has been something to eat, seconds
var _much := 0.0
var _alone := 0.0                # so long something has been in there and no cat came
var _look := 0.0
var _inside: Array[Item] = []
var _eaten := {}                 # number of a thing -> bites that were taken of it


func _process(dt: float) -> void:
	_look -= dt
	if _look > 0.0:
		return
	_look = 0.25
	_inside.clear()
	for it in kitchen.items:
		if scraps(it) and holds(it) and (it.inside == dish or it.linear_velocity.length() < 0.6):
			_inside.append(it)
	var now := _inside.size() * 20.0 + flows() + grain() + (40.0 if _noodles() else 0.0)
	if now > _much + 4.0:                                    # somebody has put something in
		var c := _nearest()
		giver = c.peer if c else giver
	_much = now
	fresh = fresh + 0.25 if now > 12.0 else 0.0
	_nobody_comes(now > 12.0)
	if _eaten.size() > 60:
		for id: int in _eaten.keys():
			if kitchen.thing(id) == null:
				_eaten.erase(id)


## A dish that stands where no cat of ours gets to: once the cooks are gone, somebody from the forest eats it
func _nobody_comes(full: bool) -> void:
	var cats := kitchen.get_node_or_null("Cats") as Cats
	_alone = _alone + 0.25 if full and (cats == null or cats.count("dish") == 0) else 0.0
	if _alone < 120.0 or kitchen.cooks.values().any(func(c: Cook) -> bool: return c.place.distance_to(Vector2(global_position.x, global_position.z)) < 7.0):
		return
	_alone = 119.0                                           # a bit of it every second or so
	if _inside:
		for it: Variant in _inside.slice(0, maxi(1, _inside.size() / 8)):
			if is_instance_valid(it) and holds(it):
				kitchen.vanish(it)
	elif _noodles():
		kitchen.vanish(_noodles())
	if flows() > 0.0:
		(kitchen.get_node("Liquids") as Liquids).drink(dish, 0.02, 0.0)
	if grain() > 0.0:
		Grains.at(kitchen).grab(dish, maxf(20.0, grain() * 0.1), Vector2.ZERO, 0.24)


func _nearest() -> Cook:
	var best: Cook = null
	for c: Cook in kitchen.cooks.values():
		var far := c.place.distance_to(Vector2(global_position.x, global_position.z))
		if far < 2.2 and (best == null or far < best.place.distance_to(Vector2(global_position.x, global_position.z))):
			best = c
	return best


func flows() -> float:
	var l := kitchen.get_node_or_null("Liquids") as Liquids
	return l.brews[dish.id].amount() if l and l.brews.has(dish.id) else 0.0


func grain() -> float:
	var g := Grains.at(kitchen)
	return g.ml(dish) if g else 0.0


func _noodles() -> NoodleBundle:
	var n := Noodles.at(kitchen)
	return n.in_it(dish) if n else null


## Where this cat could stand and eat: [its place, the last corner of the way there], or [] if there is none. Nobody stands where the cook does
func free_side(c: CampCat) -> Array:
	var mid := Vector2(global_position.x, global_position.z)
	var cook := -Vector2(global_basis.z.x, global_basis.z.z).normalized()
	var far: float = c.kit.breed.eats
	var best := []
	var least := INF
	for i in 24:
		var out := cook.rotated(TAU * i / 24.0)
		if out.dot(cook) > 0.62:
			continue
		var p := mid + out * far
		var from := mid + out * (far + 0.26)
		if c.all.cats.any(func(o: CampCat) -> bool: return o != c and o.kit.goal().distance_to(p) < (0.24 if o.who.body == "kitten" or c.who.body == "kitten" else 0.33)):
			continue
		if not c.ways.clear(from) or c.ways._hits(c.ways._body, p) or c.ways._hits(c.ways._body, from):
			continue
		var much := from.distance_to(c.kit.at()) + 0.25 * out.dot(cook)
		if much < least:
			least = much
			best = [p, from]
	return best


## Is it still at its place? A player may have carried the dish away
func has(c: CampCat) -> bool:
	return absf(c.kit.goal().distance_to(Vector2(global_position.x, global_position.z)) - float(c.kit.breed.eats)) < 0.07


## The host: this cat takes one bite out of the dish and everybody sees it. True: it has got something. What it likes goes first, what none of them
## likes at last; the more there is in the dish, the more goes at once, so it never stays full
func bite(c: CampCat) -> bool:
	var mouth := c.kit.mouth()
	var best: Item = null
	var least := INF
	for it: Variant in _inside:
		if not is_instance_valid(it) or not holds(it) or it.is_queued_for_deletion() or it.kind in BONES:
			continue
		var much: float = it.global_position.distance_to(mouth) - (0.25 if c.tasty(it) else 0.0) + (0.5 if c._awful(it) else 0.0)
		if much < least:
			least = much
			best = it
	var wet := flows()
	var grains := grain()
	var bundle := _noodles()
	if wet > 3.0 and (best == null or wet > 150.0 and randf() < 0.5 or randf() < 0.2):
		(kitchen.get_node("Liquids") as Liquids).drink(dish, maxf(SIP if wet > 60.0 else 80.0, wet * 0.02) / Hollow.of(dish).room, 0.0)
		c._tell(c._say_laps, [])
		return true
	if bundle and best == null or bundle and best == bundle:
		Noodles.at(kitchen).drunk(dish, 0.03)
		if Noodles.at(kitchen)._gone.get(dish.id, 0.0) > 0.9:
			Noodles.at(kitchen)._gone.erase(dish.id)
			kitchen.vanish(bundle)
		c._tell(c._say_bites, [0, 0.0])
		return true
	if grains > 2.0 and (best == null or randf() < 0.5):
		var at := dish.to_local(mouth)
		Grains.at(kitchen).grab(dish, maxf(9.0, grains * 0.03), Vector2(at.x, at.z).limit_length(0.15), 0.05)
		if grain() < 6.0:                                      # the last grains
			Grains.at(kitchen).grab(dish, 20.0, Vector2.ZERO, 0.24)
		c._tell(c._say_bites, [0, 0.0])
		return true
	if best == null:
		if bone():                                           # too big for it to carry: it licks it
			c._tell(c._say_bites, [0, 0.0])
		return bone() != null
	if best.inside == null and least > FAR + (0.5 if c._awful(best) else 0.0) and best.mass < 0.6 and randf() < 0.6:      # it lies on the other side: over here with it
		var to := mouth - best.global_position
		best.linear_velocity = Vector3(to.x, 0.3, to.z) * 2.0
	var big := clampi(ceili(best.mass / (BITE * (1.0 + _inside.size() / 25.0))), 1, MOST_BITES)
	var n: int = _eaten.get(best.id, 0) + 1
	_eaten[best.id] = n
	c._tell(c._say_bites, [best.id, minf(1.0, float(n) / big)])
	return true


## a bone that is still in there. `small`: one a kitten can carry
func bone(small := false) -> Item:
	for it: Variant in _inside:
		if is_instance_valid(it) and it.kind in BONES and holds(it) and not (small and it.kind == "bone"):
			return it
	return null


## is there nothing else left?
func bare_bones() -> bool:
	return flows() < 4.0 and grain() < 2.0 and _noodles() == null and _inside.all(func(it: Variant) -> bool: return not is_instance_valid(it) or it.kind in BONES or not holds(it))
