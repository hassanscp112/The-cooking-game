class_name Catch
extends Item
## A fish out of the water, with the little felt hood still stuck on its front. It has no face, and nobody ever sees one:
## when a cook pulls the hood off, the front comes off with it.
## It hangs and flaps on the line, slips out of hands, and hops back to the water if one lets it lie on the jetty.

const FIT := {fish_small = Vector3(0.32, 0.27, 0.42), fish_middle = Vector3(0.62, 0.57, 0.72), fish_big = Vector3.ONE}      # the hood on each
const HOODS := [Color("a0523c"), Color("8a8f4c"), Color("a98a4c"), Color("5d6f7a")]
static var _felts := {}

var fishing: Fishing
var hood: MeshInstance3D
var hooded := true
var life := 1.0                  # how lively it still is
var long := 0.42
var fit := Vector3.ONE
var _m := ShaderMaterial.new()
var _hm := ShaderMaterial.new()
var _beat := randf() * 6.0
var _burst := 0.0                # seconds it flaps on
var _calm := 0.4                 # seconds until it flaps again
var _curl := Vector2.ZERO        # radians a metre, and how fast that changes
var _side := 1.0
var _spin := 0.0                 # which way its belly hangs


## felt, not wet skin
static func felt(tint: Color) -> ShaderMaterial:
	if not _felts.has(tint):
		var m := ShaderMaterial.new()
		m.shader = preload("res://fishing/fish.gdshader")
		m.set_shader_parameter("paint", load("res://fishing/art/tackle.png"))
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("wet", 0.12)
		_felts[tint] = m
	return _felts[tint]


func _dress() -> void:
	super()
	long = card.long
	fit = FIT[kind]
	_m.shader = preload("res://fishing/fish.gdshader")
	_m.set_shader_parameter("paint", load(String(card.file).replace(".glb", ".png")))
	_m.set_shader_parameter("body_long", long)
	skin.material_override = _m
	hood = Paint.part("res://fishing/art/tackle.glb", "Hood_Shut")
	_hm = felt(HOODS[id % HOODS.size()]).duplicate()
	_hm.set_shader_parameter("along", -long * 0.5 / fit.z)
	_hm.set_shader_parameter("body_long", long / fit.z)
	hood.material_override = _hm
	hood.transform = Transform3D(Basis.from_scale(fit), Vector3(0, 0, -long * 0.5))
	add_child(hood)
	for m in [skin, hood]:
		m.extra_cull_margin = 0.2


## where the line is tied, in the fish's own space
func loop() -> Vector3:
	return hood.transform * FishingRod.LOOP


func _process(dt: float) -> void:
	var h := minf(dt, 0.033)
	_calm -= h
	if _calm <= 0.0 and life > 0.02:
		_burst = randf_range(0.35, 0.9)
		_calm = _burst + randf_range(0.5, 1.8) / maxf(life, 0.2)
		_side = -_side
	_burst = maxf(0.0, _burst - h)
	var wild := smoothstep(0.0, 0.15, _burst) * life
	_beat += h * lerpf(3.0, 34.0, wild)
	var want := _side * sin(_beat * 0.5) * 2.6 / maxf(long, 0.2) * wild + sin(_beat * 0.2) * 0.25
	_curl.y += ((want - _curl.x) * 260.0 - _curl.y * 14.0) * h
	_curl.x += _curl.y * h
	_m.set_shader_parameter("curl", _curl.x)
	_m.set_shader_parameter("beat", _beat)
	_m.set_shader_parameter("swim", long * (0.03 + 0.10 * wild))
	if hooded:
		_hm.set_shader_parameter("curl", _curl.x * fit.z)
		_hm.set_shader_parameter("beat", _beat)
		_hm.set_shader_parameter("swim", long * (0.03 + 0.10 * wild) / fit.x)


## it throws itself about on the line
func wriggle(line: FishLine, _dt: float) -> void:
	if _burst > 0.0 and randf() < 0.22:
		var a := randf() * TAU
		line.push(Vector3(cos(a), randf() * 0.7, sin(a)) * 0.55 * life)


## it hangs by its hood: `at` the end of the line, `up` along it
func hang(at: Vector3, up: Vector3, dt: float) -> void:
	_spin += dt * (0.5 + 2.5 * sin(_beat * 0.13)) * (0.3 + life)
	if up.length() < 0.5:
		up = Vector3.UP
	var b := FishingRod._upright(up) * Basis(Vector3.UP, _spin) * Basis(Vector3.RIGHT, PI / 2)
	global_transform = Transform3D(b, at - b * loop())
