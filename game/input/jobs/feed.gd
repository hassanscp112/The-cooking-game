extends HandJob
## Holds what is in your hand out to a horse. If it likes it, it is gone. If not, you hear about it.

const LONG := 0.62               # so far your arm goes
const TOO_LONG := 1.20           # metres
const THROUGH := 0.09            # its mouth is so far under the edge of the hood
const HANGS := 0.07              # and the cloth so far off its head
const FIST := 0.09               # so far your fingers stand out

var _horse: Horse
var _t := 0.0
var _said := false
var _spot := Vector3.ZERO        # in front of you, where it can get to


func title() -> String:
	return "feed"


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or hit.is_empty() or not hit.collider is HorseBody:
		return null
	if held is GiantEnd or held.card.has("ends") or held.card.get("long", 0.0) > 0.5 or held.skin.mesh and held.skin.mesh.get_aabb().get_longest_axis_size() > TOO_LONG:       # nobody holds a fish as long as an arm into its hood, or a pole or a board
		return null
	_horse = hit.collider.horse
	return held


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	_said = false
	_spot = _before(_horse.mouth())


## So that the end of the thing is at its mouth: neither what you hold nor your hand goes into the dark of the hood
func _before(mouth: Vector3) -> Vector3:
	var h := f.hand()
	var it := h.held
	var from := f.cook.head + Vector3(0, -0.35, 0)
	var to := mouth + Vector3(0, -0.03, 0) - from
	var way := to.normalized()
	var b := f._turned(mouth, false)
	var far := (b * h.use.origin).dot(way) + FIST
	for c in it.get_children():
		if c is CollisionShape3D:
			var t := Transform3D(b, Vector3.ZERO) * (c.transform as Transform3D)
			var box: AABB = c.shape.get_debug_mesh().get_aabb()
			far = maxf(far, (t * box.get_support((t.basis.inverse() * way).normalized())).dot(way))
	far += 0.0 if it.kind in Stable.LIKES else Stable.CAREFUL
	var long := to.length()
	var q := PhysicsRayQueryParameters3D.create(from, mouth, 1)
	var hit := f._space().intersect_ray(q)
	if hit and hit.collider is HorseBody and from.distance_to(hit.position) < long - THROUGH:      # you stand beside it: only as far as its hood hangs, not through it
		long = from.distance_to(hit.position) - HANGS
	return from + way * clampf(long - far, 0.28 - (b * h.use.origin).dot(way), LONG + h.grip.origin.length())      # your hand is no nearer to you with a long pan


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
	_spot = _spot.lerp(_before(_horse.mouth()), 1.0 - exp(-6.0 * dt))        # its head comes and goes
	return Transform3D(f._turned(_horse.mouth(), false), _spot)       # turned along the arm as if it reached all the way: close to you that would swing about


func work_at() -> Vector3:
	return _horse.mouth()


## you stay in front of its head
func near() -> float:
	return 0.95


## a click is enough: it stays out there until the horse has made up its mind
func busy() -> bool:
	return not _said and _t < 1.6 or _said and _t < 0.5
