class_name Mincer
extends Node
## Chops slices smaller and smaller, many at once: sticks, cubes, a fine chop. A slice stays one thing all the while, see Dice.
##
## The sums are done on other cores while the knife is still on its way down. A chop is shown when it is ready, nothing waits for it.
## Playing together: whoever chops tells the others where the blade went through; everybody makes the same chips.

const WHOLE := 42.0e-6            # cubic metres: up to this size a slice stays one thing. A bigger one falls in two pieces first
const SCRAP := 0.12              # so small a part of a bunch does not hold together any more
const PART := 0.07                # seconds in which the halves of a chip part
const FALL := 0.24                # and in which all of them tumble into a heap
# an op is a blade, its side one long and where it is; or, if it is longer, which way is up and what the hand does to them:
const SHAKE := 1.5                # pushed about
const HEAP := 1.75                # tumbled into a heap. One less than it is long says how wide

var kitchen: Kitchen
var cuts: Node
var _works := {}                  # number of a food -> Work
var _moving := {}                 # number -> [seconds so far, how long]
var _near := {}                   # number of a food in a soup -> seconds it has been there


class Work:
	var dice: Dice
	var lump: Lump
	var form: Basis
	var mid: Vector3
	var ops: PackedVector4Array
	var hollow := false
	var leaves := false
	var bulky := 1.0
	var arrays := []
	var made := 0
	var task := -1

	func work() -> void:
		var first := dice == null
		dice = Dice.from_lump(lump, form, mid, leaves, bulky) if first else dice.twin()
		dice.hollow = hollow or leaves
		for o in ops:
			var v := Vector3(o.x, o.y, o.z)
			var long := v.length()
			if long > HEAP:
				dice.loosen(v / long, long - 1.0, int(o.w))
				made += int(dice.chips.size() > dice.lead.size())
			elif long > SHAKE:
				dice.was = dice.lead.duplicate()
				dice.shake(v / long, int(o.w))
			else:
				made += dice.chop(v / long, o.w)
		if made or first:
			arrays = dice.arrays()


# ---------------------------------------------------------------- what can be asked

## is this so small that chopping it makes chips, and not two new pieces?
func small(food: Food) -> bool:
	return food.dice != null or not food.ops.is_empty() or cuts.heap.slice(food) and (food.volume() <= WHOLE or cuts._count() >= cuts.MOST)


## the blade goes through all of these here: `n` is its side, `at` a place in the cut, in the world. Only for what is small()
func chop(foods: Array[Food], n: Vector3, at: Vector3) -> void:
	var ids := PackedInt32Array()
	var counts := PackedInt32Array()
	var ops := PackedVector4Array()
	for food in foods:
		var own := (n * food.global_basis).normalized()
		var d := own.dot(food.global_transform.affine_inverse() * at)
		ids.append(food.id)
		counts.append(food.ops.size())
		ops.append(Vector4(own.x, own.y, own.z, d))
		_add(food, ops[-1])
	_tell(ids, counts, ops)


## They tumble into a low heap, each slice into its own. `wide`: 1 as it falls together, more is flatter
func loosen(foods: Array[Food], wide := 1.0) -> void:
	_stir(foods, 1.0 + clampf(wide, 0.8, 2.5))


## a hand pushes them about: they are not in line any more
func shake(foods: Array[Food]) -> void:
	_stir(foods, 1.62)


## A bunch of leaves is cut: what came off falls in a loose heap. So does the rest, once it is hardly anything
func fall_apart(food: Food, piece: Food) -> void:
	_stir([piece], 2.15, true)
	if food.volume() < float(food.traits.get("scrap", SCRAP)) * Foods.whole(food.kind).volume:
		_stir([food], 2.15, true)


func _stir(foods: Array[Food], long: float, whole := false) -> void:
	var ids := PackedInt32Array()
	var counts := PackedInt32Array()
	var ops := PackedVector4Array()
	for food in foods:
		if food.ops.is_empty() and not whole:
			continue
		var up := _up(food) * long
		ids.append(food.id)
		counts.append(food.ops.size())
		ops.append(Vector4(up.x, up.y, up.z, float((food.id * 7 + food.ops.size()) % 9973)))
		_add(food, ops[-1])
	_tell(ids, counts, ops)


## 0: the last thing that happened to it was a blade, 1: it was pushed about, 2: it tumbled into a heap. -1: nothing yet
static func last_of(food: Food) -> int:
	if food.ops.is_empty():
		return -1
	var long := Vector3(food.ops[-1].x, food.ops[-1].y, food.ops[-1].z).length()
	return 2 if long > HEAP else 1 if long > SHAKE else 0


## the side of its box that looks up
func _up(food: Food) -> Vector3:
	var up := Vector3.UP * food.global_basis
	var best := food._turn.y
	var most := -INF
	for k in 3:
		var a := food._turn[k].normalized()
		var s := absf(a.dot(up)) + (0.25 if k == food._half.min_axis_index() else 0.0)
		if s > most:
			most = s
			best = a * (1.0 if a.dot(up) >= 0.0 else -1.0)
	return best


# ---------------------------------------------------------------- doing it

func _add(food: Food, op: Vector4) -> void:
	food.ops.append(op)
	cuts.remember_chops(food)
	var v := Vector3(op.x, op.y, op.z)
	if v.length() > HEAP:
		food.mound(v.normalized(), v.length() - 1.0)
	if not _works.has(food.id):
		_start(food)


func _start(food: Food) -> void:
	var w := Work.new()
	w.dice = food.dice
	w.lump = food.lump
	w.form = food.form
	w.mid = food.mid
	w.ops = food.ops.slice(food.ops_shown)
	w.hollow = food.traits.get("hollow", false)
	w.leaves = food.bunch()
	w.bulky = food.bulky()
	food.ops_shown = food.ops.size()
	w.task = WorkerThreadPool.add_task(w.work, true, "chop")
	_works[food.id] = w


func _process(dt: float) -> void:
	for id: int in _works.keys():
		var w: Work = _works[id]
		if WorkerThreadPool.is_task_completed(w.task):
			_works.erase(id)
			_show(id, w)
	for id: int in _moving.keys():
		var food := kitchen.thing(id) as Food
		var m: Array = _moving[id]
		m[0] += dt
		if food == null or food.dice == null:
			_moving.erase(id)
			continue
		food.chips_go(minf(1.0, m[0] / m[1]))
		if m[0] >= m[1]:
			_moving.erase(id)
	_scatter(dt)


func _show(id: int, w: Work) -> void:
	WorkerThreadPool.wait_for_task_completion(w.task)
	var food := kitchen.thing(id) as Food
	if food == null or food.lump != w.lump or food.ops.is_empty():      # it is gone, or whole again
		return
	var tumble := Vector3(w.ops[-1].x, w.ops[-1].y, w.ops[-1].z).length() > SHAKE
	if cuts.knocking.raining(food):                             # they come out of their rind first
		cuts.knocking.above(food, w.dice)
	else:
		_moving[id] = [0.0, FALL if tumble else PART]
	food.show_dice(w.dice, w.arrays, tumble)
	if food.ops.size() > food.ops_shown:
		_start(food)
	if kitchen.host() and Morsels.at(kitchen):
		var fine := w.dice.fine()
		if absf(fine - Morsels.at(kitchen).of(food).fine) > 0.02 and fine > Morsels.at(kitchen).of(food).fine:
			Morsels.at(kitchen).tell(food, {fine = fine})


## everything that was begun is done now. For tests, and for a friend who has just come
func finish() -> void:
	while _works:
		for id: int in _works.keys():
			var w: Work = _works[id]
			_works.erase(id)
			_show(id, w)


func busy(food: Food) -> bool:
	return _works.has(food.id)


func forget() -> void:
	for id: int in _works:
		WorkerThreadPool.wait_for_task_completion(_works[id].task)
	_works.clear()
	_moving.clear()


func _exit_tree() -> void:
	forget()


# ---------------------------------------------------------------- each chip on its own

var _diced: Array[int] = []
var _looked := 8

## In a soup the chips don't stay together: each goes its own way, as far as the pot is wide. Every device does that by itself
func _scatter(dt: float) -> void:
	_looked += 1
	if _looked >= 8:                                         # who is chopped at all: seen soon enough a few times a second
		_looked = 0
		_diced.clear()
		for food: Food in kitchen.every(Food):
			if food.dice != null:
				_diced.append(food.id)
	for id in _diced:
		var food := kitchen.thing(id) as Food
		if food == null or food.dice == null or Frying.lies_in(food):      # in a pan they lie as PanChips says
			continue
		var pot := food.inside if food.afloat else null
		if pot:
			var h := Hollow.of(pot)
			var r := (h.at((pot.global_transform.affine_inverse() * food.global_position).y - 0.012) if h else pot.round_part() - 0.01) * 0.955      # pots are not quite round, and narrower below
			food.scatter(clampf(0.015 * sqrt(food.dice.lead.size()), 0.02, minf(0.075, r * 0.8)), Vector4(pot.global_position.x, pot.global_position.z, r, 1.0), dt * 1.6)
		elif food.scattered > 0.0 and not food.stays_scattered:
			food.gather(dt * 5.0)


# ---------------------------------------------------------------- telling the others

func _tell(ids: PackedInt32Array, counts: PackedInt32Array, ops: PackedVector4Array) -> void:
	if ids and kitchen.linked() and kitchen.multiplayer.get_peers():
		_hear.rpc(ids, counts, ops)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear(ids: PackedInt32Array, counts: PackedInt32Array, ops: PackedVector4Array) -> void:
	if ids.size() != ops.size() or ids.size() != counts.size() or ids.size() > 200 or not kitchen.cooks.has(multiplayer.get_remote_sender_id()):
		return
	for i in ids.size():
		var food := kitchen.thing(ids[i]) as Food
		if not ops[i].is_finite() or Vector3(ops[i].x, ops[i].y, ops[i].z).length() < 0.5:
			return
		if food == null or food.ops.size() != counts[i]:
			cuts._differ()
			return
		_add(food, ops[i])
