class_name PadKeys
extends CanvasLayer
## Writing without a keyboard: a strip of slate with letters below, and one goes from one to the next with the stick. For a friend's number only digits.
##   keys.write(line_edit, hud)     it writes into that one, and closes by itself when one is done

const WORDS := ["abcdefghij", "klmnopqrst", "uvwxyz-'.!"]
const DIGITS := ["1234567890"]
const CELL := Vector2(58, 54)
const EDGE := 20.0
const FOOT := 50.0               # where the buttons are explained
static var _high := 0.0

var _for: LineEdit
var _hud: Hud
var _rows: Array = []
var _at := Vector2i.ZERO
var _big := false                # capital letters
var _sheet := Control.new()


## how much of the picture it covers from below. The slate goes up by that (Board._in_the_way)
static func high(_of: float) -> float:
	return _high


func _init() -> void:
	layer = 20
	visible = false
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_draw)
	add_child(_sheet)


func _exit_tree() -> void:
	_high = 0.0


func open() -> bool:
	return _for != null


func write(to: LineEdit, hud: Hud) -> void:
	_for = to
	_hud = hud
	_rows = DIGITS if to.virtual_keyboard_type == LineEdit.KEYBOARD_TYPE_NUMBER else WORDS
	_at = Vector2i.ZERO
	to.virtual_keyboard_enabled = false                      # a phone has one of its own
	to.grab_focus()
	to.edit()
	to.caret_column = to.text.length()
	_big = to.text == ""
	_high = _rows.size() * CELL.y + EDGE * 2.0 + FOOT
	visible = true
	if not to.tree_exiting.is_connected(_gone):
		to.tree_exiting.connect(_gone)
	_sheet.queue_redraw()
	Board.hear("wood", 0.4, 1.1)


func _gone() -> void:
	_for = null
	_high = 0.0
	visible = false


## the pen is laid down
func shut() -> void:
	var was := _for
	_gone()
	if is_instance_valid(was):
		was.virtual_keyboard_enabled = true
		if was.tree_exiting.is_connected(_gone):
			was.tree_exiting.disconnect(_gone)
		was.unedit()


func step(way: Vector2i) -> void:
	_at = Vector2i(posmod(_at.x + way.x, (_rows[0] as String).length()), posmod(_at.y + way.y, _rows.size()))
	_sheet.queue_redraw()
	Board.click(0.18)


## yes no rub gap shift done
func press(what: String) -> void:
	match what:
		"yes":
			_put(_letter(_at))
			_big = false
		"gap":
			if _rows == WORDS:
				_put(" ")
				_big = true                                       # the next word
		"rub":
			if _for.text:
				_say(_for.text.left(-1))
				_big = _for and _for.text == ""
		"shift":
			_big = not _big
			_sheet.queue_redraw()
		"no":
			shut()
		"done":
			_done()


func _letter(at: Vector2i) -> String:
	var c: String = (_rows[at.y] as String)[at.x]
	return c.to_upper() if _big else c


func _put(c: String) -> void:
	if _for.max_length > 0 and _for.text.length() >= _for.max_length:
		return
	_say(_for.text + c)
	if _for and _rows == DIGITS and _for.text.replace(" ", "").length() >= 6:      # that is a whole number
		_done()


## as if it had been typed: whoever listens hears of it
func _say(t: String) -> void:
	_for.text = t
	_for.caret_column = t.length()
	_for.text_changed.emit(t)
	if _for:
		_for.caret_column = _for.text.length()
	Board.hear("nib", 0.45, randf_range(0.9, 1.15))
	_sheet.queue_redraw()


func _done() -> void:
	var was := _for
	shut()
	was.text_submitted.emit(was.text)


func _draw() -> void:
	if _for == null:
		return
	var many: int = (_rows[0] as String).length()
	var wide := many * CELL.x + EDGE * 2.0
	var room := _sheet.size
	var r := Rect2(roundf((room.x - wide) * 0.5), room.y - _high + 6.0, wide, _high + 12.0)
	_sheet.draw_rect(r.grow(10.0), Color(0.05, 0.035, 0.03))
	_sheet.draw_rect(r.grow(7.0), Color(0.36, 0.23, 0.14))
	_sheet.draw_rect(r, Color(0.13, 0.13, 0.14))
	for y in _rows.size():
		for x in many:
			var at := r.position + Vector2(EDGE, EDGE) + Vector2(x, y) * CELL
			var here := Vector2i(x, y) == _at
			if here:
				_sheet.draw_rect(Rect2(at + Vector2(3, 3), CELL - Vector2(6, 6)), PadMarks.CARROT)
			_sheet.draw_string(Chalk.FONT, at + Vector2(0, 38), _letter(Vector2i(x, y)), HORIZONTAL_ALIGNMENT_CENTER, CELL.x, 36, PadMarks.INK if here else Marks.CHALK)
	var all := [["yes", "Write"], ["rub", "Rub out"], ["menu", "Done"]] if _rows == DIGITS else [["yes", "Write"], ["rub", "Rub out"], ["gap", "Gap"], ["throw", "ABC"], ["menu", "Done"]]
	var y := r.position.y + EDGE + _rows.size() * CELL.y + 26.0
	var of := func(a: Array) -> float: return (54.0 if a[0] == "throw" else 41.0) + Chalk.FONT.get_string_size(a[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var gap: float = (wide - EDGE * 2.0 - all.reduce(func(sum: float, a: Array) -> float: return sum + of.call(a), 0.0)) / all.size()
	var x := r.position.x + EDGE + gap * 0.5
	for a: Array in all:
		var half := 24.0 if a[0] == "throw" else 17.0
		PadMarks.draw(_sheet, a[0], Vector2(x + half, y), false, true)
		_sheet.draw_string(Chalk.FONT, Vector2(x + half * 2.0 + 7.0, y + 8.0), a[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(Marks.CHALK, 0.85))
		x += of.call(a) + gap
