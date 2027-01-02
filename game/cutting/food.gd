class_name Food
extends Item
## A vegetable, or any piece of one. Its shape is a Lump, so it can be cut in two wherever the blade goes,
## and each half is a thing like any other: it falls, rolls, can be taken, cut again and thrown in the pot.

const LEAST := 0.35e-6           # cubic metres: smaller than this is not cut any more

var lump: Lump
var mid := Vector3.ZERO          # my zero point, seen in the whole vegetable
var form := Basis()              # how I was pressed: from the shape I grew in to the one I have now, see Cuts.press()
var cuts := 0                    # how often I was cut: friends compare this
var root := -1                   # the number of the vegetable I came from
var born := ""                   # what I was before I became another food, see turn_into()
var density := 1000.0
var colour_out := Color.WHITE
var traits := {}
var steady := Vector3.INF        # while it is cut: where the blade is. The left hand keeps to the other side
var steady_way := Vector3.LEFT   # which way is away from the blade, in the world
var dice: Dice                    # chopped smaller, I am many chips: this is how they lie, see Mincer
var ops := PackedVector4Array()   # every chop that made them
var ops_shown := 0                # and how many of these can be seen by now
var shrunk := 1.0                 # its water is gone: so much smaller its chips look
var worn := Vector3(1, 1, 0)      # cooking changed its shape: how wide and how high it is now, and how ragged, see Nature.shape
var limp := 0.0                   # 0 firm .. 1 it lies down over whatever is under it
var carried := false              # water carries it: soft, but it doesn't hang
var sags := 1                     # which axis of its box it sank down along
var sag_way := Vector3.UP         # and that axis, in its own space
var ringed := false              # its rings are single ones
var strewn := 0.0                # and somebody has stirred them apart, 0 to 1
var curled := 0.0                # its edge stands so much higher than its middle
var _nature := Vector4.ZERO      # glassy, blistered, split, wilted: see Nature.look()
var scattered := 0.0              # 0: the chips lie together .. 1: each on its own
var stays_scattered := false
var on_body: Item                 # the animal I am still a part of. Only the cleaver takes me off, see Cuts.take_off()
var on_at := Transform3D()        # and where I sit there
var _paint: ShaderMaterial
var _smooth: Array[CollisionShape3D] = []
var _hull: CollisionShape3D       # a piece has edges: flat faces to lie on
var _bulk := false                # a whole one whose simple shape is much slimmer than its look, see _juts()
var _pts := PackedVector3Array()  # its outermost points
var _half := Vector3.ONE * 0.02  # half size of the box around it
var _seen := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)      # how it lay when somebody last asked for its outline
var _rim := PackedVector2Array() # that outline from above, in the world, and how high up and low down it goes
var _rise := Vector2.ZERO
var _grown_pts := PackedVector3Array()      # the same two before cooking changed them
var _grown_half := Vector3.ONE * 0.02
var _bodied := Vector3(1, 1, 0)  # the shape its body was last made for
var _turn := Basis()             # how that box lies in it
var _thin := 0.02
var _still_until := 0            # see keep_still(), milliseconds
var _alone_until := 0            # see leave_alone(), milliseconds
var _pinned := false
var lies := false                 # part of a heap that hands have pushed together: see lie()
var _bed: Item                    # the board it lies on, or null
var _bed_seat := Transform3D()    # and where there
var _lain := 0.0
var _heard := 0                   # how many had left their heaps when I last looked at what holds me up
static var _left := 0
var _marked := false
var dusted := Color(0, 0, 0, 0)     # what was strewn over it, and a sauce that sticks to it. a: how thick
var sauced := Color(0, 0, 0, 0)
var crusted := []                 # what sticks to it all round: what set_crust() was told last
var glazed := []                  # what a brush left on it: [colour, a: how sweet, how thick on each side of its box, how that box lay in it, how many cuts there were], see set_glaze()
var barred := []                  # the lines a grate burnt into it, see set_bars()
var seeds := false                # I am only what was in it: many small bodies side by side, see Knocking
var _grown := false               # no knife has been through me: only asked for what can be smashed


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:                       # its other shapes hang nowhere, so nobody else puts them away
		if _making >= 0:
			WorkerThreadPool.wait_for_task_completion(_making)
		for c in _smooth + [_hull]:
			if is_instance_valid(c) and c.get_parent() == null:
				c.free()


func _dress() -> void:
	born = kind
	skin = MeshInstance3D.new()
	add_child(skin)
	_be()
	_hull = CollisionShape3D.new()
	if lump == null:
		whole()
	else:
		reshape(lump, lump.middle)


## what my kind says about me
func _be() -> void:
	traits = Foods.ALL[kind]
	density = traits.density
	colour_out = traits.out
	card = Cards.all[kind]
	var had := get_children()
	ShapeMath.add_bodies(card.solid, self)                  # a whole one rolls on a smooth simple shape
	for c in get_children():
		if c is CollisionShape3D and not c in had:
			_smooth.append(c)


## I am another food from now on, a carp that was opened. Same number, same place, whole and uncut.
## Friends have to hear of it: ask Cuts.turn_into()
func turn_into(k: String) -> void:
	var was := _paint
	kind = k
	for c in _smooth:
		if c.get_parent():
			remove_child(c)
		c.queue_free()
	_smooth.clear()
	_be()
	_paint = null
	skin.visible = true
	whole()
	for n: String in ["cooked", "over", "wet"]:
		if was and was.get_shader_parameter(n) != null:
			_paint.set_shader_parameter(n, was.get_shader_parameter(n))


const CREEPS := 0.15              # m/s: slower than this nothing round rolls on over wood
const HELD := 25.0
const DRAGS := 12.0               # held only against turning it still rolls down a board that leans by two degrees, 4 cm a second, and never falls asleep
var _creeping := 0.0              # so many seconds already
var _rolls := -1.0                # how hard it was to roll before it was held, -1: it isn't

func _ready() -> void:
	angular_damp = _calm()


## A carrot on a board that leans a little would roll off it, slowly and without an end. So what only creeps any more is held
func _stop_creeping(dt: float) -> void:
	_creeping = _creeping + dt if not freeze and mine() and linear_velocity.length_squared() < CREEPS * CREEPS else 0.0
	if (_creeping > 0.2) != (_rolls >= 0.0):
		if _rolls < 0.0:
			_rolls = angular_damp
			angular_damp = maxf(HELD, _rolls)
			linear_damp = DRAGS
		else:
			angular_damp = _rolls
			_rolls = -1.0
			_let_go()


## in a hand or thrown it is not held by the wood any more. Something else may have set its own by now: see homeward.gd
func _let_go() -> void:
	if linear_damp == DRAGS:
		linear_damp = 0.15


## flung from where it lay: the wood lets go at once, or the first picture takes a fifth of its speed
func fly(v: Vector3, spin: Vector3) -> void:
	_creeping = 0.0
	if _rolls >= 0.0:
		angular_damp = _rolls
		_rolls = -1.0
	_let_go()
	super(v, spin)


## a long thing or a piece rolls a little and then lies still. A round slice never gets as far as the edge of the table
func _calm() -> float:
	return (6.0 if lump.volume < Heap.BIT else 2.0) if lump != Foods.whole(kind) else 3.5 if traits.axis == 2 else 0.9


## Nothing pushes it for a moment: a food lies still while somebody cuts it. Say it again every frame
func keep_still() -> void:
	_still_until = Time.get_ticks_msec() + 200
	if not _pinned:
		_pinned = true
		freeze_mode = RigidBody3D.FREEZE_MODE_STATIC            # its middle moves when it is cut: that must not push the slice
		settle()


## Hands have pushed it into a heap with others. There it stays as it is, half in between its neighbours, until somebody takes it or takes the
## board away: its simple body alone would push them all apart again. `bed`: the board, or null
func lie(bed: Item) -> void:
	lies = true
	_bed = bed
	if bed and bed.card.has("tray"):
		var into: float = bed.global_position.y + bed.card.tray.y - _lowest()
		if into > 0.0 and into < 0.04:                          # the others had pressed it into the wood
			global_position.y += into
	_bed_seat = bed.global_transform.affine_inverse() * global_transform if bed else global_transform
	_lain = 0.0
	_heard = _left
	keep_still()


func _stays_lying() -> bool:
	if not lies:
		return false
	if _bed == null:
		return global_position.distance_squared_to(_bed_seat.origin) < 1e-5
	return is_instance_valid(_bed) and (_bed.global_transform * _bed_seat).origin.distance_squared_to(global_position) < 1e-5


## what was below it has been taken: it sinks onto what is left there
func _sink_in() -> void:
	if _heard == _left:
		return
	_heard = _left
	if not mine() or _bed == null:
		return
	var wood: float = _bed.global_position.y + _bed.card.tray.y if _bed.card.has("tray") else _bed.global_position.y
	var own := low() - wood
	if own < 0.002:
		return
	var under := 0.0
	for o: Food in kitchen.every(Food):
		if o != self and o.lies and o._bed == _bed and Vector2(o.global_position.x - global_position.x, o.global_position.z - global_position.z).length() < (o._wide + _wide) * 0.65:
			var l := o.low() - wood
			if l < own - 0.0005:
				under = maxf(under, l + (o.top() - o.low()) * 0.45)
	if under < own - 0.002:
		var tween := create_tween()
		var to := position - Vector3.UP * (own - under)
		_bed_seat = _bed.global_transform.affine_inverse() * Transform3D(global_basis, to)
		_lain = -0.3
		lies = false
		keep_still()
		tween.tween_property(self, "position", to, 0.03 + (own - under) * 2.0).set_ease(Tween.EASE_IN)
		tween.tween_callback(func() -> void:
			if holders.is_empty() and inside == null and carrier == null:
				lie(_bed)
				_left += 1)


func _own_freeze() -> bool:
	return _pinned


func _dozes() -> bool:
	return not _pinned and get_script() == Food


## Pressed flat along `own`, a direction in my own space: `much` times as high, and as much wider. Friends have to hear of it: ask Cuts.press()
func press(own: Vector3, much: float) -> void:
	var low := _lowest()
	var side := 1.0 / sqrt(much)
	var flat := Basis(Vector3(side, 0, 0), Vector3(0, side, 0), Vector3(0, 0, side))
	for k in 3:
		flat[k] += own * (own[k] * (much - side))
	form = flat * form
	reshape(lump, mid)
	if mine() and holders.is_empty():                        # its underside stays where it was
		global_position.y += low - _lowest()
		reset_physics_interpolation()


func _lowest() -> float:
	return _lies_so().x


## Its outline from above, in the world: a dozen points instead of hundreds. Everybody who cuts asks for it in every picture, for all
## that lies there: as long as it doesn't move it is the same one
func rim() -> PackedVector2Array:
	_lies_so()
	return _rim


func _lies_so() -> Vector2:
	var t := global_transform
	if t != _seen:
		_seen = t
		_rise = Vector2(INF, -INF)
		var flat := PackedVector2Array()
		for q in t * _pts:
			flat.append(Vector2(q.x, q.z))
			_rise = Vector2(minf(_rise.x, q.y), maxf(_rise.y, q.y))
		_rim = Geometry2D.convex_hull(flat) if flat.size() > 3 else flat
		if _rim.is_empty():
			_rim = flat
	return _rise


func _new_shape() -> void:
	_seen = Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)


## No knife goes through it for a moment, on this table: its shape is changing. Say it again every frame
func leave_alone() -> void:
	_alone_until = Time.get_ticks_msec() + 200


func left_alone() -> bool:
	return Time.get_ticks_msec() < _alone_until


## I am a part of this animal and move with it, at this place. null: I am a thing of my own from now on
func sit_on(body: Item, at := Transform3D()) -> void:
	on_body = body
	on_at = at
	set_process(body != null)
	if body:
		_follow_body()
	shelve(body != null)
	reset_physics_interpolation()


func _process(_dt: float) -> void:
	if on_body == null:
		set_process(false)
	elif not is_instance_valid(on_body):
		on_body = null
		shelve(false)
	else:
		_follow_body()


func _follow_body() -> void:
	global_transform = (on_body.drawn() * on_at).orthonormalized()


var _flies := false              # it falls or rolls, and a friend's computer moves it

## What a friend drops goes through everything here until it lies: their computer already knows what it bounces off. Here it would be a
## thing nobody can stop, and a handful of slices on their way into a pot threw the ladle out of it and shook the pot
func hear(at: Transform3D, v: Vector3) -> void:
	super.hear(at, v)
	if v.length_squared() > 0.09 and not mine():
		_fly(true)


func _fly(yes: bool) -> void:
	if _flies != yes:
		_flies = yes
		settle()


func settle() -> void:
	if lies and (holders or inside or carrier and carrier != _bed):
		lies = false
		_left += 1
	super.settle()
	if _bulk:
		_count(_lies_free())
	if worn != _bodied and not afloat and dice == null and _hull:       # it was cooked in a pan or a pot and is a thing of its own again
		_body_worn()
	if _flies and (mine() or on_body):                       # what was hung up somewhere doesn't fly any more, or a friend's brush went through the roast
		_flies = false
	if _flies and collision_layer == LAYER:
		collision_layer = 0
	if on_body:                                              # drawn where the animal is, every frame, and nothing pushes it
		shelved = true
		freeze = true
		collision_mask = 0
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		return
	if _pinned and not freeze:
		freeze = true


func _physics_process(dt: float) -> void:
	if lies and carrier == null and not _pinned and mine():
		if _stays_lying():                                       # the board was carried somewhere, and stands again
			keep_still()
		else:
			lies = false
	if _pinned and Time.get_ticks_msec() > _still_until and not _stays_lying():
		_pinned = false
		lies = false
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		settle()
	super._physics_process(dt)
	if not sleeping or freeze:
		_stop_creeping(dt)
	if lies and carrier == null:
		_lain += dt
		quiet = maxf(0.0, _lain)                                # nothing to tell the others, as long as it lies there
		_sink_in()
	if _flies and (_goal_v.length_squared() < 0.04 or _goal_age > 0.3) and global_position.distance_squared_to(_goal.origin) < 1e-5:      # it lies, here too
		_fly(false)
	if inside and inside.piled:                              # the others know where it sits: it needs no messages
		quiet = 1.0


## a fine line all around it, where the blade will go through. `dir`: the blade's side, in the whole vegetable
func mark(dir: Vector3, d: float) -> void:
	_marked = true
	_paint.set_shader_parameter("mark", Vector4(dir.x, dir.y, dir.z, d))


func unmark() -> void:
	if _marked:
		_marked = false
		_paint.set_shader_parameter("mark", Vector4())


## the other half when I am cut, before it has its shape. A food with a memory of its own gives it on here
func sprout() -> Food:
	var f := Food.new()
	f.shrunk = shrunk
	return f


# ------------------------------------------------------------ what cooking does to its shape

const MESH := 0.0065             # a limp piece needs corners this close, metres, or it can't lie down over another one
const MESHED := 0.30             # so limp it gets them

## It gives way: `done` as everywhere, `gone`: what part of its water, `melted`: what part of it is sauce. `wet`: it lies in a soup.
## What a food does is in cooking/nature.gd, here it is only drawn, and its body changes with it
func wear(done: float, gone: float, melted: float, wet := false) -> void:
	if on_body:
		return
	var to := _shape_of(done, gone, melted, wet)
	var soft := _soft_of(done, to, melted, wet)
	var skin_now := Nature.look(kind, done, melted)
	if skin_now.distance_squared_to(_nature) > 0.0004:
		_nature = skin_now
		_paint.set_shader_parameter("nature", skin_now)
	carried = wet
	if dice or ops:
		set_shrunk(pow(to.x * to.x * to.y, 1.0 / 3.0))
		limp = soft
		_paint.set_shader_parameter("chip_limp", soft)
		return
	_sink(Vector3.UP * (global_basis if is_inside_tree() else Basis()))
	if absf(to.x - worn.x) < 0.004 and absf(to.y - worn.y) < 0.006 and absf(soft - limp) < 0.015 and absf(to.z - worn.z) < 0.02:
		return
	worn = to
	limp = soft
	curled = Nature.curl(kind, done) * maxf(_grown_half[(sags + 1) % 3], _grown_half[(sags + 2) % 3]) * 0.30 * smoothstep(0.45, 0.25, _grown_half[sags] / maxf(_wide, 0.001))
	_look_worn()
	_take_shape()


## a part of an animal keeps its bones, see Limb
func _shape_of(done: float, gone: float, melted: float, wet: bool) -> Vector3:
	return Nature.shape(kind, done, gone, melted, wet)


func _soft_of(done: float, shape: Vector3, melted: float, wet: bool) -> float:
	return maxf(Nature.soft(kind, done, wet), shape.z if Nature.of(kind).runs > 0.0 else melted)


## which way it goes down: a slice always gets thinner, a chunk sinks along whatever looks up. `up`: in its own space
func _sink(up: Vector3) -> void:
	var thin := _grown_half.min_axis_index()
	var others := (_grown_half[(thin + 1) % 3] + _grown_half[(thin + 2) % 3]) * 0.5
	if _grown_half[thin] < others * 0.62:
		if sags != thin:
			_sink_along(thin)
		return
	if worn.x != 1.0 and absf(_turn[sags].dot(up)) > 0.55:    # it lies on the same side as before, or on the opposite one
		return
	var best := 0
	for i in 3:
		if absf(_turn[i].dot(up)) > absf(_turn[best].dot(up)):
			best = i
	if best != sags:
		_sink_along(best)


func _sink_along(i: int) -> void:
	sags = i
	sag_way = _turn[i]
	worn.z = -1.0                                            # look again


func _look_worn() -> void:
	var half := _grown_half
	_paint.set_shader_parameter("curled", curled)
	_paint.set_shader_parameter("rings", clampf(0.22 * smoothstep(0.35, 0.9, limp) + strewn, 0.0, 1.0))
	_paint.set_shader_parameter("worn", worn)
	_paint.set_shader_parameter("slump", Vector4(_turn[sags].x, _turn[sags].y, _turn[sags].z, limp * (0.25 if carried and _nature.w <= 0.0 else 1.0)))
	_paint.set_shader_parameter("slump_at", heart())
	_paint.set_shader_parameter("slump_size", Vector2(half[sags] * worn.y, maxf(half[(sags + 1) % 3], half[(sags + 2) % 3]) * worn.x))
	_paint.set_shader_parameter("own_luck", fposmod(id * 0.618034, 1.0) * 6.2832)
	if (limp > MESHED or curled > 0.0008) and not _fine:
		_refine()


## where a place of it is now, in its own space
func _sunk(q: Vector3) -> Vector3:
	var c := heart()
	var a := _turn[sags]
	var h := (q - c).dot(a)
	return c + (q - c - a * h) * worn.x + a * h * worn.y


## a place of the whole vegetable in my own space, as it lies now
func spot_of(w: Vector3) -> Vector3:
	var q := form * (w - mid)
	return _sunk(q) if dice == null and (worn.x != 1.0 or worn.y != 1.0) else q


## and where it was before
func _unsunk(q: Vector3) -> Vector3:
	var c := heart()
	var a := _turn[sags]
	var h := (q - c).dot(a)
	return c + (q - c - a * h) / worn.x + a * h / worn.y


## its box and its outermost points go with it. The body that others bump into only when it is a thing of its own
func _take_shape() -> void:
	if has_meta("shape") and not has_meta("uneaten"):
		remove_meta("shape")
	_half = _grown_half * worn.x
	_half[sags] = _grown_half[sags] * worn.y
	_pts = _grown_pts.duplicate()
	for i in _pts.size():
		_pts[i] = _sunk(_pts[i])
	_new_shape()
	_wide = maxf(_half.x, maxf(_half.y, _half.z))
	_thin = minf(_half.x, minf(_half.y, _half.z)) * 2.0
	_body_worn()


func _body_worn() -> void:
	if afloat or on_body or absf(worn.x - _bodied.x) + absf(worn.y - _bodied.y) < 0.03:
		return
	var low := 0.0
	var mine_ := is_inside_tree() and mine() and holders.is_empty() and inside == null and carrier == null
	if mine_:
		low = _lowest_of(_grown_pts, _bodied)
	_bodied = worn
	_bulk = false
	_hull.shape = _solid(_pts, _turn, traits.get("leaves", false))
	_count(true)
	card = _piece_card()
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = heart()
	angular_damp = 6.0
	_let_go()
	_rolls = -1.0
	if mine_:                                                # its underside stays where it was
		global_position.y += low - _lowest()
		reset_physics_interpolation()


const FLAT := 0.0015              # a side that bulges by less than this is flat for the engine,
const BED := 0.004                # and by less than this the two sides a thing lies down on. A bundle of leaves lies down on all its tips, see _solid()

## The body of something cooked. The engine holds it only by the one face that looks most straight down. A side made of a few faces that are almost
## in line gives it a small one at the rim, now here, now there: a flat thing then wobbles itself down into the table. So such a side is one face.
## Fresh pieces don't get it: they lie tight beside each other on the board, and there a millimetre more pushes the row apart
static func _solid(pts: PackedVector3Array, turn: Basis, leaves := false) -> ConvexPolygonShape3D:
	var p := pts.duplicate()
	var wide := Vector3.ZERO
	for i in 3:
		var lo := INF
		var hi := -INF
		for q in p:
			lo = minf(lo, q.dot(turn[i]))
			hi = maxf(hi, q.dot(turn[i]))
		wide[i] = hi - lo
	var thin := wide.min_axis_index()
	var bed := wide[thin] * 0.4 if leaves else minf(BED, wide[thin] * 0.25)
	for i in 6:
		var n := i % 3
		var a := turn[n] * (1.0 if i < 3 else -1.0)
		var far := -INF
		for q in p:
			far = maxf(far, q.dot(a))
		var from := far - (bed if n == thin else minf(FLAT, wide[n] * 0.1))
		for j in p.size():
			var d := p[j].dot(a)
			if d > from:
				p[j] += a * (far - d)
	var h := ConvexPolygonShape3D.new()
	h.points = p
	h.margin = 0.0008
	return h


## Which shapes are its body: its simple ones, or its edges. Only those that count are children: the hands look at all of them
func _count(edges: bool) -> void:
	for yes: bool in [true, false]:                          # first what comes, then what goes: it never is without a body
		for c: CollisionShape3D in _smooth + [_hull]:
			var counts := edges == (c == _hull)
			if yes and counts and c.get_parent() == null:
				add_child(c)
			elif not yes and not counts and c.get_parent():
				remove_child(c)


## Nothing has to hold it up in a hand, on a hook or in a pot: there it is as slim as its simple shape, and doesn't cover what is beside it
func _lies_free() -> bool:
	return holders.is_empty() and inside == null and carrier == null and on_body == null and not shelved


## what it will lie on once the hand lets go of it
func bedding() -> Array:
	return [_hull] if _bulk else super.bedding()


## The side it is laid down on is a seat, or a neck that stands on the one lowest point of its edge falls over and rolls off the table
static func _seated(pts: PackedVector3Array) -> PackedVector3Array:
	var p := pts.duplicate()
	var lo := INF
	var hi := -INF
	for q in p:
		lo = minf(lo, q.y)
		hi = maxf(hi, q.y)
	for i in p.size():
		if p[i].y < lo + minf(SEAT, (hi - lo) * 0.2):
			p[i].y = lo
	return p


const SEAT := 0.018
const JUTS := 0.0135
static var _jutting := {}

## The simple shape of a leg, a neck or a fish is much slimmer than what you see: it lay with its shank in the wood. Whoever reaches so far out of
## it on a side it can lie on has the body of its look, and whoever has a part that lies far outside, askew. A long one doesn't stand on its ends,
## and an onion rolls, stalk or not
func _juts() -> bool:
	if not _jutting.has(kind):
		var solid: Array = Cards.all[kind].solid
		var most := 0.0
		if not traits.get("leaves", false) and not solid.any(func(s: Dictionary) -> bool: return s.has("egg")):
			var long := _half.max_axis_index()
			var next := maxf(_half[(long + 1) % 3], _half[(long + 2) % 3])
			for i in 6:
				if i % 3 == long and _half[long] > next * 1.6:
					continue
				var a := _turn[i % 3] * (1.0 if i < 3 else -1.0)
				var far := -INF
				for p in _pts:
					far = maxf(far, p.dot(a))
				most = maxf(most, far - ShapeMath.far(solid, a))
			if Array(_pts).any(func(p: Vector3) -> bool: return ShapeMath.distance(solid, p) > 0.02):
				most = 1.0
		_jutting[kind] = most > JUTS
	return _jutting[kind]


func _lowest_of(pts: PackedVector3Array, as_: Vector3) -> float:
	var now_ := worn
	worn = as_
	var y := INF
	for q in pts:
		y = minf(y, (global_transform * _sunk(q)).y)
	worn = now_
	return y


## nothing has ever been done to it
func fresh_again() -> void:
	_nature = Vector4.ZERO
	curled = 0.0
	_paint.set_shader_parameter("nature", _nature)
	if worn != Vector3(1, 1, 0) or limp > 0.0:
		worn = Vector3(1, 1, 0)
		limp = 0.0
		if dice == null and not ops:
			reshape(lump, mid)


var _fine := false
var _making := -1                # its finer mesh is being made on another core
var _made: Array = []            # [shape it is for, arrays]

static var _fines := {}          # kind of a whole food -> its finer mesh: one for all of them

func _refine() -> void:
	_fine = true
	if lump == Foods.whole(kind) and mid == Vector3.ZERO and _fines.has(kind):
		skin.mesh = _fines[kind]
		return
	if _making >= 0:
		return
	_made = [lump, null]
	ringed = Rings.can(self, _turn[sags], _grown_half[sags])
	_making = WorkerThreadPool.add_task(_fine_mesh.bind(lump, mid, MESH, _made, kind if ringed else ""), false, "limp food")
	Nature.waits.append(self)


static func _fine_mesh(l: Lump, at: Vector3, edge: float, into: Array, rings: String) -> void:
	var a := []
	if rings:
		var s: Dictionary = FoodShapes.ALL[rings] if FoodShapes.ALL.has(rings) else Plugs.lines("shapes")[rings]
		a = Rings.make(l, at, Foods.ALL[rings].axis, s.spine, s.from, s.to)
	into[1] = a if a else l.fine(at, edge)


## asked every frame as long as it is being made: true when it is there
func fined() -> bool:
	if _making < 0:
		return true
	if not WorkerThreadPool.is_task_completed(_making):
		return false
	WorkerThreadPool.wait_for_task_completion(_making)
	_making = -1
	if _made[0] == lump and _fine and dice == null and not ops:
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _made[1])
		skin.mesh = m
		if lump == Foods.whole(kind) and mid == Vector3.ZERO:
			_fines[kind] = m
	elif (limp > MESHED or curled > 0.0008) and dice == null and not ops:          # it was cut meanwhile
		_fine = false
		_refine()
		return false
	return true


## What a limp piece lies on: the inside of a pan, and up to BUMPS others under it, each [x, z, how wide, how high its top is], all in the
## pan's space. `hangs`: 1 it lies down over them, 0 it flies. Say it whenever the pan or the piece has moved
const BUMPS := 6

func drape(pan: Transform3D, line: PackedVector2Array, bumps: PackedVector4Array, hangs: float) -> void:
	_paint.set_shader_parameter("bed_on", hangs)
	if hangs > 0.0:
		_paint.set_shader_parameter("bed", pan)
		_paint.set_shader_parameter("bed_line", line)
		_paint.set_shader_parameter("bumps", bumps)


## a turner went through it, or it was thrown: what is soft and made of rings comes apart
func unring(much: float) -> void:
	if ringed and limp > 0.35 and strewn < 1.0:
		strewn = minf(1.0, strewn + much)
		_paint.set_shader_parameter("rings", clampf(0.22 * smoothstep(0.35, 0.9, limp) + strewn, 0.0, 1.0))


func set_shrunk(much: float) -> void:
	shrunk = much
	_paint.set_shader_parameter("shrink", much)


## as it grew
func whole() -> void:
	cuts = 0
	root = id
	form = Basis()
	reshape(Foods.whole(kind), Vector3.ZERO)


## take on a new shape. `at`: which place of the whole vegetable is my zero point now
func reshape(l: Lump, at: Vector3, mesh: Mesh = null) -> void:
	for m in ["shape", "uneaten"]:
		if has_meta(m):
			remove_meta(m)
	lump = l
	mid = at
	seeds = false
	skin.mesh = mesh if mesh else Foods.skin(kind) if l == Foods.whole(kind) and at == Vector3.ZERO else l.to_mesh(at)
	if _paint == null:
		_paint = Foods.look(kind)
	if dice or ops:
		dice = null
		ops.clear()
		ops_shown = 0
		scattered = 0.0
		stays_scattered = false
		_paint.shader = Foods.LOOK
	_fine = false
	_bodied = Vector3(1, 1, 0)
	_paint.set_shader_parameter("middle", at)
	_paint.set_shader_parameter("shrink", 1.0)
	if dusted.a > 0.0:
		_paint.set_shader_parameter("dust", dusted)
	if sauced.a > 0.0:
		_paint.set_shader_parameter("coat", sauced)
	if barred:
		_show_bars()
	if glazed:
		_show_glaze()
	if crusted:
		set_crust.callv(crusted)
	skin.material_override = _paint
	skin.transform = Transform3D(form, Vector3.ZERO)
	var is_whole := l == Foods.whole(kind) and form == Basis()
	if traits.get("smash", false):
		_grown = not Array(l.uv).any(func(q: Vector2) -> bool: return q.x < -0.5)
		_paint.set_shader_parameter("peeled", l != Foods.whole(kind))
	if traits.has("sinks"):
		_paint.set_shader_parameter("sinks", traits.sinks if is_whole else 0.0)          # its cut faces would not come along
	if traits.get("paper", false):
		_paint.set_shader_parameter("peeled", l != Foods.whole(kind))
	_pts = l.hull(at)
	if form != Basis():
		for i in _pts.size():
			_pts[i] = form * _pts[i]
	_new_shape()
	_measure(_pts)
	_bulk = is_whole and _juts()
	if not is_whole:
		var h := ConvexPolygonShape3D.new()
		h.points = _pts
		h.margin = 0.0008
		_hull.shape = h
	elif _bulk:
		_hull.shape = _solid(_seated(_pts), _turn)
	_count(not is_whole or _bulk and _lies_free())
	_core = Vector3.INF
	mass = maxf(0.002, l.volume * density)
	card = Cards.all[kind] if is_whole else _piece_card()
	if is_whole:                                             # it stays where it lies instead of rolling to its heavy side
		center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_AUTO
	else:
		center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
		center_of_mass = heart()
	angular_damp = _calm()
	_let_go()
	_rolls = -1.0
	quiet = 0.0
	if worn.x != 1.0 or worn.y != 1.0 or limp > 0.0:          # it was cooked before it was cut
		_look_worn()
		_take_shape()


## I am many small bodies that only lie beside each other: every one is a chip of its own from the start
func bunch() -> bool:
	return seeds or traits.get("leaves", false)


## how much more room they take in a heap than they are big
func bulky() -> float:
	return Dice.SEEDS if seeds else Dice.BULKY if bunch() else 1.0


## The flat of a knife can smash me: a whole bulb of garlic, or a whole clove. See Cuts.smash()
func smashes() -> bool:
	return _grown and form == Basis() and ops.is_empty()


# ------------------------------------------------------------ chopped smaller

## how my chips lie from now on. `arrays`: their mesh, if it is a new one. `jump`: they tumble, instead of only parting
func show_dice(d: Dice, arrays: Array, jump: bool) -> void:
	if dice == null:
		_paint.shader = Foods.DICED
		_paint.set_shader_parameter("grown", form.inverse())
		skin.transform = Transform3D()
	dice = d
	if arrays:
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Dice.FORMAT)
		skin.mesh = m
	elif skin.mesh == Foods.skin(kind):                       # that one belongs to all of them
		skin.mesh = skin.mesh.duplicate()
	var core := heart()
	skin.mesh.custom_aabb = AABB(core - Vector3.ONE * 0.075, Vector3.ONE * 0.15)
	_paint.set_shader_parameter("heart", d.hearts())
	_paint.set_shader_parameter("rows", float(d.lead.size()))
	var to := d.places(d.lead)
	var from := d.places(d.was)
	_paint.set_shader_parameter("to_p", to[0])
	_paint.set_shader_parameter("to_q", to[1])
	_paint.set_shader_parameter("from_p", from[0])
	_paint.set_shader_parameter("from_q", from[1])
	_paint.set_shader_parameter("core", core)
	_paint.set_shader_parameter("hop", 0.014 if jump else 0.0)
	_paint.set_shader_parameter("way_there", 0.0)


func chips_go(t: float) -> void:
	_paint.set_shader_parameter("way_there", t)


## Each chip goes its own way, at most `far` from my middle and inside `wall`: x and z of its middle in the world, how wide, how
## much they bob. `step`: how much of the way in this frame. Say it every frame while something moves
func scatter(far: float, wall := Vector4(0, 0, 9, 0), step := 1.0) -> void:
	if dice == null:
		return
	scattered = minf(1.0, scattered + step)
	_paint.set_shader_parameter("far", far)
	_paint.set_shader_parameter("wall", wall)
	_paint.set_shader_parameter("apart", smoothstep(0.0, 1.0, scattered))


func gather(step := 1.0) -> void:
	scattered = maxf(0.0, scattered - step)
	if dice:
		_paint.set_shader_parameter("apart", smoothstep(0.0, 1.0, scattered))


## The chips tumble into a low heap: that is my body now. `up`: which way is up, in my own space
func mound(up: Vector3, wide: float) -> void:
	var r := Dice.reach(lump.volume, wide, bulky())
	var high := lump.volume * bulky() / (PI * r * r * 0.42)
	var low := INF
	for q in _pts:
		low = minf(low, q.dot(up))
	var c := heart()
	c -= up * (c.dot(up) - low)
	var x := up.cross(Vector3.RIGHT if absf(up.x) < 0.7 else Vector3.BACK).normalized()
	var z := x.cross(up)
	_pts = PackedVector3Array()
	for k in 8:
		var a := TAU * k / 8.0
		var out := x * cos(a) + z * sin(a)
		_pts.append(c + out * r * 0.95)
		_pts.append(c + out * r * 0.55 + up * high)
	_new_shape()
	var h := ConvexPolygonShape3D.new()
	h.points = _pts
	h.margin = 0.0008
	_hull.shape = h
	_half = Vector3(r * 0.95, high * 0.5, r * 0.95)
	_turn = Basis(x, up, x.cross(up))
	_wide = r * 0.95
	_thin = minf(_thin, high)
	_core = c + up * high * 0.42
	card = _piece_card()
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = _core
	quiet = 0.0


var _core := Vector3.INF          # the middle of the heap


func is_heap() -> bool:
	return _core != Vector3.INF


## The player aims at me. A heap has to be lit as a whole, see Cuts.glow()
func light(on: bool) -> void:
	_paint.set_shader_parameter("lit", 1.0 if on else 0.0)


## the box around it that fits best among a few that are square to a cut face or to the vegetable
func _measure(pts: PackedVector3Array) -> void:
	var tries: Array[Basis] = [Basis()]
	var seen: Array[Vector3] = []
	for i in lump.uv.size():
		if lump.uv[i].x < -0.5 and not seen.any(func(s: Vector3) -> bool: return absf(s.dot(lump.n[i])) > 0.99):
			seen.append(lump.n[i])
			if seen.size() > 3:
				break
	for y in seen:
		var x := y.cross(Vector3.UP if absf(y.y) < 0.8 else Vector3.RIGHT).normalized()
		tries.append(Basis(x, y, x.cross(y)))
	var least := INF
	for b in tries:
		var lo := Vector3.INF
		var hi := -Vector3.INF
		for q in pts:
			var r := q * b                                  # the same as b's inverse times q
			lo = lo.min(r)
			hi = hi.max(r)
		var s := (hi - lo) * 0.5
		var vol := s.x * s.y * s.z
		if vol < least * 0.98:
			least = vol
			_half = s
			_turn = b
	_wide = maxf(_half.x, maxf(_half.y, _half.z))
	_thin = minf(_half.x, minf(_half.y, _half.z)) * 2.0
	_grown_half = _half
	_grown_pts = pts
	for i in 3:
		if absf(_turn[i].dot(sag_way)) > absf(_turn[sags].dot(sag_way)):
			sags = i


## fingers and the pointer need only a simple picture of a piece
func _piece_card() -> Dictionary:
	var c: Dictionary = Cards.all[kind]
	var at := heart()
	return {model = c.model, mass = mass, sound = c.sound, food = true, goes_in = true, palm = 14.0,
		solid = [{box = at, half = _half * 0.94, turn = _turn}], grips = [{ball = at, r = clampf(minf(_wide * 0.8, _half.length() * 0.62), 0.006, 0.045)}]}


## a scrap on the ground stays there, but a whole leg comes back to the table
func one_of_many() -> bool:
	if volume() > ToolRest.BIG:
		return false
	return cuts > 0 or root != id or super.one_of_many()


## a hand that holds it still for the knife: from above, fingertips on the food, well away from the blade
func easy_grip(side: float, near: Vector3, arm: Vector3, at := global_transform) -> Transform3D:
	if steady == Vector3.INF or side > 0.0:
		return super.easy_grip(side, near, arm, at)
	var away := Vector3(steady_way.x, 0, steady_way.z).normalized()
	var pts := _pts
	var far := 0.0
	var c := global_transform * heart()
	for q in pts:
		far = maxf(far, (global_transform * q - steady).dot(away))
	var gap := clampf(far * 0.55, 0.045, 0.085)                 # from the blade to the fingertips
	var back := (away + Vector3(0, 0.0, 0)).normalized()        # the wrist is on the far side of the food
	var across := back.cross(Vector3.UP)
	var home_way := (global_basis * arm)
	home_way.y = 0.0
	back = (back + home_way.normalized() * 1.1).normalized()     # and towards the cook
	across = Vector3.UP.cross(back)
	var high := -INF
	for q in pts:
		var w := global_transform * q
		if absf((w - steady).dot(away) - gap) < 0.03:
			high = maxf(high, w.y)
	if high == -INF:
		high = c.y
	var tips := steady + away * gap + (c - steady).slide(away) * Vector3(1, 0, 1)
	tips.y = high
	var up := (Vector3.UP + back * -0.35).normalized()           # the palm slopes down to the fingertips
	var z := (back - up * back.dot(up)).normalized()
	var b := Basis(up.cross(z), up, z)
	return global_transform.affine_inverse() * Transform3D(b, tips + z * 0.098 + up * 0.030)


# ------------------------------------------------------------ what the soup wants to know

func volume() -> float:
	return lump.volume


## its thinnest side, metres
func thin() -> float:
	return _thin


## the box around it that fits best: [half its size, how it is turned]
func box() -> Array:
	return [_half, _turn]


## how far under the top of a soup my middle swims, see Bits. Chips lie side by side there: each has to look out by itself, not only
## the heap they were
func rides() -> float:
	if dice == null or dice.wide.is_empty():
		return -_half[_half.min_axis_index()] * 0.65
	var sum := 0.0
	for w in dice.wide:
		sum += w
	return -sum / dice.wide.size() * 0.20


func set_wet(yes: bool) -> void:
	_paint.set_shader_parameter("wet", 1.0 if yes else 0.0)
	if Nature.of(kind).leaf:
		_paint.set_shader_parameter("leafy", 1.0 if yes else 0.0)


## 0 raw, 1 done, 2 cooked far too long
func set_cooked(much: float) -> void:
	_paint.set_shader_parameter("cooked", clampf(much, 0.0, 1.0))
	_paint.set_shader_parameter("over", clampf(much - 1.0, 0.0, 1.0))


## how brown it is on each side of its box: +x +y +z -x -y -z, numbers as in cooking/browning.gd
func set_brown(b: PackedFloat32Array) -> void:
	_paint.set_shader_parameter("seared", true)
	_paint.set_shader_parameter("sides", _turn)
	_paint.set_shader_parameter("box_mid", heart())
	_paint.set_shader_parameter("box_half", _half)
	_paint.set_shader_parameter("brown_to", Vector3(b[0], b[1], b[2]))
	_paint.set_shader_parameter("brown_from", Vector3(b[3], b[4], b[5]))


## something fine was strewn over it. a: how thick it lies, 0 to 1
func set_dust(c: Color) -> void:
	dusted = c
	_paint.set_shader_parameter("dust", c)


## a sauce sticks to all of it. a: how thick
func set_coat(c: Color) -> void:
	sauced = c
	_paint.set_shader_parameter("coat", c)


## A brush went over it: so thick it lies there now, 0 to 1, on each side of its box: +x +y +z -x -y -z. hue.a: how sweet it is
func set_glaze(thick: PackedFloat32Array, hue: Color) -> void:
	if glazed.is_empty():
		glazed = [hue, thick, form.transposed() * _turn, lump.faces]
	else:
		glazed = [hue, thick, glazed[2], lump.faces]
	_show_glaze()


## flour, batter or crumbs stick to all of it. c.a: how much of it that hides. Numbers as in Morsel
func set_crust(c: Color, rough: float, wet: float, from: float, cuts: int) -> void:
	crusted = [c, rough, wet, from, cuts] if c.a > 0.0 else []
	var l := c.srgb_to_linear()
	_paint.set_shader_parameter("breaded", Vector4(l.r, l.g, l.b, c.a))
	_paint.set_shader_parameter("breaded_as", Vector3(rough, wet, from))
	_paint.set_shader_parameter("breaded_cuts", float(cuts))


func _show_glaze() -> void:
	var b: PackedFloat32Array = glazed[1]
	_paint.set_shader_parameter("basted", glazed[0])
	_paint.set_shader_parameter("basted_turn", glazed[2])
	_paint.set_shader_parameter("basted_to", Vector3(b[0], b[1], b[2]))
	_paint.set_shader_parameter("basted_from", Vector3(b[3], b[4], b[5]))
	_paint.set_shader_parameter("basted_cuts", float(glazed[3]))


## The lines of a grate, on two of its sides at most. Each: [which way that side looks, which way the bars follow each other, where on the grate my zero
## point lies that way, how dark], in my own space. A cut through them leaves them where they are
func set_bars(all: Array) -> void:
	barred = []
	var back := form.transposed()                            # the picture is painted in the shape it grew in
	for m: Array in all:
		var across := back * (m[1] as Vector3)
		var side := (back * (m[0] as Vector3)).normalized()
		barred.append([Vector4(side.x, side.y, side.z, m[3]), Vector4(across.x, across.y, across.z, float(m[2]) - across.dot(mid))])
	_show_bars()


## and what one has to tell set_bars() for them to stay as they are
func bars() -> Array:
	return barred.map(func(m: Array) -> Array:
		var side: Vector4 = m[0]
		var way: Vector4 = m[1]
		var across := Vector3(way.x, way.y, way.z)
		return [form * Vector3(side.x, side.y, side.z), form * across, way.w + across.dot(mid), side.w])


func _show_bars() -> void:
	var side := PackedVector4Array()
	var way := PackedVector4Array()
	for m: Array in barred:
		side.append(m[0])
		way.append(m[1])
	side.resize(2)
	way.resize(2)
	_paint.set_shader_parameter("bars_side", side)
	_paint.set_shader_parameter("bars_way", way)


func round_part() -> float:
	return minf(_half.length() * 0.7, _wide)


# ------------------------------------------------------------ places

## the middle of its weight, in its own space
func heart() -> Vector3:
	return _core if ops and _core != Vector3.INF else form * (lump.middle - mid)


## from the world into the whole vegetable, as it grew: whatever pressed it since then is taken back
func into_whole(w: Vector3) -> Vector3:
	var q := global_transform.affine_inverse() * w
	return form.inverse() * (_unsunk(q) if worn.x != 1.0 and dice == null else q) + mid


## the side of a flat cut, from the world into the whole vegetable, and back out again
func side_into_whole(n: Vector3) -> Vector3:
	return ((n * global_basis) * form).normalized()


func side_from_whole(n: Vector3) -> Vector3:
	return (global_basis * (n * form.inverse())).normalized()


## no point of it is further from its middle
func reach() -> float:
	return _half.length()


## how far a place is from its outline, seen from above. 0: over it
func beside(w: Vector3) -> float:
	var rim := self.rim()
	var at := Vector2(w.x, w.z)
	if Geometry2D.is_point_in_polygon(at, rim):
		return 0.0
	var best := INF
	for i in rim.size() - 1:
		best = minf(best, at.distance_to(Geometry2D.get_closest_point_to_segment(at, rim[i], rim[i + 1])))
	return best


## which way it is long, lying as it lies: a flat direction and how much longer that is than wide
func long_way() -> Vector3:
	var pts := _pts
	var best := Vector3.ZERO
	var most := 0.0
	var least := INF
	for k in 12:
		var a := PI * k / 12.0
		var dir := Vector3(cos(a), 0, sin(a))
		var lo := INF
		var hi := -INF
		var local := dir * global_basis                     # into my own space
		for q in pts:
			var s := q.dot(local)
			lo = minf(lo, s)
			hi = maxf(hi, s)
		if hi - lo > most:
			most = hi - lo
			best = dir
		least = minf(least, hi - lo)
	return best * (most / maxf(least, 0.001))


## how far it reaches along a flat direction, in the world: from, to
func span(dir: Vector3) -> Vector2:
	if absf(dir.y) < 0.0001:
		var from := INF
		var to := -INF
		var way := Vector2(dir.x, dir.z)
		for q in rim():
			var s := q.dot(way)
			from = minf(from, s)
			to = maxf(to, s)
		return Vector2(from, to)
	var local := dir * global_basis
	var at := global_position.dot(dir)
	var lo := INF
	var hi := -INF
	for q in _pts:
		var s := q.dot(local)
		lo = minf(lo, s)
		hi = maxf(hi, s)
	return Vector2(lo + at, hi + at)


func top() -> float:
	return _lies_so().y


## and how low
func low() -> float:
	return _lowest()


func pack() -> PackedByteArray:
	return PackedByteArray()


# ------------------------------------------------------------ eaten bite by bite: a steak, a rib, a whole leg

const MOUTHFUL := 0.055          # kilos: what is lighter goes in whole
const HEAVY := 4.6               # and more than that nobody lifts to the mouth: it has to be carved first

## a piece of meat or fish one bites off from, in the hand or on a plate. What is smaller is taken whole, what is chopped by the pinch
func by_bites() -> bool:
	return mass >= MOUTHFUL and dice == null and ops.is_empty() and not on_body and Larder.SAME.get(kind, kind) in BITTEN and not has_method("eaten_to")


const BITTEN := ["beef", "lamb", "lamb_ribs", "chicken", "marinated_chicken", "marinated_beef", "turkey", "venison", "camel", "brisket", "short_ribs", "beef_shank", "lamb_shank",
		"liver", "quail", "sausage", "pastirma", "sujuk", "carp"]


## Would a traveler take it off the counter as it is? Nobody takes raw meat for a meal. What only looks done they do take, and then they say so
func served() -> bool:
	if not by_bites() or mass > HEAVY:
		return false
	var m := Morsels.at(kitchen)
	return m != null and (m.of(self).done > 0.12 or m.of(self).brown > 0.15)


## How it is held to be eaten, see Ware.shape(): by its thin end, where the bone looks out, and the thick one goes to the mouth
func bite_shape() -> Dictionary:
	var long := _half.max_axis_index()
	var thin := _half.min_axis_index()
	if thin == long:
		thin = (long + 1) % 3
	var c := heart()
	var a := _turn[long].normalized()
	var low := INF
	var high := -INF
	for p in _pts:
		low = minf(low, (p - c).dot(a))
		high = maxf(high, (p - c).dot(a))
	if high > -low:                                          # the end further from its weight is the thin one
		a = -a
		var was := low
		low = -high
		high = -was
	return {from = c + a * high, to = c + a * low, up = _turn[thin].normalized(), half = _half[3 - long - thin]}


## So much of it is gone, 0 to 1, from the thick end. A bite takes a real piece of it away: one sees how done it is in there
func bitten_to(share: float) -> void:
	if not has_meta("uneaten"):
		set_meta("uneaten", skin.mesh)
	skin.visible = share < 1.0
	if share <= 0.0 or share >= 1.0:
		skin.mesh = get_meta("uneaten")
		if share <= 0.0:
			remove_meta("uneaten")
		return
	var s := Ware.shape(self)
	var out: Vector3 = ((s.from as Vector3) - s.to).normalized()
	var side := out.cross(s.up).normalized()
	var tip := (s.from as Vector3).lerp(s.to, share)
	var rest: Lump = _halved(lump, out, tip).under
	if rest:                                                 # what hangs on nothing any more was eaten along with it
		rest = rest.islands()[0]
	var left := Lump.new()
	for i in 3 if rest else 0:                               # a mouth is round: three strips side by side, the middle one bitten off deeper
		var strip := rest
		if i < 2 and rest:
			var two := _halved(rest, -side, tip + side * float(s.half) * (0.67 * i - 0.33))
			strip = two.over
			rest = two.under
		if strip == null:
			continue
		var way := (out + side * ((i - 1) * 0.30 + 0.16 * sin(share * 31.0 + i * 2.0)) + (s.up as Vector3) * 0.30 * sin(share * 17.0 + i)).normalized()
		var end: Lump = _halved(strip, way, tip + side * float(s.half) * 0.67 * (i - 1) - out * minf(0.010, float(s.half) * 0.25) * (1.0 - absf(i - 1))).under
		if end:
			left.join(end)
	if left.p.is_empty():
		left = lump
	skin.mesh = left.to_mesh(mid)


## cut in two at this place: {over: what lies on the side `n` looks to, under: the rest}. One of them is null if the cut misses it. Both in my own space
func _halved(l: Lump, n: Vector3, at_: Vector3) -> Dictionary:
	var dir := n * form
	var long := dir.length()
	dir /= long
	var d := n.dot(_unsunk(at_)) / long + dir.dot(mid)
	var two := l.cut(dir, d)
	if two:
		return two
	return {over = l, under = null} if l.p[0].dot(dir) > d else {over = null, under = l}
