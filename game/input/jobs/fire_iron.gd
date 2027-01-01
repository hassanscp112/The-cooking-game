extends HandJob
## The iron in the embers of the spit and of the shawarma tower: push it in and the fire blazes up, draw it out and it sinks under its ash.
## Point at the iron or simply into the embers. A click goes one notch further: gentle, good, fierce, and from there back to gentle.
## Hold, and the fire rises slowly until you let go (a fierce one sinks). Or move: away from you or the way
## the iron points is more, towards you or back is less.

const NOTCHES := [0.0, 0.5, 1.0]
const CLICK := 0.30              # seconds, a shorter press is a click
const CALM := 0.42               # of all the way in a second, by itself
const QUICK := 2.8               # the same after a click
const MOUSE := 2.6               # of all the way, for a movement as high as the picture
const LEADS := 0.012             # so much movement, and your hand leads
const STAYS := Vector2(0.15, 0.85)      # After a click the hand stays at it until your head has come down and you look at the iron, or the next click would hit
                                 # something else. Seconds: at least, at most. Whoever looks away or clicks again meanwhile doesn't wait
const WIDE := 0.085              # metres one may aim beside it

var _on: FireIron
var _y := 0.0
var _way := 1.0
var _aside := 0.0               # how much it points to the side, as you see it: -1 to your left, 0 away from you
var _t := 0.0
var _moved := 0.0
var _go := -1.0                  # a click: until here
var _said := 0.0
var _still := 0.0
var _looks := 0.0
var _down := false
var _free := false               # the other hand is full: then only the iron itself is meant, not the embers over which one holds something
var _grip := Transform3D()


func title() -> String:
	return "fire"


func motion() -> String:
	return "fro"


func spare(_held: Item) -> bool:
	_free = true
	return true


func fits(held: Item, hit: Dictionary) -> Item:
	var only := _free
	_free = false
	if held or hit.is_empty():
		return null
	if hit.collider is FireIron:
		return hit.collider if hit.collider.on and hit.collider.on.here else null
	if only:
		return null
	for p: Turner in f.cook.kitchen.who("iron_for"):
		var i := p.iron_for(hit)
		if i == null and p.here and p.iron and not hit.collider is Item and _beside(p.iron, hit.position):
			i = p.iron
		if i:
			return i
	return null


## do you point a little beside it, with nothing before it?
func _beside(i: FireIron, what: Vector3) -> bool:
	var from := f.cook.head
	if from.distance_to(i.global_position) > 2.0:
		return false
	var g := i.global_transform
	var p := Geometry3D.get_closest_points_between_segments(from, from + (what - from) * 1.2, g * Vector3(0, 0, FireIron.GRIP), g * Vector3(0, 0, -FireIron.SLIDES[i.kind] - FireIron.GRIP))
	return p[0].distance_to(p[1]) < WIDE and from.distance_to(p[0]) < from.distance_to(what) + 0.05


func begin(on: Item, _at: Vector3) -> void:
	_on = on
	_y = _on.on.goal
	_way = -1.0 if _y > 0.97 else 1.0
	_t = 0.0
	_moved = 0.0
	_go = -1.0
	_said = 0.0
	var d := f.cook.camera.global_basis.inverse() * -_on.global_basis.z
	_aside = d.normalized().x
	var inv := _on.global_basis.inverse()
	_grip = Grips.best(_on.card, f.hand().side, Vector3.ZERO, inv * f._arm(_on.handle().origin, f.hand().side))


func lost() -> bool:
	return not is_instance_valid(_on) or not _on.on.here


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var push := drag.x * _aside - drag.y
	_moved += absf(push)
	if _go >= 0.0:
		if f.grip and not _down:
			_go = _next(_go)
		_down = f.grip
		_looks += drag.length()
		_still = _still + dt if _y == _go else 0.0
		_y = move_toward(_y, _go, dt * QUICK)
	elif _moved > LEADS:
		_y = clampf(_y + push * MOUSE, 0.0, 1.0)
	elif _t > CLICK:
		_y = clampf(_y + _way * CALM * dt, 0.0, 1.0)
	_said -= dt
	if absf(_y - _on.on.goal) > 0.004 and _said <= 0.0:
		_said = 0.07
		_on.on.stir(_y)
	_on.on.goal = _y
	var h := f.hand()
	h.reach_to = _on
	h.mood = "fist"
	h.push = 0.5
	return _on.handle() * _grip


func work_at() -> Vector3:
	return _on.watched()                                     # and there you still look when it is over: a click more finds the iron again


func near() -> float:
	return 0.68


func low() -> float:
	return 0.10


func end(moved: float, seconds: float) -> void:
	if moved < 0.03 and seconds < CLICK:
		_go = _next(_y)
		_still = 0.0
		_looks = 0.0
		_down = false
	else:
		_on.on.stir(_y)
		_rest()


static func _next(from: float) -> float:
	for n: float in NOTCHES:
		if n > from + 0.13:
			return n
	return 0.0


func _looks_at_it() -> bool:
	var c := f.cook
	return (-c.gaze().z).angle_to(_on.watched() - c.head) < 0.03 and c._bend_v.length() < 0.10


func busy() -> bool:
	if _go < 0.0:
		return false
	if not lost():
		if _y != _go or _still < STAYS.x or _still < STAYS.y and _looks < 0.02 and not _looks_at_it():
			return true
		_on.on.stir(_go)
	_go = -1.0
	_rest()
	return false


func forget() -> void:
	_go = -1.0


func _rest() -> void:
	var h := f.hand()
	h.reach_to = null
	h.push = 0.0
	h.mood = "rest"
