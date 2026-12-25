class_name Paper
extends Control
## One slip as a picture: a few words by hand, a drawing of whose it is, and later their answer. The same for the little one on the
## counter and for the big one before your eyes. Everything is measured on a paper of 256 by 180 and grows with it.

const SIZE := Vector2(256, 180)
const INK := Color(0.17, 0.10, 0.07)
const LATER := Color(0.36, 0.13, 0.09)                       # the answer is written with what was at hand: a bit of beetroot, soot ...
const KINDS := ["wanderer", "lantern", "sleeper", "door", "nest"]
const DIR := "res://evening/art/"
## each hand is another size on the page
const FIRM := {lantern = 0.030, sleeper = 0.050, door = 0.030, nest = 0.044}      # and some press too lightly to be read in the evening
const TIGHT := {wanderer = 0.14, lantern = 0.36, sleeper = 0.46, door = 0.34, nest = 0.14, other = 0.22}       # how near one line is to the next
const BIG := {wanderer = 1.0, lantern = 1.12, sleeper = 1.3, door = 1.22, nest = 0.92, other = 0.98}

static var _hands := {}                                      # kept, or their letters are gone before they are drawn
static var _paper: Texture2D
static var _hoods: Texture2D

var by := "other"
var say := ""
var line := ""
var written := 1.0                                           # how much of the answer is there, 0 to 1
var _fit := {}


static func hand_of(kind: String) -> Font:
	kind = kind if kind in KINDS else "other"
	if not _hands.has(kind):
		_hands[kind] = load(DIR + "hand_%s.ttf" % kind)
	return _hands[kind]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE
	if _paper == null:
		_paper = load(DIR + "paper.png")
		_hoods = load(DIR + "hoods.png")


func put(kind: String, words: String, answer := "", part := 1.0) -> void:
	by = kind if kind in KINDS else "other"
	if words != say or answer != line:
		_fit.clear()
	say = words
	line = answer
	written = part
	queue_redraw()


## the biggest letters with which `words` fit into this room, on a paper of the usual size
func _letters(words: String, room: Vector2, most: float) -> float:
	var f := hand_of(by)
	var k: float = most * BIG[by]
	while k > 9.0:
		var t := _lines(f, words, room.x * 4.0, k * 4.0)
		if t.get_size().y - t.line_spacing <= room.y * 4.0 and _widest(f, words, int(k * 4.0)) <= room.x * 4.0:
			break
		k -= 1.0
	return k


func _lines(f: Font, words: String, wide: float, k: float) -> TextParagraph:
	var t := TextParagraph.new()
	t.width = wide
	t.line_spacing = -TIGHT[by] * k
	t.add_string(words, f, int(k))
	return t


static func _widest(f: Font, words: String, k: int) -> float:
	var w := 0.0
	for one in words.split(" "):
		w = maxf(w, f.get_string_size(one, HORIZONTAL_ALIGNMENT_LEFT, -1, k).x)
	return w


func _draw() -> void:
	var s := size.x / SIZE.x
	draw_texture_rect(_paper, Rect2(Vector2.ZERO, size), false)
	var i := KINDS.find(by) if by in KINDS else KINDS.size()
	var side := _hoods.get_height()
	var pic := Rect2(Vector2(190, 118) * s, Vector2(56, 56) * s)
	draw_texture_rect_region(_hoods, pic, Rect2(i * side, 0, side, side), INK)
	var f := hand_of(by)
	if _fit.is_empty():
		_fit.say = _letters(say, Vector2(228, 100), 44.0)
		_fit.line = _letters(line, Vector2(168, 54), 30.0) if line else 10.0
	_words(f, say, Vector2(14, 9 - 26 * TIGHT[by] * 0.3) * s, 228 * s, _fit.say * s, INK, -1)
	if line and written > 0.0:
		var w := minf(1.0, written * 6.0)
		draw_line(Vector2(16, 119) * s, Vector2(16 + 150 * w, 117.5) * s, Color(LATER, 0.75), 1.6 * s, true)
		_words(f, line, Vector2(16, 121) * s, 168 * s, _fit.line * s, LATER, int(ceil(line.length() * clampf(written, 0.0, 1.0))))


func _words(f: Font, words: String, at: Vector2, wide: float, k: float, c: Color, upto: int) -> void:
	var n := int(k)
	var t := _lines(f, words, wide, k)
	var firm := int(round(k * FIRM.get(by, 0.0)))
	if upto < 0 or upto >= words.length():
		if firm > 0:
			t.draw_outline(get_canvas_item(), at, firm, c)
		t.draw(get_canvas_item(), at, c)
		return
	var y := at.y
	for i in t.get_line_count():                             # letter by letter, and no word ever jumps to another line
		var r := t.get_line_range(i)
		if r.x >= upto:
			break
		if firm > 0:
			draw_string_outline(f, Vector2(at.x, y + t.get_line_ascent(i)), words.substr(r.x, mini(r.y, upto) - r.x), HORIZONTAL_ALIGNMENT_LEFT, -1, n, firm, c)
		draw_string(f, Vector2(at.x, y + t.get_line_ascent(i)), words.substr(r.x, mini(r.y, upto) - r.x), HORIZONTAL_ALIGNMENT_LEFT, -1, n, c)
		y += t.get_line_size(i).y + t.line_spacing
