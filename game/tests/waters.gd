extends "res://tests/lands.gd"
## Water without the kitchen: everything tests/lands.gd can, and
##   sea WIND [FROM]        this wind, and the sea has answered to it already
##   time SECONDS           the water goes on so far
##   eye X Z UP TOX TOZ FOV the eye rides UP metres over the water there and looks at the edge of the world past (TOX, TOZ)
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
	var p := Vector2(float(_rides[1]), float(_rides[2]))
	var y: float = land.own.sea.waves.height(p, 0.0, 9.0) + float(_rides[3])
	cam.fov = float(_rides[6])
	cam.look_at_from_position(Vector3(p.x, y, p.y), Vector3(float(_rides[4]), y * 0.6, float(_rides[5])))
