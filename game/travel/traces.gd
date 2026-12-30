class_name Traces
extends Node3D
## What a horse pulls with that stands beside others and not between the shafts: a rope runs along each of its flanks from the collar to a short wooden bar behind it,
## and the bar hangs with its ring in a hook on the rail before the cart. On its way to the cart the horse carries the bar on its back, the ropes wound round the
## bar's two ends. A cook takes the bar off its back and draws it to the cart, and the ropes run off it (input/jobs/a_travel_bar.gd). Worked out after the horses
## have made their step, like travel/harness.gd. The bars hang right at the cart's front: further ahead they would make a cross with the pole between them.

const HALF := 0.33                               # of the bar
const RESTS := Vector3(0, 1.462, 0.50)           # there it lies on the horse's back, in its skeleton at rest: -z is to its head
const OVER := Vector3(0, 1.80, 1.20)             # over its hind part it goes,
const UNDER := Vector3(0.85, -0.16, 0)           # and under the driver's board, from the hinge of the shafts
const HOOK := Vector3(0.166, -0.050, 0)          # the hook on the rail, from there too
const EYE := 0.052                               # from the middle of the bar to the ring behind it
const LAYER := 5.0                               # so many turns lie side by side
const PIECES := 18                               # of a rope from the collar to the bar
const FLANK := 0.298                             # half as wide as the horse is with its blanket and half a rope: they lie on it, and don't run through it
const ROUND := 0.037                             # the middle of a rope that is wound round the bar

var train: Train
var n := 0                                       # 0 the first horse, 1 the second one
var drawn := 0.0                                 # 0 on its back, 1 at the cart: follows train.bars softly
var done := 0.0                                  # 1 its ring is over the hook
var lines := []                                  # its two ropes as they are now: the first PIECES + 1 points from the collar to the bar
var _bar := Node3D.new()
var _ropes := Cords.new()
var _iron_on_cart: MeshInstance3D
var _iron: ShaderMaterial


func _init(of: Train, number: int, night: Night) -> void:
	name = "Traces_%d" % number
	process_priority = 101
	train = of
	n = number
	_iron = Tripod.iron()
	if night:
		night.lit(_iron)
	var wood := of.t.wood
	var c := CylinderMesh.new()
	c.top_radius = 0.021
	c.bottom_radius = 0.021
	c.height = HALF * 2.0
	c.radial_segments = 9
	wood.put(_bar, c, Vector3.ZERO, 0.62).rotation.z = PI * 0.5
	var thick := CylinderMesh.new()                          # a little thicker in the middle, where the ring goes round it
	thick.top_radius = 0.026
	thick.bottom_radius = 0.026
	thick.height = 0.10
	thick.radial_segments = 9
	wood.put(_bar, thick, Vector3.ZERO, 0.52).rotation.z = PI * 0.5
	var band := MeshInstance3D.new()
	band.mesh = Pieces.rods(_ring(Vector3.ZERO, Vector3.UP, Vector3.BACK, 0.030, 0.006) + _ring(Vector3(0, 0, EYE), Vector3.UP, Vector3.BACK, 0.024, 0.0055))
	_metal(band, _bar)
	add_child(_bar)
	add_child(_ropes)
	_iron_on_cart = MeshInstance3D.new()                       # out of the rail and bent up at its end
	_iron_on_cart.name = "Pull_Hook_%d" % n
	var h := hook_at()
	var r := OpenCart.RAIL.x + 0.02
	_iron_on_cart.mesh = Pieces.rods([[Vector3(r, h.y - 0.004, h.z), Vector3(h.x - 0.012, h.y - 0.016, h.z), 0.009], [Vector3(h.x - 0.012, h.y - 0.016, h.z), Vector3(h.x + 0.012, h.y - 0.010, h.z), 0.008],
		[Vector3(h.x + 0.012, h.y - 0.010, h.z), Vector3(h.x + 0.020, h.y + 0.022, h.z), 0.0075]] + _ring(Vector3(OpenCart.RAIL.x, OpenCart.RAIL.y, h.z), Vector3.UP * 1.0, Vector3.RIGHT * 1.15, 0.036, 0.007))
	_metal(_iron_on_cart, of.t.cart.get_node("Shafts"))


static func _ring(at: Vector3, a: Vector3, b: Vector3, r: float, thick: float) -> Array:
	var out := []
	for i in 10:
		out.append([at + (a * cos(TAU * i / 10.0) + b * sin(TAU * i / 10.0)) * r, at + (a * cos(TAU * (i + 1) / 10.0) + b * sin(TAU * (i + 1) / 10.0)) * r, thick])
	return out


func _metal(m: MeshInstance3D, to: Node3D) -> void:
	m.material_override = _iron
	m.layers = 2
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(m)


func _exit_tree() -> void:
	if is_instance_valid(_iron_on_cart):
		_iron_on_cart.queue_free()


func jump() -> void:
	drawn = train.bars[n]
	done = float(train.fast(n))


func horse() -> Horse:
	return train.horse_of(n)


## to its right: 1, or -1: where nobody else stands
func outer() -> float:
	return signf(Train.side(n, 2))


## a place on its collar, as it moves now
func on_collar(p: Vector3) -> Vector3:
	var h := horse()
	return h.global_transform * h.bones.carried("neck_a", p).lerp(h.bones.carried("front", p), 0.28)


func on_back(p: Vector3) -> Vector3:
	var h := horse()
	return h.global_transform * h.bones.carried("body", p)


func hook_at() -> Vector3:
	return HOOK + Vector3(0, 0, Train.side(n, 2))


func hook() -> Vector3:
	return (train.t.cart.get_node("Shafts") as Node3D).global_transform * hook_at()


## Where the bar is when the horse pulls: on the line from the hook to its chest. As long as the pole lies on the ground the rail is tipped a little; the hook doesn't mind
func pulled() -> Transform3D:
	var h := horse()
	var from := hook()
	var to := on_collar(Harness.RING * Vector3(0, 1, 1))
	var z := (from - to).normalized()                          # to the cart
	var x := (h.global_basis.x - z * h.global_basis.x.dot(z)).normalized()
	return Transform3D(Basis(x, z.cross(x), z), from - z * EYE)


## the bar, `k` of the way from the horse's back to the cart
func bar_at(k: float) -> Transform3D:
	var h := horse()
	var rest := Transform3D(h.global_basis, on_back(RESTS))
	var end := pulled()
	var low := train.t.cart.global_transform * (Vector3(OpenCart.HALF.x, 0.80, Train.side(n, 2)) + UNDER)
	var u := clampf(k, 0.0, 1.0)
	return Transform3D(rest.basis.slerp(end.basis, smoothstep(0.2, 1.0, u)), rest.origin.bezier_interpolate(on_back(OVER), low, end.origin, u))      # over its hind part, down behind it, and in under the board


## where a hand has the bar. `far`: from its middle, metres
func grip(far: float) -> Vector3:
	return _bar.global_transform * Vector3(far, 0, 0)


func along() -> Vector3:
	return _bar.global_basis.x


func _process(dt: float) -> void:
	var h := horse() if train.two() else null
	visible = h != null and h.bones != null
	_iron_on_cart.visible = train.two()
	if not visible:
		return
	var to := train.bars[n]
	drawn = lerpf(drawn, to, 1.0 - exp(-18.0 * dt)) if absf(drawn - to) > 0.002 else to
	done = move_toward(done, float(train.fast(n)), dt / 0.20)
	var at := bar_at(drawn)
	at.origin.y += 0.03 * (1.0 - done) * smoothstep(0.8, 1.0, drawn)      # over the hook, and down onto it
	_bar.global_transform = at
	_bar.reset_physics_interpolation()
	var ropes := []
	var body: Transform3D = h.global_transform * Transform3D(h.bones.turn[h.bones.at.body], h.bones.carried("body", Vector3.ZERO))
	var from_body := body.affine_inverse()
	var full := on_collar(Harness.RING).distance_to(pulled() * Vector3(HALF - 0.05, 0, 0)) + TAU * ROUND * 1.5      # one turn and a half stays round it
	for side: float in [-1.0, 1.0]:
		var ring := on_collar(Harness.RING * Vector3(side, 1, 1))
		var off := at * Vector3(side * (HALF - 0.045), ROUND, 0)
		var far := ring.distance_to(off)
		var turns := clampf((full - far) / (TAU * ROUND), 1.5, 2.0 * LAYER)
		var p := Cords.bow(ring, off, far + lerpf(0.030, 0.004, drawn), PIECES)
		for i in range(1, PIECES):
			var q := from_body * p[i]
			var out := FLANK * smoothstep(-0.52, -0.34, q.z) * (1.0 - 0.5 * smoothstep(0.62, 1.25, q.z)) * (1.0 - 0.4 * smoothstep(1.25, 1.45, q.y))
			if absf(q.x) < out:
				p[i] = body * Vector3(out * side, q.y, q.z)
		for i in range(1, int(turns * 9.0) + 1):                 # and round and round the bar, in two layers
			var a := TAU * i / 9.0
			var w := i / 9.0
			var over := smoothstep(LAYER - 0.3, LAYER, w)
			var along_ := w if w < LAYER else 2.0 * LAYER - w
			p.append(at * Vector3(side * (HALF - 0.045 - 0.0215 * along_), cos(a) * (ROUND + 0.019 * over), sin(a) * (ROUND + 0.019 * over)))
		ropes.append(p)
	lines = ropes
	_ropes.show_ropes(train.t.cart.global_position, ropes)
