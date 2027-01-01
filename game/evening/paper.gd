class_name Paper
extends Control
## One slip as a picture: a few words by hand, a drawing of whose it is, and later their answer. The same for the little one on the
## counter and for the big one before your eyes. Everything is measured on a paper of 256 by 180 and grows with it.
## Who comes back for a dish has drawn it under the words, with what it remembers of it: the notebook's drawing, and beside it the foods,
## one to three times for a bit, some or a lot. No words, no steps. Their answer takes its place.
## Who has ordered one exact meal (orders.gd) has drawn that as well, and beside it stands each food that has to be in it. With the answer comes
## a small tick under everything that was right, and what was missing is struck out, with one stroke.
## Children write with a finger, every letter as it comes, or they only draw what they want; then the drawing makes room for their answer.

const SIZE := Vector2(256, 180)
const INK := Color(0.17, 0.10, 0.07)
const LATER := Color(0.36, 0.13, 0.09)                       # the answer is written with what was at hand: a bit of beetroot, soot ...
const KINDS := ["wanderer", "lantern", "sleeper", "door", "nest"]
const DIR := "res://evening/art/"
## each hand is another size on the page
const FIRM := {lantern = 0.030, sleeper = 0.050, door = 0.030, nest = 0.044}      # and some press too lightly to be read in the evening
const TIGHT := {wanderer = 0.14, lantern = 0.66, sleeper = 0.58, door = 0.38, nest = 0.26, other = 0.22, kid = 0.30}       # how near one line is to the next
const TALL := {wanderer = 0.62, lantern = 1.01, sleeper = 0.69, door = 0.65, nest = 0.58, other = 0.75, kid = 0.76}       # how far its letters really go up
const DEEP := {wanderer = 0.30, lantern = 0.42, sleeper = 0.50, door = 0.34, nest = 0.38, other = 0.30, kid = 0.32}       # and down
const LOW := 173.0                                           # nothing is written below this
const BIG := {wanderer = 1.0, lantern = 1.12, sleeper = 1.3, door = 1.22, nest = 0.92, other = 0.98, kid = 1.45}

const CUPS := [
	["....######......", "...#......#.....", "..#........#....", "..#........#....", "..##########....", "............##..", "....o....o....##", "..o...o.........", "....o..o........"],
	["....o...o.......", ".....o...o......", "....o...o.....##", "............##..", "..##########....", "..#oooooooo#....", "..#oooooooo#....", "...#oooooo#.....", "....######......"],
]
const STEP := 7                                              # dots from one picture of a food to the next one of it

static var _hands := {}                                      # kept, or their letters are gone before they are drawn
static var _paper: Texture2D
static var _hoods: Texture2D
static var _kids: Texture2D

var by := "other"
var say := ""
var line := ""
var dish := {}                                               # what they remember, see Meal.short()
var draws := ""                                              # what a child has drawn, see Kids.DRAWS
var order := {}                                              # the meal it wants and no other: {name, what, of}, see orders.gd
var right := []                                              # which of those foods were there
var side := -1                                               # the cup beside its hood: 1 and more, it liked what is in the pot over the fire; 0, it didn't
var written := 1.0                                           # how much of the answer is there, 0 to 1
var _fit := {}
var _hood := 5                                               # which of the little hoods is theirs
var _drawn := Control.new()                                  # the drawing has dots, the words have none


static func hand_of(kind: String) -> Font:
	kind = kind if kind in KINDS or kind == "kid" else "kid" if Kids.is_one(kind) else "other"
	if not _hands.has(kind):
		_hands[kind] = load(DIR + "hand_%s.ttf" % kind)
	return _hands[kind]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE
	_drawn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drawn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_drawn.draw.connect(_remember)
	add_child(_drawn)
	if _paper == null:
		_paper = load(DIR + "paper.png")
		_hoods = load(DIR + "hoods.png")
		_kids = load(DIR + "kid_drawings.png")


func put(kind: String, words: String, answer := "", part := 1.0, remembered := {}, drawing := "", side_ := -1, order_ := {}, right_ := []) -> void:
	by = kind if kind in KINDS else "kid" if Kids.is_one(kind) else "other"
	_hood = KINDS.find(by) if by in KINDS else KINDS.size() + 1 + Kids.KINDS.find(kind)      # the plain one lies between them and the children
	if words != say or answer != line or remembered.is_empty() != dish.is_empty() or drawing != draws or order_.is_empty() != order.is_empty():
		_fit.clear()
	order = order_
	right = right_
	dish = remembered
	draws = drawing
	say = words
	line = answer
	written = part
	side = side_
	queue_redraw()
	_drawn.queue_redraw()


## the biggest letters with which `words` fit into this room, on a paper of the usual size
func _letters(words: String, room: Vector2, most: float) -> float:
	var f := hand_of(by)
	var k: float = most * BIG[by]
	while k > 9.0:
		var t := _lines(f, words, room.x * 4.0, k * 4.0)
		if _high(t, k * 4.0) <= room.y * 4.0 and _widest(f, words, int(k * 4.0)) <= room.x * 4.0:
			break
		k -= 1.0
	return k


## from the top of the first line's tall letters to the bottom of the last line's
func _high(t: TextParagraph, k: float) -> float:
	return (TALL[by] + DEEP[by]) * k + (t.get_line_count() - 1) * (t.get_line_size(0).y + t.line_spacing)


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
	var side := _hoods.get_height()
	var pic := Rect2(Vector2(190, 118) * s, Vector2(56, 56) * s)
	draw_texture_rect_region(_hoods, pic, Rect2(_hood * side, 0, side, side), INK)
	var f := hand_of(by)
	if _fit.is_empty():
		_fit.say = _letters(say, Vector2(228, 30 if order else 82 if line else 80 if dish else 100), 34.0 if order else 44.0)
		_fit.under = LIST + 34.0 if order else 88.0 if draws else clampf(14.0 + _high(_lines(f, say, 228 * 4.0, _fit.say * 4.0), _fit.say * 4.0) / 4.0 + 7.0, 72.0, 113.0)      # a short wish leaves more room for the answer
		_fit.line = _letters(line, Vector2(168, LOW - _fit.under - 8.0), 36.0) if line else 10.0
	_words(f, say, Vector2(14, 13) * s, 228 * s, _fit.say * s, INK, -1)
	if order and line == "":
		_list(f, s)
	if line and written > 0.0:
		var w := minf(1.0, written * 6.0)
		draw_line(Vector2(16, _fit.under) * s, Vector2(16 + 150 * w, _fit.under - 1.5) * s, Color(LATER, 0.75), 1.6 * s, true)
		_words(f, line, Vector2(16, _fit.under + 8.0) * s, 168 * s, _fit.line * s, LATER, int(ceil(line.length() * clampf(written, 0.0, 1.0))))


const LIST := 48.0                                           # from here down: what has to be in it
const ROW := 27.0

## where each food stands: one under the other, and beside the dish. After the answer in one row, over the line
func _places() -> Array:
	var out := []
	var n: int = order.of.size()
	for i in n:
		if line:
			out.append(Vector2(18.0 + i * minf(30.0, 200.0 / n), LIST - 3.0))
		else:
			out.append(Vector2(120.0, LIST + 1.0 + i * minf(ROW, 124.0 / n)))
	return out


## how large one dot of a food is, so that it stays a whole one
func _dot(s: float) -> float:
	var dot := (24.0 if order.of.size() < 6 and line == "" else 18.0) * s / Sketch.FOOD
	return maxf(1.0, floorf(dot * 2.0) * 0.5 if dot < 2.0 else floorf(dot))


func _list(f: Font, s: float) -> void:
	var at := _places()
	var one := Sketch.FOOD * _dot(s)
	for i in at.size():
		var k: float = 17.0 * BIG[by]
		var words := Orders.word(order.of[i], order)
		if i > 0 and order.of[i] == order.of[i - 1]:
			words = "and one more"
		var room: float = (250.0 if at[i].y < 100.0 else 188.0) - at[i].x - one / s - 4.0
		while k > 8.0 and f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, int(k * 4.0)).x > room * 4.0:
			k -= 0.5
		var mid: float = at[i].y * s + one * 0.5
		var firm := int(round(k * s * FIRM.get(by, 0.0)))
		var p := Vector2(at[i].x * s + one + 4.0 * s, mid + TALL[by] * k * s * 0.42)
		if firm > 0:
			draw_string_outline(f, p, words, HORIZONTAL_ALIGNMENT_LEFT, -1, int(k * s), firm, INK)
		draw_string(f, p, words, HORIZONTAL_ALIGNMENT_LEFT, -1, int(k * s), INK)


func _foods(s: float) -> void:
	var at := _places()
	var dot := _dot(s)
	var one := Sketch.FOOD * dot
	for i in at.size():
		var box := Rect2((at[i] * s).round(), Vector2(one, one))
		_drawn.draw_texture_rect(Sketch.food(Orders.picture_of(order.of[i])), box, false)
		if line == "" or i >= right.size() or written * (at.size() + 1.0) < i + 0.5:
			continue
		var thick := maxf(1.4 * s, 1.0)
		if right[i]:
			var p := box.position + Vector2(one * 0.5, one + 5.0 * s)
			_drawn.draw_polyline([p + Vector2(-4.0, -1.5) * s, p + Vector2(-1.2, 1.6) * s, p + Vector2(4.6, -4.6) * s], LATER, thick, true)
		else:
			_drawn.draw_line(box.position + Vector2(-1.0 * s, one - 1.0 * s), box.position + Vector2(one + 1.0 * s, 1.0 * s), LATER, thick * 1.5, true)


## a child's drawing: as big as the paper, until there is an answer to write
func _scribble() -> void:
	var s := size.x / SIZE.x
	var i := Kids.DRAWS.find(draws)
	if i < 0 or _fit.is_empty():
		return
	var room := Vector2(180.0, _fit.under - 10.0 if line else 160.0) * s
	var dot := minf(room.x / Kids.PICTURE.x, room.y / Kids.PICTURE.y)
	dot = maxf(1.0, floorf(dot * 2.0) * 0.5)
	var big := Vector2(Kids.PICTURE) * dot
	var at := Vector2(12.0 * s, 8.0 * s + maxf(0.0, (room.y - big.y) * 0.5)).round()
	_drawn.draw_texture_rect_region(_kids, Rect2(at, big), Rect2(Vector2(i * Kids.PICTURE.x, 0), Kids.PICTURE))


## what it had out of the pot over the fire: a cup that steams, or one that was poured out
func _cup() -> void:
	if side < 0:
		return
	var s := size.x / SIZE.x
	var rows: Array = CUPS[int(side > 0)]
	var dot := maxf(1.0, roundf(s * 2.0) * 0.5) * 2.0
	var at := (Vector2(196, 101) * s - Vector2(8.0, 0.0) * dot).round()
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] != ".":
				_drawn.draw_rect(Rect2(at + Vector2(x, y) * dot, Vector2(dot, dot)), INK if rows[y][x] == "#" else LATER)


## the dots are whole ones, or the drawing would look torn
func _remember() -> void:
	_scribble()
	_cup()
	if order and not _fit.is_empty():
		_foods(size.x / SIZE.x)
	if dish.is_empty() or line or _fit.is_empty() or not Sketch.ahead(dish):
		return
	var s := size.x / SIZE.x
	var pic := Sketch.of(dish)
	var room := Vector2(108.0, LOW + 3.0 - (LIST + 4.0 if order else minf(_fit.under, 110.0))) * s
	var dot := minf(room.x / pic.get_width(), room.y / pic.get_height())
	dot = maxf(1.0, floorf(dot * 2.0) * 0.5 if dot < 2.0 else floorf(dot))
	var big := pic.get_size() * dot
	var at := Vector2(10.0 * s, (LOW + 3.0) * s - big.y).round()
	if order:                                                # in the middle of its half
		at = (Vector2(8.0 + 54.0, LIST + (LOW - LIST) * 0.5) * s - big * 0.5).round()
	_drawn.draw_texture_rect(pic, Rect2(at, big), false)
	if order:
		return
	var one := Sketch.FOOD * dot
	var from := at.x + big.x + 3.0 * s
	var step := dot * STEP
	var wide := one + step * 2.0 + 2.0 * s
	var y := at.y + (big.y - one * 3.0) * 0.5
	var i := 0
	for o: Array in Meal.rough(dish):
		var x := from + wide * (i / 3)
		if x + one > 190.0 * s:
			break
		for k: int in o[1]:
			_drawn.draw_texture_rect(Sketch.food(o[0]), Rect2(Vector2(x + step * k, y + one * (i % 3) + (dot if k % 2 else 0.0)).round(), Vector2(one, one)), false)
		i += 1


## Letter by letter, none quite like the one before it, and now and then one looks the wrong way
func _by_finger(f: Font, words: String, at: Vector2, t: TextParagraph, n: int, c: Color, upto: int) -> void:
	var y := at.y
	for i in t.get_line_count():
		var r := t.get_line_range(i)
		var x := at.x
		for j in range(r.x, mini(r.y, upto)):
			var wide := f.get_string_size(words[j], HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
			var w := absi(hash([words, j]))
			var k := 0.94 + 0.14 * float(w % 97) / 96.0
			var turn := (float(w / 97 % 89) / 88.0 - 0.5) * 0.24
			var down := (float(w / 9000 % 83) / 82.0 - 0.5) * 0.11 * n
			var back := words[j] in "SNsz" and w % 3 == 0
			draw_set_transform(Vector2(x + wide * 0.5, y + t.get_line_ascent(i) + down), turn, Vector2(-k if back else k, k))
			draw_char(f, Vector2(-wide * 0.5, 0), words[j], n, c)
			x += wide
		y += t.get_line_size(i).y + t.line_spacing
	draw_set_transform(Vector2.ZERO)


func _words(f: Font, words: String, at: Vector2, wide: float, k: float, c: Color, upto: int) -> void:
	var n := int(k)
	var t := _lines(f, words, wide, k)
	at.y -= f.get_ascent(n) - TALL[by] * k                   # so that the tall letters begin right there
	if by == "kid":
		_by_finger(f, words, at, t, n, c, words.length() if upto < 0 else upto)
		return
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
