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
var shrunk := 1.0                 # its water is gone: so much smaller it looks
var scattered := 0.0              # 0: the chips lie together .. 1: each on its own
var stays_scattered := false
var on_body: Item                 # the animal I am still a part of. Only the cleaver takes me off, see Cuts.take_off()
var on_at := Transform3D()        # and where I sit there
var _paint: ShaderMaterial
var _smooth: Array[CollisionShape3D] = []
var _hull: CollisionShape3D       # a piece has edges: flat faces to lie on
var _pts := PackedVector3Array()  # its outermost points
var _half := Vector3.ONE * 0.02  # half size of the box around it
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
var seeds := false                # I am only what was in it: many small bodies side by side, see Knocking
var _grown := false               # no knife has been through me: only asked for what can be smashed


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:                       # its other shapes hang nowhere, so nobody else puts them away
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


func _ready() -> void:
	angular_damp = _calm()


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
	var y := INF
	for q in _pts:
		y = minf(y, (global_transform * q).y)
	return y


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
	_paint.set_shader_parameter("middle", at)
	_paint.set_shader_parameter("shrink", shrunk)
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
	if is_whole:
		if _hull.get_parent():
			remove_child(_hull)
	else:
		var h := ConvexPolygonShape3D.new()
		h.points = _pts
		h.margin = 0.0008
		_hull.shape = h
		if _hull.get_parent() == null:
			add_child(_hull)
	for c in _smooth:                                        # only shapes that count are children: the hands look at all of them
		if is_whole and c.get_parent() == null:
			add_child(c)
		elif not is_whole and c.get_parent():
			remove_child(c)
	_core = Vector3.INF
	mass = maxf(0.002, l.volume * density)
	_measure(_pts)
	card = Cards.all[kind] if is_whole else _piece_card()
	if is_whole:                                             # it stays where it lies instead of rolling to its heavy side
		center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_AUTO
	else:
		center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
		center_of_mass = heart()
	angular_damp = _calm()
	quiet = 0.0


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
	_paint.set_shader_parameter("dust", c)


func round_part() -> float:
	return minf(_half.length() * 0.7, _wide)


# ------------------------------------------------------------ places

## the middle of its weight, in its own space
func heart() -> Vector3:
	return _core if ops and _core != Vector3.INF else form * (lump.middle - mid)


## from the world into the whole vegetable, as it grew: whatever pressed it since then is taken back
func into_whole(w: Vector3) -> Vector3:
	return form.inverse() * (global_transform.affine_inverse() * w) + mid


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
	var flat := PackedVector2Array()
	for q in _pts:
		var v := global_transform * q
		flat.append(Vector2(v.x, v.z))
	var rim := Geometry2D.convex_hull(flat)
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
	var y := -INF
	for q in _pts:
		y = maxf(y, (global_transform * q).y)
	return y


## and how low
func low() -> float:
	return _lowest()


func pack() -> PackedByteArray:
	return PackedByteArray()
