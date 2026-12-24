class_name Hud
extends Control
## Everything on the glass: the start sign, short hints that leave once you have done the thing,
## and the few buttons a phone needs. All words are drawn at full size.

signal start
signal go(where: String)
signal leave
signal check
signal redraw_mode
signal tidy

const INK := Color("2a1712")
const CREAM := Color("f6e7c1")
var title_font: Font = preload("res://assets/ui/title.ttf")
var text_font: Font = preload("res://assets/ui/text.ttf")
var touch := false
var front: Control
var pause: Control
var _list: VBoxContainer
var _note: Label
var _number: Label
var _type: LineEdit
var _hint: Label
var _toast: Label
var _speed: Label
var _buttons := {}
var _stick := Control.new()
var _stick_from := Vector2.ZERO
var _stick_to := Vector2.ZERO
var _toast_t := 0.0
var _done := {}
var _hint_key := ""
var _online: Label


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	theme = _theme()
	touch = DisplayServer.is_touchscreen_available()


func _ready() -> void:
	_stick.set_anchors_preset(PRESET_FULL_RECT)
	_stick.mouse_filter = MOUSE_FILTER_IGNORE
	_stick.visible = false
	_stick.draw.connect(func() -> void:
		_stick.draw_arc(_stick_from, 62, 0, TAU, 28, Color(INK, 0.75), 9.0)
		_stick.draw_arc(_stick_from, 62, 0, TAU, 28, Color(CREAM, 0.8), 4.0)
		_stick.draw_circle(_stick_from + _stick_to * 52.0, 25, INK)
		_stick.draw_circle(_stick_from + _stick_to * 52.0, 21, CREAM))
	add_child(_stick)
	for b in [["swap", Vector2(1, 1), Vector2(-120, -120)], ["stand", Vector2(0, 1), Vector2(24, -120)], ["menu", Vector2(1, 0), Vector2(-100, 20)]]:
		var t := TextureRect.new()
		t.texture = load("res://assets/ui/%s.png" % b[0])
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.custom_minimum_size = Vector2(80, 80) if b[0] == "menu" else Vector2(96, 96)
		t.size = t.custom_minimum_size
		t.anchor_left = b[1].x
		t.anchor_right = b[1].x
		t.anchor_top = b[1].y
		t.anchor_bottom = b[1].y
		t.position = b[2]
		t.offset_left = b[2].x
		t.offset_top = b[2].y
		t.offset_right = b[2].x + t.size.x
		t.offset_bottom = b[2].y + t.size.y
		t.modulate.a = 0.85
		t.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(t)
		_buttons[b[0]] = t
	_hint = _label(30)
	_hint.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 26)
	_hint.grow_horizontal = GROW_DIRECTION_BOTH
	add_child(_hint)
	_toast = _label(30)
	_toast.set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_MINSIZE, 26)
	_toast.grow_horizontal = GROW_DIRECTION_BOTH
	add_child(_toast)
	_speed = _label(24)
	_speed.position = Vector2(20, 14)
	_speed.visible = false
	add_child(_speed)
	_online = _label(24)
	_online.set_anchors_and_offsets_preset(PRESET_TOP_LEFT, PRESET_MODE_MINSIZE, 18)
	add_child(_online)
	_make_front()
	_make_pause()
	cooking(false)


func _theme() -> Theme:
	var t := Theme.new()
	t.default_font = text_font
	t.default_font_size = 28
	var plank := func(n: String) -> StyleBoxTexture:
		var s := StyleBoxTexture.new()
		s.texture = load("res://assets/ui/%s.png" % n)
		s.set_texture_margin_all(8)
		s.set_content_margin_all(14)
		s.content_margin_left = 26
		s.content_margin_right = 26
		return s
	t.set_stylebox("normal", "Button", plank.call("plank"))
	t.set_stylebox("hover", "Button", plank.call("plank_on"))
	t.set_stylebox("pressed", "Button", plank.call("plank_dark"))
	t.set_stylebox("disabled", "Button", plank.call("plank_dark"))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(c, "Button", CREAM)
	t.set_color("font_outline_color", "Button", INK)
	t.set_constant("outline_size", "Button", 8)
	t.set_stylebox("normal", "LineEdit", plank.call("plank_dark"))
	t.set_stylebox("focus", "LineEdit", StyleBoxEmpty.new())
	t.set_color("font_color", "LineEdit", CREAM)
	var p := StyleBoxTexture.new()
	p.texture = load("res://assets/ui/paper.png")
	p.set_texture_margin_all(14)
	p.set_content_margin_all(34)
	t.set_stylebox("panel", "PanelContainer", p)
	return t


func _label(size_: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", CREAM)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 12)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = MOUSE_FILTER_IGNORE
	return l


func _dark(text: String, size_: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", INK)
	return l


func _button(text: String, what: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.pressed.connect(what)
	return b


func _panel() -> Array:
	var box := MarginContainer.new()
	box.set_anchors_preset(PRESET_FULL_RECT)
	box.add_theme_constant_override("margin_left", 56)
	box.add_theme_constant_override("margin_top", 40)
	box.add_theme_constant_override("margin_bottom", 40)
	var p := PanelContainer.new()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.custom_minimum_size = Vector2(470, 0)
	p.size_flags_horizontal = SIZE_SHRINK_BEGIN
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	box.add_child(p)
	add_child(box)
	return [box, v]


func _make_front() -> void:
	var a := _panel()
	front = a[0]
	var v: VBoxContainer = a[1]
	var t := _dark("The Cooking Game", 62)
	t.add_theme_font_override("font", title_font)
	v.add_child(t)
	v.add_child(_dark("Hands test", 30))
	v.add_child(_button("Start cooking", func() -> void: start.emit()))
	var h := _dark("Kitchens on this Wi-Fi", 26)
	v.add_child(h)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	v.add_child(_list)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_type = LineEdit.new()
	_type.placeholder_text = "Kitchen number"
	_type.custom_minimum_size = Vector2(270, 0)
	_type.max_length = 21
	_type.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	_type.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(_type)
	row.add_child(_button("Join", func() -> void:
		if _type.text.strip_edges() != "":
			go.emit(_type.text)))
	v.add_child(row)
	_note = _dark("", 24)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.visible = false
	v.add_child(_note)
	kitchens({})


func _make_pause() -> void:
	var a := _panel()
	pause = a[0]
	var v: VBoxContainer = a[1]
	_number = _dark("", 28)
	_number.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_number)
	v.add_child(_button("Back to the table", func() -> void: show_pause(false)))
	v.add_child(_button("Tidy the table", func() -> void:
		show_pause(false)
		tidy.emit()))
	v.add_child(_button("Speed check, 20 seconds", func() -> void:
		show_pause(false)
		check.emit()))
	var m := _button("", func() -> void: redraw_mode.emit())
	m.name = "Mode"
	v.add_child(m)
	v.add_child(_button("Leave", func() -> void: leave.emit()))
	pause.visible = false


func mode_text(t: String) -> void:
	(pause.find_child("Mode", true, false) as Button).text = t


func kitchens(found: Dictionary) -> void:
	for c in _list.get_children():
		c.queue_free()
	if found.is_empty():
		_list.add_child(_dark("Looking ...", 24))
	for k in found:
		var f: Dictionary = found[k]
		_list.add_child(_button("%s   %d of 4" % [f.name, f.cooks], func() -> void: go.emit(k)))


func note(t: String) -> void:
	_note.text = t
	_note.visible = t != ""


func cooking(on: bool) -> void:
	front.visible = not on
	for b in _buttons:
		_buttons[b].visible = on and touch
	_hint.visible = on
	_online.visible = on
	if not on:
		pause.visible = false


func show_pause(on: bool) -> void:
	pause.visible = on
	if Net.hosting:
		_number.text = "Friends on this Wi-Fi can join you."
		if Net.number() != "":
			_number.text += "\nThis kitchen's number is %s." % Net.number()
	else:
		_number.text = "You are cooking in a friend's kitchen."


func company(t: String) -> void:
	_online.text = t


# ------------------------------------------------------------ touch buttons

func button_at(p: Vector2) -> String:
	for b in _buttons:
		var t: TextureRect = _buttons[b]
		if t.visible and t.get_global_rect().grow(16).has_point(p):
			return b
	return ""


func press(b: String) -> void:
	var t: TextureRect = _buttons[b]
	t.modulate = Color(1.3, 1.2, 0.9, 1)
	create_tween().tween_property(t, "modulate", Color(1, 1, 1, 0.85), 0.25)
	pressed_button.emit(b)


signal pressed_button(b: String)


func stick(from: Vector2, to: Vector2, on := true) -> void:
	_stick_from = from
	_stick_to = to
	_stick.visible = on
	_stick.queue_redraw()


# ------------------------------------------------------------ hints and messages

func hint(key: String, mouse_text: String, touch_text: String) -> void:
	if _done.has(key):
		key = ""
	if key == _hint_key:
		return
	_hint_key = key
	_hint.text = (touch_text if touch else mouse_text) if key != "" else ""


func did(key: String) -> void:
	_done[key] = true


func toast(t: String, seconds := 3.5) -> void:
	_toast.text = t
	_toast_t = seconds


func speed(t: String) -> void:
	_speed.visible = t != ""
	_speed.text = t


func _process(dt: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= dt
		_toast.modulate.a = clampf(_toast_t * 2.0, 0, 1)
	_speed.position.y = 14.0 + (_online.size.y + 14.0 if _online.text != "" else 0.0)
