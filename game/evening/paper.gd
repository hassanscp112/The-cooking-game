class_name Paper
extends Control
## One slip as a picture: a few words by hand, a drawing of whose it is, and later their answer. The same for the little one on the
## counter and for the big one before your eyes. Everything is measured on a paper of 256 by 180 and grows with it.
## Who comes back for a dish has drawn it under the words, with what it remembers of it: the notebook's drawing, and beside it the foods,
## one to three times for a bit, some or a lot. No words, no steps. Their answer takes its place.
## Who has ordered one exact meal (orders.gd) has drawn that as well, and beside it stands each food that has to be in it. With the answer comes
## a small tick under everything that was right, and what was missing is struck out, with one stroke.
## The little one in the rail (`small`) is seen from two steps away and is no larger than a thumbnail there. No hand can be read at that size, so it
## shows no words: the dish or the drawing, and whose it is, as large as they fit. A thick line under it: answered. Looking at it brings the words.
## A cook who has taken it on has a ribbon at it, in the colour of the own sleeves, with the own hood and name; on the little one only the hood.
## Who has walked very far (fame/specials.gd) has a star on its slip, on the little one as well.
## Children write with a finger, every letter as it comes, or they only draw what they want; then the drawing makes room for their answer.

const SIZE := Vector2(256, 180)
const INK := Color(0.17, 0.10, 0.07)
const LATER := Color(0.36, 0.13, 0.09)                       # the answer is written with what was at hand: a bit of beetroot, soot ...
const KINDS := ["wanderer", "lantern", "sleeper", "door", "nest"]
const DIR := "res://evening/art/"
## Every hand here is one that is read at a glance: measure a new one (its small x against these) before it goes in, see README.md.
## FIRM: who presses too lightly. TIGHT: how near one line is to the next. TALL, DEEP: how far its letters really go up, and down.
## BIG: makes the small letters of all hands as high as each other's; a child writes larger
const FIRM := {lantern = 0.024}
const TIGHT := {wanderer = 0.26, lantern = 0.27, sleeper = 0.47, door = 0.44, nest = 0.12, other = 0.09, kid = 0.26}
const TALL := {wanderer = 0.69, lantern = 0.72, sleeper = 0.81, door = 0.72, nest = 0.87, other = 0.96, kid = 0.80}
const DEEP := {wanderer = 0.26, lantern = 0.31, sleeper = 0.26, door = 0.37, nest = 0.26, other = 0.34, kid = 0.34}
const LOW := 173.0                                           # nothing is written below this
const BIG := {wanderer = 1.19, lantern = 1.08, sleeper = 0.95, door = 1.12, nest = 0.96, other = 0.85, kid = 1.3}

const CUPS := [
	["....######......", "...#......#.....", "..#........#....", "..#........#....", "..##########....", "............##..", "....o....o....##", "..o...o.........", "....o..o........"],
	["....o...o.......", ".....o...o......", "....o...o.....##", "............##..", "..##########....", "..#oooooooo#....", "..#oooooooo#....", "...#oooooo#.....", "....######......"],
]
const STEP := 7                                              # dots from one picture of a food to the next one of it

static var _hands := {}                                      # kept, or their letters are gone before they are drawn
static var _paper: Texture2D
static var _hoods: Texture2D
static var _kids: Texture2D
static var _far: Texture2D                                    # the hoods of those from far away: fame/hoods.png

var by := "other"
var say := ""
var line := ""
var dish := {}                                               # what they remember, see Meal.short()
var draws := ""                                              # what a child has drawn, see Kids.DRAWS
var order := {}                                              # the meal it wants and no other: {name, what, of}, see orders.gd
var right := []                                              # which of those foods were there
var side := -1                                               # the cup beside its hood: 1 and more, it liked what is in the pot over the fire; 0, it didn't
var cook := {}                                               # who cooks it: {seat, name}, see Evening.sign_of()
var small := false                                           # it stands in the rail, see above
var written := 1.0                                           # how much of the answer is there, 0 to 1
var _fit := {}
var _top := LIST                                             # from here down: what has to be in it
var _hood := 5                                               # which of the little hoods is theirs
var _star := false                                           # it has walked very far: its hood is one of `_far`
var _drawn := Control.new()                                  # the drawing has dots, the words have none
var _ribbon := Control.new()                                 # over both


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
	_ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ribbon.draw.connect(_shines)
	_ribbon.draw.connect(_cooks)
	add_child(_ribbon)
	if _paper == null:
		_paper = load(DIR + "paper.png")
		_hoods = load(DIR + "hoods.png")
		_kids = load(DIR + "kid_drawings.png")
		_far = load("res://fame/hoods.png")


func put(kind: String, words: String, answer := "", part := 1.0, remembered := {}, drawing := "", side_ := -1, order_ := {}, right_ := []) -> void:
	by = kind if kind in KINDS else "kid" if Kids.is_one(kind) else "other"
	_star = Specials.is_one(kind)
	_hood = Specials.ALL.keys().find(kind) if _star else KINDS.find(by) if by in KINDS else KINDS.size() + 1 + Kids.KINDS.find(kind)      # the plain one lies between them and the children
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
	_ribbon.queue_redraw()


func sign_it(who: Dictionary) -> void:
	if who != cook:
		cook = who
		queue_redraw()
		_ribbon.queue_redraw()


## in the upper right corner, half over the edge
func _shines() -> void:
	if not _star:
		return
	var s := size.x / SIZE.x
	var dot := maxf(s * (6.0 if small else 2.5), 0.5)
	var at := Vector2(214, 42) * s if small else Vector2(240, 14) * s
	for o: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		Marks.draw(_ribbon, "star", at + o * dot, dot, INK)
	Marks.draw(_ribbon, "star", at, dot, Color(0.93, 0.60, 0.16))


## the ribbon hangs over the lower edge, where nothing is written
func _cooks() -> void:
	if cook.is_empty():
		return
	var s := size.x / SIZE.x
	var c: Color = Cook.COLORS[cook.seat]
	if small:                                                # a patch in that colour, so that it is seen from there
		var patch := Rect2(174, 4, 78, 78) if draws or dish else Rect2(150, 40, 98, 98)
		_ribbon.draw_rect(Rect2(patch.position * s, patch.size * s), INK)
		_ribbon.draw_rect(Rect2((patch.position + Vector2(6, 6)) * s, (patch.size - Vector2(12, 12)) * s), c)
		Marks.draw(_ribbon, "hood", patch.get_center() * s, patch.size.x * 0.085 * s, Color(0.98, 0.95, 0.86))
		return
	var n := int(18.0 * s)
	var name_ := Board._short(cook.name, 120.0 * s, n)
	var wide := Chalk.FONT.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x / s
	var b := Rect2(12, 166, 38.0 + wide, 24)
	var cut := b.end.x + 13.0                                # its end is notched
	_ribbon.draw_colored_polygon(_at(s, [b.position + Vector2(-2, -2), Vector2(cut + 4.0, b.position.y - 2.0), Vector2(cut - 4.5, b.get_center().y), Vector2(cut + 4.0, b.end.y + 2.0), Vector2(b.position.x - 2.0, b.end.y + 2.0)]), INK)
	_ribbon.draw_colored_polygon(_at(s, [b.position, Vector2(cut, b.position.y), Vector2(cut - 7.0, b.get_center().y), Vector2(cut, b.end.y), Vector2(b.position.x, b.end.y)]), c.darkened(0.10))
	Marks.draw(_ribbon, "hood", (b.position + Vector2(16, 12)) * s, maxf(1.0, 2.1 * s), Marks.CHALK)
	var p := Vector2(b.position.x + 31.0, b.position.y + 18.0) * s
	_ribbon.draw_string_outline(Chalk.FONT, p, name_, HORIZONTAL_ALIGNMENT_LEFT, -1, n, int(5.0 * s), INK)
	_ribbon.draw_string(Chalk.FONT, p, name_, HORIZONTAL_ALIGNMENT_LEFT, -1, n, Marks.CHALK)


static func _at(s: float, points: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in points:
		out.append(p * s)
	return out


## the biggest letters with which `words` fit into this room, on a paper of the usual size
func _letters(words: String, room: Vector2, most: float) -> float:
	var f := hand_of(by)
	var k: float = most * BIG[by]
	while k > 9.0:
		var t := _lines(f, words, room.x * 3.84, k * 4.0)        # a little less than there is: drawn small, letters are rounded up, and one more line would stand below the paper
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
	if small:
		_little(s)
		return
	var f := hand_of(by)
	if _fit.is_empty():
		_top = LIST
		_fit.say = _letters(say, Vector2(230, 30 if order else 82 if line else 80 if dish else 100), 32.0 if order else 44.0)
		if order and _fit.say < 23.0 * BIG[by] and order.of.size() < 4:      # a long name takes two lines if there is room, before it gets small
			_fit.say = _letters(say, Vector2(230, 54), 26.0)
			_top += 20.0 if _lines(f, say, 230 * 4.0, _fit.say * 4.0).get_line_count() > 1 else 0.0
		_fit.under = _top + 34.0 if order else 88.0 if draws else clampf(14.0 + _high(_lines(f, say, 230 * 4.0, _fit.say * 4.0), _fit.say * 4.0) / 4.0 + 7.0, 72.0, 113.0)      # a short wish leaves more room for the answer
		_fit.line = minf(_letters(line, Vector2(162, LOW - _fit.under - 8.0), 36.0), _fit.say) if line else 10.0      # what it is stays the largest
	var side := _hoods.get_height()
	var pic := Rect2(Vector2(190, 118) * s, Vector2(56, 56) * s)
	if order and line == "":                                 # below its dish, so that every food has room for its whole name
		pic = Rect2(Vector2(10, 132) * s, Vector2(42, 42) * s)
	draw_texture_rect_region(_far if _star else _hoods, pic, Rect2(_hood * side, 0, side, side), INK)
	_words(f, say, Vector2(14, 12) * s, 230 * s, _fit.say * s, INK, -1)
	if order and line == "":
		_list(f, s)
	if line and written > 0.0:
		var w := minf(1.0, written * 6.0)
		draw_line(Vector2(16, _fit.under) * s, Vector2(16 + 150 * w, _fit.under - 1.5) * s, Color(LATER, 0.75), 1.6 * s, true)
		_words(f, line, Vector2(16, _fit.under + 8.0) * s, 162 * s, _fit.line * s, LATER, int(ceil(line.length() * clampf(written, 0.0, 1.0))))


## what stands in the rail: no words
func _little(s: float) -> void:
	var side := _hoods.get_height()
	var shown := draws != "" or dish != {}
	var pic := Rect2(Vector2(178, 88) * s, Vector2(72, 72) * s) if shown else Rect2(Vector2(10, 18) * s, Vector2(132, 132) * s)
	for o: Vector2 in [Vector2.ZERO, Vector2(3, 0), Vector2(0, 3), Vector2(3, 3)]:      # twice as bold, or its thin lines are lost from there
		draw_texture_rect_region(_far if _star else _hoods, Rect2(pic.position + o * s, pic.size), Rect2(_hood * side, 0, side, side), INK)
	for i in 0 if shown or cook else 4:
		var y := 46.0 + 27.0 * i
		draw_line(Vector2(152, y) * s, Vector2([238, 226, 240, 196][i], y + 1.0) * s, INK, 9.0 * s)
	if line:
		draw_line(Vector2(14, 166) * s, Vector2(242, 164) * s, Color(0.62, 0.13, 0.08), 12.0 * s)


const LIST := 48.0
const ROW := 27.0

## where each food stands: one under the other, and beside the dish. After the answer in one row, over the line
func _places() -> Array:
	var out := []
	var n: int = order.of.size()
	for i in n:
		if line:
			out.append(Vector2(18.0 + i * minf(30.0, 200.0 / n), _top - 3.0))
		else:
			out.append(Vector2(120.0, _top + 1.0 + i * minf(ROW, (LOW + 3.0 - _top) / n)))
	return out


## how large one dot of a food is, so that it stays a whole one
func _dot(s: float) -> float:
	var dot := (24.0 if order.of.size() < 6 and line == "" else 18.0) * s / Sketch.FOOD
	return maxf(1.0, floorf(dot * 2.0) * 0.5 if dot < 2.0 else floorf(dot))


func _list(f: Font, s: float) -> void:
	var at := _places()
	var one := Sketch.FOOD * _dot(s)
	var words := []
	for i in at.size():
		words.append("and one more" if i > 0 and order.of[i] == order.of[i - 1] else Orders.word(order.of[i], order))
	var k: float = minf(ROW, (LOW + 3.0 - _top) / at.size()) * 0.78 * BIG[by]
	while k > 10.0 and words.any(func(w: String) -> bool: return f.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, int(k * 4.0)).x > (248.0 - at[0].x - one / s - 5.0) * 4.0):
		k -= 0.5                                             # all of them as large as each other
	var firm := int(round(k * s * FIRM.get(by, 0.0)))
	for i in at.size():
		var p := Vector2(at[i].x * s + one + 5.0 * s, at[i].y * s + one * 0.5 + TALL[by] * k * s * 0.42)
		if firm > 0:
			draw_string_outline(f, p, words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, int(k * s), firm, INK)
		draw_string(f, p, words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, int(k * s), INK)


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
	if i < 0 or _fit.is_empty() and not small:
		return
	var room := Vector2(180.0, 160.0 if line == "" else 148.0 if small else _fit.under - 10.0) * s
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
	if small:
		if dish and Sketch.ahead(dish):
			var d := Sketch.of(dish)
			var large := minf(184.0 / d.get_width(), 152.0 / d.get_height()) * (size.x / SIZE.x)
			_drawn.draw_texture_rect(d, Rect2(Vector2(4, 4) * (size.x / SIZE.x), d.get_size() * large), false)
		return
	_cup()
	if order and not _fit.is_empty():
		_foods(size.x / SIZE.x)
	if dish.is_empty() or line or _fit.is_empty() or not Sketch.ahead(dish):
		return
	var s := size.x / SIZE.x
	var pic := Sketch.of(dish)
	var room := Vector2(108.0, 136.0 - _top if order else LOW + 3.0 - minf(_fit.under, 110.0)) * s
	var dot := minf(room.x / pic.get_width(), room.y / pic.get_height())
	dot = maxf(1.0, floorf(dot * 2.0) * 0.5 if dot < 2.0 else floorf(dot))
	var big := pic.get_size() * dot
	var at := Vector2(10.0 * s, (LOW + 3.0) * s - big.y).round()
	if order:                                                # in the middle of its half
		at = (Vector2(8.0 + 54.0, (_top + 134.0) * 0.5) * s - big * 0.5).round()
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
			var back := words[j] in "SN" and w % 3 == 0      # only large ones: a small s the wrong way round is read as another letter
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
