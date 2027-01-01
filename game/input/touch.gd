class_name TouchInput
extends Node
## Fingers. Touch a thing and it is in your hand; touch a place and it stands there. Or drag it over.
## Keep the finger on what fits the thing you hold, and the finger does the work: pull, circle, push.
## The stick at the lower left walks, and sprints when you push it out over its ring. The arrow at the lower right jumps.
## The button over it throws what you hold to the middle of the picture. It is there while you hold something. The one beside that turns it.
## Dragging anywhere else looks around.

const TAP := 0.28                # seconds
const STILL := 0.032             # of the picture's height: no finger comes down and goes up at exactly the same place
const TURN := 3.1                # radians for a drag as long as the picture is high

var flat: FlatHands
var view: PixelView
var hud: Hud
var used := false
var _hand := -1
var _walk := -1
var _look := -1
var _hurl := -1
var _spin := -1
var _from := Vector2.ZERO        # where the looking finger came down
var _at := Vector2.ZERO
var _since := 0.0
var _far := 0.0                  # the farthest it has been from there
var _mate := false               # it came down on a friend: a tap shoves them, a drag only looks around
var _shy := false                # or on something only a tap starts, see HandJob.glass
var _new := false                # the hand's finger came down after the last frame
var _tap := 0                    # frames left of a tap that is being played out


func _unhandled_input(e: InputEvent) -> void:
	if flat == null:
		return
	if e is InputEventScreenTouch:
		used = true
		if e.pressed:
			_down(e.index, e.position)
		else:
			_up(e.index)
	elif e is InputEventScreenDrag:
		if e.index == _hand:
			_at = e.position
			if flat.working():
				flat.drag += e.relative / view.size.y
		elif e.index == _walk:
			var d: Vector2 = (e.position - hud.stick_at()) / hud.stick_wide()
			flat.walk = d.limit_length(1.0) if d.length() > 0.15 else Vector2.ZERO
			flat.sprint = d.length() > (1.10 if flat.sprint else 1.30)
			hud.stick(flat.walk * (1.35 if flat.sprint else 1.0))
		elif e.index == _look and (flat.working() or _hand >= 0 and flat.state == FlatHands.OUT):      # a second finger turns the tool, or what is about to be put down
			flat.turn += e.relative.x / view.size.y * TURN
		elif e.index == _look and _hand < 0 and _pulls(e.position):   # the rod in the hand: back over the shoulder with it
			_hand = _look
			_look = -1
			_at = e.position
			flat.by_finger = true
			flat.grip = true
		elif e.index == _look:
			var was := _far
			_far = maxf(_far, e.position.distance_to(_from) / view.size.y)
			if _far > STILL:                                      # the first bit of the way counts too, or the picture sticks before it turns
				var by: Vector2 = e.relative if was > STILL else e.position - _from
				flat.look += by * Settings.way() / view.size.y * TURN * Settings.turn()


func _pulls(to: Vector2) -> bool:
	if _far > STILL * 3.0 or flat.state != FlatHands.CARRY or flat._job == null or flat._job.glass() != "pull":
		return false
	var d := (to - _from) / view.size.y
	return d.y > STILL and d.y > absf(d.x) * 1.5


func _down(i: int, p: Vector2) -> void:
	var b := hud.button_at(p)
	if b != "":
		hud.press(b)
		return
	if hud.can_throw() and p.distance_to(hud.throw_at()) < hud.jump_wide() * 1.25:
		_hurl = i
		flat.by_finger = false                                       # it goes to the middle of the picture
		flat.hurl = true
		hud.thrown()
		return
	if hud.can_turn() and p.distance_to(hud.turn_at()) < hud.jump_wide() * 1.15:
		_spin = i
		flat.turning = true
		hud.turn_down = true
		return
	if hud.can_put_away() and p.distance_to(hud.away_at()) < hud.jump_wide() * 0.95:
		flat.back = true
		hud.put_away()
		return
	if p.distance_to(hud.jump_at()) < hud.jump_wide() * 1.35:
		flat.hop = true
		hud.jumped()
		return
	if _walk < 0 and p.distance_to(hud.stick_at()) < hud.stick_wide() * 1.7:
		_walk = i
		return
	if _hand < 0 and _tap == 0:
		var full := flat.hand().held != null
		flat.by_finger = true
		flat.at = view.to_view(p)
		flat._see()
		# a thing, or the pot that fits what you hold: the finger is the hand
		_mate = flat.job == "shove"
		_shy = flat._job != null and flat._job.glass() != "hand"
		if not _shy and ((not full and flat.job != "" and not _mate) or (full and (flat.job in ["pour", "stir", "add"] or flat._job or flat.tray.on()))):
			_hand = i
			_at = p
			_new = true
			flat.grip = true
			return
	else:
		_shy = false
	if _look < 0:
		_look = i
		_from = p
		_far = 0.0
		_since = 0.0


func _up(i: int) -> void:
	if i == _hand:
		_hand = -1
		flat.grip = false
		if _new:                                                     # shorter than one frame still counts
			_tap = 2
	elif i == _walk:
		_walk = -1
		flat.walk = Vector2.ZERO
		flat.sprint = false
		hud.stick(Vector2.ZERO)
	elif i == _hurl:
		_hurl = -1
		flat.hurl = false
	elif i == _spin:
		_spin = -1
		flat.turning = false
		hud.turn_down = false
	elif i == _look:
		_look = -1
		if _since < TAP and _far < STILL and (flat.hand().held or _mate or _shy):   # a tap with something in the hand: put it there, or throw it
			_at = _from
			_tap = 3


func _process(dt: float) -> void:
	if flat == null or not used:
		return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and maxi(maxi(maxi(_hand, _hurl), maxi(_walk, _look)), _spin) < 0 and _tap == 0:
		used = false                                                 # a laptop with a touchscreen: the mouse has it again
		return
	_since += dt
	_new = false
	flat.fat = 0.040
	flat.hover = false
	# held still for a moment, a finger with something in the hand carries it around over the table
	if _look >= 0 and _hand < 0 and _since > TAP and _far < STILL and (flat.state == FlatHands.CARRY or _shy and flat.state == FlatHands.FREE):
		_hand = _look
		_look = -1
		_at = _from
		flat.grip = true
	if _tap > 0:
		_tap -= 1
		flat.by_finger = true
		flat.at = view.to_view(_at)
		flat.grip = _tap > 0
	elif _hand >= 0:
		flat.at = view.to_view(_at)
	elif flat.state != FlatHands.OUT and flat.state != FlatHands.PUTTING or flat.state == FlatHands.HURL:
		flat.by_finger = false


## a call or a locked screen: open the hand, forget the fingers
func forget() -> void:
	_hand = -1
	_walk = -1
	_look = -1
	_hurl = -1
	_spin = -1
	_tap = 0
	hud.turn_down = false
	_new = false
	if flat:
		flat.grip = false
		flat.hurl = false
		flat.turning = false
		flat.walk = Vector2.ZERO
		flat.sprint = false
	hud.stick(Vector2.ZERO)
