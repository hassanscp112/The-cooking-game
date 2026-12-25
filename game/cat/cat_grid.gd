class_name CatGrid
extends RefCounted
## A net of little squares a cat can walk on, and the shortest way over it without corners.
## Which squares are full is found out by others: cat_paths.gd on the counter, cats/cat_ways.gd on the ground.

const LOOKS := 32                 # squares: so far ahead it looks for a straight way. All of a long one would take too long to think about

var grid := AStarGrid2D.new()
var _wide := Vector2i.ONE
var _cell := 0.1


func lay(from: Vector2, wide: Vector2i, cell_: float) -> void:
	_wide = wide
	_cell = cell_
	grid.region = Rect2i(Vector2i.ZERO, _wide)
	grid.cell_size = Vector2(_cell, _cell)
	grid.offset = from
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()


func cell(p: Vector2) -> Vector2i:
	return Vector2i(((p - grid.offset) / _cell).round()).clamp(Vector2i.ZERO, _wide - Vector2i.ONE)


## the way there, without corners. Empty: there is none. `near`: then as near as one gets
func way(from: Vector2, to: Vector2, near := false) -> PackedVector2Array:
	var a := cell(from)
	var b := cell(to)
	if a == b:
		return PackedVector2Array([to])
	var shut := grid.is_point_solid(a)                       # something was put down right on it: it still gets out
	grid.set_point_solid(a, false)
	var p := grid.get_point_path(a, b, near)
	grid.set_point_solid(a, shut)
	if p.size() < 2:
		return PackedVector2Array()
	p[0] = from
	if cell(p[p.size() - 1]) == b:
		p[p.size() - 1] = to
	var short := PackedVector2Array([p[0]])                  # straight on wherever nothing is in between
	var k := 0
	while k < p.size() - 1:
		var far := k + 1
		var round_ := 0.0                                    # how much the way is so far, corner by corner
		for j in range(k + 1, mini(p.size(), k + LOOKS)):
			round_ += _much(p[j - 1], p[j])
			if j > k + 1 and _much(p[k], p[j]) <= round_ * 1.03:
				far = j
		short.append(p[far])
		k = far
	var soft := PackedVector2Array()
	for i in range(1, short.size()):
		if i < short.size() - 1:
			var most := _cell * 0.8
			soft.append(short[i] + (short[i - 1] - short[i]).limit_length(most))
			soft.append(short[i] + (short[i + 1] - short[i]).limit_length(most))
		else:
			soft.append(short[i])
	return soft


## how long the straight way is, counting more what it has to step over. INF: something stands there
func _much(a: Vector2, b: Vector2) -> float:
	var n := maxi(1, ceili(a.distance_to(b) / (_cell * 0.5)))
	var sum := 0.0
	for i in range(1, n + 1):
		var c := cell(a.lerp(b, float(i) / n))
		if i < n and grid.is_point_solid(c):
			return INF
		sum += grid.get_point_weight_scale(c)
	return sum / n * a.distance_to(b)
