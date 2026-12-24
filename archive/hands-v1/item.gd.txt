class_name Item
extends RigidBody3D
## Anything you can pick up. Whoever holds it moves it for everybody ("boss"); the others only watch it move.

const LAYER := 2
const STRENGTH := 75.0

var id := 0
var kind := ""
var card := {}
var skin: MeshInstance3D
var holders: Array[Hand] = []
var boss := 1
var home := Transform3D()
var kitchen: Kitchen
var quiet := 0.0                 # seconds without moving
var _wide := 0.05
var _riding := 0
var _stuck := 0.0                # seconds it couldn't follow the hand
var _through: Array[Item] = []   # what it may pass through until it has caught up
var _lost := 0.0                 # seconds spent on the ground
var _clack := 0.0
var _last_v := Vector3.ZERO
var _goal := Transform3D()       # where the boss says it is
var _goal_v := Vector3.ZERO
var _goal_age := 9.0


func setup(k: String, number: int, at: Transform3D, in_kitchen: Kitchen) -> void:
	kind = k
	id = number
	kitchen = in_kitchen
	name = "Item_%d_%s" % [number, k]
	_dress()
	mass = card.mass
	collision_layer = LAYER
	collision_mask = 1 | LAYER | 4
	continuous_cd = mass < 0.1
	contact_monitor = true
	max_contacts_reported = 4
	can_sleep = true
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	var pm := PhysicsMaterial.new()
	pm.friction = 0.75
	pm.bounce = 0.08
	physics_material_override = pm
	linear_damp = 0.15
	angular_damp = 1.6 if kind == "walnut" else 0.9
	home = at
	transform = at
	_goal = at


func _dress() -> void:
	card = Cards.all[kind]
	ShapeMath.add_bodies(card.solid, self)
	var food: bool = card.get("food", false)
	skin = Paint.part(Cards.FOOD if food else Cards.KIT, card.model)
	skin.material_override = Paint.mat(Cards.FOOD_PAINT if food else Cards.KIT_PAINT)
	add_child(skin)
	var b := skin.mesh.get_aabb()
	_wide = minf(maxf(b.size.x, b.size.z) * 0.5, 0.17)


func tip() -> Vector3:
	return card.get("tip", Vector3.ZERO)


func room() -> float:
	return card.room


## roughly how far it reaches sideways
func wide() -> float:
	return _wide


func shapes() -> Array:
	return card.solid


func grip_for(side: float, near: Vector3, arm: Vector3) -> Transform3D:
	return Grips.best(card, side, near, arm)


func mine() -> bool:
	return boss == kitchen.me()


func set_boss(who: int) -> void:
	if boss == who and freeze == (who != kitchen.me()):
		return
	boss = who
	var watching := who != kitchen.me()
	if freeze and not watching:
		freeze = false
		linear_velocity = _goal_v
		_last_v = _goal_v
	elif watching:
		_goal = global_transform
		_goal_v = Vector3.ZERO
		_goal_age = 0.0
		freeze = true
	quiet = 0.0
	sleeping = false


func hold_changed() -> void:
	_free()
	gravity_scale = 0.0 if holders else 1.0
	can_sleep = holders.is_empty()
	sleeping = false
	quiet = 0.0


## something is in the way for too long: let it through instead of leaving it behind the hand
func _unstick(dt: float) -> void:
	var w := wanted()
	var far := w.origin.distance_to(global_position) + 0.12 * (1.0 - w.basis.y.dot(global_basis.y))
	if far < 0.05:
		_free()
	_stuck = _stuck + dt if far > 0.12 else 0.0
	if _stuck > 0.30:
		for o in get_colliding_bodies():
			if o is Item and not (o in _through) and not (o in kitchen.riders(self)):
				add_collision_exception_with(o)
				_through.append(o)


func _free() -> void:
	for o in _through:
		remove_collision_exception_with(o)
	_through.clear()
	_stuck = 0.0


## small things are swept along their path so they can't fall through a bowl. Inside a moving bowl that would do the opposite.
func ride() -> void:
	continuous_cd = false
	_riding = 6


## news from the boss
func hear(at: Transform3D, v: Vector3) -> void:
	_goal = at
	_goal_v = v
	_goal_age = 0.0


func _physics_process(dt: float) -> void:
	_clack = maxf(0.0, _clack - dt)
	if not mine():
		_goal_age += dt
		var g := _goal
		if _goal_age < 0.2:
			g.origin += _goal_v * _goal_age
		var d := g.origin.distance_to(global_position)
		var t := 1.0 if d > 0.6 else 1.0 - exp(-20.0 * dt)
		global_transform = Transform3D(Basis(global_basis.get_rotation_quaternion().slerp(g.basis.get_rotation_quaternion(), t)), global_position.lerp(g.origin, t))
		return
	if holders:
		_unstick(dt)
	if _riding:
		_riding -= 1
		if _riding == 0:
			continuous_cd = mass < 0.1
	quiet = quiet + dt if linear_velocity.length_squared() < 0.0004 and angular_velocity.length_squared() < 0.01 else 0.0
	if holders.is_empty() and global_position.y < 0.6:         # fell off the cart: hop back after a moment
		_lost += dt
		if _lost > 2.2:
			_lost = 0.0
			kitchen.go_home(self)
	else:
		_lost = 0.0


## lies still, so it counts as something to put things on
func resting() -> bool:
	if holders:
		return false
	return quiet > 0.12 if mine() else _goal_v.length_squared() < 0.001


## stands there open, so that something can go in
func is_vessel() -> bool:
	return card.solid[0].has("wall") and global_basis.y.y > 0.8 and kind != "ladle"


## where the physics has it at this very moment
func exact() -> Transform3D:
	return PhysicsServer3D.body_get_direct_state(get_rid()).transform


## where the hands want it to be
func wanted() -> Transform3D:
	var h := holders[0]
	var t := h.aim * h.grip.affine_inverse()
	if holders.size() < 2:
		return t
	var h2 := holders[1]
	var t2 := h2.aim * h2.grip.affine_inverse()
	var q := t.basis.get_rotation_quaternion().slerp(t2.basis.get_rotation_quaternion(), 0.5)
	var b := Basis(q)
	var inside := b * (h2.grip.origin - h.grip.origin)
	var outside := h2.aim.origin - h.aim.origin
	if inside.length() > 0.06 and outside.length() > 0.06:   # it turns with the line between the two hands
		b = Basis(Quaternion(inside.normalized(), outside.normalized())) * b
	var mid := (h.aim.origin + h2.aim.origin) * 0.5
	return Transform3D(b, mid - b * ((h.grip.origin + h2.grip.origin) * 0.5))


func _integrate_forces(st: PhysicsDirectBodyState3D) -> void:
	if holders and mine():
		var v0 := st.linear_velocity
		var w0 := st.angular_velocity
		var w := wanted()
		var dv := (w.origin - st.transform.origin) * 21.0
		dv = dv.limit_length(5.0 / (1.0 + mass * 0.6)) - st.linear_velocity      # a full pot can't be whipped around
		var pull := (STRENGTH * holders.size() / mass + 18.0) * st.step
		st.linear_velocity += dv.limit_length(pull)
		var q := (w.basis.get_rotation_quaternion() * st.transform.basis.get_rotation_quaternion().inverse()).normalized()
		if q.w < 0.0:
			q = -q
		var a := 2.0 * acos(clampf(q.w, -1.0, 1.0))
		var om := Vector3.ZERO
		if a > 0.0005:
			om = Vector3(q.x, q.y, q.z).normalized() * minf(a * 17.0, 14.0)
		st.angular_velocity += (om - st.angular_velocity).limit_length((200.0 * holders.size() / (0.4 + mass) + 30.0) * st.step)
		kitchen.carry_along(self, st, st.linear_velocity - v0, st.angular_velocity - w0)
	# knocks: the harder the hit, the louder
	var bump := (st.linear_velocity - _last_v).length()
	_last_v = st.linear_velocity
	for i in st.get_contact_count():
		var other := st.get_contact_collider_object(i)
		if other is Item and not other.mine() and other.holders.is_empty():
			kitchen.claim.call_deferred(other)
		var hit := st.get_contact_impulse(i).length() / mass
		if _clack <= 0.0 and hit > 0.22 and bump > 0.12:
			_clack = 0.09
			kitchen.knock.call_deferred(self, other.card.sound if other is Item else "wood", clampf(hit * 0.55, 0.08, 1.0))
