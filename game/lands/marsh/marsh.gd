extends Node3D
## What only the reed marsh has: its own water in the mirror, the gusts that run over the reeds, lanterns and hearths that burn when it gets dark.
##   land.own.wind = 0.6; land.show_hour(17.0)

const WARM := Vector3(1.05, 0.56, 0.22)
var land: Land
var wind := 0.6
var lamps: Array[Vector4] = []
var _seen := Vector3.INF
var _lit: Array[ShaderMaterial] = []
var _plain := {}                                            # Throng: [the many it shows close by, their plainer twins in the water]
var _crown: MeshInstance3D


func _init(of: Land) -> void:
	land = of
	name = "own"
	var told: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(land.path("places.json")))
	var map: Texture2D = load(land.path("mere.png"))
	land.mat("mere").set_shader_parameter("mere", map)
	land.glass.waters.append(land.mat("mere"))
	var s := Vector4(1024, 1024, 1024, 1024)
	land.mat("edge").set_shader_parameter("boxes", [Vector4(576.5, 768.5, 223, 127) / s, Vector4(800.5, 768.5, 223, 127) / s, Vector4(576.5, 896.5, 223, 127) / s])
	if told.has("hall"):
		var h: Array = told.hall
		land.mat("woven").set_shader_parameter("mere", map)
		land.mat("woven").set_shader_parameter("hall", Vector4(h[0], h[2], h[3], h[4]))
		land.mat("woven").set_shader_parameter("hall_is", Vector4(h[5], h[6], h[7], h[1]))
	for l: Array in told.get("lamps", []):
		lamps.append(Vector4(l[0], l[1], l[2], l[3]))
	for what: String in ["near", "woven", "reeds", "bent"]:
		_lit.append(land.mat(what))
	for c in land.crowds:
		if c._many.size() > 1 and c._many[0].size() and c._many[1].size() == c._many[0].size() and c.get_child(0).material_override in [land.mat("woven")]:
			_twin(c)
	for n: Node in land.get_children():
		if n is MeshInstance3D and String(n.name).begins_with("crown"):
			_crown = n


## what stands close by is in the water in its plainer shape: nobody sees the difference there, and it costs half
func _twin(c: Throng) -> void:
	var pairs := []
	for i: int in c._many[0].size():
		var fine: MultiMeshInstance3D = c.get_child(i)
		var plain: MultiMeshInstance3D = c.get_child(c._many[0].size() + i)
		if not fine.layers & Mirror.LAYER:
			continue
		var twin: MultiMeshInstance3D = plain.duplicate()
		twin.multimesh = plain.multimesh.duplicate()
		twin.layers = Mirror.LAYER
		fine.layers &= ~Mirror.LAYER
		add_child(twin)
		pairs.append([fine, twin])
	_plain[c] = pairs


func hour(now: Dictionary) -> void:
	for m in land._all:
		m.set_shader_parameter("wind_much", wind)
	var up: Vector3 = now.up
	var dark := smoothstep(0.50, 0.30, up.y)
	land.mat("woven").set_shader_parameter("flame", dark)
	for m in _lit:
		m.set_shader_parameter("lamp_light", WARM * dark * 2.4)


## the eight lanterns nearest to the eye; the last ones are faded, so that none of them jumps on or off
func _process(_dt: float) -> void:
	for c in land.crowds:                                    # an empty crowd would still be counted (and drawn?) once
		for n: MultiMeshInstance3D in c.get_children():
			n.visible = n.multimesh.instance_count > 0
		for p: Array in _plain.get(c, []):
			var many: int = p[0].multimesh.instance_count
			p[1].visible = many > 0
			if many and (p[1].multimesh.instance_count != many or c._at != p[1].get_meta("at", Vector3.INF)):
				p[1].multimesh.instance_count = many
				p[1].multimesh.buffer = p[0].multimesh.buffer
				p[1].set_meta("at", c._at)
	var cam := get_viewport().get_camera_3d()
	if cam and _crown:                                        # the tops of the reeds as one sheet: only for whoever looks over them
		_crown.visible = cam.global_position.y > 3.2
	if cam == null or cam.global_position.distance_to(_seen) < 1.0:
		return
	_seen = cam.global_position
	var p := _seen - cam.global_basis.z * 9.0                 # rather those before the eye than those behind it
	var near := lamps.duplicate()
	var away := func(l: Vector4) -> float: return Vector3(l.x, l.y, l.z).distance_to(p) / sqrt(l.w)      # a hearth counts from further away than a lantern
	near.sort_custom(func(a: Vector4, b: Vector4) -> bool: return away.call(a) < away.call(b))
	var last: float = away.call(near[8]) if near.size() > 8 else 1e6
	var out: Array[Vector4] = []
	for i in mini(8, near.size()):
		var l: Vector4 = near[i]
		l.w *= smoothstep(0.0, 0.18, 1.0 - away.call(l) / last)
		out.append(l)
	for m in _lit:
		m.set_shader_parameter("lamps", out)

