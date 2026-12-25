class_name Boning
extends Node
## Takes the bone out of a leg. The knife runs along it, and behind the blade the meat rolls open to both sides, until it lies there
## with its inside up and the bare bone between the halves. From then on the halves are pieces like any other.
##
## While it opens, the leg is still one thing: what you see are two halves that the shader winds open (`rolls`) and the bone. How far
## it is, everybody hears a few times a second; the last word, reliably, is the numbers of the new pieces.

const QUARTER := PI / 2
const ASIDE := 0.056              # metres each half rolls to its side
const SOFT := 0.075               # so long behind the blade a half is still on its way
const SAY := 0.07                 # seconds between two words to the others
const STILL := 1.0                # and if nothing changes
const GONE := 3.0                 # nobody has said anything for so long: it closes again

var kitchen: Kitchen
var cuts: Node
var _open := {}                   # number of a leg -> Open
static var _halves := {}          # kind -> [the half towards +x, the other one]


class Open:
	var food: Food
	var way := 0.0                # shown, 0 closed .. 1 open
	var goal := 0.0
	var parts: Array[MeshInstance3D] = []
	var said := 0.0
	var quiet := 0.0              # seconds since anybody went on with it


## can the bone be taken out of this one? Only while it is whole
func can(food: Food) -> bool:
	return food != null and food.traits.has("off_bone") and food.lump == Foods.whole(food.kind) and food.form == Basis() and food.ops.is_empty() and food.on_body == null


## how far it is open by now
func way_of(food: Food) -> float:
	return _open[food.id].goal if _open.has(food.id) else 0.0


static func halves(kind: String) -> Array:
	if not _halves.has(kind):
		var q := Foods.body(kind, Foods.ALL[kind].off_bone.meat).cut(Vector3.RIGHT, 0.0)
		_halves[kind] = [q.over, q.under]
	return _halves[kind]


## where a half lies in the leg when it has rolled open. `side`: 1 for the one towards +x
static func rolled(kind: String, side: float) -> Transform3D:
	var line: Array = Foods.ALL[kind].bone
	var b := Basis(((line[1] as Vector3) - line[0]).normalized(), -side * QUARTER)
	return Transform3D(b, (line[0] as Vector3) - b * (line[0] as Vector3) + Vector3.RIGHT * side * ASIDE)


## and the bone, `t` from how it grew to how it lies on the board
static func bared(kind: String, t: float) -> Transform3D:
	var at: Transform3D = Foods.ALL[kind].off_bone.at
	return at.interpolate_with(Transform3D(Basis(), Vector3(0, 0.0004, at.origin.z)), t)


# ---------------------------------------------------------------- while it opens

## this much of it is open now, 0..1. It never closes again by this
func open(food: Food, way: float) -> void:
	if not can(food):
		return
	var o := _begin(food)
	var more := way > o.goal
	o.goal = maxf(o.goal, way)
	o.way = o.goal
	_show(o)
	if kitchen.linked() and kitchen.multiplayer.get_peers() and Time.get_ticks_msec() / 1000.0 - o.said > (SAY if more else STILL):
		o.said = Time.get_ticks_msec() / 1000.0
		_hear_open.rpc(food.id, o.goal)


@rpc("any_peer", "unreliable_ordered", "call_remote", 4)
func _hear_open(id: int, way: float) -> void:
	var food := kitchen.thing(id) as Food
	if is_finite(way) and can(food) and kitchen.cooks.has(multiplayer.get_remote_sender_id()):
		var o := _begin(food)
		o.goal = clampf(maxf(o.goal, way), 0.0, 1.0)


func _begin(food: Food) -> Open:
	if _open.has(food.id):
		_open[food.id].quiet = 0.0
		return _open[food.id]
	var o := Open.new()
	o.food = food
	_open[food.id] = o
	var line: Array = food.traits.bone
	var lean: Vector3 = ((line[1] as Vector3) - line[0]).normalized()
	for k in 2:
		var l: Lump = halves(food.kind)[k]
		var m := MeshInstance3D.new()
		m.mesh = l.to_mesh(Vector3.ZERO)
		var paint: ShaderMaterial = food._paint.duplicate()
		paint.set_shader_parameter("rolls", -QUARTER if k == 0 else QUARTER)
		paint.set_shader_parameter("roll_on", line[0])
		paint.set_shader_parameter("roll_way", lean)
		paint.set_shader_parameter("roll_far", Vector2(ASIDE, SOFT))
		m.material_override = paint
		m.extra_cull_margin = ASIDE
		food.add_child(m)
		o.parts.append(m)
	var bone := MeshInstance3D.new()
	bone.mesh = Foods.whole(food.traits.off_bone.bone).to_mesh(Vector3.ZERO)
	bone.material_override = Foods.look(food.traits.off_bone.bone)
	bone.material_override.set_shader_parameter("cooked", food._paint.get_shader_parameter("cooked"))
	food.add_child(bone)
	o.parts.append(bone)
	food.skin.visible = false
	return o


func _show(o: Open) -> void:
	var s := _span(o.food.kind)
	for k in 2:
		o.parts[k].material_override.set_shader_parameter("roll_at", lerpf(s.y, s.x - SOFT, o.way))
	o.parts[2].transform = bared(o.food.kind, smoothstep(0.62, 1.0, o.way))


## from where to where along Z there is meat
static func _span(kind: String) -> Vector2:
	return (halves(kind)[0] as Lump).along(Vector3.BACK)


## where the blade is on the bone. It begins at the thin end
static func blade_at(kind: String, way: float) -> Vector3:
	var line: Array = Foods.ALL[kind].bone
	var s := _span(kind)
	var z := maxf(lerpf(s.y, s.x - SOFT, way), s.x)
	return (line[0] as Vector3).lerp(line[1], (z - line[0].z) / (line[1].z - line[0].z))


func _close(id: int) -> void:
	var o: Open = _open.get(id)
	_open.erase(id)
	if o == null:
		return
	for m in o.parts:
		if is_instance_valid(m):
			m.queue_free()
	if is_instance_valid(o.food):
		o.food.skin.visible = true


func _process(dt: float) -> void:
	for id: int in _open.keys():
		var o: Open = _open[id]
		if not is_instance_valid(o.food) or not can(o.food):
			_close(id)
			continue
		if o.way < o.goal:                                     # a friend does it: their words come in steps
			o.way = minf(o.goal, lerpf(o.way, o.goal, 1.0 - exp(-14.0 * dt)) + 0.002)
			_show(o)
		o.quiet += dt
		if o.quiet > GONE:                                     # whoever began it is gone
			_close(id)


# ---------------------------------------------------------------- the last word

## it is open: two halves of meat and a bone from now on, for everybody
func finish(food: Food) -> void:
	if not can(food):
		return
	var ids := PackedInt32Array([kitchen.new_id(), kitchen.new_id()])
	apart(food, ids, kitchen.me())
	if kitchen.linked() and kitchen.multiplayer.get_peers():
		_hear_done.rpc(food.id, ids)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_done(id: int, ids: PackedInt32Array) -> void:
	var who := multiplayer.get_remote_sender_id()
	if not kitchen.cooks.has(who) or ids.size() != 2:
		return
	var food := kitchen.thing(id) as Food
	if not can(food) or kitchen.thing(ids[0]) or kitchen.thing(ids[1]) or ids[0] == ids[1]:
		cuts._differ()
		return
	apart(food, ids, who)


## the same on every device, also for a friend who comes later: ids are the numbers of the second half and of the bone
func apart(food: Food, ids: PackedInt32Array, who: int) -> void:
	_close(food.id)
	var kind := food.kind
	var at := food.global_transform
	var two := halves(kind)
	var small: String = food.traits.off_bone.bone
	cuts._story.append([food.id, ids, 0.0, ids[0], true, food.root, kind, "bone"])
	cuts._numbers[ids[0]] = true
	cuts._numbers[ids[1]] = true
	var other: Food = cuts._sprout(food, two[0], ids[0], who)
	cuts._story[-1][3] = ids[1]
	var bone: Food = cuts._sprout(food, Foods.whole(small), ids[1], who, small)
	bone.reshape(bone.lump, Vector3.ZERO)
	food.cuts += 1
	food.reshape(two[1], (two[1] as Lump).middle)
	_lay(other, at * rolled(kind, 1.0) * Transform3D(Basis(), (two[0] as Lump).middle))
	_lay(food, at * rolled(kind, -1.0) * Transform3D(Basis(), (two[1] as Lump).middle))
	_lay(bone, at * bared(kind, 1.0))


func _lay(piece: Food, at: Transform3D) -> void:
	piece.global_transform = at
	piece.hear(at, Vector3.ZERO)
	piece.reset_physics_interpolation()
	piece.linear_velocity = Vector3.ZERO
	piece.angular_velocity = Vector3.ZERO
	piece.sleeping = false
