extends HandJob
## Sauce on a flat dough. Keep pressing with a full ladle and a good splash runs out where you point; then its round back goes down on the dough
## and spreads it in circles from the middle outwards, by itself or wherever you move it. What is left in the ladle stays there: another press on a bare place
## pours more, on the sauce it only spreads. Any vessel with something liquid in it can be poured over it too.

const MOUSE := 0.55
const PRESS := 0.0015            # so deep the ladle's back sits in the sauce
const SPLASH := 48.0             # millilitres for one press out of a ladle, and as much again is on its way down by then
const CALM := 0.21               # metres a second, when it goes by itself
const BARE := 0.35               # less sauce than this is none, millimetres

var _d: Dough
var _at := Vector2.ZERO          # on the dough
var _want := Vector2.ZERO
var _last := Vector2.ZERO
var _tip := 0.0
var _down := 0.0                 # 0 up and pouring .. 1 on the dough
var _t := 0.0
var _hiss := 0.0
var _pour: HandJob
var _out := [1.0]
var _had := 0.0                  # sauce on it when you pressed
var _pours := false
var _aim := Vector3.ZERO
var _there := false              # it is above the place: before that it stays level, or the first of it runs out on the way, over the near edge


func title() -> String:
	return "pour" if f.hand().held and _wants_more(f.hand().held) else "spread"


## is anything to be poured here? Out of a ladle only where no sauce lies yet
func _wants_more(it: Item) -> bool:
	if not f.cook.kitchen.ask("pours", it):
		return false
	if it.kind != "ladle" or not is_instance_valid(_d) or not _pizzas().all.has(_d.id):
		return true
	var q := _d.global_transform.affine_inverse() * _aim
	return _pizzas().at(_d).sauce_at(Vector2(q.x, q.z)) < BARE


func motion() -> String:
	return "round"


func alone(_t: float) -> Vector2:
	if not is_instance_valid(_d) or _down < 1.0 or f.hand().held == null:
		return Vector2.ZERO
	var v := Pizzas.glide(_want, _pizzas().edge(_d, _want) - 0.052, CALM, _out, 0.040)
	var way := f.cook.facing().inverse() * (_d.global_basis * Vector3(v.x, 0, v.y))
	return Vector2(way.x, way.z) / MOUSE


func _pizzas() -> Pizzas:
	return f.cook.kitchen.get_node_or_null("Pizzas") as Pizzas


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or hit.is_empty() or _pizzas() == null or not (held.kind == "ladle" or f.cook.kitchen.ask("pours", held)):
		return null
	var d := _pizzas().under(hit.position)
	if d == null or hit.position.y > d.global_position.y + 0.10:
		return null
	_d = d
	_aim = hit.position
	return d


func begin(_on: Item, at: Vector3) -> void:
	var q := _d.global_transform.affine_inverse() * at
	_at = Vector2(q.x, q.z)
	_want = _at
	_last = _at
	_tip = 0.0
	_t = 0.0
	_down = 0.0
	_out[0] = 1.0
	_there = false
	_aim = at
	_had = _pizzas().at(_d).sauce_ml() if _pizzas().all.has(_d.id) else 0.0
	_pours = _wants_more(f.hand().held)
	if _pour == null:
		for j in f.jobs:
			if (j.get_script() as Script).resource_path.get_file() == "pour_soup.gd":
				_pour = j


func work_at() -> Vector3:
	return _d.global_position + Vector3.UP * 0.02 if is_instance_valid(_d) else f._spot


func near() -> float:
	return 0.30 if f.hand().held and f.hand().held.kind == "ladle" else 0.30          # its handle comes up towards you


func low() -> float:
	return 0.18


func frame(dt: float, drag: Vector2) -> Transform3D:
	var it := f.hand().held
	if it == null or not is_instance_valid(_d) or _d.holders:
		return f.hand().aim
	_t += dt
	var see := f.cook.facing()
	var by := _d.global_basis.inverse() * (see * Vector3(drag.x, 0, drag.y)) * MOUSE
	_want += Vector2(by.x, by.z)                              # it leaves the rim clean, unless you pour there
	_want = _want.limit_length(_pizzas().edge(_d, _want) - (0.050 if it.kind == "ladle" and _down > 0.0 else 0.012))
	_at = _at.lerp(_want, 1.0 - exp(-18.0 * dt))
	if it.kind == "ladle":
		_pours = _pours and f.cook.kitchen.ask("pours", it) and _pizzas().at(_d).sauce_ml() - _had < SPLASH
	else:
		_pours = f.cook.kitchen.ask("pours", it)
	var place := _d.global_transform * Vector3(_at.x, 0.0, _at.y)
	var back := see * Vector3(0.008, 0, -0.030) if it.kind == "ladle" else Vector3.ZERO      # it runs out towards you
	if not _there:
		var gap := it.global_position - _over(0.0, place + back).origin
		_there = Vector2(gap.x, gap.z).length() < 0.035 or _t > 0.9
	if _pours and _down < 0.05 and not _there:
		pass
	elif _pours and _down < 0.05:
		_tip = move_toward(_tip, 1.45 if it.kind == "ladle" else 1.75, dt * 1.9)
	else:
		_tip = move_toward(_tip, 0.0, dt * 6.0)
		if it.kind == "ladle" and _tip < 0.6:
			_down = move_toward(_down, 1.0, dt * 4.5)
	var over := _over(_tip, place + back)
	if it.kind != "ladle" or _down <= 0.0:
		return over
	var p := _pizzas().at(_d)
	var high := _d.global_position.y + p.top(_at) + it.deep() - PRESS
	var way := _at - _last
	if _down >= 1.0 and it.global_position.y < high + 0.012 and way.length() > 0.004:
		_pizzas().spread(_d, _last, _at)
		_last = _at
		_hiss -= dt
		if _hiss <= 0.0:
			_hiss = 0.30
			Sfx.play("paste", place, 0.28, 0.9)
	elif _down < 1.0:
		_last = _at
	# it leans back against the way it goes, so its round side glides over the sauce
	var level := Basis(Vector3.UP, f.cook.yaw + float(it.card.get("points", 0.0)))
	var on := Transform3D(level, Vector3(place.x, high, place.z))
	return over.interpolate_with(on, smoothstep(0.0, 1.0, _down))


func _over(tip: float, place: Vector3) -> Transform3D:
	return _pour._over(tip, place + Vector3.UP * (0.075 + 0.02 * tip))
