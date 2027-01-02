class_name Cook
extends Node3D
## One player: a head and two hands. For you it carries the camera; for friends it shows a hooded cook.

const TALL := 1.64
const COLORS := [Color("d09a2c"), Color("a8321f"), Color("2f748c"), Color("5f7d34")]
const LEAN := 0.36               # how far the head can come over the table
const ALONG_ARM := 2.4          # radians a hanging hand turns for every metre that it is behind its shoulder
const SITS := 0.74               # your eyes over what you sit on
const ON_LOG := 0.09             # and so much more on a log, where nobody has to duck: where the hood of the figure is
const KNEEL := 0.97              # lower than this under your eyes, and you go down on a knee for it

var peer := 1
var seat := 0
var title := ""
var local := false
var hands: Array[Hand] = []
var sleeve: ShaderMaterial
var place := Vector2(0, -1.25)   # feet, x and z
var yaw := PI                    # 0 looks to -Z
var pitch := -0.62
var lean_to := Vector3.INF       # what you bend over, if anything
var lean_near := 0.5             # and how near to it your head goes
var lean_low := 0.0              # and how far you go down on your knees for it, besides
var head := Vector3.ZERO
var _bend := Vector3.ZERO
var _bend_v := Vector3.ZERO
var stride := Stride.new()       # your own way of getting around
var air := 0.0                   # how high the feet are off the ground
var sits := Callable()           # somebody wheels you about: gives the place you sit on, in the world. See wood/barrow.gd
var gets_out := Callable()       # and what happens when you want to get up again
var steers := false              # the walking keys belong to what you sit on, so only a jump gets you up. See travel/travel.gd
var rides: Node                  # the horse they sit on has it: ride/ride.gd. Both legs hang down then, one at each side
var on_log := {}                 # the log you sit on, if it is one: a line of Clearing.camp().bars. See yum/yum.gd
var chews := 0.0                 # seconds: something is in the mouth
var lap := Callable()            # sitting, idle hands wait here and not on the knees: lap(side) in the world. The reins, see travel/travel.gd
var burden: Variant              # something hangs on the left arm: where an idle left hand waits then, seen from the head. See gather/trug.gd
var runner: Node                 # a friend's whole body, if there is one: travelers/runner.gd
var _walked := 0.0
var _was_at := Vector2.ZERO
var camera: Camera3D
var body: Node3D
var coat: Node3D
var kitchen: Kitchen
var news := {}                   # latest message from this friend
var news_age := 0.0
var tag: Label3D


## tests written for the camp until 0.16 put the cooks where they began then
static var seats := []


func setup(k: Kitchen, who: int, at_seat: int, is_local: bool) -> void:
	kitchen = k
	peer = who
	seat = at_seat
	local = is_local
	name = "Cook_%d" % who
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	sleeve = Paint.mat("res://assets/hands/hand.png").duplicate()
	sleeve.set_shader_parameter("band", COLORS[seat % 4])
	var z := Kitchen.TABLE.y + 0.36
	var s: Array = (seats if seats else [[Vector2(0.0, -z), PI], [Vector2(-0.95, -z), PI], [Vector2(0.95, -z), PI], [Vector2(-0.95, z), 0.0]])[seat % 4]
	place = s[0]
	yaw = s[1]
	stride.feet = Clearing.high(place)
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
		camera.fov = 60
		camera.near = 0.06
		camera.far = 70
		camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(camera)
		camera.make_current()
	else:
		_dress_up()
	_place_view()


const RUNNER := "res://travelers/runner.gd"


func _dress_up() -> void:
	if ResourceLoader.exists(RUNNER):
		runner = load(RUNNER).wear(self, seat)
		return
	body = Node3D.new()
	add_child(body)
	var m := Paint.part("res://assets/hands/cook.glb", "Hood")
	var p := Paint.mat("res://assets/hands/cook.png").duplicate()
	p.set_shader_parameter("band", COLORS[seat % 4])
	m.material_override = p
	body.add_child(m)
	if Paint.has("res://assets/hands/cook.glb", "Body"):          # the coat: it turns with you, but doesn't nod
		coat = Paint.part("res://assets/hands/cook.glb", "Body")
		coat.material_override = p
		add_child(coat)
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


const STEEP := 0.90               # looking down further than this you bend your back, and the shoulders stay behind. Or you would see where your sleeves end


## your own arms come in from further out, or they would cover the table; friends have the shoulders of their figure
func shoulder(side: float) -> Vector3:
	if runner:
		return runner.shoulder(side)
	if not local:
		return head + facing() * Vector3(side * 0.17, -0.31, 0.02)
	return head + facing() * Basis(Vector3.RIGHT, minf(0.0, pitch + STEEP)) * Vector3(side * 0.24, -0.33, 0.05)


## which way the forearm of a hand that moves itself leaves the wrist, in the world. Only a cook with real hands knows
func forearm(_h: Hand, _dt: float) -> Vector3:
	return facing().z


## the direction that faces the table from here
func table_yaw() -> float:
	var t := kitchen.table_at(place)
	var q := t.mine(place)
	var g := q.abs() - t.half
	if g.y > g.x:
		return t.turn + (PI if q.y < 0.0 else 0.0)
	return t.turn + (PI / 2 if q.x > 0.0 else -PI / 2)


## where an idle hand waits: ready in front of you, or hanging down
func rest_place(n: int, ready := 0.0) -> Transform3D:
	if n == 1 and burden != null and rides == null:          # on a horse the hand has a rein, and the basket hangs on the arm all the same
		return global_frame() * (burden as Transform3D)
	var side := 1.0 if n == 0 else -1.0
	var f := facing()
	if on_log and lap.is_valid():
		return lap.call(side)
	if on_log:                                               # on your knees
		return sits.call() * knee(side) if sits.is_valid() and ready <= 0.0 else rest_up(side)
	# beside your feet and not under your head: bent over a table, the hand would hang in it
	# when you lean, the shoulder goes and the hand stays: then it hangs along the arm, or the wrist would be bent double
	var lean := Vector3(head.x - place.x, 0, head.z - place.y).limit_length(LEAN)
	var hang := Transform3D(f * Basis(Vector3.BACK, -f.x.dot(lean) * 2.0) * Basis(Vector3.RIGHT, -0.9 + minf(f.z.dot(lean), 0.0) * ALONG_ARM) * Basis(Vector3.BACK, -side * 1.2),
			Vector3(place.x, head.y, place.y) + f * Vector3(side * 0.27, -0.72, -0.06))
	if ready <= 0.0:
		return hang
	return hang.interpolate_with(rest_up(side), ready)


## ready in front of you
func rest_up(side: float) -> Transform3D:
	var v := facing() * Basis(Vector3.RIGHT, pitch * 0.75)
	return Transform3D(v * Basis(Vector3.UP, side * 0.35) * Basis(Vector3.RIGHT, 0.25) * Basis(Vector3.BACK, -side * 0.35), head + v * Vector3(side * 0.23, -0.27, -0.43))


## a hand on its own knee, seen from what you sit on
static func knee(side: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, side * 0.18) * Basis(Vector3.RIGHT, -0.38), Vector3(side * 0.13, 0.20, -0.33))


func _settle(dt: float) -> void:
	if sits.is_valid():
		_sit()
		return
	var stand := Vector3(place.x, TALL + stride.feet, place.y)
	var want := Vector3.ZERO
	if lean_to != Vector3.INF:
		var d := Vector3(lean_to.x - stand.x, 0, lean_to.z - stand.z)
		var far := clampf(d.length() - lean_near, minf(0.0, 0.5 - lean_near), LEAN)      # or a step back from something tall
		want = d.normalized() * far + Vector3.DOWN * (maxf(absf(far) * 0.12, stand.y - lean_to.y - KNEEL) + lean_low)
	var quick := 0.70
	if _sits > 0.0:
		_sits -= dt
		want = Vector3.DOWN * 0.78
		quick = 0.24
	for i in 3:
		var e := Glide.ease_to(_bend[i], _bend_v[i], want[i], quick, dt)
		_bend[i] = e.x
		_bend_v[i] = e.y
	head = stand + _bend
	air = maxf(0.0, stride.feet - kitchen.floor_at(place, stride.feet)) if not stride.standing else 0.0


func _sit() -> void:
	var s: Transform3D = sits.call()
	head = s * Vector3(0, SITS + (ON_LOG if on_log else 0.0), -0.02)
	place = Vector2(head.x, head.z)
	stride.v = Vector2.ZERO
	stride.feet = Clearing.high(place)
	stride.standing = true
	air = 0.0
	_bend = Vector3.ZERO
	_bend_v = Vector3.ZERO


## pulled too hard, and what you pulled at came loose: you sit on your backside for a moment
func sit(secs: float) -> void:
	_sits = secs
	Sfx.play("step", Vector3(place.x, stride.feet + 0.1, place.y), 1.4, 0.7)
	Sfx.buzz(60)


var _sits := 0.0                 # seconds


## somebody pushed: metres a second
func shoved(push: Vector2) -> void:
	if local:
		stride.shoved(push)
	elif runner:
		runner.shoved(Vector3(push.x, 0, push.y))


func _place_view() -> void:
	if camera:
		camera.global_transform = Transform3D(gaze(), head)
	if body:
		body.global_transform = Transform3D(facing() * Basis(Vector3.RIGHT, pitch * 0.55), head)
	if coat:
		coat.global_transform = Transform3D(facing(), head)


## called once a frame by the kitchen, in the right order: body, view, hands
func frame(dt: float) -> void:
	if local:
		_settle(dt)
	else:
		_follow_news(dt)
		if sits.is_valid():
			_sit()
		if runner:
			runner.follow(dt)
	for h in hands:
		h.shifting(dt)
	_place_view()


func after(dt: float) -> void:
	for h in hands:
		h.show_frame(dt, local)
	var went := place.distance_to(_was_at)
	_was_at = place
	if air < 0.02:
		_walked += went
	if _walked > 0.62 + minf(went / maxf(dt, 0.001), 8.0) * 0.10:      # you hear your own steps, and your friends'. Fast ones are longer
		_walked = 0.0
		var deep := Clearing.wet(place, head.y - TALL)
		if deep < 0.05:
			Sfx.play("plank" if VillageBridges.underfoot(place) else "step", Vector3(place.x, stride.feet + 0.05, place.y), 0.8 if local else 1.0)
		else:                                                  # through water: a splash, and rings run from the legs
			Sfx.play("dip", Vector3(place.x, head.y - TALL + deep, place.y), 0.35 + deep * 0.3, randf_range(0.8, 1.0))
			get_tree().call_group("water", "touched", Vector3(place.x, 0, place.y), 0.35 + deep * 0.4)


## what a friend drinks from is close before their own eyes. Seen from outside that is deep in the hood, so it is drawn at its edge.
## `palm` where the hand has it; how far it has to come out
func out_of_hood(palm: Vector3) -> Vector3:
	var p := facing().inverse() * (palm - head)
	return facing() * Vector3(0, 0, -0.07) * smoothstep(0.24, 0.17, Vector2(p.x, p.y + 0.08).length()) * smoothstep(-0.30, -0.20, p.z)


func _follow_news(dt: float) -> void:
	if news.is_empty():
		return
	news_age += dt
	_sits = maxf(0.0, _sits - dt)
	var t := 1.0 - exp(-20.0 * dt)                            # as quickly as the things in the hands, or the arms would hang behind
	head = head.lerp(news.head, t)
	air = lerpf(air, news.air, t)
	place = Vector2(head.x, head.z)
	yaw = lerp_angle(yaw, news.yaw, t)
	pitch = lerpf(pitch, news.pitch, t)
	for n in 2:
		var h := hands[n]
		var a: Transform3D = news.aim[n]
		h.aim = h.aim.interpolate_with(a, t)
		h.squeeze = news.squeeze[n]
		h.push = news.push[n]
		if h.held == null:
			h.mood = Hand.MOODS[news.mood[n]]
			h.reach_to = null
			if h.mood == "reach":
				h.fingers.pose(0.15, 0.12, 0.14, 0.16, 0.2, 0.1)
				h.fingers.speed = 12.0
