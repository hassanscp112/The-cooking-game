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

const REACH := 1.62              # metres from your eyes: across the cart to where the travelers take their bowls
const SEE := 0b1011              # table, loose things, things in hands
const TOSS := 14.0               # so far you can aim a throw
const ARM := 1.75                # so near a friend can be shoved, or handed something
const CATCH := 0.62              # so near a thing has to fly past an empty hand

enum { FREE, TAKING, CARRY, OUT, PUTTING, POUR, STIR, KNEAD, WORK }
const WORDS := ["free", "taking", "carrying", "holding out", "putting", "pouring", "stirring", "kneading", "working"]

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
var sprint := false
var hop := false                 # jump: set once, it goes back by itself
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
var _r := Glide.new()            # what you hold, or else your empty right hand, seen from your body, so it never lags behind when you turn
var _l := Glide.new()            # the left hand, the same way
var _r_held: Item                # what `_r` stands for
var _l_does := ""                # what the left hand is on its way to
var _lure := Glide.new()         # how far the empty hand leans towards what you look at
var _on_top := true              # the hand has it from above, as when picking up
var _long := 0.3                 # seconds this reach or this putting down takes
var _arch := 0.0                 # and how high it goes over things
var _yaw_v := 0.0
var _pitch_v := 0.0
var _ending := false             # let go, but the job still finishes something by itself
var _off := false                # you walked away from a job: it ends as if you had let go
var _felt := 0.0                 # 0..1 how much the hands swing along with your steps: not while they work
var _mate: Cook                  # the friend you look at
var sure := false                # a throw from here goes right into a pot or to a friend
var _to := Vector3.ZERO          # where it goes
var _in := false                 # into something: from above
var _fling := 0.0                # seconds left of the arm's swing after a throw or a shove
var _again := 0.0                # until the next shove
var _threw: Item                 # and what you threw last
var _threw_t := 0.0
var _lift := Vector2.ZERO        # how high it is held over what stands below, and how fast that changes
var _over_table := Vector2.ZERO  # 1 above the table, 0 beside it, the same way
var _top := Vector2(Kitchen.TOP, 0.0)       # how high that table is
var _vessel: Item                # what you pour into or stir in
var _tip := 0.0                  # radians
var _shown_tip := 0.0
var _tip_v := 0.0
var _ring := Vector2.ZERO        # where the ladle is in the pot
var _on := Vector2.ZERO          # where the hand is on the dough
var _soft := Vector2.ZERO        # one of these two as it is shown: a mouse moves in little steps, a hand doesn't
var _soft_v := Vector2.ZERO
var _high := 0.0                 # how high the dough is under the hand
var _high_v := 0.0
var _dough: Dough
var _posing := false             # the job holds the thing ready, right where the work will be
var _after := Vector3.INF        # what you were working on a moment ago
var _after_near := 0.5
var _after_low := 0.0
var _place := Transform3D()
var _place_for := Vector3.INF
var _place_ok := false
var _foot := {}
var _ready := 0.0
var _left := 0.0                 # how much the left hand helps
var _bare := false               # this job is done with an empty hand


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
	var on := _posing and state in [CARRY, WORK] and to in [CARRY, WORK]
	state = to
	_t = 0.0
	_ending = false
	if not on:                                              # a job that already holds the thing ready goes straight on: no new way there
		_r.turn_to()


## first your head, then the picture, then the hands: in any other order the things in your hands shake whenever you turn
func look_round(dt: float) -> void:
	_turn(dt)


func frame(dt: float) -> void:
	var now := grip or _struck
	_struck = false
	var down := now and not _was
	var up := _was and not now or _off
	var walked := _off
	_off = false
	_was = now
	_again = maxf(0.0, _again - dt)
	_threw_t += dt
	_t += dt
	if not by_finger:
		at = view_size * 0.5
	var h := hand()
	if h.held == null and state not in [FREE, TAKING, KNEAD] and not (state == WORK and _bare):      # a friend took it out of your hand
		_let_go_left()
		_go(FREE)
	if h.held != _r_held:
		_r_held = h.held
		var v := _r.v
		_r.set_to(cook.global_frame().affine_inverse() * (h.held.global_transform if h.held else h.aim))
		_r.v = v
		_felt = 0.0
	_see()
	_flying()
	_felt = move_toward(_felt, 1.0 if state in [FREE, CARRY, OUT] and not _posing else 0.0, dt * 8.0)
	match state:
		FREE:
			_idle(dt)
			if down:
				_begin()
		TAKING:
			_take(dt)
		CARRY:
			var wait: Variant = _job.hover(dt) if _job else null
			_posing = wait != null
			_carry(dt, wait if wait != null else _in_hand(dt), 0.27 + 0.04 * h.held.mass)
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
			var pace := _job.pace()
			if h.held and pace <= 0.0:                         # exactly there
				if h.held != _r_held:                            # it has just been taken: from now on this stands for it
					_r_held = h.held
				_r.set_to(cook.global_frame().affine_inverse() * goal)
				_place_hands(goal)
			elif h.held:
				_carry(dt, goal, pace)
			else:                                            # an empty hand goes there itself
				_r.follow(cook.global_frame().affine_inverse() * goal, pace, dt)
				h.aim = cook.global_frame() * _r.x
			if up and not _ending:
				_ending = true
				var name := _job.title()
				_job.end(_moved, _t)
				if _moved > 0.1:
					done[name] = true
			if _ending and (walked or not _job.busy()):
				if not walked:
					_was = false                                 # pressed again in the meantime: that counts now
				var want := _job.grabs() if h.held == null and not walked else null
				_go(CARRY if h.held else FREE)
				if want:
					_start_take(want)
	_match_grip()
	_left_hand(dt)
	_light(over if hover and not working() and state != TAKING and over != h.held else null)
	drag = Vector2.ZERO
	look = Vector2.ZERO
	turn = 0.0


var _lit: Item


## what you aim at catches a little light
func _light(it: Item) -> void:
	if it and it == hand().held:
		it = null
	if it == _lit:
		return
	if is_instance_valid(_lit):
		_lit.skin.material_overlay = null
		if _lit is Food:
			_lit.light(false)
	_lit = it
	if it is Food:                                          # food lights up by itself: its chips are where only its own shader knows
		if it.ops.is_empty():
			it.light(true)
		return
	if it and not it.card.has("hangs"):                      # a big pot right before your eyes would only look green
		it.skin.material_overlay = Paint.aimed(it.skin)


# ---------------------------------------------------------------- looking and walking

func _turn(dt: float) -> void:
	var c := cook
	if working():
		var goal := _job.work_at() if state == WORK else _dough.global_position if state == KNEAD else _vessel.global_position + Vector3.UP * maxf(0.12, cook.kitchen.rim_of(_vessel) - _vessel.global_position.y - 0.08)
		c.lean_to = goal
		_after_near = _job.near() if state == WORK else 0.5
		c.lean_near = _after_near
		_after_low = _job.low() if state == WORK else 0.0
		c.lean_low = _after_low
		var d := goal - c.head
		var to_yaw := c.yaw + wrapf(atan2(-d.x, -d.z) - c.yaw, -PI, PI)
		var y := Glide.ease_to(c.yaw, _yaw_v, to_yaw, 0.65, dt)
		var p := Glide.ease_to(c.pitch, _pitch_v, atan2(d.y, Vector2(d.x, d.z).length()), 0.65, dt)
		c.yaw = y.x
		_yaw_v = y.y
		c.pitch = p.x
		_pitch_v = p.y
		_moved += drag.length()
		_after = goal
		_bend_was = c._bend
	else:
		_yaw_v = 0.0
		_pitch_v = 0.0
		_keep_looking()
		c.yaw -= look.x
		c.pitch = clampf(c.pitch - look.y, -1.35, 1.2)
		var far := state in [TAKING, OUT, PUTTING] and not by_finger and walk == Vector2.ZERO and job != "throw"      # under a finger the picture must not slide away
		c.lean_near = 0.95
		c.lean_low = 0.0
		var away := Vector2(_after.x - c.place.x, _after.z - c.place.y).length() > 1.5
		if look.length() > 0.004 or walk != Vector2.ZERO or away:       # you stay bent over the pot until you look away
			_after = Vector3.INF
		c.lean_to = (_place.origin if state == PUTTING else over.global_position if state == TAKING and over else _spot) if far and _spot != Vector3.INF else Vector3.INF
		if _after != Vector3.INF:
			c.lean_near = _after_near
			c.lean_low = _after_low
			c.lean_to = _after
		else:
			c.lean_low = 0.0
	if hop and not working():
		c.stride.jump()
	hop = false
	if working() and walk.length() > 0.5 and _t > 0.15:        # you walk away: nothing holds you
		_off = true
	c.stride.frame(c, walk if not working() else Vector2.ZERO, sprint, dt)


## The head is still bending down or straightening up while you only aim: what you look at stays in the middle.
## Without this the point runs away over the table after every short click, and the next click hits something else
func _keep_looking() -> void:
	var c := cook
	var by: Vector3 = c._bend - _bend_was
	_bend_was = c._bend
	var g := -c.gaze().z
	if by.length() < 0.00001 or g.y > -0.15:
		return
	var low: bool = not _hit.is_empty() and _hit.position.y < 0.5         # on your way down to the ground
	var far: float = ((_hit.position.y if low else c.kitchen.top_at(c.place)) - (c.head.y - by.y)) / g.y
	if far > 0.0 and far < 2.5:
		var d := g * far - by
		c.yaw = atan2(-d.x, -d.z)
		c.pitch = atan2(d.y, Vector2(d.x, d.z).length())


var _bend_was := Vector3.ZERO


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
	var big: Item = hit.collider if hit and hit.collider is Item else null
	if hand().held or big and not big.card.has("tray") and not big.is_vessel():
		return hit
	var soup := cook.kitchen.get_node_or_null("Liquids") as Liquids
	if soup and big and big.is_vessel():                   # what swims in there drifts: beside it is near enough
		var o := soup.bits.at_hand(big, a, n, a.distance_to(hit.position), fat)
		if o:
			return {collider = o, position = o.global_position, normal = Vector3.UP}
	# a small thing right beside the point counts too: a handle that leans over the rim is easier to mean than to hit
	var s := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = fat
	s.shape = ball
	s.collision_mask = Item.LAYER | Item.CARRIED
	if big:                                                # on a board or in a pot: first whatever lies there
		own.append(big.get_rid())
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
			if o is Item and not (big and big.is_vessel() and i.point.y < cook.kitchen.rim_of(big)):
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
	if it == null and held == null and _hit and _hit.collider is Pantry.Crate:       # any part of a crate means what lies in it
		it = _hit.collider.gives(_hit.position)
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
		elif _friend(ARM):
			job = "shove"
		return
	if _hit.is_empty() or not _near(_hit.position):
		_see_far(held)
		return
	var p: Vector3 = _hit.position
	_spot = p
	var v: Item = null
	if it:
		v = it if it.is_vessel() else cook.kitchen.vessel_at(p, held)
	if v and v != held:
		var wide := v.round_part()
		if held.card.get("covers", "") == v.kind:             # a teapot goes onto its kettle, even full
			job = "cover"
		elif cook.kitchen.ask("pours", held) and not (held.kind == "ladle" and wide > 0.1) or held.cargo.any(func(o: Item) -> bool: return minf(o.wide(), o.round_part()) < wide * 0.9) and not held.card.has("covers"):
			job = "pour"
		elif held.kind == "ladle" and wide > 0.1:
			job = "stir"
		elif held.card.has("goes_in") and minf(held.wide(), held.round_part()) < wide * 0.85:
			job = "drop"
		if job != "":
			over = v
			_spot = v.global_position
			return
	job = "put"
	var t := cook.kitchen.table_at(Vector2(p.x, p.z))
	if it == null and p.y < t.top - 0.1:                     # the side of the cart or the ground: the nearest edge of the table
		var q := t.nearest(Vector2(p.x, p.z))
		if q.distance_to(Vector2(p.x, p.z)) > 0.35:
			_spot = Vector3.INF
			_see_far(held)
			return
		_spot = Vector3(q.x, t.top, q.y)


## out of reach: it flies there, if it is something one throws. What is full or runs out stays in the hand
func _see_far(held: Item) -> void:
	job = "offer"
	sure = false
	var friend := _friend(TOSS)
	if friend and friend.head.distance_to(cook.head) < ARM or not held.cargo.is_empty() or held.card.has("two") or cook.kitchen.ask("pours", held):
		return
	job = "throw"
	_in = false
	if friend:
		sure = true
		_to = friend.head + Vector3.DOWN * 0.30
		return
	var a := cook.camera.project_ray_origin(at)
	var n := cook.camera.project_ray_normal(at)
	var hit := _space().intersect_ray(PhysicsRayQueryParameters3D.create(a, a + n * TOSS, SEE, _own()))
	_to = hit.position if hit else a + n * TOSS * 0.7
	if held.is_vessel() and Clearing.water_at(Vector2(_to.x, _to.z)) > _to.y - 0.05:      # you want water in it, not it in the water: go closer
		job = "offer"
		return
	var far := a.distance_to(_to)
	var near := 0.30
	for v in cook.kitchen.items:                              # a cook's aim: near enough at a pot is into the pot
		if v != held and v.is_vessel() and v.round_part() > held.round_part() * 1.1 and v.holders.is_empty() and v.inside == null:
			var rim := Vector3(v.global_position.x, cook.kitchen.rim_of(v), v.global_position.z)
			var along := (rim - a).dot(n)
			var by := rim.distance_to(a + n * along) - v.round_part()
			if along > 0.5 and along < far + 0.6 and by < near:
				near = by
				_to = rim + Vector3.UP * 0.02
				_in = true
				sure = true


## the friend you point at, no further than this
func _friend(reach: float) -> Cook:
	var a := cook.camera.project_ray_origin(at)
	var n := cook.camera.project_ray_normal(at)
	var near := reach if _hit.is_empty() else minf(reach, a.distance_to(_hit.position) + 0.2)
	_mate = null
	for o: Cook in cook.kitchen.cooks.values():
		if o == cook:
			continue
		var p := Geometry3D.get_closest_points_between_segments(a, a + n * near, o.head + Vector3.DOWN * 1.35, o.head + Vector3.UP * 0.10)
		var d := p[0].distance_to(a)
		if d < near and p[0].distance_to(p[1]) < 0.27 + d * 0.015:
			near = d
			_mate = o
	return _mate


# ---------------------------------------------------------------- throwing, catching, shoving

func _throw() -> void:
	var h := hand()
	var it := h.held
	var from := it.global_position
	var d := _to - from
	var flat := Vector2(d.x, d.z).length()
	var t := clampf(flat / 8.5, 0.24, 1.1) + maxf(0.0, d.y) * 0.15
	if _in:
		t = maxf(t * 1.3, 0.60)
	var v := (d / t + Vector3.UP * 4.9 * t) * (1.0 + it.linear_damp * t * 0.5)
	var side := cook.facing().x
	_let_go_left()
	cook.kitchen.toss(h, v, (-side * 7.0 + cook.facing().z * 2.0) * (0.3 if _in else 1.0))
	h.squeeze = 0.0
	_threw = it
	_threw_t = 0.0
	_fling = 0.24
	done["throw"] = true
	_go(FREE)


func _shove() -> void:
	if _again > 0.0 or _mate == null:
		return
	_again = 0.45
	_fling = 0.24
	var d := Vector2(_mate.head.x - cook.head.x, _mate.head.z - cook.head.z)
	cook.kitchen.shove(_mate, d.normalized() * Stride.SHOVE)
	_r.turn_to()


## something flies by: an empty hand catches it, a full one lets it hit you
func _flying() -> void:
	if state != FREE and state != CARRY:
		return
	for it in cook.kitchen.items:
		if not it.holders.is_empty() or it.inside or it.carrier or it == _threw and _threw_t < 0.45:
			continue
		var v := it.pace()
		if Vector2(v.x, v.z).length() < 1.8:
			continue
		var d := it.global_position - cook.head
		if state == FREE:
			d += Vector3.UP * 0.30 + cook.facing().z * 0.30
			if d.length() < CATCH and v.x * d.x + v.z * d.z < 0.0:
				over = it
				job = "take"
				_spot = it.global_position
				_start_take(it)
				_long = 0.10
				return
		elif Vector2(d.x, d.z).length() < 0.25 and d.y < 0.15 and d.y > -1.3 and v.x * d.x + v.z * d.z < 0.0:
			cook.kitchen.claim(it)
			if it.mine():
				it.fly(Vector3(-v.x * 0.25, 1.4, -v.z * 0.25), Vector3(5, 0, 3))
				_threw = it
				_threw_t = 0.0
				cook.kitchen.shove(cook, Vector2(v.x, v.z).limit_length(6.0) * clampf(it.mass, 0.15, 0.6))
			return


# ---------------------------------------------------------------- taking

func _idle(dt: float) -> void:
	var h := hand()
	h.squeeze = 0.0
	h.push = 0.0
	var near := cook.kitchen.by_work(cook.place, 0.8) and cook.pitch < 0.1
	_ready = move_toward(_ready, 1.0 if near else 0.0, dt * 4.0)
	var rest := cook.rest_place(0, smoothstep(0.0, 1.0, _ready))
	var f := cook.global_frame().affine_inverse()
	var lure := Transform3D()
	if over and job == "take" and hover:
		_choose_grip(h, over)
		h.reach_to = over
		h.mood = "reach"
		h.near = 0.0
		var there := over.global_transform * h.grip
		var half := rest.basis.get_rotation_quaternion().slerp(there.basis.get_rotation_quaternion(), 0.45)
		lure = Transform3D(Basis(half) * rest.basis.inverse(), (there.origin - rest.origin) * 0.22)
		lure = Transform3D(f.basis * lure.basis * f.basis.inverse(), f.basis * lure.origin)
	else:
		h.reach_to = null
		h.mood = "rest"
	_lure.follow(lure, 0.45, dt, true)
	var goal := f * rest
	var time := 0.40
	if _fling > 0.0:                                          # the arm swings through
		_fling -= dt
		if _fling > 0.10:
			var out := cook.facing() * Basis(Vector3.RIGHT, cook.pitch * 0.6)
			goal = f * Transform3D(out * Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.BACK, -0.3), cook.head + out * Vector3(0.10, -0.16, -0.62))
			time = 0.13
	_r.follow(Transform3D(_lure.x.basis * goal.basis, goal.origin + _lure.x.origin), time, dt)
	h.aim = _swing(cook.global_frame() * _r.x, 1.0)


func _choose_grip(h: Hand, it: Item) -> void:
	var inv := it.global_transform.affine_inverse()
	var p := it.global_position
	if it.card.has("two"):
		h.grip = it.easy_grip(h.side, inv * (p + cook.facing().x * h.side * it.wide()), inv.basis * _arm(p, h.side))
	else:
		h.grip = it.easy_grip(h.side, inv * _spot if _spot != Vector3.INF else Vector3.ZERO, inv.basis * _arm(p, h.side))


## from a place back to the shoulder
func _arm(p: Vector3, side: float) -> Vector3:
	var a := cook.shoulder(side) - p
	var close := 1.0 - smoothstep(0.22, 0.60, Vector2(cook.head.x - p.x, cook.head.z - p.z).length())
	return a + cook.facing() * Vector3(side * lerpf(0.08, 0.35, close), 0, 0.12)


func _begin() -> void:
	_moved = 0.0
	if _job:
		_start_job()
	elif job == "shove":
		_shove()
	elif job == "take":
		_start_take(over)
	elif job == "knead":
		_dough = over as Dough
		var q := _spot - _dough.global_position
		var f := cook.facing().inverse()
		var r := f * Vector3(q.x, 0, q.z)
		_on = Vector2(r.x, r.z).limit_length(_dough.radius * 0.55)
		_soft = _on
		_soft_v = Vector2.ZERO
		_high = _dough.top_at(_spot)
		_high_v = 0.0
		_go(KNEAD)


func _start_take(it: Item) -> void:
	over = it
	_spot = it.global_position if _spot == Vector3.INF else _spot
	_pick_spot = _spot
	_choose_grip(hand(), it)
	_fresh = true
	_go(TAKING)
	_long = clampf(0.11 + hand().aim.origin.distance_to(it.global_transform * hand().grip.origin) * 0.34, 0.15, 0.30)
	if it.card.has("two"):
		var o := other()
		var inv := it.global_transform.affine_inverse()
		var p := it.global_position
		o.grip = it.easy_grip(o.side, inv * (p - cook.facing().x * it.wide()), inv.basis * _arm(p, o.side))
		o.reach_to = it
		_long = maxf(_long, 0.26)


func _take(dt: float) -> void:
	var h := hand()
	if over == null or not is_instance_valid(over):
		_go(FREE)
		return
	var it := over
	h.mood = "reach"
	h.reach_to = it
	h.near = smoothstep(0.35, 1.0, _t / _long)                 # the fingers close while the hand arrives
	h.squeeze = h.near
	var f := cook.global_frame()
	_r.reach(f.affine_inverse() * it.global_transform * h.grip, _long - _t + dt, dt)
	h.aim = _swing(f * _r.x, 1.0)
	if _t < _long:
		return
	h.aim = it.global_transform * h.grip
	cook.kitchen.grab(h, it, h.grip)
	if h.held != it:
		_go(FREE)
		return
	if it.card.has("two"):
		var o := other()
		o.aim = it.global_transform * o.grip
		cook.kitchen.grab(o, it, o.grip)
	_on_top = true
	_place_for = Vector3.INF
	_foot = {}
	_dwell = 0.0
	done.take = true
	_go(OUT if grip else CARRY)


## Things are picked up and put down with the hand on top and a straight arm. In between they are held the way they are used
func _match_grip() -> void:
	var it := hand().held
	var top := it == null or state == PUTTING or state == OUT and job in ["put", "drop", "cover"]
	if top == _on_top:
		return
	_on_top = top
	if it and not top:
		var b := _turned(it.global_position, false)
		for h in cook.hands:
			if h.held == it:
				cook.kitchen.shift(h, it.use_grip(h.side, h.use, b.inverse() * _arm(it.global_position, h.side)), 0.36)
	elif it:
		_grip_from_top(_place if state == PUTTING else it.global_transform, 0.30)


func _grip_from_top(at: Transform3D, secs: float) -> void:
	var it := hand().held
	for h in cook.hands:
		if h.held == it:
			var near := h.use.origin
			if it.card.has("palm"):
				near = it.shapes_middle()
			cook.kitchen.shift(h, it.easy_grip(h.side, near, at.basis.inverse() * _arm(at.origin, h.side), at), secs)


# ---------------------------------------------------------------- in the hand

## how it lies in the hand here: turned so that the wrist points along your arm
func _turned(p: Vector3, flat: bool) -> Basis:
	var it := hand().held
	var g := hand().use
	var deg: Vector3 = it.card.get("lay" if flat else "carry", Vector3.ZERO)
	if cook.kitchen.ask("pours", it):                        # with something liquid in it, it stays level
		deg = Vector3.ZERO
	var own := Basis.from_euler(deg * PI / 180.0)
	if it.card.has("two"):                                   # held with both hands it stays square to you
		var line := own * (g.origin - other().use.origin)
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
func _in_hand(dt: float) -> Transform3D:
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
	var above := 1.0 - smoothstep(it.wide(), it.wide() + 0.22 + cook.stride.v.length() * 0.12, cook.kitchen.table_gap(Vector2(p.x, p.z)))
	var top := cook.kitchen.top_at(Vector2(p.x, p.z))
	var under := _under(p, it, top)
	if _t <= dt:                                             # just taken: no waiting for these
		_over_table = Vector2(above, 0.0)
		_lift = Vector2(under, 0.0)
		_top = Vector2(top, 0.0)
	_top = Glide.ease_to(_top.x, _top.y, top, 0.25, dt)
	_over_table = Glide.ease_to(_over_table.x, _over_table.y, above, 0.25, dt)
	_lift = Glide.ease_to(_lift.x, _lift.y, under, 0.30, dt)
	for o in cook.kitchen.items:                              # nor in the side of the big pot
		if o.card.has("hangs"):
			var q := p - b * _middle(it) - o.global_position
			var by := 1.0 - smoothstep(0.02, 0.24, Vector2(q.x, q.z).length() - o.round_part() - it.round_part())
			p.y = lerpf(p.y, maxf(p.y, cook.kitchen.rim_of(o) + 0.065 + (b * _middle(it)).y), by)
	# above the table, not in it
	p.y = lerpf(p.y, maxf(p.y, _top.x + 0.03 + _lift.x + (_middle(it).y if it.card.has("two") else 0.06)), clampf(_over_table.x, 0.0, 1.0))
	if it.kind == "ladle":                                    # its bowl is a long way from the hand, and lower
		var bowl := p - b * _middle(it)
		var over_it := 1.0 - smoothstep(0.06, 0.26, cook.kitchen.table_gap(Vector2(bowl.x, bowl.z)))
		p.y += maxf(0.0, _top.x + 0.03 + it.deep() + _under(bowl, it, top) - bowl.y) * over_it
	if it.kind == "knife":                                    # nor its point in the rim of a pot, or the hand in its handle
		var ends := it.skin.mesh.get_aabb()
		var tip := p + b * (Vector3(0, ends.position.y, ends.position.z) - _middle(it))
		var butt := p + b * (Vector3(0, ends.position.y, ends.end.z) - _middle(it))
		for o in cook.kitchen.items:
			if o != it and o.is_vessel() and o.holders.is_empty() and o.inside == null and not o.card.has("hangs"):
				var c := Vector2(o.global_position.x, o.global_position.z)
				var near := Geometry2D.get_closest_point_to_segment(c, Vector2(tip.x, tip.z), Vector2(butt.x, butt.z))
				var by := 1.0 - smoothstep(0.03, 0.16, near.distance_to(c) - o.wide())
				p.y += maxf(0.0, cook.kitchen.rim_of(o) + 0.03 - minf(tip.y, butt.y - 0.02)) * by
	# the middle of what you see goes there, not the thing's own zero point
	return Transform3D(b, p - b * _middle(it))


## how high the things stand that it is held over
func _under(p: Vector3, it: Item, top: float) -> float:
	var high := 0.0
	for o in cook.kitchen.items:
		if o != it and o.holders.is_empty() and o.inside == null and o.skin.mesh:
			var d := Vector2(o.global_position.x - p.x, o.global_position.z - p.z).length()
			var r := minf(it.wide(), 0.2) + minf(o.wide(), 0.2)
			if d < r + 0.12:
				high = maxf(high, (o.global_position.y - top + minf(0.12, o.skin.mesh.get_aabb().end.y)) * (1.0 - smoothstep(r, r + 0.12, d)))
	return clampf(high, 0.0, 0.17)


func _middle(it: Item) -> Vector3:
	if it.kind == "ladle":
		return hand().use.origin * 0.72
	if it is Dough or it.skin.mesh == null:
		return Vector3.ZERO
	return Vector3(0, it.skin.mesh.get_aabb().size.y * 0.5, 0)


## eases the held thing to `goal` (in the world); `time`: seconds until it is as good as there
func _carry(dt: float, goal: Transform3D, time: float, loose := false) -> void:
	var f := cook.global_frame()
	var h := hand()
	h.squeeze = 1.0
	h.reach_to = null
	_r.follow(f.affine_inverse() * goal, time, dt, loose)
	_place_hands(_swing(f * _r.x, 1.0))


## Your body's weight in the hands: they lag when you start, swing when you stop and bob with your steps. A full bowl leans, and slops
func _swing(t: Transform3D, side: float) -> Transform3D:
	if _felt <= 0.0:
		return t
	var f := cook.facing()
	var lean := Basis().slerp(cook.stride.tilt(), _felt)
	return Transform3D(f * lean * f.inverse() * t.basis, t.origin + f * cook.stride.off(side) * _felt)


func _place_hands(t: Transform3D) -> void:
	var h := hand()
	t = t.orthonormalized()
	h.aim = t * h.grip
	if other().held == h.held:
		other().aim = t * other().grip


func _start_job() -> void:
	_bare = hand().held == null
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
			_shown_tip = 0.0
			_tip_v = 0.0
			_go(POUR)
		"stir":
			_vessel = over
			_ring = Vector2(0.03, 0.03)
			_soft = _ring
			_soft_v = Vector2.ZERO
			_go(STIR)
		_:
			_go(OUT)


## the thing is out where you point, and goes down there when you let go
func _hold_out(dt: float) -> void:
	var it := hand().held
	var far := _spot.distance_to(_pick_spot) if _spot != Vector3.INF else 1.0
	if far > 0.07:
		_moved = maxf(_moved, far)
	var goal := cook.global_frame() * _r.x
	match job:
		"put":
			_find_place()
			goal = _place if _place_ok else Transform3D(_turned(_spot, true), _spot)
			goal.origin.y += 0.075
		"drop", "cover", "pour", "stir":
			var v := over
			var p := Vector3(v.global_position.x, cook.kitchen.rim_of(v) + 0.03, v.global_position.z)
			if job == "drop":
				var q := _into(v)
				p += Vector3(q.x, 0, q.z).limit_length(maxf(0.0, v.round_part() - minf(it.wide(), 0.12) - 0.03))
			goal = Transform3D(_turned(p, true), p)
			if job == "pour" or job == "stir":                 # dragged over the pot and still holding: the job begins by itself
				goal = _over_lip(v, 0.0) if job == "pour" else _in_pot(v)
				_dwell += dt
				if _dwell > 0.30:
					_use()
					return
		"throw":                                               # the arm goes back
			var p := cook.head + v_out(Vector3(0.30, -0.10, -0.30))
			goal = Transform3D(_turned(p, true), p)
		_:
			var n := cook.camera.project_ray_normal(at)
			var p := cook.head + n * 0.62 + Vector3.DOWN * 0.08
			goal = Transform3D(_turned(p, true), p)
	if job != "pour" and job != "stir":
		_dwell = 0.0
	if _fresh and _moved < 0.07:                               # only just taken: it comes up a little, so you feel that you have it
		goal = Transform3D(goal.basis, goal.origin.lerp(_in_hand(dt).origin, 0.25))
	if it is Dough and job == "put":
		goal.origin.y += it.hangs() * 0.6
	goal.origin.y += minf(0.10, (cook.global_frame() * _r.x).origin.distance_to(goal.origin) * 0.30)       # over things, not through them
	_carry(dt, goal, 0.42, true)


## a place seen from your eyes, half following their tilt
func v_out(p: Vector3) -> Vector3:
	return cook.facing() * Basis(Vector3.RIGHT, cook.pitch * 0.72) * p


func _let_down() -> void:
	if _fresh and _moved < 0.07:                               # a click: it stays in your hand
		_go(CARRY)
		return
	match job:
		"throw":
			_throw()
		"put":
			_find_place()
			if _place_ok:
				_start_put()
			else:
				_go(CARRY)
		"drop":
			_place = Transform3D(_turned(_spot, true), Vector3.ZERO)
			var v := over
			var q := _into(v)
			_place.origin = v.global_position + Vector3(q.x, 0, q.z).limit_length(maxf(0.0, v.round_part() - minf(hand().held.wide(), 0.12) - 0.03))
			_place.origin.y = cook.kitchen.rim_of(v) + 0.015
			_start_put()
		"cover":
			_place = Transform3D(_turned(_spot, true), Vector3(over.global_position.x, cook.kitchen.rim_of(over) + 0.003, over.global_position.z))
			_start_put()
		_:
			_go(CARRY)


func _start_put() -> void:
	var now := cook.global_frame() * _r.x
	var far := Vector2(now.origin.x - _place.origin.x, now.origin.z - _place.origin.z).length()
	_long = clampf(0.15 + now.origin.distance_to(_place.origin) * 0.34 + hand().held.mass * 0.02, 0.19, 0.40)
	_arch = minf(0.11, far * 0.30)
	_go(PUTTING)
	_on_top = true
	_grip_from_top(_place, _long * 0.85)


func _put(dt: float) -> void:
	var s := clampf(_t / _long, 0.0, 1.0)
	var goal := _place
	goal.origin.y += _arch * 16.0 * s * s * (1.0 - s) * (1.0 - s)      # over things, and then straight down
	var f := cook.global_frame()
	hand().squeeze = 1.0
	_r.reach(f.affine_inverse() * goal, _long - _t + dt, dt)
	_place_hands(_swing(f * _r.x, 1.0))
	if _t >= _long:
		_place_hands(_place)
		var it := hand().held
		it.follow(0.0)
		_let_go_left()
		cook.kitchen.release(hand())
		var into := cook.kitchen.vessel_at(it.global_position, it)
		cook.kitchen.knock(it, into.card.sound if into else "wood", clampf(0.22 + it.mass * 0.16, 0.2, 0.6))
		hand().squeeze = 0.0
		done.put = true
		_go(FREE)


func _let_go_left() -> void:
	if other().held:
		cook.kitchen.release(other())


## where you point in a vessel, from its middle. In a deep pot the pointer meets the far wall: what you mean is where it goes through the opening
func _into(v: Item) -> Vector3:
	var p: Vector3 = _hit.position
	var n := cook.camera.project_ray_normal(at)
	var under := cook.kitchen.rim_of(v) - 0.08 - p.y
	if under > 0.0 and n.y < -0.15:
		p += n * (under / n.y)
	return p - v.global_position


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
	if _foot.get("of") != it:
		_foot = {of = it, shapes = _outline(it)}
	var own := _own()
	var want := cook.kitchen.seat_for(it, _spot)
	var on := cook.kitchen.table_at(Vector2(want.x, want.z))
	var t := on.half - Vector2(0.01, 0.01)
	var way := Basis(Vector3.UP, on.turn)                     # its sides
	var space := _space()
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1 | Item.LAYER
	q.exclude = own
	q.motion = Vector3.DOWN * 0.40
	_place_ok = false
	var ways := []                                            # how it may lie: a long ladle finds room sooner if it may turn
	for turn: float in ([0.0, 0.45, -0.45, 0.9, -0.9, 1.4] if it.kind == "ladle" or it.card.has("spout") else [0.0]):
		var b := Basis(Vector3.UP, turn) * _turned(_spot, true)
		ways.append([b, -_reaches(b, Vector3.DOWN), Vector2(-t.x + _reaches(b, -way.x), -t.y + _reaches(b, -way.z)),      # all of it on the table
			Vector2(t.x - _reaches(b, way.x), t.y - _reaches(b, way.z))])
	for k in 150:
		var a := k * 2.39996
		var r := 0.042 * sqrt(k)
		for w: Array in ways:
			var b: Basis = w[0]
			var from: Vector2 = w[2]
			var to: Vector2 = w[3]
			var s := on.mine(Vector2(want.x, want.z)).clamp(from, to) + Vector2(cos(a), sin(a)) * r
			if s.x < from.x or s.x > to.x or s.y < from.y or s.y > to.y:
				continue
			var place := on.out(s)
			var p := Vector3(place.x, 0, place.y)
			if not _near(p):
				continue
			var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, on.top + 0.32, p.z), Vector3(p.x, on.top - 0.05, p.z), 1 | Item.LAYER, own)
			var there := space.intersect_ray(ray)
			if there.is_empty() or (there.collider is Item and not there.collider.card.has("tray")):
				continue
			var y: float = there.position.y
			p.y = y + 0.33
			var low := 1.0
			for f: Array in _foot.shapes:
				q.shape = f[0]
				q.transform = Transform3D(b, p) * (f[1] as Transform3D)
				low = minf(low, space.cast_motion(q)[0])
			var rest := p.y - 0.40 * low
			if low < 1.0 and rest + float(w[1]) < y + 0.012:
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
	var e := Glide.ease_to(_shown_tip, _tip_v, show, 0.13, dt)
	_shown_tip = e.x
	_tip_v = e.y
	_carry(dt, _over_lip(_vessel, _shown_tip), 0.42)


## the mouse's little steps, rounded off
func _round_off(goal: Vector2, dt: float) -> void:
	var a := Glide.ease_to(_soft.x, _soft_v.x, goal.x, 0.10, dt)
	var b := Glide.ease_to(_soft.y, _soft_v.y, goal.y, 0.10, dt)
	_soft = Vector2(a.x, b.x)
	_soft_v = Vector2(a.y, b.y)


# ---------------------------------------------------------------- stirring

func _in_pot(v: Item) -> Transform3D:
	var f := cook.facing()
	var it := hand().held
	var c := v.global_position
	var first: Dictionary = v.card.solid[0]
	var off := f * Vector3(_soft.x, 0, _soft.y)
	var wide := v.round_part()
	var rim := cook.kitchen.rim_of(v) - c.y
	var low := c + off + Vector3.UP * (maxf(float(first.floor), rim - 0.24) + it.deep() + 0.006)      # in a deep pot not all the way down
	# the handle leans to your side and the hand goes round with it, in smaller circles
	var arm := _arm(c, 1.0)
	arm.y = 0.0
	arm = arm.normalized()
	var top := Vector3(c.x, c.y + rim + 0.13, c.z) + arm * (minf(0.085, wide * 0.7) + maxf(0.0, wide - 0.17)) + off * 0.45
	var stick := (it.card.solid[1].to - it.card.solid[1].bar as Vector3).normalized()
	var level := Basis(Vector3.UP, atan2(arm.x, arm.z))
	return Transform3D(Basis(Quaternion(level * stick, (top - low).normalized())) * level, low)


func _do_stir(dt: float) -> void:
	_ring = (_ring + drag * 0.62).limit_length(maxf(0.02, _vessel.round_part() - hand().held.round_part() - 0.024))
	_round_off(_ring, dt)
	_carry(dt, _in_pot(_vessel), 0.40)


## it leans on the rim with its bowl on the bottom of the other side
func _leave_ladle() -> void:
	var it := hand().held
	var c := _vessel.global_position
	var arm := _arm(c, 1.0)
	arm.y = 0.0
	arm = arm.normalized()
	if _vessel is Hung:
		_place = _vessel.global_transform * _vessel.leaning(it, arm)
		_start_put()
		return
	var wide := _vessel.round_part()
	var low := Vector3(c.x, c.y + float(_vessel.card.solid[0].floor) + it.deep() + 0.005, c.z) - arm * maxf(0.0, wide - it.round_part() - 0.052)
	var rest := Vector3(c.x, cook.kitchen.rim_of(_vessel) + 0.014, c.z) + arm * (wide - 0.006)
	var bar: Vector3 = it.card.solid[1].bar
	var stick: Vector3 = (it.card.solid[1].to - bar).normalized()
	var level := Basis(Vector3.UP, atan2(arm.x, arm.z))
	var b := level
	for i in 3:                                                # the handle does not start in the middle of the bowl
		b = Basis(Quaternion(level * stick, (rest - (low + b * bar)).normalized())) * level
	_place = Transform3D(b, low)
	_start_put()


# ---------------------------------------------------------------- kneading

func _knead(dt: float) -> void:
	var h := hand()
	h.mood = "press"
	h.reach_to = null
	h.squeeze = 0.0
	var firm := smoothstep(0.14, 0.40, _t)
	h.push = firm
	_on = (_on + drag * 0.55).limit_length(_dough.radius * 0.85)
	_round_off(_on, dt)
	var p := _dough.global_position + cook.facing() * Vector3(_soft.x, 0, _soft.y)
	var e := Glide.ease_to(_high, _high_v, _dough.top_at(p), 0.12, dt)
	_high = e.x
	_high_v = e.y
	p.y = _high
	var arm := _arm(p, 1.0)
	var z := Vector3(arm.x, 0, arm.z).normalized()
	var y := (Vector3.UP + z * 0.10).normalized()
	z = (z - y * z.dot(y)).normalized()
	var goal := Transform3D(Basis(y.cross(z), y, z), p + z * 0.030)
	goal.origin.y = maxf(p.y + lerpf(0.030, 0.0165 - 0.020, firm), _dough.floor_y() + 0.0185)      # weight goes into it; how far it gives is the dough's business
	_r.follow(cook.global_frame().affine_inverse() * goal, 0.32, dt)
	h.aim = cook.global_frame() * _r.x


# ---------------------------------------------------------------- the left hand helps where it can

func _left_hand(dt: float) -> void:
	var o := other()
	var help: Item = null
	if state == STIR or state == POUR:
		help = _vessel
	elif state == WORK:
		help = _job.help()
	var f := cook.global_frame()
	if o.held:
		_l.set_to(f.affine_inverse() * o.aim)
		_l_does = "hold"
		return
	var goal := cook.rest_place(1)
	var does := "rest"
	var led: Variant = _job.left(dt) if state == WORK else null
	var within := -1.0
	if led is Array:
		within = maxf(float(led[1]), dt)
		led = led[0]
	if led != null:
		does = "work"
		goal = led
	elif state == TAKING and over and over.card.has("two"):        # both hands go for it together
		does = "take"
		goal = over.global_transform * o.grip
		o.mood = "reach"
		o.near = hand().near
	elif help and help.holders.is_empty():
		does = "help %d" % help.id
		var inv := help.global_transform.affine_inverse()
		var p := help.global_position
		var side := cook.facing() * Vector3(-1, 0, 1.0 if help is Hung else 0.0).normalized()      # a hanging pot's handle stands at its sides: hold it in front of that
		o.grip = help.easy_grip(-1.0, inv * (p + side * help.wide()), inv.basis * _arm(p, -1.0))
		o.reach_to = help
		o.mood = "steady"
		goal = help.global_transform * o.grip
	else:
		o.reach_to = null
		o.mood = "rest"
	if led == null:
		o.push = 0.0
	o.squeeze = 0.0
	if does != _l_does:
		_l_does = does
		_l.turn_to()
	if within > 0.0:
		_l.reach(f.affine_inverse() * goal, within, dt)
	elif does == "take":
		_l.reach(f.affine_inverse() * goal, _long - _t + dt, dt)
	else:
		_l.follow(f.affine_inverse() * goal, 0.28 if does == "work" else 0.60, dt)
	o.aim = _swing(f * _l.x, -1.0) if does == "rest" else f * _l.x
