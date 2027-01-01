extends HandJob
## Stirring the big pot: both hands go to the long ladle, and you draw circles. It is heavy: it comes slowly, then the soup takes it along.
## Circles of any size and speed will do. A straight pull moves it straight, and whoever holds still only holds on.
## A piece that swims where you press doesn't matter: it is stirred with the rest. Only a short click on it fishes it out.

const BELLY := 0.56              # over the ground: lower down one means the pot itself
const GAIN := 1.7                # metres of the bowl for a movement as long as the picture is high

var _on: BigLadle
var _to := Vector2.ZERO
var _v := Vector2.ZERO           # how fast the player moves, picture heights a second, smoothed
var _was := Vector2.ZERO
var _bend := 0.0                 # how fast that turns, radians a second
var _t := 0.0
var _mid := Vector3.ZERO
var _aims: Item                  # the piece that swims right where the player points
var _fish: Item                  # it was only a click on that one


func title() -> String:
	return "stir big"


func motion() -> String:
	return "round"


func alone(t: float) -> Vector2:
	return rounds(t, 0.42, 2.2)


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty():
		return null
	var it: Object = hit.collider
	_aims = it if it is Item and it.afloat and it.inside is BigPot else null
	if _aims:
		it = _aims.inside
	if it is BigLadle and it.pot:
		return it
	var place := f.cook.kitchen.get_node_or_null("BigPot") as BigPotPlace
	if not it is BigPot or place == null or place.ladle.pot == null:
		return null
	var out: Vector3 = hit.position - it.global_position     # its belly from outside: there it is lifted, see moves/
	return null if _aims == null and out.y < BELLY and hit.normal.dot(Vector3(out.x, 0, out.z).normalized()) > 0.3 else place.ladle


func begin(on: Item, _at: Vector3) -> void:
	_on = on
	_to = _on.p
	_v = Vector2.ZERO
	_was = Vector2.ZERO
	_bend = 0.0
	_t = 0.0
	_fish = null


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if not is_instance_valid(_on):                           # the whole pot is gone, as when a new cart begins
		return f.hand().aim
	_v = _v.lerp(drag / maxf(dt, 0.001), 1.0 - exp(-12.0 * dt))
	var fast := _v.length()
	if fast > 0.06 and _was.length() > 0.06:
		_bend = lerpf(_bend, clampf(_was.angle_to(_v) / maxf(dt, 0.001), -12.0, 12.0), 1.0 - exp(-5.0 * dt))
	else:
		_bend *= exp(-3.0 * dt)
	_was = _v
	var h := f.hand()
	var there := _on.hand_at(f.cook, 1.0)
	h.grip = _on.hand_on(1.0)
	h.reach_to = _on
	h.near = smoothstep(0.12, 0.02, h.aim.origin.distance_to(there.origin))
	h.mood = "steady" if h.near > 0.85 else "reach"
	var way := f.cook.facing() * Vector3(drag.x, 0, drag.y) * GAIN
	var turns := smoothstep(0.7, 2.2, absf(_bend)) * smoothstep(0.04, 0.12, fast)
	var hard := smoothstep(0.03, 0.55, fast)
	_to += Vector2(way.x, way.z)
	_to = _to.lerp(_on.p, 1.0 - exp(-dt * (6.0 * turns + 2.5 * (1.0 - hard))))
	_to = _on.p + (_to - _on.p).limit_length(BigLadle.LEAD * 1.2)
	if h.near > 0.3 or _t > 0.4:
		_on.pull(_to, -signf(_bend) * turns * hard)
	return there


func left(_dt: float) -> Variant:
	var o := f.other()
	if not is_instance_valid(_on):
		return null
	var there := _on.hand_at(f.cook, -1.0)
	o.grip = _on.hand_on(-1.0)
	o.reach_to = _on
	o.near = smoothstep(0.12, 0.02, o.aim.origin.distance_to(there.origin))
	o.mood = "steady" if o.near > 0.85 else "reach"
	return there


func work_at() -> Vector3:
	var see := f.cook.facing()
	if is_instance_valid(_on):
		_mid = _on.pot.global_position
	return _mid + Vector3.UP * 0.95 + (see.z * 0.10 + see.x * 0.05)      # the pot and both hands


func near() -> float:
	return 1.02


func end(moved: float, seconds: float) -> void:
	_fish = _aims if is_instance_valid(_aims) and _aims.afloat and seconds < 0.22 and moved < 0.03 else null
	if is_instance_valid(_on):
		_on.let_go()
	for h in f.cook.hands:
		h.reach_to = null
		h.mood = "rest"


func grabs() -> Item:
	return _fish if is_instance_valid(_fish) else null
