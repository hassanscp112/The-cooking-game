class_name Woods
extends Acts
## Firewood in the camp: the block with its axe, the stacks, every log and what comes off it.
##
## Playing together: whoever strikes decides, and tells the others "this piece, this line, these two new numbers, this is where they go".
## Everybody splits their own copy the same way. A stack or an armful is a list of shapes; only its changes are told.

const AXE := 39500                           # numbers of the tools, the same for everybody; nobody else gives these away
const SAW := 39502
const LONG_SAW := 39503
const BARROW := 39520
const PARKED := [-7.55, 7.72, 82.0]           # where the wheelbarrow stands on the first morning: x and z of its wheel, turned by degrees
const TRUNKS := [[19.5, -3.4, 50.0], [21.3, -13.0, 50.0], [24.9, 0.5, 20.0]]      # where the storm leaves young trees: x, z, turned by degrees
const LEAST := 0.095                         # what is thicker than this stays on the block for the next stroke, metres
const TALL := 0.332                          # the block's top over the ground
const ROUND := 0.262
const ROUNDS := Vector3(-1.05, -0.50, 125)    # the round logs lie so far from the block: x, z, turned by degrees

var block := StaticBody3D.new()
var block_top := Transform3D()               # the middle of its top, in the world
var stacks: Array[WoodStack] = []
var chips := Chips.new()
var dust := Sawdust.new()
var twigs := Twigs.new()
var trunks: Array[Trunk] = []
var tugs := {}                               # number of a long saw -> how much a friend pulls at its other end
var _air: Array[Dictionary] = []             # wood that flies from hand to stack or fire and back, only for the eye. Where it lands has add(), has_place(), place() and landed()
var _ready_split := {}                       # what the next stroke will do, worked out while the axe is still coming down


## x, z, turned by degrees: the plan of the camp kitchen says it, see core/places.gd
static func spot(what: String) -> Array:
	var g: Dictionary = Places.GROUND["split_wood" if what == "stack" else "chopping"]
	if what == "rounds":
		return [g.at.x + ROUNDS.x, g.at.y + ROUNDS.y, ROUNDS.z]
	return [g.at.x, g.at.y, g.turn + (90.0 if what == "stack" else 0.0)]      # a stack is wide along Z, the plan's room along X


func _ready() -> void:
	Timber._hum(0.0, 0.0)
	for n in kitchen.get_parent().get_children():            # wood in the forest stands in the forest's own air
		if n is Clearing:
			for m: ShaderMaterial in [WoodPiece.paint(), Barrow.paint(), Trunk.leaves(), Trunk.shade()]:
				n.night.lit(m)
	bring_sounds("res://wood/sound/")
	add_child(chips)
	add_child(dust)
	twigs.kitchen = kitchen
	add_child(twigs)
	_blow_down()
	var s := spot("block")
	block.name = "Block"
	block.collision_layer = 1
	block.collision_mask = 0
	block.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(s[2])), Vector3(s[0], Clearing.high(Vector2(s[0], s[1])), s[1]))
	var skin := Paint.part("res://wood/wood.glb", "Block")
	skin.material_override = WoodPiece.paint()
	block.add_child(skin)
	var can := CylinderShape3D.new()
	can.radius = ROUND
	can.height = TALL + 0.2
	var c := CollisionShape3D.new()
	c.shape = can
	c.position.y = TALL - can.height * 0.5
	block.add_child(c)
	add_child(block)
	block_top = block.transform * Transform3D(Basis(), Vector3(0, TALL, 0))
	kitchen.blocks.append(Vector3(s[0], s[1], ROUND + 0.20))
	for what: String in ["rounds", "stack"]:
		var p := spot(what)
		var k := WoodStack.new()
		k.what = what
		k.number = stacks.size()
		k.wide = 0.62 if what == "rounds" else 0.90
		k.most = 9 if what == "rounds" else 44
		k.kitchen = kitchen
		k.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(p[2])), Vector3(p[0], Clearing.high(Vector2(p[0], p[1])) + 0.01, p[1]))
		add_child(k)
		stacks.append(k)
		kitchen.blocks.append(Vector3(p[0], p[1], 0.52))
	kitchen.make("axe", AXE, _stuck_at(block_top.origin + Vector3(0.05, 0, 0.02), 0.6))
	(kitchen.thing(AXE) as WoodTool).stick(kitchen.thing(AXE).home)
	_stock()
	for number: int in [SAW, LONG_SAW, BARROW]:
		lay(number)
	_new_day.call_deferred()


## Saws and wheelbarrow at their places, unless they are there already: a new cart gets them later, see evening/kits.gd
func lay(number: int) -> void:
	if kitchen.thing(number):
		return
	if number == BARROW:
		kitchen.make("barrow", BARROW, parked()).settle()
		return
	var kind := "saw" if number == SAW else "long_saw"       # they wait at a trunk
	kitchen.make(kind, number, saw_on(trunks[0 if number == SAW else 1], kind))
	(kitchen.thing(number) as WoodTool).stick(kitchen.thing(number).home)


static func parked() -> Transform3D:
	var bw := Vector2(PARKED[0], PARKED[1])
	var bb := Basis(Vector3.UP, deg_to_rad(PARKED[2]))
	return Barrow.resting(Transform3D(bb, Vector3(bw.x, 0, bw.y) + bb * Barrow.HANDS))


## What a hand aims at that wants wood out of a heap: the heap as a thing. It is in no list and never moves by itself
static func knob(of: Node, looks: MeshInstance3D) -> Item:
	var k := Item.new()
	k.kitchen = of.kitchen
	k.kind = "wood"
	k.card = Cards.all.wood
	k.skin = looks
	k.collision_layer = 0
	k.collision_mask = 0
	k.freeze = true
	k.shelved = true
	return k


## a heap of wood by its number: a stack, or the barrow
func pile(k: int) -> Node3D:
	if k >= 0 and k < stacks.size():
		return stacks[k]
	return kitchen.thing(k) as Barrow


func barrows() -> Array[Barrow]:
	var out: Array[Barrow] = []
	out.assign(kitchen.every(Barrow))
	return out


## the day is a part of its own
func _new_day() -> void:
	var d := kitchen.get_node_or_null("Day")
	if d and d.has_signal("dawned") and not d.dawned.is_connected(dawned):
		d.dawned.connect(dawned)


## a new morning: new sticks in the forest, and new trees on the stumps
func dawned(number: int) -> void:
	twigs.grow(number)
	dust.clear()
	for t in trunks:
		t.fresh(number)


func _blow_down() -> void:
	for e: Array in TRUNKS:
		var way := Vector2.from_angle(deg_to_rad(e[2]))
		var p := Vector2(e[0], e[1])
		var a := Clearing.high(p - way * Trunk.STUMPS)
		var b := Clearing.high(p + way * Trunk.STUMPS)
		var x := Vector3(way.x * Trunk.STUMPS * 2.0, b - a, way.y * Trunk.STUMPS * 2.0).normalized()
		var z := x.cross(Vector3.UP).normalized()
		var t := Trunk.new()
		t.kitchen = kitchen
		t.number = trunks.size()
		t.log = 5000 + t.number * 17
		t.thick = [0.100, 0.094, 0.104][t.number]
		t.transform = Transform3D(Basis(x, z.cross(x), z), Vector3(p.x, (a + b) * 0.5 + Trunk.RISE + t.thick * 0.94, p.y))
		trunks.append(t)
		add_child(t)


## what is there on the first morning
func _stock() -> void:
	for i in 6:
		stacks[0].add(Timber.whole(100 + i, [0.093, 0.082, 0.099, 0.078, 0.088, 0.106][i], 0.32))
	for i in 10:
		var t := Timber.whole(200 + i / 4, 0.088, 0.32)
		for n in 2:
			var side := t.best_split()
			t = t.split(side, side.dot(t.middle()), 1 + n)[(i >> n) & 1]
		stacks[1].add(t)
	for s in stacks:
		s.is_fresh()


## the axe with its edge in the block
func _stuck_at(p: Vector3, yaw: float) -> Transform3D:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.42)
	return Transform3D(b, p - b * Vector3(0, -0.150, 0.050) + Vector3.DOWN * 0.032)


# ---------------------------------------------------------------- asking

func pieces() -> Array[WoodPiece]:
	var out: Array[WoodPiece] = []
	for it in kitchen.items:
		if it is WoodPiece:
			out.append(it)
	return out


func standing() -> Array[WoodPiece]:
	return pieces().filter(func(w: WoodPiece) -> bool: return w.stands)


func on_block(p: Vector3) -> bool:
	return Vector2(p.x - block_top.origin.x, p.z - block_top.origin.z).length() < ROUND + 0.05


## lies about, nobody has it
static func loose(it: Item) -> bool:
	return it is WoodPiece and not it.stands and it.holders.is_empty() and it.inside == null and it.carrier == null


func _new_piece(t: Timber, id: int, at: Transform3D, who: int, ready_mesh: Mesh = null) -> WoodPiece:
	var w := WoodPiece.new()
	w.shape = t
	w.setup("wood", id, at, kitchen)
	if ready_mesh:
		w.skin.mesh = ready_mesh
	kitchen.add_item(w)
	w.set_boss(who)
	w.reset_physics_interpolation()
	return w


# ---------------------------------------------------------------- the axe

## The axe is on its way down and will go in here: the sums are done meanwhile, on another core
func prepare(w: WoodPiece, side: Vector2, d: float) -> void:
	_finish_task()
	var r := {of = w.shape, side = side, d = d, ids = [kitchen.new_id(), kitchen.new_id()], parts = [], arrays = []}
	r.task = WorkerThreadPool.add_task(_work_out.bind(r), true, "split")
	_ready_split = r


static func _work_out(r: Dictionary) -> void:
	var p: Array[Timber] = r.of.split(r.side, r.d, r.ids[0])
	for t in p:
		r.arrays.append(t.arrays(t.middle()))
	r.parts = p


func _finish_task() -> void:
	if _ready_split.has("task"):
		WorkerThreadPool.wait_for_task_completion(_ready_split.task)
		_ready_split.erase("task")


func _exit_tree() -> void:
	_finish_task()


## how hard a piece is to split along here, 0..1.3: across the whole log is hard, a quarter is easy, and some logs have knots
static func need(w: WoodPiece, side: Vector2) -> float:
	var s := w.shape.span(side.orthogonal())
	var knots := 0.22 if w.shape.log % 6 == 5 else 0.05 * sin(w.shape.log * 1.9)
	return clampf(0.30 + (s.y - s.x) / 0.19 * 0.50, 0.3, 0.92) + knots


## The stroke has arrived. Gives back what came of it: "split", "crack" (it opens a little, once more and it goes) or "glance"
func strike(w: WoodPiece, side: Vector2, d: float, power: float, way: Vector3) -> String:
	if w.gape > 0.0 and absf(side.dot(Vector2(w.crack.x, w.crack.y))) > 0.75:      # into the same crack again
		side = Vector2(w.crack.x, w.crack.y)
		d = w.crack.z
		power += 0.35 + 0.4 * w.gape
	var hard := need(w, side)
	if power < hard:
		act("crack", [w.id, side, d, clampf(power / hard, 0.3, 0.9), way])
		return "crack"
	var r := _ready_split
	if r.is_empty() or r.of != w.shape or not r.side.is_equal_approx(side) or not is_equal_approx(r.d, d):
		prepare(w, side, d)
		r = _ready_split
	_finish_task()
	if r.parts.size() < 2:
		act("glance", [w.id, way])
		return "glance"
	act("split", [w.id, side, d, r.ids, _plan(w, side, r.parts, power - hard, way)])
	return "split"


## Where the two halves go: big ones stay on the block and turn, so that the next stroke goes through their middle; small ones fly
func _plan(w: WoodPiece, side: Vector2, parts: Array, spare: float, way: Vector3) -> Array:
	var at := w.global_transform
	var across := at.basis * Vector3(side.x, 0, side.y)
	var top := block_top.origin
	var plan := []
	var stay := [parts[0].slim() > LEAST, parts[1].slim() > LEAST]
	for k in 2:
		var t: Timber = parts[k]
		var m := t.middle() - w.mid
		var here := Transform3D(at.basis, at * Vector3(m.x, 0, m.y))
		var out := across * (1.0 if k == 0 else -1.0)
		if stay[k] and w.stands:
			var best := t.best_split()
			var now := at.basis * Vector3(best.x, 0, best.y)
			var want := way.cross(Vector3.UP).normalized()
			if now.dot(want) < 0.0:
				want = -want
			var b := Basis(Vector3.UP, now.signed_angle_to(want, Vector3.UP)) * at.basis
			var s := t.span(best)
			var far := (s.y - s.x) * 0.5 + 0.007 if stay[1 - k] else 0.0
			var p := top + out * far
			if standing().size() > 1:                           # others stand there too: it only makes a little room
				p = here.origin + out * 0.03
			plan.append([true, Transform3D(b.orthonormalized(), Vector3(p.x, top.y + t.half, p.z)), Vector3.ZERO, Vector3.ZERO])
		else:
			var away := here.origin - top
			away.y = 0.0
			var v := out * (0.75 + 0.9 * spare) + away.normalized() * (0.55 if w.stands else 0.1) + Vector3.UP * (1.15 + 0.7 * spare)
			plan.append([false, here, v, Vector3.UP.cross(out) * randf_range(2.5, 5.0) + Vector3(randf_range(-1, 1), randf_range(-2, 2), randf_range(-1, 1))])
	return plan


func _may_split(_who: int, id: int, _side: Vector2, _d: float, ids: Array, plan: Array) -> bool:
	return kitchen.thing(id) is WoodPiece and ids.size() == 2 and plan.size() == 2


func _do_split(who: int, id: int, side: Vector2, d: float, ids: Array, plan: Array) -> void:
	var w := kitchen.thing(id) as WoodPiece
	if w == null:
		return
	var parts: Array[Timber] = []
	var meshes := [null, null]
	if who == kitchen.me() and _ready_split.get("ids") == ids and _ready_split.parts.size() == 2:
		parts = _ready_split.parts
		for k in 2:
			meshes[k] = ArrayMesh.new()
			meshes[k].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _ready_split.arrays[k])
	else:
		parts = w.shape.split(side, d, ids[0])
	_ready_split = {} if who == kitchen.me() else _ready_split
	if parts.size() < 2:
		return
	var at := w.global_transform
	var across := at.basis * Vector3(side.x, 0, side.y)
	var there := at * Vector3(side.x * (d - side.dot(w.mid)), w.shape.half, side.y * (d - side.dot(w.mid)))
	kitchen.remove_item(id)
	for k in 2:
		var m := parts[k].middle() - w.mid
		var p := _new_piece(parts[k], ids[k], Transform3D(at.basis, at * Vector3(m.x, 0, m.y)), who, meshes[k])
		if plan[k][0]:
			p.stand(plan[k][1], 0.26, 0.05)
		elif who == kitchen.me():
			p.fly(plan[k][2], plan[k][3])
	chips.burst(there + Vector3.DOWN * 0.06, across, 1.0)
	Sfx.play("axe_hit", there, 1.0)
	Sfx.play("axe_crack", there, 0.75)


func _may_crack(_who: int, id: int, _side: Vector2, _d: float, _deep: float, _way: Vector3) -> bool:
	return kitchen.thing(id) is WoodPiece


func _do_crack(_who: int, id: int, side: Vector2, d: float, how_deep: float, _way: Vector3) -> void:
	var w := kitchen.thing(id) as WoodPiece
	if w == null:
		return
	w.open_up(side, d, how_deep)
	if w.stands:
		w.stand(w._go, 0.0, 0.03)
	var there := w.global_transform * Vector3(0, w.shape.half, 0)
	chips.burst(there, w.global_basis * Vector3(side.x, 0, side.y), 0.35)
	Sfx.play("axe_hit", there, 0.85, 0.92)


func _do_glance(_who: int, id: int, way: Vector3) -> void:
	var w := kitchen.thing(id) as WoodPiece
	if w:
		var there := w.global_transform * Vector3(0, w.shape.half, 0)
		chips.burst(there, way.cross(Vector3.UP), 0.2)
		Sfx.play("axe_hit", there, 0.6, 1.1)


# ---------------------------------------------------------------- onto the block

## a log from the pile hops onto the block, hooked by the axe
func _may_hop(_who: int, k: int, _id: int) -> bool:
	return k >= 0 and k < stacks.size() and not stacks[k].parts.is_empty() and standing().is_empty()


func _do_hop(who: int, k: int, id: int) -> void:
	if not _may_hop(who, k, id):
		return
	var s := stacks[k]
	var from := s.global_transform * s.place(s.parts.size() - 1)
	_up(_new_piece(s.take_last(), id, from, who))


## and the same with one that lies on the ground
func _may_climb(_who: int, id: int) -> bool:
	return loose(kitchen.thing(id)) and standing().is_empty()


func _do_climb(who: int, id: int) -> void:
	if _may_climb(who, id):
		var w := kitchen.thing(id) as WoodPiece
		w.set_boss(who)
		_up(w)


func _up(w: WoodPiece) -> void:
	for o in pieces():                                        # whatever still lies on the block makes room
		if o != w and loose(o) and o.mine() and on_block(o.global_position) and o.global_position.y > block_top.origin.y - 0.03:
			var out := o.global_position - block_top.origin
			out.y = 0.0
			o.fly(out.normalized() * 1.3 + Vector3.UP * 1.2, Vector3(2, 1, 2))
	var to := cookward(w)
	w.stand(Transform3D(to, block_top.origin + Vector3.UP * w.shape.half), 0.42, 0.05)
	w.hop = 0.34
	Sfx.play("grab", w.global_position, 0.6, 0.8)


## turned so that the best split points to where the cook of this piece stands
func cookward(w: WoodPiece) -> Basis:
	var c: Cook = kitchen.cooks.get(w.boss)
	var way := Vector3(0, 0, 1)
	if c:
		way = Vector3(block_top.origin.x - c.place.x, 0, block_top.origin.z - c.place.y).normalized()
	var best := w.shape.best_split()
	var want := way.cross(Vector3.UP)
	return Basis(Vector3.UP, atan2(want.x, want.z) - atan2(best.x, best.y))


## `w` is turned on the block, `a` radians
func _do_turn(_who: int, id: int, to: Basis) -> void:
	var w := kitchen.thing(id) as WoodPiece
	if w and w.stands:
		w.stand(Transform3D(to, w._go.origin), 0.10)


# ---------------------------------------------------------------- sawing

## Where a saw is in this cut: `out` points to its cook, `deep` is how far its teeth are down, `s` from -1 (pushed) to 1 (pulled)
static func saw_in(t: Trunk, e: int, kind: String, out: Vector3, down: float, s: float, tilt := 0.0) -> Transform3D:
	var x := t.cut_at(e)
	var top := t.global_transform * Vector3(x, 0, 0) + Vector3.UP * t.radius(x)
	var u := t.global_basis.x * signf(t.global_basis.x.dot(Vector3.UP.cross(out)))
	var z := (out - u * out.dot(u)).normalized()
	var long := kind == "long_saw"
	var b := Basis(u, z.cross(u), z)
	b = b * Basis(Vector3.RIGHT, -tilt)                        # the handle higher
	return Transform3D(b, top + Vector3.DOWN * down + b * (Vector3(0, 0.085, 0.02 + 0.36 * s) if long else Vector3(0, 0.044, 0.295 + 0.185 * s)))


## How a saw waits at a trunk: always along it. Lying across they would make a shape that is not in this game. And nothing of it stands up
## over the log: the small one lies flat on top, the long one leans at the stumps with its teeth on the ground.
static func saw_on(t: Trunk, kind: String) -> Transform3D:
	var at := t.global_transform
	if kind == "saw":
		var hold := at * Vector3(1.20, t.radius(1.20) + 0.020, 0)
		var tip := at * Vector3(0.64, t.radius(0.64) + 0.007, 0)
		var z := (hold - tip).normalized()
		var y := z.cross(at.basis.y).normalized()
		return Transform3D(Basis(y.cross(z), y, z), hold)
	const LEAN := 0.38
	const TEETH := 0.077                                       # from where it is held down to them
	var feet: Array[Vector3] = []
	for e in 2:                                                # it touches both stumps with its back
		var x := (e * 2 - 1) * Trunk.SEAT
		var p := at * Vector3(x, 0, float(Trunk.WIDE[t.number % Trunk.WIDE.size()][e]) * 1.03 + 0.006 + 0.11 * tan(LEAN))
		feet.append(Vector3(p.x, Clearing.high(Vector2(p.x, p.z)), p.z))
	var way := (feet[1] - feet[0]).normalized()
	var mid := (feet[0] + feet[1]) * 0.5
	var lift := 0.0
	for i in 9:                                                # and stands on the highest of what is under it
		var p := mid + way * lerpf(-0.64, 0.64, i / 8.0)
		lift = maxf(lift, Clearing.high(Vector2(p.x, p.z)) - p.y)
	var up := (Vector3.UP * cos(LEAN) - at.basis.z * sin(LEAN)).slide(way).normalized()
	return Transform3D(Basis(up.cross(way), up, way), mid + Vector3.UP * (lift + 0.003) + up * TEETH)


const HANDLE := 1.26                # so far out on its trunk the small saw reaches

## is what it waits on still there, or has somebody sawn it off?
func rests(kind: String) -> bool:
	var t := trunks[0]
	return kind == "long_saw" or kind == "saw" and t.to() > HANDLE and (t.cut_at(1) > HANDLE or t.deep[1] <= 0.0)


## somebody saws where the small saw lies: it slides off the log
func _slides_off(t: Trunk, e: int) -> void:
	var s := kitchen.thing(SAW) as WoodTool
	if s and s.stuck and t == trunks[0] and e == 1 and t.cut_at(e) < HANDLE:
		s.stuck = false
		s.shelve(false)
		if s.mine():
			s.linear_velocity = Vector3.UP * 0.7 - t.global_basis.z * 0.8


func _may_kerf(_who: int, k: int, e: int, _deep: float) -> bool:
	return k >= 0 and k < trunks.size() and trunks[k].off[e] < Trunk.EACH


## the saw is so deep now
func _do_kerf(_who: int, k: int, e: int, deep: float) -> void:
	if not _may_kerf(0, k, e, deep):
		return
	var t := trunks[k]
	var more := deep - t.deep[e]
	if more <= 0.0:
		return
	_slides_off(t, e)
	t.kerf(e, deep)
	t.pulled = Time.get_ticks_msec() * 0.001
	var x := t.cut_at(e)
	dust.fall(t.global_transform * Vector3(x, t.thick * 0.4 - deep, 0), k * 8 + e * 4 + t.off[e], more / (t.radius(x) * 2.0), t.global_basis.z)


func _may_sawn(_who: int, k: int, e: int, n: int, _id: int) -> bool:
	return k >= 0 and k < trunks.size() and trunks[k].off[e] == n and n < Trunk.EACH


## it is through: the round drops
func _do_sawn(who: int, k: int, e: int, n: int, id: int) -> void:
	if not _may_sawn(who, k, e, n, id):
		return
	var t := trunks[k]
	var at := t.next_place(e)
	var p := _new_piece(t.next(e), id, at, who)
	t.sawn(e)
	Sfx.play("wood_fall", at.origin, 0.9, 0.85)
	if who == kitchen.me():
		var side := t.global_basis.x * (1.0 if e else -1.0)
		p.fly(side * 0.45 + Vector3.DOWN * 0.3, t.global_basis.z * (-1.6 if e else 1.6))


## a friend pulls at the other handle
func _do_tug(_who: int, id: int, much: float) -> void:
	tugs[id] = minf(float(tugs.get(id, 0.0)) + much, 2.5)


# ---------------------------------------------------------------- sticks

func _may_twig(_who: int, id: int, i: int, d: int) -> bool:
	return d == twigs.day and i >= 0 and i < twigs.there.size() and twigs.there[i] == 1 and kitchen.thing(id) is Armful


func _do_twig(who: int, id: int, i: int, d: int) -> void:
	if not _may_twig(who, id, i, d):
		return
	twigs.take(i)
	var t := twigs.shape(i)
	_throw(t.mesh(t.middle()), twigs.at[i], kitchen.thing(id), t)


# ---------------------------------------------------------------- the axe rests

func _do_stick(_who: int, id: int, at: Transform3D) -> void:
	var t := kitchen.thing(id) as WoodTool
	if t:
		for h in t.holders.duplicate():
			kitchen._unhold(h.cook.peer, h.number)
		t.stick(at)
		Sfx.play("axe_hit", at.origin, 0.45, 0.85)


# ---------------------------------------------------------------- armfuls

func _do_open(who: int, id: int, at: Transform3D) -> void:
	var a := kitchen.make("armful", id, at)
	a.set_boss(who)


func _may_gather(_who: int, id: int, piece: int) -> bool:
	var a := kitchen.thing(id) as Armful
	var w := kitchen.thing(piece) as WoodPiece
	return a != null and w != null and w.holders.is_empty() and not a.full(w.shape)


func _do_gather(who: int, id: int, piece: int) -> void:
	if not _may_gather(who, id, piece):
		return
	var a := kitchen.thing(id) as Armful
	var w := kitchen.thing(piece) as WoodPiece
	_throw(w.skin.mesh if w.gape <= 0.0 else w.shape.mesh(w.mid), w.global_transform, a, w.shape)
	kitchen.remove_item(piece)


func _may_unstack(_who: int, id: int, k: int) -> bool:
	return kitchen.thing(id) is Armful and pile(k) != null and not pile(k).parts.is_empty()


func _do_unstack(who: int, id: int, k: int) -> void:
	if not _may_unstack(who, id, k):
		return
	var s: Node3D = pile(k)
	var from: Transform3D = s.global_transform * s.place(s.parts.size() - 1)
	var t: Timber = s.take_last()
	_throw(t.mesh(t.middle()), from, kitchen.thing(id), t)


func _may_stack(_who: int, id: int, k: int) -> bool:
	var a := kitchen.thing(id)
	return (a is Armful or a is Barrow) and id != k and not a.parts.is_empty() and pile(k) != null and pile(k).takes(a.parts[-1])


func _do_stack(who: int, id: int, k: int) -> void:
	if not _may_stack(who, id, k):
		return
	var a := kitchen.thing(id)
	var from: Transform3D = a.drawn() * a.place(a.parts.size() - 1)
	var t: Timber = pop(a) if a is Armful else a.take_last()
	_throw(t.mesh(t.middle()), from, pile(k), t)


## One piece out of an armful. An empty one is gone, for everybody. For all who burn or carry wood: call it inside a deed of your own
func pop(a: Armful) -> Timber:
	var t := a.take_last()
	if a.parts.is_empty():
		kitchen.remove_item(a.id)
	return t


func _may_spill(_who: int, id: int, _at: Transform3D, ids: PackedInt32Array) -> bool:
	return kitchen.thing(id) is Armful and (kitchen.thing(id) as Armful).parts.size() == ids.size()


func _do_spill(who: int, id: int, at: Transform3D, ids: PackedInt32Array) -> void:
	var a := kitchen.thing(id) as Armful
	if a == null:
		return
	var up := 0.0                                            # what begins half in the ground falls through it
	for i in a.parts.size():
		var p := (at * a.place(i)).origin
		up = maxf(up, Clearing.high(Vector2(p.x, p.z)) + Packer.radius(a.parts[i]) + 0.05 - p.y)
	at.origin.y += up
	for i in mini(ids.size(), a.parts.size()):
		_new_piece(a.parts[i], ids[i], (at * a.place(i)).orthonormalized(), who)
	kitchen.remove_item(id)
	Sfx.play("wood_fall", at.origin, 0.8)


# ---------------------------------------------------------------- the wheelbarrow

func _may_ride(who: int, id: int) -> bool:
	var b := kitchen.thing(id) as Barrow
	return b != null and b.rider == 0 and b.parts.is_empty() and b.cook() != null and b.cook().peer != who


## a friend sits down in it
func _do_ride(who: int, id: int) -> void:
	var b := kitchen.thing(id) as Barrow
	var c: Cook = kitchen.cooks.get(who)
	if c == null or not _may_ride(who, id):
		return
	b.rider = who
	_seat(b)
	Sfx.play("wood_knock", b.global_position, 0.8, 0.7)


func _seat(b: Barrow) -> void:
	var c: Cook = kitchen.cooks.get(b.rider)
	if c:
		c.sits = b.seat_place
		c.gets_out = func() -> void: act("off", [b.id])


func _do_off(who: int, id: int) -> void:
	var b := kitchen.thing(id) as Barrow
	if b == null or b.rider != who:
		return
	b.rider = 0
	var c: Cook = kitchen.cooks.get(who)
	if c:
		c.sits = Callable()
		c.gets_out = Callable()
		if c.local:                                            # beside it, not into it
			var x := b.global_basis.x
			var p := c.place + Vector2(x.x, x.z).normalized() * 0.75
			c.place = kitchen.room_for(c.place, p, Clearing.high(p))
			c.stride.feet = Clearing.high(c.place) + 0.25
			c.stride.standing = false


## the pusher let go, or somebody left the game
func _look_after() -> void:
	for b in barrows():
		if b.rider == 0:
			continue
		var c: Cook = kitchen.cooks.get(b.rider)
		if c == null:
			b.rider = 0
		elif not c.sits.is_valid():                            # came in with a late friend's news
			_seat(b)


## a round log out of the arms, upright onto the block
func _may_upright(_who: int, id: int, _new: int) -> bool:
	return kitchen.thing(id) is Armful and standing().is_empty()


func _do_upright(who: int, id: int, new: int) -> void:
	if not _may_upright(who, id, new):
		return
	var a := kitchen.thing(id) as Armful
	var from := a.drawn() * a.place(a.parts.size() - 1)
	_up(_new_piece(pop(a), new, from, who))


# ---------------------------------------------------------------- flying from one to the other, only for the eye

func _throw(mesh: Mesh, from: Transform3D, to: Node3D, t: Timber) -> void:
	var i: int = to.add(t, true)
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = WoodPiece.paint()
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)
	n.global_transform = from
	_air.append({n = n, from = from, to = to, i = i, t = 0.0, long = clampf(0.13 + from.origin.distance_to(to.global_position) * 0.12, 0.15, 0.32)})


func _process(dt: float) -> void:
	_look_after()
	for a in _air.duplicate():
		a.t += dt
		var s: float = minf(1.0, a.t / a.long)
		var gone: bool = not is_instance_valid(a.to) or not a.to.has_place(a.i)
		if not gone:
			var base: Transform3D = (a.to as Item).drawn() if a.to is Item else a.to.global_transform
			var g: Transform3D = a.from.interpolate_with(base * a.to.place(a.i), smoothstep(0.0, 1.0, s))
			if a.to is Hearth and a.to.mouth != Vector3.ZERO:                 # in a bow through the mouth of an oven
				var end: Vector3 = base * a.to.place(a.i).origin
				var way: Vector3 = base * a.to.mouth * 2.0 - (a.from.origin + end) * 0.5
				g.origin = a.from.origin.lerp(way, s).lerp(way.lerp(end, s), s)
			else:
				g.origin.y += 0.16 * 4.0 * s * (1.0 - s)
			a.n.global_transform = g
		if s >= 1.0 or gone:
			_air.erase(a)
			a.n.queue_free()
			if not gone:
				a.to.landed()
				Sfx.play("wood_knock", a.to.global_position + Vector3.UP * 0.1, randf_range(0.35, 0.6), randf_range(0.9, 1.15))


# ---------------------------------------------------------------- starting over, late friends

func tidy() -> void:
	act("clear", [])


func _do_clear(_who: int) -> void:
	dawned(twigs.day)
	for b in barrows():
		if b.holders.is_empty() and b.rider == 0:
			b._stand(b.home)
	for w in pieces():
		if w.holders.is_empty():
			for s in stacks:
				if s.takes(w.shape):
					s.add(w.shape)
					break
			kitchen.remove_item(w.id)


## wood that came since the table was laid travels with the things themselves, see WoodPiece.pack
func pack() -> Dictionary:
	return {stacks = stacks.map(func(s: WoodStack) -> PackedByteArray: return s.pack()), day = twigs.day, twigs = twigs.there, trunks = trunks.map(func(t: Trunk) -> Array: return t.pack())}


func unpack(w: Dictionary) -> void:
	for i in mini(w.stacks.size(), stacks.size()):
		stacks[i].unpack(w.stacks[i])
	if w.day != twigs.day:
		twigs.grow(w.day)
	if w.twigs.size() == twigs.there.size():
		twigs.there = w.twigs.duplicate()
	for i in mini(w.trunks.size(), trunks.size()):
		trunks[i].unpack(w.trunks[i])
