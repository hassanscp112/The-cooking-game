class_name Learnt
## What the guide has shown somebody, to read again: the first pages of the notebook, six things on two pages, in the order they were learnt. Who can cook
## already and has the guide off doesn't find them there. notebook/notebook.gd asks for pages() and lets paint() and write() do the rest.

const SOUP := ["fetch", "cut", "more", "salt", "soft", "taste"]      # of the first soup: the ones that are still true for the tenth
const ON_ONE := 3
const TOP := [72.0, 46.0]        # at the left the way back stands in the corner
const LEFT := [44.0, 26.0]       # and thumbs lie on the outer edges
const WIDE := 196.0
const HIGH := 128.0              # of one thing
const DOT := 4.0

static var _for := ""
static var _pages: Array = []


## as the notebook wants them: [{key, tips: [..six at most]}, ...]
static func pages() -> Array:
	var has: String = Settings.now.learnt if Settings.now.guide else ""
	if has == _for:
		return _pages
	_for = has
	_pages = []
	var all := []
	var got := has.split(",", false)
	for key: String in SOUP:
		if key in got:
			all.append(key)
	for key in got:
		if not Basics.STEPS.has(key) and not Basics.DONE.has(key) and Basics.of(key):
			all.append(key)
	for i in range(0, all.size(), ON_ONE * 2):
		_pages.append({key = "guide:%d" % (i / (ON_ONE * 2)), name = "", by = "", day = 0, dish = {}, tips = all.slice(i, i + ON_ONE * 2)})
	return _pages


static func _on(p: Dictionary, side: int) -> Array:
	return p.tips.slice(side * ON_ONE, (side + 1) * ON_ONE)


static func paint(on: Control, side: int, p: Dictionary) -> void:
	var y: float = TOP[side]
	for key: String in _on(p, side):
		on.draw_texture_rect(Basics.picture(Basics.of(key)[0]), Rect2(LEFT[side], y + 8.0, 13 * DOT, 13 * DOT), false)
		y += HIGH


static func write(on: Control, side: int, p: Dictionary) -> void:
	var y: float = TOP[side]
	var x: float = LEFT[side] + 13 * DOT + 14.0
	for key: String in _on(p, side):
		var w: Array = Basics.of(key)
		var line := y + 24.0
		for l: String in lines(w[1], 27, WIDE):
			on.draw_string(Chalk.FONT, Vector2(x, line), l, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Sketch.INK)
			line += 27.0
		line += 1.0
		for l: String in lines(w[2], 23, WIDE):
			on.draw_string(Chalk.FONT, Vector2(x, line), l, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Notebook.RED)
			line += 24.0
		y += HIGH


## in as few lines as it takes, and those about equally long
static func lines(t: String, big: int, wide: float) -> Array:
	var out := _broken(t, big, wide)
	while out.size() > 1 and wide > 60.0:
		wide -= 8.0
		var more := _broken(t, big, wide)
		if more.size() > out.size() or more.any(func(l: String) -> bool: return _long(l, big) > wide):
			break
		out = more
	return out


static func _long(t: String, big: int) -> float:
	return Chalk.FONT.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x


static func _broken(t: String, big: int, wide: float) -> Array:
	var out := [""]
	for w in t.split(" "):
		var more: String = (out.back() + " " + w).strip_edges()
		if out.back() and _long(more, big) > wide:
			out.append(w)
		else:
			out[-1] = more
	return out
