class_name Fellow
extends Cook
## A friend on the big map: the hooded cook of their colour, on foot or on a horse of their own. All it knows is what the friend's own game tells
## twenty times a second (band.gd); between two words it goes on the way it went.

const HORSES := ["brown", "grey", "dun", "black"]            # by seat, so everybody knows whose is whose
const BACK := 1.42                                           # metres: a horse's back over the ground
const LEGS := 11.0                                           # m/s: faster than this a horse's legs don't go, its feet are carried along for the rest
const SEEN := 420.0                                          # further away one would not see them anyway

var solids: Solids
var horse: Horse
var at := Vector3.ZERO                                       # between the feet; on a horse, under it
var riding := true
var there := false                                           # it has said where it is
var _off := 0.0                                              # so much higher it stands than the ground does on this machine, which may not have come yet
var _horse_off := 0.0
var fast := 0.0                                              # m/s, how fast the horse really goes
var _last := 0.0
var _way := Vector3.ZERO


func begin(who: int, at_seat: int, title_: String, on: Solids) -> void:
	peer = who
	seat = at_seat
	title = title_
	solids = on
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	sleeve = Paint.mat("res://assets/hands/hand.png").duplicate()
	sleeve.set_shader_parameter("band", COLORS[seat % 4])
	for n in 2:
		var h := Free.new()
		add_child(h)
		h.setup(self, n)
		h.mood = "rest"
		hands.append(h)
	runner = Astride.on(self, seat)
	horse = Horse.new(seat + 3)
	horse.ground = func(p: Vector3) -> float: return _ground(p, horse.position.y) + _horse_off
	horse.reined = true
	horse.led = func(_dt: float) -> void: pass               # where it is, is said here
	get_parent().add_child(horse)
	horse.dress(HORSES[seat % 4], ["Collar", "Packs"])
	_hide(true)


func _exit_tree() -> void:
	if is_instance_valid(horse):
		horse.queue_free()


func _ground(p: Vector3, high: float) -> float:
	return solids.floor_at(Vector3(p.x, high, p.z))


func _hide(yes: bool) -> void:
	visible = not yes
	runner.visible = not yes
	horse.visible = not yes
	for h in hands:
		h.visible = not yes


func tell(what: Dictionary) -> void:
	news = what
	news_age = 0.0


func go_on(dt: float, eye: Vector3) -> void:
	if news.is_empty():
		return
	news_age += dt
	var ahead := minf(news_age, 0.3)
	var before := at
	var t := 1.0 - exp(-12.0 * dt)
	_way = _way.lerp(news.going, t)
	at = (at + _way * dt).lerp(news.at + news.going * ahead, t)
	var h: Array = news.horse                                # place, yaw, speed, turning
	var along := Horse.dir(h[1]) * float(h[2])
	var hp := (Vector3(horse.position.x, _last, horse.position.z) + along * dt).lerp(h[0] + along * ahead, t)
	var leapt := not there or at.distance_to(news.at) > 30.0
	if leapt:
		at = news.at
		runner._new = true
	yaw = lerp_angle(yaw, news.yaw, t) if there else news.yaw
	pitch = lerpf(pitch, news.pitch, t)
	riding = news.riding
	var near := at.distance_to(eye) < SEEN
	if near == not visible:
		_hide(not near)
		leapt = leapt or near
	if leapt or hp.distance_to(h[0]) > 30.0:
		horse.stand_at(h[0], h[1])
		hp = h[0]
		_last = hp.y
	there = true
	horse.yaw = lerp_angle(horse.yaw, h[1], t)
	horse.speed = minf(h[2], LEGS)
	if h[2] > LEGS:
		var by := Vector3(along.x, 0, along.z) * dt * (1.0 - LEGS / float(h[2]))
		by.y = (hp.y - _last) * (1.0 - LEGS / float(h[2]))
		for foot: Dictionary in horse._feet:
			foot.at += by
			foot.from += by
	_last = hp.y
	fast = h[2]
	horse._turning = h[3]
	_horse_off = clampf(h[0].y - _ground(h[0], h[0].y), -3.0, 3.0)
	horse.position = Vector3(hp.x, horse.position.y, hp.z)
	if absf(horse.position.y - hp.y) > 1.5:
		horse.position.y = hp.y
	if riding:
		at = horse.position
	place = Vector2(at.x, at.z)
	head = at + Vector3.UP * (Runner.EYES + (BACK - 0.7 if riding else 0.0))
	if not near:
		return
	_off = clampf(at.y - _ground(at, at.y), -3.0, 3.0)
	for n in hands:                                          # they come along, however fast it goes
		n.aim.origin += at - before
		n.shown.origin += at - before
	sits = _saddle if riding else Callable()
	runner.follow(dt)
	for n in hands:
		n.shown = n.aim
		n.show_frame(dt, false)


func _saddle() -> Transform3D:
	var gait := clampf(horse.speed / 11.0, 0.0, 1.0)
	var up := BACK + sin(TAU * horse._beat * (1.0 if gait > 0.6 else 2.0)) * lerpf(0.012, 0.055, gait) * clampf(horse.speed, 0.0, 1.0)
	return Transform3D(Basis(Vector3.UP, horse.yaw), horse.position + Vector3.UP * up + Horse.dir(horse.yaw) * -0.12)


## out here there is no table an arm could go through
class Free extends Hand:
	func _is_tight(_w: Vector3) -> bool:
		return false

	func _over(_w: Vector3, d: Vector3) -> Vector3:
		return d


## the friend's body, which can sit on a horse too
class Astride extends Runner:
	static func on(who: Fellow, seat_: int) -> Astride:
		var r := Astride.new()
		r.cook = who
		r.top_level = true
		who.add_child(r)
		var kind := "cook_%d" % (seat_ % 4)
		r.setup(Figure.build(kind))
		r.ground = func(p: Vector3) -> float: return who._ground(p, who.at.y) + who._off
		r.puppet.clothes.fit(Figure.of(kind, "back"), Figure.of(kind, "skirt"), Figure.of(kind, "thigh"))
		Mirror.shows(r)
		r._step_time = 0.17
		r.tired = 0.0
		r.stepped.connect(func(_foot: int, hard: float) -> void: Sfx.play("step", r.position, 0.7 * hard))
		return r

	## one leg on each side, the hands low before it where the reins would be
	func _ride(on_: Transform3D, dt: float) -> void:
		_t += dt
		_new = true
		transform = on_
		yaw = on_.basis.get_euler().y
		var fast := clampf((cook as Fellow).fast / 22.0, 0.0, 1.0)
		var look := clampf(angle_difference(yaw, cook.yaw), -1.3, 1.3)
		puppet.hips = Transform3D(Basis(Vector3.RIGHT, -0.10 * fast), Vector3(0, 0.10, 0.0))
		puppet.back = Vector3(-0.06 - 0.38 * fast + 0.02 * sin(_t * 2.0), look * 0.4, 0)
		puppet.shrug = [0.02, 0.02]
		puppet.neck = Basis(Vector3.UP, look * 0.6) * Basis(Vector3.RIGHT, clampf(cook.pitch * 0.75 + 0.40 * fast, -0.9, 0.7))
		puppet.bones.scale = Vector3.ONE
		sitting = 1.0
		puppet.trunk()
		for s in 2:
			var k: float = Puppet.SIGN[s]
			puppet.foot[s] = Transform3D(Basis(Vector3.UP, -k * 0.25), Vector3(k * 0.36, -0.50, -0.14))
			puppet.toe[s] = 0.0
			var h: Hand = cook.hands[s]
			h.aim = on_ * Transform3D(_hand_turn(Vector3(-k * 0.25, -0.15, -1.0), Vector3(-k, -0.3, 0)), Vector3(k * 0.10, 0.36, -0.40 - 0.10 * fast))
			puppet.hand[s] = Transform3D(Basis(), (transform * puppet.bones.transform).affine_inverse() * h.aim.origin)
			puppet.elbow[s] = Vector3(k * 0.8, -0.8, 0.3)
		puppet.limbs(dt)
