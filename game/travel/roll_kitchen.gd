class_name RollKitchen
extends RolledCart
## The food cart follows the first one: that has driven out a few metres and stands, and you roll the food cart to right behind it, where its rope reaches the hook.
## At home again it is unhooked, and you roll it back to where it is a kitchen. A child of Travel, like roll_home.gd. Everything else about it: train.gd
## Hand moves: input/jobs/a_travel_kitchen.gd

const MAN := 2.74                # before its two short shafts, outside of the straw
const NEAR := 15.0               # metres from its place in the camp: from there it can be rolled home
const LONG := 24.0
const GONE := 1.0                # so far the two have to have gone together before one thinks of rolling it home again

var _hook_at := Transform3D()    # where it would hang on the first cart,
var _for := [INF, null]          # when that stands there


func train() -> Train:
	return t.train


func here() -> Transform3D:
	return t.train.stands()


## Where it goes from here: 1 to the hook of the first cart, -1 home, 0 nowhere. The sign on the first cart decides, also half way (sign.gd)
func goal() -> int:
	var r := t.train
	if not r.two() or Travel.moving or t.rolls.on:
		return 0
	if on:
		return -1 if not t.packing else 0 if t.home() else 1
	if r.hooked:
		return -1 if not t.packing and absf(t.s - r.hooked_at) > GONE and Vector2(here().origin.x, here().origin.z).length() < NEAR else 0
	return 0 if not t.packing or t.home() or r.cart().high > 0.0 or r.came_back else 1


## it is on its way home
func homeward() -> bool:
	return on and path != null and path.at[-1].distance_to(RollPath.flat(KitchenComes.NEW)) < 0.2


func there() -> Transform3D:
	if goal() < 0 or goal() == 0 and homeward():
		return KitchenComes.NEW
	if _for != [t.s, t.way]:
		_for = [t.s, t.way]
		_hook_at = t.train.bed(t.train.behind(t.s))
	return _hook_at


func man() -> float:
	return MAN


func longest() -> float:
	return LONG


## what it is on leads to where it belongs. If the first cart has gone somewhere else meanwhile it doesn't
func fits() -> bool:
	return on and path != null and path.at[-1].distance_to(RollPath.flat(there())) < 0.05


func seeks() -> bool:
	return who == 0 and goal() != 0 and not fits()


## the first cart and the horses stand in its way, its own counter doesn't
func _looks_round(mid: Vector2) -> void:
	super(mid)
	_eyes.tables.erase(kitchen.tables[0])
	_eyes.others = _eyes.others.filter(func(b: Vector3) -> bool: return not b in t.train._blocks)
	_eyes.others.append_array(t._blocks)
	_eyes.others.append_array(t.train.horse_blocks)


func _new_search(from: Vector3, to: Vector3) -> RollPath:
	var r := super(from, to)
	if goal() > 0:                                            # there has to be room for it at all: not in the bushes, and not in its own old place
		var d := Vector2.from_angle(to.z)
		r.over = not r._ends.all(func(e: float) -> bool: return _eyes.room(Vector2(to.x, to.y) + d * e) > -0.08)
	return r


func _shown() -> bool:
	return (plan != null or fits()) and not t.seats.values().has(0)


## 0..1. Where nothing leads to its place it hasn't begun
func part() -> float:
	return super() if fits() else 0.0


func arrived() -> bool:
	return super() and fits()


func _may_begin(_by: int) -> bool:
	return goal() != 0


func _do_let_out(by: int, at: PackedVector3Array, back: PackedByteArray) -> void:
	t.train.keeps()
	super(by, at, back)


func _leaves() -> void:
	if t.train.hooked:
		t.train.comes_off()


func _arrives() -> void:
	if homeward():
		t.train.keeps()
		begin()
		t.train.is_home()
