extends "res://input/jobs/pour_soup.gd"
## Away with it: aim at the ground beside you and keep pressing. It tips over by itself, all of it is out in a few seconds,
## and the pot is ready for the next meal. Let go, and what is left stays in it.

const HIGH := 0.66               # the lip is this high over the ground: a fall worth seeing

var _spot := Vector3.INF


func title() -> String:
	return "empty"


func help() -> Item:
	return null


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or hit.is_empty() or hit.collider is Item or hit.normal.y < 0.6 or not Item.near_ground(hit.position, 0.4) or f.cook.on_log:      # on a log one drinks it, see yum_eat.gd
		return null
	var l := f.cook.kitchen.get_node_or_null("Liquids") as Liquids
	if l == null or not l.brews.has(held.id) or not l.pours(held) and l.brews[held.id].pieces() == 0 and l.bits.of_things(held.id).is_empty():
		return null
	var feet := Vector2(f.cook.place.x, f.cook.place.y)
	var way := Vector2(hit.position.x, hit.position.z) - feet
	var p := feet + way.normalized() * clampf(way.length(), 0.62, 0.90)
	if f.cook.kitchen.table_gap(p) < 0.24:                   # not over the table, and not against the cart
		return null
	_spot = Vector3(p.x, Clearing.high(p), p.y)
	return held


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var two := f.hand().held.card.has("two")
	_tip = clampf(_tip + drag.y * 4.4 + dt * 2.6 * smoothstep(0.10, 0.45, _t), 0.0, 1.5 if f.hand().held.kind == "ladle" else 1.8 if two else 2.1)
	_shown = Glide.ease_to(_shown.x, _shown.y, _tip, 0.12, dt)
	f.cook.kitchen.get_node("Liquids").hurry(f.hand().held, 0.25)
	var off := Vector3(0.22, 0, 0.12) if two else Vector3(0.10, 0, 0)      # to your right, and it flies past in front of you
	return _over(_shown.x, _spot + Vector3.UP * HIGH + f.cook.facing() * off)


func work_at() -> Vector3:
	var two := f.hand().held != null and f.hand().held.card.has("two")
	return _spot + Vector3.UP * 0.30 + f.cook.facing() * Vector3(0.0 if two else -0.12, 0, 0)


## a short click puts it down there, full as it is
func end(moved: float, seconds: float) -> void:
	if seconds > 0.25 or moved > 0.05:
		return
	if f.empty.back != Vector3.INF:                          # where it stood before
		_spot = f.empty.back
	if not f.hand().held is Bucket:
		f.lay_at = _spot
		return
	for j in f.jobs:
		if j.get_script().resource_path.ends_with("/set_down.gd"):      # many jobs are called "put"
			j.begin(f.hand().held, _spot)
