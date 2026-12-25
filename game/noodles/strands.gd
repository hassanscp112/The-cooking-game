class_name Strands
extends MeshInstance3D
## A bundle of noodles as you see it: a dozen soft strings that hang, swing and lie down, and up to 72 noodles drawn along them (strand.gdshader).
## Its places are in its own space: the world while hands move it, the bowl's while it lies in one, so that it goes along with the bowl by itself.

const G := 12                    # strings
const N := 17                    # points on each: an odd number, so that there is a middle
const PULLED := 8                # strings while it is between two hands: they have to be moved one by one
const MOST := 72                 # noodles drawn; more than that nobody can count
const CUTS := [60, 34, 20]       # pieces each is drawn with: near your eyes, on the table, far away and for its shadow
const NEAR := 0.62               # metres from your eyes
const FAR := 1.6

static var _nets: Array[ArrayMesh] = []

var p := PackedVector3Array()
var v := PackedVector3Array()
var under := PackedFloat32Array()      # how deep under the soup every point is
var live := 1
var long := 0.3                  # metres
var slack := 0.03                # how much their lengths differ
var stiff := 0.10                # how little it likes sharp corners: a thick rope of dough more than a noodle
var heavy := 9.8                 # metres a second, each second
var air := 1.1                   # how much it is slowed down by itself, per second
var bounce := 0.0                # and how much of a slap on the table comes back up
var fall := 0.0                  # how fast the lowest of it came down on something in this frame
var fell_at := Vector3.ZERO
var mat := ShaderMaterial.new()
var shade := ShaderMaterial.new()
var _dark: MeshInstance3D
var _tex: ImageTexture
var _data := PackedFloat32Array()
var _rand := PackedFloat32Array()
var _on := PackedByteArray()     # points that touched something a frame ago


func _init() -> void:
	p.resize(G * N)
	v.resize(G * N)
	under.resize(G * N)
	under.fill(-1.0)
	_on.resize(G * N)
	_data.resize(G * N * 4)
	for i in G * 6:
		_rand.append(fmod(sin(i * 12.9898 + 4.1) * 43758.5453, 1.0))
	if _nets.is_empty():
		for cuts: int in CUTS:
			_nets.append(_weave(cuts))
	mesh = _nets[1]
	mat.shader = preload("res://noodles/strand.gdshader")
	mat.render_priority = 104                                # after the ink
	_tex = ImageTexture.create_from_image(Image.create_empty(N, G, false, Image.FORMAT_RGBAF))
	mat.set_shader_parameter("guides", _tex)
	mat.set_shader_parameter("points", N)
	mat.set_shader_parameter("skin", preload("res://dough/dough.png"))
	material_override = mat
	shade.shader = preload("res://noodles/strand_shade.gdshader")
	shade.render_priority = 103
	shade.set_shader_parameter("guides", _tex)
	shade.set_shader_parameter("points", N)
	_dark = MeshInstance3D.new()
	_dark.mesh = _nets[2]
	_dark.material_override = shade
	_dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dark.visible = false
	add_child(_dark)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true


## 72 ribbons without a place of their own: which string, which noodle, how far along, which side
static func _weave(cuts: int) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for n in MOST:
		var a := r.randf() * TAU
		var far := sqrt((n % 9 + 0.6) / 9.0)                   # evenly over the round of the bundle
		var o := Vector3(cos(a) * far, r.randf_range(-1, 1) * 0.8, sin(a) * far) * 0.5 + Vector3.ONE * 0.5
		s.set_color(Color(o.x, o.y, o.z, (n * 0.618034 + 0.13) - floorf(n * 0.618034 + 0.13)))
		s.set_uv2(Vector2(n % G, n))
		for i in cuts + 1:
			for side: float in [-1.0, 1.0]:
				s.set_uv(Vector2(side, float(i) / cuts))
				s.set_normal(Vector3.UP)
				s.add_vertex(Vector3(side * 0.01, 0, i * 0.01))
	for n in MOST:
		for i in cuts:
			var k := (n * (cuts + 1) + i) * 2
			for j: int in [k, k + 1, k + 2, k + 1, k + 3, k + 2]:
				s.add_index(j)
	return s.commit()


func _process(_dt: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye:
		var far := (global_transform * custom_aabb.get_center()).distance_to(eye.global_position)
		mesh = _nets[0 if far < NEAR else 1 if far < FAR else 2]


func rand(k: int) -> float:
	return absf(_rand[k % _rand.size()])


## a number from -1 to 1 for each string: where it sits beside the others
func beside(g: int) -> float:
	return 0.0 if live == 1 else (g * 2.0 + 1.0) / live - 1.0


# ---------------------------------------------------------------- moving

## how far along point i is, 0..1
func place(i: int) -> float:
	return i / (N - 1.0)


## how the strings start: from one end to the other
func stretch(a: Vector3, b: Vector3, sag := 0.0) -> void:
	for g in G:
		for i in N:
			var t := i / (N - 1.0)
			p[g * N + i] = a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
			v[g * N + i] = Vector3.ZERO


## Laid double: both ends are in one hand, the other has the loop. Every string is two from here on, exactly where it was: from the hand to
## the loop, and from the loop back to the hand. The loops lie in each other, so nothing ever crosses. Many strings: every second one goes on
func split() -> void:
	var was := p.duplicate()
	var fast := v.duplicate()
	var had := live
	var take := mini(had, PULLED / 2)
	live = take * 2
	for k in take:
		var from := k * had / take * N
		for side in 2:
			var o := (k if side == 0 else live - 1 - k) * N
			for i in N:
				var f := i * 0.5 if side == 0 else N - 1 - i * 0.5
				var j := mini(int(f), N - 2)
				p[o + i] = was[from + j].lerp(was[from + j + 1], f - j)
				v[o + i] = fast[from + j].lerp(fast[from + j + 1], f - j)
	long *= 0.5


## lying down a bundle needs all its strings, or its circles are too much alike
func widen(to: int) -> void:
	for g in range(live, mini(to, G)):
		for i in N:
			p[g * N + i] = p[(g % live) * N + i]
			v[g * N + i] = Vector3.ZERO
	live = maxi(live, mini(to, G))


## where the string's points may not go: gives back the height of what is under it. Empty: a flat table at `ground`
var bed: Callable
var ground := -INF

## One frame of hanging and swinging. pins: [[which point, place, which way the strings lie beside each other there, how firmly 0..1], ...],
## and with a fifth, -1 or 1: both ends are in the same hand, the starts on this side of it and the ends on that one
## wet: the height of the water in here, and how far around the middle it reaches
## along: how far the hand has moved: most of it they come along with, or they would fly about like hair
func swing(dt: float, pins: Array, along := Vector3.ZERO, water := -INF, reach := 0.0, middle := Vector3.ZERO) -> void:
	dt = clampf(dt, 0.002, 0.05)
	fall = 0.0
	if along != Vector3.ZERO:
		along *= 0.72
		for i in live * N:
			p[i] += along
	var steps := 1 if dt < 0.019 else 2 if dt < 0.036 else 3
	for k in steps:
		_step(dt / steps, pins, water, reach, middle)


func _step(dt: float, pins: Array, water: float, reach: float, middle: Vector3) -> void:
	var seg0 := long / (N - 1)
	var down := Vector3(0, -heavy * dt, 0)
	var keep := exp(-air * dt)
	var soak := exp(-9.0 * dt)
	var q := PackedVector3Array()
	q.resize(N)
	var free := PackedFloat32Array()
	free.resize(N)
	for g in live:
		var o := g * N
		var seg := seg0 * (1.0 + slack * (beside(g) + 0.35 * rand(g)))      # the nearer to you, the lower it hangs: so they never cross
		free.fill(1.0)
		for i in N:
			var a := p[o + i]
			var u := v[o + i]
			if a.y < water and Vector2(a.x - middle.x, a.z - middle.z).length_squared() < reach * reach:
				u = u * soak + down * 0.10                       # it hardly weighs anything in there
			else:
				u = u * keep + down
			q[i] = a + u * dt
		var at := beside(g)
		for pin: Array in pins:
			var lane := at if pin.size() < 5 else (1.0 - at) * 0.5 * float(pin[4])
			q[pin[0]] = q[pin[0]].lerp((pin[1] as Vector3) + (pin[2] as Vector3) * lane, pin[3])
			free[pin[0]] = 1.0 - float(pin[3])
		for round_ in 4:
			for n in N - 1:
				var i := n if round_ % 2 == 0 else N - 2 - n
				var d := q[i + 1] - q[i]
				var l := d.length()
				var w := free[i] + free[i + 1]
				if w == 0.0 or l < 1e-6:
					continue
				var by := d * ((l - seg) / l * (1.0 if l > seg else 0.35) / w)
				q[i] += by * free[i]
				q[i + 1] -= by * free[i + 1]
		for i in range(1, N - 1):                                # it doesn't like sharp corners
			q[i] += ((q[i - 1] + q[i + 1]) * 0.5 - q[i]) * stiff * free[i]
		for i in N:
			var a := p[o + i]
			var b := q[i]
			var back := 0.0
			var low := ground
			if bed:
				low = bed.call(b, g)
			if b.y < low and free[i] > 0.0:
				if not _on[o + i]:
					var hard := (a.y - b.y) / dt
					back = hard * bounce
					if hard > fall:
						fall = hard
						fell_at = b
				_on[o + i] = 1
				b.y = low
				b.x = lerpf(b.x, a.x, 0.45)
				b.z = lerpf(b.z, a.z, 0.45)
			elif b.y > low + 0.01:
				_on[o + i] = 0
			v[o + i] = ((b - a) / dt).limit_length(6.0) + Vector3(0, back, 0)
			p[o + i] = b


# ---------------------------------------------------------------- lying in something

## Where a point of a string lies when the bundle has come to rest in a round place: loose circles beside and on each other.
## wide: how far out they go, at the bottom and at the top, low and high: between these heights, turn: how far all of it has gone round
func nest(g: int, i: int, wide: Vector2, low: float, high: float, turn: float) -> Vector3:
	var k := (g * 5 % maxi(live, 1) + 0.5) / maxf(live, 1.0)     # which layer
	var room := lerpf(wide.x, wide.y, k)
	var out := lerpf(0.42, 0.80, rand(g * 3 + 1)) * room
	var way := minf(long, out * TAU * (N - 1) / 5.2) / (N - 1) * i / out
	var a := rand(g * 3 + 2) * TAU + way + turn
	var c := (room - out) * 0.75
	var b := g * 2.39996 + turn * 0.6
	var r := out * (1.0 + 0.15 * sin(a * 0.7 + g * 2.1))
	var x := cos(b) * c + cos(a) * r
	var z := sin(b) * c + sin(a) * r
	var far := sqrt(x * x + z * z)
	var y := lerpf(low, high, clampf(k * 0.86 + 0.14 * sin(a * 1.3 + g * 1.7), 0.0, 1.0) * (1.0 - minf(far * far / (room * room), 1.0) * 0.45))
	var by := minf(1.0, room * 0.97 / maxf(far, 0.001))
	return Vector3(x * by, y, z * by)


## every point goes to its place in the nest, `quick`: per second
func lie(dt: float, wide: Vector2, low: float, high: float, turn: float, quick: float, shake := 0.0, time := 0.0) -> void:
	var t := 1.0 - exp(-quick * dt)
	for g in live:
		var o := g * N
		for i in N:
			var to := nest(g, i, wide, low, high, turn)
			if shake > 0.0:
				to += Vector3(sin(time * 3.1 + g * 2.0 + i * 0.7), sin(time * 4.3 + g * 1.3 + i * 0.9) * 0.8, cos(time * 2.7 + g * 1.1 + i * 0.8)) * shake
			var was := p[o + i]
			p[o + i] = was.lerp(to, t)
			v[o + i] = (p[o + i] - was) / maxf(dt, 0.001)


## how deep every point is under a soup that stands at this height, or not in it at all
func soaked(water: float, reach := 9.0, middle := Vector3.ZERO) -> void:
	for i in live * N:
		var a := p[i]
		under[i] = water - a.y if water > -99.0 and Vector2(a.x - middle.x, a.z - middle.z).length_squared() < reach * reach else -1.0


## its places are told from somewhere else from now on
func move_to(to: Transform3D) -> void:
	var by := to.affine_inverse() * global_transform
	for i in G * N:
		p[i] = by * p[i]
		v[i] = by.basis * v[i]
	global_transform = to


# ---------------------------------------------------------------- drawing

func around() -> AABB:
	var b := AABB(p[0], Vector3.ZERO)
	for i in range(3, live * N, 3):
		b = b.expand(p[i])
	return b


## what was moved is shown
func draw() -> void:
	for i in live * N:
		var a := p[i]
		var k := i * 4
		_data[k] = a.x
		_data[k + 1] = a.y
		_data[k + 2] = a.z
		_data[k + 3] = under[i]
	_tex.update(Image.create_from_data(N, G, false, Image.FORMAT_RGBAF, _data.to_byte_array()))
	custom_aabb = around().grow(0.06)
	if _dark.visible:
		_dark.custom_aabb = custom_aabb.merge(AABB(custom_aabb.position - Vector3(0, 0.6, 0), custom_aabb.size))


## count: how many there really are, thick: metres, wide: times as wide as thick
func dress(count: float, thick: float, wide := 1.0) -> void:
	var n := minf(count, MOST)
	mat.set_shader_parameter("live", live)
	mat.set_shader_parameter("drawn", n)
	mat.set_shader_parameter("thick", thick * sqrt(maxf(count / n, 1.0)))
	mat.set_shader_parameter("flat_", wide)
	mat.set_shader_parameter("own", 1.0 if n <= live else 0.0)
	shade.set_shader_parameter("live", live)
	shade.set_shader_parameter("drawn", minf(n, 16.0))
	shade.set_shader_parameter("own", 1.0 if n <= live else 0.0)
	shade.set_shader_parameter("thick", thick * sqrt(maxf(count / minf(n, 16.0), 1.0)))


func tell(what: String, much: Variant) -> void:
	mat.set_shader_parameter(what, much)


## what it looks like on the table under it. floor_: how high that table is, or -INF: there is none
func shadow_on(floor_: float, much := 1.0) -> void:
	_dark.visible = floor_ > -99.0
	shade.set_shader_parameter("much", much)
	shade.set_shader_parameter("floor_", floor_)


## the parts of its look that say what shape it has go to its shadow as well
func shape(what: String, much: Variant) -> void:
	mat.set_shader_parameter(what, much)
	shade.set_shader_parameter(what, much)
