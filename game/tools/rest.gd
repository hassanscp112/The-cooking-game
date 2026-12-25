class_name ToolRest
extends Node3D
## The wooden rest beside the board. Every cutting tool has its own place on it and goes back there with one click. Which tool is
## for what nobody has to learn by heart: aim at a food with the wrong one, and the right one lights up here, see ask_for().
##
## The rest itself is part of the cart, no thing. A tool that lies on it is `shelved`, so nothing knocks it off. Everybody sees by
## themselves that it lies there, nothing about it has to be said.

const FILE := "res://tools/tools.glb"
const AT := Vector3(-0.760, 0.0, -0.530)     # the middle of its foot on the counter, right beside the board. See the table in README.md
const SLOPE := 0.15708                       # nine degrees: it goes up away from the cook. The same numbers as in tools/art/cutting_tools.py
const FRONT := Vector2(0.0235, -0.225)       # height and depth of its lower end
const BUTT := 0.020                          # so far up from there lies the end of a handle
## where each lies: across the rest, and what it lies on, seen from its side: how far along the tool, how thick it is there
const PLACES := {
	long_knife = {x = -0.108, number = 6002, butt = 0.090, on = [[0.080, 0.0135], [-0.300, 0.0015]]},
	cleaver = {x = -0.034, number = 6001, butt = 0.1045, on = [[-0.043, 0.0143], [-0.258, 0.0036]]},
	knife = {x = 0.092, number = -1, butt = 0.088, on = [[-0.040, 0.0125], [-0.285, 0.0015]]},
}
const BIG := 450.0e-6                        # cubic metres: a part with a bone in it this big is work for the cleaver
const HALF := 330.0e-6                       # and it splits everything down to here, a pumpkin too
const COME := 0.10                           # let go this close to its place, a tool finds the last bit by itself

var kitchen: Kitchen
var body: StaticBody3D
var _next := -1                              # the tool the hand takes as soon as the other one lies here
var _asked := {}                             # number of a tool -> the last picture somebody needed it in


## where this tool lies, in the world
static func home(kind: String) -> Transform3D:
	var p: Dictionary = PLACES[kind]
	var plank := Transform3D(Basis(Vector3.RIGHT, -SLOPE), Vector3(AT.x, Kitchen.TOP + FRONT.x, AT.z + FRONT.y))
	var a: Array = p.on[0]
	var b: Array = p.on[1]
	var tip := atan2(float(a[1]) - float(b[1]), float(a[0]) - float(b[0]))            # the blade is thinner than the handle: it leans down to the wood
	var side := Basis(Vector3.UP, Vector3.RIGHT, Vector3.FORWARD)                       # on its side, the handle to the cook, the edge away from the board
	var turn := Basis(Vector3.RIGHT, -tip) * side
	var high: float = float(a[1]) - float(a[0]) * tan(tip)
	return plank * Transform3D(turn, Vector3(p.x, high * cos(tip), BUTT + float(p.butt)))


## which tool is for this food
static func right_for(food: Food) -> String:
	if food.traits.get("sheets", false) and food.volume() > BIG and not food.on_body:
		return "long_knife"
	return "cleaver" if food.on_body and not food.on_body is RoastHook or food.traits.has("bone") and food.volume() > BIG else "knife"


## The long knife that lies at the spit and the butcher's second knife are others: they belong there. Below 7000 is the counter's own
static func belongs(it: Item) -> bool:
	if it == null or not PLACES.has(it.kind):
		return false
	var number := int(PLACES[it.kind].number)
	return it.id == number if number >= 0 else it.id < 7000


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
	box.size = Vector3(0.300, 0.020, 0.440)
	c.shape = box
	c.transform = Transform3D(Basis(Vector3.RIGHT, -SLOPE), Vector3(0, FRONT.x, FRONT.y)) * Transform3D(Basis(), Vector3(0, -0.010, 0.220))
	body.add_child(c)
	add_child(body)
	position = AT + Vector3.UP * Kitchen.TOP
	for kind: String in PLACES:
		var n: int = PLACES[kind].number
		if n > 0 and Cards.all.has(kind) and kitchen.thing(n) == null:
			kitchen._laid.append([kind, n, home(kind)])
			kitchen.make(kind, n, home(kind))
	for it in kitchen.items:
		if belongs(it):
			it.home = home(it.kind)
			it.shelve(it.global_position.distance_to(it.home.origin) < 0.005)


func _tools() -> Array[Item]:
	var out: Array[Item] = []
	for kind: String in PLACES:
		for it: Item in kitchen.of(kind):
			if belongs(it):
				out.append(it)
	return out


## the tool of this kind, wherever it is
func tool_of(kind: String) -> Item:
	for it: Item in kitchen.of(kind):
		if belongs(it):
			return it
	return null


## is this place on the rest, or right beside it?
func over(p: Vector3) -> bool:
	var q := p - global_position
	return absf(q.x) < 0.165 and absf(q.z) < 0.24 and q.y > -0.01 and q.y < 0.16


func seat(it: Item, at: Vector3) -> Vector3:
	return home(it.kind).origin if belongs(it) and over(at) else at


## The one in the hand goes back to its place, and then the hand takes this one instead, if there is one
func put_back(f: FlatHands, then: Item = null) -> void:
	_next = then.id if then else -1
	f._place = home(f.hand().held.kind)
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
	for it in _tools():
		if it.holders or it.inside or it.carrier:
			continue
		var to := home(it.kind)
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
