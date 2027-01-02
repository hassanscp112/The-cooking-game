class_name Item
extends RigidBody3D
## Anything you can pick up. Whoever holds it moves it for everybody ("boss"); the others only watch it move.
##
## In a hand a thing is exactly where the hand is, and nothing on the table can be knocked over with it.
## What lies in it or on it is its cargo: that stays put until the thing is tipped, then it slides to the low side and over the lip.

const LAYER := 2                 # loose things
const IN_A_POT := 8              # what swims in a soup is drawn on this layer: every lamp reaches it but the coals, for there is a pot in between
const CARRIED := 8               # things in somebody's hand: only a look can find them, nothing bumps into them

var id := 0
var kind := ""
var card := {}
var holds_what := ""              # the word under the dot, where the kind alone doesn't say what it is: "Cumin" for a spice bowl, see ease/names.gd
var skin: MeshInstance3D
var holders: Array[Hand] = []
var cargo: Array[Item] = []
var inside: Item                 # whose cargo this is
var seat := Transform3D()        # where it sits in there
var piled := false               # what I carry is a pile that a hand keeps together: it doesn't slide off when I lean, see Heap
var boss := 1
var home := Transform3D()
var kitchen: Kitchen
var quiet := 0.0                 # seconds without moving
var _slid := 0.0                 # how far it has slid from its seat, metres
var _slide := 0.0                # and how fast
var _wide := 0.05
var _lost := 0.0                 # seconds spent on the ground
var _clack := 0.0
var _last_v := Vector3.ZERO
var _goal := Transform3D()       # where the boss says it is
var _goal_v := Vector3.ZERO
var _goal_age := 9.0
var _drawn_at := Transform3D()   # in your own hand: where, and in which frame, see stay()
var _drawn_in := -9


func setup(k: String, number: int, at: Transform3D, in_kitchen: Kitchen) -> void:
	kind = k
	id = number
	kitchen = in_kitchen
	name = "Item_%d_%s" % [number, k]
	_dress()
	mass = card.mass
	if card.has("heavy"):
		center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
		center_of_mass = card.heavy
	collision_layer = LAYER
	collision_mask = 1 | LAYER
	continuous_cd = mass < 0.1                               # what falls fast gets it on the way, see _physics_process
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
	skin = Paint.part(card.get("file", Cards.FOOD if food else Cards.KIT), card.model)
	skin.material_override = Paint.mat(card.get("paint", Cards.FOOD_PAINT if food else Cards.KIT_PAINT), 0.0, card.get("tint", Color.WHITE))
	if card.get("dips", false) and card.get("file", "") == Tripod.MODEL:
		skin.material_override = Tripod.spoon()
		skin.layers = 2                                      # its light comes from its own picture, not from the fire's lamp
	add_child(skin)
	var b := skin.mesh.get_aabb()
	_wide = maxf(b.size.x, b.size.z) * 0.5


## does somebody hold it so that what is in it may run or fall out?
func being_tipped() -> bool:
	return not holders.is_empty()


## how far it reaches sideways
func wide() -> float:
	return _wide


## how wide its round part is
func round_part() -> float:
	var first: Dictionary = card.solid[0]
	return float(first.wall[-1][0]) + float(first.thick) if first.has("wall") else first.get("r", _wide)


## how far it reaches below its own zero point: a ladle's zero is in the middle of its bowl
func deep() -> float:
	return -float(card.solid[0].get("base", 0.0))


func shapes() -> Array:
	return card.felt if card.has("felt") else card.solid


## what a late friend must know about it besides its place
func pack() -> PackedByteArray:
	return PackedByteArray()


func unpack(_data: PackedByteArray) -> void:
	pass


func grip_for(side: float, near: Vector3, arm: Vector3) -> Transform3D:
	return Grips.best(card, side, near, arm)


## how its handle is turned right now, if that moves: a bucket's does
func handle_turn() -> Transform3D:
	return Transform3D()


## about the middle of it, in its own space
func shapes_middle() -> Vector3:
	return skin.mesh.get_aabb().get_center() if skin.mesh else Vector3.ZERO


## how it is held once it is in the hand
func use_grip(side: float, was: Transform3D, arm: Vector3) -> Transform3D:
	if card.has("palm"):
		return Grips.under(card, side, was.origin, arm)
	if card.has("left"):                                       # off the table the hand lies flat under it
		return SideTray.hold(arm)
	if Grips.handle(card, was.origin):
		return Grips.best(card, side, was.origin, arm)
	return was


## the same, but for the moment it is picked up or put down, lying as `at`
func easy_grip(side: float, near: Vector3, arm: Vector3, at := global_transform) -> Transform3D:
	if card.has("left"):
		near = SideTray.rim(arm)
	return Grips.easy(card, side, near, arm, at.basis.inverse() * Vector3.UP)


# ---------------------------------------------------------------- who moves it

func mine() -> bool:
	return boss == kitchen.me()


func set_boss(who: int) -> void:
	if who == kitchen.me():
		ride(null)
	if boss != who:
		boss = who
		quiet = 0.0
		if who != kitchen.me():
			_goal = global_transform
			_goal_v = Vector3.ZERO
			_goal_age = 0.0
	settle()


func hold_changed() -> void:
	laid = false
	_heard_since = 0
	_eased = -1
	if holders.is_empty() and mine() and card.get("dips", false):
		for o in kitchen.items:                              # let go in a pot: a hand holds it a little into the wall, and it would jump out
			if o != self and card.get("mass", 1.0) < o.mass and o.global_transform.affine_inverse() * global_position == (o.global_transform.affine_inverse() * global_position).clamp(Vector3(-0.3, -0.05, -0.3), Vector3(0.3, 0.4, 0.3)) and o.card.has("solid") and o.card.solid[0].has("wall"):
				_eased = 0
	quiet = 0.0
	kitchen.shades.back(self)
	if holders.is_empty() or not mine():
		empty_out()
	settle()


const EASED := 36                # pictures of physics
var _eased := -1                 # so many of them since it was let go in a pot, -1: it moves as it likes

var afloat := false              # it swims in the soup it is inside of: Liquids moves it, everywhere alike, nobody has to tell
var by_spoon := false            # and it is so small that only a ladle gets it out again: a hand points through it at the soup
var carrier: Item                # it travels in this, in a friend's hands, and bumps into nothing on the way
var train: Array[Item] = []      # and what travels in this one


func ride(v: Item) -> void:
	if carrier == v:
		return
	if carrier:
		carrier.train.erase(self)
	carrier = v
	if v:
		v.train.append(self)
		seat = v.global_transform.affine_inverse() * global_transform
	settle()


## lies in its crate until somebody takes it: nothing moves it and nobody has to tell where it is
func shelve(on: bool) -> void:
	if shelved and not on:
		quiet = 0.0                                          # friends hear where it is by now, it may have been moved while it was away
	shelved = on
	settle()


var shelved := false
var homes_by := 0                             # until then (Time.get_ticks_msec) it is on its way home by itself: nobody catches it, see ease/homeward.gd
var on_the_road := false                      # it lies on a cart that rolls, see journey.gd: that says where it is


func unload() -> void:
	for o: Item in train.duplicate():
		o.ride(null)


## where a friend says it lies in what they carry
func sits(v: Item) -> void:
	seat = seat.interpolate_with(v._goal.affine_inverse() * _goal, 0.35)


var _led := false                 # in a hand, or carried along with something

## loose and yours: the physics moves it. Everything else is moved by somebody
func settle() -> void:
	var led := not holders.is_empty() or inside != null or carrier != null
	if led != _led:
		_led = led
		if led:
			wake_round()
	shelved = shelved and not led
	collision_layer = 0 if afloat and by_spoon else CARRIED if led else LAYER
	collision_mask = 0 if led else 1 | LAYER
	var still := led or shelved or on_the_road or not mine()
	var way_ := RigidBody3D.FREEZE_MODE_STATIC if shelved or on_the_road else RigidBody3D.FREEZE_MODE_KINEMATIC      # what nobody took yet costs the physics nothing
	if freeze_mode != way_ and not _own_freeze():
		freeze_mode = way_
	if shelved and _dozes():
		quiet = 9.0
		set_physics_process(false)
	elif not is_physics_processing():
		set_physics_process(true)
	if freeze != still:
		freeze = still
		kitchen._loose_at = -1
		if not still:
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
			_last_v = Vector3.ZERO
			sleeping = false
	var by_hand := on_the_road or led and (mine() or afloat)                # drawn exactly where the hand is, every frame
	var way := Node.PHYSICS_INTERPOLATION_MODE_OFF if by_hand else Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	if physics_interpolation_mode != way:
		physics_interpolation_mode = way
		reset_physics_interpolation()


## in its crate it has nothing to do at all
func _dozes() -> bool:
	return false


## I am taken away: what lay on me or leaned on me has to fall. The engine lets it sleep on, and it hung in the air
func wake_round() -> void:
	if not is_inside_tree():
		return
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = LAYER
	q.exclude = [get_rid()]
	q.margin = 0.006
	for c: CollisionShape3D in bedding():
		if not c.shape:
			continue
		q.shape = c.shape
		q.transform = global_transform * c.transform
		for hit in get_world_3d().direct_space_state.intersect_shape(q, 32):
			if hit.collider is Item and hit.collider.sleeping and not hit.collider.freeze:
				hit.collider.sleeping = false


## the shapes it lies on, see Food.bedding()
func bedding() -> Array:
	return get_children().filter(func(c: Node) -> bool: return c is CollisionShape3D)


## a slice says itself how it is held fast, see cutting/food.gd
func _own_freeze() -> bool:
	return false


## thrown
func fly(v: Vector3, spin: Vector3) -> void:
	laid = false
	reset_physics_interpolation()
	linear_velocity = v
	angular_velocity = spin
	_last_v = v
	quiet = 0.0


## how fast it goes, also when a friend threw it
func pace() -> Vector3:
	return linear_velocity if mine() else _goal_v if _heard_since > 1 else Vector3.ZERO


var _heard_since := 9            # so often we heard from it since a friend took it or let it go. The first may still tell how fast the hand was: what a friend
                                 # lays on the iron beside you is nothing that flies past you, and your hand doesn't catch it


## news from the boss
func hear(at: Transform3D, v: Vector3) -> void:
	_goal = at
	_goal_v = v
	_goal_age = 0.0
	_heard_since += 1


func _physics_process(dt: float) -> void:
	if sleeping and quiet > 3.0 and _lost == 0.0 and not freeze:       # it lies where it belongs, and nothing has touched it for long
		quiet += dt
		return
	_clack = maxf(0.0, _clack - dt)
	if carrier:
		return                                               # it is moved along further down
	if afloat or shelved:
		quiet = 9.0
		return
	if not mine():
		_goal_age += dt
		var g := _goal
		if _goal_age < 0.2:
			g.origin += _goal_v * _goal_age
		if holders.size() == 1:
			g.origin += holders[0].cook.out_of_hood(g * holders[0].grip * Hand.PALM)
		var d := g.origin.distance_to(global_position)
		var t := 1.0 if d > 0.6 else 1.0 - exp(-20.0 * dt)
		global_transform = Transform3D(Basis(global_basis.get_rotation_quaternion().slerp(g.basis.get_rotation_quaternion(), t)), global_position.lerp(g.origin, t))
		for o in train:
			o.global_transform = (global_transform * o.seat).orthonormalized()
		return
	if freeze:
		quiet = 0.0
		return
	if Glide.lost(global_transform, kind + " that lies about"):
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		global_transform = home
		return
	# thrown hard it would be through the thin ground between two steps. On its way home (Homeward) it goes through everything, and would only push its neighbours
	var fast := collision_mask != 0 and (mass < 0.1 or linear_velocity.length_squared() > 6.0)
	if fast != continuous_cd:
		continuous_cd = fast
	if fast and linear_velocity.length_squared() > 6.0:
		_not_through()
	quiet = quiet + dt if linear_velocity.length_squared() < 0.0004 and angular_velocity.length_squared() < 0.01 else 0.0
	if global_position.distance_squared_to(home.origin) > 0.09 and near_ground(global_position):      # on the ground: anybody can pick it up again. Forgotten there, it comes back
		_lost += dt
		if _lost > stays():
			_lost = 0.0
			if one_of_many():
				kitchen.ask("forgets", self)
				kitchen.vanish(self)
			else:
				kitchen.go_home(self)
	else:
		_lost = 0.0


## thrown so hard that it got through the skin of the ground after all: it lies on it, where it went in
func _not_through() -> void:
	var p := Vector2(global_position.x, global_position.z)
	var ground := Clearing.bed(p)
	if global_position.y > ground - 0.12:
		return
	global_position.y = ground + 0.08
	linear_velocity = Vector3(linear_velocity.x * 0.3, 0.4, linear_velocity.z * 0.3)
	reset_physics_interpolation()


var laid := false                # somebody put it down here, it didn't fall


## Is that place on the ground or close over it? Outside the camp the ground is up to a few metres higher, so never ask for y alone
static func near_ground(p: Vector3, up := 0.6) -> bool:
	return p.y - maxf(Clearing.high(Vector2(p.x, p.z)), VillageLand.deck(Vector2(p.x, p.z), p.y)) < up


## So many seconds it may lie on the ground. Where nobody gets at it, only a moment. What was put down there on purpose stays
func stays() -> float:
	var p := Vector2(global_position.x, global_position.z)
	if global_position.y < Clearing.high(p) - 0.30 or Clearing.water_at(p) > global_position.y + 0.25 or p.length() > 60.0 and not VillageLand.has(p):
		return 2.2
	if kitchen.who("lies_safe").any(func(n: Node) -> bool: return n.lies_safe(self)):      # it lies in the cats' dish
		return INF
	if one_of_many():
		return 90.0 if laid else 25.0
	return INF if laid else 60.0


## there is more of it: forgotten on the ground it is gone, and doesn't hop back onto the table
func one_of_many() -> bool:
	return id >= Pantry.FIRST


## stands there open, so that something can go in
func is_vessel() -> bool:
	return card.solid[0].has("wall") and global_basis.y.y > 0.8 and not card.has("dips")


# ---------------------------------------------------------------- in the hand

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
	var within := b * (h2.grip.origin - h.grip.origin)
	var outside := h2.aim.origin - h.aim.origin
	if within.length() > 0.06 and outside.length() > 0.06:   # it turns with the line between the two hands
		b = Basis(Quaternion(within.normalized(), outside.normalized())) * b
	var mid := (h.aim.origin + h2.aim.origin) * 0.5
	return Transform3D(b, mid - b * ((h.grip.origin + h2.grip.origin) * 0.5))


## where it is drawn right now. In your own hand that is where it is; asking the engine then gives a place from a moment ago
func drawn() -> Transform3D:
	return global_transform if sleeping or physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF else get_global_transform_interpolated()


## The physics hands back where a held thing was one step ago. Whoever asks where it is means where it was drawn: a job that turns it on from there
## would otherwise go to and fro between two places
func stay() -> void:
	if _drawn_in == Engine.get_process_frames() - 1:
		global_transform = _drawn_at


## one drawn frame in your own hand
func follow(dt: float) -> void:
	var t := wanted().orthonormalized()
	if not Glide.lost(t, kind):
		global_transform = t
	_drawn_at = global_transform
	_drawn_in = Engine.get_process_frames()
	if cargo:
		if not piled:
			_tip_out(dt)
		for o in cargo:
			o.global_transform = (global_transform * _seat_now(o)).orthonormalized()


func fill(things: Array[Item]) -> void:
	for o in things:
		if not o in cargo:
			cargo.append(o)
		o.inside = self
		o.seat = global_transform.affine_inverse() * o.global_transform
		o._slid = 0.0
		o._slide = 0.0
		o.settle()


## put down: everything in it is loose again
func empty_out() -> void:
	for o in cargo:
		o.inside = null
		o.settle()
	cargo.clear()


## the low side of it, seen from inside
func _low() -> Vector3:
	var d := global_basis.inverse() * Vector3.DOWN
	d.y = 0.0
	return d.normalized() if d.length() > 0.05 else Vector3.ZERO


func _seat_now(o: Item) -> Transform3D:
	if o._slid <= 0.0:
		return o.seat
	var dir := _low()
	var p := o.seat.origin + dir * o._slid
	p.y += maxf(0.0, _wall_at(p, o)[0] - _wall_at(o.seat.origin, o)[0])
	var b := o.seat.basis
	if dir != Vector3.ZERO and o.wide() < 0.06:              # small round things roll
		b = Basis(Vector3.UP.cross(dir).normalized(), o._slid / o.wide()) * b
	return Transform3D(b, p)


## inside height and steepness of the vessel where this thing touches it
func _wall_at(p: Vector3, o: Item) -> Vector2:
	var first: Dictionary = card.solid[0]
	if not first.has("wall"):
		return Vector2.ZERO
	var r := Vector2(p.x, p.z).length() + minf(o.wide(), 0.04) * 0.8
	var w: Array = first.wall
	if r <= float(w[0][0]):
		return Vector2(first.floor, 0.0)
	for i in w.size() - 1:
		if r < float(w[i + 1][0]):
			var run: float = w[i + 1][0] - w[i][0]
			var rise: float = w[i + 1][1] - w[i][1]
			return Vector2(float(w[i][1]) + rise * (r - float(w[i][0])) / run, minf(atan2(rise, run), 1.15))      # nobody has to turn a pot upside down
	return Vector2(w[-1][1], 0.0)


func _over_lip(p: Vector3, o: Item) -> bool:
	var first: Dictionary = card.solid[0]
	if first.has("wall"):
		return Vector2(p.x, p.z).length() + minf(o.wide(), 0.04) * 0.8 >= float(first.wall[-1][0])
	var t: Vector3 = card.get("tray", Vector3(0.1, 0, 0.1))
	return absf(p.x) > t.x or absf(p.z) > t.z


## what lay on top of the food comes down flat onto the wood once that is gone
func _sinks(o: Item, dt: float) -> void:
	var lies := (o.home.basis.inverse() * Vector3.UP).normalized()
	var axis_ := lies.abs().max_axis_index()
	if absf(lies[axis_]) < 0.9:                              # a knife leans in its rack: here it lies on the flat of its blade
		lies = Vector3.ZERO
		lies[axis_] = signf((o.seat.basis.inverse() * Vector3.UP)[axis_])
	var up := o.seat.basis * lies
	var axis := up.cross(Vector3.UP)
	var b := o.seat.basis
	if axis.length() > 0.001:
		b = (Basis(axis.normalized(), up.angle_to(Vector3.UP)) * b).orthonormalized()
	var y: float = card.tray.y + ShapeMath.far(o.card.solid, b.inverse() * Vector3.DOWN) + 0.001
	var s := 1.0 - exp(-14.0 * dt)
	o.seat = Transform3D(o.seat.basis.slerp(b, s).orthonormalized(), Vector3(o.seat.origin.x, lerpf(o.seat.origin.y, y, s), o.seat.origin.z))


func _tip_out(dt: float) -> void:
	var tilt := global_basis.y.angle_to(Vector3.UP)
	var dir := _low()
	var order := cargo.duplicate()
	order.sort_custom(func(a: Item, b: Item) -> bool: return a.seat.origin.dot(dir) + a.seat.origin.y * 1.5 > b.seat.origin.dot(dir) + b.seat.origin.y * 1.5)
	var gone: Array[Item] = []
	for i in order.size():
		var o: Item = order[i]
		var p := o.seat.origin + dir * o._slid
		var slope: float = _wall_at(p, o).y * (0.72 + 0.26 * i / maxf(1.0, order.size() - 1.0))   # the top of the heap goes first
		var pull := 9.8 * sin(tilt - slope) if tilt > 0.12 and dir != Vector3.ZERO else -6.0
		if absf(pull) < 3.4 and absf(o._slide) < 0.02:       # it sticks a little before it goes
			pull = 0.0
			o._slide = 0.0
		if card.has("takes") and not o is Food:              # the cook's thumb keeps a knife or a spoon on the tray
			o._slide = 0.0
			if not order.any(func(q: Item) -> bool: return q is Food):
				_sinks(o, dt)
			continue
		o._slide = clampf(o._slide + pull * 0.45 * dt, -0.5, 0.75)
		for j in i:                                          # nobody overtakes the one in front
			var a: Item = order[j]
			if a in gone or card.has("takes") and not a is Food:
				continue
			var gap := (a.seat.origin + dir * a._slid) - p
			var ahead := gap.dot(dir)
			if ahead > 0.0 and (gap - dir * ahead).length() < (a.wide() + o.wide()) * 0.7 and ahead < (a.wide() + o.wide()) * 0.8:
				o._slide = minf(o._slide, maxf(a._slide, 0.0))
		o._slid += o._slide * dt
		if o._slid <= 0.0:
			o._slid = 0.0
			o._slide = 0.0
		elif _over_lip(o.seat.origin + dir * o._slid, o):
			gone.append(o)
	for o in gone:
		var at := (global_transform * _seat_now(o)).orthonormalized()
		var speed := clampf(o._slide, 0.2, 0.6)
		cargo.erase(o)
		o.inside = null
		o.global_transform = at
		o.settle()
		o.reset_physics_interpolation()
		var out := global_basis * dir
		var v := Vector3(out.x, 0, out.z).normalized() * speed
		var into := kitchen.vessel_at(at.origin, self, 0.12)
		if into:                                             # a cook's aim: what is poured over a pot lands in the pot
			var t := sqrt(2.0 * maxf(0.02, at.origin.y - kitchen.rim_of(into)) / 9.8)
			var to := into.global_position - at.origin
			var off := Vector3(to.x, 0, to.z)
			var room := maxf(0.0, into.round_part() - o.wide() - 0.03)
			v = off.limit_length(maxf(0.0, off.length() - room * 0.7)) / t + v * 0.35
			v = v.limit_length(1.2)
		o.linear_velocity = v
		kitchen.fell_out(o)
		kitchen.left.emit(o, self, into)


# ---------------------------------------------------------------- knocks

var kept := 0                    # until then (milliseconds) a mere touch doesn't take it from the friend who is working on it

## Whatever I push is mine to move. But a thing that lies still pushes nobody, a slice doesn't push a board, and what a friend is
## just cutting stays theirs: or two computers pull the same slices to and fro, and they jump off the board
func _pushes(o: Item, fast: float) -> bool:
	return fast > 0.06 and not o.mine() and o.holders.is_empty() and o.carrier == null and o.mass < mass * 4.0 and Time.get_ticks_msec() > o.kept


func _integrate_forces(st: PhysicsDirectBodyState3D) -> void:
	if _eased >= 0:
		if _eased == 0 and st.linear_velocity.length() > 0.8:      # thrown
			_eased = -1
	if _eased >= 0:
		st.linear_velocity = st.linear_velocity.limit_length(0.30)
		st.angular_velocity = st.angular_velocity.limit_length(2.0)
		_eased = _eased + 1 if _eased < EASED else -1
	# the harder the hit, the louder
	var bump := (st.linear_velocity - _last_v).length()
	var pace_now := maxf(_last_v.length(), st.linear_velocity.length())
	_last_v = st.linear_velocity
	for i in st.get_contact_count():
		var other := st.get_contact_collider_object(i)
		if mine() and other is Item and _pushes(other, pace_now):
			kitchen.claim.call_deferred(other)
		var hit := st.get_contact_impulse(i).length() / mass
		if _clack <= 0.0 and hit > 0.22 and bump > 0.12:
			_clack = 0.09
			kitchen.knock.call_deferred(self, other.card.sound if other is Item else "wood", clampf(hit * 0.55, 0.08, 1.0))
