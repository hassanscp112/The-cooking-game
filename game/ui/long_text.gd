class_name LongText
extends Control
## A long text on the slate that one moves up and down: the credits, the licences.
## Wheel, a finger or the mouse that drags it, up and down a few lines, left and right a page. At its end "down" goes on to the next line of the slate.

const AIR := 1.28                # from line to line, in heights of a letter
const BAR := 26.0                # room at the right for the mark that says where one is

var rows := []                   # {text, letters, y}
var long := 0.0                  # all of it
var at := 0.0                    # how far down one is
var want := 0.0
var _letters := 28
var _drag := false
var _speed := 0.0                # a finger that let go while moving
var _wide := {}                  # words already measured


func _init(file := "", letters := 28, wide := 600.0) -> void:
	_letters = letters
	material = Chalk.mat()
	focus_mode = FOCUS_ALL
	clip_contents = true
	_set_out(FileAccess.get_file_as_string(file), wide - BAR)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


## Headings are short lines in capitals, or what stands between two double lines. Licences are broken at 80 letters for a screen of their own:
## a line that goes on is joined to the one before, so that ours can be broken where the slate ends.
func _set_out(text: String, wide: float) -> void:
	var y := 0.0
	var part := ""
	var full := false            # the line before was a full one: this one goes on with it
	var next_big := false
	for raw: String in (text + "\n\n").split("\n"):
		var l := raw.trim_suffix("\r").trim_prefix(" ").replace("\t", "  ")
		if l == ".":                                         # an empty line in Godot's list
			l = ""
		if l.begins_with("=====") or l.begins_with("-----"):
			y = _put(part, _letters, y, wide)
			part = ""
			next_big = l.begins_with("=") and not next_big
			full = false
			continue
		var big := l.length() > 2 and (next_big and l != "" or part == "" and l.length() < 40 and l == l.to_upper() and l != l.to_lower())
		if full and l and not big and l[0] not in [" ", "-", "*", "("] and not l.begins_with("Copyright"):
			part += " " + l
		else:
			y = _put(part, _letters, y, wide)
			part = l
		full = l.length() >= 60
		if big:
			y = _put(part, _letters + 6, y + (0.0 if y == 0.0 else _letters * 0.6), wide) + 4.0
			part = ""
			full = false
		elif l == "" and rows and rows.back().text != "":
			rows.append({text = "", letters = _letters, y = y})
			y += _letters * 0.7
	long = y


func _put(text: String, letters: int, y: float, wide: float) -> float:
	if text == "":
		return y
	var line := ""
	var x := 0.0
	var gap := _measure(" ", letters)
	for word: String in text.split(" "):
		var w := _measure(word, letters)
		if line != "" and x + w > wide:
			rows.append({text = line, letters = letters, y = y})
			y += letters * AIR
			line = ""
			x = 0.0
		line += word + " "
		x += w + gap
	rows.append({text = line, letters = letters, y = y})
	return y + letters * AIR


func _measure(word: String, letters: int) -> float:
	var k := word + str(letters)
	if not _wide.has(k):
		_wide[k] = Chalk.FONT.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	return _wide[k]


func end() -> float:
	return maxf(0.0, long - size.y)


func go(by: float) -> void:
	want = clampf(want + by, 0.0, end())


func _process(dt: float) -> void:
	if not _drag and absf(_speed) > 5.0:
		go(_speed * dt)
		at = want
		_speed *= exp(-3.5 * dt)
		queue_redraw()
	elif absf(want - at) > 0.2:
		at = lerpf(at, want, 1.0 - exp(-18.0 * dt))
		queue_redraw()


func _gui_input(e: InputEvent) -> void:
	var step := _letters * AIR * 3.0
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN or e.button_index == MOUSE_BUTTON_WHEEL_UP:
			accept_event()
			_speed = 0.0
			if e.pressed:
				go(step if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -step)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			_drag = e.pressed
			if e.pressed:
				_speed = 0.0
	elif e is InputEventMouseMotion and _drag:
		accept_event()
		go(-e.relative.y)
		at = want
		_speed = -e.velocity.y
		queue_redraw()
	else:
		for k: Array in [["ui_down", step], ["ui_up", -step], ["ui_right", size.y * 0.9], ["ui_left", -size.y * 0.9], ["ui_page_down", size.y * 0.9], ["ui_page_up", -size.y * 0.9], ["ui_home", -long], ["ui_end", long]]:
			if e.is_action_pressed(k[0], true):
				if k[0] in ["ui_down", "ui_up"] and (want >= end() if k[1] > 0.0 else want <= 0.0):
					return                                       # on to the next line of the slate
				accept_event()
				_speed = 0.0
				go(k[1])
				return


func _draw() -> void:
	var i := rows.bsearch_custom(at - 60.0, func(r: Variant, y: Variant) -> bool: return r.y < y)
	while i < rows.size() and rows[i].y < at + size.y:
		var r: Dictionary = rows[i]
		if r.text:
			draw_string(Chalk.FONT, Vector2(0, r.y - at + r.letters), r.text, HORIZONTAL_ALIGNMENT_LEFT, -1, r.letters, Marks.COLORS.star if r.letters > _letters else Marks.CHALK)
		i += 1
	if end() > 0.0:                                          # where one is
		var x := size.x - 6.0
		var high := maxf(36.0, size.y * size.y / long)
		var y := (size.y - high) * at / end()
		Marks.line(self, Vector2(x, 2), Vector2(x, size.y - 2), Color(Marks.CHALK, 0.30), 3.0, 5)
		Marks.line(self, Vector2(x, y), Vector2(x, y + high), Color(Marks.CHALK, 0.95), 6.0 if has_focus() else 4.0, 5)
