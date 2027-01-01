class_name Couple
extends Node3D
## What makes a pair of two horses: a short rope from the inner side of one collar to that of the other, and the end of the pole that hangs in its bow. So they carry it
## between them and turn together. Until a cook takes it both ends of the rope hang on the second horse's ring. See input/jobs/a_travel_pair.gd and travel/train.gd

const LONG := 0.72
const END := Vector3(3.062, 0.066, 0)            # there the rope goes round the pole, seen from the hinge of the shafts: at its very end, further back it would cross it
const SLIDES := 0.11                             # over the top of a bridge the horses come nearer to the cart: so far the rope slides back on it
const THICK := 0.024                             # half as high as the pole is there
const WIDE := 0.052                              # and half as wide
const BEFORE := Vector3(0.115, -0.265, 0)        # the bow while a hand draws it over the end of the pole, from the middle between the two rings: before it

var train: Train
var tied := 0.0                                  # 1 its end is on the first horse's ring
var _rope := Cords.new()
var _catch := MeshInstance3D.new()               # the iron at its end
var _end := Vector3.ZERO
var line := PackedVector3Array()                 # as it is now
var _mid := Vector3.ZERO                         # the lowest part of the bow


func _init(of: Train, night: Night) -> void:
	name = "Couple"
	process_priority = 102
	train = of
	var iron := Tripod.iron()
	if night:
		night.lit(iron)
	_catch.mesh = Pieces.rods(Traces._ring(Vector3.ZERO, Vector3.UP, Vector3.BACK, 0.021, 0.0055))
	_catch.material_override = iron
	_catch.layers = 2
	_catch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_catch)
	add_child(_rope)


func jump() -> void:
	tied = float(train.strap)


## the ring at the inner side of a collar. `n`: 0 the first horse, 1 the second one
func ring(n: int) -> Vector3:
	return train.traces[n].on_collar(Harness.RING * Vector3(-train.traces[n].outer(), 1, 1))


func middle() -> Vector3:
	return (ring(0) + ring(1)) * 0.5


## the free end, where a hand has it
func end() -> Vector3:
	return _end


## the lowest part of the bow, where a hand draws it over the pole
func bow() -> Vector3:
	return _mid


func shafts() -> Transform3D:
	return (train.t.cart.get_node("Shafts") as Node3D).global_transform


func pole_end() -> Vector3:
	return shafts() * END


## where the rope has it now
func holds() -> Vector3:
	return Vector3(clampf((shafts().affine_inverse() * middle()).x + 0.080, END.x - SLIDES, END.x), END.y, END.z)


## so deep under the two rings the rope carries the pole, its middle
func low() -> float:
	var half := ring(0).distance_to(ring(1)) * 0.5
	return sqrt(maxf(0.01, pow(LONG * 0.5 - WIDE, 2.0) - pow(half - WIDE, 2.0))) - THICK - 0.011


func _process(dt: float) -> void:
	visible = train.wears(1) and train.traces[1].visible
	if not visible:
		return
	tied = move_toward(tied, float(train.strap), dt / 0.22)
	var c: Cook = train.kitchen.cooks.get(train.strap_of)
	var from := ring(1)
	var fwd := -train.horse().global_basis.z
	var home := from + Vector3.DOWN * 0.035 + fwd * 0.012      # both ends on one ring
	var to := home
	if c:
		to = c.hands[0].shown * Vector3(0, -0.02, -0.02)
	if tied > 0.0:
		to = to.lerp(ring(0) + Vector3.DOWN * 0.018, smoothstep(0.0, 1.0, tied))
	_end = _end.lerp(to, 1.0 - exp(-24.0 * dt)) if tied < 1.0 and dt > 0.0 and _end.distance_to(to) < 1.0 else to
	var p := Cords.bow(from, _end, LONG, 14)
	_mid = (p[7] as Vector3)
	if tied >= 1.0:
		var free := _mid
		var at := shafts()
		var k := train.t.harness.up
		var before := middle() + train.t.cart.global_basis * BEFORE
		var under := at * (holds() + Vector3(0, -THICK - 0.011, 0))
		# before the end of the pole while that comes up, then under it
		_mid = free.lerp(before, smoothstep(0.05, 0.45, k)).lerp(under, smoothstep(0.80, 1.0, k))
		var open := smoothstep(0.80, 1.0, k)
		if k > 0.0:
			var z := at.basis.z * WIDE * open * -train.traces[1].outer()
			var a := _mid - z + Vector3.UP * 0.008 * open
			var b := _mid + z + Vector3.UP * 0.008 * open
			var each := (LONG - a.distance_to(b)) * 0.5
			p = Cords.bow(from, a, each, 7)
			p.append(_mid)
			p.append_array(Cords.bow(b, _end, each, 7))
	line = p
	_rope.show_ropes(train.t.cart.global_position, [p])
	var y := (p[-2] - p[-1]).normalized()
	var x := y.cross(fwd).normalized() if absf(y.dot(fwd)) < 0.95 else y.cross(Vector3.UP).normalized()
	_catch.global_transform = Transform3D(Basis(x, y, x.cross(y)), _end - y * 0.012)
