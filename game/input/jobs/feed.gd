extends HandJob
## Holds what is in your hand out to a horse. If it likes it, it is gone. If not, you hear about it.

const LONG := 0.62               # so far your arm goes

var _horse: Horse
var _t := 0.0
var _said := false
var _spot := Vector3.ZERO        # in front of you, where it can get to


func title() -> String:
	return "feed"


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or hit.is_empty() or not hit.collider is HorseBody:
		return null
	if held is GiantEnd or held.card.get("long", 0.0) > 0.5:       # nobody holds a fish as long as an arm into its hood
		return null
	_horse = hit.collider.horse
	return held


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	_said = false
	var from := f.cook.head + Vector3(0, -0.35, 0)
	_spot = from + (_horse.mouth() + Vector3(0, -0.03, 0) - from).limit_length(LONG + f.hand().grip.origin.length())      # your hand is no nearer to you with a long pan


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var it := f.hand().held
	if it == null:                                           # it has it already
		return f.hand().aim
	var home := _horse.get_parent() as Stable
	home.tempt(_horse, it)
	if not _said and _t > 0.35 and (home.reaches(_horse, it) or _t > 1.3):
		_said = true
		home.offer(_horse, it)
	if f.hand().held == null:                                # taken out of the hand
		return Transform3D(f.hand().aim.basis, _spot)
	return Transform3D(f._turned(_spot, false), _spot)       # turned along the arm, so the wrist stays straight


func work_at() -> Vector3:
	return _horse.mouth()


## a click is enough: it stays out there until the horse has made up its mind
func busy() -> bool:
	return not _said and _t < 1.6 or _said and _t < 0.5
