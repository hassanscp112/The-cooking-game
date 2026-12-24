class_name PixelView
extends TextureRect
## Draws the kitchen small and scales it up with sharp square pixels.
## Words and buttons are drawn over it at full size, so they stay easy to read.

## The two pictures to choose from in the menu. `cost` is measured by the speed check on this very device.
const LOOKS := [{lines = 360, grain = 1.0, title = "360 lines, grainy"}, {lines = 520, grain = 0.0, title = "520 lines, clean"}]
const KEPT := "user://picture.cfg"
var look := 0
var cost := ["", ""]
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
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		material.set_shader_parameter("exposure", 1.24)       # the other way of drawing adds up light darker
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
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var s := Vector2(get_window().size)
	if s.x < 8.0 or s.y < 8.0:
		return
	var h: int = LOOKS[look].lines
	var w := int(round(h * clampf(s.x / s.y, 1.0, 2.6)))
	view.size = Vector2i(w, h)
	var m := material as ShaderMaterial
	m.set_shader_parameter("small_size", Vector2(w, h))
	m.set_shader_parameter("grain", LOOKS[look].grain)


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
