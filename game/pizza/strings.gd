class_name CheeseStrings
extends MeshInstance3D
## Hot cheese that still hangs together when a slice is taken away: strands from one side of a cut to the other. They get longer and thinner,
## sag, and tear one after the other. Only to look at: everybody's PC works them out from where the slices are.

const COLD := 0.12                       # cheese that has cooled down so far only breaks
const TEARS := [0.10, 0.40]              # metres, the first and the last
const GIVES := 0.18                      # metres a second: a strand that is held stretched gives way by itself
const EVERY := 0.0070                    # metres from one to the next
const STEPS := 9
const BACK := 0.30                       # seconds until a torn one has drawn back

var kitchen: Kitchen
var _all: Array[Strand] = []
var _mesh := ImmediateMesh.new()
var _mat := ShaderMaterial.new()


class Strand:
	var a: int                           # the two slices
	var b: int
	var p: Vector3                       # where it is fast, on the whole pizza
	var r: float                         # half as wide as it is at its ends, metres
	var tears: float                     # when it is so long
	var white: float
	var gone := -1.0                     # seconds since it tore
	var at := 0.5                        # and where
	var lean: float


func _ready() -> void:
	top_level = true
	mesh = _mesh
	_mat.shader = preload("res://pizza/strings.gdshader")
	_mat.render_priority = 102
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 6, 40))
	visible = false


func clear() -> void:
	_all.clear()


## slice `id` has been cut into a and b: a strand goes with the part that has its end
func handed(id: int, a: int, b: int, dir: Vector2, d: float) -> void:
	for s in _all:
		var to := b if dir.dot(Vector2(s.p.x, s.p.z)) > d else a
		if s.a == id:
			s.a = to
		if s.b == id:
			s.b = to


## these two have just been cut apart
func between(a: PizzaSlice, b: PizzaSlice) -> void:
	if a.whole.warm() < COLD:
		return
	var c: Array = a.piece.cuts[-1]
	var from: Vector2 = c[0]
	var to: Vector2 = c[1]
	var see := a.whole.see
	var r := RandomNumberGenerator.new()
	r.seed = a.id
	var n := int(from.distance_to(to) / EVERY)
	for i in n:
		var p := from.lerp(to, (i + r.randf()) / n)
		var uv := PizzaPiece._uv(p)
		var cover := see.covers(uv)
		var mm := see.cheese(uv, cover, see.at(p).y)
		if mm < 0.7:
			continue
		var s := Strand.new()
		s.a = a.id
		s.b = b.id
		s.p = Vector3(p.x, a.piece.high_at(p) - 0.0009, p.y)
		s.r = clampf(mm, 0.9, 3.2) * 0.001 * r.randf_range(0.60, 1.45)
		s.tears = lerpf(TEARS[0], TEARS[1], pow(r.randf(), 1.5)) * clampf(mm / 2.2, 0.5, 1.2)
		s.white = cover.w
		s.lean = r.randf_range(-1.0, 1.0)
		_all.append(s)


## a place on this slice in the world, also where it hangs down
func _end(o: PizzaSlice, p: Vector3) -> Vector3:
	var q := p - Vector3(o.piece.middle.x, 0, o.piece.middle.y)
	var d := Vector2(q.x - o.crust.x, q.z - o.crust.z).length_squared()
	return (o.drawn() if o.is_inside_tree() else o.transform) * (q - Vector3.UP * o.sag * d)


func _process(dt: float) -> void:
	if _all.is_empty():
		visible = false
		return
	_mesh.clear_surfaces()
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var from := eye.global_position
	var any := false
	var left: Array[Strand] = []
	var holds := {}
	for s in _all:
		var a := kitchen.thing(s.a) as PizzaSlice
		var b := kitchen.thing(s.b) as PizzaSlice
		if a == null or b == null:
			continue
		var pa := _end(a, s.p)
		var pb := _end(b, s.p)
		var long := pa.distance_to(pb)
		if s.gone < 0.0:
			var warm := a.whole.warm()
			if warm < COLD and long < 0.006:
				continue                                             # it has set: from now on it breaks clean
			if long > 0.03:
				s.tears -= GIVES * dt
			if long > s.tears * smoothstep(COLD * 0.5, 0.6, warm):
				s.gone = 0.0
				s.at = 0.5 + 0.3 * s.lean
		elif s.gone > BACK:
			continue
		else:
			s.gone += dt
		left.append(s)
		if s.gone < 0.0:
			for o: PizzaSlice in [a, b]:
				holds[o] = holds.get(o, 0) + 1
		if long < 0.0055:
			continue
		if not any:
			any = true
			_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		_draw(s, pa, pb, long, from)
	if any:
		_mesh.surface_end()
	visible = any
	_all = left
	for o: Variant in _held:
		if is_instance_valid(o):
			o.clings = 0
	_held = holds.keys()
	for o: PizzaSlice in holds:
		o.clings = holds[o]


var _held := []


func _draw(s: Strand, a: Vector3, b: Vector3, long: float, eye: Vector3) -> void:
	var thin := sqrt(clampf(0.012 / long, 0.02, 1.0))             # the longer, the thinner: it stays as much cheese
	var hangs := 0.16 * long * (1.0 - 0.75 * clampf(long / s.tears, 0.0, 1.0))
	if s.gone < 0.0:
		var line := PackedVector3Array()
		var wide := PackedFloat32Array()
		for i in STEPS + 1:
			var t := float(i) / STEPS
			var bow := 4.0 * t * (1.0 - t)
			line.append(a.lerp(b, t) + Vector3.DOWN * hangs * bow)
			wide.append(maxf(0.0005, s.r * lerpf(1.25, thin * 0.62, 1.0 - pow(absf(2.0 * t - 1.0), 5.0))))
		_ribbon(line, wide, eye, s.white)
		return
	var k := 1.0 - s.gone / BACK
	for end: Array in [[a, b, s.at], [b, a, 1.0 - s.at]]:
		var far: float = end[2] * k * k
		var line := PackedVector3Array()
		var wide := PackedFloat32Array()
		for i in 6:
			var t := i / 5.0
			var p: Vector3 = (end[0] as Vector3).lerp(end[1], far * t * k)
			line.append(p + Vector3.DOWN * long * far * t * t * (0.3 + 0.7 * (1.0 - k)))
			wide.append(maxf(0.0005, s.r * lerpf(1.1, thin * 0.8 + 0.25 * (1.0 - k), sqrt(t))))
		_ribbon(line, wide, eye, s.white)


## a flat band that always turns its broad side to the eye
func _ribbon(line: PackedVector3Array, wide: PackedFloat32Array, eye: Vector3, white: float) -> void:
	var l := PackedVector3Array()
	var r := PackedVector3Array()
	var way := PackedVector3Array()
	for i in line.size():
		var along := line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]
		var to := (eye - line[i]).normalized()
		var side := along.cross(to).normalized() * wide[i]
		l.append(line[i] - side)
		r.append(line[i] + side)
		way.append(to)
	for i in line.size() - 1:
		for q: Array in [[l, i, 0.0], [r, i, 1.0], [r, i + 1, 1.0], [l, i, 0.0], [r, i + 1, 1.0], [l, i + 1, 0.0]]:
			_mesh.surface_set_normal((way[q[1]] * 0.6 + Vector3.UP * 0.7 + (r[q[1]] - l[q[1]]).normalized() * (q[2] - 0.5) * 1.4).normalized())
			_mesh.surface_set_uv(Vector2(white, q[2]))
			_mesh.surface_add_vertex(q[0][q[1]])
