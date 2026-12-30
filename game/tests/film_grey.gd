extends Node3D
## Films the grey version of the kitchen out of a cook's eyes, or takes single pictures of it:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-method gl_compatibility --resolution 1280x720 res://tests/film_grey.tscn -- OUT_DIR plain names shots
##   ... --write-movie OUT.avi --fixed-fps 30 ... -- OUT_DIR plain names film

const EYE := 1.64
const PACE := 2.7                                            # metres a second, between running on the screen and walking in VR
## from where, to where one looks
const SHOTS := {
	"1-behind-the-cart" : [Vector3(0.0, EYE, -0.85), Vector3(0.0, 1.0, 6.0)],
	"2-turned-round": [Vector3(0.0, EYE, -0.65), Vector3(0.0, 0.75, -6.0)],
	"3-at-the-tripod": [Vector3(0.0, EYE + 0.15, -3.9), Vector3(-0.1, 0.9, -6.2)],
	"4-from-the-knives": [Vector3(4.0, EYE, -2.2), Vector3(-1.4, 0.7, -6.6)],
	"5-from-the-road": [Vector3(0.6, EYE, 12.9), Vector3(0.0, 1.0, 0.0)],
	"6-from-the-log": [Vector3(-2.2, 1.35, 6.0), Vector3(0.4, 1.0, 0.0)],
	"7-the-pool": [Vector3(0.4, EYE, -13.6), Vector3(0.3, 0.1, -19.0)],
	"9-first-evening": [Vector3(-1.9, EYE, -1.4), Vector3(1.3, 0.7, -5.3)],
	"8-over-it-all": [Vector3(9.5, 11.5, -17.0), Vector3(-0.8, 0.0, -2.6)],
}
var cam := Camera3D.new()
var place: Clearing


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	Clearing.all_near = true
	place = Clearing.new()
	add_child(place)
	add_child(cam)
	cam.fov = 72.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.make_current()
	place.night.clear_air()
	var a := OS.get_cmdline_user_args()
	for i in 8:
		await get_tree().process_frame
	if "shots" in a:
		for n: String in SHOTS:
			if a.size() > 4 and a[-1].left(2) == "n=" and a[-1].substr(2) not in n:
				continue
			var s: Array = SHOTS[n]
			cam.look_at_from_position(s[0], s[1])
			for i in 3:
				await get_tree().process_frame
			RenderingServer.force_draw(false)
			get_viewport().get_texture().get_image().save_png(a[0].path_join(n + ".png"))
	else:
		await _film()
	get_tree().quit()


func _film() -> void:
	RenderingServer.render_loop_enabled = true
	# comes from the road between the logs up to the counter, goes round its end, looks back at the travelers
	_at = Vector2(0.7, 13.6)
	_see = Vector2(0.0, 0.0)
	await _hold(0.5)
	await _go([[Vector2(0.55, 9.6), Vector2(0, 0)], [Vector2(-1.35, 6.2), Vector2(0, 0)], [Vector2(-1.0, 2.0), Vector2(0.4, -1)]])
	await _hold(0.4)
	await _go([[Vector2(-2.9, 0.9), Vector2(-2.6, -3)], [Vector2(-2.7, -0.9), Vector2(1, -2.6)], [Vector2(-0.1, -0.95), Vector2(0.3, 5)]])
	await _hold(1.3)
	# one meal: pantry, knives, tripod, cart
	await _go([[Vector2(-1.8, -1.6), Vector2(-5.1, -1.8)], [Vector2(-4.1, -1.8), Vector2(-5.3, -1.8)]])
	await _hold(0.7)
	await _go([[Vector2(-1.0, -2.4), Vector2(4, -2.6)], [Vector2(4.0, -2.5), Vector2(5.3, -2.5)]])
	await _hold(0.9)
	await _go([[Vector2(2.6, -3.4), Vector2(0, -5.5)], [Vector2(0.1, -4.45), Vector2(-0.05, -5.7)]])
	await _hold(1.0)
	await _go([[Vector2(-0.3, -3.6), Vector2(-0.4, 4)], [Vector2(-0.4, -0.95), Vector2(-0.3, 4)]])
	await _hold(1.0)
	# round the kitchen and back to the water
	await _go([[Vector2(-2.2, -3.2), Vector2(-4.8, -7)], [Vector2(-3.0, -7.4), Vector2(-4.6, -11)], [Vector2(-1.0, -11.6), Vector2(3.6, -12.4)], [Vector2(0.3, -13.8), Vector2(0.4, -19)], [Vector2(0.4, -16.8), Vector2(0.4, -20)]])
	await _hold(1.0)
	await _go([[Vector2(0.9, -15.8), Vector2(4, -14)], [Vector2(0.5, -14.6), Vector2(0, 0)]])
	await _hold(1.6)
	# and from above
	for i in 150:
		var t := smoothstep(0.0, 1.0, i / 149.0)
		var a := lerpf(-0.30, 0.95, t)
		cam.look_at_from_position(Vector3(sin(a) * 15.5, 13.5, -3.5 - cos(a) * 15.5), Vector3(0, 0, -2.6))
		await get_tree().process_frame


var _at := Vector2.ZERO
var _see := Vector2.ZERO
var _yaw := INF
var _pitch := -0.2
var _step := 0.0
var _speed := 0.0


func _frame() -> void:
	var d := _see - _at
	var yaw := atan2(-d.x, -d.y)
	_yaw = yaw if _yaw == INF else _yaw + clampf(angle_difference(_yaw, yaw) * 0.11, -0.095, 0.095)
	_pitch = lerpf(_pitch, clampf(-atan2(0.72, maxf(d.length(), 0.6)), -0.62, -0.12), 0.09)
	cam.transform = Transform3D(Basis.from_euler(Vector3(_pitch, _yaw, 0)), Vector3(_at.x, Clearing.bed(_at) + EYE + 0.018 * sin(_step * 4.2), _at.y))
	await get_tree().process_frame


func _hold(s: float) -> void:
	_speed = 0.0
	for i in int(s * 30.0) + 14:
		await _frame()


## goes to each of these places and looks at the second of each pair on the way
func _go(ways: Array) -> void:
	for w: Array in ways:
		_see = w[1]
		while _at.distance_to(w[0]) > (0.5 if w != ways[-1] else 0.06):
			_speed = minf(_speed + 0.16, minf(PACE, 0.5 + _at.distance_to(ways[-1][0]) * 2.2))
			_step += _speed / 30.0
			_at = _at.move_toward(w[0], _speed / 30.0)
			await _frame()
