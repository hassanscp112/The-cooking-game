class_name Wisps
## (called Wisps because the Steam add-on brings a class of its own named Steam)
extends MultiMeshInstance3D
## All steam of the kitchen in one go. Every hot vessel gets its share of the cards, and keeps its own ones: what begins or ends
## somewhere else doesn't disturb them, and none comes or goes from one picture to the next.

const CARDS := 110
const SAME := 0.4                # a vessel that is moved takes its steam along, further than this in one picture is another vessel
const COMES := 4.0               # per second
var _mm := MultiMesh.new()
var _at: Array[Vector3] = []
var _now := PackedFloat32Array()    # how strong each card is by now
var _look: Array[Color] = []
var _used := PackedByteArray()
var _held := []                  # [[place, smoke, its cards], ...]
var _going := PackedInt32Array()    # nobody's any more
var _last := 0


func _init() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = q
	_mm.instance_count = CARDS
	_mm.visible_instance_count = 0
	multimesh = _mm
	var m := ShaderMaterial.new()
	m.shader = preload("res://liquid/steam.gdshader")
	m.set_shader_parameter("grit", preload("res://liquid/art/grit.png"))
	m.render_priority = 118
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	custom_aabb = AABB(Vector3.ZERO, Vector3.ONE)
	_now.resize(CARDS)
	_used.resize(CARDS)
	for i in CARDS:
		_at.append(Vector3.ZERO)
		_look.append(Color(0, 0, 0, 0))
		_mm.set_instance_custom_data(i, Color(0, 0, 0, 0))


## hot: [[place, wide, strength, how many cards if not the usual number, 1 for smoke], ...]
func frame(hot: Array, dt: float) -> void:
	var tick := Engine.get_process_frames()
	if tick - _last > 20:                                    # it wasn't asked for a while: what hung there is long gone
		_held.clear()
		_going.clear()
		_used.fill(0)
		for n in CARDS:
			_mm.set_instance_custom_data(n, Color(0, 0, 0, 0))
	_last = tick
	var still := []
	var low := Vector3.INF
	var high := -Vector3.INF
	for h: Array in hot:
		var at: Vector3 = h[0]
		var cards: int = h[3] if h.size() > 3 else (9 if h[1] > 0.1 else 4)
		var smoke: float = h[4] if h.size() > 4 else 0.0
		var best := -1
		var near := SAME
		for i in _held.size():
			var d: float = at.distance_to(_held[i][0])
			if d < near and _held[i][1] == smoke:
				near = d
				best = i
		var mine := PackedInt32Array()
		if best >= 0:
			mine = _held[best][2]
			_held.remove_at(best)
		while mine.size() > cards:
			_going.append(mine[-1])
			mine.remove_at(mine.size() - 1)
		while mine.size() < cards:
			var n := _used.find(0)
			if n < 0:
				break
			_used[n] = 1
			_now[n] = 0.0
			_at[n] = at
			mine.append(n)
		for n in mine:
			_now[n] = move_toward(_now[n], h[2], dt * COMES)
			_at[n] = _at[n].lerp(at, 1.0 - exp(-dt * (2.0 + 3.0 * fmod(n * 0.618, 1.0))))      # it stays behind when the pot is moved
			_mm.set_instance_transform(n, Transform3D(Basis(), _at[n]))
			_look[n] = Color(fmod(n * 0.618034, 1.0), _now[n], h[1], smoke)
			_mm.set_instance_custom_data(n, _look[n])
			low = low.min(_at[n])
			high = high.max(_at[n])
		still.append([at, smoke, mine])
	for old: Array in _held:
		_going.append_array(old[2])
	_held = still
	for i in range(_going.size() - 1, -1, -1):
		var n := _going[i]
		_now[n] = move_toward(_now[n], 0.0, dt * COMES)
		_look[n].g = _now[n]
		_mm.set_instance_custom_data(n, _look[n])
		low = low.min(_at[n])
		high = high.max(_at[n])
		if _now[n] <= 0.0:
			_used[n] = 0
			_at[n] = Vector3.ZERO
			_going.remove_at(i)
	_mm.visible_instance_count = _used.rfind(1) + 1
	Around.box(self, low - Vector3(0.5, 0.1, 0.5), high + Vector3(0.5, 1.1, 0.5))
