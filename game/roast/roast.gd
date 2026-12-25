class_name Roast
extends Node3D
## A roast that hangs beside the camp fire on a twisted cord. A flick of the hand sets it turning, the cord winds up,
## holds, and turns it back, slower every time. The fire only browns the side it sees, see cooking/browning.gd.

const MODEL := "res://roast/roast.glb"
const SIDE := 295.0              # where it hangs, seen from the middle of the fire: degrees from the cook towards their left
const OUT := 0.80                # how far from the middle
const TIP := 1.66                # the pole's tip, the same numbers as in tools/art/roast.py
const FOOT := Vector3(-1.225, 0, -0.770)
const CORD := 0.46
const LONG := 0.52              # the leg from its loop to its lower end
const AROUND := 24
const HIGH := 14
const STIFF := 0.075             # what the cord turns back with, for every radian it is wound
const DRAG := 0.022
const EVEN := 0.65                # so much meat carries the heat up and down in itself: its foot must not be coal when its top is golden
const THICK := 0.7                # something this big takes its time

static var haste := 1.0          # for tests: the fire works so many times faster

var kitchen: Kitchen
var joint := Joint.new()
var turn := 0.0                  # how far the cord is wound, radians
var spin := 0.0                  # radians a second
var brown := PackedFloat32Array()
var wet := PackedFloat32Array()
var done := PackedFloat32Array()
var _heat := PackedFloat32Array()
var _face := PackedVector3Array()
var _spot := PackedVector3Array()
var _look := ShaderMaterial.new()
var _cord_look := ShaderMaterial.new()
var _pole_look := ShaderMaterial.new()
var _green := ShaderMaterial.new()
var _state: ImageTexture
var _hang := Node3D.new()        # what turns
var _sag := 0.0                  # how far the tip is down
var _sag_v := 0.0
var _lean := Vector2.ZERO
var _lean_v := Vector2.ZERO
var _t := 0.0
var _due := 0.0
var _held := false
var _thick := PackedFloat32Array()
var _mid := PackedVector3Array()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	var a := deg_to_rad(SIDE)
	position = Clearing.FIRE + Vector3(sin(a), 0, -cos(a)) * OUT
	position.y = Clearing.high(Vector2(position.x, position.z))
	var night: Night = null
	for n in kitchen.get_parent().get_children():
		if n is Clearing:
			night = n.night
	_pole_look.shader = preload("res://roast/pole.gdshader")
	_pole_look.set_shader_parameter("tile_a", preload("res://assets/scans/wood.png"))
	_pole_look.set_shader_parameter("tile_b", preload("res://assets/scans/bark.png"))
	_pole_look.set_shader_parameter("tint", Color(1.0, 0.76, 0.56))
	_pole_look.set_shader_parameter("foot", FOOT)
	_cord_look.shader = preload("res://roast/cord.gdshader")
	_cord_look.set_shader_parameter("tile_a", preload("res://tripod/rope.png"))
	var stone := _scan(["stone", "mud", "moss"])
	var string := _scan(["", "", ""])
	var iron := Tripod.iron()
	for m: ShaderMaterial in [_pole_look, _cord_look, stone, string, iron]:
		if night:
			night.lit(m)
	_put("Pole", _pole_look, self)
	var end := _put("Pole_End", _scan(["log_end", "burned", "moss"]), self)
	if night:
		night.lit(end.material_override)
	end.visible = true
	_put("Heap", stone, self).position.y = 0.0
	_put("Pan", iron, self).position = Vector3(0, 0.02, 0)
	add_child(_hang)
	_put("Cord", _cord_look, _hang).scale.y = CORD
	_put("Hook", iron, _hang).position.y = -CORD + 0.012
	var meat := Node3D.new()
	meat.name = "Meat"
	meat.position.y = -CORD - 0.150
	_hang.add_child(meat)
	_put("Loop", string, meat)
	_put("String", string, meat).layers = 1
	_green.shader = preload("res://look/scan.gdshader")
	for t in ["tile_a", "tile_b", "tile_c"]:
		_green.set_shader_parameter(t, preload("res://assets/scans/moss.png"))
	if night:
		night.lit(_green)
	_put("Herbs", _green, meat).layers = 1
	_look.shader = preload("res://roast/roast.gdshader")
	_look.set_shader_parameter("paint", preload("res://roast/lamb.png"))
	_look.set_shader_parameter("grain", preload("res://roast/lamb_grain.png"))
	_look.set_shader_parameter("fire_at", Clearing.FIRE + Vector3(0, 0.35, 0))
	joint.roast = self
	joint.setup("lamb_leg", kitchen.new_id(), Transform3D(), kitchen)
	kitchen.add_item(joint)
	joint.skin.material_override = _look
	joint.settle()
	_places(joint.skin.mesh)
	_picture()


func _scan(tiles: Array) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/scan.gdshader")
	for i in 3:
		m.set_shader_parameter("tile_" + "abc"[i], load("res://assets/scans/%s.png" % tiles[i]) if tiles[i] else preload("res://tripod/rope.png"))
	return m


func _put(part: String, m: Material, to: Node3D) -> MeshInstance3D:
	var n := Paint.part(MODEL, part)
	n.material_override = m
	n.layers = 2
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	to.add_child(n)
	return n


## the meat as a net of places: where each one is and which way it looks, read from the model itself
func _places(mesh: Mesh) -> void:
	var a := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	for j in HIGH:
		for i in AROUND:
			var want := Vector2((i + 0.5) / AROUND, (j + 0.5) / HIGH)
			var best := 0
			var near := INF
			for k in v.size():
				var d := Vector2((u[k].x - want.x) * 0.6, u[k].y - want.y).length_squared()
				if d < near:
					near = d
					best = k
			_spot.append(v[best])
			_face.append(n[best])
	for j in HIGH:
		var m := Vector3.ZERO
		for i in AROUND:
			m += _spot[j * AROUND + i] / AROUND
		var r := 0.0
		for i in AROUND:
			r += Vector2(_spot[j * AROUND + i].x - m.x, _spot[j * AROUND + i].z - m.z).length() / AROUND
		_thick.append(r)
		_mid.append(Vector3(m.x, 0, m.z))
	for p: PackedFloat32Array in [brown, wet, done, _heat]:
		p.resize(AROUND * HIGH)
	raw()


func raw() -> void:
	brown.fill(0.0)
	done.fill(0.0)
	wet.fill(0.6)


func _picture() -> void:
	var b := PackedByteArray()
	b.resize(AROUND * HIGH * 3)
	for i in AROUND * HIGH:
		b[i * 3] = int(clampf(brown[i] / Browning.COAL, 0.0, 1.0) * 255.0)
		b[i * 3 + 1] = int(clampf(wet[i], 0.0, 1.0) * 255.0)
		b[i * 3 + 2] = int(clampf(done[i], 0.0, 1.0) * 255.0)
	var img := Image.create_from_data(AROUND, HIGH, false, Image.FORMAT_RGB8, b)
	if _state:
		_state.update(img)
	else:
		_state = ImageTexture.create_from_image(img)
		_look.set_shader_parameter("state", _state)


## a flick of the hand: radians a second, and how hard it was bumped
func flick(speed: float, bump := Vector2.ZERO) -> void:
	spin = clampf(spin + speed, -11.0, 11.0)
	_lean_v += bump
	_sag_v -= absf(speed) * 0.012


## a hand lies on it and turns it by this much; the cord lets it
func hold(by: float) -> void:
	_held = true
	turn += by


## the hand is gone: it runs on
func let_go(speed: float) -> void:
	_held = false
	flick(speed * 1.15, Vector2(randf_range(-0.05, 0.05), randf_range(-0.05, 0.05)) + Vector2(0.0, 0.004 * absf(speed)))


## how thick it is there, and where its middle runs: `y` below its loop, metres
func thick(y: float) -> float:
	return _thick[clampi(int(-y / LONG * HIGH), 0, HIGH - 1)]


func middle(y: float) -> Vector3:
	return joint.global_basis * _mid[clampi(int(-y / LONG * HIGH), 0, HIGH - 1)]


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	for i in 4:
		var h := dt / 4.0
		if _held:
			spin = 0.0
		else:
			spin += (-turn * STIFF - spin * DRAG - signf(spin) * 0.012) * h
			turn += spin * h
		_lean_v += (-_lean * 9.8 / 1.05 - _lean_v * 0.35) * h
		_lean += _lean_v * h
		_sag_v += (-_sag * 90.0 - _sag_v * 2.6) * h
		_sag += _sag_v * h
	var bow := Vector3(0, -0.055 + _sag, 0)
	_pole_look.set_shader_parameter("bow", bow)
	var end := get_node("Pole_End") as Node3D
	end.position = bow
	_cord_look.set_shader_parameter("twist", 24.0 + turn / CORD * 1.0)
	_hang.position = Vector3(0, TIP - 0.022, 0) + bow
	_hang.basis = Basis.from_euler(Vector3(-_lean.y, 0, _lean.x))
	(_hang.get_node("Cord") as Node3D).rotation.y = 0.0
	(_hang.get_node("Hook") as Node3D).rotation.y = turn
	(_hang.get_node("Meat") as Node3D).rotation.y = turn
	joint.global_transform = (_hang.get_node("Meat") as Node3D).global_transform
	joint.home = joint.global_transform                  # tidying leaves it where it swings
	_due += dt
	if _due > 0.12:
		_cook(_due * haste)
		_due = 0.0


func _cook(dt: float) -> void:
	var to := (_hang.get_node("Meat") as Node3D).global_transform
	var mean := PackedFloat32Array()                         # what each side gets from top to bottom
	mean.resize(AROUND)
	for i in _spot.size():
		_heat[i] = Heat.camp(to * _spot[i], to.basis * _face[i])
		mean[i % AROUND] += _heat[i] / HIGH
	for i in _spot.size():
		var h := lerpf(_heat[i], mean[i % AROUND], EVEN)
		_heat[i] = h
		done[i] = minf(1.0, done[i] + maxf(0.0, h - 0.10) * 0.10 * dt)
	Browning.step(brown, wet, _heat, dt * THICK)
	var dried := clampf(Browning.share(done, 0.5), 0.0, 1.0)
	_green.set_shader_parameter("tint", Color(1.7, 2.5, 1.5).lerp(Color(1.1, 0.85, 0.42), dried))
	_picture()
	if _rng.randf() < 0.5:
		_drip(to)


## the fat runs down and falls off the lowest place
func _drip(to: Transform3D) -> void:
	var ready := 0.0
	for d in done:
		ready += d
	if ready / done.size() < 0.35:
		return
	var l := kitchen.get_node_or_null("Liquids")
	if l:
		var p := to * Vector3(_rng.randf_range(-0.015, 0.015), -LONG, _rng.randf_range(-0.015, 0.015))
		l.drops.drop(p, Vector3.ZERO, _rng.randf_range(0.0030, 0.0050), Color(0.86, 0.62, 0.26))
