extends HandJob
## Looking after a fish at the fire with an empty hand. Keep pressing and both hands have the ring by its rim, like a wheel:
## to the side turns it round its pole, so the other side of the fish gets the fire and you see how brown this one is.
## Up and down pushes it closer or pulls it back. A short click takes the fish out.

const REACHES := 0.75            # metres for a movement as high as the picture
const TURNS := 4.6               # radians for one to the side

var _stand: Seafood.Stand
var _far := 0.0
var _turn := 0.0
var _way := 0.0                  # which way it was turned last
var _t := 0.0


func title() -> String:
	return "tend"


func motion() -> String:
	return "side"


func _sea() -> Seafood:
	return f.cook.kitchen.get_node_or_null("Seafood") as Seafood


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or _sea() == null or not hit.collider is Carp:
		return null
	return hit.collider if _sea().stand_of(hit.collider) else null


func begin(on: Item, _at: Vector3) -> void:
	_stand = _sea().stand_of(on)
	_far = _stand.far
	_turn = _stand.turn
	_way = 0.0
	_t = 0.0


func work_at() -> Vector3:
	return _stand.foot(_stand.shown_far, _stand.shown_lean) * Vector3(0, Seafood.TALL - 0.03, 0)


func low() -> float:
	return 0.36


func near() -> float:
	return 0.46


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	h.mood = "press"
	h.push = 0.0
	if _stand.fish and _t > 0.16:
		# away from you is towards the fire, if you stand behind it; from the side it is the other way about
		var way := f.cook.facing().inverse() * -_stand.out()
		var flat := Vector2(way.x, way.z)
		flat = flat.normalized() if absf(flat.y) > 0.35 else Vector2(0, -1 if flat.y <= 0.0 else 1)
		_far = clampf(_far - drag.y * signf(flat.y) * REACHES, Seafood.NEAR, Seafood.FAR)
		var was := roundi(_turn / PI)
		_turn += drag.x * TURNS
		if absf(drag.x) > 0.0005:
			_way = signf(drag.x)
		if roundi(_turn / PI) != was:
			Sfx.play("iron", _stand.fish.global_position, 0.25, 1.3)
			Sfx.buzz(12)
		_sea().tend(_stand, _far, _turn, smoothstep(0.16, 0.40, _t))
	h.squeeze = 0.8
	return _stand.rim_hold(f, 1.0)


func left(_dt: float) -> Variant:
	var o := f.other()
	o.reach_to = null
	o.mood = "press"
	o.push = 0.0
	return _stand.rim_hold(f, -1.0)


func end(moved: float, seconds: float) -> void:
	f.hand().push = 0.0
	f.hand().mood = "rest"
	if _stand.fish == null:
		return
	# it comes to rest with one side to the fire: the one that is nearer, or the next one if it was already on its way
	var on := _turn / PI
	_sea().tend(_stand, _far, PI * roundf(on + 0.25 * _way), 0.0, true)
	if seconds < 0.22 and moved < 0.03:
		f._start_take.call_deferred(_stand.fish)
