class_name ToolRest
extends Node3D
## The wooden rest beside the board. Every cutting tool has its own notch in it and goes back there with one click. There are four of the
## same kitchen knife, one for each cook, so that friends can cut different things at the same time. Which tool is
## for what nobody has to learn by heart: aim at a food with the wrong one, and the right one lights up here, see ask_for().
##
## There are two such rests since 2026-12-29 (Hassan: "i was looking for the knife and it was elsewhere"): one beside the board on the cart, one on
## the cutting table in the kitchen. Each has two kitchen knives, a long one and a cleaver. The old wide table of the checks has only the first, with all in it.
##
## The rest itself is part of the cart, no thing. A tool that lies on it is `shelved`, so nothing knocks it off. Everybody sees by
## themselves that it lies there, nothing about it has to be said.

const FILE := "res://tools/tools.glb"
const WIDE := 0.310                          # and how wide it is, 0.44 deep
const SLOPE := 0.15708                       # nine degrees: it goes up away from the cook. The same numbers as in tools/art/cutting_tools.py
const LEAN := 0.61087                        # and so far a blade lies over, on the tooth beside its notch
const FRONT := Vector2(0.0235, -0.225)       # height and depth of its lower end
const BUTT := 0.020                          # so far up from there lies the end of a handle
## A notch for each tool, from the board on. x: where its edge stands, across the rest. butt, edge: how far the end of its handle and
## its edge are from its own middle. thick: half its blade. number: which one lies there, -1 the one the table was laid with. on: which rest, 0 the cart's.
## cart: these come with the kitchen cart of a journey, on a rest of its own, see journey/; the open cart has the others, all in one. extra: only there
const PLACES := [
	{kind = "knife", number = -1, x = 0.149, butt = 0.088, edge = 0.0408, thick = 0.0028},      # four of the same: every cook has one
	{kind = "knife", number = 6003, x = 0.110, butt = 0.088, edge = 0.0408, thick = 0.0028},
	{on = 1, kind = "knife", number = 6004, x = 0.071, butt = 0.088, edge = 0.0408, thick = 0.0028},
	{on = 1, kind = "knife", number = 6005, x = 0.032, butt = 0.088, edge = 0.0408, thick = 0.0028},
	{kind = "long_knife", number = 6002, x = -0.017, butt = 0.090, edge = 0.0267, thick = 0.0022},
	{kind = "cleaver", number = 6001, x = -0.055, butt = 0.1045, edge = 0.0808, thick = 0.0040},
	{on = 1, cart = true, kind = "long_knife", number = 6007, x = -0.017, butt = 0.090, edge = 0.0267, thick = 0.0022},
	{on = 1, cart = true, kind = "cleaver", number = 6006, x = -0.055, butt = 0.1045, edge = 0.0808, thick = 0.0040},
	{on = 1, cart = true, extra = true, kind = "knife", number = 6008, x = 0.071, butt = 0.088, edge = 0.0408, thick = 0.0028},
	{on = 1, cart = true, extra = true, kind = "knife", number = 6009, x = 0.032, butt = 0.088, edge = 0.0408, thick = 0.0028},
]
const NAMES := ["rest", "rest_2"]            # what they are called in Places.COUNTER and in moves/
const BIG := 450.0e-6                        # cubic metres: a part with a bone in it this big is work for the cleaver
const HALF := 330.0e-6                       # and it splits everything down to here, a pumpkin too
const COME := 0.10                           # let go this close to its place, a tool finds the last bit by itself

static var stand := Places.on_counter("rest")      # where the cart's stands now: players may move it, see moves/on_cart.gd
static var stand_2 := Places.on_counter("rest_2")  # and the kitchen's
static var alone := false                     # only the cart's rest is there: the other comes with the knives' table, see evening/kits.gd
static var gave := -100000                    # when my knife last emptied itself into a pot, milliseconds

var kitchen: Kitchen
var bodies: Array[StaticBody3D] = []         # of the rests that are there
var _next := -1                              # the tool the hand takes as soon as the other one lies here
var _asked := {}                             # number of a tool -> the last picture somebody needed it in


## is there the second rest, too?
static func two() -> bool:
	return Places.other.is_empty()


static func _stand(on: int) -> Transform3D:
	return stand_2 if on else stand


## the places that are there
static func _places() -> Array:
	return PLACES.filter(func(p: Dictionary) -> bool: return not p.has("extra") and (two() or not p.has("cart")))


## what comes with the kitchen cart of a journey, on a rest that stands `there`: [kind, number, where it lies]
static func brought(there: Transform3D) -> Array[Array]:
	var out: Array[Array] = []
	for p: Dictionary in PLACES:
		if p.has("cart"):
			out.append([p.kind, p.number, _on_rest(there, p)])
	return out


## on which rest this one belongs. The open cart of a journey has only the first, with all four knives in it
static func _on(p: Dictionary) -> int:
	return 0 if not two() else int(p.has("cart")) if Journey.on else 0 if alone else p.get("on", 0)


## where the tool of this notch lies, in the world
static func _in_notch(p: Dictionary) -> Transform3D:
	return _on_rest(_stand(_on(p)), p)


static func _on_rest(there: Transform3D, p: Dictionary) -> Transform3D:
	var plank := there * Transform3D(Basis(Vector3.RIGHT, -SLOPE), Vector3(0, FRONT.x, FRONT.y))
	var back := Vector3(-cos(LEAN), sin(LEAN), 0.0)                                      # from its edge to its back
	var face := Vector3(sin(LEAN), cos(LEAN), 0.0)                                       # the side one sees, turned to the board
	return plank * Transform3D(Basis(-face, back, Vector3.FORWARD), Vector3(p.x, 0.0, BUTT + p.butt) + face * p.thick + back * p.edge)


## the first of this kind
static func home(kind: String) -> Transform3D:
	for p: Dictionary in PLACES:
		if p.kind == kind:
			return _in_notch(p)
	return Transform3D()


static func _notch(it: Item) -> Dictionary:
	if it == null or it.id >= 7000:
		return {}
	var first := {}
	for p: Dictionary in PLACES:
		if p.kind == it.kind:
			if p.number == it.id:
				return p
			if p.number < 0:
				first = p
	return first


static func home_of(it: Item) -> Transform3D:
	return _in_notch(_notch(it))


## which tool is for this food
static func right_for(food: Food) -> String:
	if food.traits.get("sheets", false) and food.volume() > BIG and not food.on_body:
		return "long_knife"
	return "cleaver" if food.on_body and not food.on_body is RoastHook or food.traits.has("bone") and food.volume() > BIG else "knife"


## Is the rest itself meant, or a tool on it? Then nobody means the food that lies right beside it
static func meant(hit: Dictionary) -> bool:
	return hit.size() > 0 and (hit.collider is Item and hit.collider.shelved and belongs(hit.collider) or hit.collider.get_parent().get_parent() is ToolRest)


## The long knife that lies at the spit and the butcher's second knife are others: they belong there. Below 7000 is the counter's own
static func belongs(it: Item) -> bool:
	return not _notch(it).is_empty()


func _ready() -> void:
	stand = Places.on_counter("rest")
	stand_2 = Places.on_counter("rest_2")
	for i in 2 if two() else 1:
		var one := Node3D.new()
		one.name = NAMES[i]
		var wood := Paint.part(FILE, "Tool_Rest")
		wood.material_override = Paint.mat(Cards.KIT_PAINT)
		one.add_child(wood)
		var body := StaticBody3D.new()
		body.name = "Body"
		body.collision_layer = 1
		body.collision_mask = 0
		var c := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(WIDE, 0.020, 0.440)
		c.shape = box
		c.transform = Transform3D(Basis(Vector3.RIGHT, -SLOPE), Vector3(0, FRONT.x, FRONT.y)) * Transform3D(Basis(), Vector3(0, -0.010, 0.220))
		body.add_child(c)
		one.add_child(body)
		add_child(one)
		one.global_transform = _stand(i)
		bodies.append(body)
	for p: Dictionary in _places():
		if p.number > 0 and Cards.all.has(p.kind) and kitchen.thing(p.number) == null:
			kitchen._laid.append([p.kind, p.number, _in_notch(p)])
			kitchen.make(p.kind, p.number, _in_notch(p))
	for it in kitchen.items:
		if belongs(it):
			it.home = home_of(it)
			it.shelve(it.global_position.distance_to(it.home.origin) < 0.005)


## The second rest isn't there from the start. Its knives are things, they come and go by themselves
func has_second(yes: bool) -> void:
	alone = not yes
	if bodies.size() > 1:
		bodies[1].collision_layer = 1 if yes else 0
		(bodies[1].get_parent() as Node3D).visible = yes


func _exit_tree() -> void:
	alone = false
	stand = Places.on_counter("rest")
	stand_2 = Places.on_counter("rest_2")


## the wood of one of them?
func is_wood(o: Object) -> bool:
	return o is StaticBody3D and o in bodies


## its two sides and its front lip are for lifting the whole of it; anywhere else on it a click takes the nearest tool
func edge(p: Vector3) -> bool:
	for body in bodies:
		if body.collision_layer == 0:
			continue
		var q: Vector3 = body.global_transform.affine_inverse() * p
		if absf(q.x) < WIDE * 0.5 + 0.03 and absf(q.z) < 0.26:
			return absf(q.x) > WIDE * 0.5 - 0.012 or q.z < FRONT.y + 0.020
	return false


func counter_pieces() -> Dictionary:
	var out := {}
	for i in bodies.size():
		if bodies[i].collision_layer == 0:
			continue
		out[NAMES[i]] = {at = bodies[i].global_transform, half = Vector2(WIDE * 0.5, 0.222), high = 0.030, body = bodies[i]}
	return out


func counter_piece_at(piece: String, to: Transform3D) -> void:
	if piece == NAMES[1]:
		stand_2 = to
	else:
		stand = to
	bodies[NAMES.find(piece)].get_parent().global_transform = to


func _tools() -> Array[Item]:
	var out: Array[Item] = []
	for kind in _kinds():
		for it: Item in kitchen.of(kind):
			if belongs(it):
				out.append(it)
	return out


static func _kinds() -> Array[String]:
	if _all_kinds.is_empty():
		for p: Dictionary in PLACES:
			if p.kind not in _all_kinds:
				_all_kinds.append(p.kind)
	return _all_kinds


static var _all_kinds: Array[String] = []


## the tool of this kind, wherever it is. Of several the one that nobody has, and that lies nearest to here
func tool_of(kind: String, here := Vector3.INF) -> Item:
	var best: Item = null
	var least := INF
	for it: Item in kitchen.of(kind):
		if not belongs(it):
			continue
		var far := (0.0 if it.shelved else 1.0) + (0.0 if here == Vector3.INF else it.global_position.distance_to(here))
		if it.holders or it.inside or it.carrier:
			far += 100.0
		if far < least:
			least = far
			best = it
	return best


## is this place on the rest, or right beside it?
func over(p: Vector3, on := -1) -> bool:
	for i in bodies.size():
		var q: Vector3 = bodies[i].global_transform.affine_inverse() * p
		if (on < 0 or on == i) and bodies[i].collision_layer and absf(q.x) < WIDE * 0.5 + 0.015 and absf(q.z) < 0.24 and q.y > -0.01 and q.y < 0.16:
			return true
	return false


func seat(it: Item, at: Vector3) -> Vector3:
	return home_of(it).origin if belongs(it) and over(at, _on(_notch(it))) else at


## The one in the hand goes back to its place, and then the hand takes this one instead, if there is one
func put_back(f: FlatHands, then: Item = null) -> void:
	_next = then.id if then else -1
	f._place = home_of(f.hand().held)
	f._place_ok = true
	f._start_put()


## Somebody aims with the wrong tool: the right one lights up. Say it again every frame
func ask_for(kind: String) -> void:
	var it := tool_of(kind)
	if it and it.holders.is_empty():
		if not _asked.has(it.id):
			it.skin.material_overlay = Paint.aimed(it.skin)
		_asked[it.id] = Engine.get_process_frames()


func _process(dt: float) -> void:
	for id: int in _asked.keys():
		if Engine.get_process_frames() - int(_asked[id]) > 1:
			_asked.erase(id)
			var it := kitchen.thing(id)
			if it:
				it.skin.material_overlay = null
	var f := kitchen.flat
	if _next >= 0 and (f == null or f.state != FlatHands.PUTTING):
		var it := kitchen.thing(_next)
		_next = -1
		if f and f.state == FlatHands.FREE and it and it.holders.is_empty():
			f._spot = it.global_position
			f._start_take(it)
	var up: Dictionary = Moves.at(kitchen).cart.up if Moves.at(kitchen) else {}
	for it in _tools():
		if up.has(NAMES[_on(_notch(it))]):                          # somebody carries its rest, with all that lies in it
			continue
		if it.holders or it.inside or it.carrier:
			continue
		var to := home_of(it)
		var far := it.global_position.distance_to(to.origin)
		if it.shelved:
			if far > 0.01:                                          # I have just come, and it has not been here for a while
				it.shelve(false)
			continue
		if far < 0.004 and it.global_basis.y.dot(to.basis.y) > 0.999:
			it.global_transform = to
			it.reset_physics_interpolation()
			it.shelve(true)
		elif far < COME and it.mine() and it.pace().length() < 0.6:
			it.freeze = true
			it.global_transform = it.global_transform.interpolate_with(to, 1.0 - exp(-18.0 * dt))
			it.reset_physics_interpolation()
