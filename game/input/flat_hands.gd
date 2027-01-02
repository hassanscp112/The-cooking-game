class_name FlatHands
extends RefCounted
## A flat screen has no hands of its own, so this lends you a pair. You look around as in any game, aim at a thing and press:
## the hand does the reaching. There is one button, and a second one that throws.
##
## - Press on a thing: it is in your hand. Press again somewhere: it stands there, on a table or on the ground. Or press, move, let go: put down
##   where you let go. A click always gets rid of it: a full table takes the next free place, then the next table, then the ground beside you.
## - `hurl`: it is thrown to where you look, whatever it is. Held, the arm waits drawn back.
## - Keep pressing on what fits the thing you hold, and your movement is the movement:
##   a bowl over a pot, pull down to pour. A ladle in a pot, circle to stir. An empty hand on dough, push to knead.
## - One thing in a hand, press on another: the free hand takes it. The one you used last leads: it is put down, given away or thrown next.
##   The other one keeps its thing. `swap` changes them. If one can be poured into the other, keep pressing anywhere and it is.
##
## Work is always done by the right hand. A thing that is in the left one is passed over first, by itself.
##
## Mouse and touch both come through here. It only ever sets where the hands are, so nothing else knows it isn't VR.

const REACH := 1.62              # metres from your eyes: across the cart to where the travelers take their bowls
const IN_FIRE := 0.45             # metres from the middle of an open fire: nothing is put down in there, throwing is another matter
const STEP := 0.45               # and one step more to the big pot on its tripod: that step you take by yourself
const OVER := 0.42               # pointing so high over its rim, or so far beside it, still means it
const BESIDE := 0.13
const SEE := 0b1011              # table, loose things, things in hands
const TOSS := 14.0               # so far you can aim a throw
const LOW := 0.55                # what lies lower than this over the ground is no table's business
const ARM := 1.75                # so near a friend can be shoved, or handed something
const WAITS := 0.28              # seconds you hold still until the hands go on by themselves: longer than any click
const WAITS_AGAIN := 0.30        # and after a movement of your own, once that has died away
const RESTS := 0.25              # seconds your look rests on a bowl before both arms go out to it with a board or a pot
const SHAKES := 0.008           # heights of the picture: as far as a resting finger trembles, or a hand on a mouse. That is no movement
const CATCH := 0.62              # so near a thing has to fly past an empty hand

enum { FREE, TAKING, CARRY, OUT, PUTTING, POUR, STIR, WORK, HURL }
const WORDS := ["free", "taking", "carrying", "holding out", "putting", "pouring", "stirring", "working", "throwing"]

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
var swap := false                # the other hand leads: set once, it goes back by itself
var sides := false               # the device has a button for each hand, as a controller does (pad.gd). Then the right one leads whenever both have something
var side := -1                   # and whose button this press is: 0 the right one's, 1 the left one's. -1: there is only one
var back := false                # what you hold goes back to its place: set once, it goes back by itself
var _back_t := 0.0               # so long it has been waiting for that
var hurl := false:               # the throwing button is down
	set(v):
		_hurled = _hurled or (v and not hurl)
		hurl = v
var _hurled := false             # pressed since the last frame
var turn := 0.0                  # the wheel or a second finger, radians since the last frame
var turning := false             # F or the turning button is down: like one step of the wheel after the other
var _small_at := Vector3.INF      # where _find_small() touched it
var fat := 0.022                 # how far around the point it looks for something: more for a finger

var cook: Cook
var view_size := Vector2(640, 360)
var state := FREE
var over: Item                   # what you look at and could take, or work on
var job := ""                    # what pressing does now: take, put, drop, cover, pour, stir, offer
var done := {}                   # jobs you have really done once: no more pictures about them

var jobs: Array[HandJob] = []    # every file in input/jobs/
var _either: Array[HandJob] = []  # and those that either hand can do
var _backs: Array[HandJob] = []   # and those with an answer of their own to "put it away"
var puts_back: HandJob            # the one that would give it right now
var _job: HandJob                # the one that fits here, or runs

var _was := false
var _t := 0.0                    # seconds in this state
var _hit := {}                   # what the pointer finds
var _spot := Vector3.ZERO
var _moved := 0.0                # how far you moved during this press
var _pick_spot := Vector3.ZERO
var _fresh := false              # this press took the thing
var _dwell := 0.0
var lead := 0                    # the hand you used last, 0 is the right one: `hand()`
var _ways: Array[Glide] = [Glide.new(), Glide.new()]      # for each hand: what it holds, or else the empty hand, seen from your body, so it never lags behind when you turn
var _was_held: Array[Item] = [null, null]                 # what they stand for
var _rests: Array[Rest] = [Rest.new(), Rest.new()]
var _r: Glide:                   # the leading hand's
	get:
		return _ways[lead]
var _l: Glide:                   # and the other one's
	get:
		return _ways[1 - lead]
var _with := 0                   # the hand whose thing fits what you point at
var _alone := false              # only what the leading hand has is meant
var _meet: Variant = null        # where the other hand holds what you pour into: a place in the world, or null
var _l_does := ""                # what the left hand is on its way to
var _lure_age := 0.0
var _lure := Glide.new()         # how far the empty hand leans towards what you look at
var _on_top := true              # the hand has it from above, as when picking up
var _long := 0.3                 # seconds this reach or this putting down takes
var _arch := 0.0                 # and how high it goes over things
var _yaw_v := 0.0
var _pitch_v := 0.0
var lay_at := Vector3.INF        # a job that ends says so: it was only a click, put the thing down there
var _still := 0.0                # seconds since you last moved while you press
var _trembles := 0.0             # how far you moved in the last moment, heights of the picture
var _goes := 0.0                 # and since the hands go on by themselves because of that
var _scoops := false             # this press began with an empty ladle: a click is one scoop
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
var _threw_up := false           # straight up, to catch it again yourself
var _with_it: Array[Item] = []    # with all that lay in it
var _vessel: Item                # what you pour into or stir in
var _tip := 0.0                  # radians
var _leaned := 0.0               # so far it leans by itself while you press, and so far you pulled it
var _pulled := 0.0
var _whole := false              # it goes on until all is out, after a click
var _rights := -1.0              # seconds since that is over: it comes upright above the pot before it goes away, or the rest falls beside
var _shown_tip := 0.0
var _tip_v := 0.0
var _ring := Vector2.ZERO        # where the ladle is in the pot
var _soft := Vector2.ZERO        # as it is shown: a mouse moves in little steps, a hand doesn't
var _soft_v := Vector2.ZERO
var _posing := false             # the job holds the thing ready, right where the work will be
var _eyed := 0                   # what you look at, and how long your look has rested on it, seconds
var _rested := 0.0
var _after := Vector3.INF        # what you were working on a moment ago
var _after_near := 0.5
var _after_low := 0.0
var _place := Transform3D()
var _place_for := Vector3.INF
var _place_ok := false
var _more: HandJob               # tray_more.gd
var _bed := Transform3D()       # where it comes to lie on the tray in the left hand, seen from the tray
var _lays := false               # it goes down there
var _dish: Item                  # the plate in the other hand, when what is taken now goes straight onto it
var _dished := {}                # and as long as you keep pressing: {of = its kind, fresh, at = where it lay, n}
var _foot := {}
var _ready := 0.0
var _left := 0.0                 # how much the left hand helps
var _spin := 0.0                 # how fast you turn round, radians a second
var _yaw := 0.0
var _joined := 0                 # frames until the free hand lets go of the handle again, see both()
var _bare := false               # this job is done with an empty hand
var tray := SideTray.new()       # the tray in the left hand
var laying := Laying.new()       # where the thing in the hand will lie, and how
var empty := OwnPlace.new()      # the empty place it left behind catches it first


## how high a hand carries its thing
class Rest:
	var fresh := true
	var lift := Vector2.ZERO     # over what stands below, and how fast that changes
	var over := Vector2.ZERO     # 1 above the table, 0 beside it, the same way
	var aside := 0               # which way it makes room for a post, a crate or a stove, see _clear_of()
	var gives := Vector4()       # and how far it has got with that
	var hurry := 0.0             # seconds in which it goes there quickly
	var stuck := 0               # so many of its outlines are in something, also the best way
	var since := 0.0             # seconds since it could have gone back
	var foot := {}               # simple outlines of what it holds, see _outline()
	var top := Vector2(Kitchen.TOP, 0.0)       # how high that table is
	var off := Vector4()         # how it is held back at the very end, measured like ASIDE: see _kept_out()
	var sure := false            # it has been free since it was taken or put to work: from now on it can't go into anything
	var held_in := 0.0           # seconds it has not been
	var push := Vector3.ZERO     # and at work: how far it is pushed away, seen from you
	var late := false            # it is still catching up with where it should be
	var was := Vector3.INF       # where the hand was a frame ago, seen from you
	var seen := -1               # the frame that was asked last
	var last: Item = null        # and what it held then


func _init() -> void:
	tray.f = self
	laying.f = self
	empty.f = self
	for n in ResourceLoader.list_directory("res://input/jobs"):
		if n.ends_with(".gd"):
			var j: HandJob = load("res://input/jobs/" + n).new()
			j.f = self
			jobs.append(j)
			if n.begins_with("tray_more"):
				_more = j
			if j.either():
				_either.append(j)
			if j.get_script().get_script_method_list().any(func(m: Dictionary) -> bool: return m.name == "fits_back"):
				_backs.append(j)
	var end := jobs.filter(func(j: HandJob) -> bool: return j.last())
	for j in end:
		jobs.erase(j)
	jobs.append_array(end)


func hand() -> Hand:
	return cook.hands[lead]


func other() -> Hand:
	return cook.hands[1 - lead]


## this hand works, though it is empty and its fingers are loose: friends have to see it there, while an idle one swings along with their picture of you
func busy(h: Hand) -> bool:
	return state == WORK and h.held == null and h.mood == "rest" and (h == hand() or _l_does == "work")


## what the other hand has for itself: not the second handle of what you hold with both
func second() -> Item:
	return other().held if other().held != hand().held else null


## one hand is empty and could take something too
func one_free() -> bool:
	return hand().held != null and other().held == null


## where what this hand holds comes to stand when you press, or in a moment; INF: nowhere
func puts_at() -> Vector3:
	return _place.origin if state == PUTTING else _spot if job == "put" else Vector3.INF


## a job runs: the view stands still and your movement goes into the hand
func working() -> bool:
	return state == POUR or state == STIR or state == WORK


func _go(to: int) -> void:
	var on := _posing and state in [CARRY, WORK] and to in [CARRY, WORK]
	if to not in [CARRY, FREE, HURL]:
		_from_aside()
	state = to
	_t = 0.0
	if to not in [TAKING, CARRY, OUT]:
		_well = null
	if to not in [TAKING, PUTTING]:
		_dish = null
	_ending = false
	_still = 0.0
	_trembles = 0.0
	_goes = 0.0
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
	laying.press(dt)
	if not by_finger:
		at = view_size * 0.5
	tray.turn(dt)
	var h := hand()
	if h.held == null and state not in [FREE, TAKING] and not (state == WORK and _bare):      # a friend took it out of your hand
		_let_go_left()
		_go(FREE)
	if state == FREE and h.held:                               # somebody put it into your hand
		_go(CARRY)
	elif state == FREE:                                        # the hand that still has something leads, or else the right one
		if other().held:
			_lead_with(1 - lead)
			_go(CARRY)
		else:
			_lead_with(0)
		h = hand()
	elif state == CARRY and sides and lead == 1 and second() and not now:
		_lead_with(0)
		h = hand()
	for n in 2:
		var it := cook.hands[n].held
		if it != _was_held[n]:
			_was_held[n] = it
			_rests[n].fresh = true
			if it == null or it != cook.hands[1 - n].held or n == lead:
				var v := _ways[n].v
				_ways[n].set_to(cook.global_frame().affine_inverse() * (it.global_transform if it else cook.hands[n].aim))
				_ways[n].v = v
			if n == lead:
				_felt = 0.0
	if swap:
		_swap()
		h = hand()
	swap = false
	if state == WORK and _job.lost():
		_job.forget()
		_job = null
		_meet = null
		_go(CARRY if h.held else FREE)
	if not back:
		_back_t = 0.0
	elif state in [FREE, CARRY, OUT]:
		back = false
		if puts_back and state != OUT:
			_job = puts_back
			job = _job.title()
			_start_job()
		else:
			_put_away()
		if state == FREE and other().held:                   # that hand is empty now: the one that still has something leads
			_lead_with(1 - lead)
			_go(CARRY)
		h = hand()
	else:                                                    # pressed too early: as soon as it is in the hand, or this work is over
		_back_t += dt
		back = _back_t < 1.0
	if _hurled and state != TAKING:                          # pressed too early: as soon as it is in the hand
		_hurled = false
		_wind_up()
	_see()
	empty.look()
	if shows:
		shows = false
		_show()
	laying.frame(dt)
	_flying()
	_spin = lerpf(_spin, angle_difference(_yaw, cook.yaw) / maxf(dt, 0.001), 1.0 - exp(-dt * 40.0))
	_yaw = cook.yaw
	_felt = move_toward(_felt, 1.0 if state in [FREE, CARRY, OUT] and not _posing else 0.0, dt * 8.0)
	match state:
		FREE:
			_idle(dt)
			if down and _by_side():
				_begin()
		TAKING:
			_take(dt)
		CARRY:
			var wait: Variant = _job.hover(dt) if _job and _with == lead and (_rests_on(dt) or not h.held.card.has("two")) and not (over is Hung and _steps_away(over) > REACH) else null
			_posing = wait != null and not _job.only_carries()
			if wait != null and not _posing:                     # then it makes room like anything else you carry
				wait = _clear_of(dt, h, wait)
			_carry(dt, wait if wait != null else _in_hand(dt, h), _soon(h, 0.27 + 0.04 * h.held.mass))
			if down:
				if _by_side():
					_use()
			elif tray.pot:
				if tray.goes_on():
					done.many = true
					_take_too(tray.next)
				else:
					tray.enough()
			elif _dished:
				var next := _next_for_plate() if grip else null
				if next:
					done.many = true
					_bring_to_plate(next)
				else:
					_dished = {}
		OUT:
			_hold_out(dt)
			if up:
				_let_down()
		PUTTING:
			_put(dt)
		HURL:
			var p := cook.head + v_out(Vector3(0.30 * h.side, -0.10, -0.30))
			if h.held.card.has("two"):
				p = cook.head + v_out(Vector3(0.0, -0.22, -0.42))
			_carry(dt, Transform3D(_turned(p, true), p), 0.20 + 0.05 * h.held.mass, true)
			if not hurl and _t > minf(0.10 + 0.05 * h.held.mass, 0.35):
				_throw()
		POUR:
			_pour(dt)
			if up and _t < 0.22 and _moved < 0.03:               # just a click: all of it slides out
				_whole = true
			elif _rights < 0.0 and (up and not _whole or _whole and (_t > 2.3 or h.held.cargo.is_empty() and _tip > 1.0)):      # a second click doesn't stop it
				if _tip > 1.0:
					done.pour = true
				_rights = 0.0
			elif _rights >= 0.0 and (_shown_tip < 0.3 or _rights > 0.4):
				_go(CARRY)
		STIR:
			_do_stir(dt)
			var one := _scoops or is_instance_valid(_vessel) and _vessel.round_part() > 0.45      # a click is one scoop, and in the big pot nobody would find a small ladle again
			if up or one and not now:
				if _moved > 0.6 or _goes > 1.5:
					done.stir = true
				if not one and _t < 0.22 and _moved < 0.03:              # just a click: leave it standing in there
					_leave_ladle()
				elif not one or _t > 0.55:
					_go(CARRY)
		WORK:
			var goal := _job.frame(dt, drag + _by_itself(dt))
			var pace := _job.pace()
			if h.held and h.turning() and h.aim and goal.is_equal_approx(h.held.global_transform):      # "it stays where it is", while it turns in the hand: then the hand stays
				goal = h.aim * h.leads().affine_inverse()
			if h.held and pace <= 0.0:                         # exactly there
				if h.held != _was_held[lead]:                    # it has just been taken: from now on this stands for it
					_was_held[lead] = h.held
					_rests[lead].fresh = true
				_r.set_to(cook.global_frame().affine_inverse() * goal)
				_place_hands(_pushed(dt, h, goal))
			elif h.held:
				_carry(dt, goal, pace)
			else:                                            # an empty hand goes there itself
				if _was_held[lead]:                              # it has let go just now: this stood for the thing, and from now on for the hand
					_was_held[lead] = null
					_rests[lead].fresh = true
					_r.moved_to(cook.global_frame().affine_inverse() * h.aim)
				_r.follow(cook.global_frame().affine_inverse() * goal, pace, dt)
				h.aim = _pushed(dt, h, cook.global_frame() * _r.x)
			if up and not _ending:
				_ending = true
				var name := _job.title()
				var click := _t < 0.22 and _moved < 0.03 and _job.click_takes() and _meet == null
				_job.end(_moved, _t)
				if _moved > 0.1 or _goes > 0.8:
					done[name] = true
				if click and is_instance_valid(over) and _could_take(over):                  # only a click: you want that one in your other hand
					_meet = null
					_take_too(over)
					_after_work()
					return
			if _ending and (walked or not _job.busy()):
				if not walked:
					_was = false                                 # pressed again in the meantime: that counts now
				_meet = null
				var want := _job.grabs() if h.held == null and not walked else null
				if h.held:                                       # a jug that has just come upright is quick at its foot: it would go on down, into the table
					_r.sinks_no_more(0.25)
				_go(CARRY if h.held else FREE)
				if lay_at != Vector3.INF and h.held and not walked:
					_spot = lay_at
					_find_place(true)
					if _place_ok:
						_start_put()
				lay_at = Vector3.INF
				if want:
					if Plates.fits_on(other().held, want):           # and from the hand onto the plate in the other one
						_dish = other().held
					_start_take(want)
	_match_grip()
	_left_hand(dt)
	if not is_instance_valid(over):                          # used up while it was worked on
		over = null
	_light(tray.next if hover and job == "add" and state == CARRY and tray.next else over if hover and not working() and state != TAKING and over != hand().held and over != other().held and (_job == null or _job.lights()) else null)
	_after_work()


func _after_work() -> void:
	drag = Vector2.ZERO
	look = Vector2.ZERO
	turn = 0.0


var _lit: Item
var _touched: Object             # see _touch


## what you aim at catches a little light
func _light(it: Item) -> void:
	if it and it == hand().held:
		it = null
	if it == _lit:
		return
	if is_instance_valid(_lit):
		_lit.skin.material_overlay = null
		if _lit.has_method("light"):
			_lit.call("light", false)
	_lit = it
	if it is Food:                                          # food lights up by itself: its chips are where only its own shader knows
		if it.ops.is_empty():
			it.light(true)
		return
	if it and it.has_method("light"):
		it.call("light", true)
	elif it and not it.card.has("hangs"):                    # a big pot right before your eyes would only look green
		it.skin.material_overlay = Paint.aimed(it.skin)


# ---------------------------------------------------------------- looking and walking

func _turn(dt: float) -> void:
	var c := cook
	if working():
		var goal := _job.work_at() if state == WORK else _vessel.global_position + Vector3.UP * maxf(0.12, cook.kitchen.rim_of(_vessel) - _vessel.global_position.y - 0.08)
		c.lean_to = goal if not (state == WORK and SideTray.is_one(over) and over == tray.held()) else Vector3.INF      # it would only draw back from you
		_after_near = _job.near() if state == WORK else 0.5
		c.lean_near = _after_near
		_after_low = _job.low() if state == WORK else 0.0
		if _peek and state == WORK:                            # you were bent over it already when you began: you stay as near as that
			_after_near = minf(_after_near, _peek.near)
			c.lean_near = _after_near
			_after_low = maxf(_after_low, _peek.low)
		c.lean_low = _after_low
		var d := goal - c.head
		var to_yaw := c.yaw + wrapf(atan2(-d.x, -d.z) - c.yaw, -PI, PI)
		var y := Glide.ease_to(c.yaw, _yaw_v, to_yaw, 0.65, dt)
		var p := Glide.ease_to(c.pitch, _pitch_v, atan2(d.y, Vector2(d.x, d.z).length()), 0.65, dt)
		if not _eyes_stay:
			c.yaw = y.x
			_yaw_v = y.y
			c.pitch = p.x
			_pitch_v = p.y
		_moved += drag.length()
		_after = goal
		_bend_was = c._bend
	else:
		_eyes_stay = false
		_yaw_v = 0.0
		_pitch_v = 0.0
		_keep_looking()
		c.yaw -= look.x
		_looked += look.length()
		c.pitch = clampf(c.pitch - look.y, -1.35, 1.2)
		var far := state in [TAKING, OUT, PUTTING] and not by_finger and walk == Vector2.ZERO and job != "throw"      # under a finger the picture must not slide away
		c.lean_near = 0.55 if state == PUTTING and hand().held and hand().held.card.has("two") else 0.95      # both arms round something long: you bend over with it
		c.lean_low = 0.0
		var away := Vector2(_after.x - c.place.x, _after.z - c.place.y).length() > 1.5
		if look.length() > 0.004 or walk != Vector2.ZERO or away:       # you stay bent over the pot until you look away
			_after = Vector3.INF
		if tray.pot or over and over.inside and over.inside == tray.held() or state == PUTTING and _lays:      # the tray is right before you, and would only come along
			far = false
		c.lean_to = (_place.origin if state == PUTTING else over.global_position if state == TAKING and over else _spot) if far and _spot != Vector3.INF else Vector3.INF
		if _after != Vector3.INF:
			c.lean_near = _after_near
			c.lean_low = _after_low
			c.lean_to = _after
		else:
			c.lean_low = 0.0
		_peek = _look_in() if c.lean_to == _after else {}        # both are INF, or you are still bent over what you worked at
		if _peek and _after != Vector3.INF:
			c.lean_near = minf(_after_near, _peek.near)
			c.lean_low = maxf(_after_low, _peek.low)
		elif _peek:
			c.lean_near = _peek.near
			c.lean_low = _peek.low
			c.lean_to = _peek.at
	if c.sits.is_valid():                                     # a step or a jump, and you are out again
		if (hop or walk.length() > 0.6 and not c.steers) and c.gets_out.is_valid():
			c.gets_out.call()
		hop = false
		return
	if hop and not working():
		c.stride.jump()
	hop = false
	if working() and walk.length() > 0.5 and _t > 0.15 and not _leans_in() and not (state == WORK and _job.in_passing()):        # you walk away: nothing holds you
		_off = true
	var step := walk if not working() and c._sits <= 0.0 else Vector2.ZERO
	var spot: Variant = _job.stands() if state == WORK and _job and not c.sits.is_valid() else null
	if spot == null and not c.sits.is_valid():
		spot = _closer()
	if spot != null:
		var way: Vector2 = spot - c.place
		var own := c.facing().inverse() * Vector3(way.x, 0, way.y) * 6.0
		step = Vector2(own.x, own.z).limit_length(1.0) if way.length() > 0.02 else Vector2.ZERO
	c.stride.led = spot != null and _job is EasyJob and (spot - c.place).length() > 0.12
	c.stride.frame(c, step, sprint if spot == null else _job is EasyJob and (spot - c.place).length() > 0.9, dt)


## the pot on its tripod that you work at now, or null
func _at_hung() -> Hung:
	var on: Variant = _vessel if state in [POUR, STIR] else over if state == WORK else null
	return on if is_instance_valid(on) and on is Hung and on.where == "chain" and hand().held else null


func _steps_away(v: Item) -> float:
	return Vector2(v.global_position.x - cook.place.x, v.global_position.z - cook.place.y).length()


## The big pot hangs over a fire, so one easily stands a step too far from it. While you work at it you go that step; null: you are near enough
func _closer() -> Variant:
	var v := _at_hung()
	if v == null or _steps_away(v) < 1.20:
		return null
	var c := Vector2(v.global_position.x, v.global_position.z)
	return c + (cook.place - c).normalized() * 1.05


## and you still walk towards it while you begin: that isn't walking away
func _leans_in() -> bool:
	var v := _at_hung()
	if v == null:
		return false
	var way := cook.facing() * Vector3(walk.x, 0, walk.y)
	return Vector2(way.x, way.z).normalized().dot((Vector2(v.global_position.x, v.global_position.z) - cook.place).normalized()) > 0.6


## Something with a mouth or a door that you look into while you stand still, such as the oven: you go down on your knees a little, or you would
## only see its floor. A part says so with peeks(cook, hit, already) -> {at, near, low}, or {} if you don't look into it
func _look_in() -> Dictionary:
	if not state in [FREE, CARRY] or by_finger and grip or _hit.is_empty() or not is_instance_valid(_hit.collider) or _peek.is_empty() and walk != Vector2.ZERO:      # what one saw a moment ago may just have been eaten
		return {}
	for part: Node in cook.kitchen.who("peeks"):
		var w: Dictionary = part.peeks(cook, _hit, not _peek.is_empty())
		if w:
			return w
	return {}


var _peek := {}
var _eyes_stay := false          # food comes onto the plate in your other hand: you go on looking into the pot, or the next click meant the ground behind it


## The head is still bending down or straightening up while you only aim: what you look at stays in the middle.
## Without this the point runs away over the table after every short click, and the next click hits something else
func _keep_looking() -> void:
	var c := cook
	var by: Vector3 = c._bend - _bend_was
	_bend_was = c._bend
	var g := -c.gaze().z
	if by.length() < 0.00001 or g.y > -0.15 and _peek.is_empty():
		return
	if _peek and not _hit.is_empty() and not by_finger:       # in there it is no table, but we know the very place
		var e: Vector3 = _hit.position - (c.head - by)
		var turned: Vector3 = _hit.position - c.head
		c.yaw += wrapf(atan2(-turned.x, -turned.z) - atan2(-e.x, -e.z), -PI, PI)
		c.pitch += atan2(turned.y, Vector2(turned.x, turned.z).length()) - atan2(e.y, Vector2(e.x, e.z).length())
		return
	var low: bool = not _hit.is_empty() and Item.near_ground(_hit.position, 0.5)     # on your way down to the ground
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
	for h in cook.hands:
		if h.held:
			out.append(h.held.get_rid())
			for o in h.held.cargo:
				out.append(o.get_rid())
			if h.held is Animal:                                 # its legs are things of their own, and a big one hangs right before your eyes
				for l: Variant in h.held.limbs:
					if is_instance_valid(l) and l.on_body == h.held:
						out.append(l.get_rid())
	return out


func _find() -> Dictionary:
	var a := cook.camera.project_ray_origin(at)
	var n := cook.camera.project_ray_normal(at)
	var own := _own()
	var hit := _past_poles(a, n, _space().intersect_ray(PhysicsRayQueryParameters3D.create(a, a + n * 3.0, SEE, own)), own)
	hit = _past_pile(a, n, hit, own)
	var big: Item = hit.collider if hit and hit.collider is Item else null
	if hand().held is RoofPart:                             # what is still missing up there is only an outline, and yet you point at it
		return (cook.kitchen.get_node("Journey") as Journey).pointed(a, n, hit)
	if Journey.on and hit and hand().held == null and (big == null or big is RoofPart):
		var part := (cook.kitchen.get_node("Journey") as Journey).meant(big as RoofPart, hit.position)
		if part and part != big:
			return {collider = part, position = hit.position, normal = Vector3.UP}
	if hand().held or big and not big.card.has("tray") and not big.is_vessel():
		return hit
	var soup := cook.kitchen.get_node_or_null("Liquids") as Liquids
	if soup and big and big.is_vessel():                   # what swims in there drifts: beside it is near enough
		var o := soup.bits.at_hand(big, a, n, a.distance_to(hit.position), fat)
		if o:
			return {collider = o, position = o.global_position, normal = Vector3.UP}
	var pay := cook.kitchen.get_node_or_null("Evening") as Evening
	if pay and hit and big == null and pay.purse.near(hit.position) >= 0:      # right on the coins at the foot of a slip: not the bowl before them
		return hit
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
			var beside: bool = big != null and o is Item and (o.card.has("tray") or o.card.has("two")) and o.inside != big and not (big.card.has("tray") and Heap.lies_on(o, big))      # a board next to the tray you point at is as big as that: you mean the tray
			if o is Item and not beside and not (big and big.is_vessel() and i.point.y < cook.kitchen.rim_of(big)):
				return {collider = o, position = i.point, normal = i.normal}
	return hit


func _near(p: Vector3) -> bool:
	return Vector2(p.x - cook.place.x, p.z - cook.place.y).length() < REACH + (STEP if _meant else 0.0)


## A pole of the tripod stands before the pot: nobody means a pole with a ladle or an onion in the hand. With empty hands only the ladle
## behind it counts, else you couldn't take the tripod down any more
func _past_poles(a: Vector3, n: Vector3, hit: Dictionary, own: Array[RID]) -> Dictionary:
	if hit.is_empty() or not _is_pole(hit.collider):
		return hit
	var but := own.duplicate()
	var on := hit
	for i in 3:
		but.append(on.rid)
		on = _space().intersect_ray(PhysicsRayQueryParameters3D.create(a, a + n * 3.0, SEE, but))
		if on.is_empty() or not _is_pole(on.collider):
			break
	if on.is_empty() or not on.collider is Item or hand().held == null and on.collider.kind != "ladle":
		return hit
	return on


## With a full bowl or plate in the hand nobody means the pile of empty plates: you look past it, at the travelers' strip behind
func _past_pile(a: Vector3, n: Vector3, hit: Dictionary, own: Array[RID]) -> Dictionary:
	var held := hand().held
	if held == null or hit.is_empty() or not hit.collider is Item or hit.collider.kind != "dinner_plate" or held.kind != "bowl" and not held.card.has("eaten") or not held.is_vessel():
		return hit
	var plates := Plates.at(cook.kitchen)
	if plates == null or not plates.piled(hit.collider) or held.cargo.is_empty() and not cook.kitchen.ask("pours", held):
		return hit
	var but := own.duplicate()
	for o in plates.own():
		if plates.piled(o):
			but.append(o.get_rid())
	var on := _space().intersect_ray(PhysicsRayQueryParameters3D.create(a, a + n * 3.0, SEE, but))
	return on if on else hit


static func _is_pole(what: Object) -> bool:
	return what.has_meta("poles") or what is FoldTripod and what.where == "stand"


## With something in the hand that could go into the hanging pot: the line you look along passes over its rim, at its handle or close beside it, and
## nothing stands before that. Then you mean the pot, as with one that stands on a table. {} if not
func _hung_near() -> Dictionary:
	var a := cook.camera.project_ray_origin(at)
	var n := cook.camera.project_ray_normal(at)
	var end := INF                                            # so far you see
	if _hit and not _is_pole(_hit.collider):
		end = a.distance_to(_hit.position)
	if _for_guest(a, n):
		return {}
	var best := {}
	var least := 1.0
	for v: Item in cook.kitchen.every(Hung):
		if v.where != "chain" or v.holders or _steps_away(v) > REACH + STEP:
			continue
		var c := v.global_position
		var rim := cook.kitchen.rim_of(v)
		var l := Geometry3D.get_closest_points_between_segments(a, a + n * 3.0, c, Vector3(c.x, rim + OVER, c.z))
		var by := (Vector2(l[0].x - l[1].x, l[0].z - l[1].z).length()) / (v.round_part() + BESIDE)
		if by < least and absf(l[0].y - l[1].y) < 0.10 and a.distance_to(l[0]) < end + v.round_part():
			least = by
			best = _mid(v)
	return best


## you look over the pot at a traveler who waits for what you hold, however far away: that doesn't go back into the pot
func _for_guest(a: Vector3, n: Vector3) -> bool:
	var g := cook.kitchen.get_node_or_null("Guests") as Guests
	if g == null:
		return false
	for t: Variant in g.who.values():
		if is_instance_valid(t) and t.visible:
			var p := Geometry3D.get_closest_points_between_segments(a, a + n * 6.0, t.global_transform * t.puppet.joint("chest") + Vector3.DOWN * 0.25, t.global_transform * t.puppet.joint("head") + Vector3.UP * 0.20)
			if p[0].distance_to(p[1]) < 0.26 + p[0].distance_to(a) * 0.015 and (g.wants(t, hand().held) or second() and g.wants(t, second())):
				return true
	return false


## Something fixed that answers when it is pressed, with a full hand too, like the notebook on the column. Such a body has
## `word` (what the press is called), pressed(), and aimed(on) for the light on it
func _touch(what: Object) -> void:
	if what == _touched:
		return
	if is_instance_valid(_touched):
		_touched.aimed(false)
	_touched = what
	if what:
		what.aimed(true)


var _seen_with: Item             # what the jobs were asked with the last time
var _seen_lead := 0


## what is under the pointer, and what would pressing do
func _see() -> void:
	_meant = {}
	if state == OUT and is_instance_valid(_began_over) and _looked < 0.12 and at.distance_to(_at_press) < 40.0:
		_meant = _mid(_began_over)                             # you pressed for the pot, and only bending down to it moves what is under the point
		_see_at()
		_meant = {}
		if over == _began_over and job == "drop":
			return
	_see_at()
	if working() or state in [TAKING, PUTTING, HURL] or _touched or hand().held == null or not job in ["", "put", "throw", "eat", "empty", "offer"]:
		return
	if job == "offer" and not (_hit and _hit.collider is Hung):      # a friend stands on the far side: looking into the pot you still mean that, else the friend
		return
	var pot := _hung_near()
	if pot.is_empty():
		return
	_meant = pot                                               # asked once more, as if you pointed right into it
	_see_at()
	var goes: bool = over == pot.collider and not job in ["", "put", "throw", "take", "empty", "offer"]
	_meant = {}
	if not goes:
		_see_at()


var _meant := {}                 # the hanging pot, when you point close by it
var _began_over: Variant         # the hanging pot, if this press was for that
var _looked := 0.0               # how far you have looked round since then, radians
var _at_press := Vector2.ZERO


static func _mid(v: Item) -> Dictionary:
	var c := v.global_position
	return {collider = v, position = Vector3(c.x, v.kitchen.rim_of(v) - 0.06, c.z), normal = Vector3.UP, rid = v.get_rid()}


func _see_at() -> void:
	if working():
		_seen_with = hand().held                               # a job may change that itself, and go on with it
		_seen_lead = lead
	if working() or state == TAKING or state == PUTTING:
		return
	if hand().held != _seen_with or lead != _seen_lead:        # swapped, taken away, eaten: nothing goes on with the wrong thing in the hand
		_seen_with = hand().held
		_seen_lead = lead
		for j in jobs:
			j.forget()
	over = null
	job = ""
	puts_back = null
	_spot = Vector3.INF
	_hit = _meant if _meant else _find()
	if _hit and not is_instance_valid(_hit.collider):         # eaten or gone in this very moment
		_hit = {}
	if state == HURL:
		_job = null
		_with = lead
		_aim_throw(hand().held)
		return
	for j in _backs:
		if j.fits_back(hand().held, _hit):
			puts_back = j
			break
	_with = lead
	if not _alone and tray.see():
		_touch(null)
		return
	var it: Item = _hit.collider if _hit and _hit.collider is Item else null
	if it and it.card.has("serves") and Plates.top(it) != it:      # a pile of plates: always the upper one
		it = Plates.top(it)
		_hit = _hit.duplicate()
		_hit.collider = it
	var held := hand().held
	_touch(_hit.collider if _hit and not held is Haul and _hit.collider.has_method("pressed") and _near(_hit.position) else null)      # with a station in both hands a press sets it down
	if _touched:
		job = _touched.word
		_spot = _hit.position
		_job = null
		return
	if it == null and held == null and _hit and _hit.collider is Pantry.Crate:       # any part of a crate means what lies in it
		it = _hit.collider.gives(_hit.position)
	_with = lead
	_job = null
	if second() and by_finger and _on_second():
		over = second()
		_spot = over.global_position
		job = "swap"
		return
	var tool: bool = it != null and _could_take(it) and not it.is_vessel() and not it is Food and it.card.grips.any(func(g: Dictionary) -> bool: return g.has("bar"))
	if tool and held:                                        # with a full hand you mean the pot, unless you point at the handle above its rim
		var stands := cook.kitchen.vessel_at(_hit.position, it)
		tool = stands == null or stands == held or _hit.position.y > cook.kitchen.rim_of(stands) and (held.is_vessel() or not _lies_flat(it))
	var both: Array[int] = [lead]
	if second() and not _alone:
		both.append(1 - lead)
	for j in _either:                                        # first of all what either hand can do as it is
		for n in both:
			if j.fits_place(cook.hands[n].held, _hit):
				_job = j
				_with = n
				job = j.title()
				_spot = _hit.position if _hit else cook.head + cook.facing() * Vector3(0, -0.4, -1.0)
				return
	if _see_for_plate(it) or _see_dish_up(it):
		return
	for n in both:
		var has := cook.hands[n].held
		for j in jobs:
			var on := j.fits(has, _hit)
			if on is Food and j.needs_room() and _in_crate(on):
				continue
			if on and (j.walks() or _near(on.global_position)) or on == null and not j.no_place and j.fits_place(has, _hit):
				if tool and on != it and not j.before(it):                              # right on a handle that stands in the pot: you mean the ladle, not the soup
					break
				_job = j
				_with = n
				over = on
				job = j.title()
				_spot = _hit.position if _hit else on.global_position if on else cook.head + cook.facing() * Vector3(0, -0.4, -1.0)
				return
	if tool and held:                                        # the handle of a ladle lies before the meat you want to salt: you mean the meat
		var past := _behind(it)
		if past and past.collider is Food:
			for j in jobs:
				if j.title() == "strew" and j.fits(held, past):
					_job = j
					over = past.collider
					job = "strew"
					_spot = past.position
					return
	if one_free():                                           # your other hand still has something, and the free one can do this
		for j in jobs:
			var on := j.fits(null, _hit) if j.spare(held) else null
			if on and _near(on.global_position):
				_job = j
				over = on
				job = j.title()
				_spot = _hit.position if _hit else on.global_position
				return
	if it is Food and it.on_body:                              # a leg that is still on its animal: you take the animal
		it = it.on_body
	if held == null:
		if it and it.card.has("bulk"):                         # a heap of nuts goes with its bowl
			var full := cook.kitchen.vessel_at(it.global_position, it)
			it = full if full else it
		if it and not it.card.has("hangs") and not it.card.has("fixed") and _near(_hit.position if it is RoofPart else it.global_position):
			over = it
			_spot = _hit.position
			job = "take"
		elif _friend(ARM):
			job = "shove"
		return
	if _hit.is_empty() or not _near(_hit.position):
		var there: Vector3 = cook.kitchen.goes_to(held)
		if there != Vector3.INF and _near(there):
			_spot = there
			job = "put"
			return
		_see_far(held)
		return
	var p: Vector3 = _hit.position
	_spot = p
	if not tool:
		for n: int in ([lead, 1 - lead] if second() and not _alone else [lead]):
			if _see_vessel(cook.hands[n].held, it, p):
				_with = n
				return
	if one_free():
		var back := cook.kitchen.home_for(held, _hit) != null      # on the wood of its own crate it goes back, on the heap you want one more
		if it == null and not back and _hit.collider is Pantry.Crate:
			it = _hit.collider.gives(_hit.position)
		if (it == null or not _could_take(it)) and not back:
			it = _find_small()
		if it and it.card.has("bulk"):
			var full := cook.kitchen.vessel_at(it.global_position, it)
			it = full if full else it
		if it and _could_take(it):
			if by_finger and it != _hit.collider and _small_at != Vector3.INF and _works_beside(held, it):
				return
			over = it
			job = "take"
			return
	var t := cook.kitchen.table_at(Vector2(p.x, p.z))
	if it and not it.is_vessel() and not it is Food and p.y > t.top + 0.06 and it.card.grips.any(func(g: Dictionary) -> bool: return g.has("bar")):
		var past := _behind(it)                              # nobody puts a pot onto the handle of a ladle: you mean what lies behind it
		if past:
			p = past.position
			_spot = p
			t = cook.kitchen.table_at(Vector2(p.x, p.z))
			if past.collider is Item and _see_vessel(held, past.collider, p):
				return
			it = past.collider as Item
	job = "put"
	if it and not it.card.has("tray") and not (held.card.has("takes") and it.round_part() > 0.12) and cook.kitchen.home_for(held, _hit) == null:
		p = _past(it, p)
		_spot = p
		t = cook.kitchen.table_at(Vector2(p.x, p.z))
	if p.y < t.top - 0.1 and cook.kitchen.home_for(held, _hit) == null:      # the side of the cart, or close before it: the nearest edge of the table. Else the ground, right there
		var q := t.nearest(Vector2(p.x, p.z))
		if q.distance_to(Vector2(p.x, p.z)) < 0.35:
			_spot = Vector3(q.x, t.top, q.y)
	_not_under = Vector3.ZERO
	_round = null
	if held.card.has("takes"):                               # an empty tray over a pot: it goes down on your side of it, not through it to the far side
		var pot := cook.kitchen.vessel_at(_spot, held, 0.03)
		if pot:
			var c := Vector2(pot.global_position.x, pot.global_position.z)
			_not_under = Vector3(c.x, pot.round_part() + 0.15, c.y)
			_round = pot
			c = c.move_toward(cook.place, minf(pot.round_part() + held.wide() + 0.05, c.distance_to(cook.place)))
			_spot = Vector3(c.x, maxf(pot.global_position.y, Clearing.high(c)), c.y)
			for by in cook.kitchen.tables:                   # or on the stand that is there for it
				if by.spot == TrayStand.SPOT and by.at.distance_to(Vector2(_not_under.x, _not_under.z)) < 2.0 and _near(Vector3(by.at.x, by.top, by.at.y)):
					_spot = Vector3(by.at.x, by.top, by.at.y)


## With a plate in one hand and nothing in the other you mean whatever food you point at: it comes onto the plate. In a soup only while the plate is still
## empty, else you want to put into the pot what is on it
func _see_for_plate(it: Item) -> bool:
	var v := hand().held
	if not one_free() or not Plates.is_one(v) or not _hit or _hit.collider is Pantry.Crate:
		return false
	for j in jobs:                                           # a handful out of a pan, before anything that could be done with the plate itself
		if j.title() == "take" and j.spare(v):
			var from := j.fits(null, _hit)
			if from and _near(from.global_position):
				_job = j
				over = from
				job = "take"
				_spot = _hit.position
				return true
	it = Burgers.meant(cook.kitchen, it)
	var o := it if Plates.fits_on(v, it) else _find_small()
	if o is Food and o.on_body or not _for_plate(v, o):
		return false
	var pot := cook.kitchen.vessel_at(o.global_position, o)
	if pot and v.cargo and _wet(pot):
		return false
	over = o
	_spot = o.global_position
	job = "plate"
	return true


## With a plate in one hand, and food in the pan, on the turner or in the scoop in the other one: a press puts it onto the plate, wherever you look. Only
## over another plate or bowl that one is meant, and over its own fire the pan goes back
func _see_dish_up(it: Item) -> bool:
	var v := second()
	if v == null or _hit and it == null and _hit.collider is Pantry.Crate:
		return false
	if not Plates.is_one(v) and not Plates.is_one(hand().held):
		return false
	var p := _pair()
	if p.is_empty():
		return false
	v = cook.hands[1 - p[1]].held
	var from: Item = cook.hands[p[1]].held
	if not Plates.is_one(v) or not (from.card.has("scoops") or from.card.has("flips") or Frying.fries(from)):
		return false
	var g := Grains.at(cook.kitchen)
	if from.card.has("scoops") and g and g.room(v) - g.ml(v) < 20.0:
		return false
	if _hit:
		var on := it if it and it.is_vessel() else cook.kitchen.vessel_at(_hit.position, from)
		if on and on != v and on != from and (Plates.is_one(on) or on.card.has("eaten")) or Frying.fries(from) and _hit.position.distance_to(from.home.origin) < 0.24:
			return false
	over = v
	_spot = v.global_position
	job = "dish up"
	return true


func _wet(pot: Item) -> bool:
	return _ml_in(pot) > 200.0


func _ml_in(v: Item) -> float:
	var l := cook.kitchen.get_node_or_null("Liquids") as Liquids
	return (l.brews[v.id] as Brew).amount() if l and l.brews.has(v.id) else 0.0


func _for_plate(v: Item, o: Item) -> bool:
	return Plates.fits_on(v, o) and o.inside != v and not _in_crate(o) and _could_take(o) and not o.is_vessel() and not (o.card.has("bulk") and cook.kitchen.vessel_at(o.global_position, o))


## You keep pressing: the next one like it that lies near there, as done as the last one. Nothing from another plate. Or null
func _next_for_plate() -> Item:
	var v := hand().held
	if not Plates.is_one(v) or not one_free() or walk != Vector2.ZERO:
		return null
	if job == "plate" and over and over.kind == _dished.of and over.global_position.distance_to(_dished.at) < 0.45 and Plates.has_room(v, over):
		return over
	var best: Item = null
	var least := 0.34
	for o in cook.kitchen.items:
		var d := o.global_position.distance_to(_dished.at)
		if d < least and o.kind == _dished.of and _for_plate(v, o) and _fresh_still(o) == _dished.fresh and not Plates.is_one(o.inside if o.inside else cook.kitchen.vessel_at(o.global_position, o)):
			least = d
			best = o
	return best if best and Plates.has_room(v, best) else null


func _fresh_still(o: Item) -> bool:
	return Morsels.at(cook.kitchen).of(o).fresh()


## the free hand brings this onto the plate in the other one
func _bring_to_plate(o: Item) -> void:
	_dish = hand().held
	_dished = {of = o.kind, fresh = _fresh_still(o), at = o.global_position, n = int(_dished.get("n", 0)) + 1}
	_spot = o.global_position
	_take_too(o)


## what is in the hand now goes onto this, which the other hand holds: that plate, or the tray
func _carries_it() -> Item:
	return _dish if is_instance_valid(_dish) and other().held == _dish else tray.held()


## it still lies in the pantry, where one takes it from
func _in_crate(it: Item) -> bool:
	var store := cook.kitchen.get_node_or_null("Pantry") as Pantry
	return it.shelved and store != null and store.crates.any(func(c: Pantry.Crate) -> bool: return it.id in c.ids)


## a ladle that lies across its pot: with salt, a spoon or an onion in your hand you mean the pot under it
static func _lies_flat(it: Item) -> bool:
	return it.card.grips.any(func(g: Dictionary) -> bool: return g.has("bar") and absf((it.global_basis * (g.to - g.bar)).normalized().y) < 0.4)


## what is under the point when this one isn't there. Nothing if that is out of reach
func _behind(it: Item) -> Dictionary:
	var a := cook.camera.project_ray_origin(at)
	var hit := _space().intersect_ray(PhysicsRayQueryParameters3D.create(a, a + cook.camera.project_ray_normal(at) * 3.0, SEE, _own() + [it.get_rid()]))
	return hit if hit and _near(hit.position) else {}


## You look over a jug at the table behind it, and the jug is in the way: the thing in your hand goes to where you look, not to the jug's foot.
## Whatever else stands on that line doesn't count either. Too far off: as far as you reach on the same table. `p`: where the look met it
func _past(it: Item, p: Vector3) -> Vector3:
	var a := cook.camera.project_ray_origin(at)
	var n := cook.camera.project_ray_normal(at)
	var t := cook.kitchen.table_at(Vector2(p.x, p.z))
	var low := p.y < t.top - 0.1 or t.gap(Vector2(p.x, p.z)) > 0.02      # it lies on the ground
	var away := _own()
	for i in 8:
		away.append(it.get_rid())
		var hit := _space().intersect_ray(PhysicsRayQueryParameters3D.create(a, a + n * 3.0, SEE, away))
		if hit and hit.collider is Item and not hit.collider.card.has("tray"):
			it = hit.collider
			continue
		if hit and _near(hit.position) and (low or hit.position.y > t.top - 0.1):
			return hit.position
		break
	if low:
		return p
	var far := Vector2(p.x, p.z) + Vector2(n.x, n.z).normalized() * (Vector2(n.x, n.z).length() * (p.y - t.top) / -n.y if n.y < -0.05 else REACH)
	far = t.nearest(far)
	far = cook.place + (far - cook.place).limit_length(REACH - 0.05)
	return Vector3(far.x, t.top, far.y)


## does it belong into or onto the vessel that is under the pointer?
func _see_vessel(held: Item, it: Item, p: Vector3) -> bool:
	var v: Item = null
	if it:
		v = it if it.is_vessel() else cook.kitchen.vessel_at(p, held)
	if v == null or v == held or v == hand().held or v == other().held or SideTray.is_one(held):      # nobody pours a whole tray into a pot
		return false
	if Hollow.of(v) == null and (_pair() or not Frying.fries(held) and (cook.kitchen.get_node("Liquids") as Liquids).pours(held)):      # nobody pours tea or soup over the bread. A pan gives its food away
		return false
	var wide := v.round_part()
	var deep := Hollow.of(v) == null or Hollow.of(v).brim.y - Hollow.of(v).bottom > 0.05      # a ladle stirs in a pot. On a plate it leaves what is in it
	var dips := deep or Frying.fries(v) and not cook.kitchen.ask("pours", held) and _ml_in(v) > 20.0      # and out of a pan it takes the sauce
	if held.card.get("covers", "") == v.kind or v.card.get("lid", "") == held.kind:      # a teapot goes onto its kettle, even full
		job = "cover"
	elif held is Animal:
		job = "drop" if AnimalPots.fits(held, v) else ""
	elif Plates.is_one(held) and Frying.fries(v) and held.cargo and not held.cargo.any(_fresh_still):      # what has just come from the fire doesn't go back with a click too many
		job = ""
	elif cook.kitchen.ask("pours", held) and not (held.kind == "ladle" and wide > 0.1 and deep) or held.cargo.any(func(o: Item) -> bool: return minf(o.wide(), o.round_part()) < wide * 0.9) and not held.card.has("covers") and not (held.card.has("takes") and (held.cargo.any(func(o: Item) -> bool: return o.is_vessel()) or not held.cargo.any(func(o: Item) -> bool: return o is Food))) and (held.card.has("tray") or held.card.solid[0].has("wall")):
		job = "pour"
	elif held.kind == "ladle" and wide > 0.1 and dips:
		job = "stir"
	elif Plates.fits_on(v, held) or held.card.has("goes_in") and minf(held.wide(), held.round_part()) < wide * 0.85 or v is CatBowl and CatDish.scraps(held):      # a whole fish lies across the cats' dish
		job = "drop"
	if job == "":
		return false
	over = v
	_spot = v.global_position
	return true


## the free hand can have it: no table of its own, nothing for both hands
func _could_take(it: Item) -> bool:
	return is_instance_valid(it) and one_free() and it != hand().held and it != other().held and (not it.card.has("tray") or it.card.has("left")) and not it.card.has("two") and not it.card.has("hangs") and not it is Dough and _near(it.global_position)


## A finger came down a hair beside it, and the tool for it is in the hand: then it is work, as right on it, and nobody takes it into the other hand
func _works_beside(held: Item, it: Item) -> bool:
	var close := _hit.duplicate()
	close.collider = it
	close.position = _small_at
	for j in jobs:
		var on := j.fits(held, close)
		if on and _near(on.global_position) and not (on is Food and j.needs_room() and _in_crate(on)):
			_hit = close
			_job = j
			_with = lead
			over = on
			job = j.title()
			_spot = _small_at
			return true
	return false


## a small thing right under the point, also when something else is in the other hand
func _find_small() -> Item:
	_small_at = Vector3.INF
	var a := cook.camera.project_ray_origin(at)
	var n := cook.camera.project_ray_normal(at)
	var s := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = fat * 0.4
	s.shape = ball
	s.collision_mask = Item.LAYER | Item.CARRIED
	var own := _own()
	if _hit and _hit.collider is Item:
		own.append(_hit.collider.get_rid())
	s.exclude = own
	s.transform = Transform3D(Basis(), a + n * 0.2)
	s.motion = n * (2.4 if _hit.is_empty() else maxf(0.05, (_hit.position as Vector3).distance_to(a) - 0.2))
	var f := _space().cast_motion(s)
	if f[1] >= 1.0:
		return null
	s.transform.origin += s.motion * f[1]
	s.motion = Vector3.ZERO
	var i := _space().get_rest_info(s)
	_small_at = i.get("point", Vector3.INF)
	return instance_from_id(i.collider_id) as Item if i else null


## the finger is on what the other hand holds
func _on_second() -> bool:
	var it := second()
	var mid := it.global_transform * it.shapes_middle()
	var a := cook.camera.project_ray_origin(at)
	var n := cook.camera.project_ray_normal(at)
	var t := (mid - a).dot(n)
	if t <= 0.0 or mid.distance_to(a + n * t) > it.wide() + fat:
		return false
	if it.is_vessel():
		return true
	var back := it.global_transform.affine_inverse()         # a knife is long and thin: beside it you mean the board under it
	var far := it.wide() + 0.05
	for i in 25:
		var p := back * (a + n * (t + far * (i / 12.0 - 1.0)))
		if it.card.solid.any(func(s: Dictionary) -> bool: return ShapeMath.one(s, p) < fat * 0.7):
			return true
	return false


## Out of reach: it flies there, if it is something one tosses. What is full, a tool, or a thing for both hands goes down as near to there as you
## reach. To throw one of those too there is a button of its own
func _see_far(held: Item) -> void:
	sure = false
	var friend := _friend(TOSS)
	if friend and friend.head.distance_to(cook.head) < ARM:
		job = "offer"
		return
	if friend == null and not _flies(held):
		job = "put"
		_spot = _ahead()
		return
	_aim_throw(held)


## does a mere click toss it?
func _flies(held: Item) -> bool:
	return held.cargo.is_empty() and not held.card.has("two") and not held is FireLoad and not cook.kitchen.ask("pours", held) \
			and (held is Food or not held.card.grips.any(func(g: Dictionary) -> bool: return g.has("bar")))


## as far as you reach, the way you look: on the table that stands there, or on the ground
func _ahead() -> Vector3:
	var way := cook.facing() * Vector3.FORWARD
	var p := cook.place + Vector2(way.x, way.z) * 0.85
	var t := cook.kitchen.table_at(p)
	var q := t.nearest(p)
	if q.distance_to(p) < 0.45 and q.distance_to(cook.place) < REACH - 0.15:
		return Vector3(q.x, t.top, q.y)
	return Vector3(p.x, Clearing.high(p), p.y)


## where it lands when it is thrown now
func _aim_throw(held: Item) -> void:
	job = "throw"
	sure = false
	_in = false
	var friend := _friend(TOSS)
	if friend:
		sure = true
		_to = friend.head + Vector3.DOWN * 0.30
		return
	var a := cook.camera.project_ray_origin(at)
	var n := cook.camera.project_ray_normal(at)
	var hit := _space().intersect_ray(PhysicsRayQueryParameters3D.create(a, a + n * TOSS, SEE, _own()))
	_to = hit.position if hit else a + n * TOSS * 0.7
	var far := a.distance_to(_to)
	var near := 0.30
	for v in cook.kitchen.items if not held.card.has("two") else []:      # a cook's aim: near enough at a pot is into the pot
		if v != held and v != second() and v.is_vessel() and v.round_part() > held.round_part() * 1.1 and v.holders.is_empty() and v.inside == null:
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

## the throwing button: the arm goes back, with whatever you have. Empty hands shove who stands before you
func _wind_up() -> void:
	if state == FREE:
		_hit = _find()
		if _friend(ARM):
			_shove()
	elif hand().held is Haul:                                 # nobody throws an oven
		(hand().held as Haul).no()
	elif state in [CARRY, OUT] and hand().held:              # a job one only aims at is never asked whether it is busy: many say yes, or finish what was never begun
		_job = null
		_moved = 0.0
		_go(HURL)


func _throw() -> void:
	var h := hand()
	var it := h.held
	var from := it.global_position
	var d := _to - from
	var flat := Vector2(d.x, d.z).length()
	var far := clampf(9.0 / (0.35 + it.mass), 2.2, TOSS)      # nobody throws a full pot over the road
	if flat > far:
		d = Vector3(d.x * far / flat, d.y if d.y < 0.0 else d.y * far / flat, d.z * far / flat)
		flat = far
	var t := clampf(flat / 8.5, 0.24, 1.1) + maxf(0.0, d.y) * 0.15
	if _in:
		t = maxf(t * 1.3, 0.60)
	var v := (d / t + Vector3.UP * 4.9 * t) * (1.0 + it.linear_damp * t * 0.5)
	var side := cook.facing().x
	_with_it = it.cargo + it.train
	_let_go_left()
	cook.kitchen.toss(h, v, (-side * 7.0 + cook.facing().z * 2.0) * (0.3 if _in else 1.0))
	h.squeeze = 0.0
	_threw = it
	_threw_t = 0.0
	_threw_up = v.y > Vector2(v.x, v.z).length() * 1.7
	_fling = 0.24
	done["throw"] = true
	done["hurl"] = done.has("hurl") or state == HURL
	_go(FREE)


func _shove() -> void:
	if _again > 0.0 or _mate == null:
		return
	_again = 0.45
	_fling = 0.24
	var d := Vector2(_mate.head.x - cook.head.x, _mate.head.z - cook.head.z)
	cook.kitchen.shove(_mate, d.normalized() * Stride.SHOVE)
	_r.turn_to()


## something flies by: an empty hand catches it. With both hands full it hits you
func _flying() -> void:
	if state != FREE and state != CARRY or cook._sits > 0.0:
		return
	if is_instance_valid(_threw) and not _threw.holders.is_empty():      # somebody has it: what comes back now comes from them
		_threw = null
		_with_it = []
	var some := cook.kitchen.items if cook.kitchen.cooks.size() > 1 else cook.kitchen.moving_ones()      # what a friend threw isn't moved by the physics here
	for it in some:
		if it.shelved or it.sleeping or not it.holders.is_empty() or it.inside or it.carrier or it.homes_by > Time.get_ticks_msec() or _threw_t < (0.45 if _threw_up else 3.0) and (it == _threw or it in _with_it):
			continue                                         # what you threw away and bounces back from the cart doesn't end in your hand again
		var v := it.pace()
		if Vector2(v.x, v.z).length() < 1.8 or it.card.has("dips") and cook.kitchen.vessel_at(it.global_position, it):      # a ladle that got a knock stays in its pot
			continue
		var d := it.global_position - cook.head
		if (state == FREE or one_free() and not it.card.has("two")) and it.mass < 5.0:      # nobody catches the old carp, it only hits you
			d += Vector3.UP * 0.30 + cook.facing().z * 0.30
			if d.length() < CATCH and v.x * d.x + v.z * d.z < 0.0:
				if state == CARRY:
					_lead_with(1 - lead)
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
				_threw_up = false
				cook.kitchen.shove(cook, Vector2(v.x, v.z).limit_length(6.0) * clampf(it.mass, 0.15, 0.6))
			return


# ---------------------------------------------------------------- taking

## a friend should look at this: my sign on it, and an empty hand points there
func _show() -> void:
	var s := Showing.at(cook.kitchen)
	if s == null:
		return
	s.press()
	if s.all.has(cook.peer) and s.all[cook.peer].t == 0.0:
		done.show = true
		_points = POINTS
		_points_at = s.place(s.all[cook.peer])


const POINTS := 0.55             # seconds
var shows := false               # the button for that, set by whoever reads the buttons
var _points := 0.0
var _points_at := Vector3.ZERO


func _idle(dt: float) -> void:
	var h := hand()
	h.squeeze = 0.0
	h.push = 0.0
	var near := cook.kitchen.by_work(cook.place, 0.8) and cook.pitch < 0.1
	_ready = move_toward(_ready, 1.0 if near else 0.0, dt * 4.0)
	var rest := _clear_of(dt, h, _tucked(h, cook.rest_place(0, smoothstep(0.0, 1.0, _ready)), _ready))
	var f := cook.global_frame().affine_inverse()
	var lure := Transform3D()
	_lure_age += dt
	if over and job == "take" and hover and not over.card.has("left"):      # that one the other hand takes
		if h.reach_to != over or _lure_age > 0.25:               # not every frame anew: a phone would feel it
			_lure_age = 0.0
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
	elif _points > 0.0:
		_points -= dt
		var z := (cook.head - _points_at).normalized()
		var x := Vector3.UP.cross(z).normalized()
		if x.is_normalized():
			h.mood = "press"
			h.reach_to = null
			goal = f * Transform3D(Basis(x, z.cross(x), z), cook.head - z * 0.52 + cook.facing() * Vector3(0.13, -0.15, 0))
			time = 0.14
	_r.follow(Transform3D(_lure.x.basis * goal.basis, goal.origin + _lure.x.origin), _soon(h, time), dt)
	h.aim = _swing(cook.global_frame() * _r.x, 1.0)
	h.aim = _kept_out(dt, h, h.aim)                          # also while it leans towards what you point at: it leans past the post, not through it


## A hand that hangs down comes into the picture when you look down, and would first show its fingertips alone at the lower edge,
## as if something had been lost there. So it hangs a bit further back until you would see it down to the wrist
func _tucked(h: Hand, t: Transform3D, ready: float) -> Transform3D:
	if ready > 0.0 or cook.on_log or cook.sits.is_valid() or h.number == 1 and cook.burden != null:
		_tuck[h.number] = false
		return t
	var eye := cook.camera.global_transform.affine_inverse()
	var low := -tan(deg_to_rad(cook.camera.fov) * 0.5)
	var tip := eye * (t * Vector3(0, 0, -0.12))
	var wrist := eye * (t * Vector3(0, 0, 0.05))
	var on := func(p: Vector3) -> float: return p.y / -p.z - low if p.z < -0.05 else -1.0       # so far above the lower edge
	if on.call(tip) > -0.06 and on.call(wrist) < (0.05 if _tuck[h.number] else 0.0):
		_tuck[h.number] = true
	else:
		_tuck[h.number] = false
	if not _tuck[h.number]:
		return t
	var f := cook.facing()                                   # the shoulder stays where it is: the hand turns along with the arm, as when you lean
	return Transform3D(f * Basis(Vector3.RIGHT, -TUCK.z * Cook.ALONG_ARM) * f.inverse() * t.basis, t.origin + f * TUCK)


func _choose_grip(h: Hand, it: Item) -> void:
	var inv := it.global_transform.affine_inverse()
	if not it.card.has("two"):
		var hand_at := _comes_to(h, it)
		h.grip = inv * hand_at[0]
		h.use = hand_at[1]
		return
	var both_ := _both_come_to(it)
	for o in cook.hands:
		o.grip = inv * both_[o.number][0]
		o.use = both_[o.number][1]
	_as_if = both_[2]


## How a hand takes this from where you stand: [its place in the world, how it holds the thing from then on]. It goes there the short way and closes on the
## near side, turned as an arm is turned. If the thing lies wrong for that, its handle behind it or its blade towards you, then the thing turns into the
## hand while that lifts it. The hand never goes round the thing.
func _comes_to(h: Hand, it: Item, t := it.global_transform, near := _spot) -> Array:
	var mid := t * it.shapes_middle()
	var arm := _arm(mid, h.side)
	var to := Vector3(arm.x, 0, arm.z).normalized()
	if near == Vector3.INF:
		near = mid
	var g := it.easy_grip(h.side, t.affine_inverse() * near, t.basis.inverse() * arm, t)
	var win := t * g
	var least := _awkward(win, h.side, mid, arm)
	if least > 0.0:                                            # perhaps by its other handle, or the near rim
		var g2 := it.easy_grip(h.side, t.affine_inverse() * (mid + to * it.wide()), t.basis.inverse() * arm, t)
		var cost := _awkward(t * g2, h.side, mid, arm)
		if cost < least - 0.05:
			g = g2
			win = t * g
			least = cost
	for i in 4:                                                # or turned as you carry it: round its handle, where that is within easy reach, or else round its middle
		if least < 0.25:
			break
		var b := _lies(it, g, h.side, mid, true)
		var on := it.shapes_middle() if i % 2 else g * Hand.PALM
		var as_ := Transform3D(b, t * on - b * on)
		var g2 := it.easy_grip(h.side, as_.affine_inverse() * (near if i % 2 else t * on), b.inverse() * arm, as_)
		var there := as_ * g2
		if i % 2:
			var far := Vector3(there.origin.x - mid.x, 0, there.origin.z - mid.z)
			there.origin -= far - far.limit_length(0.26)          # the end of something long comes to you, you don't step back for it
			there.origin += _onto(it, t, there * Hand.PALM)           # and the hand closes on it, not on the air beside it
		var cost := _awkward(there, h.side, mid, arm) + (0.15 if i % 2 else 0.05)
		if cost < least:
			g = g2
			win = there
			least = cost
	var ready := _held_ready(it, g, h.side)
	var on_it := Grips.handle(it.card, t.affine_inverse() * win * Hand.PALM) if _well else {}
	if on_it.has("cup") and t.basis.y.y > 0.8:                 # no fist gets round a glass down there: by its rim, and it turns into the fist on the way up
		var high := float(it.card.solid[0].wall[-1][1]) if it.card.solid[0].has("wall") else float(it.card.grips[0].y) * 1.5
		win = t * Grips._place({rim = on_it.r, y = high - 0.015}, h.side, t.affine_inverse() * near, t.basis.inverse() * arm)
	if _well and (on_it.is_empty() or on_it.has("cup")):      # down into a pot the fingers point down: about where it touches the thing
		var flat := Vector3(win.basis.z.x, 0, win.basis.z.z)
		var tips := win * Vector3(0, -0.018, -0.055)
		var side := flat.cross(Vector3.UP).normalized()
		var was := win
		var up := atan2(win.basis.z.y, flat.length())
		while up < 1.25 and flat.length() > 0.2 and _steep(win * Hand.WRIST) > 0.52:      # no more than it must
			up += 0.05
			var b := Basis(side, up - atan2(was.basis.z.y, flat.length()))
			win = Transform3D(b * was.basis, tips + b * (was.origin - tips))
	return [win, ready]


# ---------------------------------------------------------------- out of a pot

var _well: Item                  # what I take lies down in this one: in over its rim, and straight up out of it again
var _from_well := Vector3.ZERO   # where it lay, seen from that


## the pot, bowl or pan whose wall stands round this, or null
func _well_of(it: Item) -> Item:
	var win: Item = null
	var high := -INF
	for o in cook.kitchen.items:
		if o != it and o.card.has("solid") and o.card.solid[0].has("wall") and o.global_position.distance_squared_to(it.global_position) < 0.5 and o.is_vessel() and (it.inside == o or cook.kitchen._lies_in(o, it)):
			var rim := cook.kitchen.rim_of(o)
			if rim > high and rim > it.global_position.y + 0.02:
				high = rim
				win = o
	return win


## how steep an arm has to be that comes over the rim of the pot to this wrist, radians
func _steep(wrist: Vector3) -> float:
	var off := wrist - _well.global_position
	var wide := _well.round_part()
	var out := wide * 2.0                                     # so far to the rim on my side, straight to me or out to where the elbow is
	for from: Vector3 in [cook.head, cook.shoulder(hand().side) + cook.facing() * Vector3(hand().side * 0.3, 0, 0)]:
		var to := from - wrist
		var way := Vector2(to.x, to.z).normalized()
		var along := Vector2(off.x, off.z).dot(way)
		out = minf(out, sqrt(maxf(0.0, wide * wide - Vector2(off.x, off.z).length_squared() + along * along)) - along)
	out = maxf(0.02, out)
	return minf(atan2(cook.kitchen.rim_of(_well) - wrist.y + 0.05, out), 1.40)


## straight up first, until all of it is over the rim
func _up_and_out(goal: Transform3D) -> Transform3D:
	var it := hand().held
	if _well == null:
		return goal
	if not is_instance_valid(_well) or it == null or _well == it or _t > 0.6:
		_well = null
		return goal
	var box := it.skin.mesh.get_aabb() if it.skin.mesh else AABB()
	var low := INF
	for i in 8:
		low = minf(low, (it.global_transform * box.get_endpoint(i)).y)
	var rim := cook.kitchen.rim_of(_well)
	if low > rim + 0.005:
		_well = null
		_r.turn_to()
		return goal
	var room := maxf(0.0, float(_well.card.solid[0].wall[-1][0]) - it.round_part() - 0.01)      # one that lies at the wall comes up clear of the rim
	var p := _well.global_transform * (Vector3(_from_well.x, 0, _from_well.z).limit_length(room) + Vector3(0, _from_well.y, 0))
	return Transform3D(goal.basis, Vector3(p.x, rim + 0.05 + it.global_position.y - low, p.z))


## How a hand with this side has the thing once it carries it, if it has it about by `g`. How the thing hangs then depends on the hand and the other
## way round, so both ways to hold a stick are tried to the end, or the fist finds out in the air that it wants to turn round
func _held_ready(it: Item, g: Transform3D, side: float) -> Transform3D:
	var p := cook.head + cook.facing() * Vector3(0.22 * side, -0.38, -0.40)
	var arm := _arm(p, side)
	var inv := _lies(it, g, side, p, false).inverse()
	var on := it.use_grip(side, g, inv * arm)
	if it.card.has("left"):
		return on
	var win := on
	var least := INF
	for one: float in [1.0, -1.0]:
		var so := inv
		var way := Grips.thumbed(it.card, on, side, so * arm, so * Vector3.UP, one)
		if way.is_empty():
			break
		for i in 2:
			so = _lies(it, way[0], side, p, false).inverse()
			way = Grips.thumbed(it.card, way[0], side, so * arm, so * Vector3.UP, one)
		var cost := cook.hands[0 if side > 0.0 else 1].ease(p + arm.normalized() * 0.07, so.inverse() * way[1], way[2])
		if cost < least:
			least = cost
			win = way[0]
	return win


## from this place in the world the way to where it touches the thing, lying as `t`
static func _onto(it: Item, t: Transform3D, from: Vector3) -> Vector3:
	var inv := t.affine_inverse()
	var p := inv * from
	for i in 4:
		var d := ShapeMath.distance(it.shapes(), p) - 0.025
		if d < 0.005 or d > 0.5:
			break
		var up := Vector3(ShapeMath.distance(it.shapes(), p + Vector3(0.002, 0, 0)), ShapeMath.distance(it.shapes(), p + Vector3(0, 0.002, 0)), ShapeMath.distance(it.shapes(), p + Vector3(0, 0, 0.002))) - Vector3.ONE * (d + 0.025)
		p -= up.normalized() * d
	return t * p - from


## The same for both hands: [the right one's, the left one's, how the thing lies for that]. One comes from each side, and something long that points away
## from you turns until it is square to you
func _both_come_to(it: Item) -> Array:
	var t := it.global_transform
	var mid := t * it.shapes_middle()
	var across := cook.facing().x
	var win := []
	var least := INF
	var turns := range(8).map(func(i: int) -> float: return (1 if i % 2 else -1) * ceilf(i * 0.5) * PI / 4.0)      # the smallest first
	var dear := 0.12
	if it.card.grips.any(func(g: Dictionary) -> bool: return g.has("edge")):      # a board or a tray: straight before you or as it lies, never by its corners
		var x := t.basis.inverse() * across
		var off := wrapf(atan2(-x.z, x.x), -PI / 4.0, PI / 4.0)
		var quarter := PI / 2.0 * (1.0 if off > 0.0 else -1.0)
		turns = [0.0, off, off - quarter, off + quarter]
		dear = 0.6
	for turn: float in turns:
		var b := Basis(Vector3.UP, turn) * t.basis
		var as_ := Transform3D(b, mid - b * it.shapes_middle())
		var got := []
		var cost := dear * absf(turn)
		for h in cook.hands:
			var arm := _arm(mid + across * h.side * minf(it.wide(), 0.25), h.side)
			var g := it.easy_grip(h.side, it.shapes_middle() + as_.basis.inverse() * across * h.side * it.wide(), b.inverse() * arm, as_)
			cost += _awkward(as_ * g, h.side, mid, arm)
			got.append(g)
		var line: Vector3 = b * (got[0].origin - got[1].origin)
		cost += 4.0 * maxf(0.0, 0.10 - line.length()) / 0.10 + 2.0 * maxf(0.0, 0.5 - line.normalized().dot(across))
		if cost < least - 0.02:
			least = cost
			win = [[as_ * got[0], got[0]], [as_ * got[1], got[1]], as_]
		if least < 0.25:
			break
	return win


var _as_if := Transform3D()


## How awkward it is to take hold there, 0: anybody would. `mid`: the middle of the thing, `arm`: from there to the shoulder
static func _awkward(at_: Transform3D, side: float, mid: Vector3, arm: Vector3) -> float:
	var to := Vector3(arm.x, 0, arm.z).normalized()
	var back := (at_ * Hand.PALM - mid).dot(-to)              # behind the thing, seen from you
	var over_ := -at_.basis.y.dot(Vector3.UP.cross(to)) * side      # the thumb turned down and the palm outwards
	return maxf(0.0, at_.basis.z.angle_to(arm) - 0.70) / 0.5 + 2.0 * maxf(0.0, over_ - 0.45) + 2.0 * maxf(0.0, -at_.basis.y.dot(to) - 0.25) + maxf(0.0, back - 0.020) / 0.06


const TUCK := Vector3(0, -0.06, 0.24)
var _tuck := [false, false]


## from a place back to the shoulder
func _arm(p: Vector3, side: float) -> Vector3:
	var a := cook.shoulder(side) - p
	if _well and state != CARRY:
		var flat := Vector2(a.x, a.z).length()
		a.y = maxf(a.y, flat * tan(_steep(p)))
	var close := 1.0 - smoothstep(0.22, 0.60, Vector2(cook.head.x - p.x, cook.head.z - p.z).length())
	return a + cook.facing() * Vector3(side * lerpf(0.08, 0.35, close), 0, 0.12)


## Each hand has a button of its own (`sides`). The right one's does whatever fits here, like the only button of a mouse, so that nobody needs the other one.
## The left one's is for the left hand alone: it takes, and puts down again. False: that is done with this press, or there is nothing to do for it
func _by_side() -> bool:
	if not sides or side < 0 or _touched:
		return true
	if state == FREE:
		if side == 1 and job in ["take", "fill"] and over and not over.card.has("two"):      # "fill": a crate, held it would be a whole basket
			_lead_with(1)
		return true
	if second():
		_lead_with(side)
		_alone = side == 1
		_see()
		_alone = false
		return true
	if side == 0 or hand().number == 1 or other().held:        # it is the hand that has something, or both have the same thing
		return true
	var it := _for_left()
	if it:
		_moved = 0.0
		_take_too(it)
	return false


## what the empty left hand would take here, whatever the right one could do with it
func _for_left() -> Item:
	if job == "take":
		return over
	if _hit.is_empty():
		return null
	var it: Item = _hit.collider.gives(_hit.position) if _hit.collider is Pantry.Crate else _hit.collider as Item
	if it == null or not _could_take(it):
		it = _find_small()
	if it == null and over and over.global_position.distance_to(_hit.position) < 0.15:      # a job helps to find what it is for: a piece beside the point
		it = over
	return it if it and _could_take(it) else null


## the button comes up, and nothing is put down because of that
func keep() -> void:
	if state == OUT:
		_go(CARRY)


func _begin() -> void:
	_moved = 0.0
	if _touched:
		_touched.pressed()
	elif _job:
		_start_job()
	elif job == "shove":
		_shove()
	elif job == "take":
		_start_take(over)


## one thing in a hand already: the free one takes this. If the two belong together, what pours comes into the right hand and what is filled into the left
func _take_too(it: Item) -> void:
	var has := hand().held
	var n := 1 - lead
	if it.card.has("left") or has.card.has("left"):          # the tray is always in the left one
		n = 1 if it.card.has("left") else 0
	elif _fills(it, has):
		n = 0
	elif _fills(has, it):
		n = 1
	if cook.hands[n].held:
		_pass()
	_lead_with(n)
	_start_take(it)


## is this one there to fill that one? Also when it is empty right now
func _fills(a: Item, b: Item) -> bool:
	return jobs.any(func(j: HandJob) -> bool: return j.into(a, b, true))


func _start_take(it: Item) -> void:
	empty.leaves(it)
	if it.inside and SideTray.is_one(it.inside):
		tray.took(it)
	over = it
	if it.card.has("left"):
		_lead_with(1)
	it.remove_meta("aside")
	_spot = it.global_position if _spot == Vector3.INF else _spot
	_pick_spot = _spot
	_well = null if it.card.has("two") or it.card.has("left") else _well_of(it)
	_choose_grip(hand(), it)
	if _well:
		if (it.global_transform * hand().grip).origin.y > cook.kitchen.rim_of(_well) + 0.03:      # a handle that looks out of it
			_well = null
		else:
			_from_well = _well.global_transform.affine_inverse() * it.global_position
	_fresh = true
	_go(TAKING)
	_long = clampf(0.11 + hand().aim.origin.distance_to(it.global_transform * hand().grip.origin) * 0.34, 0.15, 0.30)
	if it.card.has("two"):
		var o := other()
		o.reach_to = it
		_long = maxf(_long, 0.26)
	_long *= tray.haste()
	if _well:
		_long = clampf(_long + 0.10, 0.34, 0.40)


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
	var to := it.global_transform * h.grip
	if is_instance_valid(_well):                              # over the rim, and then down
		to.origin.y += maxf(0.0, cook.kitchen.rim_of(_well) + 0.09 - to.origin.y) * (1.0 - smoothstep(0.5, 1.0, _t / _long))
	_r.reach(f.affine_inverse() * to, _long - _t + dt, dt)
	h.aim = _pushed(dt, h, _swing(f * _r.x, h.side), 1.0 - smoothstep(0.6, 1.0, _t / _long))
	if _t < _long:
		return
	h.aim = it.global_transform * h.grip
	var turns := h.use
	var secs := lerpf(0.12, 0.26, minf(1.0, h.grip.basis.get_rotation_quaternion().angle_to(turns.basis.get_rotation_quaternion()) / PI))
	cook.kitchen.grab(h, it, h.grip)
	if h.held != it:
		_go(FREE)
		return
	_was_held[lead] = it                                      # from here on the hand leads, and the thing turns into it
	_rests[lead].fresh = true
	_felt = 0.0
	_on_top = it.card.has("two")
	if _on_top:
		var o := other()
		var too := o.use
		o.aim = it.global_transform * o.grip
		cook.kitchen.grab(o, it, o.grip)
		cook.kitchen.shift(o, too, secs, true)
		_was_held[1 - lead] = it
		_r.set_to(f.affine_inverse() * _as_if)
	elif it.card.has("left"):                                 # it stays level, and the hand goes under it
		_r.set_to(f.affine_inverse() * it.global_transform)
		secs = 0.30
	else:
		_r.set_to(f.affine_inverse() * (h.aim * turns.affine_inverse()))
	cook.kitchen.shift(h, turns, secs, not it.card.has("left"))
	_place_for = Vector3.INF
	_foot = {}
	_dwell = 0.0
	done.take = true
	if tray.pot:                                             # off the tray and straight into the pot
		_place = tray.place_in()
		_start_put()
		_long *= tray.haste()
		return
	if is_instance_valid(_dish) and other().held == _dish:    # and straight onto the plate
		var out := (_dish.global_position - cook.head) * Vector3(1, 0, 1)
		_bed = Plates.place_on(_dish, it, _dish.global_basis.inverse() * _turned(_dish.global_position, true), _dish.global_position + out.normalized() * (0.0 if it is Shavings else 0.03))      # shaved meat is heaped in the middle
		_place = _dish.global_transform * _bed
		_start_put()
		_lays = true
		_long *= lerpf(1.0, 0.7, clampf((_dished.get("n", 1) - 1) / 4.0, 0.0, 1.0))
		return
	_go(OUT if grip else CARRY)


# ---------------------------------------------------------------- two hands, two things

func _lead_with(n: int) -> void:
	if lead == n:
		return
	lead = n
	_on_top = hand().held == null                              # what waited in that hand it has the way it is carried
	_l_does = ""
	_r.turn_to()
	_l.turn_to()


## the other hand leads now. With only one thing in your hands, it goes over into the other one
func _swap() -> void:
	if state != CARRY:
		return
	if second() and sides:                                   # they change places: each hand has its own button
		if hand().held.card.has("left") or second().card.has("left"):
			return
		_pass()
		_go(CARRY)
	elif second():
		_lead_with(1 - lead)
		_go(CARRY)
		Sfx.play("grab", hand().held.global_position, 0.25, 1.25)
		Sfx.buzz(10)
	elif one_free() and not hand().held.card.has("left"):
		_pass()
		_lead_with(1 - lead)
		_go(CARRY)


## what the leading hand has goes over into the other one, and what that one has comes back. The things cross in front of you, the hands meet them
func _pass() -> void:
	var a := hand()
	var b := other()
	var it := a.held
	var back := b.held
	var from := a.aim
	var starts := {}
	for h: Array in [[b, it, a.use]] + ([[a, back, b.use]] if back else []):
		var to: Hand = h[0]
		var o: Item = h[1]
		var was: Transform3D = h[2]
		var p := o.global_position
		var as_ := _lies(o, was, to.side, p, false)
		var g := _held_ready(o, o.easy_grip(to.side, was.origin, as_.inverse() * _arm(p, to.side), Transform3D(as_, p)), to.side)
		var hand_at := (_lies(o, g, to.side, p, false) * g.basis).orthonormalized()      # as this hand is going to carry it
		var meets := Transform3D(hand_at, to.aim.origin.lerp(o.global_transform * was.origin, 0.5))      # they meet half-way, and it turns into the hand that takes it
		to.catch_in = 0.22
		cook.kitchen.grab(to, o, o.global_transform.affine_inverse() * meets)
		cook.kitchen.shift(to, g, 0.22, true)
		starts[to.number] = meets * g.affine_inverse()
	if back == null:
		cook.kitchen.release(a)
	_ways.reverse()
	_rests.reverse()
	_was_held.reverse()
	for n: int in starts:
		_ways[n].set_to(cook.global_frame().affine_inverse() * starts[n])
	if back == null:
		_ways[a.number].set_to(cook.global_frame().affine_inverse() * from)


## what you hold can be poured into what the other hand holds, or the other way round: [the job, the hand that pours]
func _pair() -> Array:
	if second() == null or hand().held == null:
		return []
	for n in 2:
		for j in jobs:
			if j.into(cook.hands[n].held, cook.hands[1 - n].held, false):
				return [j, n]
	return []


## the left hand holds it still in front of you, and the right one pours
func _start_pair(p: Array) -> void:
	if p[1] != 0:
		_lead_with(p[1])
		_pass()
	_lead_with(0)
	_job = p[0]
	over = second()
	job = _job.title()
	var front := cook.head + cook.facing() * Vector3(-0.05, 0, -0.50)
	var top := cook.kitchen.top_at(Vector2(front.x, front.z)) if cook.kitchen.table_gap(Vector2(front.x, front.z)) < 0.12 else 0.92
	front.y = top + 0.07 + _under(front, over, top)
	_meet = Transform3D(_turned(front, false, other()), front)
	_spot = front
	_bare = false
	_moved = 0.0
	_job.begin(over, front)
	_go(WORK)


## the other hand holds it where it is worked on
func met() -> bool:
	return _meet == null or second() == null or second().global_position.distance_to((_meet as Transform3D).origin) < 0.015


## Things are picked up and put down with the hand on top and a straight arm. In between they are held the way they are used
func _match_grip() -> void:
	var it := hand().held
	hand().well = _well if is_instance_valid(_well) else null
	if it and hand().turning():
		return
	var top := it == null or state == PUTTING or state == OUT and job in ["put", "drop", "cover"] and not (_fresh and _moved < 0.07)
	if top == _on_top:
		return
	if top and state == OUT and _t <= 0.25 and job == "put" and second() and _pair():      # it may be poured into the other one in a moment: turned over for the table and back again, a ladle would empty itself on the way
		return
	if it and not it.card.has("two") and state == WORK and (_job.pace() <= 0.0 or _job.as_taken()):      # just taken and at once at work, like a pan that is tossed: it has to be exactly where the job says, so it turns in the hand afterwards
		return
	_on_top = top
	if it and it.card.has("left"):                             # the hand stays under it until it goes down, see _start_put
		return
	if it and not it.card.has("two"):
		var h := hand()
		if top:
			var at := Transform3D(_turned(_spot if _spot != Vector3.INF else it.global_position, true), it.global_position)
			if job == "put" and _spot != Vector3.INF:
				_find_place()
				if _place_ok:                                       # it may lie its own way there, like a ladle on the rest
					at = Transform3D(_place.basis, at.origin)
			_turns_in_hand(h, _from_top(h, at), 0.26)
		else:
			_turns_in_hand(h, _held_ready(it, h.use, h.side), 0.30)
	elif it and not top:
		var b := _turned(it.global_position, false)
		for h in cook.hands:
			if h.held == it:
				cook.kitchen.shift(h, it.use_grip(h.side, h.use, b.inverse() * _arm(it.global_position, h.side)), 0.36)
	elif it:
		_grip_from_top(_place if state == PUTTING else it.global_transform, 0.30)


## From now on this hand has its thing in another way: the hand goes where it would be then, the short way, and the thing turns in it meanwhile
func _turns_in_hand(h: Hand, use: Transform3D, secs: float) -> void:
	if use.is_equal_approx(h.use):
		return
	h.aim = h.shown
	_ways[h.number].moved_to(cook.global_frame().affine_inverse() * h.shown * use.affine_inverse())
	cook.kitchen.shift(h, use, secs, true)


## What this hand has isn't held as it was any more, see Hand.holds_old: a fist goes round its new handle, and it turns into that. While a job has
## the thing it sees to this by itself, and on its way down the hand lets go of it anyway
func holds_anew(h: Hand) -> void:
	var it := h.held
	if it == null or it.card.has("two") or it.card.has("left") or it.holders.size() > 1 or h == hand() and (_on_top or state in [WORK, PUTTING]) or not h.holds_old():
		return
	var g := h.use
	if Grips.handle(it.card, g * Fingers.hollow(0.013)).is_empty():      # it is flat again: by its edge
		g = it.easy_grip(h.side, g.origin, it.global_basis.inverse() * _arm(it.global_position, h.side))
	_turns_in_hand(h, _held_ready(it, g, h.side), 0.30)


func _grip_from_top(at: Transform3D, secs: float) -> void:
	for h in cook.hands:
		if h.held == hand().held:
			cook.kitchen.shift(h, _from_top(h, at), secs)


## how this hand has it when it lies like this, or is about to
func _from_top(h: Hand, at: Transform3D) -> Transform3D:
	var it := h.held
	var near := it.shapes_middle() if it.card.has("palm") else laying.side_of(it, h.side, at.basis) if state == PUTTING and laying.turns_in_hands(it) else h.use.origin
	var arm := at.basis.inverse() * _arm(at.origin, h.side)
	var g := it.easy_grip(h.side, near, arm, at)
	if Grips.handle(it.card, g * Fingers.hollow(0.013)) and not it.card.has("two") and g.basis.x.dot(h.use.basis.x) < -0.3:       # not with the thumb at the other end, if it can be helped
		var g2 := Grips.easy(it.card, h.side, near, arm, at.basis.inverse() * Vector3.UP, -h.use.basis.x * h.side)
		if _awkward(at * g2, h.side, at * it.shapes_middle(), _arm(at.origin, h.side)) < 0.6:
			return g2
	return g


# ---------------------------------------------------------------- in the hand

## how it lies in the hand here: turned so that the wrist points along your arm
func _turned(p: Vector3, flat: bool, h := hand()) -> Basis:
	return _lies(h.held, h.use, h.side, p, flat, state == POUR and h == hand())


## the same for a hand with this side that has it by `g`, or is going to
func _lies(it: Item, g: Transform3D, side: float, p: Vector3, flat: bool, level := false) -> Basis:
	if it.card.has("left"):
		return SideTray.lies(g, cook.facing() if flat else Basis(Vector3.UP, tray.yaw))
	var deg: Vector3 = it.card.get("lay" if flat else "carry", Vector3.ZERO)
	if side < 0.0 and not flat:                              # the left hand is the right one in a mirror
		deg *= Vector3(1, -1, -1)
	if level or cook.kitchen.ask("pours", it):               # with something liquid in it, it stays level, and until it is put upright again
		deg = Vector3.ZERO
	var own := Basis.from_euler(deg * PI / 180.0)
	if it.card.has("two"):                                   # held with both hands it stays square to you
		if not flat and laying.turns_in_hands(it):             # or as you have turned it: the hands go round it
			return laying.carried(own)
		var line := own * (g.origin - other().use.origin)
		var across := cook.facing().x
		return Basis(Vector3.UP, atan2(across.x, across.z) - atan2(line.x, line.z)) * own
	var ahead := Grips.ahead(it.card, g, own, side, flat)
	if not is_nan(ahead):
		return Basis(Vector3.UP, cook.yaw + ahead) * own
	if it.card.has("points"):
		var way := float(it.card.points)
		if side < 0.0:                                       # its handle to the left instead of to the right
			var bar := Grips.handle(it.card, g * Fingers.hollow(0.013))
			var out := own * ((bar.bar + bar.to as Vector3) * 0.5 if bar else g.origin)
			way = -way - 2.0 * atan2(out.x, out.z)
		return Basis(Vector3.UP, cook.yaw + way) * own
	var arm := _arm(p, side)
	var wrist := own * g.basis.z
	if Vector2(wrist.x, wrist.z).length() > 0.2:
		own = Basis(Vector3.UP, atan2(arm.x, arm.z) - atan2(wrist.x, wrist.z)) * own
	if not flat and it.card.has("palm"):                     # the hand turns over, so you see what you have
		own = Basis((own * g.basis.z).normalized(), deg_to_rad(float(it.card.palm)) * side) * own
	return own


## the quiet place low in the picture where a thing waits until you use it
func _in_hand(dt: float, h: Hand) -> Transform3D:
	var it := h.held
	if it is RoofPart and it.hoop():                          # taller than you are
		var on_way: Transform3D = it.carried(cook, hand(), dt if h == hand() else 0.0)
		return it.off_eyes(cook, on_way, _clear_of(dt, h, on_way))
	if it is FireLoad:                                        # a stack of stones, or an armful of wood: always upright
		return _clear_of(dt, h, it.carried(cook, h.side))
	var k := _rests[h.number]
	var v := cook.facing() * Basis(Vector3.RIGHT, cook.pitch * 0.72)
	var w := it.wide()
	var spot := Vector3(0.20 + w * 0.25, -0.235, -0.47 - w * 0.35)
	if second() and h != hand():                             # the one that waits is a little lower and further out
		spot += Vector3(0.025, -0.030, 0.015)
	if it.card.has("two"):
		spot = it.card.get("spot", Vector3(0.0, -0.38, -0.60)) + laying.makes_way()
		if it.has_meta("aside"):                             # just lifted off some food: beside you, until you walk away with it
			spot = Vector3(0.42, -0.42, -0.46)
			if cook.position.distance_to(it.get_meta("aside")) > 0.35:
				it.remove_meta("aside")
	elif it is Dough and it.limp():
		spot = Vector3(0.12, -0.16, -0.52)
	elif it.has_method("drops") and it.drops() > 0.0:        # something hangs down from it: higher up, or nobody sees it
		spot = Vector3(0.14, -0.235 + it.drops() * 0.7, -0.56)
	if cook.on_log and not it.card.has("two"):               # not in the lap of whoever sits beside you
		spot.x -= 0.09
	spot.x *= h.side
	var p := cook.head + v * spot
	if it.card.has("left"):
		p = tray.pose().origin
	var b := _turned(p, false, h)
	var above := 1.0 - smoothstep(it.wide(), it.wide() + 0.22 + cook.stride.v.length() * 0.12, cook.kitchen.table_gap(Vector2(p.x, p.z)))
	var top := cook.kitchen.top_at(Vector2(p.x, p.z))
	var under := _under(p, it, top)
	if k.fresh or _t <= dt and h == hand():                  # just taken: no waiting for these
		k.fresh = false
		k.over = Vector2(above, 0.0)
		k.lift = Vector2(under, 0.0)
		k.top = Vector2(top, 0.0)
	k.top = Glide.ease_to(k.top.x, k.top.y, top, 0.25, dt)
	k.over = Glide.ease_to(k.over.x, k.over.y, above, 0.25, dt)
	k.lift = Glide.ease_to(k.lift.x, k.lift.y, under, 0.30, dt)
	for o in cook.kitchen.items:                              # nor in the side of the big pot
		if o.card.has("hangs") and o.card.solid[0].has("wall"):
			var q := p - b * _middle(it, h) - o.global_position
			var by := 1.0 - smoothstep(0.02, 0.24, Vector2(q.x, q.z).length() - o.round_part() - it.round_part())
			p.y = lerpf(p.y, maxf(p.y, cook.kitchen.rim_of(o) + 0.065 + (b * _middle(it, h)).y), by)
	# above the table, not in it
	p.y = lerpf(p.y, maxf(p.y, k.top.x + 0.03 + k.lift.x + (_middle(it, h).y if it.card.has("two") else 0.06)), clampf(k.over.x, 0.0, 1.0))
	if it.kind == "ladle":                                    # its bowl is a long way from the hand, and lower
		var bowl := p - b * _middle(it, h)
		var over_it := 1.0 - smoothstep(0.06, 0.26, cook.kitchen.table_gap(Vector2(bowl.x, bowl.z)))
		p.y += maxf(0.0, k.top.x + 0.03 + it.deep() + _under(bowl, it, top) - bowl.y) * over_it
	if it.kind == "knife":                                    # nor its point in the rim of a pot, or the hand in its handle
		var ends := it.skin.mesh.get_aabb()
		var tip := p + b * (Vector3(0, ends.position.y, ends.position.z) - _middle(it, h))
		var butt := p + b * (Vector3(0, ends.position.y, ends.end.z) - _middle(it, h))
		for o in cook.kitchen.items:
			if o != it and o.is_vessel() and o.holders.is_empty() and o.inside == null and not o.card.has("hangs"):
				var c := Vector2(o.global_position.x, o.global_position.z)
				var near := Geometry2D.get_closest_point_to_segment(c, Vector2(tip.x, tip.z), Vector2(butt.x, butt.z))
				var by := 1.0 - smoothstep(0.03, 0.16, near.distance_to(c) - o.wide())
				p.y += maxf(0.0, cook.kitchen.rim_of(o) + 0.03 - minf(tip.y, butt.y - 0.02)) * by
	# the middle of what you see goes there, not the thing's own zero point
	p -= b * _middle(it, h)
	p.y += tray.lifts(it, Transform3D(b, p), h.use)
	if not it.card.has("two") and not it.card.has("left"):    # a long thing is held at its end: no hand goes back behind the body for that
		var z := cook.facing().z
		p -= z * maxf(0.0, (p + b * h.use.origin - cook.head).dot(z) + 0.30)
	return _clear_of(dt, h, Transform3D(b, p))


# ---------------------------------------------------------------- nothing goes through anything

## Ways to make room, tried one after the other: so much of the way back to the chest, so much higher, so far the long end is put up, so much back beside you.
## The first is how it is carried anyway
const ASIDE: Array[Vector4] = [Vector4(), Vector4(0.35, 0, 0, 0), Vector4(0, 0.16, 0, 0), Vector4(0.65, 0.04, 0, 0), Vector4(0.35, 0.22, 0, 0), Vector4(0, 0.06, 0, 0.22), Vector4(0.25, 0.10, 0.9, 0),
	Vector4(0.55, 0.12, 1.35, 0), Vector4(0.80, 0.22, 1.35, 0), Vector4(0.65, 0.34, 0, 0), Vector4(0, 0.20, 0, 0.36), Vector4(0.95, 0.06, 0, 0)]
const EASE := 0.07               # seconds: it goes over into the other way, it doesn't jump
const NEAR := 0.018              # metres it keeps away

## What a hand carries, or an empty hand, draws back from whatever solid thing you walk past, instead of going through it. `t`: where it would like to be
func _clear_of(dt: float, h: Hand, t: Transform3D) -> Transform3D:
	var k := _rests[h.number]
	var it := h.held
	if it and k.foot.get("of") != it:
		k.foot = {of = it, shapes = _outline(it)}
		k.aside = 0
	var level := it == null or it.card.has("left") or it.card.has("two") and not it.card.has("tips") or it.is_vessel() or not it.cargo.is_empty() or cook.kitchen.ask("pours", it)      # nothing to put up, or it would run out
	var ahead := cook.stride.v * 0.10                        # where you will be when the hand has got there
	var go := Vector3(ahead.x, 0, ahead.y)
	k.since += dt
	var best := k.aside
	var least := _touches(h, _aside(h, t, ASIDE[k.aside]), go)
	if least > 0 or k.aside > 0 and k.since > 0.25:           # it is in something, or it looks now and then whether it may go back
		k.since = 0.0
		var until := ASIDE.size() if least > 0 else 1             # back all the way or not at all: in between it would swing through what it avoids
		for i in until:
			if i == k.aside or level and ASIDE[i].z > 0.0:
				continue
			var n := _touches(h, _aside(h, t, ASIDE[i]), go, 0.05 if i < k.aside and least == 0 else 0.0)      # back only when there is plenty of room, or it would go to and fro
			if n < least or n == 0 and i < best:
				least = n
				best = i
				if n == 0:
					break
	k.hurry = 0.30 if best != k.aside and best > 0 else maxf(0.0, k.hurry - dt)
	k.aside = best
	k.stuck = least
	k.gives = k.gives.lerp(ASIDE[best], 1.0 - exp(-dt / EASE))
	return _aside(h, t, k.gives)


## Ways out, measured like ASIDE: to the chest, straight up, to the chest with the long end up, beside you
const OUT_OF: Array[Vector4] = [Vector4(1.0, 0.05, 0, 0), Vector4(0, 0.40, 0, 0), Vector4(0.85, 0.20, 1.35, 0), Vector4(0.30, 0.10, 0, 0.42)]
const COMES_BACK := 2.2          # of the way in a second
const HOP := 0.11                # metres a hand may go in one picture because of this
const TWIRL := 0.20              # radians it may be tipped up in one picture because of this
const AHEAD := 0.09              # seconds it looks ahead, so that it can go calmly

## The last word, when everything else has moved the hand: whatever you do, it stops at the wall. _clear_of() sees to it that this is rarely needed.
## It sees a wall coming, also when you turn round, and is out of the way by then. Only if that was too late it goes at once
func _kept_out(dt: float, h: Hand, t: Transform3D) -> Transform3D:
	var out := _off_things(dt, h, t)
	return (h.held as RoofPart).off_eyes(cook, t, out) if h.held is RoofPart else out


func _off_things(dt: float, h: Hand, t: Transform3D) -> Transform3D:
	var k := _rests[h.number]
	if h.held and k.foot.get("of") != h.held:
		k.foot = {of = h.held, shapes = _outline(h.held)}
	if h.held and not k.foot.has("skin"):
		k.foot.skin = _skin_of(h.held)
	var now := Engine.get_process_frames()
	if k.seen != now - 1 or k.last != h.held:                  # just taken, or it was at work: it may still be among other things, or in a pot
		k.sure = false
		k.held_in = 0.0
		k.off = Vector4()
		k.late = false
		k.was = Vector3.INF
		if h.held and k.last == h.held and state == CARRY and not _inside(h, h.held.global_transform):      # the work is done and it hangs free: from here on it stays free
			k.sure = true
			k.was = cook.global_frame().affine_inverse() * (h.held.global_transform * h.use.origin)
	k.seen = now
	k.last = h.held
	if not k.sure:
		if not _inside(h, _aside(h, t, k.off)):
			k.sure = true
		else:
			k.held_in += dt
			if k.held_in > (0.35 if h.held else 0.06):                                 # out of there, but calmly
				k.off = _nearer(k.off, _way_out(h, t), 4.0 * dt)
			k.was = Vector3.INF
			return _pushed(dt, h, _aside(h, t, k.off))
	k.push = k.push.move_toward(Vector3.ZERO, dt * 0.5)
	t.origin += cook.global_frame().basis * k.push
	var go := _going()
	var off: Vector4 = _nearer(k.off, OUT_OF[0] * 0.8, 3.0 * dt) if h.wedged > 0.49 else k.off if h.wedged > 0.0 else _nearer(k.off, Vector4(), COMES_BACK * dt)
	if go != Transform3D() and _inside(h, go * _aside(h, t, off)):
		off = k.off
		if _inside(h, go * _aside(h, t, off)):
			off = _nearer(off, _way_out(h, t, go), 7.0 * dt)
	if _inside(h, _aside(h, t, off)):
		if k.off != off and not _inside(h, _aside(h, t, k.off)):
			off = k.off
		else:
			var out := _way_out(h, t)
			for part: float in [0.25, 0.5, 0.75, 1.0]:
				off = k.off.lerp(out, part)
				if part == 1.0 or not _inside(h, _aside(h, t, off)):
					break
	off.z = clampf(off.z, k.off.z - TWIRL, k.off.z + TWIRL)
	k.off = off
	# the last frame's place, seen from you: over a hand's breadth in one picture would be a jump. Better a finger in a post for a fiftieth of a second
	var f := cook.global_frame()
	var at := _aside(h, t, off)
	var on := f.affine_inverse() * (at * h.use.origin if h.held else at.origin)
	var hop := on.distance_to(k.was) if k.was != Vector3.INF else 0.0
	var far := HOP if _t > 0.35 else HOP * 0.4                    # just taken: it has only now come into the fist
	k.late = hop > far and (off != Vector4() or k.late) and k.was.length() < 1.5      # it goes on until the hand has caught up, also when nothing is in the way any more
	if k.late:
		var to := f * k.was.lerp(on, far / hop)
		at.origin += to - (at * h.use.origin if h.held else at.origin)
		on = k.was.lerp(on, far / hop)
	k.was = on
	return at


## Whatever comes next begins where the hand really is: if it had made room for something it would jump back at once
func _from_aside() -> void:
	var h := hand()
	var k := _rests[h.number]
	if k.off == Vector4() or k.seen < Engine.get_process_frames() - 1 or h.aim == null:
		return
	var f := cook.global_frame()
	var t := _swing(f * _r.x, h.side)
	var held := _aside(h, t, k.off)
	if h.held is RoofPart:
		held = (h.held as RoofPart).off_eyes(cook, t, held)
	_r.moved_to(f.affine_inverse() * held * t.affine_inverse() * f * _r.x)
	k.off = Vector4()


## At work it may touch what it works on, and only that. A table's edge, a post or a jug beside it pushes the hand away by as much as it is in there.
## `h`: the hand; `t`: where the thing in it, or the bare hand, would be
func _pushed(dt: float, h: Hand, t: Transform3D, part := 1.0) -> Transform3D:
	if _job and _job.knows_its_way():
		return t
	var k := _rests[h.number]
	var may: Array[RID] = []
	var with: Array = [h.held, hand().held, other().held]
	with.append(over)
	with.append(_vessel)
	with.append(_job.help() if _job else null)
	with.append(h.reach_to)
	with.append(_well)
	for o: Variant in with:                                      # some of it may just have been eaten
		if is_instance_valid(o) and o is Item:
			may.append(o.get_rid())
	var body: Variant = (null if is_instance_valid(over) and over is Food else _begun_at) if state == WORK else _hit.get("collider") if state in [TAKING, PUTTING, STIR] or _posing else null      # a rake goes into the ashes, a saw into the trunk
	if is_instance_valid(body) and body is CollisionObject3D and not String(body.name).begins_with("Solid_"):
		may.append(body.get_rid())
	if h.held and k.foot.get("of") != h.held:
		k.foot = {of = h.held, shapes = _outline(h.held)}
	if h.held and not k.foot.has("skin"):
		k.foot.skin = _skin_of(h.held)
	if _thin == null:
		_thin = _fist_shape()
	var forms: Array = [[_thin, (h.use if h.held else Transform3D()) * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, -0.01, -0.025))]]
	if h.held:
		forms = forms + k.foot.skin
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1 | Item.LAYER
	q.margin = 0.0
	var by := Vector3.ZERO
	for turn in 3:
		var most := Vector3.ZERO
		for s: Array in forms:
			q.shape = s[0]
			q.transform = t * (s[1] as Transform3D)
			q.transform.origin += by
			for i in 4:                                              # who is in the way, and is it one that counts?
				q.exclude = may
				var hit := _space().get_rest_info(q)
				if hit.is_empty():
					break
				var who: Object = instance_from_id(hit.collider_id)
				if who is Item and not _in_the_way(who):
					may.append(hit.rid)
					continue
				var c := _space().collide_shape(q, 8)
				for n in range(0, c.size() - 1, 2):
					var out: Vector3 = c[n + 1] - c[n]
					if out.length_squared() > most.length_squared():
						most = out
				break
		if most.length_squared() < 0.000001:
			break
		by += most * 1.05
	if h.held and state == WORK and by.y > 0.0 and not h.held.is_vessel():      # an edge has to come down on to the board, or it never gets through a loaf
		by.y -= minf(by.y, TOUCHES)
	if h.held and state == WORK:                                 # what stands beside it never pushes it down into the table
		by.y = maxf(by.y, 0.0)
	by = by.limit_length(PUSH)
	var on := cook.global_frame().basis
	var now: Vector3 = on * k.push
	now = now.move_toward(now.lerp(by, 1.0 - exp(-dt * (75.0 if by.length() > now.length() else 9.0))), 3.0 * dt)      # a push, not a jerk: the thing has to stay in the fist
	k.push = on.inverse() * now
	return Transform3D(t.basis, t.origin + now * part)


## Would the hand `h` and what it holds have room, if that were at `t`? What they only touch from above doesn't count
func room_for(h: Hand, t: Transform3D, but: Array) -> bool:
	var may: Array[RID] = []
	for o: Item in [hand().held, other().held] + but:
		if o:
			may.append(o.get_rid())
	if _thin == null:
		_thin = _fist_shape()
	var forms: Array = [[_thin, h.use * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, -0.01, -0.025))]]
	if h.held:
		forms = forms + _skin_of(h.held)
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1 | Item.LAYER
	for s: Array in forms:
		q.shape = s[0]
		q.transform = Transform3D(t.basis, t.origin + Vector3.UP * 0.008) * (s[1] as Transform3D)
		q.exclude = may
		for hit in _space().intersect_shape(q, 8):
			if not hit.collider is Item or _in_the_way(hit.collider):
				return false
	return true


static func _fist_shape() -> CapsuleShape3D:
	var c := CapsuleShape3D.new()
	c.radius = 0.022
	c.height = 0.17
	return c


## food that is worked on, what lies on a board and what is in a pot is for the job to say
func _in_the_way(it: Item) -> bool:
	return not (it is Food or it is Dough or it.card.has("tray") and (state in [WORK, TAKING, PUTTING] or _posing) or it.inside or it.carrier or it.card.get("food", false))


const PUSH := 0.12               # metres at most
const TOUCHES := 0.008             # so far a tool at work may be in what lies under it: metres
var _thin: CapsuleShape3D
var _begun_at: Variant           # the station the work began on


static func _nearer(a: Vector4, b: Vector4, most: float) -> Vector4:
	var far := a.distance_to(b)
	return b if far <= most else a + (b - a) / far * most


## how everything about you will have moved in a moment, if you go on walking and turning as you do
func _going() -> Transform3D:
	var v := cook.stride.v * AHEAD
	var spin := clampf(_spin * AHEAD, -0.7, 0.7)
	if v.length() < 0.004 and absf(spin) < 0.01:
		return Transform3D()
	var on := Vector3(cook.place.x, 0, cook.place.y)
	return Transform3D(Basis(Vector3.UP, spin), on + Vector3(v.x, 0, v.y) - Basis(Vector3.UP, spin) * on)


## the shortest way out of whatever it is in
func _way_out(h: Hand, t: Transform3D, go := Transform3D()) -> Vector4:
	var level := h.held == null or h.held.card.has("two") and not h.held.card.has("tips") or h.held.is_vessel() or not h.held.cargo.is_empty() or cook.kitchen.ask("pours", h.held)
	var was := _rests[h.number].off
	var best := OUT_OF[0]
	var least := INF
	for w: Vector4 in OUT_OF:
		if level and w.z > 0.0:
			continue
		var s := 0.0
		while s < 1.0:
			s = minf(s + 0.125, 1.0)
			if not _inside(h, go * _aside(h, t, w * s)):
				var a := s - 0.125
				for turn in 3:
					var m := (a + s) * 0.5
					if _inside(h, go * _aside(h, t, w * m)):
						a = m
					else:
						s = m
				var far := (w * s).distance_to(was) + s * 0.3            # not over to another way without need
				if far < least:
					least = far
					best = w * s
				break
	return best


## does the thing or the hand itself go into anything there?
func _inside(h: Hand, t: Transform3D) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1 | Item.LAYER
	q.margin = 0.010
	var mine: Array[RID] = []
	for o in cook.hands:
		if o.held:
			mine.append(o.held.get_rid())
			for c in o.held.cargo:
				if is_instance_valid(c):
					mine.append(c.get_rid())
	q.exclude = mine
	if h.held:
		for s: Array in _rests[h.number].foot.skin:
			q.shape = s[0]
			q.transform = t * (s[1] as Transform3D)
			if _space().intersect_shape(q, 1):
				return true
	if _fist == null:
		_fist = CapsuleShape3D.new()
		_fist.radius = 0.034
		_fist.height = 0.17
	q.shape = _fist
	q.transform = (t * h.use if h.held else t) * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, -0.01, -0.025))
	if _space().intersect_shape(q, 1):
		return true
	var at := q.transform.origin
	var tip := t * h.held.shapes_middle() * 2.0 - t * h.use.origin if h.held else at
	for part: Node in cook.kitchen.who("people"):
		for p: Vector4 in part.people():
			var on := Vector2(p.x, p.y)
			if on.distance_squared_to(cook.place) < 2.6 and minf(at.y, tip.y) < p.w + 0.03 \
					and Geometry2D.get_closest_point_to_segment(on, Vector2(at.x, at.z), Vector2(tip.x, tip.z)).distance_to(on) < p.z * 0.36:
				return true
	return false


var _fist: CapsuleShape3D
static var _skins := {}


## What a tool really looks like, in six pieces along it: the simple outline it falls and lies with leaves out a blade's corner or a curved handle
func _skin_of(it: Item) -> Array:
	var m := it.skin.mesh
	if it.card.solid[0].has("wall") or not m is ArrayMesh or it is Dough or it.skin.transform != Transform3D():
		return _outline(it)
	if _skins.has(m):
		return _skins[m]
	var v := m.get_faces()
	if v.is_empty() or v.size() > 60000:
		return _outline(it)
	var box := m.get_aabb()
	var way := box.size.max_axis_index()
	var bits: Array[PackedVector3Array] = []
	const BITS := 6
	for i in BITS:
		bits.append(PackedVector3Array())
	var slab := func(p: Vector3) -> int: return clampi(int((p[way] - box.position[way]) / box.size[way] * BITS), 0, BITS - 1)
	for i in v.size():
		var a := v[i]
		var b := v[i + 1 if i % 3 < 2 else i - 2]
		var from: int = slab.call(a)
		var to: int = slab.call(b)
		bits[from].append(a)
		for n in range(mini(from, to), maxi(from, to)):          # an edge that goes on into the next piece is cut where they meet
			var c := a.lerp(b, (box.position[way] + box.size[way] * (n + 1) / BITS - a[way]) / (b[way] - a[way]))
			bits[n].append(c)
			bits[n + 1].append(c)
	var out := []
	for b in bits:
		if b.size() < 4:
			continue
		var few := {}
		for i in 40:                                             # the outermost point in each of many directions is all a hull needs
			var y := 1.0 - 2.0 * (i + 0.5) / 40.0
			var d := Vector3(cos(i * 2.39996) * sqrt(1.0 - y * y), y, sin(i * 2.39996) * sqrt(1.0 - y * y))
			var most := -INF
			var best := b[0]
			for p in b:
				var on := p.dot(d)
				if on > most:
					most = on
					best = p
			few[best] = true
		if few.size() < 4:
			continue
		var hull := ConvexPolygonShape3D.new()
		hull.points = PackedVector3Array(few.keys())
		out.append([hull, Transform3D()])
	_skins[m] = out if not out.is_empty() else _outline(it)
	return _skins[m]


## something is in the way: then the hand is quicker than it likes to be
func _soon(h: Hand, time: float) -> float:
	return minf(time, 0.26 if h.turning() else 0.15) if _rests[h.number].hurry > 0.0 else time      # not while it is turning what it just took: that would be a jerk


func _aside(h: Hand, t: Transform3D, w: Vector4) -> Transform3D:
	if w.length_squared() < 0.00001:
		return t
	var at := t * h.use.origin if h.held else t.origin        # the hand moves, the thing comes along
	var chest := cook.head + cook.facing() * Vector3(h.side * 0.15, -0.36, -0.16)
	var to := at.lerp(chest, w.x) + Vector3.UP * w.y + cook.facing().z * w.w
	var b := t.basis
	if w.z > 0.001 and h.held:
		var far := t * h.held.shapes_middle() - at            # from the hand to the long end
		var flat := Vector3(far.x, 0, far.z)
		if flat.length() > 0.05:
			var up := minf(w.z, maxf(0.0, 1.4 - atan2(far.y, flat.length())))
			b = Basis(Vector3.UP.cross(flat).normalized(), -up) * b
	return Transform3D(b, to - b * h.use.origin if h.held else to)


## how many of its outlines are in something solid there. The hand counts too
func _touches(h: Hand, t: Transform3D, go: Vector3, more := 0.0) -> int:
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1 if h.held or h == hand() else 1 | Item.LAYER        # the hand that has nothing to do doesn't hang in a sack either
	q.margin = NEAR + more
	var n := 0
	var own := _own()
	if h.held:
		for s: Array in _rests[h.number].foot.shapes:
			q.shape = s[0]
			q.transform = t * (s[1] as Transform3D)
			q.transform.origin += go
			q.exclude = own
			if _space().intersect_shape(q, 1):
				n += 1
	if _palm == null:
		_palm = SphereShape3D.new()
		_palm.radius = 0.05
	q.shape = _palm
	q.transform = Transform3D(Basis(), (t * h.use if h.held else t) * Vector3(0, -0.01, -0.03) + go)
	if _space().intersect_shape(q, 1):
		n += 1
	var at := q.transform.origin
	var tip := t * h.held.shapes_middle() * 2.0 - t * h.use.origin if h.held else at      # about where its other end is
	var far := (tip if tip.distance_squared_to(cook.head) > at.distance_squared_to(cook.head) else at) + go
	var from := cook.place + Vector2(cook.facing().x.x, cook.facing().x.z) * h.side * 0.12       # the arm too: the whole way from your shoulder
	var sinks := clampf(cook.kitchen.ground_for(cook.place, cook.stride.feet) - cook.stride.feet, -0.6, 0.0)      # you step off a log: so much lower the hand is in a moment
	for part: Node in cook.kitchen.who("people"):             # travelers have no body the physics knows
		for p: Vector4 in part.people():
			var on := Vector2(p.x, p.y)
			if on.distance_squared_to(cook.place) < 2.6 and minf(at.y, tip.y) + sinks < p.w + 0.14 \
					and Geometry2D.get_closest_point_to_segment(on, from, Vector2(far.x, far.z)).distance_to(on) < p.z * 0.40 + more:
				n += 1
	return n


var _palm: SphereShape3D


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


func _middle(it: Item, h := hand()) -> Vector3:
	if it.kind == "ladle":
		return h.use.origin * 0.72
	if it.card.has("reach"):                                 # a long tool: held at its end
		return h.use.origin * float(it.card.reach)
	if it is Dough or it.skin.mesh == null:
		return Vector3.ZERO
	return Vector3(0, it.skin.mesh.get_aabb().size.y * 0.5, 0)


## eases the held thing to `goal` (in the world); `time`: seconds until it is as good as there
func _carry(dt: float, goal: Transform3D, time: float, loose := false) -> void:
	var f := cook.global_frame()
	var h := hand()
	h.squeeze = 1.0
	h.reach_to = null
	if _well and state in [CARRY, OUT]:
		goal = _up_and_out(goal)
		if _well:
			time = 0.20
			loose = false
	h.chopping = _job != null and _job.brisk() and (state == WORK or _posing)
	other().chopping = false
	_r.follow(f.affine_inverse() * goal, time, dt, loose, h.chopping)
	var t := _swing(f * _r.x, h.side)
	_place_hands(_kept_out(dt, h, t) if state == CARRY and not _posing or state == HURL else _pushed(dt, h, t))


func nearer_to_you(it: Item, t: Transform3D) -> Transform3D:
	for i in 15:
		if not _in_a_post(it, t):
			return t
		t.origin += cook.facing().z * 0.02
	return t


## would it be in anything that stands there for good?
func _in_a_post(it: Item, t: Transform3D) -> bool:
	if _flat_box == null:
		_flat_box = BoxShape3D.new()
	_flat_box.size = Vector3(it.wide() * 2.0 + 0.03, 0.05, it.wide() * 2.0 + 0.02)
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1
	q.margin = 0.02
	q.shape = _flat_box
	q.transform = t.translated_local(Vector3.UP * 0.02)
	var on := Vector2(t.origin.x, t.origin.z)
	var table := cook.kitchen.table_at(on)
	if table.gap(on) < 0.30 and absf(t.origin.y - table.top) < 0.15:      # the table it comes down on is no post
		q.transform.origin.y += 0.06
	return not _space().intersect_shape(q, 1).is_empty()


var _flat_box: BoxShape3D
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
	if Glide.lost(t, h.held.kind if h.held else "the hand"):
		return
	h.aim = t * h.leads()
	if other().held == h.held:
		other().aim = t * other().leads()


func _start_job() -> void:
	if not _job.either():
		var spare := one_free() and _job.spare(hand().held) and _job.fits(hand().held, _hit) == null
		if (hand().number == 0) == spare and other().held != hand().held:       # all work is done with the right hand
			_pass()
		if not (other().held and other().held == hand().held):
			_lead_with(0)
	_bare = hand().held == null
	_begun_at = _hit.get("collider")
	_job.begin(over, _spot)
	_go(WORK)


func _use() -> void:
	if _touched:
		_touched.pressed()
		return
	_moved = 0.0
	_fresh = false
	_began_over = over if job == "drop" and over is Hung else null
	_looked = 0.0
	_at_press = at
	_lead_with(_with)
	if _job:
		_start_job()
		return
	if job in ["pour", "stir"] and hand().number == 1 and second() != hand().held:
		_pass()
		_lead_with(0)
	match job:
		"take":
			_take_too(over)
		"plate":
			_dished = {}
			_bring_to_plate(over)
		"dish up":
			var p := _pair()
			if p:
				_start_pair(p)
				_eyes_stay = true
		"add":
			tray.start(over)
			_take_too(tray.next)
		"pour":
			_vessel = over
			_tip = 0.0
			_leaned = 0.0
			_pulled = 0.0
			_whole = false
			_rights = -1.0
			_shown_tip = 0.0
			_tip_v = 0.0
			_go(POUR)
		"stir":
			_vessel = over
			_scoops = _can_scoop()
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
	if _fresh and _t > 0.30 and tray.held() and hand().number == 0 and tray.on():      # you keep pressing on the tray: a handful
		var next := tray.more(it)
		if next:
			over = next
			_job = _more
			_start_job()
			return
	if second() and job in ["put", "offer", "throw", "swap", "take"]:
		var pair := _pair()                                    # you keep pressing: the one is poured into the other
		if pair:
			if _t > 0.25:
				_start_pair(pair)
			else:
				_carry(dt, _in_hand(dt, hand()), 0.42, true)
			return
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
		var ready := _in_hand(dt, hand())
		goal = Transform3D(ready.basis, goal.origin.lerp(ready.origin, 0.25))
	elif not _on_top and not it.card.has("two"):               # it is still turning into the hand: then it turns once more, for the place where it goes
		goal.basis = _in_hand(dt, hand()).basis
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
		"swap":
			_go(CARRY)
			_swap()
		"throw":
			_throw()
		"put":
			_find_place(true)
			if _place_ok:
				_start_put()
			else:                                                  # not a free spot anywhere: then it drops where you are
				_to = cook.head + v_out(Vector3(0, -0.6, -0.9))
				_in = false
				_throw()
		"drop":
			_place = Transform3D(_turned(_spot, true), Vector3.ZERO)
			var v := over
			var q := _into(v)
			_place.origin = v.global_position + Vector3(q.x, 0, q.z).limit_length(maxf(0.0, v.round_part() - minf(hand().held.wide(), 0.12) - 0.03))
			_place.origin.y = cook.kitchen.rim_of(v) + 0.015
			if Plates.fits_on(v, hand().held):                     # not dropped: laid where you point, or beside what is there
				_place = v.global_transform * Plates.place_on(v, hand().held, v.global_basis.inverse() * _place.basis, v.global_position + Vector3(q.x, 0, q.z))
			if hand().held is Animal:
				_place = AnimalPots.over(hand().held, v, _place.basis, cook.kitchen.rim_of(v))
			_start_put()
		"cover":
			_place = Transform3D(_turned(_spot, true), Vector3(over.global_position.x, cook.kitchen.rim_of(over) + 0.003, over.global_position.z))
			_start_put()
		_:
			_go(CARRY)


## Back to where it belongs: by hand if that is in reach, else it goes there by itself. What has no place, or is a meal by now, comes to stand
## on the nearest free spot
func _put_away() -> void:
	var it := hand().held
	if it is Haul:
		(it as Haul).no()
		return
	if state not in [CARRY, OUT] or it == null:
		return
	_job = null
	done.back = true
	_place_for = Vector3.INF
	var to: Variant = Homeward.place(it, cook.head, _outline(it))
	if to != null and _near(to.origin):
		_place = to
		_place_ok = true
		_start_put()
	elif to != null:
		_let_go_left()
		cook.kitchen.release(hand())
		hand().squeeze = 0.0
		Homeward.at(cook.kitchen).send(it, to)
		_threw = it
		_threw_t = 0.0
		_threw_up = false
		_go(FREE)
	else:
		_hit = {}
		_spot = _ahead()
		_find_place(true)
		if _place_ok:
			_start_put()
		else:
			_to = cook.head + v_out(Vector3(0, -0.6, -0.9))
			_in = false
			_throw()


func _start_put() -> void:
	var now := cook.global_frame() * _r.x
	var far := Vector2(now.origin.x - _place.origin.x, now.origin.z - _place.origin.z).length()
	_long = clampf(0.15 + now.origin.distance_to(_place.origin) * 0.34 + hand().held.mass * 0.02, 0.19, 0.40)
	_arch = minf(0.11, far * 0.30)
	_lays = tray.gets(hand().held) and tray.pot == null
	_go(PUTTING)
	_on_top = true
	var h := hand()
	if h.held.card.has("two"):
		_grip_from_top(_place, _long * 0.85)
		return
	# As it was taken, only backwards: if it has to lie the wrong way round for your arm, it turns in the hand on the way down, not the hand round it
	var near := _place * (h.held.shapes_middle() if h.held.card.has("palm") else h.use * Hand.PALM)
	if h.held.card.has("left"):
		_long = maxf(_long, 0.36)
		if is_instance_valid(_round):
			_long = 0.60
			_set_off = now
		cook.kitchen.shift(h, h.held.easy_grip(h.side, Vector3.ZERO, _place.basis.inverse() * _arm(_place.origin, h.side), _place), _long * 0.95)
		return
	_turns_in_hand(h, _place.affine_inverse() * _comes_to(h, h.held, _place, near)[0], _long * 1.05)


func _put(dt: float) -> void:
	var s := clampf(_t / _long, 0.0, 1.0)
	if _lays and _carries_it():
		_place = _carries_it().global_transform * _bed
	var goal := _place
	goal.origin.y += _arch * 16.0 * s * s * (1.0 - s) * (1.0 - s)      # over things, and then straight down
	if hand().held.card.has("left"):                          # the hand has to come out from under it first
		goal.origin.y += 0.11 * (1.0 - smoothstep(0.5, 1.0, s))
	var f := cook.global_frame()
	hand().squeeze = 1.0
	if hand().held.card.has("left") and is_instance_valid(_round):
		_r.set_to(f.affine_inverse() * _past_the_pot(smoothstep(0.0, 1.0, s)))
	else:
		_r.reach(f.affine_inverse() * goal, _long - _t + dt, dt)
	_place_hands(_pushed(dt, hand(), _swing(f * _r.x, hand().side), 1.0 - smoothstep(0.6, 1.0, s)))
	if _t >= _long:
		_place_hands(_place)
		hand().turned()
		var it := hand().held
		it.follow(0.0)
		if _lays and _carries_it():
			var with: Array[Item] = it.cargo.filter(func(o: Item) -> bool: return not o.afloat)
			cook.kitchen.release(hand())
			(cook.kitchen.get_node("Cuts").heap as Heap).lay(_carries_it(), it, _bed, with)
			_dish = null
			hand().squeeze = 0.0
			done.put = true
			_go(FREE)
			return
		_let_go_left()
		cook.kitchen.release(hand())
		it.laid = Item.near_ground(_place.origin, LOW)
		var into := cook.kitchen.vessel_at(it.global_position, it)
		cook.kitchen.knock(it, into.card.sound if into else "wood", clampf(0.22 + it.mass * 0.16, 0.2, 0.6))
		hand().squeeze = 0.0
		done.put = true
		_go(FREE)


## off the pot above its rim, down beside its belly, and then in under it: the stand is that close
func _past_the_pot(s: float) -> Transform3D:
	var out := Vector3(_place.origin.x - _round.global_position.x, 0, _place.origin.z - _round.global_position.z).normalized() * 0.18
	var way := [_set_off.origin, _place.origin + out, _place.origin + out + Vector3.UP * 0.20, _place.origin]
	way[1].y = maxf(cook.kitchen.rim_of(_round) + 0.07, _place.origin.y + 0.2)
	var i := mini(int(s * 3.0), 2)
	var p: Vector3 = way[i].cubic_interpolate(way[i + 1], way[maxi(i - 1, 0)], way[mini(i + 2, 3)], s * 3.0 - i)
	return Transform3D(_set_off.basis.orthonormalized().slerp(_place.basis.orthonormalized(), minf(s * 1.5, 1.0)), p)


## the second hand lets go of what both of them had
func _let_go_left() -> void:
	var it := other().held
	if it and (it == hand().held or it.card.has("two")):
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
static func _outline(it: Item) -> Array:
	var out := []
	for s: Dictionary in it.card.solid:
		if s.has("wall"):
			var c := CylinderShape3D.new()
			c.radius = it.round_part()
			c.height = float(s.wall[-1][1]) - float(s.get("base", 0.0))
			out.append([c, Transform3D(Basis(), Vector3(0, float(s.get("base", 0.0)) + c.height * 0.5, 0))])
	for c: CollisionShape3D in it.bedding():
		if not (c.shape is ConvexPolygonShape3D and it.card.solid[0].has("wall")):
			out.append([c.shape, c.transform])
	return out


var _not_under := Vector3.ZERO                               # x and z of a pot, y: this far around it no tray is laid on the ground
var _round: Variant = null                                   # and that pot
var _set_off := Transform3D()                                # where the tray was when it began to go down beside it


## the nearest place to where you point with room for it, so nothing ever gets pushed around
## `anywhere`: there has to be one now. No room there: where it came from, any other place on this table, the next table, the ground beside you
func _find_place(anywhere := false) -> void:
	if _place_for.distance_to(_spot) < (0.03 if laying.promised() else 0.008) and (_place_ok or not anywhere):
		return
	_place_for = _spot
	var it := hand().held
	if empty.to != null and _spot == empty.to.origin:
		_place = empty.as_held(it)
		_place_ok = true
		return
	if it is FireLoad:                                        # upright on the ground, whatever is left of it
		_place = it.stands(cook, _spot)
		_place_ok = true
		return
	if tray.gets(it):
		_place_for = Vector3.INF                               # that one moves about with you
		_bed = tray.seat_for(it, _spot)
		_place = over.global_transform * _bed
		_place_ok = true
		return
	var home: Variant = cook.kitchen.home_for(it, _hit)
	if home != null:
		_place = home
		_place_ok = true
		return
	if _foot.get("of") != it:
		_foot = {of = it, shapes = _outline(it)}
	var want := cook.kitchen.seat_for(it, _spot)
	var on := cook.kitchen.table_at(Vector2(want.x, want.z))
	if on.gap(Vector2(want.x, want.z)) > 0.02 and want.y < on.top - 0.1:      # beside every table: the ground, or a stump
		_on_ground(want)
	else:
		_on_table(on, want)
		if not _place_ok and want.distance_to(_spot) > 0.001:    # a stove wants it: its handles may stick out over the edge
			_on_table(on, want, false, true)
	if _place_ok or not anywhere or not laying.is_turned() and _where_it_was(it):      # once you have turned it, its old place would turn it back
		return
	_on_table(on, want, true)
	if _place_ok or laying.is_turned() and _where_it_was(it):
		return
	var more := cook.kitchen.tables.filter(func(t: Table) -> bool: return t.gap(cook.place) < REACH - 0.3)
	more.sort_custom(func(a: Table, b: Table) -> bool: return a.gap(Vector2(want.x, want.z)) < b.gap(Vector2(want.x, want.z)))
	for t: Table in more:
		var far := t.half.length()
		var q := t.nearest(cook.place)
		for step: Vector2 in [Vector2(0.5, 0), Vector2(-0.5, 0), Vector2(0.95, 0), Vector2(-0.95, 0), Vector2(0, 0.4), Vector2(0, -0.4)]:
			var s := t.mine(q) + step.limit_length(far)
			var p := t.nearest(t.out(s))
			if _near(Vector3(p.x, 0, p.y)):
				_on_table(t, Vector3(p.x, t.top, p.y), step.x == 0.0)
				if _place_ok:
					return
	_on_ground(_ahead_on_ground())


## its own place, if that is in reach and still free
func _where_it_was(it: Item) -> bool:
	if it.one_of_many() or not _near(it.home.origin) or Item.near_ground(it.home.origin, LOW):
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = Item.LAYER
	q.exclude = _own()
	for f: Array in _foot.shapes:
		q.shape = f[0]
		q.transform = Transform3D(it.home.basis, it.home.origin + Vector3.UP * 0.004) * (f[1] as Transform3D)
		if _space().intersect_shape(q, 1):
			return false
	_place = Transform3D(it.home.basis, it.home.origin + Vector3.UP * 0.002)
	_place_ok = true
	return true


func _ahead_on_ground() -> Vector3:
	var best := cook.place
	for i in 8:                                              # before you, or else to a side, or behind you
		var way := cook.facing() * Basis(Vector3.UP, (1 if i % 2 else -1) * ceilf(i * 0.5) * PI / 4.0) * Vector3.FORWARD
		best = cook.place + Vector2(way.x, way.z) * 0.75
		if cook.kitchen.table_gap(best) > 0.30:
			break
	return Vector3(best.x, Clearing.high(best), best.y)


## the nearest place on the ground, or on whatever flat thing there is, with room for it. Where nobody would find it again it doesn't go
func _on_ground(want: Vector3) -> void:
	var it := hand().held
	var own := _own()
	var space := _space()
	var b := laying.basis(_turned(want, true))
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1 | Item.LAYER
	q.exclude = own
	q.motion = Vector3.DOWN * 0.40
	var wide := maxf(it.round_part(), minf(it.wide(), 0.25))
	_place_ok = false
	var round_it := false                                    # you point at something nothing is put on: a large tray finds its room further out
	for k in 220:
		if k >= 90 and not round_it:
			return
		var at_ := Vector2(want.x, want.z) + Vector2.from_angle(k * 2.39996) * 0.055 * sqrt(k)
		var feet := at_.distance_to(cook.place)
		if at_.distance_to(Vector2(_not_under.x, _not_under.z)) < _not_under.y:
			continue
		if [Clearing.FIRE, Clearing.CAMP].any(func(o: Vector3) -> bool: return at_.distance_to(Vector2(o.x, o.z)) < IN_FIRE + minf(it.wide(), 0.25)):      # a ladle put down before the tripod's pole lay in the flames
			round_it = true
			continue
		if feet > REACH or feet < 0.24 + wide or cook.kitchen.table_gap(at_) < wide * 0.8:
			continue
		var ray := PhysicsRayQueryParameters3D.create(Vector3(at_.x, want.y + 0.35, at_.y), Vector3(at_.x, want.y - 0.5, at_.y), 1 | Item.LAYER, own)
		var there := space.intersect_ray(ray)
		if there and there.collider.has_meta("no_put"):
			round_it = true
			continue
		if there.is_empty() or there.collider is Item and not there.collider.card.has("tray") or there.normal.y < 0.80 or Clearing.water_at(at_) > there.position.y:
			continue
		var y: float = there.position.y
		var p := Vector3(at_.x, y + 0.33, at_.y)
		var free := 1.0
		for f: Array in _foot.shapes:
			q.shape = f[0]
			q.transform = Transform3D(b, p) * (f[1] as Transform3D)
			free = minf(free, space.cast_motion(q)[0])
		if free < 1.0 and free > 0.2 and p.y - 0.40 * free - _reaches(b, Vector3.DOWN) < y + 0.06 and not _leans_on(q, Transform3D(b, p + Vector3.DOWN * (0.40 * free + 0.03))):
			_place = Transform3D(b, Vector3(at_.x, p.y - 0.40 * free + 0.002, at_.y))
			_place_ok = true
			return


## would an edge of it lie on something nothing is put on, like the wood round the cats' dish?
func _leans_on(q: PhysicsShapeQueryParameters3D, at_: Transform3D) -> bool:
	for f: Array in _foot.shapes:
		q.shape = f[0]
		q.transform = at_ * (f[1] as Transform3D)
		if _space().intersect_shape(q, 8).any(func(h: Dictionary) -> bool: return h.collider.has_meta("no_put")):
			return true
	return false


func _on_table(on: Table, want: Vector3, any_way := false, sticks_out := false) -> void:
	var it := hand().held
	var own := _own()
	var low := on.low() + Vector2(0.01, 0.01)
	var high := on.high() - Vector2(0.01, 0.01)
	var way := Basis(Vector3.UP, on.turn)                     # its sides
	var space := _space()
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1 | Item.LAYER
	q.exclude = own
	q.motion = Vector3.DOWN * 0.40
	_place_ok = false
	var ways := []                                            # how it may lie: a long ladle finds room sooner if it may turn
	var lies := laying.basis(_turned(_spot, true), on.turn)
	var x := lies.x                                          # a tray may lie straight along the table's sides, or it wouldn't fit on a small one
	var straight := wrapf(on.turn - atan2(-x.z, x.x), -PI / 4.0, PI / 4.0)
	for turn_by: float in ([0.0] if laying.is_turned() and not any_way else [straight, 0.0] if it.card.has("takes") and not any_way else [straight, straight + PI / 2] if it.card.has("takes") else [0.0, 0.45, -0.45, 0.9, -0.9, 1.4] if it.kind == "ladle" or it.card.has("spout") or it.card.get("turns", false) or it.card.get("any_way", false) else [PI / 2, 0.8, -0.8] if any_way else [0.0]):
		var b := Basis(Vector3.UP, turn_by) * lies
		ways.append([b, -_reaches(b, Vector3.DOWN), low + Vector2(_reaches(b, -way.x), _reaches(b, -way.z)),      # all of it on the table
			high - Vector2(_reaches(b, way.x), _reaches(b, way.z)),
			Rect2(-_reaches(b, Vector3.LEFT), -_reaches(b, Vector3.FORWARD), 0, 0).expand(Vector2(_reaches(b, Vector3.RIGHT), _reaches(b, Vector3.BACK)))])
		if sticks_out:
			ways[-1][2] = on.mine(Vector2(want.x, want.z))
			ways[-1][3] = ways[-1][2]
	for k in (600 if laying.is_turned() else 150):               # turned as you want it, further off rather than another way round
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
			if not _near(p) or cook.kitchen.strips.any(func(r2: Rect2) -> bool: return r2.intersects(Rect2(w[4].position + place, w[4].size))):
				continue
			var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, on.top + 0.32 + on.tall, p.z), Vector3(p.x, on.top - 0.05, p.z), 1 | Item.LAYER, own)
			var there := space.intersect_ray(ray)
			if there.is_empty() or (there.collider is Item and not there.collider.card.has("tray")):
				continue
			var y: float = there.position.y
			p.y = y + 0.33
			var free := 1.0
			for f: Array in _foot.shapes:
				q.shape = f[0]
				q.transform = Transform3D(b, p) * (f[1] as Transform3D)
				free = minf(free, space.cast_motion(q)[0])
			var rest := p.y - 0.40 * free
			if free < 1.0 and rest + float(w[1]) < y + 0.012:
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
	if it.card.get("dips", false):                             # over its side, as with every ladle: tipped forwards its long handle would go down through the table
		level = Basis(Vector3.UP, cook.yaw + 1.25)
		to = level * Vector3.LEFT
	var axis := Vector3.UP.cross(to).normalized()
	var b := Basis(axis, tip) * level
	var first: Dictionary = it.card.solid[0]
	var brim := Hollow.of(it).brim if Hollow.of(it) else Vector2(0.1, 0.1)
	var lip: float = first.wall[-1][0] if first.has("wall") else brim.x
	if it.card.has("tray"):
		lip = absf(to.dot(level.x)) * it.card.tray.x + absf(to.dot(level.z)) * it.card.tray.z
	var high: float = first.wall[-1][1] if first.has("wall") else it.card.tray.y if it.card.has("tray") else brim.y
	var there := v.global_position - to * v.round_part() * 0.35
	there.y = cook.kitchen.rim_of(v) + 0.05
	return Transform3D(b, there - b * (level.inverse() * to * lip + Vector3.UP * high))


func _pour(dt: float) -> void:
	var most := HandJob.empties(hand().held)
	_pulled = clampf(_pulled + drag.y * 3.6, -1.95, 1.95)
	if _whole or _was and _t > WAITS and HandJob.helped():
		_leaned = minf(_leaned + dt * (HandJob.FOOD_SLIDES if _whole else 0.9), most)
	_tip = move_toward(_tip, HandJob.tipped(_leaned, _pulled, maxf(1.7, most)), dt * HandJob.FOOD_SLIDES)
	if _rights >= 0.0:
		_rights += dt
		_tip = 0.0
	var show := maxf(_tip, 0.22 * smoothstep(0.05, 0.25, _t) * float(_rights < 0.0))        # it leans a little by itself: go on
	var e := Glide.ease_to(_shown_tip, _tip_v, show, 0.13, dt)
	_shown_tip = e.x
	_tip_v = e.y
	_carry(dt, _over_lip(_vessel, _shown_tip), 0.42)


## A board or a pot takes both arms: it only goes out to a bowl when your look rests there, not when it sweeps across
func _rests_on(dt: float) -> bool:
	var it := over.get_instance_id() if is_instance_valid(over) else 0
	if it != _eyed:
		_eyed = it
		_rested = 0.0
	if absf(_spin) < 0.8 or _rested > RESTS:
		_rested += dt
	return _rested > RESTS


## Nobody has to move to get work done: whoever only holds gets the movement of this work (HandJob.alone), calm and even. The first movement of
## your own takes over at once, and when you hold still again it goes on
func _by_itself(dt: float) -> Vector2:
	_trembles = _trembles * exp(-dt * 12.0) + drag.length()
	_still = 0.0 if _trembles > SHAKES else _still + dt
	var since := _still - (WAITS if _moved < 0.03 else WAITS_AGAIN)
	if since < 0.0 or _ending or not _was or not HandJob.helped():
		return Vector2.ZERO
	_goes += dt
	return (_job.alone(since) if state == WORK else HandJob.rounds(since, 0.32, 1.9)) * smoothstep(0.0, 0.25, since) * dt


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
	var under := maxf(float(first.floor), rim - 0.24)        # in a deep pot not all the way down
	var soup := cook.kitchen.get_node_or_null("Liquids") as Liquids
	if under > float(first.floor) and soup and soup.brews.has(v.id):      # but down to what is in it: with one bucket of water in the big pot too
		var h := Hollow.of(v)
		under = clampf(h.level((soup.brews[v.id] as Brew).amount(), 0.0) - it.deep() - 0.04, float(first.floor), under)
		off = off.limit_length(maxf(0.0, h.at(under + 0.01) - it.round_part() - 0.012))      # it gets narrower down there
	var low := c + off + Vector3.UP * (under + it.deep() + 0.006)
	# the handle leans to your side and the hand goes round with it, in smaller circles
	var arm := _arm(c, 1.0)
	arm.y = 0.0
	arm = arm.normalized()
	var top := Vector3(c.x, c.y + rim + 0.13, c.z) + arm * (minf(0.085, wide * 0.7) + maxf(0.0, wide - 0.17)) + off * 0.45
	var stick := (it.card.solid[1].to - it.card.solid[1].bar as Vector3).normalized()
	var level := Basis(Vector3.UP, atan2(arm.x, arm.z))
	return Transform3D(Basis(Quaternion(level * stick, (top - low).normalized())) * level, low)


## an empty ladle over soup. With a full one, or over an empty pot, a click leaves the ladle standing in there
func _can_scoop() -> bool:
	return hand().held.kind == "ladle" and not cook.kitchen.ask("pours", hand().held) and cook.kitchen.ask("pours", _vessel)


func _do_stir(dt: float) -> void:
	_ring = (_ring + (drag + _by_itself(dt)) * 0.62).limit_length(maxf(0.02, _vessel.round_part() - hand().held.round_part() - 0.024))
	_round_off(_ring, dt)
	_carry(dt, _in_pot(_vessel), 0.40)


## it leans on the rim with its bowl on the bottom of the other side
func _leave_ladle() -> void:
	var it := hand().held
	var home: Variant = cook.kitchen.home_for(it, _hit)
	if home != null:                                           # it has a way of its own to stand in there
		_place = home
		_start_put()
		return
	var c := _vessel.global_position
	var arm := _arm(c, 1.0)
	arm.y = 0.0
	arm = arm.normalized()
	if _vessel is Hung:
		_place = _vessel.global_transform * _vessel.leaning(it, _vessel.beside_poles(arm))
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


# ---------------------------------------------------------------- the left hand helps where it can

## A job with a long handle calls this from hover() and frame(): the free hand takes hold of the same handle too, `gap` metres from the first towards the
## end that works, or behind it when `gap` is negative: then its arm is not before your eyes. The first hand makes room for it if it has to.
## It comes along when the first hand slides, and lets go by itself when the job no longer calls
func both(gap := 0.24) -> void:
	var it := hand().held
	var o := other()
	if it == null or o.held and o.held != it:
		return
	var on: Variant = hand().beside(gap)
	if on == null:
		return
	if not Grips.on_handle(it.card, on):
		var room: Vector3 = hand().far_end(-signf(gap))
		if room.distance_to(hand().fist_on()) > 0.02:
			cook.kitchen.shift(hand(), Grips.beside(it.card, room, hand().side, it.global_basis.inverse() * _arm(it.global_transform * room, hand().side)), 0.20)
		return
	joins()
	if o.held and o.fist_on().distance_to(on) < 0.05:
		return
	var g := Grips.beside(it.card, on, o.side, it.global_basis.inverse() * _arm(it.global_transform * on, o.side))
	if o.held:
		cook.kitchen.shift(o, g, 0.20)
	else:
		o.grip = g
		o.aim = it.global_transform * g
		cook.kitchen.grab(o, it, g)


## the free hand holds on to the tool too. Say it in every frame it should: after that it lets go by itself
func joins() -> void:
	_joined = 3


func _steady_grip(it: Item) -> Transform3D:
	var inv := it.global_transform.affine_inverse()
	var p := it.global_position
	var side := cook.facing() * Vector3(-1, 0, 1.0 if it is Hung else 0.0).normalized()      # a hanging pot's handle stands at its sides: hold it in front of that
	if it is Hung:
		return it.rim_grip(-1.0, inv * (p + side * it.wide()), inv.basis * _arm(p, -1.0))
	return it.easy_grip(-1.0, inv * (p + side * it.wide()), inv.basis * _arm(p, -1.0))


## Only where its neighbours leave room for a fist, and where the arm can get at it without bending round. Decided once each time, so it doesn't come and go
func _room_beside(it: Item) -> bool:
	if _beside.get("of") != it or _l_does != "help %d" % it.id and _beside.free:
		var q := PhysicsShapeQueryParameters3D.new()
		var fist := SphereShape3D.new()
		fist.radius = 0.045
		q.shape = fist
		q.transform.origin = it.global_transform * _steady_grip(it) * Vector3(0, -0.01, -0.03)
		q.collision_mask = 1 | 2
		q.exclude = [it.get_rid()]
		var p := it.global_position
		var easy := _awkward(it.global_transform * _steady_grip(it), -1.0, p, _arm(p, -1.0)) < 0.5       # a handle that stands wrong for it: then it rests
		_beside = {of = it, free = easy and _space().intersect_shape(q, 1).is_empty()}
	return _beside.free


var _beside := {}                # the last thing it wanted to steady, and whether there was room


func _left_hand(dt: float) -> void:
	var o := other()
	if _joined > 0:
		_joined -= 1
		if _joined == 0:
			_let_go_left()
	var help: Item = null
	if state == STIR or state == POUR:
		help = _vessel
	elif state == WORK:
		help = _job.help()
	var f := cook.global_frame()
	for h: Hand in cook.hands:
		h.wide = move_toward(h.wide, _job.elbows() if state == WORK else 0.0, dt * 5.0)
		h.sure = state == WORK and _job.sure() or h.held != null and (_rests[h.number].aside > 0 or h == hand() and _on_top)      # nor while it only makes room for a moment, or is about to put it down
	if o.held and o.held == hand().held:
		_l.set_to(f.affine_inverse() * o.aim)
		_l_does = "hold"
		return
	var own: Variant = _job.second(dt) if state == WORK and o.held else null
	if own != null:                                            # a thing in each hand, and both do the work
		if _l_does != "second":
			_l_does = "second"
			_l.turn_to()
		o.squeeze = 1.0
		o.reach_to = null
		_l.reach(f.affine_inverse() * (own[0] as Transform3D), maxf(own[1], dt), dt)
		o.aim = _pushed(dt, o, (f * _l.x).orthonormalized()) * o.leads()
		return
	if o.held:                                                 # it has a thing of its own, and keeps it
		var there := _meet != null and state == WORK
		if there != (_l_does == "meet"):
			_l.turn_to()
		_l_does = "meet" if there else "keep"
		o.squeeze = 1.0
		o.reach_to = null
		if there:
			_l.follow(f.affine_inverse() * _meet, 0.32, dt)
		else:
			_l.follow(f.affine_inverse() * _in_hand(dt, o), _soon(o, 0.34), dt, true)
		var t := _swing(f * _l.x, o.side).orthonormalized()
		o.aim = (_pushed(dt, o, t) if there else _kept_out(dt, o, t)) * o.leads()
		return
	if help == null:
		_beside = {}
	var goal := _clear_of(dt, o, _tucked(o, cook.rest_place(o.number), 0.0))
	var does := "rest"
	var led: Variant = _job.left(dt) if state == WORK else null
	var within := -1.0
	if led is Array:
		within = maxf(float(led[1]), dt)
		if led.size() > 2 and led[2]:                            # it lets go here and takes hold somewhere else
			_l.turn_to()
		led = led[0]
	if led != null:
		does = "work"
		goal = led
	elif state == TAKING and over and over.card.has("two"):        # both hands go for it together
		does = "take"
		goal = over.global_transform * o.grip
		o.mood = "reach"
		o.near = hand().near
	elif help and help.holders.is_empty() and help.round_part() < 0.45 and _room_beside(help):       # nobody can reach round the big pot
		does = "help %d" % help.id
		o.grip = _steady_grip(help)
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
	if does == "rest" and o.number == 0:
		goal.origin = tray.up_and_out(goal.origin, dt)
	if within > 0.0:
		_l.reach(f.affine_inverse() * goal, within, dt)
	elif does == "take":
		_l.reach(f.affine_inverse() * goal, _long - _t + dt, dt)
	else:
		_l.follow(f.affine_inverse() * goal, 0.28 if does == "work" else _soon(o, 0.60), dt)
	o.aim = _kept_out(dt, o, _swing(f * _l.x, o.side)) if does == "rest" else _pushed(dt, o, f * _l.x)
