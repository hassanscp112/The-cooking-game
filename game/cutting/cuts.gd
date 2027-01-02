extends Node
## The knife and everything it cuts. It only watches where a knife in one of your own hands really is, so it does not care
## whether a mouse, a finger or a VR controller moves it: where the edge goes through a food, that food is in two pieces.
##
## Playing together: whoever holds the knife decides, and tells the others "this piece, this plane, this new number".
## Everybody cuts their own copy the same way. Each piece counts its cuts; when two counts differ, the host's table is sent again.

const BLADES := ["knife", "cleaver", "long_knife"]
const MOST := 120                         # more pieces than this and only big ones can still be cut
const THIN := 0.0018                      # the thinnest slice, metres
const TOUCH := 0.003                      # this close to the bottom is through: the physics shape of a food is a little smaller than its picture


const BESIDE_BACK := 0.05                 # aiming past the back, next to the food, still means the back
const ALONG := 0.82                       # a real hand holds the blade along the back up to 35 degrees off (its cosine)

signal through(food: Food, piece: Food)   # a cut has just gone through
signal bites(food: Food)                  # the edge has just gone in
signal turned(food: Food)                 # it has just become another food, see turn_into()
signal off_body(body: Item, part: Food, piece: Food)      # something has come off an animal, on every device. `piece` is what came off; the whole part: both are the same

## a cut on its way
class Slit:
	var food: Food
	var dir: Vector3                      # the blade's side and where it is, seen in the whole vegetable
	var d: float
	var parts: Dictionary
	var rim := PackedVector3Array()       # outline of the cut face
	var skins: Array[MeshInstance3D] = []
	var paints: Array[ShaderMaterial] = []
	var deep := 0.0                       # 0 on the skin .. 1 through
	var ground := -1.0                    # what the food lies on: an edge that touches it is through
	var heard := 0.0                      # how deep it was when something was last heard
	var drawn := 0.0                      # how far the blade was drawn through since then
	var heel := Vector3.INF
	var place := Vector3.ZERO             # the middle of the edge, in the world
	var quiet := 0.0
	var sheet := -1                       # which half is a thin sheet that folds over, see sheets.gd
	var up := Vector3.UP                  # away from the edge, in the whole vegetable
	var from := Vector3.UP                # where the blade came from, in the world
	var limp := 0.0

var kitchen: Kitchen
var heap: Heap                            # many pieces carried at once
var stains: Stains                        # what juicy ones leave on the board
var mincer: Mincer                        # chops slices smaller
var sheets: Sheets                        # big thin ones off the long knife, for shawarma
var boning: Boning                        # takes the bone out of a leg
var knocking: Knocking                    # knocks the seeds out of a pomegranate
var flakes: Flakes                        # and dry paper that flies when a bulb of garlic bursts
var _retold := false                      # what happened before I came: it is done again without any noise
var _leans := 0.0                         # how much higher the middle of the blade is meant to be than its point, see leans()
var _leant := -9                          # and in which frame that was said
var last := 0                             # when a cut of mine went through, milliseconds
var made := 0                             # and how many
var slits := {}                           # number of the food -> Slit, only for my own knives
var _edges := {}                          # the edge of every kind of knife
var _was := {}                            # where a knife was a frame ago
var _story: Array = []                    # every cut since the table was laid, for friends who come later: [what, side, where, new number, which half stays, whole one, kind]
                                          # and what became another food: [what, no side, 0, what, true, what, new kind, old kind]
                                          # and what was chopped smaller: [what, all its chops, 0, what, true, whole one, kind, "chops"]
                                          # and what came off its animal whole: [what, no side, 0, what, true, whole one, kind, "off"]
                                          # and what was pressed flat: [what, which way in its own space, how much, what, true, whole one, kind, "press"]
var _numbers := {}                        # the new numbers in it
var _skid := {}                           # foods this knife can't cut until it is lifted


# ---------------------------------------------------------------- the blade

## [heel, tip] of the cutting edge in the knife's own space, found on its model: its lowest line. The blade lies along -Z
func edge_of(knife: Item) -> Array:
	if not _edges.has(knife.kind):
		var low := {}
		var box := knife.skin.mesh.get_aabb()
		var from := -0.045
		var to := box.position.z
		for s in knife.skin.mesh.get_surface_count():
			for v: Vector3 in knife.skin.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				if v.z < from and v.y < box.get_center().y:
					var k := int(8.0 * (v.z - from) / (to - from))
					if not low.has(k) or v.y < low[k].y:
						low[k] = v
		var heel: Vector3 = low[low.keys().min()]
		var tip := heel
		for k in low:                                       # the straight part of the edge: up to where it bends to the tip
			if k <= 6 and low[k].z < tip.z and low[k].y < heel.y + 0.010:
				tip = low[k]
		_edges[knife.kind] = [Vector3(0, heel.y, heel.z), Vector3(0, tip.y, tip.z)]
	return _edges[knife.kind]


func _ready() -> void:
	heap = Heap.new()
	heap.name = "Heap"
	heap.kitchen = kitchen
	add_child(heap)
	stains = Stains.new()
	stains.name = "Stains"
	stains.kitchen = kitchen
	add_child(stains)
	mincer = Mincer.new()
	mincer.name = "Mincer"
	mincer.kitchen = kitchen
	mincer.cuts = self
	add_child(mincer)
	sheets = Sheets.new()
	sheets.name = "Sheets"
	sheets.kitchen = kitchen
	sheets.cuts = self
	add_child(sheets)
	boning = Boning.new()
	boning.name = "Boning"
	boning.kitchen = kitchen
	boning.cuts = self
	add_child(boning)
	knocking = Knocking.new()
	knocking.name = "Knocking"
	knocking.kitchen = kitchen
	knocking.cuts = self
	add_child(knocking)
	flakes = Flakes.new()
	flakes.name = "Flakes"
	flakes.kitchen = kitchen
	add_child(flakes)


func _process(_dt: float) -> void:
	if _early and kitchen.knows():
		_catch_up()
	for id in _marks.keys():                                # a line stays only as long as somebody asks for it
		if Engine.get_process_frames() - int(_marks[id]) > 0:
			_marks.erase(id)
			var food := kitchen.thing(id) as Food
			if food:
				food.unmark()
	for id in _glows.keys():
		if Engine.get_process_frames() - int(_glows[id]) > 1:
			_glows.erase(id)
			var food := kitchen.thing(id) as Food
			if food:
				food.light(false)
	for t in _tasks.duplicate():
		if WorkerThreadPool.is_task_completed(t):
			WorkerThreadPool.wait_for_task_completion(t)
			_tasks.erase(t)
	var c := kitchen.my_cook()
	var busy := {}
	if c:
		for h in c.hands:
			if h.held and h.held.kind in BLADES:
				busy[h.held.id] = true
				_touch(h.held)
	for k in _was.keys():
		if not busy.has(k):
			_was.erase(k)
	if busy.is_empty() and slits:
		for id in slits.keys():
			_shut(id)


const RIM := 6.0                    # so many seconds after the last cut nothing slides or rolls over the edge of its board
const TUMBLE := 0.4                 # a slice has so long to tip over. After that it doesn't roll about
const WOOD := 0.006                 # metres: so far inside the edge the middle of a piece stays, or it would tip over the edge
const OVER_EDGE := 0.05             # and a piece whose middle is this far out was cut on the board all the same
const AWAY := 0.20                  # and one that is further out doesn't belong to it any more,
const GONE := 0.10                  # nor one that was put somewhere else, so far in one step: the table was tidied
const POP := 0.0015                 # metres in one step, more than it was going: others have pushed it out of themselves
var _rims := {}                     # number -> [board, seconds left, seconds since its own last cut, where its middle was: x, z of the board, where it was a step ago, and with which middle, seconds in the wood, its place a step ago]

## What was just cut stays on its board: where its side reaches the edge, it stops, as if the wood were a little rough there, and its
## middle never goes past it. `parts`: what there is now of the food. Whoever wants it off the board pushes it off later
func _stay_on_board(parts: Array[Food]) -> void:
	for id: int in _rims:
		_rims[id][1] = RIM
	for it in kitchen.items:
		if it.kind == "board" and it.holders.is_empty() and parts.any(func(o: Food) -> bool: return _lies_on(it, o)):      # a slice from the end that hung over the edge belongs there, too
			for o in parts:
				_rims[o.id] = [it, RIM, 0.0, _rims[o.id][3] if _rims.has(o.id) else Vector2.INF, null, null, 0.0, Vector3.INF]
			for o: Food in kitchen.every(Food):                      # and what waits there for the knife isn't pushed down by the others
				if not _rims.has(o.id) and o.mine() and o.holders.is_empty() and o.inside == null and o.carrier == null and _lies_on(it, o):
					_rims[o.id] = [it, RIM, 9.0, Vector2.INF, null, null, 0.0, Vector3.INF]
			return


func _lies_on(board: Item, o: Food) -> bool:
	var q := board.global_transform.affine_inverse() * (o.global_transform * o.heart())
	return absf(q.x) < board.card.tray.x + OVER_EDGE and absf(q.z) < board.card.tray.z + OVER_EDGE and q.y > 0.0 and q.y < 0.25


func _physics_process(dt: float) -> void:
	var at_work := Time.get_ticks_msec() - last < 600             # chopping counts, too
	for id: int in _rims.keys():
		var r: Array = _rims[id]
		r[1] = RIM if at_work else r[1] - dt
		r[2] += dt
		var piece := kitchen.thing(id) as Food
		if r[1] <= 0.0 or piece == null or not is_instance_valid(r[0]) or piece.holders or piece.inside or piece.carrier or not piece.mine():
			_rims.erase(id)
			continue
		if _past_edge(r[0], piece) > AWAY or r[7] != Vector3.INF and piece.global_position.distance_to(r[7]) > GONE:
			_rims.erase(id)                                      # or the edge would pull it back across the whole table
			continue
		r[7] = piece.global_position
		if piece.freeze:
			r[3] = Vector2.INF
			r[4] = null
			if piece.lies and not at_work and _past_edge(r[0], piece) > 0.0:
				piece.lies = false                                   # pushed together, but out there nothing is under it: it is drawn back onto the wood, see below
			elif not piece.lies and _past_edge(r[0], piece) < 0.0:   # the hand holds it for the knife
				var deep: float = r[0].global_position.y + r[0].card.tray.y - piece.low()
				if deep > 0.001:                                     # it had fallen a little into the wood
					piece.global_position.y += minf(deep, 0.12 * dt)
			continue
		var board: Item = r[0]
		if r[4] and r[5] == piece.mid and r[2] > TUMBLE and piece.linear_velocity.length_squared() < 0.0036 and piece.global_position.distance_to(r[4].origin) > POP + piece.linear_velocity.length() * dt:
			piece.global_transform = r[4]                            # it lay there, and a heap was pushed together close by, half into it: now it lies in the heap, and doesn't pop out of it
			piece.reset_physics_interpolation()
			lie([piece] as Array[Food], board)
			r[4] = null
			continue
		var was: Vector2 = r[3]
		var heart := piece.global_transform * piece.heart()
		for k in 2:
			var out := board.global_basis[k * 2].normalized()
			var mid := board.global_position.dot(out)
			var span := piece.span(out)
			var fast := piece.linear_velocity.dot(out)
			var far := heart.dot(out) - mid
			var end: float = board.card.tray[k * 2] - WOOD
			if span.y - mid > end + WOOD - 0.003 and fast > 0.0 or mid - span.x > end + WOOD - 0.003 and fast < 0.0:
				piece.linear_velocity -= out * fast * minf(1.0, 40.0 * dt)
				piece.angular_velocity *= exp(-6.0 * dt)
			if absf(far) > end:                                      # others lean on it or it stood there already: back a little, never further
				var to := move_toward(far, end * signf(far), 0.10 * dt)
				if was != Vector2.INF and absf(was[k]) < absf(to):
					to = maxf(absf(was[k]), end) * signf(far)
				piece.global_position += out * (to - far)
				piece.linear_velocity -= out * piece.linear_velocity.dot(out)
				far = to
			was[k] = far
		r[3] = was
		var into: float = board.global_position.y + board.card.tray.y - piece.low() if was.abs() < Vector2(board.card.tray.x, board.card.tray.z) else 0.0
		if into > 0.001:                                         # others press on it: it goes up between them, never down into the wood
			piece.global_position.y += minf(into - 0.0005, 0.30 * dt)
			piece.linear_velocity.y = maxf(piece.linear_velocity.y, 0.0)
			r[1] = maxf(r[1], 0.1)
			r[6] += dt
			if r[6] > 0.25 and into < 0.004:                     # and it would tremble there as long as they press: it lies in the heap
				r[6] = 0.0
				lie([piece] as Array[Food], board)
				continue
		else:
			r[6] = maxf(0.0, r[6] - dt * 0.2)
		if r[2] > TUMBLE and absf(piece.linear_velocity.y) < 0.03:
			piece.linear_velocity *= exp(-8.0 * dt)
			piece.angular_velocity *= exp(-8.0 * dt)
		r[4] = piece.global_transform
		r[5] = piece.mid
	_hold_boards()


## how far the middle of it is beyond the edge of the board, metres
func _past_edge(board: Item, o: Food) -> float:
	var q := board.global_transform.affine_inverse() * (o.global_transform * o.heart())
	return maxf(absf(q.x) - board.card.tray.x, absf(q.z) - board.card.tray.z)


var _held_fast: Array = []          # boards

## As long as somebody cuts on it, a board lies on its table like nailed down. Loose, it gave way under what the knife presses on it
func _hold_boards() -> void:
	if _rims.is_empty() and _held_fast.is_empty():
		return
	var now := []
	for r: Array in _rims.values():
		if r[0] not in now:
			now.append(r[0])
	for board: Item in now:
		if not board.freeze and board.holders.is_empty() and board.mine() and board.linear_velocity.length_squared() < 0.0001:
			board.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			board.freeze = true
			if board not in _held_fast:
				_held_fast.append(board)
	for board: Variant in _held_fast.duplicate():
		if not is_instance_valid(board):
			_held_fast.erase(board)
		elif board not in now:
			_held_fast.erase(board)
			board.settle()


func _touch(knife: Item) -> void:
	_tool = knife.kind
	var e := edge_of(knife)
	var now := knife.global_transform
	var was: Transform3D = _was.get(knife.id, now)
	_was[knife.id] = now
	var heel: Vector3 = now * (e[0] as Vector3)
	var tip: Vector3 = now * (e[1] as Vector3)
	for id: int in slits.keys():
		_deeper(slits[id], heel, tip)
	# is the edge going into something new? Only downwards, edge first
	var go := now * (e[0] as Vector3).lerp(e[1], 0.5) - was * (e[0] as Vector3).lerp(e[1], 0.5)
	if go.y > 0.0005 and kitchen.flat == null:
		_skid.clear()
	if go.y > -0.00005 or (kitchen.flat and Engine.get_process_frames() - _meant > 1):
		return
	if kitchen.flat == null and absf(go.dot(now.basis.x)) > -go.y * 1.5:      # a real hand sweeps with the flat side
		return
	if _meant_sure and kitchen.flat:
		for food in _meant_for:
			if is_instance_valid(food) and not slits.has(food.id) and not _skid.has(food.id):
				_bite(food, now, heel, tip)
		return
	var steps := clampi(ceili(go.length() / 0.006), 1, 12)
	for s in range(1, steps + 1):
		var t := was.interpolate_with(now, float(s) / steps)
		for food in _under(t * (e[0] as Vector3), t * (e[1] as Vector3)):
			if kitchen.flat == null and along_back(food, (heel + tip) * 0.5, tip - heel):
				continue
			if not slits.has(food.id) and not _skid.has(food.id) and (kitchen.flat == null or food in _meant_for):
				_bite(food, now, heel, tip)


## the blade will come down here in a moment: `n` is its side and `at` any place in the cut, in the world
func mark(food: Food, n: Vector3, at: Vector3) -> void:
	var dir := food.side_into_whole(n)
	_marks[food.id] = Engine.get_process_frames()
	if food.dice:                                            # its chips are no longer where they grew
		dir = (n * food.global_basis).normalized()
		food.mark(dir, dir.dot(food.global_transform.affine_inverse() * at))
		return
	food.mark(dir, dir.dot(food.into_whole(at)))


## these are what the player means, all together. Say it again every frame
func glow(foods: Array[Food]) -> void:
	for food in foods:
		if not _glows.has(food.id):
			food.light(true)
		_glows[food.id] = Engine.get_process_frames()


var _glows := {}


## Some foods open along their back, a whole fish for one. Does a knife at this place mean that, and not a cut across?
## With mouse or finger the place decides: a strip along the back (`back` in Foods). A real hand holds the blade as well:
## then `blade` is the way of its edge and `place` the middle of it, and it has to lie along the back.
## Whoever wants to open the food asks this, and the cutting asks the same: so it is always one or the other
func along_back(food: Food, place: Vector3, blade := Vector3.ZERO) -> bool:
	var back: Dictionary = food.traits.get("back", {})
	if back.is_empty() or food.cuts > 0 or food.root != food.id or food.holders or food.inside or food.afloat:
		return false
	var deep: float = back.deep
	if blade != Vector3.ZERO:
		var line: PackedVector3Array = back.line
		var way := food.global_basis * (line[-1] - line[0])
		if absf(way.normalized().dot(blade.normalized())) < ALONG:
			return false
		for k in 7:
			if _off_back(food, back, place + blade * (k / 6.0 - 0.5), deep) <= deep:
				return true
		return false
	var off := _off_back(food, back, place, BESIDE_BACK)
	var yes := off <= deep * (1.25 if _opens == food.id else 1.0)      # at the border the knife must not swing to and fro
	if yes:
		_opens = food.id
	elif _opens == food.id:
		_opens = -1
	return yes


var _tool := ""                           # what I am just cutting with
var _opens := -1                          # the food whose back the pointer is at


## How far a place lies below the back, metres, seen from the side: how thick the food is there doesn't matter.
## 0 on the back and up to `over` beyond it, INF where there is no back
func _off_back(food: Food, back: Dictionary, place: Vector3, over: float) -> float:
	var p := food.into_whole(place)
	var line: PackedVector3Array = back.line
	for k in line.size() - 1:
		var a := line[k]
		var b := line[k + 1]
		if p.z >= minf(a.z, b.z) and p.z <= maxf(a.z, b.z) and a.z != b.z:
			var off := lerpf(a.y, b.y, (p.z - a.z) / (b.z - a.z)) - p.y
			return INF if off < -over else maxf(off, 0.0)
	return INF


## A whole food becomes another one for good, a carp an opened carp. It keeps its number and its place. Everybody sees it,
## friends who come later too. Only what Foods says it can become
func turn_into(food: Food, kind: String) -> bool:
	if not _turn(food, kind):
		return false
	if kitchen.linked() and kitchen.multiplayer.get_peers():
		_hear_turn.rpc(food.id, kind)
	return true


func _turn(food: Food, kind: String) -> bool:
	if food == null or food.kind == kind or food.cuts > 0 or food.root != food.id or food.traits.get("back", {}).get("opens", food.traits.get("peels", "")) != kind:
		return false
	if slits.has(food.id):
		_shut(food.id)
	_story.append([food.id, Vector3.ZERO, 0.0, food.id, true, food.id, kind, food.kind])
	food.turn_into(kind)
	turned.emit(food)
	return true


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_turn(id: int, kind: String) -> void:
	var food := kitchen.thing(id) as Food
	if not kitchen.cooks.has(multiplayer.get_remote_sender_id()) or food and food.kind == kind:
		return
	if not _turn(food, kind):
		_differ()


## Pressed flat, by the side of a knife or by a pestle. `way`: which way it is pressed, in the world. `much`: how high it is
## afterwards, 1 as before, 0.5 half. It gets as much wider, and stays so. Every piece of it that is cut off later is just as flat.
## Whoever moves the food calls it, everybody sees it
func press(food: Food, way: Vector3, much: float) -> void:
	if food.ops:
		return
	var own := (way * food.global_basis).normalized()
	_press(food, own, much)
	if kitchen.linked() and kitchen.multiplayer.get_peers():
		_hear_pressing.rpc(food.id, food.cuts, own, much)


func _press(food: Food, own: Vector3, much: float) -> void:
	_story.append([food.id, own, much, food.id, true, food.root, food.kind, "press"])
	if slits.has(food.id):
		_shut(food.id)
	if food.smashes() and kitchen.host() and Morsels.at(kitchen):      # crushed garlic is hotter than sliced
		Morsels.at(kitchen).tell(food, {fine = 0.7})
	food.press(own, much)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_pressing(id: int, count: int, own: Vector3, much: float) -> void:
	var food := kitchen.thing(id) as Food
	if not own.is_finite() or not is_finite(much) or not kitchen.cooks.has(multiplayer.get_remote_sender_id()):
		return
	if food == null or food.cuts != count:
		_differ()
		return
	_press(food, own.normalized(), clampf(much, 0.15, 1.0))


## The flat of a knife comes down on it, hard. A whole bulb of garlic bursts: its cloves jump out of their paper. A clove is crushed: flat, and
## cracked all over. Whoever holds the knife calls it, everybody sees it
func smash(food: Food) -> void:
	if not food.smashes():
		return
	kitchen.claim(food)
	if food.lump.islands().size() > 1:
		var c := food.global_transform * food.heart()
		var parts := _part_ways(food)
		for o in parts:
			var out := o.global_transform * o.heart() - c
			out.y = 0.0
			out = out.normalized()
			o.linear_velocity = out * randf_range(0.28, 0.42) + Vector3.UP * randf_range(0.3, 0.6)
			o.angular_velocity = Vector3.UP.cross(out) * randf_range(9.0, 14.0) + Vector3.UP * randf_range(-4.0, 4.0)
		return
	press(food, Vector3.UP, randf_range(0.27, 0.33))
	var long := food.long_way().normalized()
	var at := food.global_transform * food.heart()
	var wide := food.span(long)
	var lean := 1.0 if randf() < 0.5 else -1.0
	for k in 4:                                             # cracks side by side: they lean this way and that, and never go across each other
		var n := (long.rotated(Vector3.UP, lean * [0.42, -0.10, 0.30, -0.34][k]) + Vector3.UP * randf_range(-0.6, 0.6)).normalized()
		mincer.chop([food], n, at + long * (wide.y - wide.x) * ([-0.27, -0.08, 0.10, 0.28][k] + randf_range(-0.02, 0.02)))
	mincer.shake([food])


## the same for everybody who sees it: paper flies when a bulb bursts, a clove cracks
func _burst(food: Food, at: Vector3) -> void:
	if food.traits.get("smash", false) and not _retold:
		flakes.throw(at, food.traits)
		Sfx.play("garlic", at, 0.8)


## Cuts a food without a knife: under a pestle, or because it falls apart. `side` and `at`: a flat cut through there, in the world.
## Whoever moves the food calls it, everybody sees it, friends who come later too. Gives back the new piece, or null if there
## is nothing to cut there. The bigger half stays the same thing
func part(food: Food, side: Vector3, at: Vector3) -> Food:
	if food.volume() < Food.LEAST or food.ops:
		return null
	var dir := food.side_into_whole(side)
	var d := dir.dot(food.into_whole(at))
	var ready := _ready_cut(food, dir, d)
	if ready:
		dir = ready.dir
		d = ready.d
	var parts := ready.parts if ready else food.lump.cut(dir, d)
	if parts.is_empty() or parts.over.volume < 2e-8 or parts.under.volume < 2e-8:
		return null
	if slits.has(food.id):
		_shut(food.id)
	var over: bool = parts.over.volume >= parts.under.volume
	var id := kitchen.new_id()
	var piece := _split(food, dir, d, id, over, kitchen.me(), parts)
	if kitchen.linked() and kitchen.multiplayer.get_peers():
		_hear_cut.rpc(food.id, food.cuts, dir, d, id, over)
	if food.traits.get("leaves", false):
		mincer.fall_apart(food, piece)
	_stay_on_board([food, piece] as Array[Food])
	through.emit(food, piece)
	return piece


## The knife is on its way down and will go through here. The sums for that are done meanwhile, on another core,
## so that a slow phone does not stop for them when the blade arrives
func prepare(food: Food, n: Vector3, at: Vector3) -> void:
	if slits.has(food.id) or food.holders or food.ops or food.traits.get("never", false):
		return
	var dir := food.side_into_whole(n)
	var r := Ready.new()
	r.lump = food.lump
	r.dir = dir
	r.d = dir.dot(food.into_whole(at))
	r.task = WorkerThreadPool.add_task(r.work, true, "cut")
	_tasks.append(r.task)
	_readies[food.id] = r


class Ready:
	var lump: Lump
	var dir: Vector3
	var d: float
	var parts := {}
	var task := -1

	func work() -> void:
		var q := lump.cut(dir, d)
		if not q.is_empty():
			q.over.hull(Vector3.ZERO)
			q.under.hull(Vector3.ZERO)
		parts = q


var _readies := {}
var _tasks: Array[int] = []
var _marks := {}


## what was worked out before, if the blade really came down where it was meant to
func _ready_cut(food: Food, dir: Vector3, d: float) -> Ready:
	var r: Ready = _readies.get(food.id)
	_readies.erase(food.id)
	if r == null or r.lump != food.lump or r.dir.dot(dir) < 0.9995 or absf(r.d - d) > 0.0012:
		return null
	if r.task in _tasks:
		WorkerThreadPool.wait_for_task_completion(r.task)
		_tasks.erase(r.task)
	return r


## With mouse or finger the knife also moves by itself, to where you aim. That never cuts: only a chop does, and only these foods.
## `on`: which way the hand goes on. What is left on that side stays where it is, the slice falls to the other
## `n` and `at`: the cut itself, where the fine line showed it. It lands exactly there, also when the arm is a little behind on a slow phone
## `from`: where the blade comes from, if it isn't above, see go_in()
## `sure`: they are cut right there even if the blade misses their simple body, which is a little smaller than their picture: a thin slice off the side
func mean_it(foods: Array[Food], on := Vector3.ZERO, n := Vector3.ZERO, at := Vector3.ZERO, from := Vector3.UP, sure := false) -> void:
	_meant_sure = sure
	_meant = Engine.get_process_frames()
	_meant_for = foods
	_meant_on = on
	_meant_n = n
	_meant_at = at
	_meant_from = from


## The knife goes into it from the side, as a bun is opened. Everything after that is the same as in any other cut: it opens behind the blade, and is
## two when the edge comes out over there. mean_it() has to be said before, and in every frame until then
func go_in(food: Food, knife: Item) -> void:
	if not slits.has(food.id):
		var e := edge_of(knife)
		_tool = knife.kind
		_bite(food, knife.global_transform, knife.global_transform * (e[0] as Vector3), knife.global_transform * (e[1] as Vector3))


## A job holds the blade askew on purpose, its point down and its middle so much higher. Said anew in every frame: it never outlives the stroke
func leans(by: float) -> void:
	_leans = by
	_leant = Engine.get_process_frames()


## a new stroke: what the last one went through can be cut again
func new_stroke() -> void:
	_skid.clear()


var _meant := -9
var _meant_sure := false
var _meant_for: Array[Food] = []
var _meant_on := Vector3.ZERO
var _meant_n := Vector3.ZERO
var _meant_at := Vector3.ZERO
var _meant_from := Vector3.UP


## the foods the edge touches
func _under(heel: Vector3, tip: Vector3) -> Array[Food]:
	var out: Array[Food] = []
	var but: Array[RID] = []
	for round in 8:
		var q := PhysicsRayQueryParameters3D.create(heel, tip, Item.LAYER, but)
		q.hit_from_inside = true
		var hit := kitchen.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			break
		but.append(hit.rid)
		if hit.collider is Food:
			out.append(hit.collider)
	return out


## the edge goes into a food: work out both halves now, show them as one piece that opens behind the blade
func _bite(food: Food, knife: Transform3D, heel: Vector3, tip: Vector3) -> void:
	_skid[food.id] = true
	if food.holders or food.left_alone() or food.traits.get("never", false) or food.volume() < (Food.LEAST if _count() < MOST else 4.0e-6):
		return
	var slicing := food in _meant_for and food.ops.is_empty() and _count() < MOST      # the last stub of a food gives real slices too
	if mincer.small(food) and not slicing:
		mincer.chop([food], knife.basis.x, (heel + tip) * 0.5)
		return
	var dir := food.side_into_whole(knife.basis.x)
	var d := dir.dot(food.into_whole((heel + tip) * 0.5))
	if kitchen.flat and _meant_n != Vector3.ZERO:
		dir = food.side_into_whole(_meant_n)
		d = dir.dot(food.into_whole(_meant_at))
	var span := food.lump.along(dir)
	if d - span.x < THIN or span.y - d < THIN:
		return
	var was := _ready_cut(food, dir, d)
	if was:
		dir = was.dir
		d = was.d
	var parts: Dictionary = was.parts if was else food.lump.cut(dir, d)
	if parts.is_empty() or parts.over.volume < 2e-8 or parts.under.volume < 2e-8:
		return
	_skid.erase(food.id)
	if _meant_sure and _above(food, dir, parts, heel, tip):
		return
	var s := Slit.new()
	s.food = food
	s.dir = dir
	s.d = d
	s.parts = parts
	s.from = _meant_from if kitchen.flat else Vector3.UP
	for l: PackedVector3Array in parts.loops:
		s.rim.append_array(l)
	var small := 1 if parts.over.volume >= parts.under.volume else 0
	s.sheet = Sheets.thin_half(food, dir, d, _tool)
	for k in 2:
		var l: Lump = parts.under if k else parts.over
		var m := MeshInstance3D.new()
		m.mesh = l.to_mesh(l.middle)
		m.transform = Transform3D(food.form, food.form * (l.middle - food.mid))
		var p: ShaderMaterial = food.skin.material_override.duplicate()
		p.set_shader_parameter("middle", l.middle)
		var way := -dir if k else dir
		p.set_shader_parameter("blade", Vector4(way.x, way.y, way.z, -d if k else d))
		p.set_shader_parameter("gape", float(food.traits.opens) * (1.7 if k == small else 0.3))
		p.set_shader_parameter("gape_most", 0.0055 if k == small else 0.0012)
		m.material_override = p
		food.add_child(m)
		s.skins.append(m)
		s.paints.append(p)
	food.skin.visible = false
	slits[food.id] = s
	food.kept = Time.get_ticks_msec() + 1500
	var but: Array[RID] = []
	for it in kitchen.items:
		if it is Food or it.holders:
			but.append(it.get_rid())
	var from := food.global_transform * food.heart()
	var under := food.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 0.3, 1 | Item.LAYER, but))
	if under:
		s.ground = under.position.y
	kitchen.claim(food)
	if not food.freeze:
		food.linear_velocity = Vector3.ZERO
		food.angular_velocity = Vector3.ZERO
	_deeper(s, heel, tip)
	bites.emit(food)


## is the blade still over the place where this cut begins?
func _above(food: Food, dir: Vector3, parts: Dictionary, heel: Vector3, tip: Vector3) -> bool:
	var a := food.into_whole(heel)
	var up := dir.cross(food.into_whole(tip) - a).normalized()
	if up.dot(food.into_whole(heel + Vector3.UP) - a) < 0.0:
		up = -up
	for l: PackedVector3Array in parts.loops:
		for q in l:
			if up.dot(q) > up.dot(a) - 0.0015:
				return false
	return true


func _deeper(s: Slit, heel: Vector3, tip: Vector3) -> void:
	if not is_instance_valid(s.food) or s.food.holders:
		_forget_slit(s)
		return
	var a := s.food.into_whole(heel)
	var b := s.food.into_whole(tip)
	var up := s.dir.cross(b - a).normalized()
	if up.dot(s.food.into_whole(heel + s.from) - a) < 0.0:
		up = -up
	var at := up.dot(a)
	var lo := INF
	var hi := -INF
	for q in s.rim:
		var y := up.dot(q)
		lo = minf(lo, y)
		hi = maxf(hi, y)
	if at > hi + 0.0015:                                    # lifted out again: it closes
		_shut(s.food.id)
		return
	s.deep = clampf((hi - at) / maxf(hi - lo, 0.0001), 0.0, 1.0)
	s.up = up
	for p in s.paints:
		p.set_shader_parameter("edge", Vector4(up.x, up.y, up.z, at))
	if s.sheet >= 0:
		s.limp = Sheets.bend(s.deep, hi - at)
		s.paints[s.sheet].set_shader_parameter("limp", s.limp)
	_hear(s, heel, tip)
	if at < lo + minf(TOUCH, (hi - lo) * 0.5) or s.from == Vector3.UP and (heel.y + tip.y) * 0.5 < s.ground + 0.0016 + (_leans if Engine.get_process_frames() - _leant < 2 else 0.0):
		_finish(s)


## Each food has its own sound under the knife: onions crunch coat by coat, a carrot cracks, meat only when you draw the blade
func _hear(s: Slit, heel: Vector3, tip: Vector3) -> void:
	var at := (heel + tip) * 0.5
	var along := absf((heel - s.heel).dot((tip - heel).normalized())) if s.heel != Vector3.INF else 0.0
	s.heel = heel
	s.place = at
	s.quiet -= get_process_delta_time()
	var t := s.food.traits
	match String(t.sound):
		"onion":
			if int(s.deep * 3.0) > int(s.heard * 3.0) or s.heard == 0.0:
				Sfx.play("knife_crisp", at, 0.45, 0.95 + s.deep * 0.2)
		"carrot", "hard":
			var deep: bool = t.sound == "hard"
			if s.heard == 0.0:
				Sfx.play("knife_dense" if deep else "cut", at, 0.5 if deep else 0.35, 0.82 if deep else 1.0)
			if s.deep >= float(t.snap) and s.heard < float(t.snap):
				Sfx.play("knife_crack", at, 0.55, 0.78 if deep else 1.0)
				Sfx.buzz(14 if deep else 9)
		"hollow":                                           # through one wall, and through the other
			if s.heard == 0.0 or s.deep >= 0.62 and s.heard < 0.62:
				Sfx.play("knife_crisp", at, 0.55, 0.92 if s.heard == 0.0 else 1.10)
				Sfx.buzz(6)
		"leaf":                                             # one leaf after the other
			if int(s.deep * 4.0) > int(s.heard * 4.0) or s.heard == 0.0:
				Sfx.play("knife_leaf", at, 0.5, 0.92 + s.deep * 0.25)
		"soft":
			if s.heard == 0.0:
				Sfx.play("knife_soft", at, 0.6)
		"wet":
			if s.heard == 0.0:
				Sfx.play("knife_wet", at, 0.6)
				Sfx.buzz(5)
		"dense":
			if s.heard == 0.0:
				Sfx.play("knife_dense", at, 0.6)
				Sfx.buzz(5)
		"meat":
			s.drawn += along + maxf(0.0, s.deep - s.heard) * 0.05
			if s.drawn > 0.012 and s.quiet <= 0.0:
				Sfx.play("knife_saw", at, clampf(0.35 + s.drawn * 6.0, 0.35, 0.8))
				Sfx.buzz(6)
				s.drawn = 0.0
				s.quiet = 0.20
	s.heard = maxf(s.deep, 0.001)


func _knock(food: Food, at: Vector3) -> void:
	Sfx.play("chop", at, {carrot = 0.55, onion = 0.5, hard = 0.6, dense = 0.45}.get(food.traits.sound, 0.3))


func _shut(id: int) -> void:
	_forget_slit(slits[id])


func _forget_slit(s: Slit) -> void:
	for id in slits.keys():
		if slits[id] == s:
			slits.erase(id)
	for m in s.skins:
		if is_instance_valid(m):
			m.queue_free()
	if is_instance_valid(s.food):
		s.food.skin.visible = true


## how deep my blade is in what it cuts right now, 0..1, and what that is
func bite() -> Slit:
	var most: Slit = null
	for id in slits:
		if most == null or slits[id].food.traits.hard > most.food.traits.hard:
			most = slits[id]
	return most


func _count() -> int:
	return kitchen.items.reduce(func(n: int, it: Item) -> int: return n + int(it is Food and (it.cuts > 0 or it.root != it.id)), 0)


## hands have pushed these into one heap, and there they stay, see Food.lie(). Everybody knows it: one of them may carry the board away
func lie(foods: Array[Food], bed: Item) -> void:
	var ids := PackedInt32Array()
	var seats: Array[Transform3D] = []
	for food in foods:
		if food.mine():
			food.lie(bed)
			ids.append(food.id)
			seats.append(food._bed_seat)
	if ids and kitchen.linked() and kitchen.multiplayer.get_peers():
		_hear_lie.rpc(ids, seats, bed.id if bed else -1)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_lie(ids: PackedInt32Array, seats: Array[Transform3D], bed: int) -> void:
	if ids.size() != seats.size() or ids.size() > 200 or not kitchen.cooks.has(multiplayer.get_remote_sender_id()):
		return
	for i in ids.size():
		var food := kitchen.thing(ids[i]) as Food
		if food and not food.mine() and seats[i].is_finite() and (bed < 0 or kitchen.thing(bed)):
			food.lies = true
			food._bed = kitchen.thing(bed) if bed >= 0 else null
			food._bed_seat = seats[i]


## does it lie on a cutting board?
func on_board(food: Food) -> bool:
	for it in kitchen.items:
		if it.kind == "board" and it.holders.is_empty():
			var q := it.global_transform.affine_inverse() * food.global_position
			var half: Vector3 = it.card.tray
			if absf(q.x) < half.x + 0.02 and absf(q.z) < half.z + 0.02 and q.y > 0.0 and q.y < 0.25:
				return true
	return false


## was this number ever given to a piece of what is still there?
func knows(id: int) -> bool:
	return _numbers.has(id)


# ---------------------------------------------------------------- through

func _finish(s: Slit) -> void:
	var food := s.food
	_forget_slit(s)
	var over: bool = s.parts.over.volume >= s.parts.under.volume      # the bigger half stays the same thing
	var on := food.side_from_whole(s.dir).dot(_meant_on)
	if kitchen.flat and absf(on) > 0.5:
		over = on > 0.0
	if food.on_body:                                        # what is nearer to the animal stays on it
		over = _keeps_over(food, s.dir, s.d)
	var id := kitchen.new_id()
	_stain(food, s.dir, s.d, over)
	var piece := _split(food, s.dir, s.d, id, over, kitchen.me(), s.parts, s.skins[0].mesh, s.skins[1].mesh)
	if kitchen.linked() and kitchen.multiplayer.get_peers():
		_hear_cut.rpc(food.id, food.cuts, s.dir, s.d, id, over)
	_skid[food.id] = true                                   # halves that roll against the blade are not cut a second time
	_skid[piece.id] = true
	if food.on_body:
		_came_off(food.on_body, food, piece)
	elif food.traits.get("leaves", false):
		var out := food.side_from_whole(s.dir if not over else -s.dir)
		piece.linear_velocity = Vector3(out.x, 0, out.z) * 0.22
		mincer.fall_apart(food, piece)
	else:
		_fall(food, piece, s.dir if not over else -s.dir)
	_stay_on_board(_part_ways(food) + _part_ways(piece))
	_knock(food, s.place)
	last = Time.get_ticks_msec()
	made += 1
	_spray(food, s.place)
	through.emit(food, piece)
	if s.sheet >= 0:
		sheets.off(food, piece, -s.dir if over else s.dir, s.up, Sheets.FOLD * smoothstep(0.05, 1.0, s.deep))


# ---------------------------------------------------------------- from an animal

## Where a part meets its animal is in Foods, `joint`: {at, out}, in the part's own space. Nothing said: where its zero point is
func _keeps_over(food: Food, dir: Vector3, d: float) -> bool:
	if food.on_body.has_method("keeps"):                    # it hangs on a string: what the string is round stays
		return food.on_body.keeps(food, dir, d)
	return dir.dot(food.traits.get("joint", {}).get("at", Vector3.ZERO)) > d


## The whole part comes off, right in its joint. Whoever moves the blade calls it, everybody sees it, friends who come later too
func take_off(food: Food) -> void:
	if food.on_body == null:
		return
	kitchen.claim(food)
	_take_off(food)
	if kitchen.linked() and kitchen.multiplayer.get_peers():
		_hear_off.rpc(food.id)
	last = Time.get_ticks_msec()
	made += 1


func _take_off(food: Food) -> void:
	if slits.has(food.id):
		_shut(food.id)
	var body := food.on_body
	_story.append([food.id, Vector3.ZERO, 0.0, food.id, true, food.root, food.kind, "off"])
	food.sit_on(null)
	_came_off(body, food, food)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_off(id: int) -> void:
	var food := kitchen.thing(id) as Food
	if food and food.on_body and kitchen.cooks.has(multiplayer.get_remote_sender_id()):
		_take_off(food)


## Is this part off its animal? Whoever builds the animal for a friend who has just come asks this before it hangs the part on again
func came_off(id: int) -> bool:
	return _story.any(func(s: Array) -> bool: return s[0] == id and s.size() == 8 and s[7] is String and s[7] == "off")


func _came_off(body: Item, part: Food, piece: Food) -> void:
	piece.home = _on_board()
	off_body.emit(body, part, piece)
	if piece.mine() and piece.holders.is_empty() and not piece.shelved and piece.inside == null and piece.pace().length() < 0.3:      # it comes away from the animal, not out of it like a cork
		piece.add_collision_exception_with(body)
		var out := part.side_from_whole(part.traits.get("joint", {}).get("out", Vector3.UP))
		var there := piece.global_position + out * 0.30
		var speed := 0.75 if kitchen.table_gap(Vector2(there.x, there.z)) <= 0.0 else 0.25        # not over the edge of the table
		piece.linear_velocity = out * speed + Vector3.UP * 0.80
		_find_ground.call_deferred(piece)
		await kitchen.get_tree().create_timer(0.7).timeout
		if is_instance_valid(piece) and is_instance_valid(body):
			piece.remove_collision_exception_with(body)


## Nobody took care of it: over a table it just drops, anywhere else it lands on the ground at the cook's feet, never in the fire
func _find_ground(piece: Food) -> void:
	if not is_instance_valid(piece) or not piece.mine() or piece.holders or piece.inside or piece.carrier or piece.shelved:
		return
	var p := piece.global_position
	var c := kitchen.my_cook()
	if c == null or kitchen.table_gap(Vector2(p.x, p.z)) <= 0.0:
		return
	var to := Vector3(c.place.x, p.y, c.place.y) - p
	to.y = 0.0
	var far := maxf(0.0, to.length() - 0.42)
	piece.fly(to.normalized() * far / 0.45 + Vector3.UP * 1.6, Vector3.UP.cross(to.normalized()) * 1.5)


## the place on the cutting board where a piece comes back to that fell off everything
func _on_board() -> Transform3D:
	for it in kitchen.items:
		if it.kind == "board":
			return Transform3D(Basis(), it.global_position + Vector3.UP * 0.06)
	return Transform3D(Basis(), Places.on_counter("board", 0.06).origin)


## the board remembers it
func _stain(food: Food, dir: Vector3, d: float, over: bool) -> void:
	if food.traits.has("stain") and food.inside == null:
		stains.mark(food, dir, d, food.side_from_whole(-dir if over else dir))


## a little juice from what is juicy
func _spray(food: Food, at: Vector3) -> void:
	var soup := kitchen.get_node_or_null("Liquids")
	if soup and float(food.traits.spray) > 0.0:
		soup.drops.splash(at, food.traits.wet, float(food.traits.spray), 0.012)


## The slice tips over, away from the blade, and leans on the ones before it. Nothing else moves: the blade has left it just enough room
func _fall(food: Food, piece: Food, dir: Vector3) -> void:
	var out := food.side_from_whole(dir)
	out.y = 0.0
	if out.length() < 0.3:                                  # cut flat: the upper half just lies there
		return
	out = out.normalized()
	var span := piece.lump.along(dir)
	var thick := span.y - span.x
	var tall := (piece.top() - (piece.global_transform * piece.heart()).y) * 2.0
	if thick < tall * 0.8:
		# just enough to carry its middle over its lower edge
		var lift := Vector2(thick, tall).length() * 0.5 - tall * 0.5
		var spin := 1.35 * float(piece.traits.falls) * sqrt(1.6 * 9.8 * lift) / (tall * 0.5)
		piece.angular_velocity = Vector3.UP.cross(out) * spin
		piece.linear_velocity = out * (spin * tall * 0.5 + 0.10)
	else:
		piece.linear_velocity = out * 0.09                     # a thick one only comes off the blade


## the same on everybody's table
func _split(food: Food, dir: Vector3, d: float, id: int, over: bool, who: int, parts := {}, mesh_over: Mesh = null, mesh_under: Mesh = null) -> Food:
	if parts.is_empty():
		parts = food.lump.cut(dir, d)
	if parts.is_empty():
		return null
	_story.append([food.id, dir, d, id, over, food.root, food.kind])
	_numbers[id] = true
	var stay: Lump = parts.over if over else parts.under
	var go: Lump = parts.under if over else parts.over
	var at := food.global_transform
	var to := Transform3D(Basis(), food.spot_of(stay.middle))
	var piece := _sprout(food, go, id, who)
	if food.cuts == 0 and food.traits.get("paper", false) and not _retold and not food.on_body and food.inside == null:      # its dry paper is off before the first slice falls
		flakes.throw(at * food.heart(), food.traits, food.kind)
		Sfx.play("garlic", at.origin, 0.35, 1.15)
	food.cuts += 1
	food.kept = Time.get_ticks_msec() + 1500
	piece.kept = food.kept
	food.reshape(stay, stay.middle, mesh_over if over else mesh_under)
	food.global_transform = at * to
	food.on_at = food.on_at * to
	food.hear(food.global_transform, Vector3.ZERO)
	food.reset_physics_interpolation()
	food.sleeping = false
	return piece


## a new piece with this shape, right where it was in the food
## `kind`: if it is something else that comes out of it, like a bone
func _sprout(food: Food, l: Lump, id: int, who: int, kind := "") -> Food:
	var piece := food.sprout() if kind == "" else Food.new()
	piece.lump = l
	piece.form = food.form
	piece.root = food.root
	if kind == "":                                           # what it went through before the cut
		piece.worn = food.worn
		piece.limp = food.limp
		piece.sag_way = food.sag_way
		piece.curled = food.curled
		piece.dusted = food.dusted
		piece.sauced = food.sauced
		piece.barred = food.barred.duplicate()
		piece.glazed = food.glazed.duplicate()
	piece.setup(kind if kind else food.kind, id, food.global_transform * Transform3D(Basis(), food.spot_of(l.middle)), kitchen)
	kitchen.add_item(piece)
	piece.set_boss(who)
	piece.reset_physics_interpolation()
	return piece


## A slice out of the middle of it, so thick, across its spine: for food that comes cut already, see burger/slices.gd
static func slab(kind: String, thick: float) -> Lump:
	var key := "%s %.4f" % [kind, thick]
	if not _slabs.has(key):
		var way := Vector3.ZERO
		way[int(Foods.ALL[kind].axis)] = 1.0
		_slabs[key] = (Foods.whole(kind).cut(way, -thick * 0.5).over as Lump).cut(way, thick * 0.5).under
	return _slabs[key]


static var _slabs := {}


## One such slice. Everybody who has it makes it by himself, from its number alone; to who comes later it is told like any other cut
func ready_slice(kind: String, id: int, at: Transform3D, thick: float) -> Food:
	var food := kitchen.make(kind, id, at) as Food
	_be_slab(food, thick)
	food.global_transform = at
	return food


func _be_slab(food: Food, thick: float) -> void:
	_story.append([food.id, Vector3.ZERO, thick, food.id, false, food.id, food.kind, "slab"])
	_numbers[food.id] = true
	food.set_meta("slab", thick)
	var l := slab(food.kind, thick)
	food.cuts = 1
	food.form = Basis()
	food.reshape(l, l.middle)
	food.reset_physics_interpolation()


## What has a room inside can fall in more than two pieces: a slice out of the middle is two strips. Whoever cut it says so
func _part_ways(food: Food) -> Array[Food]:
	var out: Array[Food] = [food]
	if not food.traits.get("hollow", false) or food.on_body:
		return out
	var l := food.lump.islands()
	if l.size() < 2:
		return out
	var ids := PackedInt32Array()
	for i in l.size() - 1:
		ids.append(kitchen.new_id())
	var count := food.cuts
	_apart(food, ids, kitchen.me(), l)
	if kitchen.linked() and kitchen.multiplayer.get_peers():
		_hear_apart.rpc(food.id, count, ids)
	for i in ids:
		out.append(kitchen.thing(i) as Food)
	return out


func _apart(food: Food, ids: PackedInt32Array, who: int, l: Array[Lump] = []) -> bool:
	if l.is_empty():
		l = food.lump.islands()
	if l.size() != ids.size() + 1:
		return false
	if food.cuts == 0 and food.traits.get("smash", false):   # nobody cut it, it burst
		l.assign(l.map(func(o: Lump) -> Lump: return o.peeled(0.026)))
	_story.append([food.id, ids, 0.0, ids[0], true, food.root, food.kind, "apart"])
	for i in ids.size():
		_numbers[ids[i]] = true
		_story[-1][3] = ids[i]
		_skid[_sprout(food, l[i + 1], ids[i], who).id] = true
	var at := food.global_transform * Transform3D(Basis(), food.spot_of(l[0].middle))
	if food.cuts == 0:                                      # nobody cut it, it burst: what is left with its number is a piece like the others
		food.cuts = 1
		_burst(food, food.global_position + Vector3.UP * 0.03)
	food.reshape(l[0], l[0].middle)
	food.global_transform = at
	food.hear(at, Vector3.ZERO)
	food.reset_physics_interpolation()
	food.sleeping = false
	return true


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_apart(id: int, count: int, ids: PackedInt32Array) -> void:
	_when_here(_heard_apart.bind(multiplayer.get_remote_sender_id(), id, count, ids))


func _heard_apart(who: int, id: int, count: int, ids: PackedInt32Array) -> void:
	var food := kitchen.thing(id) as Food
	if not kitchen.cooks.has(who) or ids.is_empty() or ids.size() > 12:
		return
	if _catching and Array(ids).any(func(i: int) -> bool: return kitchen.thing(i) != null):
		return
	if food == null or food.cuts != count or Array(ids).any(func(i: int) -> bool: return kitchen.thing(i) != null) or not _apart(food, ids, who):
		_differ()


## Who is only just coming in hears already what the others cut, and the kitchen, one long message, can arrive after that. So it waits here, and
## what isn't in the kitchen yet is cut as soon as it stands: else two slices stayed one piece for a friend who came while somebody sliced a loaf
func _when_here(what: Callable) -> void:
	if kitchen.knows():
		_catch_up()
		what.call()
	elif _early.size() < 400:
		_early.append(what)


func _catch_up() -> void:
	if _early.is_empty() or _catching:
		return
	_catching = not kitchen.host()
	for what: Callable in _early if _catching else [] as Array[Callable]:
		what.call()
	_catching = false
	_early.clear()


var _early: Array[Callable] = []
var _catching := false


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_cut(id: int, count: int, dir: Vector3, d: float, new_id: int, over: bool) -> void:
	_when_here(_heard_cut.bind(multiplayer.get_remote_sender_id(), id, count, dir, d, new_id, over))


func _heard_cut(who: int, id: int, count: int, dir: Vector3, d: float, new_id: int, over: bool) -> void:
	var food := kitchen.thing(id) as Food
	if not dir.is_finite() or not is_finite(d) or absf(dir.length_squared() - 1.0) > 0.01 or not kitchen.cooks.has(who):
		return
	if _catching and (kitchen.thing(new_id) or food and food.cuts >= count):
		return                                               # it was in the kitchen already
	if food == null or food.cuts != count - 1 or kitchen.thing(new_id):
		_differ()
		return
	if slits.has(id):
		_shut(id)
	_stain(food, dir, d, over)
	var piece := _split(food, dir, d, new_id, over, who)
	if piece == null:
		_differ()
		return
	if food.on_body:
		_came_off(food.on_body, food, piece)
	_knock(food, food.global_position)


## all chops of one food are one line of the story, and always its last: what is chopped small is never cut in two any more
func remember_chops(food: Food) -> void:
	for i in range(_story.size() - 1, -1, -1):
		if _story[i].size() == 8 and _story[i][7] == "chops" and _story[i][0] == food.id:
			_story[i][1] = food.ops
			return
	_story.append([food.id, food.ops, 0.0, food.id, true, food.root, food.kind, "chops"])


## the newest line of the story, see _story. A new piece finds in it what it was cut from
func last_cut() -> Array:
	return _story[-1] if _story else []


## two tables that don't match: the host's counts
func _differ() -> void:
	if kitchen.host():
		_say_all.rpc(pack(), _alive())
	elif kitchen.linked():
		_ask_all.rpc_id(1)


@rpc("any_peer", "reliable", "call_remote", 4)
func _ask_all() -> void:
	if kitchen.host():
		_say_all.rpc_id(multiplayer.get_remote_sender_id(), pack(), _alive())


@rpc("authority", "reliable", "call_remote", 4)
func _say_all(story: Array, alive: PackedInt32Array) -> void:
	var places := {}
	for it in kitchen.items:
		if it is Food:
			places[it.id] = it.global_transform
	unpack(story)
	for it in kitchen.items.duplicate():                    # what was eaten since then
		if it is Food and not it.id in alive:
			kitchen.remove_item(it.id)
	for it in kitchen.items:
		if it is Food and places.has(it.id):
			it.global_transform = places[it.id]
			it.reset_physics_interpolation()


# ---------------------------------------------------------------- coming late, starting over

func pack() -> Array:
	var roots := {}                                         # nobody has to hear how something was cut that is eaten by now
	for it in kitchen.items:
		if it is Food:
			roots[it.root] = true
	_story = _story.filter(func(s: Array) -> bool: return roots.has(s[5]))
	_numbers.clear()
	for s: Array in _story:
		_numbers[s[3]] = true
		if s.size() == 8 and s[7] is String and (s[7] == "apart" or s[7] == "bone"):
			for i: int in s[1]:
				_numbers[i] = true
	return _story.duplicate(true)


func _alive() -> PackedInt32Array:
	var out := PackedInt32Array()
	for it in kitchen.items:
		if it is Food:
			out.append(it.id)
	return out


func unpack(story: Array) -> void:
	_whole_again()
	_retold = true
	for s in story:
		if not s is Array or s.size() < 7 or not Foods.has(s[6]):
			continue
		if kitchen.thing(s[5]) == null:                       # it is eaten, but not all of its pieces are
			kitchen.make(s[6], s[5], Transform3D(Basis(), Vector3(0, Kitchen.TOP + 0.3, 0)))
		var food := kitchen.thing(s[0]) as Food
		if food == null:
			continue
		if s.size() == 7:
			_split(food, s[1], s[2], s[3], s[4], 1)
		elif s[7] == "press":
			_press(food, s[1], s[2])
		elif s[7] == "apart":
			_apart(food, s[1], 1)
		elif s[7] == "bone":
			if boning.can(food):
				boning.apart(food, s[1], 1)
		elif s[7] == "knock":
			knocking.apart(food, s[1][0], 1)
		elif s[7] == "slab":
			_be_slab(food, s[2])
		elif s[7] == "off":
			_story.append(s)
			if food.on_body:
				food.sit_on(null)
		elif s[7] == "chops":
			for op: Vector4 in s[1]:
				mincer._add(food, op)
		elif Foods.has(s[7]):
			_story.append(s)
			food.born = s[7]
			if food.kind != s[6]:
				food.turn_into(s[6])
				turned.emit(food)
	_retold = false


func _whole_again() -> void:
	stains.clean()
	knocking.forget()
	for id in slits.keys():
		_shut(id)
	_story.clear()
	_numbers.clear()
	mincer.forget()
	for it in kitchen.items.duplicate():
		if it is Food:
			if it.root != it.id:
				kitchen.remove_item(it.id)
			elif it.kind != it.born:
				it.turn_into(it.born)
			elif it.has_meta("slab"):                          # this one has never been whole
				_be_slab(it, it.get_meta("slab"))
			elif it.cuts > 0 or it.form != Basis() or it.ops:
				it.whole()


func tidy() -> void:
	_whole_again()
	if kitchen.linked() and kitchen.multiplayer.get_peers():
		_say_fresh.rpc()


@rpc("authority", "reliable", "call_remote", 4)
func _say_fresh() -> void:
	_whole_again()


func _exit_tree() -> void:
	for t in _tasks:
		WorkerThreadPool.wait_for_task_completion(t)
	_tasks.clear()
	Foods.forget()
