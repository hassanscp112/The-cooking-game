class_name Flow
extends Node
## How the soup in one vessel moves. The movement itself is a handful of numbers: one big turn, a few eddies the ladle leaves
## behind it, the ladle's own push, and the wells where hot soup comes up. The colours are carried by that movement in a small
## picture on the graphics card (dye.gdshader), the things that float ask `at()`.
##
## Places are measured from the middle of the vessel, 1 is the wall.

const NET := 20
const STEP := 1.0 / 30.0
const EDDIES := 8
const WELLS := 5
const AWAY := Vector4(9, 9, 0, 0)

var turn := 0.0                  # radians a second
var eddies: Array[Vector4] = []  # x, y, turn, size
var spoon := AWAY                # the ladle in it: where, and how fast it moves
var spoon_b := AWAY              # and a second one. A third pushes the soup round as well, but leaves no trace of its own
var wells: Array[Vector4] = []
var goal := Color.BLACK
var shown := Color.BLACK         # what most of the top looks like by now
var thick := 0.1                 # thick soup comes to rest sooner
var clear := 0.0                 # 1: water. What falls in there spreads much sooner than in soup
var busy := 0.0                  # how much is going on, 0 to about 1
var called := false                # somebody touched it since it was laid to rest, see Liquids._rests_there
var wild := 0.0                  # the same without the boiling: somebody stirs or pours
var heavy := 1.0                 # so many times slower than a small pot it starts to turn. It comes to rest more slowly too
var dots := 128                  # the picture's size: a pot needs more than a bowl
var swarm: Swarm                 # rice or lentils that go with it, or nobody
var fine := true                 # false: no picture is drawn (no screen, tests)

var _ports: Array[SubViewport] = []
var _mats: Array[ShaderMaterial] = []
var _now := 0
var _next_eddy := 0
var _who := [-1, -1]             # which ladle is which
var _from := [Vector2.INF, Vector2.INF]
var _still := [0.0, 0.0]         # seconds since each was last heard of
var _side := 1.0
var _wait := 0.0
var _pace := STEP
var _drops := []
var _boils := 0.0
var _start := 2                  # both pictures begin with one colour
var _rng := RandomNumberGenerator.new()
var _said := Color.TRANSPARENT
var _tired := 0.0
var _drawn := -1
var _rolled := 0.0
var _swam := false


func _init() -> void:
	for i in EDDIES:
		eddies.append(Vector4(0, 0, 0, 0.1))
	for i in WELLS:
		wells.append(Vector4(0, 0, 0, 0.1))


func _ready() -> void:
	fine = DisplayServer.get_name() != "headless"
	if not fine:
		return
	var mesh := _net()
	for i in 2:
		var v := SubViewport.new()
		v.size = Vector2i(dots, dots)
		v.disable_3d = true
		v.transparent_bg = true
		v.gui_disable_input = true
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		v.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
		var m := ShaderMaterial.new()
		m.shader = preload("res://liquid/dye.gdshader")
		m.set_shader_parameter("grit", preload("res://liquid/art/grit.png"))
		m.set_shader_parameter("cell", 1.0 / dots)
		m.set_shader_parameter("dt", STEP)
		var n := MeshInstance2D.new()
		n.mesh = mesh
		n.material = m
		v.add_child(n)
		add_child(v)
		_ports.append(v)
		_mats.append(m)
	for i in 2:
		_mats[i].set_shader_parameter("before", _ports[1 - i].get_texture())


func _net() -> ArrayMesh:
	var p := PackedVector2Array()
	var uv := PackedVector2Array()
	var t := PackedInt32Array()
	for y in NET + 1:
		for x in NET + 1:
			uv.append(Vector2(x, y) / NET)
			p.append(Vector2(x, y) / NET * dots)
	for y in NET:
		for x in NET:
			var a := y * (NET + 1) + x
			t.append_array([a, a + 1, a + NET + 1, a + 1, a + NET + 2, a + NET + 1])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = p
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func picture() -> Texture2D:
	return _ports[_now].get_texture() if fine else null


## all of it one colour again
func begin(c: Color) -> void:
	goal = c
	shown = c
	_start = 2
	turn = 0.0
	_drops.clear()
	for i in EDDIES:
		eddies[i].z = 0.0


## a cloud of colour, where something falls in or gives colour away
func drop(at: Vector2, size: float, c: Color, strength := 1.0) -> void:
	called = true
	if _drops.size() < 24:
		_drops.append([Vector4(at.x, at.y, size, strength), Vector4(c.r, c.g, c.b, 1.0)])


## nothing turns in there, and its colours have settled. If nobody sees it they can do that later
func still(seen: bool) -> bool:
	return busy < 0.002 and spoon.x > 5.0 and _drops.is_empty() and (not seen or _tired >= 1.0 or not fine and absf(shown.r - goal.r) + absf(shown.g - goal.g) + absf(shown.b - goal.b) < 0.004)


## a ladle is here now and moves like this. `who`: which one, if there may be two of them
func push(at: Vector2, speed: Vector2, dt: float, who := 0) -> void:
	called = true
	speed = speed.limit_length(9.0)
	var n := _who.find(who)
	if n < 0:
		n = _who.find(-1)
		if n >= 0:
			_who[n] = who
			_from[n] = at
	if n >= 0:
		_still[n] = 0.0
		var here := Vector4(at.x, at.y, speed.x * 0.8, speed.y * 0.8)
		if n == 0:
			spoon = here
		else:
			spoon_b = here
	var r2 := maxf(at.length_squared(), 0.03)
	var goes := (speed.x * at.y - speed.y * at.x) / r2
	var arm := clampf(at.length() * 1.6, 0.0, 1.0)           # near the middle it hardly turns the pot
	turn += (clampf(goes, -9.0, 9.0) * 0.75 - turn) * (1.0 - exp(-1.5 * arm * minf(speed.length(), 3.0) * dt / heavy))
	if n >= 0 and at.distance_to(_from[n]) > 0.30 and speed.length() > 0.4:
		_from[n] = at
		_side = -_side
		var along := speed.normalized()
		var size := _rng.randf_range(0.15, 0.24)
		var c := at - along * 0.10 + Vector2(along.y, -along.x) * 0.13 * _side
		eddies[_next_eddy] = Vector4(c.x, c.y, _side * minf(speed.length() * 1.5 + 0.8, 8.0), size)
		_next_eddy = (_next_eddy + 1) % EDDIES


## this one is out of it again, -1: all of them
func leave(who := -1) -> void:
	if who < 0 or _who[1] == who:
		_who[1] = -1
		spoon_b = AWAY
	if who < 0 or _who[0] == who:                            # the other one moves up
		_who = [_who[1], -1]
		_from[0] = _from[1]
		_still[0] = _still[1]
		spoon = spoon_b
		spoon_b = AWAY


## the same movement as in dye.gdshader, for things that float
func at(p: Vector2, with_spoon := true, boil := 1.0) -> Vector2:
	var r2 := minf(p.length_squared(), 1.0)
	var w := 1.0 - r2 * r2
	var v := Vector2(p.y, -p.x) * turn * (1.0 - 0.75 * r2 * r2)
	for e in eddies:
		if absf(e.z) > 0.05:
			var d := Vector2(p.x - e.x, p.y - e.y)
			var l := d.length_squared() / (e.w * e.w)
			if l < 5.0:
				v += Vector2(d.y, -d.x) * (e.z * exp(-l) * w)
	if with_spoon and spoon.x < 5.0:
		v += _round(p, spoon)
		if spoon_b.x < 5.0:
			v += _round(p, spoon_b)
	for h in wells:
		if h.z > 0.02:
			var d := Vector2(p.x - h.x, p.y - h.y)
			var l := d.length_squared() / (h.w * h.w)
			if l < 5.0:
				v += d * (h.z * exp(-l) * w * boil)
	return v - p * maxf(v.dot(p), 0.0) * r2


## how the soup gives way round a ladle
static func _round(p: Vector2, spoon_: Vector4) -> Vector2:
	var s := Vector2(p.x - spoon_.x, p.y - spoon_.y)
	var l := s.length_squared() / 0.055
	if l >= 5.0:
		return Vector2.ZERO
	var e := exp(-l)
	var c := (spoon_.z * s.y - spoon_.w * s.x) * e
	return Vector2(spoon_.z * e - 2.0 * s.y / 0.055 * c, spoon_.w * e + 2.0 * s.x / 0.055 * c)


func frame(dt: float) -> void:
	for n in [1, 0]:
		if _who[n] >= 0 and _still[n] > 0.25:                # a ladle was taken away altogether
			leave(_who[n])
		_still[n] += dt
	turn *= exp(-dt * lerpf(0.60, 1.9, clampf(thick, 0.0, 1.0)) / sqrt(heavy))
	var stirred := absf(turn) * 0.16 * sqrt(sqrt(heavy)) + maxf(Vector2(spoon.z, spoon.w).length(), Vector2(spoon_b.z, spoon_b.w).length()) * 0.12
	for i in EDDIES:
		var e := eddies[i]
		if absf(e.z) > 0.05:
			var v := Vector2(e.y, -e.x) * turn * 0.8
			e.x += v.x * dt
			e.y += v.y * dt
			var p := Vector2(e.x, e.y)
			if p.length() > 0.82:
				p = p.normalized() * 0.82
				e.x = p.x
				e.y = p.y
			e.z *= exp(-dt * lerpf(0.55, 2.2, clampf(thick, 0.0, 1.0)))
			e.w = minf(e.w + dt * 0.03, 0.34)
			eddies[i] = e
			stirred += absf(e.z) * 0.02
	wild = stirred + wells[WELLS - 1].z * 0.05
	_boils = 0.0
	for h in wells:
		_boils += h.z * 0.05
	stirred += _boils
	busy = minf(stirred, 1.5)
	shown = shown.lerp(goal, minf(1.0, _blend() * dt / STEP))
	if not fine:
		return
	_wait += dt
	if _wait < STEP * 0.98 or Engine.get_frames_drawn() == _drawn:      # with the game's window put away nothing is drawn: a new soup would stay black for ever
		return
	_drawn = Engine.get_frames_drawn()
	_pace = minf(_wait, 0.07)
	_wait = 0.0
	var news := _start > 0 or swarm != null and swarm.visible != _swam or not _drops.is_empty() or absf(goal.r - _said.r) + absf(goal.g - _said.g) + absf(goal.b - _said.b) > 0.004
	_tired = 0.0 if news or busy > 0.02 else _tired + STEP
	if _tired < 1.0:
		_step()


## mixing takes its time: nothing much by itself, a good stir does it in some seconds
func _blend() -> float:
	return 0.0008 + 0.0045 * minf(busy, 1.2) + 0.012 * clear + 0.020 * _boils      # boiling mixes as well


## the same by the second
func mixing() -> float:
	return _blend() / STEP


func _step() -> void:
	var to := 1 - _now
	var m := _mats[to]
	m.set_shader_parameter("dt", _pace)
	m.set_shader_parameter("turn", turn)
	m.set_shader_parameter("eddies", eddies)
	m.set_shader_parameter("spoon", spoon)
	m.set_shader_parameter("spoon_b", spoon_b)
	m.set_shader_parameter("wells", wells)
	m.set_shader_parameter("goal", Vector3(goal.r, goal.g, goal.b))
	m.set_shader_parameter("blend", _blend())
	m.set_shader_parameter("fresh", 0.012 + 0.05 * minf(busy, 1.0))
	m.set_shader_parameter("shift", Vector2(_rng.randf(), _rng.randf()))
	m.set_shader_parameter("fill", 1.0 if _start > 0 else 0.0)
	var swims := swarm != null and swarm.visible
	m.set_shader_parameter("corner", Swarm.corner(dots) if swims else 0)
	m.set_shader_parameter("scatter", 0.0 if _swam else 1.0)
	_swam = swims
	if swarm:
		m.set_shader_parameter("roll_was", _rolled)
		_rolled = swarm.rolled()
		m.set_shader_parameter("roll", _rolled)
		m.set_shader_parameter("grains", float(swarm.multimesh.instance_count))
		m.set_shader_parameter("apart", swarm.apart)
		m.set_shader_parameter("crowd", swarm.multimesh.visible_instance_count if swarm.apart > 0.0 else 0)
	var n := 0 if _start > 0 else mini(_drops.size(), 6)
	var where := PackedVector4Array()
	var what := PackedVector4Array()
	for i in 6:
		where.append(_drops[i][0] if i < n else Vector4(9, 9, 0.01, 0))
		what.append(_drops[i][1] if i < n else Vector4.ZERO)
	_drops = _drops.slice(n)
	m.set_shader_parameter("drops", where)
	m.set_shader_parameter("drop_colours", what)
	m.set_shader_parameter("drop_count", n)
	_start = maxi(0, _start - 1)
	_said = goal
	_ports[to].render_target_update_mode = SubViewport.UPDATE_ONCE
	_now = to
