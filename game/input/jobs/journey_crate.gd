extends HandJob
## A crate that waits on the ground because the cart was full, and now there is room for it: hold the button on it, and both hands lift it over to its
## place, with all that is in it. A click takes one thing out, as from every crate. See Journey.lift_crate()

const HOLD := 0.35               # seconds until it comes up

var _j: Journey
var _what := ""
var _gives: Item
var _takes: Item
var _t := 0.0
var _asked := false
var _up := Transform3D()
var _to := Transform3D()
var _over := true


func title() -> String:
	return "take" if _gives else "lift"


func motion() -> String:
	return "hold"


func last() -> bool:
	return true


func fits(held: Item, hit: Dictionary) -> Item:
	return _gives if fits_place(held, hit) else null


func fits_place(held: Item, hit: Dictionary) -> bool:
	_gives = null
	if not Journey.on or held or f.second() or hit.is_empty() or not f._near(hit.position):
		return false
	var c := (f.cook.kitchen.get_node("Pantry") as Pantry).crate_of(hit.collider)
	if c == null:
		return false
	_j = f.cook.kitchen.get_node("Journey")
	if _j.crate_goes(c.kind) < 0:
		return false
	_what = c.kind
	_gives = c.gives(hit.position)
	_up = c.global_transform
	_j.crate_aim(_what)
	return true


func glass() -> String:
	return "look"


func lights() -> bool:
	return _gives != null


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	_asked = false
	_over = false
	_takes = null
	_to = _j._places()[_j.crate_goes(_what)]


func lost() -> bool:
	return _j.pantry().crate(_what) == null


## you go along with it, from before the one place to before the other
func stands() -> Variant:
	var p := _up.origin
	return Vector2(p.x, maxf(p.z + 0.62, 1.28 if p.x > -2.95 else 0.0)) if _t >= HOLD else null


func work_at() -> Vector3:
	return _up.origin + Vector3.UP * 0.08


func near() -> float:
	return 0.66


func low() -> float:
	return 0.25


func pace() -> float:
	return 0.14


func sure() -> bool:
	return true


func knows_its_way() -> bool:
	return true


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	if _t >= HOLD and not _asked:
		_asked = true
		f.done["lift"] = true
		_j.lift_crate(_what)
	var now: Variant = _j.crate_up(_what)
	if now != null:
		_up = now
	elif _asked and _t > HOLD + 0.8:                          # it stands there, or somebody was faster
		_over = true
	return _on(f.hand())


## a hand at each end of it, over its rim
func _on(h: Hand) -> Transform3D:
	var x := _up.basis.x * signf(_up.basis.x.dot(f.cook.facing().x)) * h.side
	return h.clasp(_up.origin + x * Pantry.HALF.x + Vector3.UP * Pantry.HALF.y * 1.7, _up.basis.z, 0.012)


func left(_dt: float) -> Variant:
	return [_on(f.other()), 0.12 if _t < HOLD else 0.03] if _t > 0.12 else null


func end(_moved: float, _seconds: float) -> void:
	_takes = _gives if not _asked and is_instance_valid(_gives) else null
	for h in [f.hand(), f.other()]:
		h.mood = "rest"
		h.push = 0.0


func grabs() -> Item:
	return _takes


func busy() -> bool:
	return _asked and not _over
