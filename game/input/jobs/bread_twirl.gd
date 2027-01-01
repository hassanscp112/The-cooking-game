extends HandJob
## Dough on a stick over a fire. Hold it out over the flames: to the side turns it between your fingers, away pushes it into the heat, towards you
## pulls it back. A stick that stands by the fire is turned the same way with an empty hand; a click takes it.

const TURNS := 7.0               # radians for a movement as long as the picture is high
const REACHES := 0.75            # metres
const TILT := 0.28               # its handle is lifted so far, radians
const ACROSS := 1.05             # and it comes in from your right, so that you see the bread from its side, radians
const OVER := Vector2(0.04, 0.88)            # from the middle of the fire, metres: in the flames .. beside them
const HIGH := Vector2(0.56, 0.52)            # and so high there
const ROLLS := 0.55              # radians the wrist goes along before the fingers take the stick anew

var _b: BreadStick
var _out := 0.3
var _soft := 0.3
var _soft_v := 0.0
var _spin := 0.0
var _spin_v := 0.0
var _to := 0.0
var _side := Vector3.BACK        # from the fire to you
var _told := 0.0
var _here := Vector3.ZERO        # any other fire: over this place
var _camp := true
var _t := 0.0


func _sticks() -> Sticks:
	var b := f.cook.kitchen.get_node_or_null("Bakery") as Bakery
	return b.sticks if b else null


func title() -> String:
	return "turn"


func motion() -> String:
	return "side"


func alone(_t: float) -> Vector2:
	return Vector2(0.12, 0)


func fits(held: Item, hit: Dictionary) -> Item:
	if _sticks() == null:
		return null
	if held == null:
		return hit.collider if hit and hit.collider is BreadStick and hit.collider.stands and not hit.collider.bare() else null
	if not held is BreadStick or held.bare():
		return null
	return held if f.working() or _aims(hit) else null


## you look into the camp fire, or at something else that is hot enough
func _aims(hit: Dictionary) -> bool:
	var c := f.cook
	var a := c.camera.project_ray_origin(f.at)
	var n := c.camera.project_ray_normal(f.at)
	var m := Clearing.FIRE + Vector3.UP * 0.28
	var p := a + n * maxf((m - a).dot(n), 0.0)
	_camp = p.distance_to(m) < 0.36 and Vector2(c.place.x - m.x, c.place.y - m.z).length() < 2.1 and Clearing.fire_power() > 0.05
	if _camp:
		return true
	if hit.is_empty() or not f._near(hit.position) or Vector2(hit.position.x - m.x, hit.position.z - m.z).length() < 1.3:
		return false
	_here = hit.position + Vector3.UP * 0.12
	return Heat.at(c.kitchen, _here) > 0.30


func begin(on: Item, _at: Vector3) -> void:
	_b = on
	_spin = _b.spin
	_to = _spin
	_spin_v = 0.0
	_out = 0.52
	_soft = 0.80
	_soft_v = 0.0
	_told = 0.0
	_t = 0.0
	var c := f.cook
	var from := Clearing.FIRE if _camp else _here
	_side = Vector3(c.place.x - from.x, 0, c.place.y - from.z).normalized()


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if not is_instance_valid(_b):
		return f.hand().aim
	_to += drag.x * TURNS
	var e := Glide.ease_to(_spin, _spin_v, _to, 0.08, dt)
	_spin = e.x
	_spin_v = e.y
	_told += dt
	_sticks().spin(_b, _spin, _told > 0.1 and absf(_spin_v) > 0.01)
	if _told > 0.1:
		_told = 0.0
	if f.hand().held == null:
		return _by_its_handle()
	_out = clampf(_out + drag.y * REACHES, OVER.x, OVER.y)
	var o := Glide.ease_to(_soft, _soft_v, _out, 0.12, dt)
	_soft = o.x
	_soft_v = o.y
	var share := inverse_lerp(OVER.x, OVER.y, _soft)
	var mid := Clearing.FIRE + _side * _soft + Vector3.UP * lerpf(HIGH.x, HIGH.y, share)
	if not _camp:
		mid = _here + _side * (_soft - 0.3)
	var z := (_side.rotated(Vector3.UP, ACROSS * f.hand().side) * cos(TILT) + Vector3.UP * sin(TILT)).normalized()
	var roll := _wrist(_spin)
	var x := Vector3.UP.cross(z).normalized()
	var b := Basis(x, z.cross(x), z)
	var s := _b.span()
	return Transform3D(b, mid - z * (s.x + s.y) * 0.5 + b.y * 0.003 * sin(roll * 2.0))


## the hand goes along a little, then the fingers let go and take it again
func _wrist(a: float) -> float:
	return pingpong(a, ROLLS * 2.0) - ROLLS


## the stick stands: the hand takes it a little below the middle and turns it
func _by_its_handle() -> Transform3D:
	var t := _b.global_transform
	var h := f.hand()
	var z := -t.basis.z
	var out := h.clasp(t * Vector3(0, 0, -0.10), z, 0.0085)
	return Transform3D(Basis(z, _wrist(_spin) * 0.6) * out.basis, t * Vector3(0, 0, -0.10) + Basis(z, _wrist(_spin) * 0.6) * (out.origin - t * Vector3(0, 0, -0.10)))


## you crouch by the fire: the other hand lies on your knee
func left(_dt: float) -> Variant:
	var c := f.cook
	var o := f.other()
	if o.held:
		return null
	o.mood = "rest"
	o.push = 0.0
	o.reach_to = null
	var p := c.head + c.facing() * Vector3(o.side * 0.20, -0.52, -0.20)
	var z := (c.shoulder(o.side) - p + c.facing() * Vector3(o.side * 0.15, -0.10, 0.10)).normalized()
	var y := (Vector3.UP - c.facing().z * 0.6)
	y = (y - z * y.dot(z)).normalized()
	return [Transform3D(Basis(y.cross(z), y, z), p), 0.30]


func hover(_dt: float) -> Variant:
	return null


func lights() -> bool:
	return f.hand().held == null


func work_at() -> Vector3:
	if not is_instance_valid(_b):
		return f._spot
	var s := _b.span()
	return _b.global_transform * Vector3(0, 0, lerpf((s.x + s.y) * 0.5, 0.0, 0.22))      # a little towards the hand, or you wouldn't see it


func near() -> float:
	return 0.42


func low() -> float:
	return 0.74


func pace() -> float:
	return 0.22


func end(moved: float, seconds: float) -> void:
	f.hand().mood = "rest"
	f.hand().push = 0.0
	if not is_instance_valid(_b):
		return
	_sticks().spin(_b, _spin)
	if f.hand().held == null and seconds < 0.22 and moved < 0.03:
		f._start_take.call_deferred(_b)
