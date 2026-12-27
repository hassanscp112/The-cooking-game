extends "res://tests/soup_play.gd"
## soup_play.gd with friends who are only puppets, so that one can film from outside:
## mate N X Z (a second or third cook stands there and looks at the pot), pulls N ROUND (takes the ladle round, 0 lets go), unseen (not my own arms),
## hold KIND#N (it is in my hand), feast FOOD=PIECES .. (so much of it falls into the pot, cut up), keep SECONDS, at SECOND, ladle WORD (see below)

var _pulls := {}


func _process(dt: float) -> void:
	super(dt)
	for n: int in _pulls:
		_ladle()._pulled(n, _ladle().p, _pulls[n])


	if _keep > 0.0:
		_keep -= dt
		_round += dt
		main.kitchen.flat.drag += Vector2.from_angle(_round * TAU) * 0.115 * TAU * dt
		if _keep <= 0.0:
			main.kitchen.flat.grip = false


var _keep := 0.0
var _round := 0.0


func _ladle() -> BigLadle:
	return main.kitchen.thing(39802) as BigLadle


func _do(c: String) -> void:
	var w := c.split(" ", false)
	if w.is_empty():
		return
	match w[0]:
		"mate":
			var n := int(w[1])
			var o := main.kitchen.cooks.get(n) as Cook
			if o == null:
				o = main.kitchen.add_cook(n, main.kitchen.free_seat(), "")
			var at := Vector3(float(w[2]), Cook.TALL + Clearing.high(Vector2(float(w[2]), float(w[3]))), float(w[3]))
			var to := _ladle().pot.global_position + Vector3.UP * 0.8 - at
			var g := Basis(Vector3.UP, atan2(-to.x, -to.z))
			at += g * Vector3(0, -0.10, -0.30)                       # bent over it, as one is at work
			o.news = {head = at, air = 0.0, yaw = g.get_euler().y, pitch = -0.75, aim = [Transform3D(g, at + g * Vector3(0.25, -0.6, -0.1)), Transform3D(g, at + g * Vector3(-0.25, -0.6, -0.1))],
				squeeze = [0.0, 0.0], push = [0.0, 0.0], held = [0, 0], mood = [Hand.MOODS.find("rest"), Hand.MOODS.find("rest")]}
			o.head = at
			o.place = Vector2(at.x, at.z)
			o.yaw = g.get_euler().y
		"pulls":
			if float(w[2]) == 0.0:
				_pulls.erase(int(w[1]))
				_ladle()._gone(int(w[1]))
			else:
				_pulls[int(w[1])] = float(w[2])
		"hold":                                             # hold KIND#N: it is in my hand
			var it := thing(w[1])
			var f := main.kitchen.flat
			it.home = Transform3D(it.global_basis, f.cook.head + f.cook.facing() * Vector3(0.1, -0.6, -0.5))
			it.global_position = it.home.origin
			f._spot = it.global_position
			f._choose_grip(f.hand(), it)
			main.kitchen.grab(f.hand(), it, f.hand().grip)
			f._go(FlatHands.CARRY)
		"feast":                                            # feast FOOD=PIECES ..: a new one of each is cut up and falls in, all at once. Then `boil 200` makes a soup of it
			var pot := _ladle().pot
			var n := 0
			for one in w.slice(1):
				var f: Food = main.kitchen.make(one.get_slice("=", 0), main.kitchen.new_id(), Transform3D(Basis(), pot.global_position + Vector3.UP * 1.4))
				f.settle()
				var axis := Vector3.UP if Foods.ALL[f.kind].axis == 1 else Vector3.BACK
				var size: Vector2 = f.lump.along(axis)
				var heap: Array[Food] = [f]
				for i in range(1, int(one.get_slice("=", 1))):
					var pc: Food = main.kitchen.get_node("Cuts")._split(f, axis, lerpf(size.x, size.y, float(i) / int(one.get_slice("=", 1))), main.kitchen.new_id(), true, main.kitchen.me())
					if pc:
						heap.append(pc)
				for pc in heap:
					var a := n * 2.4
					pc.global_position = pot.global_position + Vector3(cos(a), 0, sin(a)) * 0.36 * sqrt(fmod(n * 0.618, 1.0)) + Vector3.UP * (0.95 + 0.012 * n)
					pc.linear_velocity = Vector3.ZERO
					pc.reset_physics_interpolation()
					n += 1
				await get_tree().physics_frame
			await get_tree().create_timer(1.6).timeout
		"keep":                                             # keep SECONDS: circles from now on, while the next commands go on, then lets go
			_keep = float(w[1])
		"at":                                               # at SECOND: waits until so late, by the computer's clock. Two games on one computer do the same then
			while Time.get_unix_time_from_system() < float(w[1]):
				await get_tree().process_frame
		"ladle":                                            # ladle WORD: where it is, who has it, how fast the soup turns, how far my friend's hands are from its shaft
			var a := _ladle()
			var f: Flow = main.kitchen.get_node("Liquids").flows.get(a.pot.id)
			var off := -1.0
			for o: Cook in main.kitchen.cooks.values():
				if not o.local and a.pulls.has(o.peer):
					for h in o.hands:
						var q: Vector3 = a.global_transform.affine_inverse() * (h.shown * Vector3(0, -0.02, 0)) - BigLadle.FROM
						off = maxf(off, (q - BigLadle.WAY * q.dot(BigLadle.WAY)).length())
			print("LADLE %s %.3f %.3f %d %.3f %.3f %.0f" % [w[1], a.p.x, a.p.y, a.pulls.size(), f.turn if f else 0.0, off, main.kitchen.get_node("Liquids").brews[a.pot.id].amount()])
		"unseen":
			main.kitchen.my_cook().visible = false
			main.hud.visible = false
		_:
			await super(c)
