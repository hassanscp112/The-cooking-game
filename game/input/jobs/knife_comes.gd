extends HandJob
## Nobody has to fetch the knife. Press on a vegetable that lies on a cutting board and stay there: the empty hand goes to the rest, comes back
## with a free knife, and it cuts, as long as you keep pressing. A leg of an animal gets the cleaver in the same way.
## A short click takes the vegetable, as everywhere, and so does moving away with it.

const STAY := 0.20               # seconds until it is clear that you don't just want to take it
const BESIDE := 0.030            # so close beside it on the board still means it: nobody shall lift the whole board instead
const MOVED := 0.035             # moved this far before that: you want to take it somewhere

enum { WAIT, GO, DONE }

var _food: Food
var _tool: Item
var _aim := Vector3.ZERO
var _state := DONE
var _t := 0.0
var _moved := 0.0
var _grip := Transform3D()
var _wants := false              # it was only a click
var _slicer: HandJob             # cut.gd, if it is the knife that comes
var _own := Vector3.ZERO         # the place you point at, in the food's own space


## The little moving picture shows what staying does, until you have done it once
func title() -> String:
	return "cut" if _state == GO or not f.done.has("cut") else "take"


func motion() -> String:
	return easiest("side") if title() == "cut" else ""


func spare(held: Item) -> bool:
	return not held.card.has("two")


## An open carp is pressed flat first, a bread is turned: whatever a food has of its own comes before the knife
func last() -> bool:
	return true


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or not hit.collider is Item:
		return null
	var rest := f.cook.kitchen.get_node_or_null("Tools") as ToolRest
	var cuts := f.cook.kitchen.get_node_or_null("Cuts")
	if rest == null or cuts == null:
		return null
	var food := hit.collider as Food
	if food == null and hit.collider.kind == "board":
		var near := BESIDE
		for it in f.cook.kitchen.items:
			if it is Food and it.holders.is_empty() and it.inside == null and it.global_position.distance_to(hit.position) - it.reach() < near and not cuts.heap.bit(it) and it.beside(hit.position) < near:
				near = it.beside(hit.position)
				food = it
	if food == null or food.holders or food.inside or food.carrier or food.on_body or cuts.heap.bit(food) or not cuts.on_board(food):
		return null
	var tool := rest.tool_of(ToolRest.right_for(food), food.global_position)
	if tool == null or tool.holders or tool.inside or tool.carrier or not f._near(tool.global_position):
		return null
	_food = food
	_tool = tool
	_aim = hit.position
	return food


## The left hand holds it meanwhile, and turns it across the board if it lies the wrong way
func help() -> Item:
	return _food if _state == GO and is_instance_valid(_food) else null


func work_at() -> Vector3:
	return _food.global_position if is_instance_valid(_food) else _aim


func pace() -> float:
	return 0.20 if _state == GO else 0.28


func begin(_on: Item, _at: Vector3) -> void:
	_state = WAIT
	_t = 0.0
	_moved = 0.0
	_wants = false


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	if not is_instance_valid(_food) or _food.holders or not is_instance_valid(_tool) or _tool.holders and _tool != h.held:
		_state = DONE                                          # somebody was quicker
		return h.aim
	match _state:
		WAIT:
			_moved += drag.length()
			if _moved > MOVED:
				_state = DONE
				_take.call_deferred(_food)
			elif _t > STAY:
				_state = GO
				_t = 0.0
				f._spot = _tool.global_position
				f._choose_grip(h, _tool)
				_grip = h.grip
				_tool.shelve(false)
				f.cook.kitchen.claim(_food)
				_own = _food.global_transform.affine_inverse() * _aim
				_food.steady = Vector3.INF
				_slicer = null
				for j in f.jobs:
					if j.has_method("_lay_across") and (j.get_script() as Script).resource_path.get_file() == "cut.gd" and _tool.kind == j.blade():
						_slicer = j
						j._choose(_food)
						j._lay_across(_food)
			else:                                               # it begins as if it took it
				h.mood = "reach"
				h.reach_to = _food
				h.near = 0.3 * _t / STAY
				var to := _food.global_transform * _food.easy_grip(h.side, _food.global_transform.affine_inverse() * _aim, _food.global_basis.inverse() * f._arm(_aim, h.side))
				return Transform3D(to.basis, to.origin + Vector3.UP * 0.05)
		GO:
			var there := _tool.global_transform * _grip
			var off := h.aim.origin.distance_to(there.origin)
			h.mood = "reach"
			h.reach_to = _tool
			h.near = smoothstep(0.12, 0.015, off)
			h.squeeze = h.near
			if _slicer:
				_food.keep_still()
				if f.other().aim.origin.distance_to(_food.global_position) < 0.14 or _t > 0.20:
					_slicer._turning(dt)
					_aim = _food.global_transform * _own
			if off < 0.012 or _t > 0.45:
				h.reach_to = null
				h.aim = there
				f.cook.kitchen.grab(h, _tool, _grip)
				h.squeeze = 1.0
				_state = DONE
				if h.held != _tool:
					return h.aim
				return _cut(dt)
			return there
	return h.held.global_transform if h.held else h.aim


func _take(food: Food) -> void:
	if is_instance_valid(food) and f.hand().held == null:
		f._start_take(food)


## the knife is in the hand: whoever knows what to do with it goes on from here
func _cut(dt: float) -> Transform3D:
	var hit := {collider = _food, position = _aim, normal = Vector3.UP}
	var it := f.hand().held
	if not f.grip:                                               # let go on the way: it only waits over it
		return it.global_transform
	for j in f.jobs:
		if j != self and j.fits(it, hit) == _food:
			f._job = j
			f.over = _food
			j.begin(_food, _aim)
			return j.frame(dt, Vector2.ZERO)
	return it.global_transform


func end(moved: float, _seconds: float) -> void:
	if _state == WAIT:
		_state = DONE
		_wants = true


func busy() -> bool:
	return _state == GO


func grabs() -> Item:
	return _food if _wants else null
