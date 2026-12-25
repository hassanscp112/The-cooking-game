extends HandJob
## The day is over when you say so: an empty hand reaches up to a burning lantern of the cart and turns its flame down until it is out.
## Let go before that and it burns on.

const LONG := 1.0                # seconds one holds it; pulling down is quicker

var _e: Evening
var _i := 0
var _lamp := Vector3.ZERO
var _from := Vector3.BACK        # from the lantern towards you
var _low := 0.0                  # how far the flame is down
var _t := 0.0
var _out := false


func title() -> String:
	return "lantern"


func motion() -> String:
	return "down"


func fits_place(held: Item, hit: Dictionary) -> bool:
	if held or hit.is_empty() or not hit.collider is Evening.Lamp or not f._near(hit.collider.global_position):
		return false
	_e = f.cook.kitchen.get_node_or_null("Evening") as Evening
	if _e == null or not _e.burns():
		return false
	_i = hit.collider.i
	_lamp = hit.collider.global_position
	return true


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	_low = 0.0
	_out = false
	_from = ((f.cook.head - _lamp) * Vector3(1, 0, 1)).normalized()
	Sfx.play("iron", _lamp, 0.4, 1.3)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if _t > 0.28 and not _out:
		_low = minf(1.0, _low + dt / LONG + maxf(0.0, drag.y) * 1.4)
		if _low >= 1.0:
			_out = true
			_e.douse(_i)
		else:
			Night.first = _i
			_e.dims = 0.55 * _low
	var h := f.hand()
	h.mood = "press"
	h.reach_to = null
	h.squeeze = 0.75
	var z := (_from * 0.75 + Vector3.DOWN * 0.8).normalized()          # it points up at the glass
	var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z) * Basis(Vector3.BACK, -0.9 * _low), _lamp + _from * 0.105 + Vector3.DOWN * (0.10 + 0.03 * _low))


func work_at() -> Vector3:
	return _lamp + Vector3.DOWN * 0.10


func near() -> float:
	return 0.85


func end(_moved: float, _seconds: float) -> void:
	f.hand().squeeze = 0.0
	f.hand().mood = "rest"
