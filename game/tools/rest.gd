class_name ToolRest
extends Node3D
## The wooden rest beside the board. Every cutting tool has its own notch in it and goes back there with one click. There are four of the
## same kitchen knife, one for each cook, so that friends can cut different things at the same time. Which tool is
## for what nobody has to learn by heart: aim at a food with the wrong one, and the right one lights up here, see ask_for().
##
## The rest itself is part of the cart, no thing. A tool that lies on it is `shelved`, so nothing knocks it off. Everybody sees by
## themselves that it lies there, nothing about it has to be said.

const FILE := "res://tools/tools.glb"
const AT := Vector3(-0.760, 0.0, -0.530)     # the middle of its foot on the counter, right beside the board. See the table in README.md
const WIDE := 0.310                          # and how wide it is, 0.44 deep
const SLOPE := 0.15708                       # nine degrees: it goes up away from the cook. The same numbers as in tools/art/cutting_tools.py
const LEAN := 0.61087                        # and so far a blade lies over, on the tooth beside its notch
const FRONT := Vector2(0.0235, -0.225)       # height and depth of its lower end
const BUTT := 0.020                          # so far up from there lies the end of a handle
## A notch for each tool, from the board on. x: where its edge stands, across the rest. butt, edge: how far the end of its handle and
## its edge are from its own middle. thick: half its blade. number: which one lies there, -1 the one the table was laid with
const PLACES := [
	{kind = "knife", number = -1, x = 0.149, butt = 0.088, edge = 0.0408, thick = 0.0028},      # four of the same: every cook has one
	{kind = "knife", number = 6003, x = 0.110, butt = 0.088, edge = 0.0408, thick = 0.0028},
	{kind = "knife", number = 6004, x = 0.071, butt = 0.088, edge = 0.0408, thick = 0.0028},
	{kind = "knife", number = 6005, x = 0.032, butt = 0.088, edge = 0.0408, thick = 0.0028},
	{kind = "long_knife", number = 6002, x = -0.017, butt = 0.090, edge = 0.0267, thick = 0.0022},
	{kind = "cleaver", number = 6001, x = -0.055, butt = 0.1045, edge = 0.0808, thick = 0.0040},
]
const BIG := 450.0e-6                        # cubic metres: a part with a bone in it this big is work for the cleaver
const HALF := 330.0e-6                       # and it splits everything down to here, a pumpkin too
const COME := 0.10                           # let go this close to its place, a tool finds the last bit by itself

static var stand := Transform3D(Basis(), AT + Vector3.UP * Kitchen.TOP)      # where it stands now: players may move it, see moves/on_cart.gd
static var gave := -100000                    # when my knife last emptied itself into a pot, milliseconds

var kitchen: Kitchen
var body: StaticBody3D
var _next := -1                              # the tool the hand takes as soon as the other one lies here
var _asked := {}                             # number of a tool -> the last picture somebody needed it in


## where the tool of this notch lies, in the world
static func _in_notch(p: Dictionary) -> Transform3D:
	var plank := stand * Transform3D(Basis(Vector3.RIGHT, -SLOPE), Vector3(0, FRONT.x, FRONT.y))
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
	return hit.size() > 0 and (hit.collider is Item and hit.collider.shelved and belongs(hit.collider) or hit.collider.get_parent() is ToolRest)


## The long knife that lies at the spit and the butcher's second knife are others: they belong there. Below 7000 is the counter's own
static func belongs(it: Item) -> bool:
	return not _notch(it).is_empty()


func _ready() -> void:
	var wood := Paint.part(FILE, "Tool_Rest")
	wood.material_override = Paint.mat(Cards.KIT_PAINT)
	add_child(wood)
	body = StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 1
	body.collision_mask = 0
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(WIDE, 0.020, 0.440)
	c.shape = box
	c.transform = Transform3D(Basis(Vector3.RIGHT, -SLOPE), Vector3(0, FRONT.x, FRONT.y)) * Transform3D(Basis(), Vector3(0, -0.010, 0.220))
	body.add_child(c)
	add_child(body)
	stand = Transform3D(Basis(), AT + Vector3.UP * Kitchen.TOP)
	global_transform = stand
	for p: Dictionary in PLACES:
		if p.number > 0 and Cards.all.has(p.kind) and kitchen.thing(p.number) == null:
			kitchen._laid.append([p.kind, p.number, _in_notch(p)])
			kitchen.make(p.kind, p.number, _in_notch(p))
	for it in kitchen.items:
		if belongs(it):
			it.home = home_of(it)
			it.shelve(it.global_position.distance_to(it.home.origin) < 0.005)


func _exit_tree() -> void:
	stand = Transform3D(Basis(), AT + Vector3.UP * Kitchen.TOP)


## its two sides and its front lip are for lifting the whole of it; anywhere else on it a click takes the nearest tool
func edge(p: Vector3) -> bool:
	var q := to_local(p)
	return absf(q.x) > WIDE * 0.5 - 0.012 or q.z < FRONT.y + 0.020


func counter_pieces() -> Dictionary:
	return {rest = {at = global_transform, half = Vector2(WIDE * 0.5, 0.222), high = 0.030, body = body}}


func counter_piece_at(_piece: String, to: Transform3D) -> void:
	stand = to
	global_transform = to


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
func over(p: Vector3) -> bool:
	var q := to_local(p)
	return absf(q.x) < WIDE * 0.5 + 0.015 and absf(q.z) < 0.24 and q.y > -0.01 and q.y < 0.16


func seat(it: Item, at: Vector3) -> Vector3:
	return home_of(it).origin if belongs(it) and over(at) else at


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
	if Moves.at(kitchen) and Moves.at(kitchen).cart.up.has("rest"):      # somebody carries it, with all that lies in it
		return
	for it in _tools():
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
