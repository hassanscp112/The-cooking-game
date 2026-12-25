extends HandJob
## The old walnut tree: put your hand on its trunk and shove. It gives a shiver, and nuts rain down. Hold, and you shove again.

const EVERY := 0.75

var _g: Gather
var _p: WildPatch
var _at := Vector3.ZERO
var _n := Vector3.BACK
var _t := 0.0
var _hit := false
var _left := false


func title() -> String:
	return "shove"


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or not hit.collider is StaticBody3D or absf(hit.normal.y) > 0.6:
		return null
	_g = f.cook.kitchen.get_node_or_null("Gather")
	if _g == null:
		return null
	var at: Vector3 = hit.position
	for p in _g.patches:
		if p.kind == "walnut":
			var t := Gather.trunk(p.at)
			if absf(Vector2(at.x - t.x, at.z - t.y).length() - t.z) < 0.12 and f._near(at):
				_p = p
				_at = at
				_n = Vector3(at.x - t.x, 0, at.z - t.y).normalized()
				_g.point_at(at)
				return _g.knob
	return null


func begin(_on: Item, _where: Vector3) -> void:
	_t = 0.0
	_hit = false
	_left = false
	_at.y = clampf(_at.y, Clearing.high(f.cook.place) + 1.05, f.cook.head.y - 0.12)


func work_at() -> Vector3:
	return _at


func near() -> float:
	return 0.62


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	h.mood = "press"
	var push := smoothstep(0.16, 0.24, _t) - smoothstep(0.30, 0.55, _t)      # back a little, then all your weight
	if not _hit and _t > 0.22:
		_hit = true
		_g.act("shake", [_p.number, f.cook.place, _p.shakes.size(), _g.day])
		Sfx.buzz(40)
		f.cook._bend_v -= _n * 0.9
	if _t > EVERY and not _left:
		_t = 0.0
		_hit = false
	var b := Basis(Vector3.UP.cross(_n), _n, Vector3.DOWN).orthonormalized()       # the palm against the bark, fingers up
	var palm := _at + _n * (0.035 + 0.09 * (1.0 - push) * smoothstep(0.0, 0.12, _t))
	return Transform3D(b, palm + Vector3.DOWN * 0.07)


func end(_moved: float, _seconds: float) -> void:
	_left = true


func busy() -> bool:
	return not (_left and _hit) or _t < 0.5
