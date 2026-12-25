extends HandJob
## A friend has something big on the line: take them round the waist with both hands and pull along, down towards you. Whoever comes later holds on to the
## last one in the row.

var rod: FishingRod
var _mate: Cook
var _pull := 0.0
var _said := 0.0
var _on := false


func title() -> String:
	return "hold on"


func motion() -> String:
	return "down"


func fits(held: Item, _hit: Dictionary) -> Item:
	if held:
		return null
	if _on:
		return rod
	var o := f._friend(1.7)
	if o == null:
		return null
	var part: Fishing = f.cook.kitchen.get_node_or_null("Fishing")
	for r in part.rods if part else ([] as Array[FishingRod]):
		if r.state == FishingRod.FISH and r.holders and (r.holders[0].cook == o or o.peer in r.crew):
			rod = r
			_mate = r.mate_of(f.cook.peer)
			return rod
	return null


func walks() -> bool:
	return true


func begin(_what: Item, _at: Vector3) -> void:
	_on = true
	_pull = 0.25
	rod.fishing.hold_on(rod, true)
	Sfx.play("grab", _mate.head + Vector3.DOWN * 0.6, 0.8)


func _there() -> bool:
	if not is_instance_valid(rod) or rod.state != FishingRod.FISH:
		return false
	_mate = rod.mate_of(f.cook.peer)                         # somebody before you may have let go
	return is_instance_valid(_mate) and _mate != f.cook


func frame(dt: float, drag: Vector2) -> Transform3D:
	var c := f.cook
	_pull = clampf(_pull + drag.y * 2.6 - dt * 0.22, 0.12, 1.0)
	if not _there():
		return c.rest_place(0, 0.0)
	var to := Vector2(rod.fish_at.x, rod.fish_at.z) - _mate.place      # right behind them, and leaning back
	var far := 0.68 + 0.08 * _pull
	var now := c.place - _mate.place                                  # round them, never through them
	var turn := now.angle() + wrapf((-to).angle() - now.angle(), -PI, PI) * (1.0 - exp(-7.0 * dt))
	var stand := _mate.place + Vector2.from_angle(turn) * lerpf(now.length(), far, 1.0 - exp(-9.0 * dt))
	if rod.fishing.on_jetty(_mate.place):
		stand = rod.fishing.behind_on_jetty(_mate.place, stand, far)
	c.place = c.place.lerp(c.kitchen.room_for(c.place, stand, c.stride.feet), 1.0 - exp(-18.0 * dt))
	c.stride.v = Vector2.ZERO                                         # they hold on, nobody is pushed off the planks
	rod.fishing.pull_along(rod, _pull)
	f.hand().mood = "steady"
	return _waist(1.0)


func left(_dt: float) -> Variant:
	f.other().mood = "steady"
	f.other().reach_to = null
	return _waist(-1.0) if _there() else null


## a hand on their side, fingers forward
func _waist(side: float) -> Transform3D:
	var b := f.cook.facing()
	var p := Vector3(_mate.place.x, _mate.head.y - 0.62, _mate.place.y) + b * Vector3(side * 0.19, -0.03 * _pull, 0.03 + 0.05 * _pull)
	return Transform3D(b * Basis(Vector3.BACK, -side * 1.35) * Basis(Vector3.RIGHT, 0.15), p)


func work_at() -> Vector3:
	var p := rod.line.end if _there() else f.cook.head + f.cook.facing() * Vector3.FORWARD
	p.y = maxf(p.y, f.cook.head.y - 1.0)
	var d := p - f.cook.head
	return f.cook.head + d * minf(1.0, 0.7 / maxf(absf(d.y), 0.01))


func near() -> float:
	return FishingRod.upright(f, work_at())


func end(_moved: float, _seconds: float) -> void:
	_on = false
	f.hand().mood = "rest"
	if is_instance_valid(rod):
		rod.fishing.hold_on(rod, false)
