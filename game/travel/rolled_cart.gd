class_name RolledCart
extends Acts
## A cart that is rolled by hand: near the place where it belongs one sees through an outline there. You hold, step in between its shafts, and roll it in, ahead and
## back, until it stands there. Let go and it stops where it is. A child of Travel. Which cart, from where and where to say its two kinds: roll_home.gd the first
## cart, roll_kitchen.gd the food cart. How the way is found: roll.gd
##
## Who rolls it moves it on their own machine and tells the others, like a driver.

const PACE := 2.7                # metres a second,
const RUNS := 2.3                 # and whoever has it goes no faster than this in a bend
const SOFT := 2.6                # and how quickly it gets there and stops

var t: Travel
var on := false                  # it is moved by hand: only `path` says where it is
var path: RollPath               # what it is on, the same for everybody
var plan: RollPath               # and the way from where it stands now, looked for on every machine and told when somebody begins
var who := 0                     # who has the shafts
var l := 0.0                     # so many metres of `path` are done
var v := 0.0
var bend := 0.0                  # how far the shafts are turned to its left
var spun := 0.0                  # what the wheels have turned, metres
var none := false                # there is no way from here
var _seeks: RollPath
var _wants := false
var _ease := 1.0
var _told := 0.0
var _off := 0.0
var _eyes := Coachman.new()      # the driver's own ones look at what is around the horses
var _ghost: Node3D


func _ready() -> void:
	process_priority = -10
	_ghost = Node3D.new()
	_ghost.name = "Outline"
	_ghost.top_level = true
	_ghost.visible = false
	add_child(_ghost)


## all these pieces to see through, as they lie on `cart_`
func _outline_of(pieces: Array, cart_: Transform3D) -> void:
	for from: Node3D in pieces:
		var all: Array[Node] = from.find_children("*", "MeshInstance3D", true, false)
		if from is MeshInstance3D:
			all.append(from)
		for m: MeshInstance3D in all:
			var o := MeshInstance3D.new()
			o.mesh = m.mesh
			o.transform = cart_.affine_inverse() * m.global_transform
			o.material_override = t._glass
			o.layers = 2
			o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_ghost.add_child(o)


func begin() -> void:
	on = false
	path = null
	plan = null
	who = 0
	l = 0.0
	v = 0.0
	bend = 0.0
	none = false
	_seeks = null


# ------------------------------------------------------------ what each of the two says

## where it is now, on the ground
func here() -> Transform3D:
	return Transform3D()


## and where it belongs
func there() -> Transform3D:
	return Transform3D()


## shall a way be looked for?
func seeks() -> bool:
	return false


## so far one rolls it at most, metres
func longest() -> float:
	return 17.0


## and stands so far before its middle
func man() -> float:
	return 0.0


## it is rolled from here: horses are let out, a rope comes off
func _leaves() -> void:
	pass


## it has come to the end of its way
func _arrives() -> void:
	pass


func _may_begin(_by: int) -> bool:
	return true


## 0..1, for the ring
func part() -> float:
	return 0.0 if path == null or not on else l / maxf(0.01, path.long())


# ------------------------------------------------------------ every picture

func looks_for_it() -> void:
	if not seeks() or _seeks and (_seeks._from.distance_to(RollPath.flat(here())) > 0.05 or _seeks._to.distance_to(RollPath.flat(there())) > 0.05):
		plan = null
		_seeks = null
		none = false
	elif _seeks == null:
		_seeks = _new_search(RollPath.flat(here()), RollPath.flat(there()))
		none = _seeks.over
	elif not _seeks.over:
		if _seeks.look(3000):
			none = not _seeks.found or _seeks.long() > longest()
			plan = null if none else _seeks
	_ghost.visible = _shown()
	if _ghost.visible:
		_ghost.global_transform = there()


func _new_search(from: Vector3, to: Vector3) -> RollPath:
	_looks_round(Vector2(from.x + to.x, from.y + to.y) * 0.5)
	var r := RollPath.new(from, to, _eyes.room, [-1.4, -0.5, 0.5, 1.4])
	r.man = man()
	return r


func _looks_round(mid: Vector2) -> void:
	t._around(mid, _eyes)


func _shown() -> bool:
	return (on or plan != null) and not t.seats.values().has(0)


func goes(dt: float) -> void:
	if not on or path == null or dt <= 0.0:
		return
	if who and not kitchen.cooks.has(who):
		who = 0
	if who == kitchen.me():
		var want := minf(PACE, RUNS / _swing()) * _ease if _wants else 0.0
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
	var here_ := path.pose(l)
	var ahead := path.pose(l + minf(1.0, path.on(l)))
	var to := clampf(-angle_difference(here_.z, ahead.z) * path.way(l) * 1.3, -0.5, 0.5) if who else 0.0
	bend = lerpf(bend, to, 1.0 - exp(-5.0 * dt))


## So much further whoever holds it goes than the cart itself: in a bend its shafts swing round
func _swing() -> float:
	if man() == 0.0:
		return 1.0
	var a := path.pose(l)
	var b := path.pose(minf(l + 0.05, path.long()))
	var far := (Vector2(b.x, b.y) + Vector2.from_angle(b.z) * man()).distance_to(Vector2(a.x, a.y) + Vector2.from_angle(a.z) * man())
	return maxf(1.0, far / 0.05)


func _on(much: float) -> void:
	var was := l
	l = clampf(l + much, 0.0, path.long())
	spun += (l - was) * path.way(l)


## where the middle of the cart is, and where it looks: x, z, angle
func pose() -> Vector3:
	return path.pose(l) if path else RollPath.flat(here())


## Whoever holds the shafts goes on, in this picture. `behind`: so far they are from where they should be, metres. Then the cart waits for them: it can't be
## faster than the one who moves it
func pull(behind := 0.0) -> void:
	_wants = true
	_ease = 1.0 - smoothstep(0.08, 0.34, behind)


func arrived() -> bool:
	return on and path != null and l >= path.long() - 0.004


# ------------------------------------------------------------ what one does

## it is rolled from here along this
func _may_let_out(by: int, _at: PackedVector3Array, _back: PackedByteArray) -> bool:
	return who == 0 and not Travel.moving and t.gait == 0 and not t.seats.values().has(0) and kitchen.cooks.has(by) and _may_begin(by)


func _do_let_out(_by: int, at: PackedVector3Array, back: PackedByteArray) -> void:
	if at.size() < 2 or at.size() != back.size() or not at[0].is_finite():
		return
	var first := not on
	path = RollPath.told(at, back)
	on = true
	l = 0.0
	v = 0.0
	who = 0
	if first:
		_leaves()


func _may_take(by: int, takes: bool) -> bool:
	return on and (who == 0 if takes else who == by)


## somebody has the shafts, or lets go of them
func _do_take(by: int, takes: bool) -> void:
	who = by if takes else 0
	v = 0.0
	_off = 0.0
	if takes:
		var p := pose()
		Sfx.play("wood_knock", Vector3(p.x, 0.6, p.y) + Vector3(cos(p.z), 0, sin(p.z)) * man(), 0.6)


@rpc("any_peer", "unreliable_ordered")
func _where(far: float, fast: float) -> void:
	if on and path and multiplayer.get_remote_sender_id() == who and is_finite(far) and is_finite(fast):
		_off = far + fast * 0.05 - l
		v = fast


func _may_rolled(by: int, far: float) -> bool:
	return on and who == by and is_finite(far)


## it stands: here, for everybody. And at the end of its way it is where it belongs
func _do_rolled(_by: int, far: float) -> void:
	if not on or path == null:
		return
	l = clampf(far, 0.0, path.long())
	v = 0.0
	who = 0
	_off = 0.0
	if l >= path.long() - 0.005:
		_arrives()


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
