extends "res://travelers/tests/film.gd"
## Friends that run about, without anybody at the other end: they tell what a real one tells, 25 times a second.
##   friend SEAT X Z DEGREES                 one more                  off SEAT X Z [X Z ...]   runs there, one place after the other
##   fast SEAT SPEED                         metres a second           hop SEAT                  jumps
##   shove SEAT X Z                          from there, with so much  eyes SEAT DEGREES DEGREES  looks so far aside and up while it runs
##   hold SEAT KIND                          has this in its right hand
##   beside SEAT DX DY DZ HIGH FOV           a camera that goes along with it but does not turn with it
##   bow SEAT METRES                         bends over the table, up to 0.36
##   crouch SEAT METRES                      its head is so much lower, for something on the ground
##   spent                                   what each friend's body costs
##   gap                                     waits until nobody has anywhere to go

class Friend extends Cook:
	var way: Array[Vector2] = []
	var top := 3.9
	var v := Vector2.ZERO
	var p := Vector2.ZERO
	var y := 0.0
	var h := 0.0
	var up := 0.0
	var aside := Vector2.ZERO
	var bow := 0.0
	var deep := 0.0
	var low := 0.0                 # it sits
	var lifted: Variant            # its right hand goes there instead
	var apart := 0.0               # the farthest a hand was from what it holds,
	var arm := 0.0                 # and the longest such an arm had to be
	var spent := 0                 # what the body cost, in all
	var frames := 0
	var _told := 0.0

	func frame(dt: float) -> void:
		var from := Time.get_ticks_usec()
		super(dt)
		spent += Time.get_ticks_usec() - from
		frames += 1

	func after(dt: float) -> void:
		super(dt)
		for n in 2:
			if hands[n].held and hands[n]._t >= 1.0:
				apart = maxf(apart, hands[n].shown.origin.distance_to((hands[n].held.get_global_transform_interpolated() * hands[n].grip).origin))
				arm = maxf(arm, hands[n].shown.origin.distance_to(shoulder(Puppet.SIGN[n])))

	func _physics_process(dt: float) -> void:
		var want := Vector2.ZERO
		if way:
			var d := way[0] - p
			want = d.normalized() * top
			if d.length() < 0.35:
				way.pop_front()
		var quick := top / 0.12 if want != Vector2.ZERO else 34.0          # stands within half a metre
		if want != Vector2.ZERO and v.length() > 5.0 and v.angle_to(want) != 0.0:
			quick = 30.0
		v = v.move_toward(want, quick * dt)
		p += v * dt
		if v.length() > 0.5 and way:
			y = rotate_toward(y, atan2(-want.x, -want.y), 9.0 * dt)
		var under := kitchen.floor_at(p, h)
		if h > under + 0.02 or up > 0.0:
			up -= Stride.FALL * dt
			h = maxf(under, h + up * dt)
			if h == under:
				up = 0.0
		else:
			h = under
		_told += dt
		if _told >= 0.04:
			_told = 0.0
			var f := Basis(Vector3.UP, y + aside.x)
			var n := {head = Vector3(p.x, TALL + h - low - bow * 0.12 - deep, p.y) + f * Vector3(0, 0, -bow), yaw = y + aside.x, pitch = aside.y - 0.1, air = h - under, aim = [], squeeze = [0.0, 0.0], push = [0.0, 0.0], mood = [0, 0]}
			for i in 2:
				var s := 1.0 if i == 0 else -1.0
				n.aim.append(Transform3D(f * Basis(Vector3.RIGHT, -0.9) * Basis(Vector3.BACK, -s * 1.2), n.head + f * Vector3(s * 0.27, -0.72, -0.06)))
				if hands[i].held:
					n.aim[i] = Transform3D(f * Basis(Vector3.UP, s * 0.3), n.head + f * Vector3(s * 0.24, -0.45, -0.42))
					if i == 0 and lifted != null:
						n.aim[i] = lifted
					hands[i].held.hear(n.aim[i] * hands[i].grip.affine_inverse(), Vector3(v.x, up, v.y))
			news = n
			news_age = 0.0


var friends := {}
var _cam: Array = []


func _process(_dt: float) -> void:
	if _cam:
		var f: Friend = friends[_cam[0]]
		var at := Vector3(f.runner.feet.x, 0, f.runner.feet.z)
		main.title_cam.look_at_from_position(at + _cam[1], at + Vector3(0, _cam[2], 0))
		main.title_cam.reset_physics_interpolation()


func _do(c: String) -> void:
	var w := c.split(" ", false)
	if w.is_empty():
		return
	var k := main.kitchen
	match w[0]:
		"friend":
			var f := Friend.new()
			var seat := int(w[1])
			k.add_child(f)
			k.cooks[100 + seat] = f
			f.setup(k, 100 + seat, seat, false)
			f.p = Vector2(float(w[2]), float(w[3]))
			f.y = deg_to_rad(float(w[4]))
			f.place = f.p
			f.yaw = f.y
			f.head = Vector3(f.p.x, Cook.TALL + Clearing.high(f.p), f.p.y)
			friends[seat] = f
			for i in 10:
				await get_tree().process_frame
		"off":
			for i in range(2, w.size() - 1, 2):
				friends[int(w[1])].way.append(Vector2(float(w[i]), float(w[i + 1])))
		"fast":
			friends[int(w[1])].top = float(w[2])
		"crouch":
			friends[int(w[1])].deep = float(w[2])
		"hop":
			friends[int(w[1])].up = sqrt(2.0 * Stride.FALL * Stride.JUMP)
		"shove":
			var push := Vector3(float(w[2]), 0, float(w[3]))
			friends[int(w[1])].v += Vector2(push.x, push.z) * 0.6
			friends[int(w[1])].runner.shoved(push)
		"bow":
			friends[int(w[1])].bow = float(w[2])
		"eyes":
			friends[int(w[1])].aside = Vector2(deg_to_rad(float(w[2])), deg_to_rad(float(w[3])))
		"hold":
			for it: Item in k.items:
				if it.kind == w[2] and it.holders.is_empty():
					var f: Friend = friends[int(w[1])]
					var from := it.global_transform.affine_inverse()
					k._hold(f.peer, 0, it.id, Grips.best(it.card, 1.0, from * f.hands[0].aim.origin, from * f.shoulder(1.0)))
					break
		"spent":
			for f: Friend in friends.values():
				print("COST friend ", f.seat, ": ", snappedf(f.spent / 1000.0 / maxi(f.frames, 1), 0.001), " ms a frame, ", f.frames, " frames")
				f.spent = 0
				f.frames = 0
		"beside":
			await super("cam 0 0 0 0 0 1 " + w[6])
			_cam = [int(w[1]), Vector3(float(w[2]), float(w[3]), float(w[4])), float(w[5])]
		"gap":
			while friends.values().any(func(f: Friend) -> bool: return not f.way.is_empty() or f.up > 0.0):
				await get_tree().process_frame
		_:
			if w[0] in ["cam", "mycam", "self", "follow"]:
				_cam = []
			await super(c)
