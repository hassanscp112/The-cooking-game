class_name PanStore
extends Node3D
## What never runs out beside the pan: eggs in their nest, butter in its pot. The model is only for the eye; what lies on top is real.
## Take it and after a moment the next one is there. Put a whole one back and it is part of the heap again.
## Like the crates of the pantry, for things that are no food to cut. The host decides when a new one comes and what number it has.
##
## On a journey they run out like everything else (Stock.counts): then this is a crate of the pantry, which counts it, tells friends, saves it and gets what
## somebody brings home. One sees how much there is: every egg lies there, and the butter sinks in its pot.

const FIRST := 37000
const LAST := 37999
const SOON := 0.35
const RISES := 0.40
const ROUND := {egg = 0.108, dihn = 0.044}                   # how wide it is then
const SPOONS := 10                                           # so many are in a full pot of butter
const LOW := 0.020                                           # the top of the butter, when only the last one is left
const HIGH := 0.0435

var kitchen: Kitchen
var kind := ""
var number := 0                  # the first of my hundred numbers
var top: Array[Transform3D] = [] # where the real ones lie, in here
var crate: Pantry.Crate
var _next := 0
var _in: Array[Transform3D] = []  # the same, seen from the crate


func setup(k: Kitchen, what: String, model: String, at: Transform3D, places: Array, half: Vector3, n: int) -> void:
	kitchen = k
	kind = what
	name = "Store_" + what
	number = FIRST + n * 200
	_next = number
	crate = Nest.new()
	crate.kitchen = k
	crate.kind = what
	crate.half = half
	crate.collision_layer = 1
	crate.collision_mask = 0
	crate.transform = at
	add_child(crate)
	_model = model
	_whole = half
	_look = _part(model)
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = half.x
	s.height = half.y * 2.0
	c.shape = s
	c.position.y = half.y
	crate.add_child(c)
	_solid = c
	for p: Transform3D in places:
		crate.places.append(at * p)
		_in.append(p)
		crate.ids.append(-1)
		crate.gone.append(0.0)
	_ends = crate.places.duplicate()
	if _runs_out():
		_counts(true)
		return
	for i in places.size():
		_put(i, _next, false)
		_next += 1


var _model := ""
var _whole := Vector3.ZERO
var _look: MeshInstance3D
var _solid: CollisionShape3D
var _ends: Array[Transform3D] = []


func _part(model: String) -> MeshInstance3D:
	var m := Paint.part("res://pan/pan.glb", model)
	m.material_override = Paint.mat("res://pan/pan.png", 0.0)
	crate.add_child(m)
	return m


# ------------------------------------------------------------ on a journey it is counted

## the crate, and in the butter's pot what is left of it
class Nest:
	extends Pantry.Crate
	var butter: MeshInstance3D

	func settle() -> void:
		super()
		if butter:
			butter.visible = left > 1
			butter.position.y = PanStore.level(left)
			butter.scale = Vector3.ONE * lerpf(0.86, 1.0, smoothstep(PanStore.LOW, PanStore.HIGH, butter.position.y))


static func level(n: int) -> float:
	return lerpf(LOW, HIGH, clampf((n - 1.0) / (SPOONS - 1.0), 0.0, 1.0))


func _pantry() -> Pantry:
	return kitchen.get_node_or_null("Pantry") as Pantry


func _runs_out() -> bool:
	return Stock.counts and Worth.comes_again(kind) and _pantry() != null


## from now on, or not any more: another game has begun. `full`: new things are full, and what was told or saved is counted afterwards
func _counts(on: bool) -> void:
	crate.counted = on
	_look.queue_free()
	for n: Node in [crate.ground, _heap, (crate as Nest).butter]:
		if n:
			n.queue_free()
	_heap = null
	(crate as Nest).butter = null
	crate.ground = null
	for i in crate.ids.size():
		var it := kitchen.thing(crate.ids[i])
		if it and it.shelved:
			kitchen.remove_item(it.id)
		crate.ids[i] = -1
	var wide: float = ROUND[kind] if on else _whole.x
	crate.half = Vector3(wide, _whole.y, wide)
	(_solid.shape as CylinderShape3D).radius = wide
	if not on:
		crate.heap = null
		_pantry().others.erase(crate)
		_look = _part(_model)
		moved()
		return
	_look = _part("Egg_Dish" if kind == "egg" else "Pot_Open")
	crate.heap = _eggs() if kind == "egg" else _spoons()
	crate.painted = MultiMesh.new()
	crate.painted.transform_format = MultiMesh.TRANSFORM_3D
	crate.painted.mesh = Paint.part("res://pan/pan.glb", "Egg").mesh
	crate.painted.instance_count = crate.heap.size()
	crate.painted.visible_instance_count = 0
	if kind == "egg":
		_heap = MultiMeshInstance3D.new()
		_heap.multimesh = crate.painted
		_heap.material_override = Paint.mat("res://pan/pan.png", 0.0)
		crate.add_child(_heap)
	else:
		(crate as Nest).butter = _part("Butter_In")
	crate.ground = CollisionShape3D.new()
	crate.ground.shape = BoxShape3D.new()
	(crate.ground.shape as BoxShape3D).size = Vector3(1.15, 0.0, 1.15) * wide
	crate.add_child(crate.ground)
	crate.left = crate.heap.size()
	crate.settle()
	_pantry().joins(crate)                                   # from here on the host's pantry looks after it


var _heap: MultiMeshInstance3D


func _exit_tree() -> void:
	if kitchen and _pantry():
		_pantry().others.erase(crate)


## Twelve, as somebody lays them in with care: one in the middle and six around it, their blunt ends up on the straw, four in the hollows between, one on top
static func _eggs() -> CrateHeap:
	var h := CrateHeap.new()
	h.high.append(0.018)
	var lay := func(a: float, r: float, y: float, tip: float, roll: float) -> void:
		h.at.append(Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, tip) * Basis(Vector3.BACK, roll), Vector3(-sin(a) * r, y, -cos(a) * r)))
		h.under.append(1 << 20)
		h.high.append(maxf(h.high[-1], y))
	lay.call(0.4, 0.0, 0.0465, 1.35, 0.0)
	for i: int in [0, 3, 1, 4, 2, 5]:
		lay.call(TAU * i / 6.0 + 0.2, 0.0615, 0.0490 + 0.0012 * (i % 3), 0.20 + 0.05 * (i % 2), i * 1.3)
	for i: int in [0, 2, 1, 3]:
		lay.call(TAU * i / 4.0 + 0.55, 0.0385, 0.0905 + 0.0010 * i, 0.06, i * 0.9)
	lay.call(0.9, 0.004, 0.1310, 0.05, 0.3)
	return h


static func _spoons() -> CrateHeap:
	var h := CrateHeap.new()
	h.high.append(0.020)
	for n in range(1, SPOONS + 1):
		h.at.append(Transform3D(Basis.from_euler(Vector3(0.22, 0.7 + 1.9 * (n - SPOONS), 0.10)), Vector3(-0.006, level(n) - 0.0045, -0.004)))
		h.under.append(0)                                    # nobody sees those under it: they are the butter
		h.high.append(level(n))
	return h


## its crate stands somewhere else now
func moved() -> void:
	if crate.counted:
		crate.settle()
		return
	for i in crate.places.size():
		crate.places[i] = crate.global_transform * _in[i]


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


func _physics_process(dt: float) -> void:
	if Engine.get_physics_frames() % 15 == 0 and crate.counted != _runs_out():
		_counts(not crate.counted)
		if not crate.counted and kitchen.host():
			return                                           # the next ones come up in a moment
	if not kitchen.host():
		return
	for i in crate.ids.size() if not crate.counted else 0:
		var it := kitchen.thing(crate.ids[i])
		if it and it.shelved:
			crate.gone[i] = 0.0
			continue
		crate.gone[i] += dt
		if crate.gone[i] > SOON:
			crate.gone[i] = 0.0
			for k in 200:
				_next = number + (_next - number + 1) % 200
				if not kitchen.by_id.has(_next):
					break
			_say(i, _next)
			if _friends():
				_say.rpc(i, _next)
	if Engine.get_physics_frames() % 4 == 0:
		for it: Item in kitchen.of(kind):                      # laid back: it goes down into the heap before it can roll off
			if not it.shelved and it.holders.is_empty() and it.inside == null and it.carrier == null and not it.afloat \
					and it.linear_velocity.length() < 1.3 and not it.get("cracked") and crate.over(it.global_position) and crate.to_local(it.global_position).y < (0.22 if crate.counted else 0.13) \
					and crate.room() > 0:
				if crate.counted:
					if Pantry.whole(it):
						_pantry().gets(kind, 1)
					else:
						continue
				kitchen.vanish(it, true)
				return


@rpc("authority", "reliable", "call_remote", 4)
func _say(i: int, id: int) -> void:
	if i >= 0 and i < crate.places.size() and kitchen.thing(id) == null:
		_put(i, id, true)


func _put(i: int, id: int, rises: bool) -> void:
	var it := kitchen.make(kind, id, crate.places[i])
	it.shelve(true)
	crate.ids[i] = id
	if rises:
		it.skin.position = it.global_basis.inverse() * Vector3.DOWN * 0.030
		it.create_tween().tween_property(it.skin, "position", Vector3.ZERO, RISES).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## the friend who comes later: these are the ones on top
func pack() -> Array:
	return crate.ids.duplicate() if not crate.counted else [crate.ids[0], crate.left]


func unpack(ids: Array) -> void:
	if crate.counted != _runs_out():
		_counts(not crate.counted)
	if crate.counted:
		if ids.size() == 2:
			crate.left = clampi(int(ids[1]), 0, crate.heap.size())
			crate.ids[0] = int(ids[0]) if crate.left else -1
			crate.settle()
			var on_top := kitchen.thing(crate.ids[0])
			if on_top and on_top.holders.is_empty():
				on_top.shelve(true)
				crate.settle()
		return
	for i in mini(ids.size(), crate.ids.size()):
		crate.ids[i] = int(ids[i])
		var it := kitchen.thing(crate.ids[i])
		if it and it.holders.is_empty() and it.global_position.distance_to(crate.places[i].origin) < 0.02:
			it.shelve(true)


func tidy() -> void:
	if crate.counted:                                        # the pantry does it
		return
	for it in kitchen.items.duplicate():
		if it.id >= number and it.id < number + 200 and not it.shelved and it.holders.is_empty() and it.inside == null:
			kitchen.vanish(it, true)
