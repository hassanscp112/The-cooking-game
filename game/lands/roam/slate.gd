class_name FriendSlate
extends Control
## The page with everything about playing together on the map: one's own code, a friend's code, maps one can see, friends on Steam. Tab opens it.

signal wants(where: String)
signal leaves

const CHALK := Color(0.93, 0.89, 0.80)
const DIM := Color(0.93, 0.89, 0.80, 0.62)

var band: Band
var _code := Label.new()
var _who := Label.new()
var _note := Label.new()
var _digits := LineEdit.new()
var _maps := VBoxContainer.new()
var _steam := VBoxContainer.new()
var _back: Button
var _look := 0.0
var _shown := ""


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var t := Theme.new()
	t.default_font = load("res://assets/ui/chalk.ttf")
	t.default_font_size = 24
	t.set_color("font_color", "Label", CHALK)
	t.set_color("font_color", "Button", CHALK)
	t.set_color("font_hover_color", "Button", Color(1.0, 0.86, 0.55))
	t.set_color("font_color", "LineEdit", CHALK)
	for k: Array in [["normal", 0.16, "Button"], ["hover", 0.26, "Button"], ["pressed", 0.34, "Button"], ["normal", 0.10, "LineEdit"]]:
		t.set_stylebox(k[0], k[2], _box(Color(0.93, 0.89, 0.80, k[1]), 10, 7))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("focus", "LineEdit", StyleBoxEmpty.new())
	theme = t
	var dark := ColorRect.new()
	dark.color = Color(0.05, 0.04, 0.03, 0.55)
	dark.set_anchors_preset(PRESET_FULL_RECT)
	add_child(dark)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(PRESET_FULL_RECT)
	add_child(mid)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(Color(0.10, 0.085, 0.075, 0.97), 34, 26))
	mid.add_child(p)
	var all := VBoxContainer.new()
	all.custom_minimum_size.x = 620
	all.add_theme_constant_override("separation", 12)
	p.add_child(all)
	_line(all, "Explore together", 38)
	_line(all, "Your code, for friends anywhere:", 22, DIM)
	_code.add_theme_font_size_override("font_size", 46)
	_code.add_theme_color_override("font_color", Color(1.0, 0.86, 0.55))
	all.add_child(_code)
	all.add_child(_who)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	all.add_child(row)
	_digits.placeholder_text = "A friend's code"
	_digits.max_length = 24
	_digits.size_flags_horizontal = SIZE_EXPAND_FILL
	_digits.text_submitted.connect(func(_t: String) -> void: _go())
	row.add_child(_digits)
	row.add_child(_button("Go to them", _go))
	all.add_child(_maps)
	all.add_child(_steam)
	_note.add_theme_color_override("font_color", Color(1.0, 0.86, 0.55))
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	all.add_child(_note)
	var low := HBoxContainer.new()
	low.add_theme_constant_override("separation", 12)
	all.add_child(low)
	_back = _button("Leave this map", func() -> void: leaves.emit())
	low.add_child(_back)
	low.add_child(_button("Back to the game (Tab)", func() -> void: get_parent().open_friends(false)))
	hide()


func _box(c: Color, x: float, y: float) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_corner_radius_all(5)
	b.content_margin_left = x
	b.content_margin_right = x
	b.content_margin_top = y
	b.content_margin_bottom = y
	return b


func _line(on: Control, t: String, big: int, c := CHALK) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", big)
	l.add_theme_color_override("font_color", c)
	on.add_child(l)
	return l


func _button(t: String, does: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = FOCUS_NONE
	b.pressed.connect(does)
	return b


func note(t: String) -> void:
	_note.text = t
	_note.visible = t != ""


func open(yes: bool) -> void:
	visible = yes
	Net.search(yes)
	if yes:
		note("")
		_look = 0.0
		_digits.text = ""
		_digits.grab_focus()
	else:
		_digits.release_focus()


func _go() -> void:
	var w := _digits.text.replace(" ", "").strip_edges()
	if w == "":
		note("Type your friend's code first.")
		return
	wants.emit(w)


func _process(dt: float) -> void:
	if not visible:
		return
	var c := Net.code
	_code.text = c.substr(0, 3) + " " + c.substr(3) if c else "getting a code ..." if Net.reaching else "no code (no internet?)"
	var names := band.friends().map(func(f: Fellow) -> String: return f.title)
	_who.text = "Here with you: " + ", ".join(names) if names else "Nobody else is here yet. Up to four can play."
	_back.visible = not Net.hosting
	_look -= dt
	if _look > 0.0:
		return
	_look = 1.0
	var others := Net.found.keys().filter(func(k: String) -> bool: return Net.found[k].name != Net.my_name() and Net.found[k].name not in names)      # not the one we are on
	var now := str(others.map(func(k: String) -> Dictionary: return Net.found[k]), Net.pals.friends() if Net.pals.can_invite() else [])
	if now == _shown:                                        # a button that is just being pressed stays
		return
	_shown = now
	for n in _maps.get_children() + _steam.get_children():
		n.queue_free()
	for k: String in others:
		var f: Dictionary = Net.found[k]
		_maps.add_child(_button("Go to %s's map (%d there)" % [f.name, f.cooks], func() -> void: wants.emit(k)))
	if Net.pals.can_invite():
		for f: Dictionary in Net.pals.friends().slice(0, 5):
			_steam.add_child(_button("Invite %s on Steam" % f.name, func() -> void: note("Invited %s." % f.name if Net.pals.invite(f.id) else "Steam didn't take the invitation.")))
