extends HandJob
## The axe. Aim at the log on the block: the edge rests over the line where it will go in, and the wheel turns the log under it.
## Hold and the axe goes up; let go and it comes down. The longer you lift, the harder it hits. A click is a stroke by itself.
## With nothing on the block, a click at a log on the ground or in the pile hooks it with the axe and swings it up there.

const EDGE := Vector3(0, -0.150, 0.012)      # the middle of the edge, in the axe's own space
const LIFT := 0.44                           # seconds until it is all the way up
const DOWN := 0.135                          # and down again
const HIGH := 1.25                           # how far it goes up round the shoulders, radians: the hands stay in front of the eyes
const CLICK := 0.66                          # how high a short click lifts it, 0..1
const FAR := 0.90                            # how far from the wood one stands
const SNAP := 0.017                          # this near to the middle is the middle

enum { REST, UP, SWING, IN }

var _on: WoodPiece
var _pile: WoodStack                         # the log is still in there
var _state := REST
var _side := Vector2.RIGHT                   # the line in the log
var _d := 0.0
var _way := Vector3.FORWARD                  # from the cook to the wood, flat
var _at := Vector3.ZERO                      # where the edge goes in
var _up := 0.0
var _go := false                             # let go
var _t := 0.0
var _from := Transform3D()                   # where the axe really was when it started down, seen from the cook
var _sunk := 0.0
var _what := ""
var _slide := 0.0                            # moved sideways while it is up
var _along := 0.0
var _idle := false                           # nothing to do there: an axe is not for throwing


func _woods() -> Woods:
	return f.cook.kitchen.get_node_or_null("Woods")


func title() -> String:
	return "" if _idle else "split" if _on and _on.stands else "take"


func near() -> float:
	return 0.95 if _idle else 0.74


func glass() -> String:
	return "look" if _idle else "hand"


## out to the sides while the axe is up, or the sleeves hang in front of the log
func elbows() -> float:
	return 1.0 if sure() else 0.0


func sure() -> bool:
	return _state != REST


func fits(held: Item, hit: Dictionary) -> Item:
	_idle = false
	if held == null or held.kind != "axe":
		_unmark()
		return null
	var w := _woods()
	var o: Object = hit.get("collider")
	var there := w.standing()
	_pile = null
	var best: WoodPiece = o if o is WoodPiece and there.has(o) else null
	if best == null and o and (o == w.block or o is WoodPiece and w.on_block(hit.position)):
		for p in there:
			if best == null or p.global_position.distance_to(hit.position) < best.global_position.distance_to(hit.position):
				best = p
	if best and best._going <= 0.05 and f._near(best.global_position):
		if best != _on:
			_unmark()
		_on = best
		_aim(hit.position)
		return best
	_unmark()
	_on = null
	if there.is_empty() and w.block_top.origin.distance_to(f.cook.head) < 2.6:
		if o is WoodPiece and Woods.loose(o) and o.shape.slim() > 0.05 and w.block_top.origin.distance_to(o.global_position) < 3.2:
			_on = o
			return o if f._near(o.global_position) else held
		if o is WoodStack and o.what == "rounds" and not o.parts.is_empty():
			_pile = o
			return o.knob if f._near(o.knob.global_position) else held
	if (hit.is_empty() or not f._near(hit.position)) and f._friend(FlatHands.ARM) == null:
		_idle = true
		return held
	return null


func _unmark() -> void:
	if is_instance_valid(_on):
		_on.unmark()


## the line through the wood for a cook who stands here and points there
func _aim(p: Vector3) -> void:
	var c := f.cook.place
	_way = Vector3(_on.global_position.x - c.x, 0, _on.global_position.z - c.y).normalized()
	_side = _on.way_in(_way.cross(Vector3.UP))
	var q := _on.into_log(p)
	var s := _on.shape.span(_side)
	var mid := _side.dot(_on.mid)
	_d = clampf(_side.dot(q), s.x + 0.015, s.y - 0.015) if s.y - s.x > 0.03 else mid
	if absf(_d - mid) < SNAP:
		_d = mid
	if _on.gape > 0.0 and absf(_side.dot(Vector2(_on.crack.x, _on.crack.y))) > 0.75:     # the crack leads the eye, and the axe
		var turn := signf(_side.dot(Vector2(_on.crack.x, _on.crack.y)))
		_d = _on.crack.z * turn
		_side = Vector2(_on.crack.x, _on.crack.y) * turn
	_find_at()


func _find_at() -> void:
	var line := _side.orthogonal()
	var s := _on.shape.span(line)
	var q := _side * _d + line * (s.x + s.y) * 0.5
	_at = _on.global_transform * Vector3(q.x - _on.mid.x, _on.shape.half, q.y - _on.mid.y)


## The axe with its edge over the line, `high` metres above it, lifted by `up` radians round the shoulders
func _pose(high: float, up: float) -> Transform3D:
	var right := _way.cross(Vector3.UP)
	var b := Basis(right, Vector3.UP, -_way) * Basis(Vector3.RIGHT, 0.10)      # the hands a little higher than the head
	var t := Transform3D(b, _at + Vector3.UP * high - b * EDGE)
	if up <= 0.0:
		return t
	var c := f.cook
	var sh := Vector3(c.place.x, c.head.y - 0.20, c.place.y) + _way * 0.10
	var grip := t * Vector3(0, 0, 0.55)
	var cock := Basis(right, 1.02 * smoothstep(0.1, 1.0, up / HIGH))               # and the wrists lay it back behind the head
	t = Transform3D(cock * t.basis, grip + cock * (t.origin - grip))
	var r := Basis(right, up)
	var pull := 1.0 - 0.22 * smoothstep(0.0, 1.0, up / HIGH)
	return Transform3D(r * t.basis, sh + r * ((t.origin - sh) * pull))


# ---------------------------------------------------------------- only aiming

func hover(dt: float) -> Variant:
	if _on == null or not _on.stands:
		return null
	if absf(f.turn) > 0.001:
		_woods().act("turn", [_on.id, Basis(Vector3.UP, f.turn) * _on._go.basis])
	_on.mark(_side, _d)
	_both_hands(true)
	return _pose(0.030, 0.0)


## the left hand takes hold of the handle too, further up
func _both_hands(on: bool) -> void:
	var o := f.other()
	var axe := f.hand().held
	if on and axe and o.held == null:
		o.grip = _left_grip(axe)
		o.aim = axe.global_transform * o.grip
		f.cook.kitchen.grab(o, axe, o.grip)


func _left_grip(axe: Item) -> Transform3D:
	return Grips.best({grips = [{bar = Vector3(0, -0.007, 0.36), to = Vector3(0, -0.008, 0.27), r = 0.0155, back = Vector3(1, 0.05, 0), diag = 14.0}]}, -1.0, Vector3(0, -0.007, 0.32), Vector3(0, 0, 1))


# ---------------------------------------------------------------- the stroke

func begin(_o: Item, _p: Vector3) -> void:
	f.over = null                                            # it may be gone after the stroke
	_t = 0.0
	_up = 0.0
	_go = false
	_slide = 0.0
	_along = 0.0
	_what = ""
	_state = UP
	if _idle:
		_state = REST
		_at = f.cook.head - f.cook.gaze().z
	elif _on == null or not _on.stands:                         # hook it and swing it up
		var w := _woods()
		if _pile:
			w.act("hop", [_pile.number, f.cook.kitchen.new_id()])
		elif _on:
			w.act("climb", [_on.id])
		_at = w.block_top.origin + Vector3.UP * 0.35
		_state = REST


func work_at() -> Vector3:
	return _at + Vector3.DOWN * 0.10


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var axe := f.hand().held
	if _state == REST or not is_instance_valid(_on):
		_state = REST
		return f._in_hand(dt, f.hand())
	_step(dt)
	match _state:
		UP:
			if absf(f.turn) > 0.001:
				_woods().act("turn", [_on.id, Basis(Vector3.UP, f.turn) * _on._go.basis])
			_slide += drag.x * 0.45
			_along += drag.y
			_aim_again()
			_on.mark(_side, _d)
			_up = minf(1.0, _up + dt / LIFT)
			if _along > 0.10 and _up > 0.5:                   # swept down with the finger still on it
				_go = true
			_along = maxf(0.0, _along - dt * 0.3)
			if _go and _up >= CLICK:
				_state = SWING
				_t = 0.0
				_from = f.cook.global_frame().affine_inverse() * axe.global_transform
				_woods().prepare(_on, _side, _d)
				Sfx.play("whoosh", f.cook.head, 0.5 * _up)
		SWING:
			var s := minf(1.0, _t / DOWN)
			var way := _pose(0.0, HIGH * _ease_up(_up) * (1.0 - s * s))
			var t := (f.cook.global_frame() * _from).interpolate_with(way, smoothstep(0.0, 0.75, s))
			_exact(t)
			if s >= 1.0:
				_hit()
			return t
		IN:
			var hold := 0.13 if _what == "split" else 0.24
			_sunk = lerpf(_sunk, 0.26 if _what == "split" else 0.045 if _what == "crack" else 0.0, 1.0 - exp(-dt * 60.0))
			var t := _pose(-_sunk, 0.0)
			if _what == "crack" and _t > 0.10:                # stuck: it is worked loose
				var a := 0.10 * sin((_t - 0.10) * 46.0)
				t = Transform3D(t.basis * Basis(Vector3.RIGHT, a), t.origin)
			_exact(t)
			if _t > hold:
				_state = REST
				_t = 0.0
				if f.grip:                                      # still pressed: up it goes again
					f._go(FlatHands.CARRY)
			return t
	return _pose(0.030, HIGH * _ease_up(_up))


func _ease_up(x: float) -> float:
	return x * (2.0 - x)


func _aim_again() -> void:
	if absf(_slide) < 0.002:
		return
	var s := _on.shape.span(_side)
	_d = clampf(_d + _slide, s.x + 0.015, s.y - 0.015)
	_slide = 0.0
	_find_at()


## one or two steps, so that the arms have room to swing
func _step(dt: float) -> void:
	var c := f.cook
	var p := Vector2(_at.x, _at.z)
	var d := c.place - p
	var want := p + d.normalized() * FAR
	c.place = c.kitchen.room_for(c.place, c.place.move_toward(want, dt * 1.5), c.stride.feet)


## no easing on the way down: the axe is where it is
func _exact(t: Transform3D) -> void:
	f._r.set_to(f.cook.global_frame().affine_inverse() * t)


func _hit() -> void:
	_state = IN
	_t = 0.0
	_sunk = 0.0
	var power := lerpf(0.42, 1.0, smoothstep(0.30, 1.0, _up))
	_on.unmark()
	_what = _woods().strike(_on, _side, _d, power, _way)
	Sfx.buzz(35 if _what == "split" else 22)


func end(_moved: float, _seconds: float) -> void:
	_go = true


func busy() -> bool:
	return _state != REST
