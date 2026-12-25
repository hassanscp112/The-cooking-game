extends HandJob
## Looking after a fish at the fire with an empty hand. Keep pressing and it leans back towards you, so you see how brown its inside is.
## Push it closer or pull it back, and a pull to the side turns it upside down. A short click takes it off its stakes.

const REACHES := 0.75            # metres for a movement as high as the picture
const TURN := 0.26               # so far to the side turns it over, of the picture's height

var _stand: Seafood.Stand
var _far := 0.0
var _side := 0.0
var _t := 0.0
var _turned := false
var _took := false


func title() -> String:
	return "tend"


func _sea() -> Seafood:
	return f.cook.kitchen.get_node_or_null("Seafood") as Seafood


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or _sea() == null or not hit.collider is Carp:
		return null
	return hit.collider if _sea().stand_of(hit.collider) else null


func begin(on: Item, _at: Vector3) -> void:
	_stand = _sea().stand_of(on)
	_far = _stand.far
	_side = 0.0
	_t = 0.0
	_turned = false
	_took = false


func work_at() -> Vector3:
	return _stand.foot(_stand.shown_far, _stand.shown_lean) * Vector3(0, 0.33, 0)


func low() -> float:
	return 0.36


func near() -> float:
	return 0.42


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	h.mood = "press"
	h.push = 0.0
	if _stand.fish and _t > 0.16:
		# away from you is towards the fire, if you stand behind it; from the side it is the other way about
		var way := f.cook.facing().inverse() * -_stand.out()
		var flat := Vector2(way.x, way.z)
		flat = flat.normalized() if flat.length() > 0.5 else Vector2(0, -1)
		_far -= drag.dot(flat) * REACHES
		_far = clampf(_far, Seafood.NEAR, Seafood.FAR)
		_side += drag.dot(flat.orthogonal())
		if absf(_side) > TURN and not _turned:
			_turned = true
			Sfx.play("soft", _stand.fish.global_position, 0.6, 1.05)
			Sfx.buzz(15)
			_stand.turn = 0.0 if _stand.turn > 1.0 else PI
		_sea().tend(_stand, _far, _stand.turn, smoothstep(0.16, 0.40, _t))
	h.squeeze = 0.35
	return _hold(1.0)


## a hand over its upper edge that pulls it back, the thumb on its inside
func _hold(side: float) -> Transform3D:
	var g := _stand.foot(_stand.shown_far, _stand.shown_lean)
	var right := signf((g.basis.inverse() * f.cook.facing().x).x)          # which way along the fish is your right
	var top := g * Vector3(right * side * 0.095, Seafood.TALL + 0.115, -0.024)
	var z := (g.basis.y * 0.75 + g.basis.z * 0.65).normalized()             # from the fingers to the wrist
	var y := (g.basis.y * 0.65 - g.basis.z * 0.75).normalized()             # the back of the hand
	z = (z + f._arm(top, side).normalized() * 0.8).normalized()
	y = (y - z * y.dot(z)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), top + y * 0.022 + z * 0.045)


func left() -> Dictionary:
	return {at = _hold(-1.0), mood = "press", push = 0.0, within = maxf(0.05, 0.30 - _t)}


func end(moved: float, seconds: float) -> void:
	f.hand().push = 0.0
	f.hand().mood = "rest"
	if _stand.fish == null:
		return
	_sea().tend(_stand, _far, _stand.turn, 0.0, true)
	if seconds < 0.22 and moved < 0.03:
		_took = true
		f._start_take.call_deferred(_stand.fish)
