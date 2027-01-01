class_name Warm
extends Node
## Everything that is painted is painted once, very small and unseen, before somebody sees it: the graphics card prepares each kind of
## paint the first time it needs it, and nobody shall wait for that in the middle of cooking. The card remembers it for the next start.
## The start only waits for what stands in the title picture, see unveil(). The rest follows behind the menu, a little in every picture, and only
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


## The picture behind the cover, a few things at a time, so that it never stands still for long: at first nothing of it is drawn, then
## one after another comes, faster as long as it goes quickly. These are the real things in their real light, so what this picture
## needs is ready after it, without anybody having to guess how each paint is used. told(share) is called after every step.
func unveil(root: Node, cam: Camera3D, told := Callable()) -> void:
	var near := []
	var far := []
	var planes := cam.get_frustum()
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if g.is_visible_in_tree():
			var box := g.global_transform * g.get_aabb()
			var out := g.extra_cull_margin < 1000.0 and planes.any(func(p: Plane) -> bool: return p.is_point_over(box.get_support(-p.normal)))
			(far if out else near).append(g)
			RenderingServer.instance_set_layer_mask(g.get_instance(), 0)
	near.append_array(far)                                    # what is not in the picture may still throw a shadow into it
	var much := 1
	var i := 0
	while i < near.size():
		for k in mini(much, near.size() - i):
			var g: Variant = near[i]                          # may be gone by now
			if is_instance_valid(g):
				RenderingServer.instance_set_layer_mask(g.get_instance(), g.layers)
			i += 1
		var t := _now()
		await RenderingServer.frame_post_draw
		much = 1 if _now() - t > SLOW * 3.0 else mini(much * 2, MOST if i < near.size() - far.size() else MOST * 6)
		if told:
			told.call(float(i) / near.size())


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
	if e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag or e is InputEventKey or e is InputEventJoypadButton or e is InputEventJoypadMotion and absf(e.axis_value) > PadInput.REST:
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
