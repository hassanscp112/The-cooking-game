class_name Rope
extends MeshInstance3D
## A rope that hangs from one place, and from a second one while somebody holds it there. Let go, its end falls and drags over the ground.

const PIECES := 11
const THICK := 0.011
const SIDES := 5
const FINE := 4                                   # so many short straight parts between two pieces
const DOTS := ["9c835a", "6f5a3b", "b59c70", "8a7049"]           # its strands

var long := 2.7
var ground := Callable()                          # how high it is at a place
var tied := Callable()                            # gives where it is tied to
var held := Callable()                            # gives where a hand holds the other end, or nothing
var _p := PackedVector3Array()
var _was := PackedVector3Array()
var _grab := 0.0                                  # 0 to 1: the end comes up to the hand
var _from := Vector3.ZERO
static var _look: ShaderMaterial
static var _net := PackedInt32Array()


## its paint, for other ropes too: once round it is 1 across, and every fourth of a unit along it one strand
static func look() -> ShaderMaterial:
	if _look == null:
		var im := Image.create(4, 4, false, Image.FORMAT_RGB8)
		for y in 4:
			for x in 4:
				im.set_pixel(x, y, Color(DOTS[(x + y) % 4]))
		_look = ShaderMaterial.new()
		_look.shader = preload("res://horse/rope.gdshader")
		_look.set_shader_parameter("paint", ImageTexture.create_from_image(im))
	return _look


func _init() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mesh = ArrayMesh.new()
	material_override = look()
	custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 12, 120))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func take(by: Callable) -> void:
	held = by
	_grab = 0.0
	_from = _p[PIECES - 1] if _p else Vector3.ZERO


func let_go() -> void:
	held = Callable()


func _process(dt: float) -> void:
	var a: Vector3 = tied.call()
	if _p.is_empty():
		var b: Vector3 = held.call() if held.is_valid() else a + Vector3.DOWN
		_from = b
		_grab = 1.0
		for i in PIECES:
			var k := i / float(PIECES - 1)
			_p.append(a.lerp(b, k) + Vector3.DOWN * sin(PI * k) * 0.4)
		_was = _p.duplicate()
	var steps := clampi(roundi(dt * 90.0), 1, 4)
	for s in steps:
		_step(a, dt / steps)
	_draw_it()


func _step(a: Vector3, dt: float) -> void:
	var one := long / (PIECES - 1)
	for i in PIECES:
		var v := (_p[i] - _was[i]).limit_length(0.12) * 0.985
		_was[i] = _p[i]
		_p[i] += v + Vector3.DOWN * 9.8 * dt * dt
	var hand := held.is_valid()
	var end := Vector3.ZERO
	if hand:
		_grab = minf(1.0, _grab + dt * 3.0)
		end = _from.lerp(held.call(), smoothstep(0.0, 1.0, _grab))
	for k in 8:
		_p[0] = a
		if hand:
			_p[PIECES - 1] = end
		for i in PIECES - 1:
			var d := _p[i + 1] - _p[i]
			var l := maxf(d.length(), 0.0001)
			var off := d * ((l - one) / l)
			var first := i == 0
			var last := hand and i == PIECES - 2
			_p[i] += off * (0.0 if first else 1.0 if last else 0.5)
			_p[i + 1] -= off * (0.0 if last else 1.0 if first else 0.5)
	_p[0] = a
	for i in range(1, PIECES):
		var low: float = ground.call(_p[i]) + THICK
		if _p[i].y < low:                                    # it lies there, and is dragged only when it is pulled
			_p[i].y = low
			_was[i] = _was[i].lerp(_p[i], 0.6)
			_was[i].y = low


## Drawn as one bent line through its pieces, without corners
func _draw_it() -> void:
	var line := PackedVector3Array([_p[0]])
	for i in PIECES - 1:
		var before := _p[maxi(i - 1, 0)]
		var after := _p[mini(i + 2, PIECES - 1)]
		for k in range(1, FINE + 1):
			line.append(_p[i].cubic_interpolate(_p[i + 1], before, after, k / float(FINE)))
	var n := line.size()
	var at := PackedVector3Array()
	var out := PackedVector3Array()
	var uv := PackedVector2Array()
	var x := Vector3.RIGHT
	for i in n:
		if i % FINE:                                             # a bend must not dip into the ground between two pieces
			line[i].y = maxf(line[i].y, minf(line[i - i % FINE].y, line[i - i % FINE + FINE].y))
	for i in n:
		var way := (line[mini(i + 1, n - 1)] - line[maxi(i - 1, 0)]).normalized()
		x = (x - way * x.dot(way)).normalized()
		var y := way.cross(x)
		for s in SIDES + 1:
			var o := x * cos(TAU * s / SIDES) + y * sin(TAU * s / SIDES)
			out.append(o)
			at.append(line[i] + o * THICK)
			uv.append(Vector2(s / float(SIDES), i * 6.0 / FINE))
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = at
	all[Mesh.ARRAY_NORMAL] = out
	all[Mesh.ARRAY_TEX_UV] = uv
	all[Mesh.ARRAY_INDEX] = _faces()
	var m := mesh as ArrayMesh
	m.clear_surfaces()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)


static func _faces() -> PackedInt32Array:
	if _net.is_empty():
		var round_ := SIDES + 1
		for i in (PIECES - 1) * FINE:
			for s in SIDES:
				var a := i * round_ + s
				_net.append_array([a, a + round_, a + round_ + 1, a, a + round_ + 1, a + 1])
	return _net
