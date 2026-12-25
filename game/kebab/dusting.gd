class_name Dusting
extends Node
## What was strewn over food stays to be seen on it: sumac on the onion, pepper on the meat. How it tastes is kept by Morsels and by the
## meat itself, here is only the look. A child of the Manqal.

const FULL := 0.016              # grams on a square centimetre: nothing of the food is seen any more

var kitchen: Kitchen
var manqal: Manqal
var on := {}                     # number of a thing -> [colour, how thick it lies 0..1]
static var _colours := {}


func _ready() -> void:
	kitchen.child_entered_tree.connect(_new_piece)


## whoever strews says so, everybody sees it
func put(it: Item, what: String, grams: float) -> void:
	_put(it.id, what, grams)
	if manqal._friends():
		_say.rpc(it.id, what, grams)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say(id: int, what: String, grams: float) -> void:
	if is_finite(grams) and grams > 0.0 and grams < 100.0 and what.length() < 30:
		_put(id, what, grams)


func _put(id: int, what: String, grams: float) -> void:
	var it := kitchen.thing(id)
	var c := colour_of(what)
	if it == null or c.a <= 0.0:
		return
	var had: Array = on.get(id, [c, 0.0])
	var more := grams / (_skin(it) * FULL)
	on[id] = [(had[0] as Color).lerp(c, more / maxf(more + had[1], 0.0001)), minf(had[1] + more, 1.0)]
	show(it)


## the colour it has on the card of whatever one strews it out of
static func colour_of(what: String) -> Color:
	if not _colours.has(what):
		_colours[what] = Color(0, 0, 0, 0)
		for k: String in Cards.all:
			var c: Dictionary = Cards.all[k]
			if c.get("dry") is String and c.dry == what and c.has("dust") and c.get("grain", "") == "powder":
				_colours[what] = c.dust
				break
	return _colours[what]


## about how much of it looks up, square centimetres
static func _skin(it: Item) -> float:
	return clampf(2.2 * pow(it.mass * 1000.0, 2.0 / 3.0), 3.0, 120.0)


func show(it: Item) -> void:
	var d: Array = on.get(it.id, [Color.WHITE, 0.0])
	var c := Color(d[0], d[1])
	if it is Food:
		(it as Food).set_dust(c)
	elif it is Kebab or it is Skewer:
		it.meat.paint.set_shader_parameter("dust", c)


## the meat went from the iron into a bread, with everything that lies on it
func moves(from: int, to: Item) -> void:
	if on.has(from):
		on[to.id] = on[from]
		on.erase(from)
		show(to)
		if kitchen.thing(from):
			show(kitchen.thing(from))


## a piece that was cut off has as much on it as the other one
func _new_piece(n: Node) -> void:
	if not n is Food or n.root == n.id or on.is_empty():
		return
	var cuts := kitchen.get_node_or_null("Cuts")
	var cut: Array = cuts.last_cut() if cuts else []
	if not cut.is_empty() and cut[3] == n.id and on.has(cut[0]):
		on[n.id] = on[cut[0]]
		show(n)


func _physics_process(_dt: float) -> void:
	if Engine.get_physics_frames() % 90 == 7:
		for id: int in on.keys():
			if kitchen.thing(id) == null:
				on.erase(id)


func pack() -> Dictionary:
	return on.duplicate(true)


func unpack(w: Dictionary) -> void:
	on = w
	for id: int in on:
		if kitchen.thing(id):
			show(kitchen.thing(id))


func tidy() -> void:
	var was := on
	on = {}
	for id: int in was:
		if kitchen.thing(id):
			show(kitchen.thing(id))
