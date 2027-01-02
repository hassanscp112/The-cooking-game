class_name TouchInput
extends Node
## Fingers. Three things, the same everywhere:
##   SWIPE   looks around, wherever it begins. Only where the tool in your hand fits what is under the finger, the swipe is its movement: the knife on a
##           carrot cuts, the ladle in the pot stirs. And an empty hand on what is done by hand: dough, coins, a cat
##   TAP     does it: takes it, puts it there, pours it in, gives it. What is too far away, the cook walks to first (errand.gd). On the ground: walk there
##   HOLD    for a moment, and it is in your hand at once and comes along with the finger. Let go, and it stands there
## The left thumb walks: the stick comes up wherever it lands. Under the right one is a big mitten: it does what the dot in the middle is on, and
## while the hands work it moves them, so no finger is in the way of what one sees. Around it: jump, turn, put away, throw.
## All of it goes into FlatHands, so nothing else knows that there are fingers.

const TAP := 0.55                # seconds, if nothing came into the hand meanwhile
const HOLD := 0.22               # so long a finger rests until the thing is in the hand
const LIFTS := 0.60              # a whole station only after this, and a ring shows it
const SENDS := 0.38              # on something out of reach: after this the feet go there, and the finger that is still down is the hand then
const PEEK := 0.06               # and so long until one sees what it is on
const STILL := 0.030             # of the picture's height: no finger comes down and goes up at exactly the same place
const SLOW := 1.9                # radians for a drag as long as the picture is high, when it goes slowly
const FAST := 3.4                # and quickly
const PACE := Vector2(0.5, 2.6)  # heights of the picture a second: that is slow, and that is quick
const GLIDES := 0.075            # seconds: the view comes to rest a little later than the finger
const THUMB := 1.6               # the big button moves the hands so much more than a finger right on the thing
const EDGE := 0.11               # with something at the finger: so near the edge of the picture the view turns along
const TURNS := 1.7               # radians a second there
const STAYS := Vector2(0.20, 0.55)      # seconds: it has to stay there so long until that begins, and until it is at full speed
const LONG := ["empty", "eat", "cheers", "drink", "stretch"]      # only for a finger that stays: nobody pours the soup away, or eats it, by tapping where they want to go
const FEELS := 0.65              # metres from a hand, and seconds after it did something: that is what makes the phone tremble
const GOES := 12.0               # seconds at most that one goes on looking at what a tap has begun
const WAITS := 0.7               # seconds a tap waits for hands that are still busy

var flat: FlatHands
var view: PixelView
var hud: Hud
var used := false
var errand := Errand.new()
var soft := SoftAim.new()
var lessons := Lessons.new()
var _f := {}                     # finger -> Finger
var _hand: Finger                # the one that is the hand now, or the thumb on the big button
var _look := Vector2.ZERO        # heights of the picture since the last frame, of all that look around
var _owed := Vector2.ZERO        # what a finger went before one knew that it looks around
var _v := Vector2.ZERO           # how fast it went, and goes on a little
var _tap := Vector2.INF          # waiting to be played out, in the picture
var _tap_on := Vector3.INF       # the same place in the world: the view may have moved on
var _tap_t := -1.0               # so long it has been waiting, -1: there is none
var _goes: HandJob = null        # what the last finger began, and where: see _remembers()
var _goes_at := Vector3.INF
var _goes_t := 0.0
var _press := 0                  # frames left of a tap that is being played out
var _at := Vector2.ZERO
var _on := Vector3.INF           # it is a place in the world: the head still moves a little
var _edge_t := 0.0               # so long it has been at the edge
var _works := -9.0               # when the hands did something last
var _now := 0.0
var _mine := false               # what the hands do right now began with a finger on the thing


class Finger:
	var what := "wait"           # wait, look, walk, grip, big, turn, hurl, spin, none
	var from := Vector2.ZERO
	var at := Vector2.ZERO
	var t := 0.0
	var far := 0.0               # the farthest it has been from there, heights of the picture
	var left := false            # it came down where the walking thumb is
	var fresh := true            # came down after the last frame
	var later := false           # the big button, but the hands are still busy
	var sent := false            # it rested on something far away, and the feet are on their way
	var off := Vector2.ZERO      # on the small picture: from the finger to the thing it holds, for the view has turned on the way there


func _unhandled_input(e: InputEvent) -> void:
	if flat == null or not (e is InputEventScreenTouch or e is InputEventScreenDrag):
		return
	if e is InputEventScreenTouch:
		used = true
		if e.pressed:
			if not hud.touch:                                        # a pad or a mouse had it until now
				hud.touch = true
				hud.cooking(true)
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:            # a laptop with a touchscreen: a click gives it back to the mouse, see main.gd
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_down(e.index, e.position)
		elif _f.has(e.index):
			_up(e.index)
	elif _f.has(e.index):
		_moves(_f[e.index], e.position, e.relative / view.size.y)


# ------------------------------------------------------------ down, along, up

func _down(i: int, p: Vector2) -> void:
	var b := hud.button_at(p)
	if b != "":
		errand.stop()
		hud.press(b)
		return
	if _f.has(i):
		_up(i)
	var n := Finger.new()
	n.from = p
	n.at = p
	_f[i] = n
	match hud.thumb_at(p):
		"hurl":
			n.what = "hurl"
			errand.stop()
			flat.by_finger = false                                   # it goes to the middle of the picture
			flat.hurl = true
			hud.thrown()
			return
		"turn":
			n.what = "spin"
			flat.turning = true
			hud.turn_down = true
			return
		"away":
			n.what = "none"
			errand.stop()
			flat.back = true
			hud.put_away()
			return
		"jump":
			n.what = "none"
			flat.hop = true
			hud.jumped()
			return
		"hand":
			if _hand == null:
				n.what = "big"
				_hand = n
				hud.hand_down = true
				errand.stop()
				_press_big(n)
			else:
				n.what = "look"
			return
		"stick":
			if not _walking():
				_begin_walk(n, hud.stick_at())
				return
	if _hand and (flat.working() or flat.state == FlatHands.OUT):    # a second finger turns the tool, or what is about to be put down
		n.what = "turn"
		return
	n.left = hud.walks_at(p) and not _walking()
	if _hand == null and _press == 0 and _fits_at_once(p):
		errand.stop()
		_grab(n)


func _moves(n: Finger, to: Vector2, by: Vector2) -> void:
	n.at = to
	n.far = maxf(n.far, to.distance_to(n.from) / view.size.y)
	match n.what:
		"wait":
			if n.sent and n.far > STILL:                                 # it was only a slow beginning of looking around
				n.sent = false
				errand.stop()
			if n.far > STILL:
				var d := (to - n.from) / view.size.y
				if _hand == null and _pulls(n.from, d):
					errand.stop()
					_grab(n)
					flat.drag += d
				elif n.left and not _walking():
					_begin_walk(n, n.from)
					hud.stick_to(to)
					_walk_to(to)
				else:
					n.what = "look"
					_owed += d
		"look":
			_look += by
		"walk":
			_walk_to(to)
		"grip":
			if flat.working():
				flat.drag += by
		"big":
			if flat.working():
				flat.drag += by * THUMB
			else:
				_look += by
		"turn":
			flat.turn += by.x * 3.1


func _up(i: int) -> void:
	var n: Finger = _f.get(i)
	if n == null:                                                # it only pressed a button of the picture
		return
	_f.erase(i)
	match n.what:
		"wait":
			if n.t < TAP and n.far <= STILL and not n.sent:              # sent there, it does there what a tap does
				_ask(n.from)
		"grip":
			_hand = null
			if n.fresh:                                              # shorter than one frame still counts
				_at = n.at
				_on = Vector3.INF
				_press = 2
			else:
				flat.grip = false
		"big":
			_hand = null
			hud.hand_down = false
			if not n.later:
				if n.fresh:
					_mine = false
					_press = 2
				else:
					flat.grip = false
			elif n.far < STILL:                                      # pressed and let go while the hands were still busy
				_ask(Vector2.INF)
		"walk":
			flat.walk = Vector2.ZERO
			flat.sprint = false
			hud.stick(Vector2.ZERO)
			hud.stick_home()
		"hurl":
			flat.hurl = false
		"spin":
			flat.turning = false
			hud.turn_down = false


# ------------------------------------------------------------ walking

func _walking() -> bool:
	return _f.values().any(func(n: Finger) -> bool: return n.what == "walk")


func _begin_walk(n: Finger, mid: Vector2) -> void:
	n.what = "walk"
	errand.stop()
	hud.stick_from(mid)
	_walk_to(n.at)


func _walk_to(p: Vector2) -> void:
	hud.stick_to(p)                                              # a thumb that goes far takes the stick along, so turning back is always short
	var d := (p - hud.stick_at()) / hud.stick_wide()
	flat.walk = d.limit_length(1.0) if d.length() > 0.12 else Vector2.ZERO
	flat.sprint = d.length() > (1.10 if flat.sprint else 1.28)
	hud.stick(flat.walk * (1.35 if flat.sprint else 1.0))


# ------------------------------------------------------------ what a finger means

func _free() -> bool:
	return flat.state == FlatHands.FREE or flat.state == FlatHands.CARRY


## what is under this place. Everything else here asks FlatHands afterwards
func _see(p: Vector2) -> void:
	flat.by_finger = true
	flat.fat = 0.040
	flat.at = view.to_view(p)
	flat._see()


## The tool in the hand is made for what is under the finger, or the bare hand is: then a swipe there is work and no looking around
func _fits_at_once(p: Vector2) -> bool:
	if not _free():
		return false
	var held := flat.hand().held
	_see(p)
	var does := flat.job == "stir" and held != null or flat._job != null and flat._job.at_once()
	if not does:
		flat.by_finger = false
	return does


## a pull towards you tips what you hold, and a push up tosses the pan. To the side one looks around
func _pulls(from: Vector2, d: Vector2) -> bool:
	if absf(d.y) < absf(d.x) * 1.4 or not _free():
		return false
	_see(from)
	var way := "pull" if flat.job == "pour" and flat._job == null else flat._job.glass() if flat._job else ""
	var does := way == "pull" and d.y > 0.0 or way == "up" and d.y < 0.0
	if not does:
		flat.by_finger = false
	return does


func _grab(n: Finger) -> void:
	n.what = "grip"
	n.fresh = true
	_hand = n
	_mine = true
	_at = n.at
	_on = Vector3.INF
	_remembers()
	flat.by_finger = true
	flat.grip = true


## What a finger has begun there may go on by itself when the finger is gone, like a bucket that fills: until then one goes on looking at that place, as with a mouse
func _remembers() -> void:
	_goes = flat._job
	_goes_t = 0.0
	_goes_at = flat._hit.position if flat._hit else Vector3.INF


func _goes_on(dt: float) -> bool:
	if _goes == null:
		return false
	_goes_t += dt
	if _goes_at == Vector3.INF or _goes_t > GOES or not _goes.goes_on() or flat.walk != Vector2.ZERO or flat.cook.camera.is_position_behind(_goes_at):
		_goes = null
	return _goes != null


## What is under the point can't be done from here, or it is only the ground: this one is for the feet. Asked right after FlatHands has looked there
func _for_feet() -> bool:
	if flat._touched:
		return false
	if flat._job:
		return flat._job.title() in LONG
	match flat.job:
		"":
			return true
		"throw":
			return not (flat.sure and flat._mate)                       # to a friend it flies
		"put":
			if flat._hit.is_empty() or not flat._near(flat._hit.position):
				return flat.cook.kitchen.goes_to(flat.hand().held) == Vector3.INF
			return Item.near_ground(flat._spot, 0.25) and not flat._hit.collider is Item
	return false


## a tap: at once if the hands are free, else as soon as they are. INF: the dot in the middle
func _ask(p: Vector2) -> void:
	errand.stop()
	_tap = p
	_tap_t = 0.0
	_tap_on = Vector3.INF
	if not _free() and p != Vector2.INF:                         # the view may move until then
		var c := flat.cook.camera
		var a := c.project_ray_origin(view.to_view(p))
		var hit := flat._space().intersect_ray(PhysicsRayQueryParameters3D.create(a, a + c.project_ray_normal(view.to_view(p)) * 4.0, FlatHands.SEE, flat._own()))
		if hit:
			_tap_on = hit.position


func _play_tap(dt: float) -> void:
	_tap_t += dt
	if not _free():
		if _tap_t > WAITS:
			_tap_t = -1.0
		return
	var p := _tap
	_tap_t = -1.0
	if p == Vector2.INF:
		flat.by_finger = false
		flat.at = flat.view_size * 0.5
		flat._see()
		_mine = false
	else:
		var c := flat.cook.camera
		if _tap_on != Vector3.INF and not c.is_position_behind(_tap_on):
			p = c.unproject_position(_tap_on) * view.size / Vector2(view.view.size)
		_see(p)
		_mine = true
		_at = p
		_on = Vector3.INF
	hud.tapped(p)
	if _for_feet():
		var put := flat.job == "put" and not Item.near_ground(flat._spot, 0.25)
		if errand.start(flat.at) or not put:                     # there is no way there, but something it could stand on: as near to it as the arm gets
			_mine = false
			flat.by_finger = false
			return
	if _mine:
		_remembers()
		Lessons.done("tap")
	_press = 3


## the big button goes down: as if the left button of a mouse did
func _press_big(n: Finger) -> void:
	n.later = not _free() or _press > 0
	if n.later:
		return
	flat.by_finger = false
	flat.fat = SoftAim.FAT
	flat.at = flat.view_size * 0.5
	flat._see()
	_mine = false
	if _for_feet() and not (flat.job == "put" and flat._hit and flat._near(flat._hit.position)) and not flat._job and errand.start(flat.at):
		n.later = true                                               # the feet first. Still down when they are there: then it is the hand
		return
	flat.grip = true
	n.fresh = true


# ------------------------------------------------------------ every frame

func _process(dt: float) -> void:
	used = used or Phone.here() and hud.touch                        # the first little picture comes before the first finger
	if flat == null or not used:
		return
	errand.flat = flat
	_now += dt
	if _press == 0 and _free():
		flat.empty.asleep = false
	if not _free() or _press > 0:
		_works = _now
	if not Sfx.own.is_valid():
		Sfx.own = _felt_here
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and _f.is_empty() and _press == 0 and _tap_t < 0.0 and not errand.on:
		used = false                                                 # a laptop with a touchscreen: the mouse has it again
		return
	flat.hover = true
	var shown := Vector2.INF                                         # a finger rests there: one sees what it is on
	var ring := 0.0
	for n: Finger in _f.values():
		n.t += dt
		if n.what != "wait" or n.sent or _hand or _press > 0 or errand.on or not _free():
			continue
		if n.left and n.t > PEEK:                                    # a thumb that rests there is about to walk. If it isn't on something
			_see(n.from)
			if flat._touched == null and (flat._job == null or flat._job.title() in LONG) and not flat.job in ["take", "give", "plate"]:
				flat.by_finger = false
				if n.t > HOLD:
					_begin_walk(n, n.from)
				continue
		if n.t > PEEK:
			shown = n.from
		if n.t > HOLD:
			_see(n.from)
			var lifts := flat.hand().held == null and flat._job != null and flat._job.title() == "lift"
			if lifts and n.t < LIFTS:
				ring = (n.t - HOLD) / (LIFTS - HOLD)
			elif not _for_feet() or flat.job == "put" and flat._hit and flat._near(flat._hit.position) or flat._job:
				_grab(n)
				Sfx.buzz(12)
				shown = Vector2.INF
			elif n.t > SENDS and not (flat._touched == null and flat._job and flat._job.title() in LONG) and errand.start(flat.at):
				if errand.ground:                                            # only a tap sends the feet across a meadow
					errand.stop()
				else:
					n.sent = true
					_mine = false
					flat.by_finger = false
					shown = Vector2.INF
					hud.tapped(n.from)
	hud.filling(shown, ring)
	if _walking() and flat.walk != Vector2.ZERO:
		lessons.walked(dt)
	lessons.frame(dt, _f.is_empty() and _free() and _press == 0 and not errand.on and hud.touch and not hud.paused(), flat, view)
	hud.lesson(lessons.what, lessons.at)
	if _tap_t >= 0.0 and _press == 0:
		_play_tap(dt)
	if _hand and _hand.what == "big" and _hand.later and not errand.on and _free() and _press == 0:
		_press_big(_hand)
	if errand.frame(dt) and errand.does:
		_arrived()
	_aim(shown, dt)
	_look_round(dt)
	for n: Finger in _f.values():
		n.fresh = false


## where FlatHands points in this frame, and whether its button is down
func _aim(shown: Vector2, dt: float) -> void:
	if _press > 0:
		_press -= 1
		flat.by_finger = _mine
		if _mine:
			flat.at = view.to_view(_at) if _on == Vector3.INF else flat.cook.camera.unproject_position(_on)
		flat.grip = _press > 0
	elif _hand and _hand.what == "grip":
		flat.by_finger = true
		flat.at = view.to_view(_hand.at) + _hand.off
	elif shown != Vector2.INF:
		flat.by_finger = true
		flat.at = view.to_view(shown)
	elif _free() and _hand == null and not errand.on and _goes_on(dt):
		flat.by_finger = true
		flat.at = flat.cook.camera.unproject_position(_goes_at)
	elif _free() or flat.state == FlatHands.HURL or _hand or not _mine:
		flat.by_finger = false
	flat.fat = 0.040 if flat.by_finger else SoftAim.FAT


## The feet are there, and it is in reach: now the tap. What the finger meant may have gone meanwhile, or somebody else has it
func _arrived() -> void:
	if not _free():
		return
	var c := flat.cook.camera
	var all := errand.points()
	all.append(all[0])                                           # something else lies before it from here, wherever one points: then that
	for i in all.size():
		_on = all[i]
		if c.is_position_behind(_on):
			continue
		_see(c.unproject_position(_on) * view.size / Vector2(view.view.size))
		if errand.is_it(flat.over, flat.job):
			break
	if flat.job == "" and flat._touched == null or flat.job in ["shove", "throw"] or _for_feet():
		flat.by_finger = false
		return
	flat.empty.asleep = errand.for_thing()                       # walked up to a pot, one doesn't mean the empty place behind it
	for n: Finger in _f.values():
		if n.what == "wait" and n.sent:                              # still down: then it holds on
			var at := flat.at
			n.sent = false
			_grab(n)
			n.off = at - view.to_view(n.at)
			flat.at = at
			Sfx.buzz(12)
			return
	_mine = true
	_press = 3
	_remembers()
	Lessons.done("tap")


## a knock at this place is one of the own hands, so the phone trembles with it
func _felt_here(at: Vector3) -> bool:
	if flat == null or not hud.touch or _now - _works > FEELS:
		return false
	return flat.cook.hands.any(func(h: Hand) -> bool: return h.global_position.distance_to(at) < FEELS)


func _look_round(dt: float) -> void:
	if dt <= 0.0:
		return
	var now := _look
	_look = Vector2.ZERO
	var looks := _f.values().any(func(n: Finger) -> bool: return n.what == "look" or n.what == "big")
	if now != Vector2.ZERO or _owed != Vector2.ZERO:
		errand.looks = false
	if _owed != Vector2.ZERO:                                    # the first bit of the way counts too, spread over a few frames, or the picture would jump
		var some := _owed * (1.0 - exp(-dt * 22.0))
		if _owed.length() < 0.001:
			some = _owed
		_owed -= some
		now += some
	if looks:
		_v = _v.lerp(now / dt, 1.0 - exp(-dt * 30.0))
	elif _v != Vector2.ZERO:                                     # let go in the middle of it: it runs out softly
		_v *= exp(-dt / GLIDES)
		if _v.length() < 0.02:
			_v = Vector2.ZERO
		now += _v * dt
	var by := Vector2.ZERO
	if now != Vector2.ZERO and not flat.working():
		by = now * Vector2(1.0, 0.85) * lerpf(SLOW, FAST, smoothstep(PACE.x, PACE.y, _v.length())) * Settings.turn() * Settings.way()
		lessons.looked(by.length() if looks else 0.0)
	if _hand and _hand.what == "grip" and flat.state == FlatHands.OUT:      # at the edge of the picture: along with it
		var u := _hand.at / view.size
		var side := smoothstep(1.0 - EDGE, 1.0 - EDGE * 0.3, u.x) - smoothstep(1.0 - EDGE, 1.0 - EDGE * 0.3, 1.0 - u.x)
		var high := smoothstep(1.0 - EDGE, 1.0 - EDGE * 0.3, u.y) - smoothstep(1.0 - EDGE, 1.0 - EDGE * 0.3, 1.0 - u.y)
		_edge_t = _edge_t + dt if absf(side) + absf(high) > 0.05 else 0.0
		by += Vector2(side, high * 0.6) * TURNS * dt * smoothstep(STAYS.x, STAYS.y, _edge_t)
	else:
		_edge_t = 0.0
	if _press > 0:                                               # the view stands still while a tap is played out: it is meant for just this place
		flat.look = Vector2.ZERO
		return
	flat.look += soft.slowed(flat, by, dt)


## a call or a locked screen: open the hand, forget the fingers
func forget() -> void:
	_f.clear()
	_hand = null
	_press = 0
	_goes = null
	_tap_t = -1.0
	_look = Vector2.ZERO
	_owed = Vector2.ZERO
	_v = Vector2.ZERO
	hud.turn_down = false
	hud.hand_down = false
	if flat:
		errand.flat = flat
		errand.stop()
		flat.grip = false
		flat.hurl = false
		flat.turning = false
		flat.walk = Vector2.ZERO
		flat.sprint = false
	hud.stick(Vector2.ZERO)
	hud.stick_home()
	hud.filling(Vector2.INF, 0.0)
	hud.lesson("")
