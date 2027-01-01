class_name Chalk
extends Control
## One line on the slate: a small picture, a word, and sometimes something to set. What you point at gets a stroke under it.
## Works with a mouse, a finger, keys and a controller. The carrot slice is what slides.

signal pressed
signal set_to(value: float)

const FONT := preload("res://assets/ui/chalk.ttf")
const DIM := 0.90                # what isn't pointed at: the stroke says that, no word is ever grey
static var _mat: ShaderMaterial

var picture := ""
var text := ""
var hint := ""                   # small, at the right end
var tint := Color(0, 0, 0, 0)
var kind := "press"              # press, slide, switch, choose, words (nothing to press)
var value := 0.0
var from := 0.0
var to := 10.0
var step := 1.0
var letters := 32
var words: Callable              # value -> what stands beside the slider
var _on := false
var _down := false
var _stroke := 0.0


static func mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://ui/chalk.gdshader")
	return _mat


static func forget() -> void:
	_mat = null


func _init(kind_ := "press", picture_ := "", text_ := "") -> void:
	kind = kind_
	picture = picture_
	text = text_
	material = mat()
	custom_minimum_size = Vector2(0, 52)
	if kind == "words":
		mouse_filter = MOUSE_FILTER_IGNORE
	else:
		focus_mode = FOCUS_ALL
		mouse_entered.connect(func() -> void:
			if not PadInput.on:                              # the pointer only lies there
				grab_focus())
	focus_entered.connect(_light.bind(true))
	focus_exited.connect(_light.bind(false))


func _light(on: bool) -> void:
	_on = on
	if not on:
		_down = false
	queue_redraw()


func _process(dt: float) -> void:
	var want := 1.0 if _on else 0.0
	if _stroke != want:
		_stroke = move_toward(_stroke, want, dt * (8.0 if _on else 12.0))
		queue_redraw()


func _track() -> Vector2:                                    # the slider: from and to, x
	return Vector2(size.x - 262.0, size.x - 66.0)


func _gui_input(e: InputEvent) -> void:
	if kind == "words":
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if e.pressed:
			grab_focus()
			_down = true
			if kind == "slide":
				_slide_to(e.position.x)
		elif _down:
			_down = false
			if Rect2(Vector2.ZERO, size).grow(6).has_point(e.position):
				_press()
		queue_redraw()
	elif e is InputEventMouseMotion and _down and kind == "slide":
		accept_event()
		_slide_to(e.position.x)
	elif e.is_action_pressed("ui_accept"):
		accept_event()
		_press()
	elif kind == "slide" and (e.is_action_pressed("ui_left", true) or e.is_action_pressed("ui_right", true)):
		accept_event()
		_take(value + (step if e.is_action_pressed("ui_right", true) else -step))


func _press() -> void:
	match kind:
		"switch":
			value = 0.0 if value > 0.5 else 1.0
			set_to.emit(value)
		"slide":
			return
	queue_redraw()
	Board.click()
	pressed.emit()


func _slide_to(x: float) -> void:
	var t := _track()
	_take(lerpf(from, to, clampf((x - t.x) / (t.y - t.x), 0.0, 1.0)))


func _take(v: float) -> void:
	v = clampf(snappedf(v, step), from, to)
	if is_equal_approx(v, value):
		return
	value = v
	set_to.emit(v)
	queue_redraw()


func _draw() -> void:
	var press := Vector2(0, 2) if _down and kind != "slide" else Vector2.ZERO
	var fade := 1.0 if _on or kind == "words" else DIM
	var mid := size.y * 0.5
	var x := 4.0
	if picture:
		Marks.draw(self, picture, Vector2(x + 16, mid) + press, 3.0, tint, fade)
		x += 48.0
	var c := Color(Marks.CHALK, fade)
	var base := mid + letters * 0.32
	draw_string(FONT, Vector2(x, base) + press, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, c)
	if _stroke > 0.0 and kind != "words":
		var wide := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
		Marks.line(self, Vector2(x - 2, base + 9) + press, Vector2(x - 2 + (wide + 4) * _stroke, base + 9) + press, Color(Marks.CHALK, 0.9), 3.0, text.length())
	match kind:
		"slide":
			var t := _track()
			var at := lerpf(t.x, t.y, (value - from) / (to - from))
			Marks.line(self, Vector2(t.x - 8, mid), Vector2(t.y + 8, mid), Color(Marks.CHALK, 0.40 * fade), 3.0, 3)
			if at > t.x + 4.0:
				Marks.line(self, Vector2(t.x - 8, mid), Vector2(at, mid), Color(Marks.CHALK, 0.95 * fade), 4.0, 3)
			_coin(Vector2(at, mid), fade)
			if words.is_valid():
				_right(words.call(value), size.x - 2.0, 28, fade)
		"switch":
			var box := Rect2(size.x - 100.0, mid - 15.0, 62.0, 30.0)
			for l in [[box.position, Vector2(box.end.x, box.position.y)], [Vector2(box.position.x, box.end.y), box.end], [box.position, Vector2(box.position.x, box.end.y)], [Vector2(box.end.x, box.position.y), box.end]]:
				Marks.line(self, l[0], l[1], Color(Marks.CHALK, (0.9 if value > 0.5 else 0.45) * fade), 3.0, 5)
			if value > 0.5:
				_coin(Vector2(box.end.x - 17.0, mid), fade)
			else:
				Marks.draw(self, "coin", Vector2(box.position.x + 17.0, mid), 2.5, Color(Marks.CHALK, 0.30), fade)
		_:
			if hint:
				_right(hint, size.x - 6.0, 28, fade)


func _right(t: String, x: float, big: int, fade: float) -> void:
	var w := FONT.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	draw_string(FONT, Vector2(x - w, size.y * 0.5 + big * 0.32), t, HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color(Marks.CHALK, fade))


## a slice of carrot
func _coin(at: Vector2, fade: float) -> void:
	Marks.draw(self, "coin", at, 3.0, Color(0.90, 0.50, 0.20), maxf(fade, 0.9))
	var o := at.round()
	draw_rect(Rect2(o - Vector2(6, 6), Vector2(12, 12)), Color(0.96, 0.64, 0.30, fade))
	draw_rect(Rect2(o - Vector2(3, 3), Vector2(6, 6)), Color(0.84, 0.44, 0.17, fade))
