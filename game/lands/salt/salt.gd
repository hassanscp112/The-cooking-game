extends Node3D
## What only the salt flat has: the thin water after rain, rings in it, brine that bubbles, hot air that turns the far ground into sky.
##   land.own.wet = 1.0          how much water stands on it: 0 none, 0.5 the low half (the west), 1 all but the highest ridges, 1.25 one mirror
##   land.own.fills = 0.05       and how fast that changes, a second (0: it stays)
##   land.own.breeze = 0.3       wind on the water, 0 is a perfect mirror
##   land.own.step(at)           somebody sets a foot, a hoof or a wheel into the water
## Nothing here asks whether there is a kitchen.

const RINGS := 12
var land: Land
var wet := 0.52
var fills := 0.0
var until := 1.25
var breeze := 0.0
var hot := 1.0                                                # 0: no shivering air at noon
var _heat := 0.0
var _rings: Array[Vector4] = []
var _next := 0
var _wait := 0.0
var _pools := PackedVector4Array()
var _paints: Array[ShaderMaterial] = []
var _luck := RandomNumberGenerator.new()


func _init(of: Land) -> void:
	land = of
	name = "own"


func _ready() -> void:
	_luck.seed = 3
	for i in RINGS:
		_rings.append(Vector4(0, 0, 99, 0))
	var told: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(land.path("salt.json")))
	for p: Array in told.pools:
		_pools.append(Vector4(p[0], p[1], p[2], p[3]))
	while _pools.size() < 5:
		_pools.append(Vector4(0, 0, 0, 0))
	for what: String in ["near", "far"]:
		var m := land.mat(what)
		m.set_shader_parameter("net", load(land.path("net.png")))
		m.set_shader_parameter("holes", load(land.path("holes.png")))
		m.set_shader_parameter("pools", _pools)
		land.glass.waters.append(m)
		_paints.append(m)
	land.glass.part = 1.0                                     # half of what one sees here is the mirror: as fine as the picture itself


func hour(now: Dictionary) -> void:
	_heat = hot * smoothstep(0.55, 0.85, (now.to as Vector3).y) * smoothstep(0.3, 0.8, (now.sun as Vector3).length())
	_tell()


## rings that run over the water from here
func step(at: Vector3, how := 1.0) -> void:
	_rings[_next] = Vector4(at.x, at.z, 0.0, how)
	_next = (_next + 1) % RINGS


func _tell() -> void:
	for m in _paints:
		m.set_shader_parameter("wet", wet)
		m.set_shader_parameter("breeze", breeze)
		m.set_shader_parameter("heat", _heat)
	# the mirror rests while there is nothing to see in it
	var needed := wet > 0.02 or _heat > 0.02
	land.glass.render_target_update_mode = SubViewport.UPDATE_ALWAYS if needed else SubViewport.UPDATE_DISABLED


func _process(dt: float) -> void:
	if fills != 0.0:
		wet = clampf(wet + fills * dt, 0.0, until)
		_tell()
	_wait -= dt
	if _wait < 0.0 and _pools.size():                          # brine bubbles, now here, now there
		_wait = _luck.randf_range(0.25, 0.9)
		var p := _pools[_luck.randi() % _pools.size()]
		if p.z > 0.0:
			step(Vector3(p.x + _luck.randf_range(-0.35, 0.35) * p.z, 0.0, p.y + _luck.randf_range(-0.35, 0.35) * p.z), _luck.randf_range(0.25, 0.7))
	var all := PackedVector4Array()
	for i in RINGS:
		_rings[i].z += dt
		if _rings[i].z > 5.0:
			_rings[i].w = 0.0
		all.append(_rings[i])
	for m in _paints:
		m.set_shader_parameter("rings", all)
