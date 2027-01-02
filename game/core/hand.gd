class_name Hand
extends Node3D
## One hand. The whole game only knows this: where a hand is (`aim`), and how hard it closes (`squeeze`).
## A mouse, a finger, a VR controller, a test or a friend on the network all just set those two.

const MOODS := ["rest", "press", "reach", "fist", "steady", "squeeze", "busy"]      # busy: a friend's, loose fingers like at rest, but it works. See FlatHands.busy()
const CATCH := 0.10              # seconds a hand takes to settle on what it grabs
const LEAVE := 0.24              # and to come away from what it held
const STAYS := 0.25              # seconds
const LEANS := 0.40              # radians a full cup may lean while it turns in the hand
const PALM := Vector3(0, -0.045, -0.030)      # about where the middle of a held thing is, seen from the hand
const WRIST := Vector3(0, 0, 0.054)
const FORE := 0.276              # wrist to elbow, metres
const UPPER := 0.31
const BENDS := 1.15              # radians: so far a wrist bends
const GIVES := 0.60              # and so far the hand turns with it at the edge of something held with both, see _gives
const CUFF := 0.142              # so far behind the middle of the hand the cuff ends and the sleeve begins
const SLIM := [0.044, 0.034, 0.034]            # `sleeve` of your own arms

var cook: Cook
var side := 1.0                  # 1 right, -1 left
var number := 0
var aim := Transform3D()
var squeeze := 0.0
var held: Item
var grip := Transform3D()        # this hand's place in the held thing's space
var use := Transform3D()         # the grip it is shifting to, or has
var mood := "rest"               # what empty fingers do, one of MOODS
var _soft := []                  # how the fingers lay before they squeezed
var steers := false              # a real hand moves this one (a VR controller): then it doesn't turn round a handle by itself
var push := 0.0                  # 0..1 how firmly it leans on something
var wide := 0.0                  # 0..1 how far the elbow goes out to the side: over something one wants to see while both hands are on it
var sure := false                # in the middle of a stroke nobody turns round on the handle
var reach_to: Item               # the thing it is about to take, so the fingers open to fit
var near := 0.0                  # 0..1 how nearly it is there: the fingers close with it
var tied: Item                   # a friend's hand on something heavy that isn't lifted: it sits there, whatever the news say
var fingers: Fingers
var shown := Transform3D()
var elbow := Vector3.ZERO       # where its arm bends, in the world
var sleeve := [0.044, 0.051, 0.064]            # half as wide as it is at the cuff, the elbow and the shoulder

static var _slims := {}
static var _covers := {}
var _model: Node3D
var _sk: Skeleton3D
var _wrist := 0
var _palm := 1
var _elbow := 2
var catch_in := CATCH            # the same for the next thing it takes, then it is CATCH again: longer when a thing is passed over
var _from := Transform3D()
var _settle := CATCH
var _t := 1.0
var _grip_from := Transform3D()
var _shift := 1.0
var _turns := false              # the thing turns in the hand, see shift()
var _shift_long := 0.3
var _leant := 0.0                # how far it leant when that began
var _level := 0.0                # so long it is still kept from tipping over while it turns
var _fit := PackedFloat32Array()
var _fit_key := ""
var _bar := {}                   # the handle it has closed round, see Grips.handle
var _end := 0.0                  # which end of it does the work, see Grips.tip
var _on := Vector3.ZERO          # where on it, in the thing's space
var _on_to := Vector3.ZERO       # and where on it the hand is sliding to
var _thumb := 1.0                # which end of it the thumb points to
var _w := Vector3.ZERO           # which way round it the wrist lies, in the thing's space
var _lean := 0.0
var _grab := 1.0                 # 0..1 the way from one hold of the handle to another
var _was_so := Transform3D()     # and the one before
var _ways := [Quaternion(), Quaternion()]      # see _part_way
var _calm := 0.0                 # seconds since it last changed
var _since := INF                # when it began to be easier the other way round
var _so := Transform3D()         # how it is held now, as you see it: `grip` is only what the kitchen reckons with
var _go := Vector3.BACK          # which way the forearm leaves the wrist, seen from the cook
var _go_mid := Vector3.BACK      # the same where its chopping knife is on average, see _amid
var _mid := Transform3D()        # that place, seen from the cook
var _mid_now := Transform3D()    # what of it counts just now
var _mid_of: Item                # and of what
var _low := 0.0                  # 0..1 how near it is to the board
var chopping := false            # it works with this knife right now, or waits over the food with it. Only to carry it or lay it down nobody stands behind it
var _chop := 0.0                 # 0..1
var _chop_at := Transform3D()    # where that was, seen from the cook
var _at_work := 0.0              # seconds since that place has stayed about the same
var _would := Vector3.BACK       # the same before it makes way for anything: or it would come back from there twice as softly, a whole second long
var _tries: Array[Vector3] = []  # other ways it could go
var _cost := PackedFloat32Array()
var _next := 0
var _beat := 0
var _best := Vector3.BACK        # the best way for the forearm, seen from the way it hangs by itself
var _cold := true                # it has just come from somewhere else
var _things: Array = []          # what stands near it: [x, z, how wide, how high]
var _sticks: Array = []          # long handles that stand or lean there, a ladle in its pot: [the thing, one end, the other end, how thick]
var _look := 0.0
var _tie := Transform3D()
var _went := 0.0                 # so far it has gone round what it holds, radians, see _beside_it
var _sort := -1                  # 0 it can't, 1 it can to the opposite side, 2 anywhere round it, 3 any way at all: a small round thing
var _roll := Quaternion()        # the same for a small round thing
var _over_it := false            # and whether that is held from above or lies on the palm
var _gave: Item                  # what a friend has just let go of: if it flies, that was a throw
var _gave_t := 0.0


func setup(c: Cook, n: int) -> void:
	cook = c
	number = n
	side = 1.0 if n == 0 else -1.0
	name = "Right" if n == 0 else "Left"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	_model = load("res://assets/hands/hand_%s.glb" % ("right" if n == 0 else "left")).instantiate()
	add_child(_model)
	Paint.dress(_model, cook.sleeve)
	_sk = _model.find_children("*", "Skeleton3D", true, false)[0]
	_wrist = _sk.find_bone("Wrist")
	_palm = _sk.find_bone("Palm")
	_elbow = _sk.find_bone("Elbow")
	for m: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		m.extra_cull_margin = 0.5
		if cook.local:
			m.mesh = _slim(m.mesh)
			sleeve = SLIM
		else:
			m.mesh = _covered(m.mesh)
	if not cook.local:
		cook.sleeve.shader = preload("res://travelers/sleeve.gdshader")
	fingers = Fingers.new(side)
	fingers.attach(_sk)


## On a body one sees from outside a cape lies over the upper arm. There the sleeve is slimmer, and marked for travelers/sleeve.gdshader
static func _covered(mesh: Mesh) -> Mesh:
	if _covers.has(mesh):
		return _covers[mesh]
	var all := mesh.surface_get_arrays(0)
	var at: PackedVector3Array = all[Mesh.ARRAY_VERTEX]
	var much := PackedColorArray()
	for i in at.size():
		var t := (at[i].z - WRIST.z - FORE) / UPPER                      # 0 the elbow, 1 the shoulder
		if t > 0.0:
			var to := lerpf(1.0, 0.72, minf(t, 1.0))
			at[i] = Vector3(at[i].x * to, at[i].y * to, at[i].z)
		much.append(Color(0.45 * smoothstep(0.15, 0.50, t) + 0.55 * smoothstep(0.40, 0.75, t), 0, 0))
	all[Mesh.ARRAY_VERTEX] = at
	all[Mesh.ARRAY_COLOR] = much
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	_covers[mesh] = out
	return out


## Your own sleeves are close to your eyes, where a friend's would hide the work. So behind the cuff yours are slimmer.
## They must not go on behind the shoulder: the idle arm's end would stick up into the picture
static func _slim(mesh: Mesh) -> Mesh:
	if _slims.has(mesh):
		return _slims[mesh]
	var all := mesh.surface_get_arrays(0)
	var at: PackedVector3Array = all[Mesh.ARRAY_VERTEX]
	for i in at.size():
		var z := at[i].z
		if z > CUFF:
			var elbow_ := WRIST.z + FORE
			var is_ := remap(z, CUFF, elbow_, 0.039, 0.050) if z < elbow_ else remap(z, elbow_, elbow_ + UPPER, 0.050, 0.066)
			var to := remap(z, CUFF, elbow_, 0.037, SLIM[1]) if z < elbow_ else remap(z, elbow_, elbow_ + UPPER, SLIM[1], SLIM[2])
			at[i] = Vector3(at[i].x * to / is_, at[i].y * to / is_, z)
	all[Mesh.ARRAY_VERTEX] = at
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	_slims[mesh] = out
	return out


func hold(it: Item, g: Transform3D, fast := 0.0) -> void:
	if cook.runner and it.holders.size() < 2 and fast > 2.5:
		cook.runner.caught(number)
	_gave = null
	held = it
	grip = g
	use = g
	_shift = 1.0
	_from = shown
	_t = 0.0
	_settle = catch_in
	catch_in = CATCH
	_ways[1] = Quaternion()
	_went = 0.0
	_give = 0.0
	_roll = Quaternion()
	_sort = -1
	reach_to = null
	fingers.speed = 20.0
	_take_bar(g)
	if _bar.is_empty():
		fingers.wrap(it.shapes(), g)


## Takes hold of the same thing in another way, without letting go of it. `turns`: the hand stays where it is, and the thing turns in it. `to` is seen from its handle, if that turns
func shift(to: Transform3D, secs: float, turns := false) -> void:
	if held == null or to.is_equal_approx(use):
		return
	use = to
	_turns = turns
	if turns:
		_grip_from = held.drawn().affine_inverse() * shown if _t > 0.1 else grip      # a fist rolls round its handle: from where it is now
		_went = 0.0
		_roll = Quaternion()
		_shift = 0.0
		_shift_long = maxf(secs, 0.05)
		_leant = held.drawn().basis.y.angle_to(Vector3.UP)
		_level = 0.9 if _leant < 0.9 and _spills() else 0.0
		_take_bar(_hold())
		_grab = 1.0
		if _bar.is_empty():
			fingers.speed = 14.0
			fingers.wrap(held.shapes(), to)
		return
	_grip_from = grip
	_shift = 0.0
	_shift_long = maxf(secs, 0.05)
	fingers.speed = 12.0
	var bar := Grips.handle(held.card, to * Fingers.hollow(0.013))
	if bar.is_empty():
		_bar = {}
		fingers.wrap(held.shapes(), to)
	elif bar == _bar:                                          # still round this handle: at most a bit further along it
		_on_to = _along(to * Fingers.hollow(_bar.r))
	else:
		_take_bar(_hold())
		_regrip(held.drawn().affine_inverse() * shown)


func shifting(dt: float) -> void:
	if held == null or _shift >= 1.0 and _level <= 0.0:
		return
	var was := grip
	_shift = minf(1.0, _shift + dt / _shift_long)
	grip = _hold()
	if _shift < 1.0 and _turns:                                # seen from the hand: the thing turns, and its middle comes straight to where it will be
		var e := smoothstep(0.0, 1.0, _shift)
		var from := _grip_from.affine_inverse()
		var to := grip.affine_inverse()
		var mid := held.shapes_middle()
		var b := Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), e))
		grip = Transform3D(b, (from * mid).lerp(to * mid, e) - b * mid).affine_inverse()
	elif _shift < 1.0 and held.card.has("left") and not steers:
		var now := SideTray.round_edge(_grip_from, grip, _shift)
		if cook.local:                                           # the hand goes, not the tray
			aim = aim * was.affine_inverse() * now
		grip = now
	elif _shift < 1.0:                                         # round the thing, not through it
		var e := smoothstep(0.0, 1.0, _shift)
		var b := Basis(_grip_from.basis.get_rotation_quaternion().slerp(grip.basis.get_rotation_quaternion(), e))
		grip = Transform3D(b, (_grip_from * PALM).lerp(grip * PALM, e) - b * PALM)
	if _level > 0.0 and aim:
		_keep_level(dt)


## hand and thing turn at the same time, and between two ways of standing upright it would lean far over: a bunch of mint would lose its leaves, a cup its tea
func _keep_level(dt: float) -> void:
	_level -= dt
	var t: Transform3D = aim * grip.affine_inverse()
	var off := t.basis.y.angle_to(Vector3.UP)
	var most := lerpf(maxf(LEANS, _leant), LEANS, _shift)
	if off < most:
		if _shift >= 1.0:
			_level = 0.0
		return
	var r := Basis(t.basis.y.cross(Vector3.UP).normalized(), off - most)
	var p: Vector3 = aim * PALM
	grip = Transform3D(r * t.basis, p + r * (t.origin - p)).affine_inverse() * aim


## something falls or runs out of it when it is tipped
func _spills() -> bool:
	if Basis.from_euler(held.card.get("lay", Vector3.ZERO) * PI / 180.0).y.y < 0.8:      # it lies on its side anyway
		return false
	return held.card.has("dry") or not held.cargo.is_empty() or held.kitchen.ask("pours", held) or held.kitchen.ask("strews", held)


## The grip whoever moves the thing should put this hand at. While the thing turns in the hand, the hand is already where it will be
func leads() -> Transform3D:
	return _hold() if turning() else grip


## a bucket's handle turns, and the hand with it
func _hold() -> Transform3D:
	return held.handle_turn() * use


func turning() -> bool:
	return held != null and _turns and _shift < 1.0


## it is where it was going to turn to, now
func turned() -> void:
	if turning() or _level > 0.0:
		_shift = 1.0
		_level = 0.0
		grip = _hold()


# ---------------------------------------------------------------- the fist

## a bucket's handle turns: what the card says of it is seen from the handle itself
func _in_card(p: Vector3) -> Vector3:
	return held.handle_turn().affine_inverse() * p


## closes round the handle that this hold is at, exactly as the hold says at first
func _take_bar(g: Transform3D) -> void:
	_bar = Grips.handle(held.card, _in_card(g * Fingers.hollow(0.013)))
	if _bar.is_empty():
		return
	_end = Grips.tip(held.card, _bar)
	var turn := held.handle_turn().basis.inverse()
	var u := (_bar.to - _bar.bar as Vector3).normalized()
	_on = _along(_in_card(g * Fingers.hollow(_bar.r)))
	_on_to = _on
	var x := turn * g.basis.x
	var z := turn * g.basis.z
	_thumb = 1.0 if (-x * side).dot(u) >= 0.0 else -1.0
	_w = z - u * z.dot(u)
	_w = _w.normalized() if _w.length() > 0.05 else u.cross(Vector3(0.3, 0.8, 0.5)).normalized()
	_lean = clampf(asin(clampf(-z.dot(u * _thumb), -1.0, 1.0)), -0.15, Grips.LEAN)
	_so = g
	_regrip(g)
	_calm = 0.0
	_since = INF
	_look = 0.0


## It is closed round a handle that isn't there any more, or there is one now that it knows nothing of: what it holds has changed its shape,
## like a flat bread that closes round its meat
func holds_old() -> bool:
	if held == null:
		return false
	var now := Grips.handle(held.card, use * Fingers.hollow(0.013))
	if now.is_empty() or _bar.is_empty():
		return now.is_empty() != _bar.is_empty()
	return now.bar.distance_to(_bar.bar) > 0.012 or now.to.distance_to(_bar.to) > 0.012 or absf(float(now.get("r", 0.0)) - float(_bar.get("r", 0.0))) > 0.004


## a friend's hand has been told where it holds before the thing looked like that here
func looks_again() -> void:
	_take_bar(_hold())
	if _bar.is_empty():
		fingers.wrap(held.shapes(), use)


## where its fist is round the handle, in the thing's space
func fist_on() -> Vector3:
	return held.handle_turn() * _on_to if held else Vector3.ZERO


## a place on the same handle, so many metres on from this hand towards the end that works. null: there is no handle in it
func beside(gap: float) -> Variant:
	if _bar.is_empty() or _bar.has("mug") or _bar.has("loop") or _bar.has("rail") or _bar.has("cup"):
		return null
	return held.handle_turn() * (_on_to + (_bar.to - _bar.bar as Vector3).normalized() * gap * (_end if _end != 0.0 else 1.0))


## the end of the stretch of handle its card gives for this hand: 1 the one nearer to the end that works, -1 the other
func far_end(way: float) -> Vector3:
	return held.handle_turn() * (_bar.to if way * (_end if _end != 0.0 else 1.0) > 0.0 else _bar.bar)


## Where on the handle's line this place is. A second hand may hold a tool further along than its card says for one
func _along(p: Vector3) -> Vector3:
	var u := (_bar.to - _bar.bar as Vector3).normalized()
	var on: Vector3 = _bar.bar + u * (p - _bar.bar as Vector3).dot(u)
	return on if on.distance_to(p) < 0.03 and not _bar.has("cup") else Geometry3D.get_closest_point_to_segment(p, _bar.bar, _bar.to)


## lets go a little and closes again, from one hold of the handle to another
func _regrip(from: Transform3D) -> void:
	_was_so = from
	_ways[0] = Quaternion()
	_grab = 0.0


const HOLDS_ON := 0.38           # radians
const BEHIND := 0.35             # radians its forearm goes outwards from the line of the handle

## A knife goes up and down so quickly that no elbow comes along. So the fist closes round its handle, and the arm stands, as it is right for the
## place where it works, not for where it is just now: one hold, one arm, and only the forearm swings
func _amid(dt: float) -> Transform3D:
	var at := held.drawn()
	if steers or not held.card.get("chops", false):
		_mid_of = null
		return at
	var face := Transform3D(cook.facing(), cook.head)
	var here := face.affine_inverse() * at
	if _mid_of != held:
		_mid_of = held
		_mid = here
		_mid_now = here
		_go_mid = _go
		_at_work = 0.0
	var k := 1.0 - exp(-dt / 0.22)
	var off := (_mid.origin - here.origin) * (1.0 - k)
	var q := here.basis.get_rotation_quaternion()
	var was := _mid.basis.get_rotation_quaternion()
	var turn := was.angle_to(q) * (1.0 - k)
	var from := _mid.origin
	_mid = Transform3D(Basis(q.slerp(was, minf(turn, 0.30) / maxf(turn, 0.0001) * (1.0 - k))), here.origin + off.limit_length(0.060))
	_at_work = _at_work + dt if _mid.origin.distance_to(from) < 0.40 * dt else 0.0
	_mid_now = here.interpolate_with(_mid, smoothstep(0.0, 0.35, _at_work))      # on the way there the arm goes along as with anything else
	return face * _mid_now


## where that is in the world, or where the thing is
func _place_of_it() -> Transform3D:
	return Transform3D(cook.facing(), cook.head) * _mid_now if _mid_of == held and held else held.drawn()


## The hand round the handle of what it holds. It keeps still in the hand while that moves fast, as a real grip does, and settles where the wrist is straight.
func _fist(dt: float, at: Transform3D) -> Transform3D:
	var turn := held.handle_turn()
	var u := (_bar.to - _bar.bar as Vector3).normalized()
	var all := at.basis * turn.basis                            # from the handle's own space to the world
	var d := cook.facing() * (_go_mid if _mid_of else _go)
	var e := (at * _so if _mid_of else shown) * WRIST + d * FORE
	var s := (cook.shoulder(side) - e + Vector3.UP * 0.2).normalized()
	var t := (all * u * _thumb).normalized()
	var one := _thumb * _end
	_calm += dt
	if _mid_of and one > 0.0:                                  # the thumb is at the blade: nobody holds a knife the other way
		_since = INF
	elif not sure and _grab >= 1.0 and _beat == 0:
		if Grips.strain(-t, d, s, side) + Grips.wrong(-t, -one, Vector3.UP) + maxf(_firm(), 0.45 if _calm > 1.2 else 1.6) >= Grips.strain(t, d, s, side) + Grips.wrong(t, one, Vector3.UP):
			_since = INF
		elif _since == INF:                                    # round the other way it is far easier
			_since = _calm
	if _calm - _since >= (STAYS if _calm < 0.9 else 0.0) and not sure:      # and stays so: a hand that has only just taken hold and is still on its way doesn't let go for a moment and turn round
		_regrip(_so)
		_calm = 0.0
		_since = INF
		_thumb = -_thumb
		t = -t
	var w := (all * _w).normalized()
	w = (w - t * w.dot(t)).normalized()
	var above := (Vector3.UP - t * t.y).cross(t) * side            # with the wrist here, the back of the hand is up
	var high := (at * (turn * _on)).y
	var deep := high - _floor(shown.origin)
	var low := smoothstep(0.075, 0.03, deep)                    # close over the table it comes from above, and it will be there in a moment when it chops
	if _mid_of:
		if chopping:
			_chop_at = _mid_now
		var on := chopping or not cook.local or _chop > 0.0 and _mid_now.origin.distance_to(_chop_at.origin) < 0.12 and _mid_now.basis.z.angle_to(_chop_at.basis.z) < 0.5      # who only stops for a moment doesn't change the hold
		_chop = move_toward(_chop, float(on), dt / 0.25)
		low = smoothstep(0.30, 0.17, deep) * _chop
		_low = smoothstep(0.30, 0.17, high - maxf(_floor(shown.origin), _floor(shown.origin + t * 0.15))) * _chop      # at the near end of the board the fist is off the table already, and the blade still over it
	var flat := d - t * d.dot(t)
	if _bar.has("loop"):                                       # an arm in line with the loop says nothing about how the hand lies round it: from outside
		var out := (all * Grips.stands_out(_bar)).normalized()
		flat += out * Grips.ELBOWS * smoothstep(1.50, 1.15, out.angle_to(d))      # but no further than a wrist goes: with a tipped pot the hand rolls after the arm
		flat -= t * flat.dot(t)
	var to := flat + above * lerpf(0.25 * smoothstep(-0.30, 0.0, flat.dot(above)), 0.70, low)      # but not against the arm
	if _mid_of:                                                # a knife is held as one gives somebody a hand, its back turned a little up: when you carry it as when you cut, so nothing turns in the fist between the two
		to = flat * lerpf(1.0, 0.35, low) + (above * lerpf(0.45, 0.10, low) + (Vector3.UP - t * t.y) * 0.9) * lerpf(0.25, 0.9, low)
	if to.length() > 0.08:
		var out := (all * Grips.keep_out(_bar, u * _thumb, (all.inverse() * to).normalized(), side)).normalized()
		var off := atan2(t.dot(w.cross(out)), w.dot(out))
		if _mid_of and minf(_calm, _at_work) > 0.4:                             # who chops holds on: the fist stays as it is until the wrist would really be bent
			off -= clampf(off, -HOLDS_ON, HOLDS_ON)
		var fast := 2.6 + 12.0 * smoothstep(0.45, 0.9, absf(off))   # further the wrist doesn't go: then the handle turns in the hand
		var most := (10.0 if _calm < 0.6 else 6.5) * dt            # once it has settled it goes round the handle without haste
		w = w.rotated(t, clampf(off * (1.0 - exp(-dt * fast)), -most, most))
	_w = (all.inverse() * w).normalized()
	_lean = lerpf(_lean, Grips.lean_for(t, d), 1.0 - exp(-dt * 9.0))
	var slides := _on.distance_to(_on_to)
	_on = _on.lerp(_on_to, 1.0 - exp(-dt * 4.0 / _shift_long))
	var g := Grips.fist_at(u * _thumb, _w, _lean, side, _on, float(_bar.r))
	fingers.fist(float(_bar.r), _lean, 1.0 - 0.30 * smoothstep(0.005, 0.05, slides))
	if _grab < 1.0:                                             # round the thing, not through it
		_grab = minf(1.0, _grab + dt / 0.28)
		var k := smoothstep(0.0, 1.0, _grab)
		var from := turn.affine_inverse() * _was_so
		var b := _part_way(0, from.basis, g.basis, k)
		var palm := Fingers.hollow(float(_bar.r))
		g = Transform3D(b, (from * palm).lerp(g * palm, k) - b * palm)
		fingers.fist(float(_bar.r), _lean, 1.0 - 0.45 * sin(PI * k))
	_so = turn * g
	return _so


## A hand under a piece of food or at the rim of a bowl. A job turns the thing as it shall lie, and doesn't ask where the arm comes from: if the
## wrist would point away from you, the hand goes round the thing until it doesn't. Round something long only to the other side of it.
const FREE := 0.75               # radians it may point past the shoulder before it does

func _beside_it(dt: float, at: Transform3D) -> Transform3D:
	return _gives(dt, _about(dt, at))


## A job tips it further than a wrist goes: then the hand turns a bit where it touches the thing, as a palm at a pot does
func _gives(dt: float, g: Transform3D) -> Transform3D:
	var d := cook.facing() * _go
	var axis := g.basis.z.cross(d)
	_give = lerpf(_give, clampf(g.basis.z.angle_to(d) - 0.95, 0.0, GIVES), 1.0 - exp(-dt * 10.0))
	if _give < 0.001 or axis.length() < 0.05:
		return g
	var b := Basis(axis.normalized(), _give) * g.basis
	return Transform3D(b, g * PALM - b * PALM)


var _give := 0.0


## so far it would still turn there
func _spare() -> float:
	return GIVES - _give if held and held.card.has("two") and not steers else 0.0


func _about(dt: float, at: Transform3D) -> Transform3D:
	var plain := at * grip
	if _sort < 0:
		_sort = _how_round()
	var up := at.basis.y if held.card.grips[0].has("rim") else Vector3.UP      # a tipped bowl is still held at its rim
	var c := at * held.shapes_middle()
	if _sort == 3:
		return _round_it(dt, plain, c)
	if _sort > 0 and held.holders.size() == 1 and up.y > 0.8:
		var z := plain.basis.z - up * plain.basis.z.dot(up)
		var to := cook.shoulder(side) - c
		to -= up * to.dot(up)
		if z.length() > 0.3 and to.length() > 0.05:
			var off := atan2(up.dot(z.cross(to)), z.dot(to))
			var go := off - clampf(off, -FREE, FREE)
			if _sort == 1:
				go = PI if absf(off) > (1.75 if absf(_went) < 1.5 else 1.40) else 0.0
			if absf(go) > 0.0 or absf(_went) > 0.001:
				_went += clampf(wrapf(go - _went, -PI, PI) * (1.0 - exp(-dt * 12.0)), -11.0 * dt, 11.0 * dt)
	if absf(_went) < 0.001:
		return plain
	var r := Basis(up, _went)
	return Transform3D(r * plain.basis, c + r * (plain.origin - c))


## A small round thing turns in the hand whichever way it likes: the hand stays over it or under it
func _round_it(dt: float, plain: Transform3D, c: Vector3) -> Transform3D:
	var arm := cook.shoulder(side) - c
	var one := {ball = Vector3.ZERO, r = 0.02}
	var over := Grips._place(one, side, Vector3.ZERO, arm).basis
	var under := Grips.under({grips = [one]}, side, Vector3.ZERO, arm).basis
	var b := plain.basis.orthonormalized()
	var to_over := (over * b.inverse()).get_rotation_quaternion()
	var to_under := (under * b.inverse()).get_rotation_quaternion()
	to_over = -to_over if to_over.w < 0.0 else to_over               # the short way round, at most half a turn
	to_under = -to_under if to_under.w < 0.0 else to_under
	var nearer := to_under.get_angle() - to_over.get_angle()
	_over_it = nearer > (-0.5 if _over_it else 0.5)
	var way := to_over if _over_it else to_under
	var far := way.get_angle()
	var goal := Quaternion().slerp(way, maxf(0.0, far - FREE) / far) if far > FREE else Quaternion()
	var gap := _roll.angle_to(goal)
	if gap > 0.001:
		_roll = _roll.slerp(goal, minf(1.0 - exp(-dt * 12.0), 11.0 * dt / gap)).normalized()
	if _roll.get_angle() < 0.001:
		return plain
	return Transform3D(Basis(_roll) * plain.basis, c + _roll * (plain.origin - c))


func _how_round() -> int:
	if held.card.has("two") or held.skin == null or held.skin.mesh == null:
		return 0
	if held.card.grips[0].has("rim"):
		return 2
	var s: Vector3 = held.skin.mesh.get_aabb().size
	var long := [s.x, s.y, s.z]                                # seen from above, as it lies now
	if held.card.grips[0].has("ball") and float(held.card.grips[0].r) < 0.05 and long.max() < long.min() * 1.7:
		return 3
	long.remove_at((held.global_basis.inverse() * Vector3.UP).abs().max_axis_index())
	return 2 if minf(long[0], long[1]) > maxf(long[0], long[1]) * 0.6 else 1


## Turned from one to the other by this share. Half a turn has two ways round: it stays with the one it began, also when the goal moves meanwhile
func _part_way(which: int, from: Basis, to: Basis, k: float) -> Basis:
	var way := (to * from.inverse()).get_rotation_quaternion()
	if way.dot(_ways[which]) < 0.0:
		way = -way
	_ways[which] = way
	return Basis(way.get_axis().normalized(), way.get_angle() * k) * from if way.get_angle() > 0.01 else to


## what it takes before it turns round on the handle. Two hands under a full pot stay as they are
func _firm() -> float:
	return INF if _bar.has("loop") else 0.8 if _bar.has("rail") else 0.3


## how high the table is there, or the ground
func _floor(at: Vector3) -> float:
	var p := Vector2(at.x, at.z)
	var table := cook.kitchen.table_at(p)
	return table.top if table.gap(p) < 0.03 else 0.0


## For an empty hand that holds on to something which is no Item, or steadies it: the rim of a ring, a pole, a rope. `at` and `along` in the world, `r` how
## thick. Sets its mood and gives back where the hand has to be, for example what a job's left() returns
func clasp(at: Vector3, along: Vector3, r := 0.012) -> Transform3D:
	var was := aim.basis.x.dot(along) * -side if mood == "steady" and push > 0.0 else 0.0
	mood = "steady"
	reach_to = null
	push = r * 10.0                                            # friends hear of it this way
	var d := (cook.shoulder(side) - at + cook.facing() * Vector3(side * 0.12, -0.22, 0.10)).normalized()
	return Grips.round_it(at, along, r, d, side, signf(was) if absf(was) > 0.1 else 0.0)


func let_go() -> void:
	_gave = held if cook.runner else null
	_gave_t = 0.25
	held = null
	_bar = {}
	_from = shown
	_t = 0.0
	_settle = LEAVE
	_ways[1] = Quaternion()
	fingers.speed = 11.0
	_fit_key = ""


## this friend's hand holds on to a thing that nobody lifts, here in the world. Every frame anew; `g`: how it closes round it, in its space
func tie(it: Item, at: Transform3D, g: Transform3D) -> void:
	if tied != it:
		_from = shown
		_settle = CATCH
		_t = 0.0
	tied = it
	_tie = at
	grip = g


func untie(it: Item) -> void:
	if tied == it:
		tied = null
		_from = shown
		_settle = CATCH
		_t = 0.0


## one drawn frame
func show_frame(dt: float, local: bool) -> void:
	_t = minf(1.0, _t + dt / _settle)
	if _gave:
		_gave_t -= dt
		if is_instance_valid(_gave) and _gave.pace().length() > 3.0:
			cook.runner.threw(number)
			_gave = null
		elif _gave_t <= 0.0:
			_gave = null
	var goal := aim
	if held:
		if steers or held.card.grips.is_empty():             # a station: its hands lie at its edge, see moves/haul.gd
			goal = held.drawn() * grip
		elif turning():
			goal = held.drawn() * grip
			if _bar:
				fingers.fist(float(_bar.r), _lean, lerpf(0.45, 1.0, smoothstep(0.3, 1.0, _shift)))
		elif _bar.is_empty():
			goal = _beside_it(dt, held.drawn())
		else:
			goal = held.drawn() * _fist(dt, _amid(dt))
	elif is_instance_valid(tied):
		goal = _tie
		reach_to = tied
		mood = "steady"
	if _t < 1.0:
		var e := _t * _t * (3.0 - 2.0 * _t)
		shown = Transform3D(_part_way(1, _from.basis, goal.basis, e), _from.origin.lerp(goal.origin, e))
	elif held or tied:
		shown = goal
	elif local:
		shown = goal
	else:
		shown = shown.interpolate_with(goal, 1.0 - exp(-40.0 * dt))
	global_transform = shown
	if held == null:
		_empty_fingers()
		_soft.clear()
	elif mood == "squeeze" and push > 0.0:                      # something soft in it, half a lemon: it closes right over that
		if _soft.is_empty():
			_soft = fingers.want.duplicate()
		fingers.speed = 16.0
		fingers.pose(0.20 + push * 0.30, 0.34 + push * 0.24, 0.36 + push * 0.24, 0.38 + push * 0.24, 0.42 + push * 0.24)
	elif _soft:
		for i in 15:
			fingers.want[i] = _soft[i]
		_soft.clear()
	fingers.update(dt)
	_elbow_room(dt)
	_arm()


func _empty_fingers() -> void:
	match mood:
		"press":
			fingers.speed = 18.0
			fingers.pose(0.05, 0.02 + push * 0.10, 0.02 + push * 0.12, 0.03 + push * 0.10, 0.05 + push * 0.08, 0.10)
		"fist":
			fingers.pose(0.55, 0.8, 0.85, 0.85, 0.9)
		"reach":
			fingers.speed = 13.0
			if reach_to:
				# close to the thing already, but not touching yet
				var key := "%d|%.2v" % [reach_to.id, grip.origin * 3.0]
				var bar := Grips.handle(reach_to.card, reach_to.handle_turn().affine_inverse() * (grip * Fingers.hollow(0.013)))
				if bar:
					fingers.fist(float(bar.r), 0.2, lerpf(0.30, 0.85, near))
					return
				if key != _fit_key:
					_fit_key = key
					fingers.wrap(reach_to.shapes(), grip)
					_fit = fingers.want.duplicate()
				for i in 15:
					fingers.want[i] = lerpf(0.02, _fit[i], lerpf(0.42, 0.92, near))
				fingers.want_spread = 0.09
		"steady":                                             # holds something still without taking it
			fingers.speed = 16.0
			if reach_to:
				var bar := Grips.handle(reach_to.card, reach_to.handle_turn().affine_inverse() * (grip * Fingers.hollow(0.013)))
				if bar:
					fingers.fist(float(bar.r), 0.1)
					return
				var key := "s%d|%.2v" % [reach_to.id, grip.origin * 3.0]
				if key != _fit_key:
					_fit_key = key
					fingers.wrap(reach_to.shapes(), grip)
					_fit = fingers.want.duplicate()
				for i in 15:
					fingers.want[i] = _fit[i]
			elif push > 0.0:                                   # see clasp()
				fingers.fist(push * 0.1, 0.15)
			else:
				fingers.pose(0.35, 0.4, 0.42, 0.45, 0.5, 0.04)
		"squeeze":                                            # closes round something soft, as far as it pushes
			fingers.speed = 24.0
			fingers.pose(0.12 + push * 0.42, 0.26 + push * 0.30, 0.28 + push * 0.30, 0.30 + push * 0.30, 0.34 + push * 0.30, 0.03)
		_:
			fingers.speed = 9.0
			if cook.on_log and cook.lap.is_valid():             # round the reins
				fingers.pose(0.5, 0.78, 0.82, 0.82, 0.86)
				return
			var b := sin(Time.get_ticks_msec() * 0.0011 + number * 2.0) * 0.015      # never quite still
			fingers.pose(0.18 + b, 0.16 + b, 0.20 + b * 1.3, 0.24 + b, 0.28 + b, 0.03)


# ---------------------------------------------------------------- the arm

const THICK := 0.052             # half a sleeve: so far the arm stays over a table
const ALONG := [0.095, 0.185, 0.276]      # where on the forearm it feels for tables and bowls


## the way a bent arm hangs by itself: from this wrist to its elbow
func _hangs(w: Vector3, s: Vector3) -> Vector3:
	var face := cook.facing()
	var far := (s - w).length()
	var dir := (s - w).normalized() if far > 0.001 else face.z
	var reach := clampf(far, 0.05, FORE + UPPER - 0.005)
	var along := (FORE * FORE - UPPER * UPPER + reach * reach) / (2.0 * reach)
	var pole := face * Vector3(side * (0.55 + 1.6 * wide), -1.0 + 0.7 * wide, 0.25)
	if cook.runner:                                         # lifts it to its mouth: the elbows come out to the sides and forward, they don't go through its back
		pole += face * Vector3(side * 0.80, -0.70, -0.55) * smoothstep(-0.12, 0.12, w.y - s.y)
	pole = (pole - dir * pole.dot(dir)).normalized()
	return (dir * along + pole * sqrt(maxf(FORE * FORE - along * along, 0.0))).normalized()


## What it costs to hold a stick with the wrist here and the thumb along `t`, with the elbow where it is best for that. `end` as for `Grips.wrong`
func ease(w: Vector3, t: Vector3, end: float) -> float:
	var s := cook.shoulder(side)
	var own := _hangs(w, s)
	var a := own.cross(cook.facing().y).normalized()
	var b := a.cross(own)
	var least := INF
	for q in _elbows():
		var d := (a * q.x + b * q.y + own * q.z).normalized()
		var up := s - w - d * FORE
		var cost := 0.45 * pow(d.angle_to(own), 2.0) + 9.0 * pow(maxf(0.0, absf(up.length() - UPPER) - 0.05), 2.0)
		if end != 0.0:
			cost += 0.5 * maxf(0.0, 0.2 - t.cross((d - t * d.dot(t)).normalized()).y * side)
		least = minf(least, cost + Grips.strain(t, d, (up + Vector3.UP * 0.2).normalized(), side))
	return least + Grips.wrong(t, end, Vector3.UP)


func _elbows() -> Array[Vector3]:
	if _tries.is_empty():
		_cost.resize(15)
		_cost.fill(-1.0)
		_tries.append(Vector3(0, 0, 1))
		for i in 14:
			var ang := TAU * (i / 6.0 if i < 6 else (i - 6) / 8.0 + 0.0625)
			var off := 0.50 if i < 6 else 1.05
			_tries.append(Vector3(cos(ang) * sin(off), sin(ang) * sin(off), cos(off)))
	return _tries


## Where the elbow goes. The straight way to the shoulder is best, but the wrist only bends so far, and no arm goes through a table or a bowl.
## A handful of ways are tried, a few of them each frame, and it moves softly towards the good ones.
func _elbow_room(dt: float) -> void:
	var face := cook.facing()
	if steers:                                              # a real arm: the cook knows how it hangs, see vr/arm.gd
		_go = face.inverse() * cook.forearm(self, dt)
		return
	if _mid_of != held or _bar.is_empty():
		_mid_of = null
	var real := shown
	if _mid_of:
		shown = _place_of_it() * _so
	var now := _find_elbow(dt)
	var w := real * WRIST
	if _mid_of:                                             # the elbow stays and the forearm swings from there
		_go_mid = face.inverse() * now
		var mid := shown * WRIST
		shown = real
		now = _over(w, (mid + now * FORE + (w - mid) * 0.30 - w).normalized())
	_go = (face.inverse() * _over_rim(w, _round(w, now, cook.shoulder(side), dt), dt)).normalized()


func _find_elbow(dt: float) -> Vector3:
	var face := cook.facing()
	var w := shown * WRIST
	var s := cook.shoulder(side)
	var far := (s - w).length()
	var dir := (s - w).normalized() if far > 0.001 else face.z
	var reach := clampf(far, 0.05, FORE + UPPER - 0.005)
	var along := (FORE * FORE - UPPER * UPPER + reach * reach) / (2.0 * reach)
	var by_itself := _hangs(w, s)
	_feel -= dt
	if _feel <= 0.0:
		_feel = 0.12
		_tight = not _sticks.is_empty() or _is_tight(w)          # who goes round a ladle mustn't end up in the tripod's leg
	var idle := held == null and mood == "rest" and not _tight
	if _cold:
		_cold = false
		_go = face.inverse() * by_itself
		_would = _go
	var goal := by_itself
	if not idle:
		_look -= dt
		if _look <= 0.0:
			_look = 0.22
			_see_things(w)
		var a := by_itself.cross(face.y).normalized()
		var b := a.cross(by_itself)
		_elbows()
		var at := face.inverse() * (w - cook.head)
		if _unseen > 0.0 and at.distance_to(_weighed) > 0.16:   # it shoots up into the picture: what was good down there would throw the elbow up high now
			_cost.fill(-1.0)
		if _cost[0] < 0.0:
			_weighed = at
		_beat = (_beat + 1) % (2 if cook.local else 4)            # a few of them now and then is enough, a phone feels every one
		if _beat == 0 or _cost[0] < 0.0:
			var table := cook.kitchen.table_at(Vector2(w.x, w.z))
			for i in 15 if _cost[0] < 0.0 else 4:
				_next = (_next + 1) % 15
				var q := _tries[_next]
				_cost[_next] = _price(w, (a * q.x + b * q.y + by_itself * q.z).normalized(), s, by_itself, table)
			var least := INF
			for c in _cost:
				least = minf(least, c)
			_best = Vector3.ZERO
			for i in 15:
				_best += _tries[i] * exp((least - _cost[i]) * 9.0)
		goal = (a * _best.x + b * _best.y + by_itself * _best.z).normalized()
		if cook.runner:                                         # one sees both ends of this arm: its bones keep their length, only the way the elbow points is free
			var off := goal - dir * goal.dot(dir)
			if off.length() > 0.05:
				goal = (dir * along + off.normalized() * sqrt(maxf(FORE * FORE - along * along, 0.0))).normalized()
		if _mid_of and _low > 0.0:                              # who chops stands behind the knife: the forearm goes on where the handle points, a little outwards
			var t := (_place_of_it().basis * held.handle_turn().basis * (_bar.to - _bar.bar as Vector3)).normalized() * _thumb
			var back := Vector3(-t.x, 0.0, -t.z)
			if back.length() > 0.3:
				back = (back.normalized().rotated(Vector3.UP, BEHIND * side) + Vector3.UP * clampf(0.18 - t.y * 1.8, 0.18, 0.60)).normalized()      # with the tip down and the handle up the elbow goes up too, or the wrist would have to make up for it
				goal = goal.slerp(back, _low * 0.85)
	else:
		_cost.fill(-1.0)
	_unseen = 0.13 if cook.local and _out_of_sight(w) else _unseen - dt      # it comes in from below: as it belongs there, not as it hung a moment ago
	var now := face * _would
	now = now.slerp(goal, 1.0 - exp(-dt * (90.0 if _unseen > 0.0 else 14.0 if idle else 9.0))) if now.dot(goal) > -0.99 else goal
	now = _over(w, now.normalized())
	_would = (face.inverse() * now).normalized()
	return now


## nothing of glove, cuff and elbow was in the picture until now
func _out_of_sight(w: Vector3) -> bool:
	var eye := cook.gaze().inverse()
	for p: Vector3 in [shown.origin, w, elbow]:
		var q := eye * (p - cook.head)
		if q.z < -0.05 and absf(q.x / q.z) < 1.15 and absf(q.y / q.z) < 0.72:
			return false
	return true


var _unseen := 0.0
var _weighed := Vector3.ZERO     # where the hand was, seen from the head, when all ways were weighed at once


## what a way for the forearm costs
func _price(wr: Vector3, d: Vector3, s: Vector3, by_itself: Vector3, table: Table) -> float:
	var e := wr + d * FORE
	var up := s - e
	var cost := 0.45 * pow(d.angle_to(by_itself), 2.0) + (90.0 if cook.runner else 9.0) * pow(maxf(0.0, absf(up.length() - UPPER) - 0.05), 2.0)      # on a body one sees where the arm begins
	if held and _bar and not steers:
		var t := (_place_of_it().basis * held.handle_turn().basis * (_bar.to - _bar.bar as Vector3)).normalized() * _thumb
		var one := _thumb * _end
		up = (up + Vector3.UP * 0.2).normalized()               # as it holds it now, or round the other way
		if _end != 0.0:                                         # a tool is held from above, not from below
			cost += 0.5 * maxf(0.0, 0.2 - t.cross((d - t * d.dot(t)).normalized()).y * side)
		cost += minf(Grips.strain(t, d, up, side) + Grips.wrong(t, one, Vector3.UP), Grips.strain(-t, d, up, side) + Grips.wrong(-t, -one, Vector3.UP) + (INF if sure else _firm()))
		if _bar.has("mug") or _bar.has("loop") or _bar.has("rail"):                 # its handle lets the hand in from one side only: the elbow goes there
			var all := held.drawn().basis * held.handle_turn().basis
			var flat := d - t * d.dot(t)
			if flat.length() > 0.02:
				var w := (all * Grips.keep_out(_bar, all.inverse() * t, (all.inverse() * flat).normalized(), side)).normalized()
				cost += pow(maxf(0.0, w.angle_to(flat) * flat.length() - 0.15) / 0.40, 2.0)
	else:
		cost += pow(maxf(0.0, shown.basis.z.angle_to(d) - 0.35 - _spare()) / (0.95 if cook.runner else 0.55), 2.0)
	if held and not steers and held.card.has("two"):             # further than it bends the arm doesn't get, so nothing is won there
		cost += 60.0 * maxf(0.0, shown.basis.z.angle_to(d) - BENDS - _spare())
	for k: float in ALONG:
		cost += _under(wr + d * k, table)
	if held and held.card.has("solid") and held.card.solid[0].has("wall"):      # nor through the pot it holds
		var brim: Array = held.card.solid[0].wall[-1]
		var inv := held.drawn().affine_inverse()
		var a := inv * (wr + d * 0.12)
		var b := inv * (wr + d * 0.23)
		for p: Vector3 in [a, b]:
			var deep := minf(held.round_part() + THICK * 0.8 - Vector2(p.x, p.z).length(), float(brim[1]) + THICK * 0.8 - p.y)
			if deep > 0.0 and p.y > -THICK * 0.8:
				cost += 0.2 + pow(minf(deep, p.y + THICK * 0.8) / 0.05, 2.0)
	if _tight:
		cost += _through(wr, e, s)
	if _sticks:
		var deep := _on_sticks(wr, e, s) + 0.02
		cost += 0.0 if deep <= 0.0 else 0.8 + 45.0 * deep
	return cost + _under(e.lerp(s, 0.4), table) + (_in_sight(wr, e, s) if cook.local and not cook.runner and not steers else 0.0)


## what your own arm hides from you when the elbow is here: it costs when it is more than a sleeve must, and when the elbow stands over the hand
func _in_sight(wr: Vector3, e: Vector3, s: Vector3) -> float:
	var eye := cook.gaze().inverse()
	var was := Vector3.INF
	var hides := 0.0
	var hand := eye * (wr - cook.head)
	for p: Vector3 in [wr, wr.lerp(e, 0.5), e, e.lerp(s, 0.33), e.lerp(s, 0.67)]:
		var q := eye * (p - cook.head)
		if q.z > -0.09:
			break
		var on := Vector3(q.x / -q.z, q.y / -q.z, THICK * 2.0 / -q.z)
		if was != Vector3.INF and absf(on.x) < 1.05 and absf(on.y) < 0.65:
			hides += Vector2(on.x - was.x, on.y - was.y).length() * (on.z + was.z) * 0.5
		was = on
	var elbow_ := eye * (e - cook.head)
	var over := elbow_.y / maxf(0.12, -elbow_.z) - hand.y / maxf(0.12, -hand.z)
	return 2.2 * maxf(0.0, hides - 0.24) + 3.0 * pow(maxf(0.0, over + 0.05), 2.0)


## is there anything solid but a table's own top within the arm's reach? Mostly not, and then nobody has to ask about every way
func _is_tight(w: Vector3) -> bool:
	if _ball == null:
		_ball = SphereShape3D.new()
		_ball.radius = 0.30
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _ball
	q.collision_mask = 1
	q.transform.origin = w.lerp(cook.shoulder(side), 0.45)
	return not cook.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


var _tight := false
var _feel := 0.0
static var _ball: SphereShape3D


## The last word about the arm: not through anything solid. Is it in something this way, then it goes the nearest way that is free, at once;
## back it comes calmly
func _round(w: Vector3, d: Vector3, s: Vector3, dt: float) -> Vector3:
	wedged = maxf(0.0, wedged - dt)
	if not _tight and _dodge == Vector3.ZERO and _sticks.is_empty() or cook.runner or not cook.local:
		return d
	var face := cook.facing()
	var goal := d
	if _dodge != Vector3.ZERO:                                 # out of the way a moment ago: back only as far as there is room
		var from := face * _dodge
		var back := from.slerp(d, 1.0 - exp(-dt * 7.0)).normalized() if from.dot(d) > -0.99 else d
		if back.dot(d) > 0.9995:
			back = d
			_dodge = Vector3.ZERO
		if not _blocked(w, back, s):
			if _dodge != Vector3.ZERO:
				_dodge = face.inverse() * back
			return back
		if _sticks or not _blocked(w, from, s):                 # looks from where it is, or it would leap from one side of a handle to the other
			d = _bent(from)                                    # and the hand that tips a tray doesn't leave it behind
	if not _blocked(w, d, s):
		_dodge = Vector3.ZERO if _dodge == Vector3.ZERO else face.inverse() * d
		return d
	var a := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var most := maxf(UPPER * 1.25, (w.distance_to(s) - FORE) * 1.2)      # further away than an arm is long the upper arm stretches anyway
	var thin := Vector3.ZERO                                   # no way is quite free: then rather through a thin handle than through a post
	var least := INF
	var best := d
	for off: float in [0.15, 0.3, 0.5, 0.75, 1.05, 1.4]:
		if off > least:
			break
		for i in 10:
			var way := d.rotated(a.rotated(d, TAU * i / 10.0), off)
			var far := (w + way * FORE).distance_to(s)
			var cost := off + far * 0.1 + maxf(0.0, -way.dot(face.z)) + (1.2 * maxf(0.0, way.y - 0.3) if _sticks else 0.0)      # an elbow isn't in front of its hand, and past a ladle rather low than up in the air
			if far > most or far < 0.05 or cost >= least:     # the upper arm has to reach it
				continue
			if not _blocked(w, way, s):
				least = cost
				best = way
			elif thin == Vector3.ZERO and _sticks and _through(w, w + _bent(way) * FORE, s) == 0.0:
				thin = way
	if least < INF:
		best = _bent(best)
		_dodge = face.inverse() * best
		return best
	if thin != Vector3.ZERO and _through(w, w + _bent(goal) * FORE, s) > 0.0:
		thin = _bent(thin)
		_dodge = face.inverse() * thin
		return thin
	if _through(w, w + goal * FORE, s) > 0.0:                   # past a handle it is only awkward
		wedged = 0.5
	return goal


func _blocked(w: Vector3, d: Vector3, s: Vector3) -> bool:
	d = _bent(d)
	return _on_sticks(w, w + d * FORE, s) > 0.0 or (_tight or _dodge != Vector3.ZERO) and _through(w, w + d * FORE, s) > 0.0


## further than that the wrist doesn't bend: where the arm really is then, see _arm. A fist that is just turning round comes after by itself
func _bent(d: Vector3) -> Vector3:
	if _sticks.is_empty() and _bar and not (held and held.card.has("two")):
		return d
	var off := shown.basis.z.angle_to(d)
	var most := BENDS + _spare()
	return shown.basis.z.slerp(d, most / off).normalized() if off > most and off < 3.1 else d


## how deep the sleeve would be in a handle that leans there, metres. Less than nothing: so far away from it
func _on_sticks(w: Vector3, e: Vector3, s: Vector3) -> float:
	var deep := -INF
	for o: Array in _sticks:
		if not is_instance_valid(o[0]) or not (o[0] as Item).holders.is_empty():
			continue
		var t := (o[0] as Item).global_transform
		var a: Vector3 = t * (o[1] as Vector3)
		var b: Vector3 = t * (o[2] as Vector3)
		for arm: Array in [[w.lerp(e, 0.15), e], [e, e.lerp(s, 0.8)]]:
			var c := Geometry3D.get_closest_points_between_segments(arm[0], arm[1], a, b)
			deep = maxf(deep, float(o[3]) + THICK - c[0].distance_to(c[1]))
	return deep


var _dodge := Vector3.ZERO
var well: Item                   # it is down in this pot: the arm comes over the rim, not through the wall
var wedged := 0.0                # seconds: just now there was no way at all for the arm, so the hand has to come back


static var _tube: CapsuleShape3D

## what it costs that the arm goes through a post, a crate or a stove this way: as thick as its sleeve is, not only its middle
func _through(wr: Vector3, e: Vector3, s: Vector3) -> float:
	return 2.0 * float(_tube_hits(wr.lerp(e, 0.15), e)) + 1.6 * float(_tube_hits(e, e.lerp(s, 0.8)))


func _tube_hits(a: Vector3, b: Vector3) -> bool:
	if _tube == null:
		_tube = CapsuleShape3D.new()
		_tube.radius = THICK
	var long := a.distance_to(b)
	if long < 0.02:
		return false
	_tube.height = long + THICK * 2.0
	var y := (b - a) / long
	var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _tube
	q.collision_mask = 1
	q.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	return not cook.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## how deep this place of the sleeve would be in a table, or in what stands there
func _under(p: Vector3, table: Table) -> float:
	var high := -1.0
	if p.y < table.top + THICK + 0.30 and table.gap(Vector2(p.x, p.z)) < 0.02:
		high = table.top
	for o: Array in _things:
		if p.y < float(o[3]) + THICK and Vector2(p.x - float(o[0]), p.z - float(o[1])).length() < float(o[2]) + THICK * 0.7:
			high = maxf(high, o[3])
	var deep := high + THICK - p.y
	return 0.0 if deep <= 0.0 else 0.4 + pow(deep / 0.045, 2.0)


## Whatever was decided: over a table the arm is over it
func _over(w: Vector3, d: Vector3) -> Vector3:
	var table := cook.kitchen.table_at(Vector2(w.x, w.z))
	for i in 2:
		for k: float in ALONG:
			var p := w + d * k
			if table.gap(Vector2(p.x, p.z)) < 0.03 and p.y > table.top - 0.45:
				var up := (table.top + THICK - w.y) / k
				if d.y < up:
					up = minf(up, 0.94)
					var flat := Vector3(d.x, 0, d.z)
					flat = flat.normalized() if flat.length() > 0.02 else cook.facing().z
					d = flat * sqrt(1.0 - up * up) + Vector3.UP * up
	return d


## The same for a pot the hand reaches into: as steep as it must be to come over its rim
func _over_rim(w: Vector3, d: Vector3, dt: float) -> Vector3:
	if not is_instance_valid(well) or steers:
		_raised = move_toward(_raised, 0.0, dt * 5.0)
		return _lifted(d, _raised) if _raised > 0.0 else d
	var wall: Dictionary = well.card.solid[0]
	var back := well.global_transform.affine_inverse()
	var flat := Vector3(d.x, 0, d.z)
	flat = flat.normalized() if flat.length() > 0.02 else cook.facing().z
	var was := asin(clampf(d.y, -1.0, 1.0))
	var free := func(up: float) -> bool:
		var way := flat * cos(up) + Vector3.UP * sin(up)
		for i in 9:
			if ShapeMath.one(wall, back * (w + way * FORE * i / 8.0)) < lerpf(sleeve[0], sleeve[1], i / 8.0):
				return false
		return true
	var up := was
	while up < 1.0 and not free.call(up):
		up += 0.12
	if up > was:
		var low := up - 0.12
		for i in 4:
			var mid := (low + up) * 0.5
			if free.call(mid):
				up = mid
			else:
				low = mid
	_raised = move_toward(_raised, up - was, dt * 7.0)
	return _lifted(d, _raised)


var _raised := 0.0               # so much steeper than it would be by itself, radians: it comes and goes, it doesn't jump


func _lifted(d: Vector3, by: float) -> Vector3:
	var flat := Vector3(d.x, 0, d.z)
	flat = flat.normalized() if flat.length() > 0.02 else cook.facing().z
	var up := minf(asin(clampf(d.y, -1.0, 1.0)) + by, 1.5)
	return flat * cos(up) + Vector3.UP * sin(up)


func _see_things(w: Vector3) -> void:
	_things.clear()
	_sticks.clear()
	for o in cook.kitchen.items:
		if o.holders.is_empty() and o != reach_to and o.card.has("solid") and o.global_position.distance_squared_to(w) < 0.8:
			for q: Dictionary in o.card.solid:
				if q.has("bar") and (q.bar as Vector3).distance_squared_to(q.to) > 0.02 and absf((o.global_basis * (q.to - q.bar as Vector3).normalized()).y) > 0.35:
					_sticks.append([o, q.bar, q.to, q.r])
		if o.holders.is_empty() and o.inside == null and o.carrier == null and o != reach_to and o.skin and o.skin.mesh:
			var p := o.global_position
			if Vector2(p.x - w.x, p.z - w.z).length_squared() < 0.30 and absf(p.y - w.y) < 0.5:
				var high := p.y + (o.skin.mesh.get_aabb().end.y if o.global_basis.y.y > 0.8 else 0.05)
				if high > cook.kitchen.top_at(Vector2(p.x, p.z)) + 0.035:
					_things.append([p.x, p.z, minf(o.wide(), o.round_part()), high])


## forearm and sleeve go where _elbow_room says; the hand itself stays exactly where it is
func _arm() -> void:
	var inv := shown.affine_inverse()
	var d := (inv.basis * (cook.facing() * _go)).normalized()
	var ang := Vector3.BACK.angle_to(d)
	var bends := 1.70 if cook.runner else 1.50 if steers else BENDS       # a wrist only bends so far; a body's a little further, or its elbow ends up in its chest
	if ang > bends:
		d = Vector3.BACK.slerp(d, bends / ang).normalized()
	var r := Quaternion(Vector3.BACK, d)
	_sk.set_bone_pose_rotation(_wrist, r)
	var back := r.inverse()
	_sk.set_bone_pose_rotation(_palm, back)
	_sk.set_bone_pose_position(_palm, back * Vector3(0, 0, -0.024))
	var e := WRIST + d * FORE
	elbow = shown * e
	var s: Vector3 = inv * (cook.shoulder(side) + (cook.gaze().y * -0.30 * smoothstep(0.75, 1.05, -cook.pitch) if cook.local and not steers else Vector3.ZERO))   # looking down at your feet you would see where the sleeve ends
	var up := (back * (s - e)).normalized()
	var a2 := Vector3.BACK.angle_to(up)
	var folds := 2.85 if cook.runner else 2.2         # with a cup at the mouth it is folded nearly shut
	if a2 > folds:
		up = Vector3.BACK.slerp(up, folds / a2).normalized()
	_sk.set_bone_pose_rotation(_elbow, Quaternion(Vector3.BACK, up))
	_sk.set_bone_pose_scale(_elbow, Vector3(1, 1, clampf((s - e).length() / UPPER, 0.2 if cook.runner else 0.75, 4.0)))   # you can reach further than this arm is long. On a body it never goes on behind the shoulder


## the points of this hand that press into soft food: [place, radius]
func press_points() -> Array:
	var out := [[aim * Vector3(0.0, -0.004, 0.012), 0.036], [aim * Vector3(-0.004 * side, 0.0, -0.034), 0.030]]
	for f in 5:
		var p: Array = fingers._chain(f, [fingers.now[f * 3], fingers.now[f * 3 + 1], fingers.now[f * 3 + 2]])
		out.append([aim * ((p[3] as Vector3) * 0.75 + (p[2] as Vector3) * 0.25), 0.0125])
	return out
