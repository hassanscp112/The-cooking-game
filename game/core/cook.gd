class_name Cook
extends Node3D
## One player: a head and two hands. For you it carries the camera; for friends it shows a hooded cook.

const TALL := 1.64
const COLORS := [Color("d09a2c"), Color("a8321f"), Color("2f748c"), Color("5f7d34")]
const LEAN_IN := 0.30            # how far the head comes over the table
const LEAN_DOWN := 0.10

var peer := 1
var seat := 0
var title := ""
var local := false
var hands: Array[Hand] = []
var sleeve: ShaderMaterial
var place := Vector2(0, -1.25)   # feet, x and z
var yaw := PI                    # 0 looks to -Z
var pitch := -0.75
var lean := 1.0
var leaning := true
var head := Vector3.ZERO
var camera: Camera3D
var body: Node3D
var kitchen: Kitchen
var news := {}                   # latest message from this friend
var news_age := 0.0
var tag: Label3D


func setup(k: Kitchen, who: int, at_seat: int, is_local: bool) -> void:
	kitchen = k
	peer = who
	seat = at_seat
	local = is_local
	name = "Cook_%d" % who
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	sleeve = Paint.mat("res://assets/hands/hand.png").duplicate()
	sleeve.set_shader_parameter("band", COLORS[seat % 4])
	var s: Array = [[Vector2(0.0, -1.14), PI], [Vector2(0.0, 1.14), 0.0], [Vector2(0.95, -1.14), PI], [Vector2(-0.95, 1.14), 0.0]][seat % 4]
	place = s[0]
	yaw = s[1]
	_settle(0.0)
	for n in 2:
		var h := Hand.new()
		add_child(h)
		h.setup(self, n)
		h.aim = rest_place(n)
		h.shown = h.aim
		hands.append(h)
	if local:
		camera = Camera3D.new()
		camera.fov = 52
		camera.near = 0.06
		camera.far = 70
		camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(camera)
		camera.make_current()
	else:
		_dress_up()
	_place_view()


func _dress_up() -> void:
	body = Node3D.new()
	add_child(body)
	var m := Paint.part("res://assets/hands/cook.glb", "Hood")
	var p := Paint.mat("res://assets/hands/cook.png").duplicate()
	p.set_shader_parameter("band", COLORS[seat % 4])
	m.material_override = p
	body.add_child(m)
	var e := Paint.part("res://assets/hands/cook.glb", "Eyes")
	e.material_override = Paint.mat("res://assets/hands/cook.png", 1.4)
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(e)


## the cook as a moving frame: things held still stay still beside you when you walk
func global_frame() -> Transform3D:
	return Transform3D(facing(), head)


func facing() -> Basis:
	return Basis(Vector3.UP, yaw)


func gaze() -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)


func shoulder(side: float) -> Vector3:
	return head + facing() * Vector3(side * 0.19, -0.27, 0.03)


## the direction that faces the table from here
func table_yaw() -> float:
	var g := place.abs() - Kitchen.TABLE
	if g.y > g.x:
		return PI if place.y < 0.0 else 0.0
	return PI / 2 if place.x > 0.0 else -PI / 2


## where an idle hand waits: resting on the edge of the table, or hanging
func rest_place(n: int) -> Transform3D:
	var side := 1.0 if n == 0 else -1.0
	var f := facing()
	var low := head + f * Vector3(side * 0.30, -0.66, -0.12)
	var on := head + f * Vector3(side * 0.30, 0, -0.30)
	on.y = 1.026
	var b := f * Basis(Vector3.UP, side * 0.30) * Basis(Vector3.RIGHT, -0.05)
	var hang := f * Basis(Vector3.RIGHT, -0.7) * Basis(Vector3.BACK, -side * 1.2)
	return Transform3D(hang.slerp(b, lean), low.lerp(on, lean))


func _settle(dt: float) -> void:
	lean = move_toward(lean, 1.0 if leaning else 0.0, dt * 3.6)
	var e := lean * lean * (3.0 - 2.0 * lean)
	head = Vector3(place.x, TALL - LEAN_DOWN * e, place.y) + facing() * Vector3(0, 0, -LEAN_IN * e)


func _place_view() -> void:
	if camera:
		camera.global_transform = Transform3D(gaze(), head)
	if body:
		body.global_transform = Transform3D(facing() * Basis(Vector3.RIGHT, pitch * 0.55), head)


## called once a frame by the kitchen, in the right order: body, view, hands
func frame(dt: float) -> void:
	_settle(dt)
	_place_view()
	if not local:
		_follow_news(dt)


func after(dt: float) -> void:
	for h in hands:
		h.show_frame(dt, local)


func _follow_news(dt: float) -> void:
	if news.is_empty():
		return
	news_age += dt
	var t := 1.0 - exp(-14.0 * dt)
	place = place.lerp(news.place, t)
	yaw = lerp_angle(yaw, news.yaw, t)
	pitch = lerpf(pitch, news.pitch, t)
	leaning = news.leaning
	for n in 2:
		var h := hands[n]
		var a: Transform3D = news.aim[n]
		h.aim = h.aim.interpolate_with(a, 1.0 - exp(-24.0 * dt))
		h.squeeze = news.squeeze[n]
		h.push = news.push[n]
		if h.held == null:
			h.mood = ["rest", "press", "reach", "fist"][news.mood[n]]
			h.reach_to = null
			if h.mood == "reach":
				h.fingers.pose(0.15, 0.12, 0.14, 0.16, 0.2, 0.1)
				h.fingers.speed = 12.0
