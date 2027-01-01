class_name Slate
extends Node3D
## A slate at the end of the counter, with a line of chalk for every different meal the travelers got: what was in it, and a stroke
## for every bowl. At the top: a bowl and how many bowls went out today, a coin and what came in for them. The evening's part tells it the
## coins and wipes it every morning (day_is). Under that a star, and how well known the cart is (fame_is, fame/fame.gd): that stays. Every player has the same one.

const HANGS := 0.30                          # so high over the counter its lower edge: between the two posts at your right hand
const SIZE := Vector2(0.38, 0.46)
const DOTS := Vector2i(76, 92)
const LINES := 6                             # so many fit; then the oldest ones make room
const CHALK := Color(0.86, 0.84, 0.76)
const FAME := [14, 16, 71]                   # the bar for it: its upper edge, where it begins after the star and the number, and where it ends

## Seven dots high, drawn by hand. Nothing here may look like a cross.
## More of them come out of the part.gd of any other folder, see plugs.gd:
##   var chalk := {potato = {picture = [".......", ...], colour = Color(...), order = 2.5}}
## `order`: where it stands in a line, 0 meat ... 8 water, see ORDER
const PICTURES := {
	water = ["...#...", "..#.#..", "..#.#..", ".#...#.", ".#...#.", ".#...#.", "..###.."],
	carrot = [".#.#.#.", "..###..", ".#####.", ".#####.", "..###..", "..###..", "...#..."],
	onion = ["...#...", "..##...", ".#####.", "#.#.#.#", "#.#.#.#", "#.#.#.#", ".#####."],
	mushroom = [".#####.", "#######", "#######", "..#.#..", "..#.#..", "..#.#..", "..###.."],
	meat = [".......", ".#####.", "#######", "#..####", "#..####", "#######", ".#####."],
	cream = ["..##...", "..###.#", ".#..##.", ".#..#.#", ".#..#..", ".####..", ".####.."],
	walnut = ["..###..", ".#.#.#.", "#..#..#", "#..#..#", "#..#..#", ".#.#.#.", "..###.."],
	bread = [".......", "..###..", ".#.#.#.", "#.#.#.#", "#######", "#######", "......."],
	bowl = [".......", ".......", "#######", "#######", ".#####.", ".#####.", "..###.."],
	coin = ["..###..", ".#...#.", "#.....#", "#.....#", "#.....#", ".#...#.", "..###.."],
	star = ["...#...", "..###..", "#######", ".#####.", "..###..", ".##.##.", ".#...#."],
}
const COLORS := {
	water = Color(0.55, 0.70, 0.76), carrot = Color(0.93, 0.55, 0.24), onion = Color(0.88, 0.74, 0.42), mushroom = Color(0.74, 0.58, 0.42),
	meat = Color(0.80, 0.34, 0.28), cream = Color(0.93, 0.90, 0.80), walnut = Color(0.60, 0.44, 0.30), bread = Color(0.84, 0.66, 0.42), bowl = CHALK, coin = Color(0.88, 0.70, 0.36), star = Color(0.93, 0.68, 0.28),
}
const DIGITS := ["###,#.#,#.#,#.#,###", ".#.,##.,.#.,.#.,###", "##.,..#,.#.,#..,###", "##.,..#,.#.,..#,##.", "#.#,#.#,###,..#,..#", "###,#..,##.,..#,##.", ".##,#..,###,#.#,###", "###,..#,.#.,.#.,.#.", "###,#.#,###,#.#,###", "###,#.#,###,..#,##."]
const ORDER := ["meat", "carrot", "onion", "mushroom", "walnut", "bread", "cream", "water"]
const SAME := {loaf_1 = "bread", loaf_2 = "bread", beet = "beetroot"}

static var _more := {}
static var _order := []

var kitchen: Kitchen
var meals := []                              # [what is in it, bowls served], the oldest first
var coins := 0
var fame := 0                                # the level; 0: nobody has told it
var fame_way := 0.0                          # how far to the next one
var _img := Image.create(DOTS.x, DOTS.y, false, Image.FORMAT_RGB8)
var _tex: ImageTexture
var _holds := {}                             # what holds it -> [what one sees of that, what hands feel of it], see held_by()


## everything it can draw, in the order in which it stands in a line
static func order() -> Array:
	if _order.is_empty():
		_more = Plugs.lines("chalk")
		_order = ORDER + _more.keys()
		var place := func(k: String) -> float: return float(ORDER.find(k)) if k in ORDER else float(_more[k].get("order", 3.5))
		_order.sort_custom(func(a: String, b: String) -> bool: return place.call(a) < place.call(b) if place.call(a) != place.call(b) else a < b)
	return _order


func _ready() -> void:
	order()
	transform = Places.on_counter("slate", HANGS) if Places.other.is_empty() else Places.on_counter("slate") * Transform3D(Basis(Vector3.RIGHT, 0.16))
	_draw()
	_tex = ImageTexture.create_from_image(_img)
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/world.gdshader")
	m.set_shader_parameter("paint", _tex)
	var face := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = SIZE
	face.mesh = q
	face.material_override = m
	face.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, SIZE.y * 0.5 + 0.028, -0.0085))
	add_child(face)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var w := SIZE.x * 0.5
	var h := SIZE.y
	Pantry._board(st, r, Vector3(0, 0.014, 0), Vector3(w + 0.026, 0.015, 0.013), 0)
	Pantry._board(st, r, Vector3(0, h + 0.042, 0), Vector3(w + 0.026, 0.015, 0.013), 0)
	for s: float in [-1.0, 1.0]:
		Pantry._board(st, r, Vector3(s * (w + 0.012), h * 0.5 + 0.028, 0), Vector3(0.014, h * 0.5, 0.012), 1)
	Pantry._board(st, r, Vector3(0, h * 0.5 + 0.028, 0.003), Vector3(w, h * 0.5, 0.004), 1)
	var frame := MeshInstance3D.new()
	frame.mesh = st.commit()
	frame.material_override = Paint.mat("res://assets/scans/wood.png", 0.0, Color(1.25, 1.02, 0.80))
	add_child(frame)
	var leg := MeshInstance3D.new()                          # a strut behind it, so that it stands
	var sl := SurfaceTool.new()
	sl.begin(Mesh.PRIMITIVE_TRIANGLES)
	Pantry._board(sl, r, Vector3.ZERO, Vector3(0.014, 0.185, 0.007), 1)
	leg.mesh = sl.commit()
	leg.material_override = frame.material_override
	leg.transform = Transform3D(Basis(Vector3.RIGHT, -0.52), Vector3(0, 0.185, 0.105))
	add_child(leg)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(SIZE.x + 0.05, SIZE.y + 0.056, 0.03)
	c.shape = b
	c.position.y = b.size.y * 0.5
	body.add_child(c)
	add_child(body)
	_holds.strut = [leg, null]
	var reach := absf(ThinCart.post(-1.0, 1.0).z) - ThinCart.post_half() + 0.004      # from its middle to the posts of the cart
	var top := h + 0.057                                     # its upper edge
	var g := Joinery.new()
	g.rod(Vector3(-reach, top + 0.028, 0), Vector3(reach, top + 0.028, 0), 0.014, 0.33)
	for s: float in [-0.13, 0.13]:                           # two iron straps round the rail, nailed to the frame
		for z: float in [-0.0155, 0.0155]:
			g.metal.box(Vector3(s, top + 0.008, z), Vector3(0.007, 0.036, 0.0018), 0.9)
		g.metal.box(Vector3(s, top + 0.0435, 0), Vector3(0.007, 0.0018, 0.0173), 0.9)
	_hold("rail", g, body, Vector3(reach, 0.014, 0.014), Vector3(0, top + 0.028, 0))
	g = Joinery.new()
	g.box(Vector3(0, (h - 0.03 - HANGS) * 0.5, 0.031), Vector3(0.019, (h - 0.03 + HANGS) * 0.5, 0.016), 0.33)
	g.metal.box(Vector3(0, -HANGS + 0.010, 0.031), Vector3(0.030, 0.010, 0.026), 0.9)      # its iron shoe
	_hold("post", g, body, Vector3(0.019, HANGS * 0.5, 0.016), Vector3(0, -HANGS * 0.5, 0.031))
	held_by("rail" if Places.other.is_empty() else "strut")
	var guests := kitchen.get_node_or_null("Guests")
	if guests:
		guests.served.connect(_on_served)


func _hold(what: String, g: Joinery, body: StaticBody3D, half: Vector3, at: Vector3) -> void:
	var n := Node3D.new()
	n.name = what.capitalize()
	g.show_on(n)
	add_child(n)
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = half * 2.0
	c.shape = b
	c.position = at
	body.add_child(c)
	_holds[what] = [n, c]


## It never floats: "rail" between the two posts of the food cart, "post" of its own, HANGS high, where there are none, "strut" on the old wide table of the checks
func held_by(what: String) -> void:
	for w: String in _holds:
		for m: Node in [_holds[w][0]] + (_holds[w][0] as Node).find_children("*", "MeshInstance3D", true, false):
			m.visible = w == what
		if _holds[w][1]:
			_holds[w][1].disabled = w != what


## only the host knows it first
func _on_served(dish: Dictionary) -> void:
	var what := _what(dish)
	if kitchen.linked() and not multiplayer.get_peers().is_empty():
		_say_meal.rpc(what)
	_add(what)


## what one would call it: every kind of food that is in it or was cooked in it, and cream if there is enough of it to see
static func _what(dish: Dictionary) -> PackedStringArray:
	var kinds := {}
	for k: String in dish.get("pieces", {}):
		if int(dish.pieces[k]) > 0:
			kinds[SAME.get(k, k)] = true
	for k: String in dish.get("parts", {}):
		var name_: String = SAME.get(k, k)
		if float(dish.parts[k]) > (0.02 if name_ == "cream" else 0.002) and name_ != "water":      # food gives off only a few drops
			kinds[name_] = true
	var out := PackedStringArray()
	for k: String in order():
		if kinds.has(k):
			out.append(k)
	return out if out else PackedStringArray(["water"])


@rpc("authority", "reliable", "call_remote", 4)
func _say_meal(what: PackedStringArray) -> void:
	_add(what)


func _add(what: PackedStringArray) -> void:
	for m: Array in meals:
		if m[0] == what:
			m[1] += 1
			_show()
			return
	meals.append([what, 1])
	_show()


func _show() -> void:
	Sfx.play("put", global_position + Vector3.UP * 0.3, 0.5, 1.3)
	_draw()
	_tex.update(_img)


## so much came in today. A new day begins on a clean slate
func day_is(coins_: int, wiped := false) -> void:
	if wiped:
		meals = []
	elif coins_ == coins:
		return
	coins = coins_
	_draw()
	_tex.update(_img)


func fame_is(level: int, way: float) -> void:
	if level == fame and is_equal_approx(way, fame_way):
		return
	fame = level
	fame_way = way
	_draw()
	_tex.update(_img)


func pack() -> Array:
	return meals.duplicate(true)


func unpack(w: Array) -> void:
	meals = w.duplicate(true)
	_draw()
	_tex.update(_img)


# ------------------------------------------------------------ chalk

func _draw() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 11
	for y in DOTS.y:                                         # wiped with a wet cloth, never quite clean
		for x in DOTS.x:
			var v := 0.105 + 0.022 * sin(x * 0.21 + y * 0.09 + 2.0 * sin(y * 0.05)) + r.randf_range(-0.012, 0.012)
			_img.set_pixel(x, y, Color(v * 0.94, v * 1.02, v * 1.04))
	_put("bowl", 5, 4, CHALK)
	_number(meals.reduce(func(sum: int, m: Array) -> int: return sum + int(m[1]), 0), 15)
	if coins > 0:
		_put("coin", 38, 4, COLORS.coin)
		_number(coins, 48)
	_line_of_fame(r)
	var from := maxi(0, meals.size() - LINES)
	for i in range(from, meals.size()):
		var y := 28 + (i - from) * 10
		var what: PackedStringArray = meals[i][0]
		var step := 8 if what.size() < 6 else 6
		for j in what.size():
			_put(what[j], 4 + j * step, y, COLORS.get(what[j], _more[what[j]].colour if _more.has(what[j]) else CHALK))
		var x := 4 + what.size() * step + 4
		for j in mini(int(meals[i][1]), 30):                 # five strokes, a gap, five strokes
			var at := x + j * 2 + (j / 5) * 2
			if at < DOTS.x - 3:
				for q in 6:
					_dot(at, y + q + j % 2, CHALK * (0.75 + 0.2 * float(q % 2)))


## a star, the number, and a bar that fills up. Without fame only a line under the top
func _line_of_fame(r: RandomNumberGenerator) -> void:
	if fame < 1:
		for x in range(5, DOTS.x - 5):
			if r.randf() < 0.9:
				_dot(x, 15 + int(1.0 * sin(x * 0.12)), CHALK * 0.62)
		return
	_put("star", 5, FAME[0] + 2, COLORS.star)
	_number(fame, FAME[1] - 1, FAME[0])
	var from: int = FAME[1] + str(fame).length() * 8
	var full := from + 1 + roundi((FAME[2] - from - 1) * fame_way)
	for x in range(from, FAME[2] + 1):
		for y in 7:
			var edge: bool = y in [0, 6] or x in [from, FAME[2]]
			if edge and r.randf() < 0.94:
				_dot(x, FAME[0] + 2 + y, CHALK * 0.66)
			elif not edge and y in range(2, 5) and x > from + 1 and x < full and x < FAME[2] - 1:      # filled with the flat side of the chalk
				_dot(x, FAME[0] + 2 + y, COLORS.star * r.randf_range(0.80, 1.0))


func _number(n: int, x: int, y := 2) -> void:
	var t := str(n)
	for i in t.length():
		_rows(DIGITS[int(t[i])].split(","), x + i * 8, y, CHALK, 2)


func _put(kind: String, x: int, y: int, c: Color) -> void:
	_rows(PackedStringArray(PICTURES[kind] if PICTURES.has(kind) else _more[kind].picture if _more.has(kind) else PICTURES.bowl), x, y, c, 1)


func _rows(rows: PackedStringArray, x: int, y: int, c: Color, big: int) -> void:
	for j in rows.size():
		for i in rows[j].length():
			if rows[j][i] == "#":
				for q in big * big:
					_dot(x + i * big + q % big, y + j * big + q / big, c * (0.82 + 0.18 * fposmod(sin(float(x + i * 7 + j * 13 + q)) * 43.7, 1.0)))


func _dot(x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < DOTS.x and y < DOTS.y:
		_img.set_pixel(x, y, Color(c.r, c.g, c.b))
