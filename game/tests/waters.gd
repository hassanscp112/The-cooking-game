extends "res://tests/lands.gd"
## Water without the kitchen: everything tests/lands.gd can, and
##   sea WIND [FROM]        this wind, and the sea has answered to it already
##   time SECONDS           the water goes on so far
##   eye X Z UP TOX TOZ FOV the eye rides UP metres over the water there and looks at the edge of the world past (TOX, TOZ)
##   boat X Z YAW GOING     the boat lies there, its bow that way (degrees), and goes so fast; it has gone so for some seconds already
##   aboard YAW DOWN FOV    the eye stands in the boat and looks that way, from its bow (degrees, 90 left)
##   whale SECONDS X Z WAY  the whale is there, so far in its round
##   drift SECONDS          a film: the eye stays over its spot and rides on the waves
var _rides := []


func act(w: PackedStringArray) -> void:
	match w[0]:
		"sea":
			land.own.from = float(w[2]) if w.size() > 2 else 250.0
			land.own.wind = float(w[1])
			land.own.sea.waves.settle()
			land.show_hour(hour)
		"time":
			land.own.sea.waves.step(float(w[1]))
		"eye":
			_rides = Array(w)
			_ride()
		"boat":
			var b: Floater = land.own.boat
			b.still = Vector2(float(w[1]), float(w[2]))
			b.yaw = deg_to_rad(float(w[3]))
			b.going = float(w[4])
			b.trail.clear()
			for i in 240:
				land.own.sea.waves.step(1.0 / 30.0)
				b._process(1.0 / 30.0)
		"aboard":
			_rides = Array(w)
			_ride()
		"whale":
			land.own._dive.merge({t = float(w[1]), at = Vector2(float(w[2]), float(w[3])), way = deg_to_rad(float(w[4])), been = true}, true)
		"drift":
			RenderingServer.render_loop_enabled = true
			var many := int(float(w[1]) * 30.0)
			print("FILM ", Engine.get_frames_drawn(), " ", many)
			for i in many:
				_ride()
				await get_tree().process_frame
			RenderingServer.render_loop_enabled = false
		_:
			await super(w)


func _ride() -> void:
	if _rides[0] == "aboard":
		var b: Floater = land.own.boat
		cam.fov = float(_rides[3])
		var up := b.global_basis.y.lerp(Vector3.UP, 0.55).normalized()      # one keeps oneself upright, but not all the way
		cam.global_position = b.global_position + b.global_basis * Vector3(-0.6, -0.38, 0.0) + up * 1.62
		var way := b.yaw + deg_to_rad(float(_rides[1]))
		var to := Vector3(cos(way), -tan(deg_to_rad(float(_rides[2]))), -sin(way))
		cam.look_at(cam.global_position + to, up)
		return
	var p := Vector2(float(_rides[1]), float(_rides[2]))
	var y: float = land.own.sea.waves.height(p, 0.0, 9.0) + float(_rides[3])
	cam.fov = float(_rides[6])
	cam.look_at_from_position(Vector3(p.x, y, p.y), Vector3(float(_rides[4]), y * 0.6, float(_rides[5])))
