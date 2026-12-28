extends HandJob
## Garlic. A click brings the flat of the knife down on it, with the other hand on top: the bulb bursts out of its paper into five cloves. One more
## click, and it goes over all of them, one smack after the other. Hold instead, and it chops, like everything else.
##
## Once a clove is crushed it belongs to cut.gd, chop.gd and sweep.gd, like every other piece.

const Sweep := preload("res://input/jobs/sweep.gd")
const HESITATE := 0.17           # held for so long: it is a cut
const LIFT := 0.15               # seconds: up and turned flat
const AGAIN := 0.085             # up from one for the next
const HIT := 0.055               # down
const STAY := 0.07
const HIGH := 0.105
const NEAR := 0.022              # so close beside a bulb the knife means it
const AMONG := 0.075             # and so close to its cloves a click means them, while a swipe sweeps them up whole
const REACH := 0.13              # and one click gets all that lie this close to each other
const MOST := 5

enum { DECIDE, UP, DOWN, ON }

var _cut: HandJob
var _swipe: HandJob
var _beside := false
var _food: Food
var _aim := Vector3.ZERO
var _state := DECIDE
var _t := 0.0
var _moved := 0.0
var _run := false                # let go before it was a cut: it smacks
var _n := 0
var _from := Transform3D()       # where the knife was when it began to go up
var _blade := Vector3.FORWARD
var _at := Vector3.ZERO          # under the middle of the blade
var _top := 1.0
var _low := 1.0
var _hit := false


func title() -> String:
	return "smash"


func needs_room() -> bool:
	return true


func motion() -> String:
	return ""


func near() -> float:
	return 0.5


## it goes its own way, nothing eases it
func pace() -> float:
	return 0.0 if _run else 0.28


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.kind != "knife" or held.cargo or hit.is_empty() or not f.cook.kitchen.has_node("Cuts"):
		return null
	if _run and is_instance_valid(_food):
		return _food
	if _cut == null:
		for j in f.jobs:
			var file := (j.get_script() as Script).resource_path.get_file()
			if file == "cut.gd":
				_cut = j
			elif file == "sweep.gd":
				_swipe = j
	var food := hit.collider as Food
	_beside = false
	if food == null:
		food = _next(hit.position, AMONG)
		if food == null:
			return null
		if food.lump == Foods.whole(food.kind):              # a bulb
			if _next(hit.position, NEAR) != food:
				return null
		else:                                                    # between its cloves
			var other: Food = f.cook.kitchen.get_node("Cuts").heap.near(hit.position, AMONG)
			if other and not other.smashes():
				return null
			_beside = _swipe.fits(held, hit) != null
	if food == null or not food.smashes() or food.holders or food.inside or f.cook.kitchen.vessel_at(food.global_position, food):
		return null
	_aim = hit.position
	return food


## the nearest one that isn't crushed yet
func _next(p: Vector3, far: float) -> Food:
	var best: Food = null
	for it in f.cook.kitchen.items:
		if it is Food and it.smashes() and it.holders.is_empty() and it.inside == null and absf(it.global_position.y - p.y) < 0.09:
			var d: float = Vector2(it.global_position.x - p.x, it.global_position.z - p.z).length() - it.reach() * 0.8
			if d < far:
				far = d
				best = it
	return best


## it waits like for a cut, and shows where that would be
func hover(dt: float) -> Variant:
	return (_swipe if _beside else _cut).hover(dt)


func begin(on: Item, at: Vector3) -> void:
	_food = on as Food
	_aim = at
	_state = DECIDE
	_t = 0.0
	_moved = 0.0
	_n = 0
	_run = false
	f.cook.kitchen.claim(_food)


func work_at() -> Vector3:
	return Vector3(_at.x, _low + 0.03, _at.z) if _run else _aim


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	_moved += drag.length()
	if not _run:
		var other := _swipe if _beside else _cut
		if _t < HESITATE and _moved < 0.03:
			f.over = _food
			var wait: Variant = other.hover(dt)
			return wait if wait != null else f.hand().held.global_transform
		f._job = other                                             # it is a cut after all, or a swipe
		other.begin(_food, _aim)
		return other.frame(dt, Vector2.ZERO)
	if not is_instance_valid(_food) or _food.holders or _food.inside:
		_run = false
		return f.hand().held.global_transform
	match _state:
		UP:
			var long := LIFT if _n == 0 else AGAIN
			var s := clampf(_t / long, 0.0, 1.0)
			if s >= 1.0:
				_state = DOWN
				_t = 0.0
				_feel()
			return _from.interpolate_with(_pose(_top + (HIGH if _n == 0 else HIGH * 0.62), 0.32), smoothstep(0.0, 1.0, s))
		DOWN:
			var s := clampf(_t / HIT, 0.0, 1.0)
			var high := HIGH if _n == 0 else HIGH * 0.62
			if s >= 1.0:
				_state = ON
				_t = 0.0
				_strike()
			return _pose(lerpf(_top + high, _down(), s * s), 0.32 * (1.0 - s))
		ON:
			if _t > STAY:
				_n += 1
				var more := _next(Vector3(_at.x, _low, _at.z), REACH) if _n < MOST and _n > 0 and not _hit else null
				if more:
					_food = more
					f.cook.kitchen.claim(more)
					_up()
				else:
					_run = false
			return _pose(_down(), 0.0)
	return f.hand().held.global_transform


func _up() -> void:
	_state = UP
	_t = 0.0
	_from = f.hand().held.global_transform
	_blade = (f.cook.facing() * Vector3(-0.42, 0, -1.0)).normalized()
	_feel()


## where it lies, how high it is, and what it lies on
func _feel() -> void:
	var c := _food.global_transform * _food.heart()
	_at = Vector3(c.x, 0, c.z)
	_low = _food.low()
	_top = _food.top()


## how low the blade gets: a bulb stops it halfway, a clove hardly
func _down() -> float:
	return _low + ((_top - _low) * 0.55 if _hit else 0.009)


func _pose(high: float, back: float) -> Transform3D:
	var knife := f.hand().held
	var half: Vector3 = knife.card.solid[0].half
	var t: Transform3D = Sweep.flat_knife(knife, _blade, 0.05, Vector3(_at.x, high + half.x, _at.z))
	if back > 0.0:                                               # the tip goes up first and comes down last
		var side := _blade.cross(Vector3.UP).normalized()
		var hinge := t.origin
		t = Transform3D(Basis(side, back) * t.basis, hinge)
	return t


func _strike() -> void:
	var cuts: Node = f.cook.kitchen.get_node("Cuts")
	_hit = _food.lump.islands().size() > 1                        # a bulb: that is all for this click
	var on := Vector3(_at.x, _low, _at.z)
	Sfx.play("slap", on, 1.0 if _n == 0 else 0.7, 1.1 + 0.05 * _n)
	Sfx.play("wood", on, 0.6 if _n == 0 else 0.4, 1.0)
	if not _hit:
		Sfx.play("knife_crack", on, 0.7)
	cuts.smash(_food)


## the other hand comes down on the blade
func left(_dt: float) -> Variant:
	if not _run or f.other().held:
		return null
	var o := f.other()
	o.mood = "press"
	o.reach_to = null
	var knife := f.hand().held.global_transform
	var p := f.hand().held.global_transform * (f.hand().held.card.solid[0].box as Vector3)
	var b := f.cook.facing() * Basis(Vector3.UP, -0.35) * Basis(Vector3.RIGHT, -0.25)
	var gap := 0.030 if _state == ON or _state == DOWN else 0.055
	return [Transform3D(b, p + Vector3.UP * gap + b * Vector3(0, 0, 0.055)), 0.10 if _state == UP and _n == 0 else 0.0]


func end(_m: float, _seconds: float) -> void:
	if _state == DECIDE:                                         # a click
		_run = true
		_up()


func busy() -> bool:
	return _run
