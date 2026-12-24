class_name Practice
extends Node
## Plays by itself like somebody who tries everything, to find crashes in a finished build:
##   CookingHands.exe -- practice 300        (seconds, then it closes itself)

var kitchen: Kitchen
var left := 60.0
var _rng := RandomNumberGenerator.new()
var _wait := 0.5
var _goal: Item
var _turns := 0


func _process(dt: float) -> void:
	left -= dt
	var f := kitchen.flat
	if left <= 0.0 or f == null:
		print("practice: %d turns, no trouble" % _turns)
		get_tree().quit()
		set_process(false)
		return
	_wait -= dt
	if _goal and not f.working():
		var c := kitchen.my_cook()
		var yaw := c.yaw
		var pitch := c.pitch
		f.look_to(_goal.global_position + Vector3.UP * 0.03)
		c.yaw = lerp_angle(yaw, c.yaw, 1.0 - exp(-9.0 * dt))
		c.pitch = lerpf(pitch, c.pitch, 1.0 - exp(-9.0 * dt))
	if f.grip:
		f.drag += Vector2.from_angle(_turns + left * 5.0) * dt * 0.9 + Vector2(0, 0.4 * dt)
	if _wait > 0.0:
		return
	_wait = _rng.randf_range(0.1, 0.9)
	f.grip = not f.grip
	if not f.grip:
		_turns += 1
		if _turns % 20 == 0:
			print("practice: turn %d, %d s left, %d fps" % [_turns, left, Engine.get_frames_per_second()])
			f.walk = Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
		else:
			f.walk = Vector2.ZERO
		if _turns % 60 == 0:
			kitchen.tidy()
		_goal = kitchen.items[_rng.randi() % kitchen.items.size()]
