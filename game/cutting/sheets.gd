class_name Sheets
extends Node3D
## Big thin sheets of meat, the work of the long knife. While the blade goes down, the sheet already folds over; when it is through, it flips on to a
## stack beside the meat (shawarma/slices.gd), slaps down on it and is buried by the next one. The stack goes to the spit in both hands.
## The cut itself is one like all others, see cuts.gd. Friends are only told on which stack a sheet lands; everybody lets it fly there by themselves.
## What is roasted already is carved: its slices stay food and lie down on the board.

const THIN := 0.022              # thicker than this, and it is a piece, no sheet
const FOLD := 1.30               # radians its upper end has bent over when the blade is through
const TIME := 0.42               # seconds in the air
const HIGH := 0.115
const SPREAD := 0.056            # they don't lie exactly on top of each other: metres
const LEAVES := 3                # so many real sheets stay on top of a stack, side by side. The next one lands on the oldest, and that is a part of the stack then
const LAYER := 0.0035
const FAR := 0.85                # a stack so far away is another one's

class Leaf:
	extends MeshInstance3D
	var paint: ShaderMaterial
	var stack := -1
	var from := Transform3D()
	var out := Vector3.LEFT      # away from the meat, in the world
	var up := Vector3.UP
	var turn := 0.0
	var side := Vector3.ZERO     # where on the stack, from its middle
	var t := 0.0
	var wait := 0.0
	var fold := 0.0
	var half := 0.004
	var kind := ""
	var last := false            # nothing comes on top of it any more
	var landed := false
	var rank := 0                # how many real ones lie under it, -1: it is just being buried
	var y := 0.0


var kitchen: Kitchen
var cuts: Node
var _leaves: Array[Leaf] = []
var _due := {}                   # number of a stack -> sheets on their way to it


## the edge has just gone in: is that going to be a sheet? Which of the two halves, or -1. 0 lies on the side the blade's normal points to
static func thin_half(food: Food, dir: Vector3, d: float, tool: String) -> int:
	if tool != "long_knife" or food.on_body:
		return -1
	var span := food.lump.along(dir)
	if minf(span.y - d, d - span.x) > THIN:
		return -1
	return 0 if span.y - d < d - span.x else 1


## how much a sheet has given way when the blade is so deep in it: radians for every metre above the edge
static func bend(deep: float, above: float) -> float:
	return FOLD * smoothstep(0.05, 1.0, deep) / maxf(above, 0.02)


static func is_raw(food: Food) -> bool:
	var c: Variant = food.skin.material_override.get_shader_parameter("cooked")
	return c == null or float(c) < 0.15


## My long knife has just taken this off. `way`: the side of the cut that looks away from the meat, in the whole food
func off(food: Food, piece: Food, way: Vector3, up: Vector3, fold: float) -> void:
	if not Plugs.lines("cards").has("slices") or not is_raw(food) or not Slices.suits(food.kind):
		return
	var both: Array[Food] = [piece]
	var left := food.lump.along(way)
	if left.y - left.x < THIN * 0.6:                          # what is left is one more sheet
		both.append(food)
	for k in both.size():
		var s := _stack_for(food)
		var ids := PackedInt32Array([both[k].id, s.id])
		_flip(ids, way, up, fold if k == 0 else 0.0, 0.0 if k == 0 else 0.16, both.size() - k)
		if kitchen.linked() and kitchen.multiplayer.get_peers():
			_say_flip.rpc(ids, way, up, fold if k == 0 else 0.0, 0.0 if k == 0 else 0.16, both.size() - k, s.global_transform, food.kind)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_flip(ids: PackedInt32Array, way: Vector3, up: Vector3, fold: float, wait: float, left: int, at: Transform3D, kind: String) -> void:
	if ids.size() != 2 or not way.is_finite() or not up.is_finite() or not at.is_finite() or not kitchen.cooks.has(multiplayer.get_remote_sender_id()):
		return
	if kitchen.thing(ids[1]) == null and Foods.has(kind):
		Slices.from(kitchen, kind, 0.0, at, ids[1])
	_flip(ids, way, up, clampf(fold, 0.0, 2.0), clampf(wait, 0.0, 1.0), left)


func _flip(ids: PackedInt32Array, way: Vector3, up: Vector3, fold: float, wait: float, left: int) -> void:
	var piece := kitchen.thing(ids[0]) as Food
	var stack := kitchen.thing(ids[1]) as Slices
	if piece == null:
		return
	var l := Leaf.new()
	l.mesh = piece.skin.mesh
	l.paint = piece.skin.material_override
	l.material_override = l.paint
	l.from = piece.global_transform * piece.skin.transform
	l.out = piece.side_from_whole(way)
	l.up = piece.side_from_whole(up)
	l.stack = ids[1]
	l.kind = piece.kind
	l.fold = fold
	l.wait = wait
	l.last = left == 1
	var span := piece.lump.along(way)
	l.half = (span.y - span.x) * 0.5
	var tall := piece.lump.along(up)
	var mid := piece.lump.middle
	l.paint.set_shader_parameter("mark", Vector4())
	l.paint.set_shader_parameter("gape", 0.0)
	l.paint.set_shader_parameter("blade", Vector4(way.x, way.y, way.z, span.x))
	l.paint.set_shader_parameter("edge", Vector4(up.x, up.y, up.z, tall.x))
	l.paint.set_shader_parameter("across", Vector4(0, 0, 0, up.dot(mid)))
	l.set_meta("long", tall.y - tall.x)
	var n := int(_due.get(ids[1], 0)) + (stack.kinds.size() if stack else 0)
	var a := ids[1] * 1.7 + n * TAU / LEAVES + 0.3 * sin(n * 5.0)
	l.side = Vector3(cos(a), 0, sin(a)) * SPREAD * minf(1.0, 0.2 + n * 0.3)
	l.turn = 0.55 * sin(ids[1] + n * 2.1)
	_due[ids[1]] = int(_due.get(ids[1], 0)) + 1
	l.transform = l.from
	l.extra_cull_margin = 0.2
	add_child(l)
	_leaves.append(l)
	kitchen.remove_item(ids[0])


## The stack this meat's sheets go to: one that lies near and isn't full, or a new one
func _stack_for(food: Food) -> Slices:
	var kind := Slices.kind_of(food.kind)
	for it in kitchen.items:
		if it is Slices and it.holders.is_empty() and it.inside == null and not it.shelved and it.global_position.distance_to(food.global_position) < FAR:
			if it.kinds.size() + int(_due.get(it.id, 0)) < Slices.MOST and (it.kinds.is_empty() or it.kinds[-1] == kind):
				return it
	return Slices.from(kitchen, food.kind, 0.0, _room(food), kitchen.new_id())


## the nearest free place on the table for a new stack: behind the meat if it can be, where you see it and no arm is in the way
func _room(food: Food) -> Transform3D:
	var c := food.global_position
	var table := kitchen.table_at(Vector2(c.x, c.z))
	var cook := kitchen.my_cook()
	var ahead := cook.facing() * Vector3(0, 0, -1) if cook else Vector3(0, 0, 1)
	var best := Vector3(c.x, table.top, c.z) + ahead * 0.35
	var least := INF
	var shape := CylinderShape3D.new()
	shape.radius = 0.137
	shape.height = 0.12
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1 | Item.LAYER
	var space := kitchen.get_world_3d().direct_space_state
	var spots: Array = []
	for i in range(-13, 14):
		for k in range(-13, 14):
			var p := c + Vector3(i, 0, k) * 0.05
			if table.nearest(Vector2(p.x, p.z), 0.12).distance_to(Vector2(p.x, p.z)) > 0.001:
				continue
			var to := Vector3(p.x - c.x, 0, p.z - c.z)
			spots.append([to.length() - 0.10 * to.normalized().dot(ahead), Vector3(p.x, table.top, p.z)])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for s: Array in spots:
		if s[0] >= least:
			break
		q.transform = Transform3D(Basis(), (s[1] as Vector3) + Vector3.UP * 0.065)
		if space.intersect_shape(q, 1).is_empty():
			best = s[1]
			least = s[0]
	return Transform3D(Basis(), best + Vector3.UP * 0.001)


func _process(dt: float) -> void:
	_leaves = _leaves.filter(func(l: Variant) -> bool: return is_instance_valid(l) and not (l as Leaf).is_queued_for_deletion())      # a stack takes the ones on it along
	for l: Leaf in _leaves.duplicate():
		var s := kitchen.thing(l.stack) as Slices
		if s == null:                                           # the stack is gone: pressed on, or fallen in the grass
			_drop(l)
		elif l.landed:
			_lie(l, s, dt)
		elif l.wait > 0.0:
			l.wait -= dt
		else:
			_fly(l, s, dt)
	for it: Slices in kitchen.every(Slices):                  # the first few sheets are smaller than a whole stack is wide
		if it._shown < 6.0 and it.kinds.size() < 8:
			var w := lerpf(0.66, 1.0, smoothstep(0.0, 5.0, it._shown))
			it.skin.basis = Basis(Vector3(w, 0, 0), Vector3(0, 0, -w), Vector3(0, 1, 0))


func _fly(l: Leaf, s: Slices, dt: float) -> void:
	l.t = minf(1.0, l.t + dt / TIME)
	var e := l.t
	var at := s.global_transform * (l.side + Vector3.UP * (s._shown * Roll.THICK + l.half))
	var tip := Basis(l.up.cross(l.out).normalized(), PI * 0.5 * smoothstep(0.0, 0.62, e))      # its top falls away from the meat, the fresh side comes up
	var over := Basis(Vector3.UP, l.turn * smoothstep(0.1, 1.0, e))
	var go := smoothstep(0.06, 1.0, e)
	var p := l.from.origin.lerp(at, go)
	p.y = lerpf(l.from.origin.y, at.y, smoothstep(0.35, 1.0, e)) + HIGH * 4.0 * go * (1.0 - go)
	l.global_transform = Transform3D(over * tip * l.from.basis, p)
	var long: float = l.get_meta("long")
	l.paint.set_shader_parameter("limp", l.fold / long * (1.0 - smoothstep(0.0, 0.40, e)))
	# first it hangs over the blade, then its ends come after its middle
	var hang := lerpf(1.0, -1.0, smoothstep(0.30, 0.72, e)) * smoothstep(0.0, 0.30, e)
	l.paint.set_shader_parameter("hang", hang * 1.05 / long)
	if l.t >= 1.0:
		_land(l, s)


func _land(l: Leaf, s: Slices) -> void:
	l.landed = true
	l.t = 0.0
	l.reparent(s)
	_due[l.stack] = maxi(0, int(_due.get(l.stack, 1)) - 1)
	s.add(Slices.GRAMS, l.kind)
	Sfx.play("slap", l.global_position, 0.55, 1.12 - 0.02 * s.kinds.size())
	var on := _leaves.filter(func(o: Leaf) -> bool: return o.stack == l.stack and o.landed)
	l.rank = mini(on.size() - 1, LEAVES)
	l.y = l.rank * LAYER
	if on.size() > LEAVES:
		on[0].rank = -1
		for k in range(1, on.size()):
			on[k].rank = k - 1


## the ends slap down after the middle, and it rides on top of the stack
func _lie(l: Leaf, s: Slices, dt: float) -> void:
	l.t += dt
	var long: float = l.get_meta("long")
	l.paint.set_shader_parameter("hang", -1.05 / long * maxf(0.0, 1.0 - l.t / 0.10))
	l.y = lerpf(l.y, l.rank * LAYER - (0.010 if l.rank < 0 else 0.0), 1.0 - exp(-dt * 14.0))
	l.position.y = s._shown * Roll.THICK + l.half * 0.45 + l.y
	if l.rank < 0 and l.y < -LAYER * 2.0:
		_drop(l)


func _drop(l: Leaf) -> void:
	_leaves.erase(l)
	if not l.landed:
		_due[l.stack] = maxi(0, int(_due.get(l.stack, 1)) - 1)
	l.queue_free()


## sheets that are still in the air or on a stack
func flying() -> int:
	return _leaves.filter(func(l: Leaf) -> bool: return not l.landed).size()
