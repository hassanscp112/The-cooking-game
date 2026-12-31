class_name RollHome
extends Acts
## The cart comes back to its place in the camp: near it one sees through an outline where it belongs. You hold, the horse is let out and walks home, and you take the
## shafts and roll the cart in, ahead and back, until it stands exactly where it stood. A child of Travel, which asks it for the cart's place as long as `on`.
## Hand moves: input/jobs/a_travel_home.gd. How it finds its way: travel/roll.gd
##
## Who rolls it moves it on their own machine and tells the others, like a driver.

const NEAR := 10.0               # metres from its place
const LONG := 17.0               # so far one rolls it at most
const PACE := 2.7                # metres a second,
const SOFT := 2.6                # and how quickly it gets there and stops
const MAN := 3.70                # and stands so far before the middle of the cart
const LIFTED := 0.80             # so high one has the shafts: 1 is a horse's collar

var t: Travel
var on := false                  # the horse is out: until it stands in its place it is only moved by hand
var path: RollPath               # from where it stands
var who := 0                     # who has the shafts
var l := 0.0                     # so many metres of it are done
var v := 0.0
var bend := 0.0                  # how far the shafts are turned to its left
var spun := 0.0                  # what the wheels have turned, metres
var none := false                # there is no way from here
var _seeks: RollPath
var _wants := false
var _told := 0.0
var _off := 0.0
var _eyes := Coachman.new()      # the driver's own ones look at what is around the horses
var _ghost: Node3D
var _asked := -9


func _ready() -> void:
	process_priority = -10
	_ghost = Node3D.new()
	_ghost.name = "Outline_cart"
	_ghost.top_level = true
	_ghost.visible = false
	add_child(_ghost)
	for n: String in ["Bed", "Wheel_1", "Wheel_2", "Wheel_3", "Wheel_4"]:
		var from := t.cart.get_node(n) as Node3D
		var all: Array[Node] = from.find_children("*", "MeshInstance3D", true, false)
		if from is MeshInstance3D:
			all.append(from)
		for m: MeshInstance3D in all:
			var o := MeshInstance3D.new()
			o.mesh = m.mesh
			o.transform = t.cart.global_transform.affine_inverse() * m.global_transform
			o.material_override = t._glass
			o.layers = 2
			o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_ghost.add_child(o)


func begin() -> void:
	on = false
	path = null
	who = 0
	l = 0.0
	v = 0.0
	bend = 0.0
	none = false
	_seeks = null


## is it near enough to be rolled in?
func near() -> bool:
	return t.way != null and not t.home() and not t.train.two() and Vector2(t._pose.origin.x - t.base().origin.x, t._pose.origin.z - t.base().origin.z).length() < NEAR


## 0..1, for the ring
func part() -> float:
	return 0.0 if path == null or not on else l / maxf(0.01, path.long())


# ------------------------------------------------------------ every picture

func looks_for_it() -> void:
	if on:
		pass
	elif Travel.moving or not near() or _seeks and _seeks._from.distance_to(RollPath.flat(t._pose)) > 0.05:
		path = null
		_seeks = null
		none = false
	elif _seeks == null:
		var b := t.base()
		t._around(Vector2(b.origin.x, b.origin.z), _eyes)
		_seeks = RollPath.new(RollPath.flat(t._pose), RollPath.flat(b), _eyes.room, [-1.4, -0.5, 0.5, 1.4])
		_seeks.man = MAN
	elif not _seeks.over:
		if _seeks.look(3000):
			none = not _seeks.found or _seeks.long() > LONG
			path = null if none else _seeks
	_ghost.visible = on or path != null and not t.seats.values().has(0)
	if _ghost.visible:
		_ghost.global_transform = t.base()


func goes(dt: float) -> void:
	if not on or path == null or dt <= 0.0:
		return
	if who and not kitchen.cooks.has(who):
		who = 0
	if who == kitchen.me():
		var want := PACE if _wants else 0.0
		var stop := path.on(l)
		want = minf(want, sqrt(2.0 * SOFT * 0.8 * maxf(0.0, stop)) + 0.04)
		v = move_toward(v, want, SOFT * (1.0 if want > v else 2.0) * dt)
		_on(v * dt)
		_told += dt
		if _told > Travel.TELL and kitchen.linked() and multiplayer.get_peers():
			_told = 0.0
			_where.rpc(l, v)
	elif who:
		var e := _off * (1.0 - exp(-6.0 * dt))
		_off -= e
		_on(v * dt + e)
	else:
		v = 0.0
	_wants = false
	var here := path.pose(l)
	var ahead := path.pose(l + minf(1.0, path.on(l)))
	var to := clampf(-angle_difference(here.z, ahead.z) * path.way(l) * 1.3, -0.5, 0.5) if who else 0.0
	bend = lerpf(bend, to, 1.0 - exp(-5.0 * dt))


func _on(much: float) -> void:
	var was := l
	l = clampf(l + much, 0.0, path.long())
	spun += (l - was) * path.way(l)


## where the middle of the cart is, and where it looks: x, z, angle
func pose() -> Vector3:
	return path.pose(l) if path else RollPath.flat(t._pose)


## Whoever holds the shafts goes on, in this picture
func pull() -> void:
	_wants = true


func arrived() -> bool:
	return on and path != null and l >= path.long() - 0.004


# ------------------------------------------------------------ what one does

## the horse is let out, here, and it is rolled from here along this
func _may_let_out(by: int, _at: PackedVector3Array, _back: PackedByteArray) -> bool:
	return not on and near() and not Travel.moving and t.gait == 0 and not t.seats.values().has(0) and kitchen.cooks.has(by)


func _do_let_out(_by: int, at: PackedVector3Array, back: PackedByteArray) -> void:
	if at.size() < 2 or at.size() != back.size() or not at[0].is_finite():
		return
	path = RollPath.told(at, back)
	on = true
	l = 0.0
	v = 0.0
	who = 0
	t.gait = 0
	if t.hitched:
		t._do_hitch(0, false)


func _may_take(by: int, takes: bool) -> bool:
	return on and (who == 0 if takes else who == by)


## somebody has the shafts, or lets go of them
func _do_take(by: int, takes: bool) -> void:
	who = by if takes else 0
	v = 0.0
	_off = 0.0
	if takes:
		Sfx.play("wood_knock", t._pose * Vector3(OpenCart.HALF.x + 2.5, 0.6, 0), 0.6)


@rpc("any_peer", "unreliable_ordered")
func _where(far: float, fast: float) -> void:
	if on and path and multiplayer.get_remote_sender_id() == who and is_finite(far) and is_finite(fast):
		_off = far + fast * 0.05 - l
		v = fast


func _may_rolled(by: int, far: float) -> bool:
	return on and who == by and is_finite(far)


## it stands: here, for everybody. And at the end of its way it is home
func _do_rolled(_by: int, far: float) -> void:
	if not on or path == null:
		return
	l = clampf(far, 0.0, path.long())
	v = 0.0
	who = 0
	_off = 0.0
	if l < path.long() - 0.005:
		return
	begin()
	t.is_home()
	Sfx.play("thud", t.base().origin, 0.9)
	Sfx.play("wood_knock", t.base() * Vector3(OpenCart.HALF.x, 0.5, 0), 0.6, 0.9)


# ------------------------------------------------------------ late friends

func pack() -> Dictionary:
	return {way = path.tell(), l = l, who = who} if on and path else {}


func unpack(w: Dictionary) -> void:
	begin()
	if w.has("way"):
		path = RollPath.told(w.way[0], w.way[1])
		on = true
		l = w.l
		who = w.who
