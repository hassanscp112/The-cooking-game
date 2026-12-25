class_name Warm
extends Node
## Everything that is painted is painted once, very small and unseen, before somebody sees it: the graphics card prepares each kind of
## paint the first time it needs it, and nobody shall wait for that in the middle of cooking. The card remembers it for the next start.
## The start only waits for what stands in the title picture. The rest follows behind the menu, a little in every picture, and only
## whoever begins to cook before that is done waits for what this cart needs (main.gd). What comes to the cart later is painted when it
## comes. It finds the shaders by itself; core/paints.gd says how each one is used, a new one without a line there is painted every way.

const SLOW := 0.045              # a picture that took longer: something was prepared, one at a time from here on
const MOST := 12                 # so many at once when they are all remembered already
const REST := 0.5                # while somebody moves the pointer or presses, only one in so many seconds

## ways to use a paint: many at once, in the light of a lamp, in the light of the first lantern, throwing a shadow
const MANY := 1
const LAMP := 2
const KEY := 4
const THROWS := 8

signal finished(seconds: float)   # nothing left to do, so long after it began

const EXTRA := ["", "res://look/aimed.tres"]     # the engine's own paint, and the light on what one aims at

class Step:
	var file := ""
	var way := 0
	var part := ""               # only needed when the cart has this piece, "": always
	var spare := false           # it may come to this, but nobody waits for it: carried away from the lantern


var air: Environment             # the air of the camp: fog is part of the paint
var kitchen: Kitchen
var hurry := false               # somebody waits for it
var idle := false                # somebody cooks: only what the cart has got
var _told := false
var _steps: Array[Step] = []
var _known := {}                 # "file way" that are done or on the list
var _paints := {}                # file -> material; kept, so that nothing has to be read in again
var _view := SubViewport.new()
var _stand := Node3D.new()
var _cube := BoxMesh.new()
var _touched := -10.0
var _rest := false               # add_rest() has been called


## every shader in the game
static func shaders(dir := "res://") -> PackedStringArray:
	var out := PackedStringArray()
	for f in ResourceLoader.list_directory(dir):
		if f.ends_with("/"):
			if f not in ["tests/", "addons/", "assets/"] and not f.begins_with("."):
				out.append_array(shaders(dir + f))
		elif f.ends_with(".gdshader"):
			out.append(dir + f)
	return out


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_view.size = Vector2i(64, 64)
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_DISABLED
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	var c := Camera3D.new()
	c.environment = air
	_view.add_child(c)
	var sun := DirectionalLight3D.new()                       # always there, also in the real picture, see Night.high
	_view.add_child(sun)
	var key := SpotLight3D.new()                              # as the first lantern: the only one that throws shadows
	key.shadow_enabled = true
	key.spot_range = 5.0
	key.spot_angle = 60.0
	key.position = Vector3(0, 0.5, 0.5)
	_view.add_child(key)
	for z: float in [-2.0, -9.0]:
		var lamp := OmniLight3D.new()
		lamp.omni_range = 0.8
		lamp.position = Vector3(-1.2, 0, z)
		_view.add_child(lamp)
	_view.add_child(_stand)
	_cube.size = Vector3.ONE * 0.2


## how the paints in this picture are used, from what stands before the camera now
static func seen(root: Node, cam: Camera3D) -> Array[Step]:
	var out: Array[Step] = []
	var had := {}
	var key: Array[SpotLight3D] = []
	var lamps: Array[OmniLight3D] = []
	for l: Node in root.find_children("*", "SpotLight3D", true, false):
		key.append(l)
	for l: Node in root.find_children("*", "OmniLight3D", true, false):
		if (l as Node3D).is_visible_in_tree():
			lamps.append(l)
	var planes := cam.get_frustum()
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree():
			continue
		var box := g.global_transform * g.get_aabb()
		if g.extra_cull_margin < 1000.0 and planes.any(func(p: Plane) -> bool: return p.is_point_over(box.get_support(-p.normal))):
			continue
		var way := MANY if g is MultiMeshInstance3D or g is CPUParticles3D else 0
		if lamps.any(func(l: OmniLight3D) -> bool: return l.light_cull_mask & g.layers and _off(box, l.global_position) < l.omni_range):
			way |= LAMP
		if key.any(func(l: SpotLight3D) -> bool: return l.light_cull_mask & g.layers and _off(box, l.global_position) < l.spot_range):
			way |= KEY
		if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			way |= THROWS
		for m in _materials(g):
			while m:
				var s := m as ShaderMaterial
				if s and s.shader and s.shader.resource_path and not had.has([s.shader, way]):
					had[[s.shader, way]] = true
					var x := Step.new()
					x.file = s.shader.resource_path
					x.way = way
					out.append(x)
				m = m.next_pass
	return out


static func _off(b: AABB, p: Vector3) -> float:
	return p.clamp(b.position, b.end).distance_to(p)


static func _materials(g: GeometryInstance3D) -> Array[Material]:
	var out: Array[Material] = [g.material_overlay]
	if g.material_override:
		out.append(g.material_override)
		return out
	var mesh: Mesh = null
	if g is MeshInstance3D:
		mesh = g.mesh
	elif g is MultiMeshInstance3D and g.multimesh:
		mesh = g.multimesh.mesh
	for i in mesh.get_surface_count() if mesh else 0:
		var own: Material = (g as MeshInstance3D).get_surface_override_material(i) if g is MeshInstance3D else null
		out.append(own if own else mesh.surface_get_material(i))
	return out


func add(some: Array[Step]) -> void:
	for s in some:
		var k := "%s %d" % [s.file, s.way]
		if not _known.has(k):
			_known[k] = true
			_steps.append(s)


## all there are
func add_rest() -> void:
	var owner_of := {}
	for d in ResourceLoader.list_directory("res://"):
		if ResourceLoader.exists("res://" + d + "part.gd"):
			var p: RefCounted = load("res://" + d + "part.gd").new()
			if p.get("node"):
				owner_of["res://" + d] = str(p.get("title"))
	var some: Array[Step] = []
	for f in shaders():
		var ways: Array = Paints.USED.get(f.trim_prefix("res://"), Paints.ANY)
		var more := ways.filter(func(w: int) -> bool: return w & KEY and not ways.has(w & ~KEY)).map(func(w: int) -> int: return w & ~KEY)
		for way: int in ways + more:
			var s := Step.new()
			s.file = f
			s.way = way
			s.spare = way in more
			s.part = owner_of.get("res://" + f.get_slice("/", 2) + "/", "")
			some.append(s)
	some.sort_custom(func(a: Step, b: Step) -> bool: return b.spare and not a.spare)
	for f: String in EXTRA:
		for way in Paints.ANY:
			var s := Step.new()
			s.file = f
			s.way = way
			some.append(s)
	add(some)
	_rest = true


func _needs(s: Step) -> bool:
	return not s.spare and (s.part == "" or kitchen == null or kitchen.has_node(s.part))


## how many this cart still waits for
func waiting() -> int:
	var n := 0
	for s in _steps:
		if _needs(s):
			n += 1
	return n


func left() -> int:
	return _steps.size()


func _input(e: InputEvent) -> void:
	if e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag or e is InputEventKey:
		_touched = _now()


static func _now() -> float:
	return Time.get_ticks_usec() * 1e-6


## Paints until nothing is left that somebody may need now, then waits for more
func go() -> void:
	var much := 1
	var began := _now()
	var last := 0.0
	while is_inside_tree():
		var some := _next(much)
		if some.is_empty() or not hurry and _now() - _touched < 0.4 and _now() - last < REST:
			await get_tree().process_frame
			continue
		for s in some:
			_show(s)
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		var t := _now()
		await RenderingServer.frame_post_draw
		last = _now()
		for x in _stand.get_children():
			x.free()
		var slow := last - t > SLOW
		much = 1 if slow else mini(much * 2, MOST)
		if _steps.is_empty() and _rest and not _told:
			_told = true
			finished.emit(last - began)
		if slow and not hurry:                                # the picture behind it goes on as well as it can
			for i in 8 if idle else 2:
				await get_tree().process_frame


## the next ones: what the cart has got before what it hasn't
func _next(much: int) -> Array[Step]:
	var out: Array[Step] = []
	for s in _steps:
		if out.size() < much and _needs(s):
			out.append(s)
	if out.is_empty() and not idle:
		out.assign(_steps.slice(0, much))
	for s in out:
		_steps.erase(s)
	return out


func _show(s: Step) -> void:
	if not _paints.has(s.file):
		_paints[s.file] = _paint(s.file)
	var paint: Material = _paints[s.file]
	var mode := (paint as ShaderMaterial).shader.get_mode() if paint is ShaderMaterial else Shader.MODE_SPATIAL
	if mode == Shader.MODE_CANVAS_ITEM:
		var r := ColorRect.new()
		r.material = paint
		r.size = Vector2(4, 4)
		var flat := CanvasLayer.new()
		flat.add_child(r)
		_stand.add_child(flat)
		return
	if mode != Shader.MODE_SPATIAL:
		return
	var g: GeometryInstance3D
	if s.way & MANY:
		var many := MultiMeshInstance3D.new()
		many.multimesh = MultiMesh.new()
		many.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		many.multimesh.use_colors = true
		many.multimesh.use_custom_data = true
		many.multimesh.mesh = _cube
		many.multimesh.instance_count = 1
		many.multimesh.set_instance_transform(0, Transform3D())
		g = many
	else:
		var one := MeshInstance3D.new()
		one.mesh = _cube
		g = one
	g.material_override = paint
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if s.way & THROWS else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.position = Vector3(-1.2 if s.way & LAMP else 1.2, 0, -2.0 if s.way & KEY else -9.0)
	_stand.add_child(g)


static func _paint(file: String) -> Material:
	if file == "":
		var plain := StandardMaterial3D.new()
		plain.metallic_specular = 0.0
		plain.roughness = 1.0
		return plain
	if file.ends_with(".tres"):
		return load(file)
	var m := ShaderMaterial.new()
	m.shader = load(file)
	return m
