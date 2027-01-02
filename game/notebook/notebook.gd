class_name Notebook
extends Control
## The dishes somebody loved, one on every two pages: at the left a drawing of what it really was, at the right the name you gave it and
## what went in. Over the drawing five hearts say how good it is, and under it three faces how many loved it, found it all right or didn't
## like it (Meal.hearts, Meal.ate). It is held up like the slate (board.gd, page "book"), and it is a real book: leather, two heaps of paper and a sheet that
## bends when it is turned. Turn with a click or a tap on a page, a swipe, the wheel, left and right.
##
## In front of them lies what the guide has shown somebody who learns to cook here, see guide/learnt.gd.
##
## The pages come from the evening: pages = [{key, name, dish, by, day, ate}], rename(key, name), signal pages_changed.

const PAGE := Vector2(332, 472)
const BIG := Vector2(664, 472)
const TURN := 0.46                       # seconds for one sheet
const LONG := 24                         # letters in a name
const FLAT := 0.34                       # a sheet that stands up doesn't come so near that it hides everything
const COLUMNS := 22
const FOODS := 142.0                    # where the first of them stands
const STEP := 9.0                        # dots from one carrot to the next, when there was more of it
const HOODS := ["wanderer", "lantern", "sleeper", "door", "nest", "other", "kid_egg", "kid_bee", "kid_pot", "kid_pillow", "kid_spoon", "kid_light"]      # as they stand in evening/art/hoods.png
const SAID := ["delighted", "pleased", "disgusted"]      # the faces for Meal.ate()
const RED := Color(0.55, 0.16, 0.11)

static var last := ""                    # the dish it was open at
static var fresh := {}                   # keys of dishes nobody here has looked at yet
static var open_at := ""                 # the dish it hangs open at on the cart, because somebody asks for it again
static var stand_in: Object              # tests bring pages of their own

var kitchen: Kitchen
var thing := Node3D.new()                # hung to the slate's place, one unit is one dot of the glass
var far := 514.0                         # dots from the eye to the book
var at := 0
var _from: Object
var _name: LineEdit
var _under := [Control.new(), Control.new()]      # what lies open: left, right
var _ink := [Control.new(), Control.new()]       # pictures, and in a child of each the words, because a pen skips where a brush doesn't
var _over := Control.new()               # what is on the sheet that is being turned
var _way := 0                            # 1: on to the next one, -1: back
var _t := 0.0
var _next := 0                           # one more turn that was asked for meanwhile
var _sheet: MeshInstance3D
var _heaps: Array[MeshInstance3D] = []
var _ribbon: MeshInstance3D
var _press := Vector2.INF
var _whole := false                      # the pen was only just taken
var _corner := [0.0, 0.0]                # how far the corners are lifted
var _pointer := Vector2.INF
var _pushed := {}                        # a stick: way -> it is out that way


static func source(k: Kitchen) -> Object:
	if stand_in:
		return stand_in
	var e: Node = k.get_node_or_null("Evening") if k else null
	return e if e and "pages" in e else null


func _init(k: Kitchen) -> void:
	kitchen = k
	_from = source(k)
	size = BIG
	mouse_filter = MOUSE_FILTER_STOP
	for c: Control in _ink + [_over]:
		c.size = PAGE
		c.texture_filter = TEXTURE_FILTER_NEAREST
		var words := Control.new()
		words.material = Chalk.mat()
		words.mouse_filter = MOUSE_FILTER_IGNORE
		c.add_child(words)
	for i in 2:
		_under[i].clip_contents = true
		_under[i].size = PAGE
		_under[i].position.x = PAGE.x * i
		_under[i].add_child(_ink[i])
		add_child(_under[i])
	for i in 2:
		var n := func() -> int: return at + (_way if (_way > 0) == (i == 1) else 0)
		_ink[i].draw.connect(func() -> void: _paint_page(_ink[i], i, n.call(), _way == 0))
		_ink[i].get_child(0).draw.connect(func() -> void: _write_page(_ink[i].get_child(0), i, n.call(), _way == 0))
	_over.visible = false
	var front := func() -> bool: return _angle() < PI * 0.5      # its front is a right page, its back the left one of the next dish
	_over.draw.connect(func() -> void: _paint_page(_over, 1 if front.call() else 0, at + mini(_way, 0) + (0 if front.call() else 1), false))
	_over.get_child(0).draw.connect(func() -> void: _write_page(_over.get_child(0), 1 if front.call() else 0, at + mini(_way, 0) + (0 if front.call() else 1), false))
	add_child(_over)
	for c: Control in _under + _ink + [_over]:
		c.mouse_filter = MOUSE_FILTER_IGNORE
	_name = LineEdit.new()
	add_child(_name)
	_pen()
	_build()
	at = start(pages())
	if _from:
		_from.pages_changed.connect(_changed)
	mouse_exited.connect(func() -> void: _pointer = Vector2.INF)
	_lay()


func _exit_tree() -> void:
	_put_down()
	if is_instance_valid(thing):
		thing.queue_free()


static func page_of(k: Kitchen, key: String) -> Dictionary:
	var from := source(k)
	for p: Dictionary in from.pages if from else []:
		if p.key == key:
			return p
	return {}


## the dishes that somebody asks for again and hasn't got yet: [[key, who asks], ...], see page_asked in evening/evening.gd
static func asked(k: Kitchen) -> Array:
	var out := []
	var e: Node = k.get_node_or_null("Evening")
	var slips: Dictionary = e.slips if e and "slips" in e else {}
	for n: int in slips:
		var key: String = slips[n].get("page_asked", "")
		if key and slips[n].get("line", "") == "" and page_of(k, key) and not out.any(func(w: Array) -> bool: return w[0] == key):
			out.append([key, slips[n].get("by", "other")])
	return out


## the page it opens at: the dish it hangs open at, one nobody has read yet, else where one stopped
static func start(all: Array) -> int:
	for i in all.size():
		if all[i].key == open_at:
			return i
	for i in all.size():
		if fresh.has(all[i].key):
			return i
	for i in all.size():
		if all[i].key == last:
			return i
	return maxi(all.size() - 1, 0)


func pages() -> Array:
	return Learnt.pages() + (_from.pages if _from else [])


func here() -> Dictionary:
	var all := pages()
	return all[at] if at < all.size() else {}


## the same, but only if it is a dish: that has a name one can write
func _dish() -> Dictionary:
	var p := here()
	return {} if p.has("tips") else p


## what the slate may give the focus to
func lines() -> Array[Control]:
	return [_name] if _dish() else []


## what one writes on, if there is a page
func line() -> LineEdit:
	return _name if _dish() else null


# ------------------------------------------------------------ turning

func turn(way: int) -> void:
	if _way != 0:
		_next = way
		return
	if at + way < 0 or at + way >= pages().size():
		return
	_put_down()
	_name.release_focus()
	_way = way
	_t = 0.0
	Board.hear("page", 0.7, randf_range(0.92, 1.08))
	_sheet.visible = true
	_name.visible = false
	_over.visible = true
	for c: Control in _ink:
		_again(c)
	_bend()


func _again(c: Control) -> void:
	c.queue_redraw()
	(c.get_child(0) as Control).queue_redraw()


## 0: it lies at the right, PI: at the left
func _angle() -> float:
	var e := smoothstep(0.0, 1.0, _t)
	return PI * (e if _way > 0 else 1.0 - e)


func _process(dt: float) -> void:
	if _way != 0:
		_t += dt / (TURN if _next == 0 else TURN * 0.5)
		if _t >= 1.0:
			at += _way
			_way = 0
			_sheet.visible = false
			_over.visible = false
			_lay()
			if _next != 0:
				var n := _next
				_next = 0
				turn(n)
		else:
			_bend()
	for i in 2:
		var there := _way == 0 and (at > 0 if i == 0 else at + 1 < pages().size())
		var near := _pointer != Vector2.INF and (_pointer.x < PAGE.x) == (i == 0)
		var want := 0.0 if not there else 1.0 if near and not _name.has_focus() else 0.62
		if not is_equal_approx(_corner[i], want):
			_corner[i] = move_toward(_corner[i], want, dt * 6.0)
			_ink[i].queue_redraw()


## the pages as they lie open now
func _lay() -> void:
	var p := here()
	if p:
		last = p.key
		fresh.erase(p.key)
	_name.visible = not _dish().is_empty()
	if p and not _name.is_editing():
		_name.text = p.name
	_fit()
	for i in 2:
		_under[i].position.x = PAGE.x * i
		_under[i].size = PAGE
		_ink[i].position = Vector2.ZERO
		_again(_ink[i])
	var all := maxf(pages().size() - 1.0, 1.0)
	_stack(at / all)
	for k: int in [at + 1, at - 1]:                          # drawn before one wants to see it
		if k >= 0 and k < pages().size() and not pages()[k].has("tips"):
			Sketch.ahead(pages()[k].dish)


func _changed() -> void:
	if _way == 0:
		at = clampi(at, 0, maxi(pages().size() - 1, 0))
		_lay()


# ------------------------------------------------------------ the name, written by hand

func _pen() -> void:
	_name.max_length = LONG
	_name.position = Vector2(PAGE.x + 30, 34)
	_name.size = Vector2(PAGE.x - 74, 56)
	_name.material = Chalk.mat()
	_name.context_menu_enabled = false
	_name.caret_blink = true
	_name.add_theme_font_override("font", Chalk.FONT)
	_name.add_theme_color_override("font_color", Sketch.INK)
	_name.add_theme_color_override("caret_color", RED)
	_name.add_theme_color_override("selection_color", Color(RED, 0.25))
	_name.add_theme_color_override("font_selected_color", Sketch.INK)
	_name.add_theme_constant_override("caret_width", 3)
	for s: String in ["normal", "focus", "read_only"]:
		_name.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	_name.draw.connect(func() -> void:
		var on := _name.has_focus()
		Marks.line(_name, Vector2(0, _name.size.y - 6), Vector2(_name.size.x + 24, _name.size.y - 6), Color(RED if _name.is_editing() else Sketch.INK, 0.9 if on else 0.45), 3.0, 4)
		Marks.draw(_name, "pencil", Vector2(_name.size.x + 12, _name.size.y * 0.5 - 6), 3.0, RED if _name.is_editing() else Sketch.INK, 0.95 if on else 0.5))
	_name.text_changed.connect(func(_s: String) -> void:
		Board.hear("nib", 0.55, randf_range(0.9, 1.15))
		_fit())
	_name.text_submitted.connect(func(_s: String) -> void: _put_down())
	_name.focus_exited.connect(_put_down)
	_name.editing_toggled.connect(func(on: bool) -> void:
		_name.queue_redraw()
		_whole = on
		if on:                                               # what one writes takes the place of the old name
			_name.select_all.call_deferred())
	_name.gui_input.connect(func(e: InputEvent) -> void:     # the click that took the pen has put it between two letters
		if _whole and e is InputEventMouseButton and not e.pressed:
			_whole = false
			_name.select_all.call_deferred())
	_name.mouse_entered.connect(func() -> void:
		if not Hud.by_touch() and not PadInput.on:
			_name.grab_focus())
	_name.mouse_exited.connect(func() -> void:
		if not _name.is_editing():
			_name.release_focus())


## a long name is written smaller
func _fit() -> void:
	_name.add_theme_font_size_override("font_size", _big_enough(_name.text))


func _big_enough(t: String) -> int:
	var big := 40
	while big > 20 and Chalk.FONT.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > PAGE.x - 88.0:
		big -= 1
	return big


func writing() -> bool:
	return _name.is_editing()


## the pen is laid down: that is its name now. Nothing written: it keeps the one it had
func _put_down() -> void:
	if _name.is_editing():
		_name.unedit()
	var p := _dish()
	if p.is_empty() or _way != 0:
		return
	var t := _name.text.strip_edges()
	if t == "":
		_name.text = p.name
		_fit()
	elif t != p.name:
		_from.rename(p.key, t)


# ------------------------------------------------------------ mouse, finger, keys

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_pointer = e.position
	elif e is InputEventMouseButton:
		_pointer = e.position
		accept_event()
		match e.button_index:
			MOUSE_BUTTON_WHEEL_DOWN when e.pressed:
				turn(1)
			MOUSE_BUTTON_WHEEL_UP when e.pressed:
				turn(-1)
			MOUSE_BUTTON_LEFT when e.pressed:
				_press = e.position
				if writing():                                # beside the name: only the pen goes down
					_put_down()
					_name.release_focus()
					_press = Vector2.INF
			MOUSE_BUTTON_LEFT when _press != Vector2.INF:
				var by: float = e.position.x - _press.x
				_press = Vector2.INF
				turn(-signi(int(by)) if absf(by) > 40.0 else 1 if e.position.x > PAGE.x else -1)
				if Hud.by_touch():
					_pointer = Vector2.INF


func _input(e: InputEvent) -> void:
	if writing() or e is InputEventMouse:
		return
	for k: Array in [["ui_right", 1], ["ui_left", -1]]:
		if not e.is_action(k[0]):
			continue
		if e is InputEventJoypadMotion:                      # a stick speaks all the time: one push is one page
			var on := e.is_action_pressed(k[0])
			if on and not _pushed.get(k[1], false):
				turn(k[1])
			_pushed[k[1]] = on
		elif e.is_action_pressed(k[0], true):
			turn(k[1])
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------ what is on the pages

func _page(n: int) -> Dictionary:
	var all := pages()
	return all[n] if n >= 0 and n < all.size() else {}


## how the list of what went in is laid out: [height of a line, size of a dot, how many, where the words begin]
static func _list(foods: Array) -> Array:
	var out := [33.0, 2.0, mini(foods.size(), 10)] if foods.size() > 7 else [minf(48.0, 324.0 / maxi(foods.size(), 1)), 3.0, foods.size()]
	var most := 1
	for f: Array in foods:
		most = maxi(most, f[1])
	return out + [30.0 + Sketch.FOOD * out[1] + (most - 1) * STEP * out[1] + 14.0]


func _paint_page(on: Control, side: int, n: int, open: bool) -> void:
	var p := _page(n)
	if p.has("tips"):
		Learnt.paint(on, side, p)
	elif side == 0:
		var place := Rect2(Vector2(14, 78), Vector2(Sketch.W, Sketch.H) * 4.0)
		if p:
			on.draw_texture_rect(Sketch.of(p.dish), place, false)
			var who := HOODS.find(p.by if p.by in HOODS else "other")      # who loved it
			on.draw_texture_rect_region(preload("res://evening/art/hoods.png"), Rect2(70, 312, 56, 56), Rect2(who * 28, 0, 28, 28), Sketch.INK)
			Marks.draw(on, "heart", Vector2(150, 340), 3.0, RED)
			_paint_hearts(on, Meal.hearts(p))
			for s: Array in _said(p):
				_paint_face(on, s[0], s[1])
		elif pages().is_empty():
			on.draw_texture_rect(Sketch.empty(), place, false, Color(1, 1, 1, 0.45))
	elif p:
		var foods := Meal.rough(p.dish)
		var l := _list(foods)
		for i: int in l[2]:
			for k: int in foods[i][1]:
				on.draw_texture_rect(Sketch.food(foods[i][0]), Rect2(Vector2(30 + k * STEP * l[1], FOODS + i * l[0] - 7.5 * l[1]).round(), Vector2(15, 15) * l[1]), false)
	if open:
		_draw_corner(on, side)


## what they said, side by side and only what somebody really said: [[from the left, face, how many], ...]
static func _said(p: Dictionary) -> Array:
	var out := []
	var wide := -12.0
	var ate := Meal.ate(p)
	for i in 3:
		if ate[i] > 0:
			var many := str(ate[i])
			out.append([wide + 12.0, SAID[i], many])
			wide += 12.0 + 59.0 + Chalk.FONT.get_string_size(many, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	for s: Array in out:
		s[0] = roundf((PAGE.x - wide) * 0.5 + s[0])
	return out


func _paint_hearts(on: Control, many: float) -> void:
	for i in 5:                                              # a little to the right: the way back stands in the corner
		var at_ := Vector2(PAGE.x * 0.5 + 14.0 + (i - 2) * 46.0, 48)
		Marks.draw(on, "heart", at_, 5.0, Color(Sketch.INK, 0.20))
		if many > i:
			Marks.draw(on, "heart" if many >= i + 1 else "half_heart", at_, 5.0, RED)


## as one sees it in a hood: white lines in the dark
func _paint_face(on: Control, x: float, what: String) -> void:
	on.draw_circle(Vector2(x + 26, 398), 26.0, Sketch.INK)
	on.draw_texture_rect(Face.picture(what), Rect2(x + 4, 377, 44, 44), false, Face.GLOW)


func _write_page(on: Control, side: int, n: int, open: bool) -> void:
	var p := _page(n)
	var ink := Sketch.INK
	if p.has("tips"):
		Learnt.write(on, side, p)
	elif side == 0:
		if p:
			on.draw_string(Chalk.FONT, Vector2(178, 350), "Day %d" % p.day, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, ink)
			for s: Array in _said(p):
				on.draw_string(Chalk.FONT, Vector2(s[0] + 59, 408), s[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, ink)
	elif p:
		if not open:                                         # else it is the field one can write in
			var big := _big_enough(p.name)
			on.draw_string(Chalk.FONT, Vector2(30, 34 + 28 + big * 0.32), p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, big, ink)
			Marks.line(on, Vector2(30, 84), Vector2(PAGE.x - 20, 84), Color(ink, 0.45), 3.0, 4)
		var plain := Meal.plain(p.dish)                      # and what it is, for whoever has forgotten why it got that name
		var small := 22
		while small > 15 and Chalk.FONT.get_string_size(plain, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x > PAGE.x - 46.0:
			small -= 1
		on.draw_string(Chalk.FONT, Vector2(30, 107), plain, HORIZONTAL_ALIGNMENT_LEFT, PAGE.x - 44.0, small, Color(ink, 0.72))
		var foods := Meal.rough(p.dish)
		var l := _list(foods)
		for i: int in l[2]:
			var word := Sketch.word(foods[i][0])
			var big := 28 if l[1] < 3.0 else 30
			while big > 18 and Chalk.FONT.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > PAGE.x - l[3] - 16.0:
				big -= 1
			on.draw_string(Chalk.FONT, Vector2(l[3], FOODS + big * 0.32 + i * l[0]), word, HORIZONTAL_ALIGNMENT_LEFT, -1, big, ink)
	elif pages().is_empty():
		on.draw_multiline_string(Chalk.FONT, Vector2(40, 200), "Cook something\nthey love", HORIZONTAL_ALIGNMENT_CENTER, PAGE.x - 80, 32, -1, Color(ink, 0.9))


## where there is one more page, its corner stands up a little
func _draw_corner(on: Control, side: int) -> void:
	var k: float = _corner[side]
	if k <= 0.0:
		return
	var r := 46.0 * k
	var o := Vector2(PAGE.x if side else 0.0, PAGE.y)
	var in_ := Vector2(-1.0 if side else 1.0, -1.0)
	var a := o + Vector2(in_.x * r, 0)
	var b := o + Vector2(0, -r)
	on.draw_colored_polygon([a, o, b], Color(0.30, 0.21, 0.13))                      # the next page lies in its shadow
	var tip := o + in_ * r * 0.92
	on.draw_colored_polygon([a, tip, b], Color(0.90, 0.72, 0.50))
	on.draw_polyline([a, tip, b, a], Sketch.INK, 3.0)


# ------------------------------------------------------------ the book itself

const PAPER := "res://assets/ui/book_pages.png"
const LEATHER := "res://assets/ui/book_leather.png"

func _build() -> void:
	thing.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0, 1.0]:                             # two boards and the back between them
		_block(st, Vector3(s * 183, 0, -26), Vector3(174, 257, 4), 260.0)
	_block(st, Vector3(0, 0, -30), Vector3(16, 255, 4), 260.0)
	var cover := MeshInstance3D.new()
	cover.mesh = st.commit()
	cover.material_override = Paint.mat(LEATHER, 0.0, Color(0.70, 0.66, 0.58))
	thing.add_child(cover)
	var paper := Paint.mat(PAPER, 0.06, Color(0.60, 0.65, 0.80))
	for i in 2:
		var heap := MeshInstance3D.new()
		heap.material_override = paper
		thing.add_child(heap)
		_heaps.append(heap)
		var top := MeshInstance3D.new()
		top.mesh = _leaf(func(s: float) -> Vector2: return Vector2((-1.0 if i == 0 else 1.0) * s, _rest(s)), i, false)
		top.material_override = paper
		thing.add_child(top)
	_sheet = MeshInstance3D.new()
	_sheet.material_override = paper
	_sheet.visible = false
	_sheet.mesh = ArrayMesh.new()
	thing.add_child(_sheet)
	_ribbon = MeshInstance3D.new()                           # a strip of red wool to find the page again
	var rs := SurfaceTool.new()
	rs.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var y := -236.0 - i * 11.0
		var x := 10.0 + sin(i * 0.8) * 4.0
		var x2 := 10.0 + sin((i + 1) * 0.8) * 4.0
		_quad(rs, [Vector3(x - 8, y, 0), Vector3(x + 8, y, 0), Vector3(x2 + 8, y - 11, 0), Vector3(x2 - 8, y - 11, 0)], [Vector2(0.1, 0.1), Vector2(0.2, 0.1), Vector2(0.2, 0.2), Vector2(0.1, 0.2)], Vector3.BACK)
	_ribbon.mesh = rs.commit()
	_ribbon.material_override = Paint.mat(LEATHER, 0.0, Color(0.80, 0.38, 0.33))
	_ribbon.position.z = -10
	thing.add_child(_ribbon)


static func _quad(st: SurfaceTool, p: Array, uv: Array, n: Vector3) -> void:
	var turned: bool = (p[1] - p[0]).cross(p[2] - p[0]).dot(n) > 0.0
	for i: int in ([0, 2, 1, 0, 3, 2] if turned else [0, 1, 2, 0, 2, 3]):
		st.set_normal(n)
		st.set_uv(uv[i])
		st.add_vertex(p[i])


static func _block(st: SurfaceTool, at_: Vector3, half: Vector3, tile: float) -> void:
	for axis in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = s
			var u := (axis + 1) % 3
			var v := (axis + 2) % 3
			var p := []
			var uv := []
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var c := n * half
				c[u] = q.x * half[u]
				c[v] = q.y * half[v]
				p.append(at_ + c)
				uv.append(Vector2(fposmod((at_ + c)[u] / tile * 0.5 + 0.5, 1.0), fposmod((at_ + c)[v] / tile * 0.5 + 0.5, 1.0)))
			_quad(st, p, uv, n)


## a page that lies: down into the middle, a soft hill, and flat to its edge
static func _rest(s: float) -> float:
	return -13.0 * exp(-s / 13.0) + 5.0 * exp(-pow((s - 62.0) / 60.0, 2.0))


## a page along a line: s, 0 at the back of the book to PAGE.x -> x, z.   side: 0 the left page's picture, 1 the right one's
func _leaf(line: Callable, side: int, both: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := PAGE.y * 0.5
	var low := 236.0 / 248.0
	for i in COLUMNS:
		var s0 := PAGE.x * i / COLUMNS
		var s1 := PAGE.x * (i + 1.0) / COLUMNS
		var a: Vector2 = line.call(s0)
		var b: Vector2 = line.call(s1)
		var along := (b - a).normalized()
		var n := Vector3(-along.y, 0, along.x)
		for face: int in ([0, 1] if both else [side]):
			var to := n if face == 1 else -n                 # the right page looks up while it lies at the right
			var u0 := 0.5 + (0.5 if face == 1 else -0.5) * s0 / PAGE.x
			var u1 := 0.5 + (0.5 if face == 1 else -0.5) * s1 / PAGE.x
			_quad(st, [Vector3(a.x, h, a.y), Vector3(b.x, h, b.y), Vector3(b.x, -h, b.y), Vector3(a.x, -h, a.y)], [Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, low), Vector2(u0, low)], to)
	return st.commit()


## the heaps of paper at both sides, as thick as there are pages
func _stack(gone: float) -> void:
	var many := clampf(pages().size() / 24.0, 0.15, 1.0)
	for i in 2:
		var thick := 7.0 + 17.0 * many * (gone if i == 0 else 1.0 - gone)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var s := -1.0 if i == 0 else 1.0
		var x0 := PAGE.x - 2.0
		var x1 := PAGE.x + thick * 0.55
		var h := PAGE.y * 0.5
		var u := 0.04 * thick
		_quad(st, [Vector3(s * x0, h - 1, -2), Vector3(s * x1, h - 2, -14), Vector3(s * x1, -h - 1, -14), Vector3(s * x0, -h, -2)], [Vector2(0.3, 0.965), Vector2(0.3 + u, 0.965), Vector2(0.3 + u, 0.995), Vector2(0.3, 0.995)], Vector3(s, 0, 0.8).normalized())
		_quad(st, [Vector3(s * 14, -h, -4), Vector3(s * x0, -h, -2), Vector3(s * x1, -h - thick * 0.5, -14), Vector3(s * 14, -h - thick * 0.5, -16)], [Vector2(0.6, 0.965), Vector2(0.6, 0.995), Vector2(0.6 + u, 0.995), Vector2(0.6 + u, 0.965)], Vector3(0, -1, 0.8).normalized())
		_heaps[i].mesh = st.commit()


## the sheet on its way, and what is written on it and under it
func _bend() -> void:
	var a := _angle()
	var lead := 0.75 * sin(a) * (1.0 if _way > 0 else -1.0)  # the edge one pulls at goes ahead
	var spots := PackedVector2Array([Vector2.ZERO])
	var step := PAGE.x / COLUMNS
	for i in COLUMNS:
		var s := (i + 0.5) / COLUMNS
		var t := a + lead * (s * 2.0 - 1.0)
		spots.append(spots[i] + Vector2(cos(t), sin(t) * FLAT) * step)
	var line := func(s: float) -> Vector2:
		var i := s / step
		return spots[clampi(roundi(i), 0, COLUMNS)] + Vector2(0, 2.0 + 6.0 * sin(a))
	_sheet.mesh = _leaf(line, 1, true)
	var tip: Vector2 = spots[COLUMNS]
	var near := far / maxf(far - tip.y, 60.0)
	var x := clampf(tip.x * near, -PAGE.x, PAGE.x)
	# the next right page comes out from under it at the right, the old left one goes under it at the left
	var right := maxf(x, 0.0)
	_under[1].position.x = PAGE.x + right
	_under[1].size.x = PAGE.x - right
	_ink[1].position.x = -right
	_under[0].size.x = PAGE.x + minf(x, 0.0)
	var wide := absf(tip.x) / PAGE.x
	_over.visible = wide > 0.10
	_over.scale = Vector2(maxf(wide * near, 0.01), lerpf(1.0, near, 0.5))
	_over.position = Vector2(PAGE.x if tip.x > 0.0 else PAGE.x - PAGE.x * _over.scale.x, PAGE.y * 0.5 * (1.0 - _over.scale.y))
	_again(_over)
