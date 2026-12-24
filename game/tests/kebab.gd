extends "res://tests/moving.gd"
## Kebab on the manqal:   godot --headless --fixed-fps 60 res://tests/kebab.tscn [-- _browning ...]
## (the hands and the walking come from tests/moving.gd)


func tests() -> Array[Callable]:
	return [_browning, _camp_heat]


## seconds until a place is this brown
func _until(goal: float, heat: float, wet: float, sugar := 0.0) -> float:
	var b := 0.0
	var t := 0.0
	while b < goal and t < 300.0:
		wet = Browning.dry(wet, heat, 0.1)
		b = Browning.brown(b, heat, wet, 0.1, sugar)
		t += 0.1
	return t


func _browning() -> void:
	var good_ := _until(Browning.GOLDEN, 0.8, 0.0)
	var burnt := _until(Browning.BURNT, 0.8, 0.0)
	print("golden %.1f s, brown %.1f, dark %.1f, burnt %.1f; wet: brown %.1f; gentle 0.5: brown %.1f; full: burnt %.1f; sweet: burnt %.1f" % [good_, _until(Browning.BROWN, 0.8, 0.0), _until(Browning.DARK, 0.8, 0.0), burnt,
			_until(Browning.BROWN, 0.8, 1.0), _until(Browning.BROWN, 0.5, 1.0), _until(Browning.BURNT, 1.0, 0.0), _until(Browning.BURNT, 0.8, 0.0, 1.0)])
	check("golden comes well before burnt", good_ > 4.0 and burnt > good_ * 2.0, [good_, burnt])
	check("wet food browns later", _until(Browning.BROWN, 0.8, 1.0) > _until(Browning.BROWN, 0.8, 0.0) + 1.5)
	check("sweet food burns sooner", _until(Browning.BURNT, 0.8, 0.0, 1.0) < burnt * 0.5)
	check("a warm place does not brown", _until(Browning.GOLDEN, 0.29, 0.0) > 299.0)
	var b := PackedFloat32Array([0.0, 0.5, 1.2, 0.3])
	var w := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
	var h := PackedFloat32Array([0.8, 0.8, 0.9, 0.0])
	var one := Browning.brown(0.5, 0.8, 0.0, 0.25)
	var most := Browning.step(b, w, h, 0.25)
	check("many at once give the same as one by one", is_equal_approx(b[1], one) and is_equal_approx(w[0], Browning.dry(1.0, 0.8, 0.25)), [b, w, one])
	check("it says how much changed", most > 0.0 and is_equal_approx(b[3], 0.3) and b[2] <= Browning.COAL, [most, b])
	check("brown never goes back", b[1] > 0.5 and Browning.brown(0.5, 0.0, 1.0, 5.0) == 0.5)
	check("shares", is_equal_approx(Browning.share(PackedFloat32Array([0.0, 0.5, 0.9, 1.1]), 0.35, 1.0), 0.5))


func _camp_heat() -> void:
	var at := func(far: float, high: float, facing: Vector3) -> float: return Heat.camp(Clearing.FIRE + Vector3(far, high, 0), facing)
	print("camp fire, facing it: ", [[0.6, 0.3], [0.6, 0.8], [0.85, 0.3], [1.05, 0.3], [1.05, 0.8], [1.5, 0.3]].map(func(p: Array) -> float: return snappedf(at.call(p[0], p[1], Vector3.LEFT), 0.01)), " turned away ", snappedf(at.call(0.6, 0.3, Vector3.RIGHT), 0.01))
	check("nearer is hotter", at.call(0.6, 0.3, Vector3.LEFT) > at.call(1.05, 0.3, Vector3.LEFT) + 0.2)
	check("lower is hotter", at.call(0.8, 0.3, Vector3.LEFT) > at.call(0.8, 0.8, Vector3.LEFT) + 0.05)
	check("the far side gets little", at.call(0.6, 0.3, Vector3.RIGHT) < 0.1)
	check("nothing at the counter", Heat.camp(Vector3(0, 1.0, 0.4)) == 0.0)
