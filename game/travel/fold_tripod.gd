class_name FoldTripod
extends TravelGear
## The poles of the tripod, on a journey: a thing one takes in both arms, carries, lays on the cart, or sets up. It is the very tripod that stands over
## the fire (tripod/tripod.gd), taken apart into its poles, so nobody ever sees one become the other: while there is a journey this one is drawn, and
## the camp's own is not. Zero is on the ground in its middle, +y is up along the poles.
##   where    "cart" on its two hooks, "stand" at its place, see travel/gear.gd
##   open     0 a bundle, 1 it stands

const NUMBER := 39820
const LONG := 2.259              # a pole from its foot to where all are tied
const SLIM := 0.074              # how far the feet are from the middle in the bundle
const TIED := 0.056              # and the poles where they are tied: close, but none in another
const BEND := [Vector3(0.001, 0, 0.020), Vector3(0.024, 0, 0.010), Vector3(-0.016, 0, -0.023)]      # grown wood: where to each pole bends in its middle
const OVER := 0.30               # so high the feet hang over the ground until they are apart: there may be a fire under them
const THICK := 0.106             # half as thick as the bundle, at the hands
const HANDS := [1.18, 0.74]      # where they have it, metres from its feet: right, left
const STEEP := 0.40              # so much higher or lower than its middle a foot can stand
const HEAPS := 0.90              # so far open the feet bite into the earth

var spread := 0.0                # how far it is open, as it was told
var open := 0.0                  # and as one sees it
var hung := Node3D.new()         # the top of the chain. The pot moves it, see tripod/hung.gd
var _legs: Array[Node3D] = []
var _knot := Node3D.new()
var _heaps: Array[Node3D] = []
var _slope := Vector3.ZERO       # how much higher or lower than its middle the ground is under each foot
var _slope_at := Vector3.INF     # there
var _shape: CollisionShape3D
static var _made := {}


func _dress() -> void:
	card = Cards.all[kind].duplicate(true)
	var t := kitchen.get_node("Tripod") as Tripod
	var p := parts()
	for i in 3:
		var l := Node3D.new()
		l.name = "Leg_%d" % i
		add_child(l)
		_legs.append(l)
		_show(l, p.legs[i], t.get_node("Poles"))
		_show(l, p.ends[i], t.get_node("Pole_Ends"))
		var h := Node3D.new()
		add_child(h)
		_heaps.append(h)
		_show(h, p.heaps[i], t.get_node("Heaps"))
	add_child(_knot)
	_show(_knot, p.knot, t.get_node("Lashing"))
	add_child(hung)
	hung.name = "Hung"
	hung.top_level = true
	hung.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_show(hung, (t.get_node("Chain") as MeshInstance3D).mesh, t.get_node("Chain"))
	skin = MeshInstance3D.new()                              # only for whoever wants to know how big it is
	skin.mesh = p.bundle
	skin.visible = false
	add_child(skin)
	_shape = CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(0.20, 2.36, 0.20)
	_shape.shape = b
	_shape.position.y = 1.18
	add_child(_shape)
	_wide = 0.10
	_stretch()


func _show(to: Node3D, mesh: Mesh, like: MeshInstance3D) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = like.material_override
	m.layers = 2
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(m)


## How pole `i` stands when it is this far open: its zero is its foot, it goes up along +y. `up`: so much higher its foot stands than the middle. All are
## tied at the same height, so uphill more of the pole looks out over the knot, as when somebody really sets one up on a slope
static func leg(i: int, much: float, up := 0.0) -> Transform3D:
	var a := deg_to_rad(Tripod.TURN[i])
	var r := lerpf(SLIM, Tripod.FOOT, much)
	var foot := Vector3(sin(a), 0, -cos(a)) * r
	var round_ := Vector3(cos(a), 0, sin(a))
	var top := Vector3(0, high_at(much), 0) + (foot.normalized() * cos(much * PI * 0.5) + round_ * sin(much * PI * 0.5)) * lerpf(TIED, Tripod.PASS, much)
	foot.y = up
	var y := (top - foot).normalized()
	var x := y.cross(Vector3.FORWARD).normalized()
	var b := Basis(x, y, x.cross(y))
	if much < 1.0:                                           # folded, each has rolled so that all bend round the bundle the same way
		b = b * Basis(Vector3.UP, (BEND[i] as Vector3).signed_angle_to(b.inverse() * round_, Vector3.UP) * (1.0 - much))
	return Transform3D(b, foot)


## how high it is where they are tied
static func high_at(much: float) -> float:
	return sqrt(LONG * LONG - pow(lerpf(SLIM, Tripod.FOOT, much), 2))


## the camp's tripod in pieces: each pole in a space of its own, the rest as it is
static func parts() -> Dictionary:
	if _made:
		return _made
	var turned := Transform3D(Basis(Vector3.UP, deg_to_rad(Tripod.TURNED)), Vector3.ZERO)
	var get_ := func(part: String) -> Mesh: return (Paint.part(Tripod.MODEL, part) as MeshInstance3D).mesh
	_made = {legs = [null, null, null], ends = [null, null, null]}
	for what: Array in [["Poles", "legs"], ["Pole_Ends", "ends"]]:
		for m in Pieces.split(get_.call(what[0])):
			var mid := turned * m.get_aabb().get_center()
			var win := 0
			for i in 3:
				var off := func(n: int) -> float:
					var q := leg(n, 1.0).affine_inverse() * mid
					return Vector2(q.x, q.z).length()
				if off.call(i) < off.call(win):
					win = i
			_made[what[1]][win] = Pieces.moved(m, leg(win, 1.0).affine_inverse() * turned)
	for i in 3:
		_made.legs[i] = _wiped(Pieces.closed(_made.legs[i], -0.07))
	_made.knot = Pieces.moved(get_.call("Lashing"), Transform3D(Basis(), Vector3(0, -high_at(1.0), 0)) * turned)
	var heaps := [[], [], []]                                # the earth at each foot
	for m in Pieces.split(get_.call("Heaps")):
		var mid := turned * m.get_aabb().get_center()
		var near := [0, 1, 2]
		near.sort_custom(func(a: int, b: int) -> bool: return leg(a, 1.0).origin.distance_squared_to(mid) < leg(b, 1.0).origin.distance_squared_to(mid))
		heaps[near[0]].append([m, Transform3D(Basis(), -leg(near[0], 1.0).origin) * turned])
	_made.heaps = heaps.map(func(all: Array) -> Mesh: return Pieces.joined(all))
	_made.bundle = whole(0.0)
	return _made


## The camp's poles are burned coal black at their feet. Lying on a cart in the daylight that looked like a hole in the wood: only a breath of soot stays
static func _wiped(m: ArrayMesh) -> ArrayMesh:
	var a := m.surface_get_arrays(0)
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	for i in c.size():
		c[i].g = minf(c[i].g, 0.22)                          # green is the soot, see tools/art/tripod.py
	a[Mesh.ARRAY_COLOR] = c
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


## all of it as one mesh, for an outline
static func whole(much: float, slope := Vector3.ZERO) -> ArrayMesh:
	var p := parts() if _made.has("knot") else _made
	var all := []
	for i in 3:
		all.append([p.legs[i], leg(i, much, slope[i])])
		all.append([p.ends[i], leg(i, much, slope[i])])
	all.append([p.knot, Transform3D(Basis(), Vector3(0, high_at(much), 0))])
	return Pieces.joined(all)


# ------------------------------------------------------------ where it is

func lay(to: String, how := 0.0) -> void:
	spread = 0.0
	super(to, how)


func settle() -> void:
	super()
	if where == "stand":                                     # the hands find its legs by themselves, see travel/tripod_job.gd
		collision_layer = 0


func hold_changed() -> void:
	if holders:
		spread = 0.0
	super()


func pack() -> PackedByteArray:
	return var_to_bytes([where, turn, spread])


func unpack(data: PackedByteArray) -> void:
	super(data)
	var w: Variant = bytes_to_var(data) if data.size() >= 4 else null
	if where == "stand" and w is Array and w.size() == 3 and w[2] is float and is_finite(w[2]):
		spread = clampf(w[2], 0.0, 1.0)
	open = spread


func _process(dt: float) -> void:
	super(dt)
	open = lerpf(open, spread, 1.0 - exp(-16.0 * dt))
	if absf(open - spread) < 0.003:
		open = spread
	_stretch()


## so far over its place it is held while it opens
static func over(much: float) -> float:
	return OVER * (1.0 - smoothstep(0.0, HEAPS, much))


func _stretch() -> void:
	if open > 0.0 and is_inside_tree() and global_position.distance_to(_slope_at) > 0.02:
		_slope_at = global_position
		_slope = under(drawn())
	for i in 3:
		_legs[i].transform = leg_now(i)
		_heaps[i].position = _legs[i].position
		_heaps[i].visible = open > HEAPS
		_heaps[i].scale.y = maxf(0.01, smoothstep(HEAPS, 1.0, open))
	_knot.position.y = high_at(open)
	if is_inside_tree():
		hung.global_transform = Transform3D(chain_way(Basis()), pivot())


## how pole `i` stands now
func leg_now(i: int) -> Transform3D:
	return leg(i, open, _slope[i] * smoothstep(0.0, 1.0, open))


## how much higher the ground is under each foot than under the middle, if it stands there
static func under(at: Transform3D) -> Vector3:
	var out := Vector3.ZERO
	var p := Vector2(at.origin.x, at.origin.z)
	if p.distance_to(Vector2(Clearing.FIRE.x, Clearing.FIRE.z)) < 0.5:      # at home it stands as it always stood
		return out
	for i in 3:
		var foot := at * leg(i, 1.0).origin
		out[i] = clampf(Clearing.high(Vector2(foot.x, foot.z)) - Clearing.high(p), -STEEP, STEEP)
	return out


## where its chain hangs from
func pivot() -> Vector3:
	return drawn() * Vector3(0, high_at(open) - (Tripod.CROSS - Tripod.PIVOT), 0)


## Which way the chain hangs: down, or, as long as the poles are together, along between them
func chain_way(sways: Basis) -> Basis:
	var g := drawn().basis.orthonormalized()
	return Basis(g.get_rotation_quaternion().slerp(sways.get_rotation_quaternion(), smoothstep(0.02, 0.35, open)))


# ------------------------------------------------------------ in two arms

## A hand under it from your side. `arm`: from there to the shoulder
func easy_grip(side: float, _near: Vector3, arm: Vector3, at := global_transform) -> Transform3D:
	var c := kitchen.my_cook()
	if holders:
		c = holders[0].cook
	var top_right := c == null or (at.basis * Vector3.UP).dot(c.facing().x) >= 0.0
	var y: float = HANDS[0 if (side > 0.0) == top_right else 1]
	var to_me := Vector3(arm.x, 0, arm.z).normalized() if Vector2(arm.x, arm.z).length() > 0.05 else Vector3.BACK
	var down := at.basis.inverse() * Vector3.DOWN
	down = Vector3(down.x, 0, down.z)
	var n := (to_me * 0.8 + down.normalized() * 0.6).normalized() if down.length() > 0.2 else to_me
	var x := Vector3.UP if top_right else Vector3.DOWN      # its thumb's side
	var z := x.cross(n).normalized()
	if z.dot(to_me) < 0.0:
		x = -x
		z = -z
	return Grips._at(Basis(x, n, z).orthonormalized(), Vector3(0, y, 0) + n * THICK, Vector3(0, -0.0185, -0.045))


func grip_for(side: float, near: Vector3, arm: Vector3) -> Transform3D:
	return easy_grip(side, near, arm)


func use_grip(_side: float, was: Transform3D, _arm: Vector3) -> Transform3D:
	return was
