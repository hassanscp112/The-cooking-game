class_name Soft
## A value that follows another one the way a living thing does: it starts, swings a little past, and settles.

var now
var speed
var pace := 2.0            # how quick, swings a second
var calm := 0.8            # 1 stops dead, less swings past


func _init(start, how_quick := 2.0, how_calm := 0.8) -> void:
	now = start
	speed = start * 0.0
	pace = how_quick
	calm = how_calm


func follow(want, dt: float) -> Variant:
	var w := TAU * pace
	var left := minf(dt, 0.1)
	while left > 0.0:
		var d := minf(left, 0.0084)
		speed += ((want - now) * (w * w) - speed * (2.0 * calm * w)) * d
		now += speed * d
		left -= d
	return now


func jump(to) -> void:
	now = to
	speed = to * 0.0
