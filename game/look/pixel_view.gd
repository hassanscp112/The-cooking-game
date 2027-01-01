class_name PixelView
extends TextureRect
## Draws the kitchen small and scales it up with sharp square pixels.
## Words and buttons are drawn over it at full size, so they stay easy to read.

## The pictures to choose from in the menu. `fine`: each dot is the middle of so many by so many finer ones, so a thin thing stays a thin line instead of blinking
## dots when one walks. Phones don't do that. `smooth`: no dots, no steps of colour, and slanting edges are even. `cost` is measured by the speed check on this very device.
const LOOKS := [{lines = 360, fine = 2, grain = 1.0, smooth = false, title = "360 lines, grainy"}, {lines = 520, fine = 1, grain = 0.0, smooth = false, title = "520 lines, clean"},
		{lines = 720, fine = 1, grain = 0.0, smooth = true, title = "720 lines, smooth"}]
const KEPT := "user://picture.cfg"
var look := 0
var cost := ["", "", ""]
var fine := 1                                                # finer dots to each dot right now, along each side
static var parts := 1                                        # and all together: village/rim.gdshaderinc
## Behind the dark cover nobody sees the picture. It is drawn tiny there, so that a computer with a weak graphics card is ready sooner
var veiled := false:
	set(on):
		veiled = on
		_fit()
var _strong := not (OS.has_feature("mobile") or OS.has_environment("PHONE"))
var view := SubViewport.new()
var ink := MeshInstance3D.new()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.audio_listener_enable_3d = true
	view.positional_shadow_atlas_size = 1024
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.size = Vector2i(640, 360)
	add_child(view)
	material = ShaderMaterial.new()
	material.shader = preload("res://look/tone.gdshader")
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	q.flip_faces = true
	ink.mesh = q
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/ink.gdshader")
	m.render_priority = 100
	ink.material_override = m
	ink.extra_cull_margin = 16384.0
	ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ink.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	texture = view.get_texture()
	var f := ConfigFile.new()
	if f.load(KEPT) == OK:
		look = clampi(f.get_value("picture", "look", 0), 0, LOOKS.size() - 1)
		cost = f.get_value("picture", "cost", cost)
		cost.resize(LOOKS.size())
		for i in cost.size():
			cost[i] = cost[i] if cost[i] is String else ""           # a file from before there were three
	get_viewport().size_changed.connect(_fit)
	_fit()
	Settings.hear(func(_what: String) -> void: material.set_shader_parameter("exposure", Settings.light()))


func _fit() -> void:
	var s := Vector2(get_window().size)
	if s.x < 8.0 or s.y < 8.0:
		return
	var h: int = LOOKS[look].lines
	var w := int(round(h * clampf(s.x / s.y, 1.0, 2.6)))
	fine = LOOKS[look].fine if _strong else 1
	parts = fine * fine
	view.size = Vector2i(w, h) * fine if not veiled else Vector2i(w, h) / 4
	view.msaa_3d = Viewport.MSAA_4X if LOOKS[look].smooth and _strong else Viewport.MSAA_DISABLED
	(ink.material_override as ShaderMaterial).set_shader_parameter("broad", float(fine))
	var m := material as ShaderMaterial
	m.set_shader_parameter("small_size", Vector2(w, h))
	m.set_shader_parameter("grain", LOOKS[look].grain)
	m.set_shader_parameter("plain", float(LOOKS[look].smooth))


func choose(i: int, keep := true) -> void:
	look = i
	_fit()
	if keep:
		remember()


func remember() -> void:
	var f := ConfigFile.new()
	f.set_value("picture", "look", look)
	f.set_value("picture", "cost", cost)
	f.save(KEPT)


func title() -> String:
	return LOOKS[look].title + (", " + cost[look] if cost[look] else "")


## the outline sheet rides along with whichever camera is in use
func use_camera(cam: Camera3D) -> void:
	if ink.get_parent():
		ink.reparent(cam, false)
	else:
		cam.add_child(ink)
	ink.position = Vector3(0, 0, -1)


## window position to small-picture position
func to_view(at: Vector2) -> Vector2:
	return at / size * Vector2(view.size)
