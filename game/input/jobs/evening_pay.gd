extends HandJob
## The jar in your hand over the bowl of something a traveler brought: press, and it is tipped until coins run out of it.
## Let go, and it stops. How many run out, evening/gifts.gd sees by itself from how the jar is held.

const OVER := 0.13               # its mouth this high over the bowl
const TIPPED := 1.95             # radians

var _g: Gifts
var _slot := -1
var _t := 0.0
var _after := 0.0


func title() -> String:
	return "pay"


func _gifts() -> Gifts:
	var e := f.cook.kitchen.get_node_or_null("Evening") as Evening
	return e.gifts if e else null


func fits_place(held: Item, hit: Dictionary) -> bool:
	if held == null or held.kind != "jar" or hit.is_empty() or not f._near(hit.position):
		return false
	_g = _gifts()
	var i := _g.at_hit(hit) if _g else -1
	if i < 0 or _g.left(i) == 0 or _g.evening.coins == 0:
		return false
	_slot = i
	return true


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	_after = 0.0


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var done := _g.left(_slot) == 0 or _g.evening.coins == 0
	_after += dt if done else 0.0
	var k := smoothstep(0.10, 0.42, _t) * (1.0 - smoothstep(0.0, 0.25, _after - 0.12))
	var lean := TIPPED * k
	var side := f.cook.facing().x                            # it is tipped to your left, so you see the coins fall
	side = Vector3(side.x, 0, side.z).normalized()
	var b := Basis(side.cross(Vector3.UP).normalized(), -lean) * Basis(Vector3.UP, f.cook.yaw)
	if (b.y as Vector3).dot(side) > 0.0:
		b = Basis(side.cross(Vector3.UP).normalized(), lean) * Basis(Vector3.UP, f.cook.yaw)
	var bowl := _g.bowl_at(_slot)
	var mouth := bowl + Vector3.UP * (OVER + 0.10 * (1.0 - k)) + side * 0.03
	return Transform3D(b, mouth - b.y * Purse.MOUTH)


func work_at() -> Vector3:
	return _g.bowl_at(_slot) + Vector3.UP * 0.08


func near() -> float:
	return 0.72


func low() -> float:
	return 0.25


func busy() -> bool:                                     # a click pours for a moment longer
	return _t < 1.15 and _after < 0.3
