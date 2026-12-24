class_name FlatHands
extends RefCounted
## A flat screen has no hands of its own, so this lends you a pair. You look around as in any game, aim at a thing and press:
## the hand does the reaching. There is one button.
##
## - Press on a thing: it is in your hand. Press again somewhere: it stands there. Or press, move, let go: put down where you let go.
## - Keep pressing on what fits the thing you hold, and your movement is the movement:
##   a bowl over a pot, pull down to pour. A ladle in a pot, circle to stir. An empty hand on dough, push to knead.
##
## Mouse and touch both come through here. It only ever sets where the hands are, so nothing else knows it isn't VR.

const REACH := 1.5               # metres from your eyes
const SEE := 0b1011              # table, loose things, things in hands
const TABLE_Y := Kitchen.TOP

enum { FREE, TAKING, CARRY, OUT, PUTTING, POUR, STIR, KNEAD, WORK }

## what the device says, refreshed every frame
var hover := true                # the hand already opens towards what you look at
var by_finger := false           # false: you aim with the middle of the picture
var at := Vector2(320, 180)      # where you point, on the small picture
var grip := false:                # the button, or the finger, is down
	set(v):
		_struck = _struck or (v and not grip)
		grip = v
var _struck := false             # pressed since the last frame, even if it is already let go again
var drag := Vector2.ZERO         # movement since the last frame while a job runs, 1 = the height of the picture
var look := Vector2.ZERO         # radians since the last frame
var walk := Vector2.ZERO
var turn := 0.0                  # the wheel or a second finger, radians since the last frame
var fat := 0.022                 # how far around the point it looks for something: more for a finger

var cook: Cook
var view_size := Vector2(640, 360)
var state := FREE
var over: Item                   # what you look at and could take, or work on
var job := ""                    # what pressing does now: take, knead, put, drop, cover, pour, stir, offer
var done := {}                   # jobs you have really done once: no more pictures about them

var jobs: Array[HandJob] = []    # every file in input/jobs/
var _job: HandJob                # the one that fits here, or runs

var _was := false
var _t := 0.0                    # seconds in this state
var _hit := {}                   # what the pointer finds
var _spot := Vector3.ZERO
var _moved := 0.0                # how far you moved during this press
var _pick_spot := Vector3.ZERO
var _fresh := false              # this press took the thing
var _dwell := 0.0
var _pose := Transform3D()       # the held thing, seen from your body, so it never lags behind when you turn
var _vessel: Item                # what you pour into or stir in
var _tip := 0.0                  # radians
var _shown_tip := 0.0
var _ring := Vector2.ZERO        # where the ladle is in the pot
var _on := Vector2.ZERO          # where the hand is on the dough
var _dough: Dough
var _after := Vector3.INF        # what you were working on a moment ago
var _place := Transform3D()
var _place_for := Vector3.INF
var _place_ok := false
var _foot := {}
var _ready := 0.0
var _left := 0.0                 # how much the left hand helps


func _init() -> void:
	for n in ResourceLoader.list_directory("res://input/jobs"):
		if n.ends_with(".gd"):
			var j: HandJob = load("res://input/jobs/" + n).new()
			j.f = self
			jobs.append(j)


func hand() -> Hand:
	return cook.hands[0]


func other() -> Hand:
	return cook.hands[1]


## a job runs: the view stands still and your movement goes into the hand
func working() -> bool:
	return state == POUR or state == STIR or state == KNEAD or state == WORK


func _go(to: int) -> void:
	state = to
	_t = 0.0


func frame(dt: float) -> void:
	var now := grip or _struck
	_struck = false
	var down := now and not _was
	var up := _was and not now
	_was = now
	_t += dt
	if not by_finger:
		at = view_size * 0.5
	var h := hand()
	if h.held == null and state not in [FREE, TAKING, KNEAD]:      # a friend took it out of your hand
		_let_go_left()
		_go(FREE)
	_turn(dt)
	_see()
	match state:
		FREE:
			_idle(dt)
			if down:
				_begin()
		TAKING:
			_take(dt)
		CARRY:
			var wait: Variant = _job.hover(dt) if _job else null
			_carry(dt, wait if wait != null else _in_hand(), 13.0)
			if down:
				_use()
		OUT:
			_hold_out(dt)
			if up:
				_let_down()
		PUTTING:
			_put(dt)
		POUR:
			_pour(dt)
			if up:
				if _tip > 1.0:
					done.pour = true
				_go(CARRY)
		STIR:
			_do_stir(dt)
			if up:
				if _moved > 0.6:
					done.stir = true
				if _t < 0.22 and _moved < 0.03:              # just a click: leave it standing in there
					_leave_ladle()
				else:
					_go(CARRY)
		KNEAD:
			_knead(dt)
			if up:
				h.push = 0.0
				h.mood = "rest"
				if _t < 0.22 and _moved < 0.03:
					_start_take(_dough)
				else:
					if _moved > 0.3:
						done.knead = true
					cook.kitchen.press_end(_dough)
					_go(FREE)
				_dough = null
		WORK:
			var goal := _job.frame(dt, drag)
			if h.held:
				_carry(dt, goal, 20.0)
			if up:
				_job.end(_moved, _t)
				if _moved > 0.1:
					done[_job.title()] = true
				_go(CARRY if h.held else FREE)
	_left_hand(dt)
	_light(over if hover and not working() and state != TAKING else null)
	drag = Vector2.ZERO
	look = Vector2.ZERO
	turn = 0.0


var _lit: Item


## what you aim at catches a little light
func _light(it: Item) -> void:
	if it == _lit:
		return
	if is_instance_valid(_lit):
		_lit.skin.material_overlay = null
	_lit = it
	if it:
		it.skin.material_overlay = preload("res://look/aimed.tres")


# ---------------------------------------------------------------- looking and walking

func _turn(dt: float) -> void:
	var c := cook
	if working():
		var goal := _job.work_at() if state == WORK else _dough.global_position if state == KNEAD else _vessel.global_position + Vector3.UP * 0.12
		c.lean_to = goal
		c.lean_near = 0.5
		var d := goal - c.head
		var t := (1.0 - exp(-7.0 * dt)) * (1.0 - smoothstep(0.5, 0.9, _t))
		c.yaw = lerp_angle(c.yaw, atan2(-d.x, -d.z), t)
		c.pitch = lerpf(c.pitch, atan2(d.y, Vector2(d.x, d.z).length()), t)
		_moved += drag.length()
		_after = goal
	else:
		c.yaw -= look.x
		c.pitch = clampf(c.pitch - look.y, -1.35, 1.2)
		var far := state in [TAKING, OUT, PUTTING] and not by_finger      # under a finger the picture must not slide away
		c.lean_near = 0.8
		if look.length() > 0.004 or walk != Vector2.ZERO:       # you stay bent over the pot until you look away
			_after = Vector3.INF
		c.lean_to = (_place.origin if state == PUTTING else over.global_position if state == TAKING and over else _spot) if far and _spot != Vector3.INF else Vector3.INF
		if _after != Vector3.INF:
			c.lean_near = 0.5
			c.lean_to = _after
	if walk != Vector2.ZERO and not working():
		var go := c.facing() * Vector3(walk.x, 0, walk.y).limit_length(1.0) * 1.9 * dt
		c.place = c.kitchen.room_for(c.place, c.place + Vector2(go.x, go.z))


## turns the head to a point, for tests and the speed check
func look_to(p: Vector3) -> void:
	var d := p - cook.head
	cook.yaw = atan2(-d.x, -d.z)
	cook.pitch = atan2(d.y, Vector2(d.x, d.z).length())


func _space() -> PhysicsDirectSpaceState3D:
	return cook.get_world_3d().direct_space_state


func _own() -> Array[RID]:
	var out: Array[RID] = []
	if hand().held:
		out.append(hand().held.get_rid())
		for o in hand().held.cargo:
			out.append(o.get_rid())
	return out


func _find() -> Dictionary:
	var a := cook.camera.project_ray_origin(at)
	var n := cook.camera.project_ray_normal(at)
	var own := _own()
	var hit := _space().intersect_ray(PhysicsRayQueryParameters3D.create(a, a + n * 3.0, SEE, own))
	if hit and hit.collider is Item and not hit.collider.card.has("tray"):
		return hit
	if hand().held:
		return hit
	# a small thing right beside the point counts too
	var s := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = fat
	s.shape = ball
	s.collision_mask = Item.LAYER | Item.CARRIED
	if hit and hit.collider is Item:                       # on a board: first whatever lies on it
		own.append(hit.collider.get_rid())
	s.exclude = own
	s.transform = Transform3D(Basis(), a + n * 0.2)
	s.motion = n * (2.4 if hit.is_empty() else maxf(0.05, (hit.position as Vector3).distance_to(a) - 0.2))
	var f := _space().cast_motion(s)
	if f[1] < 1.0:
		s.transform.origin += s.motion * f[1]
		s.motion = Vector3.ZERO
		var i := _space().get_rest_info(s)
		if i:
			var o := instance_from_id(i.collider_id)
			if o is Item:
				return {collider = o, position = i.point, normal = i.normal}
	return hit


func _near(p: Vector3) -> bool:
	return Vector2(p.x - cook.place.x, p.z - cook.place.y).length() < REACH


## what is under the pointer, and what would pressing do
func _see() -> void:
	if working() or state == TAKING or state == PUTTING:
		return
	over = null
	job = ""
	_spot = Vector3.INF
	_hit = _find()
	var it: Item = _hit.collider if _hit and _hit.collider is Item else null
	var held := hand().held
	for j in jobs:
		var on := j.fits(held, _hit)
		if on and _near(on.global_position):
			_job = j
			over = on
			job = j.title()
			_spot = _hit.get("position", on.global_position)
			return
	_job = null
	if held == null:
		if it and it.card.has("bulk"):                         # a heap of nuts goes with its bowl
			var full := cook.kitchen.vessel_at(it.global_position, it)
			it = full if full else it
		if it and _near(it.global_position):
			over = it
			_spot = _hit.position
			job = "knead" if it is Dough and it.press_here(it.global_position) else "take"
		return
	if _hit.is_empty() or not _near(_hit.position):
		job = "offer"
		return
	var p: Vector3 = _hit.position
	_spot = p
	var v: Item = null
	if it:
		v = it if it.is_vessel() else cook.kitchen.vessel_at(p, held)
	if v and v != held:
		var wide := v.round_part()
		if cook.kitchen.ask("pours", held) and not (held.kind == "ladle" and v.kind == "pot") or held.cargo.any(func(o: Item) -> bool: return minf(o.wide(), o.round_part()) < wide * 0.9) and not held.card.has("covers"):
			job = "pour"
		elif held.kind == "ladle" and wide > 0.1:
			job = "stir"
		elif held.card.get("covers", "") == v.kind:
			job = "cover"
		elif held.card.has("goes_in") and minf(held.wide(), held.round_part()) < wide * 0.85:
			job = "drop"
		if job != "":
			over = v
			_spot = v.global_position
			return
	job = "put"
	if it == null and p.y < TABLE_Y - 0.1:                   # the side of the cart or the ground: the nearest edge of the table
		var t := Kitchen.TABLE
		var q := Vector2(clampf(p.x, -t.x, t.x), clampf(p.z, -t.y, t.y))
		if q.distance_to(Vector2(p.x, p.z)) > 0.35:
			job = "offer"
			_spot = Vector3.INF
			return
		_spot = Vector3(q.x, TABLE_Y, q.y)


# ---------------------------------------------------------------- taking

func _idle(dt: float) -> void:
	var h := hand()
	h.squeeze = 0.0
	h.push = 0.0
	var near := cook.kitchen.table_gap(cook.place) < 0.9 and cook.pitch < 0.1
	_ready = move_toward(_ready, 1.0 if near else 0.0, dt * 4.0)
	var goal := cook.rest_place(0, smoothstep(0.0, 1.0, _ready))
	if over and job == "take" and hover:
		_choose_grip(h, over)
		h.reach_to = over
		h.mood = "reach"
		var there := over.global_transform * h.grip
		goal = Transform3D(Basis(goal.basis.get_rotation_quaternion().slerp(there.basis.get_rotation_quaternion(), 0.45)), goal.origin + (there.origin - goal.origin) * 0.22)
	else:
		h.reach_to = null
		h.mood = "rest"
	_glide(h, goal, 12.0, dt)


var _was_frame := Transform3D()


## moves a hand softly, but always together with your body
func _glide(h: Hand, goal: Transform3D, speed: float, dt: float) -> void:
	var f := cook.global_frame()
	var now := _was_frame * h.aim if _was_frame != Transform3D() else f.affine_inverse() * h.aim
	h.aim = f * now.interpolate_with(f.affine_inverse() * goal, 1.0 - exp(-speed * dt))


func _choose_grip(h: Hand, it: Item) -> void:
	var inv := it.global_transform.affine_inverse()
	var p := it.global_position
	if it.card.has("two"):
		h.grip = it.grip_for(h.side, inv * (p + cook.facing().x * h.side * it.wide()), inv.basis * _arm(p, h.side))
	else:
		h.grip = it.grip_for(h.side, inv * _spot if _spot != Vector3.INF else Vector3.ZERO, inv.basis * _arm(p, h.side))


## from a place back to the shoulder
func _arm(p: Vector3, side: float) -> Vector3:
	var a := cook.shoulder(side) - p
	var close := 1.0 - smoothstep(0.22, 0.60, Vector2(cook.head.x - p.x, cook.head.z - p.z).length())
	return a + cook.facing() * Vector3(side * lerpf(0.08, 0.35, close), 0, 0.12)


func _begin() -> void:
	_moved = 0.0
	if _job:
		_start_job()
	elif job == "take":
		_start_take(over)
	elif job == "knead":
		_dough = over as Dough
		var q := _spot - _dough.global_position
		var f := cook.facing().inverse()
		var r := f * Vector3(q.x, 0, q.z)
		_on = Vector2(r.x, r.z).limit_length(_dough.radius * 0.55)
		_go(KNEAD)


func _start_take(it: Item) -> void:
	over = it
	_spot = it.global_position if _spot == Vector3.INF else _spot
	_pick_spot = _spot
	_choose_grip(hand(), it)
	_fresh = true
	_go(TAKING)


func _take(dt: float) -> void:
	var h := hand()
	if over == null or not is_instance_valid(over):
		_go(FREE)
		return
	var goal := over.global_transform * h.grip
	h.mood = "reach"
	h.reach_to = over
	h.aim = h.aim.interpolate_with(goal, 1.0 - exp(-26.0 * dt))
	h.squeeze = minf(1.0, _t / 0.12)
	if h.aim.origin.distance_to(goal.origin) > 0.02 and _t < 0.16:
		return
	h.aim = goal
	var it := over
	cook.kitchen.grab(h, it, h.grip)
	if it.card.has("two"):
		var o := other()
		var inv := it.global_transform.affine_inverse()
		var p := it.global_position
		var g := it.grip_for(o.side, inv * (p - cook.facing().x * it.wide()), inv.basis * _arm(p, o.side))
		o.aim = it.global_transform * g
		cook.kitchen.grab(o, it, g)
	_pose = cook.global_frame().affine_inverse() * it.global_transform
	_place_for = Vector3.INF
	_foot = {}
	_dwell = 0.0
	done.take = true
	_go(OUT if grip else CARRY)


# ---------------------------------------------------------------- in the hand

## how it lies in the hand here: turned so that the wrist points along your arm
func _turned(p: Vector3, flat: bool) -> Basis:
	var it := hand().held
	var g := hand().grip
	var deg: Vector3 = it.card.get("lay" if flat else "carry", Vector3.ZERO)
	var own := Basis.from_euler(deg * PI / 180.0)
	if it.card.has("two"):                                   # held with both hands it stays square to you
		var line := own * (g.origin - other().grip.origin)
		var across := cook.facing().x
		return Basis(Vector3.UP, atan2(across.x, across.z) - atan2(line.x, line.z)) * own
	if it.card.has("points"):
		return Basis(Vector3.UP, cook.yaw + float(it.card.points)) * own
	var arm := _arm(p, 1.0)
	var wrist := own * g.basis.z
	if Vector2(wrist.x, wrist.z).length() > 0.2:
		own = Basis(Vector3.UP, atan2(arm.x, arm.z) - atan2(wrist.x, wrist.z)) * own
	if not flat and it.card.has("palm"):                     # the hand turns over, so you see what you have
		own = Basis((own * g.basis.z).normalized(), deg_to_rad(float(it.card.palm))) * own
	return own


## the quiet place low in the picture where a thing waits until you use it
func _in_hand() -> Transform3D:
	var it := hand().held
	var v := cook.facing() * Basis(Vector3.RIGHT, cook.pitch * 0.72)
	var w := it.wide()
	var spot := Vector3(0.20 + w * 0.25, -0.235, -0.47 - w * 0.35)
	if it.card.has("two"):
		spot = Vector3(0.0, -0.38, -0.60)
	elif it is Dough:
		spot = Vector3(0.12, -0.16, -0.52)
	var p := cook.head + v * spot
	var b := _turned(p, false)
	if cook.kitchen.table_gap(Vector2(p.x, p.z)) < it.wide():  # above the table, not in it
		p.y = maxf(p.y, TABLE_Y + 0.03 + _under(p, it) + (_middle(it).y if it.card.has("two") else 0.06))
	# the middle of what you see goes there, not the thing's own zero point
	return Transform3D(b, p - b * _middle(it))


## how high the things stand that it is held over
func _under(p: Vector3, it: Item) -> float:
	var high := 0.0
	for o in cook.kitchen.items:
		if o != it and o.holders.is_empty() and o.inside == null and o.skin.mesh:
			var d := Vector2(o.global_position.x - p.x, o.global_position.z - p.z).length()
			if d < minf(it.wide(), 0.2) + minf(o.wide(), 0.2):
				high = maxf(high, o.global_position.y - TABLE_Y + minf(0.12, o.skin.mesh.get_aabb().end.y))
	return clampf(high, 0.0, 0.17)


func _middle(it: Item) -> Vector3:
	if it.kind == "ladle":
		return hand().grip.origin * 0.72
	if it is Dough or it.skin.mesh == null:
		return Vector3.ZERO
	return Vector3(0, it.skin.mesh.get_aabb().size.y * 0.5, 0)


func _carry(dt: float, goal: Transform3D, speed: float) -> void:
	var f := cook.global_frame()
	var h := hand()
	h.squeeze = 1.0
	h.reach_to = null
	_pose = _pose.interpolate_with(f.affine_inverse() * goal, 1.0 - exp(-speed * dt))
	_place_hands(f * _pose)


func _place_hands(t: Transform3D) -> void:
	var h := hand()
	t = t.orthonormalized()
	h.aim = t * h.grip
	if other().held == h.held:
		other().aim = t * other().grip


func _start_job() -> void:
	_job.begin(over, _spot)
	_go(WORK)


func _use() -> void:
	_moved = 0.0
	_fresh = false
	if _job:
		_start_job()
		return
	match job:
		"pour":
			_vessel = over
			_tip = 0.0
			_go(POUR)
		"stir":
			_vessel = over
			_ring = Vector2(0.03, 0.03)
			_go(STIR)
		_:
			_go(OUT)


## the thing is out where you point, and goes down there when you let go
func _hold_out(dt: float) -> void:
	var it := hand().held
	var far := _spot.distance_to(_pick_spot) if _spot != Vector3.INF else 1.0
	if far > 0.07:
		_moved = maxf(_moved, far)
	var goal := _pose
	match job:
		"put":
			_find_place()
			goal = _place if _place_ok else Transform3D(_turned(_spot, true), _spot)
			goal.origin.y += 0.075
		"drop", "cover", "pour", "stir":
			var v := over
			var p := Vector3(v.global_position.x, cook.kitchen.rim_of(v) + 0.03, v.global_position.z)
			if job == "drop":
				var q: Vector3 = _hit.position - v.global_position
				p += Vector3(q.x, 0, q.z).limit_length(maxf(0.0, v.round_part() - minf(it.wide(), 0.12) - 0.03))
			goal = Transform3D(_turned(p, true), p)
			if job == "pour" or job == "stir":                 # dragged over the pot and still holding: the job begins by itself
				goal = _over_lip(v, 0.0) if job == "pour" else _in_pot(v)
				_dwell += dt
				if _dwell > 0.30:
					_use()
					return
		_:
			var n := cook.camera.project_ray_normal(at)
			var p := cook.head + n * 0.62 + Vector3.DOWN * 0.08
			goal = Transform3D(_turned(p, true), p)
	if job != "pour" and job != "stir":
		_dwell = 0.0
	if _fresh and _moved < 0.07:                               # only just taken: it comes up a little, so you feel that you have it
		goal = Transform3D(goal.basis, goal.origin.lerp(_in_hand().origin, 0.25))
	if it is Dough and job == "put":
		goal.origin.y += it.hangs() * 0.6
	goal.origin.y += minf(0.10, (cook.global_frame() * _pose).origin.distance_to(goal.origin) * 0.30)       # over things, not through them
	_carry(dt, goal, 17.0)


func _let_down() -> void:
	if _fresh and _moved < 0.07:                               # a click: it stays in your hand
		_go(CARRY)
		return
	match job:
		"put":
			_find_place()
			if _place_ok:
				_go(PUTTING)
			else:
				_go(CARRY)
		"drop":
			_place = Transform3D(_turned(_spot, true), Vector3.ZERO)
			var v := over
			var q: Vector3 = _hit.position - v.global_position
			_place.origin = v.global_position + Vector3(q.x, 0, q.z).limit_length(maxf(0.0, v.round_part() - minf(hand().held.wide(), 0.12) - 0.03))
			_place.origin.y = cook.kitchen.rim_of(v) + 0.015
			_go(PUTTING)
		"cover":
			_place = Transform3D(_turned(_spot, true), Vector3(over.global_position.x, cook.kitchen.rim_of(over) + 0.003, over.global_position.z))
			_go(PUTTING)
		_:
			_go(CARRY)


func _put(dt: float) -> void:
	var now := cook.global_frame() * _pose
	var goal := _place
	var off := Vector2(now.origin.x - goal.origin.x, now.origin.z - goal.origin.z).length()
	goal.origin.y += minf(0.12, off * 0.7)                      # first across, then down
	_carry(dt, goal, 24.0)
	now = cook.global_frame() * _pose
	if now.origin.distance_to(_place.origin) < 0.006 or _t > 0.45:
		_place_hands(_place)
		var it := hand().held
		it.follow(0.0)
		_let_go_left()
		cook.kitchen.release(hand())
		hand().squeeze = 0.0
		done.put = true
		_go(FREE)


func _let_go_left() -> void:
	if other().held:
		cook.kitchen.release(other())


# ---------------------------------------------------------------- a free place on the table

## simple outlines of the held thing: enough to find room for it
func _outline(it: Item) -> Array:
	var out := []
	for s: Dictionary in it.card.solid:
		if s.has("wall"):
			var c := CylinderShape3D.new()
			c.radius = it.round_part()
			c.height = float(s.wall[-1][1]) - float(s.get("base", 0.0))
			out.append([c, Transform3D(Basis(), Vector3(0, float(s.get("base", 0.0)) + c.height * 0.5, 0))])
	for c in it.get_children():
		if c is CollisionShape3D and not (c.shape is ConvexPolygonShape3D and it.card.solid[0].has("wall")):
			out.append([c.shape, c.transform])
	return out


## the nearest place to where you point with room for it, so nothing ever gets pushed around
func _find_place() -> void:
	if _place_for.distance_to(_spot) < 0.008:
		return
	_place_for = _spot
	var it := hand().held
	var b := _turned(_spot, true)
	if _foot.get("of") != it:
		_foot = {of = it, shapes = _outline(it)}
	var own := _own()
	var t := Kitchen.TABLE - Vector2(0.01, 0.01)
	var space := _space()
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1 | Item.LAYER
	q.exclude = own
	q.motion = Vector3.DOWN * 0.40
	_place_ok = false
	var under := -_reaches(b, Vector3.DOWN)
	var from := Vector2(-t.x + _reaches(b, Vector3.LEFT), -t.y + _reaches(b, Vector3.FORWARD))      # all of it on the table
	var to := Vector2(t.x - _reaches(b, Vector3.RIGHT), t.y - _reaches(b, Vector3.BACK))
	var aim := Vector2(_spot.x, _spot.z).clamp(from, to)
	for k in 150:
		var a := k * 2.39996
		var r := 0.042 * sqrt(k)
		var p := Vector3(aim.x + cos(a) * r, 0, aim.y + sin(a) * r)
		if p.x < from.x or p.x > to.x or p.z < from.y or p.z > to.y or not _near(p):
			continue
		var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, TABLE_Y + 0.32, p.z), Vector3(p.x, TABLE_Y - 0.05, p.z), 1 | Item.LAYER, own)
		var on := space.intersect_ray(ray)
		if on.is_empty() or (on.collider is Item and not on.collider.card.has("tray")):
			continue
		var y: float = on.position.y
		p.y = y + 0.33
		var low := 1.0
		for s: Array in _foot.shapes:
			q.shape = s[0]
			q.transform = Transform3D(b, p) * (s[1] as Transform3D)
			low = minf(low, space.cast_motion(q)[0])
		var rest := p.y - 0.40 * low
		if low < 1.0 and rest + under < y + 0.012:
			_place = Transform3D(b, Vector3(p.x, rest + 0.002, p.z))
			_place_ok = true
			return


## how far it reaches from its zero point when turned like this
func _reaches(b: Basis, dir: Vector3) -> float:
	var y := -INF
	for s: Array in _foot.shapes:
		y = maxf(y, ShapeMath.reach(s[0], Transform3D(b, Vector3.ZERO) * (s[1] as Transform3D), dir))
	return y


# ---------------------------------------------------------------- pouring

## the lip of what you hold over the middle of the pot, however far it is tipped: it turns around its lip
func _over_lip(v: Item, tip: float) -> Transform3D:
	var it := hand().held
	var f := cook.facing()
	var two := it.card.has("two")
	var to := (-f.z if two else (-f.x * 0.9 - f.z * 0.45)).normalized()       # which way it runs out
	var level := _turned(v.global_position, true)
	var axis := Vector3.UP.cross(to).normalized()
	var b := Basis(axis, tip) * level
	var first: Dictionary = it.card.solid[0]
	var lip: float = first.wall[-1][0] if first.has("wall") else (it.card.tray as Vector3).x
	if it.card.has("tray"):
		lip = absf(to.dot(level.x)) * it.card.tray.x + absf(to.dot(level.z)) * it.card.tray.z
	var high: float = first.wall[-1][1] if first.has("wall") else it.card.tray.y
	var there := v.global_position - to * v.round_part() * 0.35
	there.y = cook.kitchen.rim_of(v) + 0.05
	return Transform3D(b, there - b * (level.inverse() * to * lip + Vector3.UP * high))


func _pour(dt: float) -> void:
	_tip = clampf(_tip + drag.y * 3.6, 0.0, 1.7)
	var show := maxf(_tip, 0.22 * smoothstep(0.05, 0.25, _t))        # it leans a little by itself: go on
	_shown_tip = lerpf(_shown_tip if _t > dt * 1.5 else 0.0, show, 1.0 - exp(-14.0 * dt))
	_carry(dt, _over_lip(_vessel, _shown_tip), 18.0)


# ---------------------------------------------------------------- stirring

func _in_pot(v: Item) -> Transform3D:
	var f := cook.facing()
	var it := hand().held
	var c := v.global_position
	var first: Dictionary = v.card.solid[0]
	var off := f * Vector3(_ring.x, 0, _ring.y)
	var low := c + off + Vector3.UP * (float(first.floor) + 0.030)
	# the handle leans to your side and the hand goes round with it, in smaller circles
	var arm := _arm(c, 1.0)
	arm.y = 0.0
	arm = arm.normalized()
	var top := Vector3(c.x, cook.kitchen.rim_of(v) + 0.13, c.z) + arm * minf(0.085, v.round_part() * 0.7) + off * 0.45
	var stick := (it.card.solid[1].to - it.card.solid[1].bar as Vector3).normalized()
	var level := Basis(Vector3.UP, atan2(arm.x, arm.z))
	return Transform3D(Basis(Quaternion(level * stick, (top - low).normalized())) * level, low)


func _do_stir(dt: float) -> void:
	_ring = (_ring + drag * 0.62).limit_length(maxf(0.02, _vessel.round_part() - 0.066))
	_carry(dt, _in_pot(_vessel), 20.0)


## it leans on the rim with its bowl on the bottom of the other side
func _leave_ladle() -> void:
	var it := hand().held
	var c := _vessel.global_position
	var arm := _arm(c, 1.0)
	arm.y = 0.0
	arm = arm.normalized()
	var wide := _vessel.round_part()
	var low := Vector3(c.x, c.y + float(_vessel.card.solid[0].floor) + 0.032, c.z) - arm * maxf(0.0, wide - 0.095)
	var rest := Vector3(c.x, cook.kitchen.rim_of(_vessel) + 0.014, c.z) + arm * (wide - 0.006)
	var bar: Vector3 = it.card.solid[1].bar
	var stick: Vector3 = (it.card.solid[1].to - bar).normalized()
	var level := Basis(Vector3.UP, atan2(arm.x, arm.z))
	var b := level
	for i in 3:                                                # the handle does not start in the middle of the bowl
		b = Basis(Quaternion(level * stick, (rest - (low + b * bar)).normalized())) * level
	_place = Transform3D(b, low)
	_go(PUTTING)


# ---------------------------------------------------------------- kneading

func _knead(dt: float) -> void:
	var h := hand()
	h.mood = "press"
	h.reach_to = null
	h.squeeze = 0.0
	var firm := smoothstep(0.14, 0.40, _t)
	h.push = firm
	_on = (_on + drag * 0.55).limit_length(_dough.radius * 0.85)
	var p := _dough.global_position + cook.facing() * Vector3(_on.x, 0, _on.y)
	p.y = _dough.top_at(p)
	var arm := _arm(p, 1.0)
	var z := Vector3(arm.x, 0, arm.z).normalized()
	var y := (Vector3.UP + z * 0.10).normalized()
	z = (z - y * z.dot(y)).normalized()
	var goal := Transform3D(Basis(y.cross(z), y, z), p + z * 0.030)
	goal.origin.y = maxf(p.y + lerpf(0.030, 0.0165 - 0.020, firm), _dough.floor_y() + 0.0185)      # weight goes into it; how far it gives is the dough's business
	h.aim = h.aim.interpolate_with(goal, 1.0 - exp(-22.0 * dt))


# ---------------------------------------------------------------- the left hand helps where it can

func _left_hand(dt: float) -> void:
	var o := other()
	var help: Item = null
	if state == STIR or state == POUR:
		help = _vessel
	elif state == WORK:
		help = _job.help()
	if o.held == null:
		var goal := cook.rest_place(1)
		if help and help.holders.is_empty():
			var inv := help.global_transform.affine_inverse()
			var p := help.global_position
			o.grip = help.grip_for(-1.0, inv * (p - cook.facing().x * help.wide()), inv.basis * _arm(p, -1.0))
			o.reach_to = help
			o.mood = "steady"
			goal = help.global_transform * o.grip
		else:
			o.reach_to = null
			o.mood = "rest"
		o.squeeze = 0.0
		_glide(o, goal, 14.0, dt)
	_was_frame = cook.global_frame().affine_inverse()
