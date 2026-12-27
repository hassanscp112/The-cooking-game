class_name GiantEnd
extends Item
## What a cook has in both hands of the giant: the bow of its kettle, or its tail. It is where its cook holds it, before their belly or at their side,
## and the giant lies between its two ends, see giant.gd. Nobody sees it: its hands are on the fish.

const AHEAD := 0.44              # so far from the middle of the cook,
const HIGH := 0.66               # and so high over their feet
const ALONE := 1.9               # metres a second: how fast one gets on with it alone,
const TWO := 3.5                 # and with a friend at the other end
const BEHIND := 1.95             # radians: it is never quite behind your back

var fish: Giant
var which := 0
var held_at := Vector3.ZERO      # where its cook holds it, before the fish has pulled at it
var _was := Vector2.INF
var _off := 0.0                  # which way from where they look it is, radians
var _up := 0.0                   # 0..1 it is lifted off the ground


func _dress() -> void:
	card = Cards.all[kind]
	ShapeMath.add_bodies(card.solid, self)
	skin = MeshInstance3D.new()
	skin.mesh = ArrayMesh.new()
	add_child(skin)
	_wide = 0.12


func belong(g: Giant, n: int) -> void:
	fish = g
	which = n
	hold_changed()


func one_of_many() -> bool:
	return false


func pace() -> Vector3:
	return Vector3.ZERO


## nobody throws two metres of fish: whoever tries only lets go of it
func fly(_v: Vector3, _spin: Vector3) -> void:
	pass


func shapes_middle() -> Vector3:
	return Vector3.ZERO


func cook() -> Cook:
	return holders[0].cook if holders else null


## The right hand on the side that is to its right
func easy_grip(side: float, _near: Vector3, arm: Vector3, _at := global_transform) -> Transform3D:
	var up := signf(arm.y) if absf(arm.y) > 0.01 else side
	return Grips.best({grips = [card.grips[0 if up > 0.0 else 1]], solid = card.solid}, side, Vector3.ZERO, arm)


func use_grip(side: float, was: Transform3D, arm: Vector3) -> Transform3D:
	return Grips.best(card, side, was.origin, arm)


## free, it lies on the fish, everywhere alike, and nobody has to tell
func hold_changed() -> void:
	afloat = holders.is_empty()
	inside = fish if afloat and is_instance_valid(fish) else null
	_was = Vector2.INF
	super()
	if is_instance_valid(fish):
		fish.ends_changed(self)


## with the light of the whole fish
func light(on: bool) -> void:
	if is_instance_valid(fish):
		fish.skin.material_overlay = Paint.aimed(fish.skin) if on else null


func wanted() -> Transform3D:
	return global_transform


## one drawn frame in your own hands
func follow(dt: float) -> void:
	var c := cook()
	if c == null or fish == null or dt <= 0.0:
		return
	dt = minf(dt, 0.05)
	var other := fish.ends[1 - which]
	var two := not other.holders.is_empty()
	if _was == Vector2.INF:
		_was = c.place
		_up = 0.0
		_off = _side_of(c)
	var most := TWO if two else ALONE
	if c.place.distance_to(_was) < 1.0:
		c.place = _was + (c.place - _was).limit_length(most * dt)
	c.stride.v = c.stride.v.limit_length(most)
	_up = move_toward(_up, 1.0, dt * 2.6)
	var goal := _side_of(c)
	if absf(goal) > 2.6 and signf(goal) != signf(_off):       # right behind you: it stays on the side where it was
		goal = -goal
	_off = lerpf(_off, clampf(goal, -BEHIND, BEHIND), 1.0 - exp(-9.0 * dt))
	held_at = _place_of(c)
	if two:                                                  # the fish doesn't get longer: each is pulled along by the other
		var d := other.held_place() - held_at
		var flat := Vector2(d.x, d.z)
		var gap := flat.length() - fish.LONG
		if absf(gap) > 0.02:
			var to := c.place + flat.normalized() * gap * (1.0 - exp(-7.0 * dt))
			c.place = kitchen.way_for(c.place, to, c.stride.feet)
			held_at = _place_of(c)
	_was = c.place
	fish.haul(dt)
	if fish.stuck > 0.02:                                    # its other end hangs on a tree: no further
		var back := fish.ends[1 - which].global_position - held_at
		c.place = kitchen.way_for(c.place, c.place + Vector2(back.x, back.z).normalized() * minf(fish.stuck, 4.0 * dt), c.stride.feet)
		c.stride.v = Vector2.ZERO
		_was = c.place
	for h in c.hands:
		if h.held == self:
			h.aim = global_transform * h.grip


## where whoever has it holds it. A friend's comes over the network
func held_place() -> Vector3:
	return held_at if mine() and cook() and cook().local else global_position


## how far from where its cook looks the fish lies
func _side_of(c: Cook) -> float:
	var d := fish.middle() - c.head
	return wrapf(atan2(-d.x, -d.z) - c.yaw, -PI, PI)


func _place_of(c: Cook) -> Vector3:
	var a := c.yaw + _off
	return Vector3(c.place.x - sin(a) * AHEAD, c.stride.feet + lerpf(0.25, HIGH, smoothstep(0.0, 1.0, _up)), c.place.y - cos(a) * AHEAD)
