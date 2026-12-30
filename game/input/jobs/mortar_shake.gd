extends HandJob
## A little bowl of spices over the mortar, over any other vessel or over food. A click lets a few fall, keep pressing and they trickle,
## pull down and they pour. Of chickpeas and other big things one wants many: the longer you press the more it leans.

const LEAN := 0.80               # it leans so far by itself while you press
const MORE := 0.60               # and big things in the end so much more

var _on: Item
var _spot := Vector3.ZERO        # on a piece of food: the place you meant
var _tip := 0.0
var _pull := 0.0
var _more := 0.0                 # so much more by now
var _most := 0.0
var _shown := Vector2.ZERO
var _t := 0.0
var _let := false


func title() -> String:
	return "pour"


func motion() -> String:
	return "down"


func fits(held: Item, hit: Dictionary) -> Item:
	var part := f.cook.kitchen.get_node_or_null("Mortars") as Mortars
	if held == null or hit.is_empty() or part == null or not part.stocks.has(held.id):
		return null
	var it := hit.collider as Item
	var v := it if it and it.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	if it and it != held and it.card.get("food", false) and not it.is_vessel() and (v == null or not part.beds.has(v.id)):
		_spot = hit.position
		return it
	if v == null or v == held or part.stocks.has(v.id) or v.round_part() < 0.06:
		return null
	return v


func begin(on: Item, _at: Vector3) -> void:
	_on = on
	_pull = 0.0
	_more = 0.0
	var part := f.cook.kitchen.get_node("Mortars") as Mortars
	_most = MORE * clampf(float(Crush.KINDS[part.stocks[f.hand().held.id].kind].one) / 1.2, 0.12, 1.0)
	_t = 0.0
	_let = false


func hover(_dt: float) -> Variant:
	return null


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	_pull = clampf(_pull + drag.y * 2.6, -LEAN, 0.75)
	if _t > 0.45:
		_more = move_toward(_more, _most, dt * 0.75)
	var goal := 0.0 if _let and _t > 0.42 else (LEAN + _pull + _more) * smoothstep(0.05, 0.30, _t)
	_shown = Glide.ease_to(_shown.x, _shown.y, goal, 0.16, dt)
	return _over(_shown.x + 0.05 * sin(_t * 26.0) * smoothstep(0.4, 0.7, _shown.x))


func _over(tip: float) -> Transform3D:
	var it := f.hand().held
	var see := f.cook.facing()
	var level := f._turned(_on.global_position, true)
	var to := (see * Vector3(-0.92, 0, -0.39)).normalized()
	var w: Array = it.card.solid[0].wall[-1]
	var b := Basis(Vector3.UP.cross(to).normalized(), tip) * level
	var lip := b * (level.inverse() * to * float(w[0]) + Vector3.UP * float(w[1]))
	if not _on.is_vessel():
		return Transform3D(b, Vector3(_spot.x, maxf(_spot.y, _on.global_position.y) + 0.09, _spot.z) - lip)
	var there := _on.global_position - to * minf(0.03, _on.round_part() * 0.4)
	if _on.card.has("hangs"):
		there += see * Vector3(0.05, 0, 0.13)
	there.y = f.cook.kitchen.rim_of(_on) + 0.055
	return Transform3D(b, there - lip)


func work_at() -> Vector3:
	return _on.global_position + Vector3.UP * minf(0.10, f.cook.kitchen.rim_of(_on) - _on.global_position.y) if _on.is_vessel() else _spot


func near() -> float:
	return 0.40


func low() -> float:
	return 0.16


func end(_moved: float, _seconds: float) -> void:
	_let = true


## a click still lets its few grains fall
func busy() -> bool:
	return _t < 0.42
