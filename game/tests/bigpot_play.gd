extends "res://tests/soup_play.gd"
## soup_play.gd with friends who are only puppets, so that one can film from outside:
## mate N X Z (a second or third cook stands there and looks at the pot), pulls N ROUND (takes the ladle round, 0 lets go), unseen (not my own arms)

var _pulls := {}


func _process(dt: float) -> void:
	super(dt)
	for n: int in _pulls:
		_ladle()._pulled(n, _ladle().p, _pulls[n])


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
		"unseen":
			main.kitchen.my_cook().visible = false
			main.hud.visible = false
		_:
			await super(c)
