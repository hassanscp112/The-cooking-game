class_name Sketch
## What the cooks draw into their notebook: a dish, made from what was really in it. Its own colour, its own pieces, in ink and a little
## watercolour, dot by dot. The same dish always gives the same drawing.
##   Sketch.of(dish)        the dish, W x H dots             (dish: see cooking/dish.gd, but `what`, `colour` and `kinds` are enough)
##   Sketch.ahead(dish)     draws it beside the game, for later
##   Sketch.food("carrot")  one food, FOOD x FOOD dots, for the list beside it
## A new food only needs a line in FOODS. Without one it is a lump in the colour the knife knows it by.
## Nothing here may look like a cross: no two lines go across each other. tests/book.gd looks at every one.

const W := 76
const H := 58
const FOOD := 15
const INK := Color(0.17, 0.10, 0.07)
const CLAY := Color(0.66, 0.46, 0.31)
const WOOD := Color(0.62, 0.45, 0.28)
const IRON := Color(0.33, 0.31, 0.32)
const LEAF := Color(0.36, 0.48, 0.20)

## food: [shape, colour, second colour]
const FOODS := {
	carrot = ["coin", Color(0.88, 0.47, 0.14), Color(0.95, 0.65, 0.28)], onion = ["arcs", Color(0.91, 0.84, 0.66), Color(0.72, 0.60, 0.42)],
	mushroom = ["mushroom", Color(0.70, 0.53, 0.37), Color(0.88, 0.80, 0.66)], potato = ["dice", Color(0.88, 0.76, 0.44), Color(0.95, 0.87, 0.62)],
	beetroot = ["dice", Color(0.56, 0.11, 0.23), Color(0.70, 0.22, 0.34)], tomato = ["wedge", Color(0.78, 0.20, 0.12), Color(0.92, 0.45, 0.28)],
	pumpkin = ["dice", Color(0.88, 0.55, 0.16), Color(0.96, 0.72, 0.34)], garlic = ["drop", Color(0.93, 0.89, 0.77), Color(0.98, 0.95, 0.88)],
	chili = ["pod", Color(0.74, 0.12, 0.08), LEAF], pepper = ["bow", Color(0.76, 0.24, 0.12), Color(0.90, 0.44, 0.26)],
	spinach = ["leaf", Color(0.27, 0.42, 0.17), Color(0.45, 0.58, 0.28)], parsley = ["sprig", Color(0.32, 0.47, 0.18), Color(0.45, 0.60, 0.26)],
	lemon = ["half", Color(0.90, 0.77, 0.22), Color(0.96, 0.90, 0.56)], aubergine = ["coin", Color(0.34, 0.18, 0.32), Color(0.86, 0.80, 0.62)],
	aubergine_flesh = ["lump", Color(0.66, 0.55, 0.34), Color(0.84, 0.76, 0.54)],
	zucchini = ["coin", Color(0.40, 0.52, 0.22), Color(0.86, 0.86, 0.60)], cucumber = ["coin", Color(0.32, 0.48, 0.20), Color(0.82, 0.88, 0.62)],
	ginger = ["coin", Color(0.66, 0.50, 0.28), Color(0.93, 0.82, 0.50)], cabbage = ["leaf", Color(0.64, 0.70, 0.36), Color(0.93, 0.93, 0.78)], tofu = ["dice", Color(0.92, 0.88, 0.76), Color(0.99, 0.97, 0.90)],      # see east/
	star_anise = ["nut", Color(0.44, 0.24, 0.13), Color(0.66, 0.42, 0.24)], sichuan_pepper = ["heap", Color(0.52, 0.22, 0.14), Color(0.70, 0.40, 0.28)],
	vine_leaf = ["leaf", Color(0.40, 0.46, 0.18), Color(0.58, 0.62, 0.32)], pomegranate = ["beads", Color(0.70, 0.10, 0.16), Color(0.88, 0.34, 0.34)],
	chanterelle = ["trumpet", Color(0.90, 0.62, 0.18), Color(0.96, 0.76, 0.38)], penny_bun = ["mushroom", Color(0.50, 0.30, 0.16), Color(0.90, 0.82, 0.64)],
	oyster_mushroom = ["trumpet", Color(0.70, 0.66, 0.60), Color(0.86, 0.82, 0.74)], truffle = ["lump", Color(0.24, 0.18, 0.15), Color(0.40, 0.32, 0.26)],
	desert_truffle = ["lump", Color(0.88, 0.76, 0.54), Color(0.97, 0.91, 0.76)], honeycomb = ["comb", Color(0.90, 0.56, 0.12), Color(0.97, 0.84, 0.52)],      # see rare/
	red_prawn = ["bow", Color(0.78, 0.18, 0.10), Color(0.94, 0.44, 0.28)], cloudberry = ["beads", Color(0.93, 0.56, 0.14), Color(0.99, 0.82, 0.44)], vanilla = ["pod", Color(0.26, 0.15, 0.09), Color(0.44, 0.28, 0.17)],
	mint = ["leaf", Color(0.34, 0.54, 0.30), Color(0.52, 0.70, 0.42)], dill = ["sprig", Color(0.42, 0.56, 0.24), Color(0.56, 0.68, 0.34)],
	thyme = ["sprig", Color(0.42, 0.46, 0.30), Color(0.56, 0.58, 0.42)], wild_garlic = ["leaf", Color(0.38, 0.55, 0.22), Color(0.56, 0.70, 0.36)],
	sorrel = ["leaf", Color(0.44, 0.52, 0.20), Color(0.64, 0.42, 0.24)],
	beef = ["lump", Color(0.48, 0.27, 0.17), Color(0.66, 0.42, 0.28)], lamb = ["lump", Color(0.54, 0.30, 0.20), Color(0.74, 0.50, 0.34)],
	brisket = ["lump", Color(0.44, 0.24, 0.15), Color(0.70, 0.50, 0.34)], short_ribs = ["rib", Color(0.46, 0.25, 0.16), Color(0.93, 0.88, 0.76)],
	beef_shank = ["lump", Color(0.50, 0.28, 0.18), Color(0.86, 0.76, 0.58)], lamb_shank = ["rib", Color(0.54, 0.30, 0.19), Color(0.93, 0.88, 0.76)],
	liver = ["lump", Color(0.36, 0.20, 0.15), Color(0.54, 0.34, 0.26)], turkey = ["rib", Color(0.76, 0.50, 0.25), Color(0.93, 0.88, 0.76)],
	quail = ["rib", Color(0.72, 0.46, 0.22), Color(0.93, 0.88, 0.76)], venison = ["lump", Color(0.38, 0.19, 0.14), Color(0.58, 0.34, 0.25)],
	camel = ["lump", Color(0.50, 0.28, 0.18), Color(0.72, 0.50, 0.34)], sausage = ["coin", Color(0.58, 0.32, 0.20), Color(0.76, 0.52, 0.36)],
	pastirma = ["coin", Color(0.46, 0.14, 0.09), Color(0.68, 0.34, 0.16)],
	lamb_ribs = ["rib", Color(0.52, 0.28, 0.18), Color(0.93, 0.88, 0.76)], tail_fat = ["lump", Color(0.90, 0.82, 0.62), Color(0.96, 0.91, 0.78)],
	chicken = ["rib", Color(0.80, 0.56, 0.28), Color(0.93, 0.88, 0.76)], bone = ["bone", Color(0.91, 0.86, 0.73), Color(0.97, 0.94, 0.86)],
	carp = ["fish", Color(0.62, 0.55, 0.38), Color(0.82, 0.74, 0.54)], shrimp = ["bow", Color(0.90, 0.54, 0.36), Color(0.97, 0.76, 0.60)],
	egg = ["egg", Color(0.96, 0.94, 0.86), Color(0.94, 0.69, 0.17)], egg_white = ["egg", Color(0.96, 0.94, 0.86), Color(0.94, 0.72, 0.20)], egg_yolk = ["egg", Color(0.96, 0.94, 0.86), Color(0.94, 0.66, 0.14)],
	lentils = ["grains", Color(0.76, 0.42, 0.18), Color(0.88, 0.58, 0.30)], rice = ["grains", Color(0.94, 0.90, 0.78), Color(0.99, 0.97, 0.90)],
	peas = ["beads", Color(0.48, 0.60, 0.22), Color(0.66, 0.76, 0.38)], bulgur = ["grains", Color(0.78, 0.60, 0.32), Color(0.88, 0.74, 0.46)],
	chickpeas = ["beads", Color(0.86, 0.70, 0.40), Color(0.95, 0.84, 0.58)], flour = ["heap", Color(0.95, 0.92, 0.84), Color(0.99, 0.97, 0.92)],
	bread = ["slice", Color(0.72, 0.46, 0.22), Color(0.92, 0.78, 0.52)], flatbread = ["round", Color(0.90, 0.74, 0.47), Color(0.64, 0.40, 0.20)],
	dumpling = ["round", Color(0.90, 0.83, 0.68), Color(0.98, 0.94, 0.84)],
	dough = ["lump", Color(0.93, 0.84, 0.66), Color(0.98, 0.93, 0.80)], noodles = ["nest", Color(0.93, 0.80, 0.50), Color(0.98, 0.90, 0.68)], rice_noodles = ["nest", Color(0.90, 0.89, 0.84), Color(0.98, 0.97, 0.94)],
	walnut = ["nut", Color(0.62, 0.43, 0.25), Color(0.80, 0.62, 0.40)], sesame = ["grains", Color(0.92, 0.84, 0.62), Color(0.98, 0.93, 0.78)],
	cream = ["poured", Color(0.96, 0.92, 0.80), Color.WHITE], yogurt = ["poured", Color(0.95, 0.94, 0.88), Color.WHITE], tahini = ["poured", Color(0.86, 0.73, 0.50), Color(0.95, 0.86, 0.68)],
	honey = ["poured", Color(0.86, 0.56, 0.12), Color(0.97, 0.80, 0.38)], tamarind = ["poured", Color(0.38, 0.20, 0.12), Color(0.58, 0.36, 0.22)],
	tomato_paste = ["poured", Color(0.72, 0.16, 0.08), Color(0.90, 0.40, 0.24)], pomegranate_molasses = ["poured", Color(0.40, 0.08, 0.12), Color(0.66, 0.24, 0.24)],
	sesame_oil = ["poured", Color(0.62, 0.36, 0.12), Color(0.82, 0.58, 0.28)], dihn = ["poured", Color(0.92, 0.78, 0.34), Color(0.98, 0.90, 0.58)],
	sugar = ["dice", Color(0.93, 0.92, 0.88), Color.WHITE], black_pepper = ["heap", Color(0.30, 0.26, 0.23), Color(0.48, 0.42, 0.38)],
	turmeric = ["heap", Color(0.88, 0.62, 0.10), Color(0.96, 0.78, 0.30)], sumac = ["heap", Color(0.56, 0.14, 0.16), Color(0.72, 0.30, 0.28)],
	cumin = ["heap", Color(0.60, 0.46, 0.26), Color(0.76, 0.62, 0.40)], coriander_seed = ["grains", Color(0.76, 0.62, 0.38), Color(0.88, 0.78, 0.54)],
	cardamom = ["pods", Color(0.56, 0.62, 0.36), Color(0.72, 0.76, 0.52)], cinnamon = ["sticks", Color(0.56, 0.32, 0.18), Color(0.72, 0.48, 0.30)],
	saffron = ["heap", Color(0.76, 0.22, 0.08), Color(0.90, 0.46, 0.14)], dried_lime = ["nut", Color(0.34, 0.26, 0.18), Color(0.52, 0.42, 0.30)],
	tea = ["heap", Color(0.26, 0.17, 0.12), Color(0.42, 0.28, 0.19)],
	patty = ["patty", Color(0.44, 0.25, 0.15), Color(0.62, 0.40, 0.26)], falafel = ["patty", Color(0.62, 0.40, 0.18), Color(0.78, 0.57, 0.30)],
	sujuk = ["coin", Color(0.54, 0.14, 0.09), Color(0.72, 0.30, 0.20)], boiled_egg = ["egg", Color(0.97, 0.95, 0.88), Color(0.93, 0.62, 0.16)],
	cheese = ["cheese", Color(0.95, 0.91, 0.78), Color(0.99, 0.97, 0.90)], melting_cheese = ["cheese", Color(0.92, 0.68, 0.22), Color(0.98, 0.84, 0.46)],
	mozzarella = ["round", Color(0.96, 0.93, 0.85), Color.WHITE], pickles = ["coin", Color(0.44, 0.48, 0.16), Color(0.70, 0.72, 0.38)],
	black_olives = ["olives", Color(0.22, 0.16, 0.20), Color(0.46, 0.38, 0.42)], green_olives = ["olives", Color(0.50, 0.52, 0.20), Color(0.72, 0.73, 0.40)],
	corn = ["beads", Color(0.92, 0.72, 0.20), Color(0.98, 0.87, 0.48)], basil = ["leaf", Color(0.24, 0.46, 0.20), Color(0.42, 0.62, 0.32)],
	scallion = ["sticks", Color(0.42, 0.58, 0.26), Color(0.88, 0.88, 0.70)], onion_sumac = ["arcs", Color(0.80, 0.42, 0.44), Color(0.62, 0.20, 0.24)],
	dried_chili = ["pod", Color(0.48, 0.12, 0.09), Color(0.50, 0.42, 0.22)], old_green = ["sprig", Color(0.40, 0.42, 0.22), Color(0.52, 0.52, 0.30)],
	oil = ["poured", Color(0.80, 0.70, 0.28), Color(0.95, 0.90, 0.60)], tomato_sauce = ["poured", Color(0.76, 0.20, 0.10), Color(0.92, 0.46, 0.30)],
	bbq_sauce = ["poured", Color(0.46, 0.15, 0.07), Color(0.74, 0.40, 0.24)], meat_rub = ["heap", Color(0.68, 0.26, 0.10), Color(0.84, 0.46, 0.26)],
	amba = ["poured", Color(0.86, 0.58, 0.12), Color(0.97, 0.80, 0.40)], masgouf_sauce = ["poured", Color(0.66, 0.24, 0.12), Color(0.84, 0.46, 0.28)],
	sour_red = ["poured", Color(0.66, 0.15, 0.08), Color(0.86, 0.38, 0.26)], glaze = ["poured", Color(0.36, 0.20, 0.12), Color(0.58, 0.38, 0.24)],
	lemon_juice = ["poured", Color(0.92, 0.84, 0.44), Color(0.98, 0.95, 0.74)], saffron_water = ["poured", Color(0.92, 0.62, 0.12), Color(0.98, 0.84, 0.44)],
}
const FLAT := ["poured", "heap", "grains"]         # these aren't pieces: they are in it as streaks and specks

static var _kept := {}
static var _busy := {}                             # what is being drawn beside the game: which dish -> [number of the task, the picture in a box]


static func forget() -> void:
	for k: String in _busy:
		WorkerThreadPool.wait_for_task_completion(_busy[k][0])
	_busy.clear()
	_kept.clear()


static func _which(d: Dictionary) -> String:
	return "%s %s %d" % [Meal.key(d), (d.get("colour", CLAY) as Color).to_html(false), d.get("patties", 1)]


static func of(d: Dictionary) -> ImageTexture:
	var k := _which(d)
	if _busy.has(k):
		WorkerThreadPool.wait_for_task_completion(_busy[k][0])
		_kept[k] = ImageTexture.create_from_image(_busy[k][1][0])
		_busy.erase(k)
	if not _kept.has(k):
		_kept[k] = ImageTexture.create_from_image(draw(d))
	return _kept[k]


## draws it beside the game, so that no phone stops for it. True as soon as of() has it at once; ask again until then
static func ahead(d: Dictionary) -> bool:
	var k := _which(d)
	if _kept.has(k):
		return true
	if not _busy.has(k):
		var box := [null]
		var mine := d.duplicate(true)
		_busy[k] = [WorkerThreadPool.add_task(func() -> void: box[0] = draw(mine), false, "sketch"), box]
	return WorkerThreadPool.is_task_completed(_busy[k][0])


static func food(kind: String) -> ImageTexture:
	kind = Larder.SAME.get(kind, kind)
	if not _kept.has(kind):
		_kept[kind] = ImageTexture.create_from_image(draw_food(kind))
	return _kept[kind]


## a bowl with nothing in it, for the first page of a new book
static func empty() -> ImageTexture:
	if not _kept.has(""):
		var p := Page.new(W, H, 4)
		_soup(p, {heat = 0.0}, CLAY.lightened(0.05), [])
		p.paint.fill(Color(0.72, 0.60, 0.42))
		_kept[""] = ImageTexture.create_from_image(p.picture())
	return _kept[""]


## what went in, the most of it first, as one would tell it
static func list(d: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for k in Meal.foods(d):
		k = "egg" if k in ["egg_white", "egg_yolk"] else k
		if k not in out:
			out.append(k)
	return out


## what one writes beside it
static func word(kind: String) -> String:
	return str(Larder.SAME.get(kind, kind)).replace("_", " ")


static func look_of(kind: String) -> Array:
	kind = Larder.SAME.get(kind, kind)
	if FOODS.has(kind):
		return FOODS[kind]
	var c: Color = Foods.ALL[kind].get("out", CLAY) if Foods.has(kind) else CLAY
	return ["lump", c, c.lightened(0.3)]


# ------------------------------------------------------------ paper: every shape is an area of its own, and ink runs where two areas meet

class Page:
	var w: int
	var h: int
	var area := PackedInt32Array()
	var paint := PackedColorArray()
	var line := PackedByteArray()
	var next := 1
	var rng := RandomNumberGenerator.new()

	func _init(w_: int, h_: int, seed_: int) -> void:
		w = w_
		h = h_
		area.resize(w * h)
		paint.resize(w * h)
		line.resize(w * h)
		rng.seed = seed_

	## `inside`: a point -> is it in there? `own`: with a line round it. `on`: only where this area is already
	func fill(box: Rect2, inside: Callable, c: Color, own := true, on := -1) -> int:
		if own:
			next += 1
		for y in range(maxi(0, floori(box.position.y)), mini(h, ceili(box.end.y) + 1)):
			for x in range(maxi(0, floori(box.position.x)), mini(w, ceili(box.end.x) + 1)):
				var i := y * w + x
				if (on < 0 or area[i] == on) and inside.call(Vector2(x + 0.5, y + 0.5)):
					paint[i] = c
					if own:
						area[i] = next
		return next

	func round_(at: Vector2, r: Vector2, c: Color, turn := 0.0, own := true, on := -1) -> int:
		var far := maxf(r.x, r.y)
		return fill(Rect2(at - Vector2(far, far), Vector2(far, far) * 2.0), func(p: Vector2) -> bool: return ((p - at).rotated(-turn) / r).length_squared() <= 0.93, c, own, on)      # no single dots sticking out

	func shape(points: PackedVector2Array, c: Color, own := true, on := -1) -> int:
		var box := Rect2(points[0], Vector2.ZERO)
		for p in points:
			box = box.expand(p)
		return fill(box, func(p: Vector2) -> bool: return Geometry2D.is_point_in_polygon(p, points), c, own, on)

	func roll(a: Vector2, b: Vector2, r: float, c: Color, own := true, on := -1) -> int:
		return fill(Rect2(a, Vector2.ZERO).expand(b).grow(r), func(p: Vector2) -> bool: return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) <= r, c, own, on)

	func ink(points: PackedVector2Array) -> void:
		for i in points.size() - 1:
			var n := maxi(1, ceili((points[i + 1] - points[i]).abs()[(points[i + 1] - points[i]).abs().max_axis_index()]))
			for k in n + 1:
				dot(points[i].lerp(points[i + 1], float(k) / n))

	func dot(p: Vector2) -> void:
		if p.x >= 0.0 and p.y >= 0.0 and p.x < w and p.y < h:
			line[int(p.y) * w + int(p.x)] = 1

	func bow(at: Vector2, r: Vector2, from: float, to: float, turn := 0.0) -> void:
		var all := PackedVector2Array()
		for i in 13:
			all.append(at + (Vector2.from_angle(lerpf(from, to, i / 12.0)) * r).rotated(turn))
		ink(all)

	## where the pen has been, in rows with an empty dot at either end
	func _pen() -> PackedByteArray:
		var wide := w + 2
		var pen := PackedByteArray()
		pen.resize(wide * (h + 2))
		for y in h:
			for x in w:
				var i := y * w + x
				var on := line[i] > 0
				if not on:
					var a := area[i]
					on = (x + 1 < w and area[i + 1] != a or y + 1 < h and area[i + w] != a) and rng.randf() > 0.03      # it skips here and there
				if on:
					pen[(y + 1) * wide + x + 1] = 1
		# where two lines happen to go across each other, one of them stops: nothing in here looks like a cross, however small
		for i in range(wide + 1, pen.size() - wide - 1):
			if pen[i] == 0:
				continue
			var straight := pen[i - 1] + pen[i + 1] + pen[i - wide] + pen[i + wide]
			var slanting := pen[i - wide - 1] + pen[i - wide + 1] + pen[i + wide - 1] + pen[i + wide + 1]
			if straight == 4 and slanting == 0:
				_stop(pen, i, [1, -1, wide, -wide])
			elif straight == 0 and slanting == 4:
				_stop(pen, i, [wide + 1, wide - 1, -wide + 1, -wide - 1])
		return pen

	## the shortest of the four arms goes away
	func _stop(pen: PackedByteArray, i: int, ways: Array) -> void:
		var least := 9
		var way := 0
		for d: int in ways:
			var long := 0
			while long < 4 and pen[i + d * (long + 1)] == 1:
				long += 1
			if long < least:
				least = long
				way = d
		for k in least:
			pen[i + way * (k + 1)] = 0

	## the colour sits a little beside the lines, thicker at its edges, as watercolour does
	func picture(beside := 1) -> Image:
		var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var pen := _pen()
		for y in h:
			for x in w:
				var i := y * w + x
				var j := i - beside * w - beside if x >= beside and y >= beside else -1
				var c := Color(0, 0, 0, 0)
				if j >= 0 and area[j] > 0:
					c = paint[j]
					var edge := x - beside == 0 or area[j - 1] != area[j] or area[mini(j + 1, w * h - 1)] != area[j] or y - beside == 0 or area[maxi(j - w, 0)] != area[j]
					var grain := 0.96 + 0.08 * rng.randf()
					c = Color(c.r * grain, c.g * grain, c.b * grain, 0.92 if edge else 0.84)
					if edge:
						c = c.darkened(0.06)
				if pen[(y + 1) * (w + 2) + x + 1]:
					c = INK
					c.a = 0.95
				out.set_pixel(x, y, c)
		return out


# ------------------------------------------------------------ one piece of food

## `r`: how big, in dots; `like`: another shape than it usually has
static func _piece(p: Page, kind: String, at: Vector2, r: float, turn := 0.0, like := "") -> void:
	var l := look_of(kind)
	var c: Color = l[1]
	var d: Color = l[2]
	var way := Vector2.from_angle(turn)
	match like if like else l[0]:
		"coin":
			var a := p.round_(at, Vector2(r, r * 0.86), c)
			p.round_(at, Vector2(r, r * 0.86) * (0.62 if d.v > 0.8 and c.v < 0.6 else 0.45), d, 0.0, false, a)
		"arcs":
			p.fill(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), func(q: Vector2) -> bool:
				var v := (q - at).rotated(-turn)
				return (v + Vector2(0, r * 0.2)).length() <= r * 1.12 and v.y > -r * 0.45, c)
			for k: float in [0.62, 0.26]:
				p.bow(at + Vector2(0, -r * 0.14).rotated(turn), Vector2(r, r) * k, 0.15, PI - 0.15, turn)
		"mushroom":
			var s := way.rotated(PI / 2)
			p.roll(at + s * r * 0.2, at + s * r * 0.8, r * 0.34, d)
			p.fill(Rect2(at - Vector2(r, r) * 1.1, Vector2(r, r) * 2.2), func(q: Vector2) -> bool:
				var v := (q - at).rotated(-turn)
				return Vector2(v.x / r, (v.y - r * 0.25) / (r * 1.05)).length() <= 1.0 and v.y < r * 0.28, c)
		"trumpet":
			var s := way.rotated(PI / 2)
			p.shape([at - way * r - s * r * 0.85, at - way * r * 0.35 - s * r * 0.60, at + way * r * 0.35 - s * r * 0.72, at + way * r - s * r * 0.80, at + way * r * 0.86 - s * r * 0.05, at + way * r * 0.55 + s * r * 0.50, at + way * r * 0.30 + s * r, at - way * r * 0.30 + s * r, at - way * r * 0.55 + s * r * 0.50, at - way * r * 0.86 - s * r * 0.05], c)
			p.ink([at - way * r * 0.35 - s * r * 0.1, at - way * r * 0.12 + s * r * 0.45])
			p.ink([at + way * r * 0.42 - s * r * 0.2, at + way * r * 0.18 + s * r * 0.45])
		"dice":
			var u := way * r
			var v := way.rotated(PI / 2) * r
			p.shape([at - u * 0.95 - v * 0.30, at + u * 0.35 - v * 0.30, at + u * 0.35 + v * 0.95, at - u * 0.95 + v * 0.95], c)
			p.shape([at - u * 0.95 - v * 0.30, at - u * 0.35 - v * 0.95, at + u * 0.95 - v * 0.95, at + u * 0.35 - v * 0.30], d)
			p.shape([at + u * 0.35 - v * 0.30, at + u * 0.95 - v * 0.95, at + u * 0.95 + v * 0.30, at + u * 0.35 + v * 0.95], c.darkened(0.22))
		"wedge", "half":
			var a := p.fill(Rect2(at - Vector2(r, r) * 1.1, Vector2(r, r) * 2.2), func(q: Vector2) -> bool:
				var v := (q - at).rotated(-turn)
				return (v + Vector2(0, r * 0.62)).length() <= r * 1.28 and v.y > -r * 0.55, c)
			p.fill(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), func(q: Vector2) -> bool:
				var v := (q - at).rotated(-turn)
				return (v + Vector2(0, r * 0.62)).length() <= r * 0.92 and v.y > -r * 0.55, d, false, a)
			if l[0] == "half" and r > 3.6:
				for k: float in [-0.55, 0.55]:
					p.ink([at + Vector2(k * r * 0.45, -r * 0.2).rotated(turn), at + Vector2(k * r * 0.95, r * 0.2).rotated(turn)])
		"drop":                                              # a clove
			var a := p.fill(Rect2(at - Vector2(r, r) * 1.1, Vector2(r, r) * 2.2), func(q: Vector2) -> bool:
				var v := (q - at).rotated(-turn) / r
				return Vector2(v.x / 0.72, (v.y - 0.25) / 0.72).length() <= 0.97 if v.y > 0.1 else v.y > -1.05 and absf(v.x) < 0.72 * pow((v.y + 1.05) / 1.15, 0.8), c)
			p.round_(at + Vector2(-0.25, 0.25).rotated(turn) * r, Vector2(r * 0.16, r * 0.40), d, turn, false, a)
			p.ink([at + Vector2(0.22, -0.35).rotated(turn) * r, at + Vector2(0.36, 0.45).rotated(turn) * r])
		"pod":
			var all := PackedVector2Array()
			for i in 7:
				all.append(at + Vector2(lerpf(-r, r, i / 6.0), -0.45 * r * sin(PI * i / 6.0) + r * 0.2).rotated(turn))
			var n := p.next + 1
			p.next = n
			for i in 6:
				_part(p, n, all[i], all[i + 1], r * lerpf(0.42, 0.16, i / 5.0), c)
			p.roll(all[0], all[0] - way * r * 0.30, r * 0.16, d)
		"bow":
			var n := p.next + 1
			p.next = n
			for i in 8:
				var a := lerpf(-0.3, PI + 0.7, i / 8.0) + turn
				var b := lerpf(-0.3, PI + 0.7, (i + 1) / 8.0) + turn
				_part(p, n, at + Vector2.from_angle(a) * r * 0.72, at + Vector2.from_angle(b) * r * 0.72, r * lerpf(0.36, 0.20, i / 7.0), c if i % 3 else d)
		"leaf":
			p.fill(Rect2(at - Vector2(r, r) * 1.2, Vector2(r, r) * 2.4), func(q: Vector2) -> bool:
				var v := (q - at).rotated(-turn) / r
				return absf(v.x) < 1.12 and absf(v.y) < 0.62 * pow(maxf(0.0, cos(v.x / 1.12 * PI * 0.5)), 0.7), c)
			p.ink([at - way * r * 0.7, at + way * r * 0.5])
		"sprig":                                             # leaning, and its leaves one after the other: never two at the same height
			var side := way.rotated(PI / 2)
			p.ink([at - way * r * 1.05 + side * r * 0.25, at, at + way * r * 0.55 - side * r * 0.10])
			for k: Array in [[-0.45, 0.50], [-0.10, -0.52], [0.30, 0.46], [0.62, -0.38], [1.0, 0.12]]:
				p.round_(at + (way * k[0] + side * k[1]) * r, Vector2(r * 0.42, r * 0.27), c if k[1] > 0.0 else d, turn + (0.6 if k[1] > 0.0 else -0.6))
		"lump":
			var bumps := [p.rng.randf() * TAU, p.rng.randf() * TAU]
			var a := p.fill(Rect2(at - Vector2(r, r) * 1.2, Vector2(r, r) * 2.4), func(q: Vector2) -> bool:
				var v := q - at
				var t := v.angle()
				return v.length() <= r * (0.88 + 0.13 * sin(t * 2.0 + bumps[0]) + 0.08 * sin(t * 5.0 + bumps[1])), c)
			p.round_(at + Vector2(-r * 0.25, -r * 0.3), Vector2(r * 0.45, r * 0.28), d, -0.5, false, a)
		"rib":
			p.roll(at + way * r * 0.2, at + way * r * 1.0, r * 0.20, d)
			p.round_(at + way * r * 1.05, Vector2(r, r) * 0.28, d)
			var a := p.round_(at - way * r * 0.28, Vector2(r * 0.78, r * 0.66), c, turn)
			p.round_(at - way * r * 0.45 + Vector2(-0.1, -0.2) * r, Vector2(r * 0.3, r * 0.2), c.lightened(0.25), turn, false, a)
		"bone":
			var n := p.next + 1
			p.next = n
			_part(p, n, at - way * r * 0.6, at + way * r * 0.6, r * 0.24, c)
			for e: float in [-1.0, 1.0]:
				for s: float in [-1.0, 1.0]:
					var q := at + way * e * r * 0.75 + way.rotated(PI / 2) * s * r * 0.26
					_part(p, n, q, q, r * 0.32, c)
		"fish":                                              # no eye, no mouth: it is food
			var n := p.next + 1
			p.next = n
			var body := func(q: Vector2) -> bool:
				var v := (q - at).rotated(-turn) / r
				return Vector2((v.x + 0.15) / 0.95, v.y / 0.50).length() <= 1.0 or v.x > 0.6 and v.x < 1.15 and absf(v.y) < (v.x - 0.45) * 0.75
			p.fill(Rect2(at - Vector2(r, r) * 1.25, Vector2(r, r) * 2.5), body, c)
			p.fill(Rect2(at - Vector2(r, r) * 1.25, Vector2(r, r) * 2.5), func(q: Vector2) -> bool: return body.call(q) and (q - at).rotated(-turn).y > r * 0.10, d, false, p.next)
			p.bow(at + way * -r * 0.95, Vector2(r, r) * 0.5, -0.75, 0.75, turn)
		"egg":
			var bump := p.rng.randf() * TAU
			var a := p.fill(Rect2(at - Vector2(r, r) * 1.2, Vector2(r, r) * 2.4), func(q: Vector2) -> bool:
				var v := q - at
				return v.length() <= r * (0.92 + 0.12 * sin(v.angle() * 3.0 + bump)), c)
			p.round_(at + Vector2(r * 0.05, 0), Vector2(r, r * 0.92) * 0.44, d, 0.0, r > 3.0, a)
		"grains":
			var a := p.fill(Rect2(at - Vector2(r, r) * 1.1, Vector2(r, r) * 2.2), func(q: Vector2) -> bool:
				var v := (q - at) / r
				return v.y < 0.60 and v.y > -0.62 * sqrt(maxf(0.0, 1.0 - v.x * v.x)) + 0.10 * sin(v.x * 9.0), c)
			for i in int(r * 1.6):
				var q := at + Vector2(p.rng.randf_range(-0.7, 0.7), p.rng.randf_range(-0.35, 0.45)) * r
				p.round_(q, Vector2(1.1, 0.8), d if i % 2 else c.darkened(0.35), 0.0, false, a)
		"beads":
			for i in 3:
				var q := at + Vector2.from_angle(i * TAU / 3.0 + turn) * r * 0.50
				var a := p.round_(q, Vector2(r, r) * 0.46, c)
				p.round_(q - Vector2(r, r) * 0.13, Vector2(r, r) * 0.17, d, 0.0, false, a)
		"comb":                                              # three cells of wax with honey in them
			for i in 3:
				var q := at + Vector2.from_angle(i * TAU / 3.0 - PI / 2.0) * r * 0.55
				var six := []
				for n in 6:
					six.append(q + Vector2.from_angle(n * TAU / 6.0 + PI / 6.0) * r * 0.56)
				var a := p.shape(six, d)
				p.round_(q, Vector2(r, r) * 0.32, c, 0.0, false, a)
		"heap":
			p.fill(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), func(q: Vector2) -> bool:
				var v := (q - at) / r
				return v.y < 0.62 and v.y > -0.55 + absf(v.x) * 1.15, c)
			for i in 5:
				p.dot(at + Vector2(p.rng.randf_range(-0.5, 0.5), p.rng.randf_range(0.0, 0.45)) * r)
		"poured":
			var a := p.fill(Rect2(at - Vector2(r, r) * 1.1, Vector2(r, r) * 2.2), func(q: Vector2) -> bool:
				var v := (q - at) / r
				return Vector2(v.x / 0.78, (v.y - 0.28) / 0.72).length() <= 0.97 if v.y > 0.12 else v.y > -1.05 and absf(v.x) < 0.78 * pow((v.y + 1.05) / 1.17, 1.25), c)
			p.round_(at + Vector2(-r * 0.26, r * 0.26), Vector2(r * 0.18, r * 0.34), d, 0.0, false, a)
		"slice":
			var a := p.shape([at + Vector2(-0.95, 0.75) * r, at + Vector2(-0.95, -0.1) * r, at + Vector2(-0.8, -0.6) * r, at + Vector2(-0.3, -0.85) * r, at + Vector2(0.3, -0.85) * r, at + Vector2(0.8, -0.6) * r, at + Vector2(0.95, -0.1) * r, at + Vector2(0.95, 0.75) * r], c)
			p.shape([at + Vector2(-0.68, 0.52) * r, at + Vector2(-0.66, -0.35) * r, at + Vector2(-0.2, -0.6) * r, at + Vector2(0.2, -0.6) * r, at + Vector2(0.66, -0.35) * r, at + Vector2(0.68, 0.52) * r], d, false, a)
		"round":
			var a := p.round_(at, Vector2(r, r * 0.8), c)
			for i in 4:
				p.round_(at + Vector2.from_angle(i * 1.7 + 0.4) * r * 0.45 * Vector2(1, 0.8), Vector2(r, r * 0.8) * 0.17, d, 0.0, false, a)
		"nut":
			var a := p.round_(at, Vector2(r * 0.92, r * 0.80), c)
			p.round_(at + Vector2(-r, -r) * 0.3, Vector2(r, r) * 0.24, d, 0.0, false, a)
			var all := PackedVector2Array()
			for i in 7:
				all.append(at + Vector2(sin(i * 1.3) * r * 0.16, lerpf(-0.7, 0.7, i / 6.0) * r).rotated(0.35))
			p.ink(all)
		"nest":
			var a := p.round_(at, Vector2(r, r * 0.84), c)
			p.round_(at + Vector2(-0.2, -0.3) * r, Vector2(r * 0.5, r * 0.3), d, 0.0, false, a)
			p.bow(at + Vector2(0, r * 0.12), Vector2(r, r * 0.84) * 0.66, 0.1, 2.6, turn)
			p.bow(at + Vector2(0, -r * 0.05), Vector2(r, r * 0.84) * 0.62, 3.6, 5.9, turn)
			p.bow(at, Vector2(r, r * 0.84) * 0.26, 0.6, 4.2, turn)
		"pods":
			for k: Array in [[-0.45, -0.3, 0.5], [0.4, -0.15, -0.5], [-0.05, 0.55, 0.1]]:
				p.round_(at + Vector2(k[0], k[1]) * r, Vector2(r * 0.52, r * 0.30), c if k[1] < 0.0 else d, k[2])
		"patty":
			var a := p.round_(at, Vector2(r, r * 0.70), c)
			p.round_(at + Vector2(-0.25, -0.22) * r, Vector2(r * 0.42, r * 0.22), d, -0.2, false, a)
			for i in 4:
				p.dot(at + Vector2(p.rng.randf_range(-0.6, 0.6), p.rng.randf_range(0.05, 0.42)) * r)
		"cheese":                                            # a slice off the block, lying there
			p.shape([at + Vector2(-0.95, 0.10) * r, at + Vector2(0.25, 0.62) * r, at + Vector2(0.25, 0.92) * r, at + Vector2(-0.95, 0.40) * r], c.darkened(0.16))
			p.shape([at + Vector2(-0.95, 0.10) * r, at + Vector2(-0.10, -0.62) * r, at + Vector2(1.0, -0.10) * r, at + Vector2(0.25, 0.62) * r], c)
			p.shape([at + Vector2(0.25, 0.62) * r, at + Vector2(1.0, -0.10) * r, at + Vector2(1.0, 0.20) * r, at + Vector2(0.25, 0.92) * r], c.darkened(0.08))
		"olives":
			for i in 2:
				var q := at + Vector2(lerpf(-0.42, 0.48, i), lerpf(0.28, -0.24, i)) * r
				var a := p.round_(q, Vector2(r * 0.52, r * 0.44), c, 0.4)
				p.round_(q + Vector2(-0.12, -0.12) * r, Vector2(r, r) * 0.17, d, 0.0, false, a)
		"sticks":
			for k: float in [-0.34, 0.34]:
				p.roll(at + Vector2(-0.8, k + 0.12) * r, at + Vector2(0.8, k - 0.12) * r, r * 0.26, c if k < 0.0 else d)


static func _part(p: Page, n: int, a: Vector2, b: Vector2, r: float, c: Color) -> void:
	for y in range(maxi(0, floori(minf(a.y, b.y) - r)), mini(p.h, ceili(maxf(a.y, b.y) + r) + 1)):
		for x in range(maxi(0, floori(minf(a.x, b.x) - r)), mini(p.w, ceili(maxf(a.x, b.x) + r) + 1)):
			var q := Vector2(x + 0.5, y + 0.5)
			if Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q) <= maxf(r, 0.55):
				p.area[y * p.w + x] = n
				p.paint[y * p.w + x] = c


static func draw_food(kind: String) -> Image:
	var p := Page.new(FOOD, FOOD, hash(kind))
	var l := look_of(kind)
	_piece(p, kind, Vector2(FOOD, FOOD) * 0.5 - Vector2(0.5, 0.5), 5.4, {"mushroom": 0.0, "trumpet": 0.0, "arcs": 0.0, "leaf": -0.6, "sprig": -0.9, "rib": -0.7, "bone": -0.6, "fish": 0.0, "dice": 0.0, "pod": -0.4}.get(l[0], 0.15))
	return p.picture(0)


# ------------------------------------------------------------ the dish

static func draw(d: Dictionary) -> Image:
	var foods := Meal.foods(d)
	var p := Page.new(W, H, hash(Meal.key(d)))
	var c := _pigment(d.get("colour", CLAY))
	match d.get("what", "soup"):
		"tea", "drink": _glass(p, d, c)
		"bread": _bread(p, d, c, foods)
		"noodles": _noodles(p, d, c, foods)
		"rice": _rice(p, d, c, foods)
		"dolma": _dolma(p, d, foods)
		"kebab": _kebab(p, d, c, foods)
		"fried": _pan(p, d, c, foods)
		"masgouf", "carp": _fish(p, d, c, foods)
		"burger": _pile(p, d, c, foods)
		"shawarma", "wrap": _rolled(p, d, c, foods)
		"roast":
			if foods and (Larder.SAME.get(foods[0], foods[0]) in Judge.GROUPS.meat or foods[0] in Judge.GROUPS.meat) and not SHAPED.has(d.get("form", "")):
				_roast(p, d, c, foods)
			else:                                            # aubergines under cheese, buns: no joint of meat
				_plate(p, d, c, foods)
		"grilled", "steak", "ribs", "barbecue": _board(p, d, c, foods)
		"pizza": _pizza(p, d, c, foods)
		"cold", "warm", "boiled", "steamed":
			if "soup" in d.get("also", []) and d.get("solid", 1.0) < 0.5:
				_soup(p, d, c, foods)
			else:
				_plate(p, d, c, foods)
		_: _soup(p, d, c, foods)
	return p.picture()


## what stands in a pot by the fire is darker than what one paints with
static func _pigment(c: Color) -> Color:
	var k := clampf(0.62 / maxf(c.v, 0.05), 1.0, 1.7)
	return Color.from_hsv(c.h, clampf(c.s * 0.94, 0.0, 0.82), clampf(c.v * k, 0.16, 0.93))


## pieces on a round place, none on top of another; the most of what there is the most of
static func _scatter(p: Page, foods: PackedStringArray, d: Dictionary, mid: Vector2, wide: Vector2, r: float, most := 9, least := 1) -> void:
	var solid := []
	for k in foods:
		if look_of(k)[0] not in FLAT:
			solid.append(k)
	var list := []
	for i in solid.size():
		var share: float = d.kinds.get(solid[i], 0.05)
		for n in clampi(roundi(share * 9.0), 1, 4 if solid.size() > 1 else 7):
			list.append([n + i * 0.1, solid[i]])                 # first one of each, then the second ...
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	while list and list.size() < least:
		list.append(list[list.size() % solid.size()])
	var spots: Array[Vector2] = []
	var n_ := mini(list.size(), most)
	var spread := 1.0 if n_ > 4 else 0.72                    # a few of them stay near the middle
	for i in mini(list.size(), most):
		var best := Vector2.ZERO
		var room := -1.0
		for t in 24:
			var q := Vector2.from_angle(p.rng.randf() * TAU) * sqrt(p.rng.randf()) * spread
			var free := 9.0
			for s in spots:
				free = minf(free, ((q - s) * wide).length() / (r * 2.1))
			if free > room:
				room = free
				best = q
		spots.append(best)
	var order := range(spots.size())
	order.sort_custom(func(a: int, b: int) -> bool: return spots[a].y < spots[b].y)      # the nearer ones over the farther ones
	for i: int in order:
		_piece(p, list[i][1], mid + spots[i] * (wide - Vector2(r, r) * 0.9), r, p.rng.randf_range(-0.7, 0.7))


## ------ what somebody made with their hands lies there as what it is: nobody sees the meat in a dumpling
const SHAPED := {"dumpling": 5, "filled pastry": 5, "filled roll": 4, "roll": 4, "piece of dough": 5, "bun": 3, "stuffed bun": 3, "ball": 6, "meatball": 5, "patty": 3, "pancake": 1, "flatbread": 1, "omelette": 1, "custard": 1, "cake": 1, "loaf": 1}
const DOUGHY := ["dumpling", "filled pastry", "filled roll", "piece of dough", "bun", "stuffed bun"]


static func _lone(d: Dictionary) -> bool:
	return SHAPED.get(d.get("form", ""), 0) == 1


## gives back what else lies there, for _scatter()
static func _shaped(p: Page, d: Dictionary, foods: PackedStringArray, mid: Vector2, wide: Vector2, r: float) -> PackedStringArray:
	var form: String = d.get("form", "")
	if not SHAPED.has(form):
		return foods
	var dry: bool = d.get("how", "") in ["pan", "oven", "coals", "grill", "fireside", "spit", "stick"]
	var c := Color(0.87, 0.64, 0.32) if dry else Color(0.94, 0.87, 0.71)
	var rest := PackedStringArray()
	var main := ""
	for k in foods:
		if k in ["flour", "dough", "bread"] or k.begins_with("egg") or k == "fried_egg":
			continue
		if main == "":
			main = k
		if d.get("what", "") in ["rice", "noodles"] and k not in Judge.GROUPS.meat or form == "omelette":
			rest.append(k)
	if form in ["meatball", "patty", "ball", "roll", "loaf", "cake"] and main:
		c = look_of(main)[1]
		if dry and c.v > 0.7:
			c = c.lerp(Color(0.72, 0.44, 0.20), 0.45)
	elif form == "omelette" or form == "custard":
		c = Color(0.95, 0.78, 0.32)
	var n: int = SHAPED[form]
	if n == 1:
		var q := Vector2(minf(wide.x, 21.0), minf(wide.y, 10.5))
		match form:
			"pancake":
				for i in 3:
					var a := p.round_(mid + Vector2([0.0, 1.5, -1.0][i], 2.5 - i * 2.6), q, c.darkened(0.10 - 0.05 * i))
					p.round_(mid + Vector2([0.0, 1.5, -1.0][i], 2.5 - i * 2.6), q * 0.72, c.lightened(0.12), 0.0, false, a)
			"omelette":
				var a := p.fill(Rect2(mid - q * 1.2, q * 2.4), func(v: Vector2) -> bool: return ((v - mid) / q).length() <= 1.0 and v.y > mid.y - q.y * 0.35 + (v.x - mid.x) * 0.12, c)
				p.round_(mid + Vector2(-4, 2), q * Vector2(0.45, 0.24), c.lightened(0.22), 0.1, false, a)
			_:
				var a := p.round_(mid, q, c)
				p.round_(mid + Vector2(-5, -3), q * Vector2(0.42, 0.26), c.lightened(0.24), -0.15, false, a)
				if form != "custard":
					for k: float in [-9.0, 0.0, 9.0]:
						p.bow(mid + Vector2(k, 0.5), Vector2(2.4, q.y * 0.62), -1.1, 1.1)
		return rest
	var spots: Array[Vector2] = []
	for i in n:
		var t := p.rng.randf_range(-0.25, 0.25) + i * 2.39996 - 2.0
		spots.append(Vector2.from_angle(t) * sqrt((i + 0.15) / n) * 0.92)
	spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
	for s in spots:
		_form(p, form, mid + s * (wide - Vector2(r, r * 0.7) * 0.8), r, c, p.rng.randf_range(-0.35, 0.35))
	return rest


static func _form(p: Page, form: String, at: Vector2, r: float, c: Color, turn: float) -> void:
	match form:
		"dumpling", "filled pastry":                         # a half moon, with the folds along its edge
			var a := p.fill(Rect2(at - Vector2(r, r) * 1.2, Vector2(r, r) * 2.4), func(q: Vector2) -> bool:
				var v := (q - at).rotated(-turn) / r
				return Vector2(v.x, (v.y - 0.45) / 1.25).length() <= 1.0 and v.y < 0.45 + 0.10 * (1.0 - v.x * v.x), c)
			p.round_(at + Vector2(-0.15, 0.10).rotated(turn) * r, Vector2(r * 0.52, r * 0.26), c.lightened(0.18), turn, false, a)
			for i in 5:
				var t := lerpf(-2.55, -0.59, i / 4.0)
				var edge := at + (Vector2(0.0, 0.45) + Vector2(cos(t), sin(t) * 1.25)).rotated(turn) * r
				p.ink([edge, edge.lerp(at + Vector2(0.0, 0.3).rotated(turn) * r, 0.30)])
		"bun", "stuffed bun":
			var a := p.fill(Rect2(at - Vector2(r, r) * 1.3, Vector2(r, r) * 2.6), func(q: Vector2) -> bool:
				var v := (q - at) / (r * 1.15)
				return v.length() <= 1.0 and v.y < 0.55, c)
			p.round_(at + Vector2(-0.30, -0.35) * r, Vector2(r * 0.5, r * 0.3), c.lightened(0.20), -0.3, false, a)
			for k: float in [-0.9, 0.0, 0.9]:                # the folds meet at the top
				p.ink([at + Vector2(k * 0.16, -0.72) * r, at + Vector2(k * 0.50, -0.34) * r])
		"filled roll", "roll":
			var way := Vector2.from_angle(turn) * r
			var a := p.roll(at - way * 0.85, at + way * 0.85, r * 0.42, c)
			p.roll(at - way * 0.6 - Vector2(0, r * 0.16), at + way * 0.4 - Vector2(0, r * 0.16), r * 0.12, c.lightened(0.22), false, a)
		"patty":
			p.round_(at + Vector2(0, r * 0.16), Vector2(r, r * 0.66), c.darkened(0.18))
			p.round_(at, Vector2(r, r * 0.60), c)
		_:                                                   # a ball
			var q := Vector2(r, r * 0.92) * (0.72 if form != "piece of dough" else 0.86)
			var a := p.round_(at, q, c)
			p.round_(at - q * 0.32, q * 0.34, c.lightened(0.26), 0.0, false, a)


## spices and what was poured in: specks and streaks on what is already there
static func _streaks(p: Page, foods: PackedStringArray, on: int, mid: Vector2, wide: Vector2) -> void:
	for k in foods:
		var l := look_of(k)
		match l[0]:
			"poured":
				var turn := p.rng.randf() * TAU
				for i in 70:
					var t := i / 69.0
					var q := mid + Vector2.from_angle(turn + t * 5.2) * wide * lerpf(0.18, 0.74, t)
					p.round_(q, Vector2(1.5, 1.0) * lerpf(1.0, 0.6, t), l[2] if l[1].v > 0.7 else l[1], 0.0, false, on)
			"heap", "grains":
				for i in 14 if l[0] == "heap" else 34:
					var q := mid + Vector2.from_angle(p.rng.randf() * TAU) * sqrt(p.rng.randf()) * wide * 0.9
					p.round_(q, Vector2(1.0, 0.8), l[1] if i % 3 else l[1].darkened(0.3), 0.0, false, on)


static func _steam(p: Page, x: float, y: float) -> void:
	for k: float in [-9.0, 1.0, 10.0]:
		var all := PackedVector2Array()
		var high := p.rng.randf_range(8.0, 11.0)
		for i in 9:
			all.append(Vector2(x + k + sin(i * 0.72 + k) * 1.4, y - i / 8.0 * high))
		p.ink(all)


## short strokes on the shaded side
static func _hatch(p: Page, points: Array, long: Vector2) -> void:
	for q: Vector2 in points:
		p.ink([q, q + long])


static func _shadow(p: Page, mid: Vector2, wide: Vector2) -> void:
	p.fill(Rect2(mid - wide, wide * 2.0), func(q: Vector2) -> bool: return p.area[int(q.y) * p.w + int(q.x)] == 0 and ((q - mid) / wide).length() <= 1.0, Color(0.52, 0.42, 0.34, 1.0), false)
	for y in range(int(mid.y - wide.y), mini(p.h, int(mid.y + wide.y) + 1)):       # loose strokes, no line round it
		for x in range(maxi(0, int(mid.x - wide.x)), mini(p.w, int(mid.x + wide.x) + 1)):
			if p.area[y * p.w + x] == 0 and ((Vector2(x, y) - mid) / wide).length() <= 1.0 and y % 2 == 0 and p.rng.randf() < 0.7:
				p.line[y * p.w + x] = 1


static func _soup(p: Page, d: Dictionary, c: Color, foods: PackedStringArray) -> void:
	var m := Vector2(37, 29)
	var wide := Vector2(32, 15.5)
	p.shape([m + Vector2(-32, 0), m + Vector2(-29, 11), m + Vector2(-20, 21), m + Vector2(-10, 25), m + Vector2(10, 25), m + Vector2(20, 21), m + Vector2(29, 11), m + Vector2(32, 0)], CLAY)
	p.roll(m + Vector2(-9, 26), m + Vector2(9, 26), 1.4, CLAY.darkened(0.15))
	p.round_(m, wide, CLAY.lightened(0.18))
	var top := p.round_(m + Vector2(0, 0.8), wide - Vector2(3.0, 2.4), c)
	p.round_(m + Vector2(-9, -5), Vector2(11, 3.4), c.lightened(0.16), -0.12, false, top)                      # the light on it
	if d.get("thick", 0.0) > 0.45:                                                                             # it holds the marks of the spoon
		p.bow(m + Vector2(3, 2), Vector2(18, 7), 0.4, 2.6)
		p.bow(m + Vector2(3, 1), Vector2(11, 4), 0.2, 2.2)
	_streaks(p, foods, top, m, wide - Vector2(5, 4))
	_scatter(p, _shaped(p, d, foods, m + Vector2(0, 1), wide - Vector2(4, 3), 5.4), d, m + Vector2(0, 1), wide - Vector2(5, 3), 4.6, 9, 5)      # two in a round soup look like a snout from afar, three like a face
	_hatch(p, [m + Vector2(24, 9), m + Vector2(21, 12), m + Vector2(18, 15), m + Vector2(14.5, 17.5)], Vector2(3.0, 3.0))
	_shadow(p, m + Vector2(6, 25), Vector2(28, 3.5))
	if d.get("heat", 60.0) > 35.0:
		_steam(p, m.x, 11.0)


static func _glass(p: Page, d: Dictionary, c: Color) -> void:
	var x := 38.0
	p.round_(Vector2(x, 47), Vector2(23, 6.5), Color(0.90, 0.86, 0.78))                                        # the saucer
	p.round_(Vector2(x, 46), Vector2(15, 3.6), Color(0.96, 0.93, 0.87))
	var half := func(y: float) -> float:                                                                         # narrow at the waist, like all of them
		var t := (y - 12.0) / 34.0
		return 9.5 - 4.2 * exp(-pow((t - 0.42) / 0.20, 2.0)) + 1.6 * exp(-pow((t - 0.76) / 0.16, 2.0)) - 3.0 * smoothstep(0.86, 1.0, t)
	p.fill(Rect2(x - 13, 12, 26, 34), func(q: Vector2) -> bool: return q.y > 12.0 and q.y < 46.0 and absf(q.x - x) < half.call(q.y), Color(0.88, 0.90, 0.88))
	var milk: float = d.get("cloud", 0.0)
	var tea := p.fill(Rect2(x - 13, 17, 26, 28), func(q: Vector2) -> bool: return q.y > 17.0 and q.y < 44.0 and absf(q.x - x) < half.call(q.y) - 1.4, c.lightened(milk * 0.2))
	p.roll(Vector2(x - 5, 21), Vector2(x - 2.8, 27), 0.9, c.lightened(0.45), false, tea)
	p.roll(Vector2(x - 5.5, 36), Vector2(x - 4.5, 41), 0.9, c.lightened(0.35), false, tea)
	p.round_(Vector2(x, 12.5), Vector2(9.4, 2.4), Color(0.93, 0.94, 0.92))
	p.roll(Vector2(53, 42), Vector2(66, 34), 1.0, Color(0.78, 0.74, 0.66))                                     # and the small spoon beside it
	p.round_(Vector2(51, 43.5), Vector2(3.6, 2.2), Color(0.78, 0.74, 0.66), -0.5)
	var n := 0
	for k in Meal.foods(d):
		if k != "tea" and n < 2:
			_piece(p, k, Vector2(9 + n * 5, 48 - n * 9), 4.0, -0.3)
			n += 1
	_shadow(p, Vector2(x + 4, 53), Vector2(22, 2.5))
	if d.get("heat", 60.0) > 35.0:
		_steam(p, x, 10.5)


static func _bread(p: Page, d: Dictionary, c: Color, foods: PackedStringArray) -> void:
	var m := Vector2(37, 32)
	var flat: bool = d.get("biggest", 0.0) > 0.0 and d.get("shape", "") == "flat" or d.get("how", "") in ["saj", "tannour", "wall"]
	if flat:
		var a := p.round_(m, Vector2(31, 17), c.lightened(0.15))
		for i in 13:
			p.round_(m + Vector2.from_angle(p.rng.randf() * TAU) * sqrt(p.rng.randf()) * Vector2(27, 13.5), Vector2(p.rng.randf_range(1.4, 3.6), p.rng.randf_range(0.9, 2.0)), c.darkened(0.32), 0.0, false, a)
		p.bow(m + Vector2(0, 2.5), Vector2(31, 17), 0.35, PI - 0.35)
	else:
		var a := p.fill(Rect2(4, 10, 66, 40), func(q: Vector2) -> bool:
			var v := (q - m) / Vector2(31, 18)
			return (Vector2(v.x, v.y + 0.12) if v.y < 0.3 else Vector2(v.x, v.y * 1.5 - 0.02)).length() <= 1.0, c)
		p.round_(m + Vector2(-7, -9), Vector2(16, 5), c.lightened(0.25), -0.2, false, a)
		for k: float in [-13.0, 0.0, 13.0]:                                                                    # three cuts side by side
			p.roll(m + Vector2(k - 3, -5), m + Vector2(k + 4, 5), 1.7, Color(0.94, 0.82, 0.58))
	_streaks(p, foods, p.area[int(m.y - 8) * p.w + int(m.x + 20)], m, Vector2(26, 12))
	var extra := PackedStringArray()
	for k in foods:
		if k not in ["bread", "flatbread", "flour", "dough"]:
			extra.append(k)
	_scatter(p, extra, d, m + Vector2(0, -1), Vector2(24, 12), 3.8, 6)
	_shadow(p, m + Vector2(5, 16), Vector2(30, 4.0))
	_steam(p, m.x, 11.0)


## a flat dish that everything else lies on. Gives back the area inside
static func _dish(p: Page, m: Vector2, wide: Vector2, c := Color(0.85, 0.76, 0.62)) -> int:
	p.round_(m + Vector2(0, 2.6), wide, c.darkened(0.18))
	p.round_(m, wide, c)
	var a := p.round_(m + Vector2(0, -0.4), wide * Vector2(0.80, 0.74), c.lightened(0.14))
	_shadow(p, m + Vector2(6, wide.y + 2.0), Vector2(wide.x * 0.92, 4.0))
	return a


static func _plate(p: Page, d: Dictionary, c: Color, foods: PackedStringArray) -> void:
	var m := Vector2(37, 33)
	var a := _dish(p, m, Vector2(33, 18))
	var soft: bool = d.get("thick", 0.0) > 0.0 or foods.size() and look_of(foods[0])[0] == "poured"
	if soft:                                                                                                    # hummus and its relatives, with the mark of the spoon
		a = p.round_(m + Vector2(0, -1), Vector2(24, 12), c)
		p.bow(m + Vector2(1, -1), Vector2(16, 7.5), 0.2, 4.4)
		p.bow(m + Vector2(1, -1), Vector2(8, 3.6), 0.6, 4.0)
	var big := _lone(d)
	if not big:
		_streaks(p, foods, a, m + Vector2(0, -1), Vector2(22, 10))
	var rest := _shaped(p, d, foods, m + Vector2(0, -2), Vector2(24, 11.5), 7.0)
	_scatter(p, rest, d, m + Vector2(0, -2), Vector2(24, 11.5), 5.0, 11)
	if big:
		_streaks(p, foods, p.next, m + Vector2(0, -3), Vector2(17, 7))
	if d.get("what", "") != "cold" and d.get("heat", 0.0) > 35.0:
		_steam(p, m.x, 12.0)


static func _noodles(p: Page, d: Dictionary, c: Color, foods: PackedStringArray) -> void:
	var m := Vector2(37, 34)
	_dish(p, m, Vector2(33, 17), CLAY.lightened(0.12))
	var strand := (Color(0.93, 0.80, 0.50) if "rice_noodles" not in foods else Color(0.93, 0.92, 0.86)).lerp(c, 0.45)
	for i in 15:                                                                                                # a nest of them, each one drawn for itself
		var t := i / 14.0
		var at := m + Vector2(p.rng.randf_range(-4, 4), lerpf(2.0, -9.0, t))
		var wide := Vector2(lerpf(23.0, 8.0, t), lerpf(9.0, 4.0, t))
		var from := p.rng.randf() * TAU
		var n := p.next + 1
		p.next = n
		var long := p.rng.randf_range(2.2, 3.6)
		for k in 14:
			_part(p, n, at + Vector2.from_angle(from + long * k / 14.0) * wide, at + Vector2.from_angle(from + long * (k + 1) / 14.0) * wide, 1.25, strand.darkened(0.10 * (i % 3)))
	var rest := PackedStringArray()
	for k in foods:
		if k not in ["noodles", "rice_noodles", "flour", "dough"]:
			rest.append(k)
	_scatter(p, _shaped(p, d, rest, m + Vector2(0, -7), Vector2(18, 7), 5.0), d, m + Vector2(0, -7), Vector2(17, 7), 4.0, 6)
	if d.get("heat", 60.0) > 35.0:
		_steam(p, m.x, 12.0)


static func _rice(p: Page, d: Dictionary, c: Color, foods: PackedStringArray) -> void:
	var m := Vector2(37, 37)
	_dish(p, m, Vector2(33, 15))
	var white := Color(0.94, 0.90, 0.78).lerp(c, 0.5)
	var a := p.fill(Rect2(8, 10, 60, 40), func(q: Vector2) -> bool:
		var v := q - m
		return v.y < 5.0 * sqrt(maxf(0.0, 1.0 - pow(v.x / 26.0, 2.0))) and v.y > -21.0 * pow(maxf(0.0, cos(v.x / 26.0 * PI * 0.5)), 0.8), white)
	for i in 60:
		var q := m + Vector2(p.rng.randf_range(-24, 24), p.rng.randf_range(-20, 4))
		p.round_(q, Vector2(1.5, 0.8), white.lightened(0.35) if i % 3 else white.darkened(0.25), p.rng.randf() * PI, false, a)
	_streaks(p, foods, a, m + Vector2(0, -8), Vector2(18, 9))
	var rest := PackedStringArray()
	for k in foods:
		if k != "rice":
			rest.append(k)
	_scatter(p, _shaped(p, d, rest, m + Vector2(0, -9), Vector2(18, 9), 5.2), d, m + Vector2(0, -9), Vector2(17, 9), 4.4, 7)
	if d.get("heat", 60.0) > 35.0:
		_steam(p, m.x, 12.0)


static func _dolma(p: Page, d: Dictionary, foods: PackedStringArray) -> void:
	var m := Vector2(37, 38)
	_dish(p, m, Vector2(33, 15))
	var skins := []
	for k in foods:
		if k in ["vine_leaf", "onion", "pepper", "zucchini", "aubergine", "tomato"]:
			skins.append(look_of(k)[1])
	if skins.is_empty():
		skins = [Color(0.40, 0.46, 0.18)]
	for row: Array in [[4, 0.0], [3, -8.0], [2, -16.0]]:                                                       # stacked, all lying the same way
		for i: int in row[0]:
			var at := m + Vector2((i - (row[0] - 1) * 0.5) * 13.5, row[1])
			var c: Color = skins[(i + int(row[0])) % skins.size()]
			var a := p.roll(at + Vector2(-2.5, 1.8), at + Vector2(2.5, -1.8), 4.6, c)
			p.round_(at + Vector2(-1.5, -2.0), Vector2(3.2, 1.0), c.lightened(0.28), -0.5, false, a)
			p.bow(at + Vector2(3.6, -2.4), Vector2(2.0, 2.4), 0.0, 4.2)
	_steam(p, m.x, 12.0)


static func _kebab(p: Page, d: Dictionary, c: Color, foods: PackedStringArray) -> void:
	var list := PackedStringArray()
	for k in foods:
		if look_of(k)[0] not in FLAT:
			list.append(k)
	var minced: bool = d.get("minced", false) or list.size() == 1
	for s in 3:                                                                                                 # side by side, never across
		var a := Vector2(5, 20 + s * 13)
		var b := Vector2(71, 12 + s * 13)
		var way := (b - a).normalized()
		p.roll(a, b, 0.8, IRON.lightened(0.3))
		if minced:
			var n := p.next + 1
			p.next = n
			for i in 7:
				var q := a + way * (15.0 + i * 5.6)
				_part(p, n, q, q + way * 4.0, 4.0 + 0.7 * (i % 2), c)
			for i in 6:
				var q := a + way * (18.0 + i * 5.6)
				p.bow(q, Vector2(1.6, 4.2), -PI / 2, PI / 2, way.angle())
			p.roll(a + way * 16.0 + Vector2(0, -1.8), a + way * 40.0 + Vector2(0, -1.8), 0.9, c.lightened(0.25), false, n)
		else:
			for i in 5:
				_piece(p, list[(i + s) % list.size()], a + way * (15.0 + i * 9.6), 4.7, way.angle())
	for i in 9:                                                                                                 # charred where the coals reached it
		p.dot(Vector2(p.rng.randf_range(18, 56), p.rng.randf_range(16, 48)))


static func _pan(p: Page, d: Dictionary, c: Color, foods: PackedStringArray) -> void:
	var m := Vector2(30, 32)
	p.roll(m + Vector2(24, -5), m + Vector2(43, -13), 2.0, WOOD)
	p.round_(m + Vector2(0, 3.5), Vector2(27, 17), IRON.darkened(0.1))
	p.round_(m, Vector2(27, 17), IRON.lightened(0.10))
	var a := p.round_(m + Vector2(0, 1), Vector2(23.5, 13.8), IRON.lerp(c, 0.35))
	var big := _lone(d)
	if not big:
		_streaks(p, foods, a, m, Vector2(20, 11))
	_scatter(p, _shaped(p, d, foods, m + Vector2(0, 0.5), Vector2(21, 11.5), 6.6), d, m + Vector2(0, 0.5), Vector2(21, 11.5), 5.0, 10)
	if big:
		_streaks(p, foods, p.next, m + Vector2(0, -1), Vector2(15, 7))
	_shadow(p, m + Vector2(4, 20), Vector2(24, 3.5))
	_steam(p, m.x, 12.0)


static func _fish(p: Page, d: Dictionary, c: Color, foods: PackedStringArray) -> void:
	var m := Vector2(36, 31)
	p.shape([Vector2(3, 47), Vector2(8, 14), Vector2(67, 14), Vector2(73, 47)], WOOD.lightened(0.15))            # a board under it
	p.bow(Vector2(34, 18), Vector2(28, 2), PI + 0.4, TAU - 0.4)
	p.bow(Vector2(42, 45), Vector2(26, 2), 0.4, PI - 0.4)
	var flesh := c.lightened(0.12)
	var a := p.fill(Rect2(6, 14, 66, 36), func(q: Vector2) -> bool:                                             # opened along the back, both halves flat
		var v := (q - m) / Vector2(27, 14.5)
		return pow(absf(v.x), 2.4) + pow(absf(v.y), 2.2) <= 1.0 or v.x > 0.86 and v.x < 1.25 and absf(v.y) < (v.x - 0.6) * 0.85, flesh)
	p.fill(Rect2(6, 14, 66, 36), func(q: Vector2) -> bool:
		var v := (q - m) / Vector2(27, 14.5)
		return pow(absf(v.x), 2.4) + pow(absf(v.y), 2.2) > 0.72, c.darkened(0.30), false, a)
	for s: float in [-1.0, 1.0]:                                                                                # flakes, leaning away from the middle
		for i in 6:
			var x := m.x - 19.0 + i * 7.4
			p.bow(Vector2(x, m.y + s * 6.0), Vector2(2.6, 5.0), -PI / 2, PI / 2)
	_streaks(p, foods, a, m, Vector2(20, 9))
	var rest := PackedStringArray()
	for k in foods:
		if k != "carp":
			rest.append(k)
	_scatter(p, rest, d, m, Vector2(19, 8), 4.2, 5)
	_steam(p, m.x, 11.0)


static func _roast(p: Page, d: Dictionary, c: Color, foods: PackedStringArray) -> void:
	var m := Vector2(37, 37)
	_dish(p, m, Vector2(33, 15), WOOD.lightened(0.2))
	if "chicken" in foods or "turkey" in foods or "quail" in foods:
		var a := p.round_(m + Vector2(-3, -8), Vector2(20, 13), c)
		p.round_(m + Vector2(-9, -14), Vector2(9, 4), c.lightened(0.28), -0.4, false, a)
		p.roll(m + Vector2(22, -12), m + Vector2(28, -17), 1.4, Color(0.93, 0.88, 0.76))
		p.round_(m + Vector2(29, -18), Vector2(2.2, 2.2), Color(0.93, 0.88, 0.76))
		p.round_(m + Vector2(14, -6), Vector2(11, 7.0), c.darkened(0.06), -0.55)
		p.round_(m + Vector2(-5, -5), Vector2(8, 4.4), c.darkened(0.10), 0.35)                                  # a wing
	else:
		var a := p.fill(Rect2(8, 10, 58, 40), func(q: Vector2) -> bool:
			var v := (q - m - Vector2(0, -8)) / Vector2(24, 12)
			return v.length() <= 1.0 + 0.05 * sin(v.angle() * 7.0), c)
		p.round_(m + Vector2(-7, -14), Vector2(11, 3.6), c.lightened(0.26), -0.2, false, a)
		for i in 4:
			p.bow(m + Vector2(-13 + i * 9.0, -7), Vector2(2.4, 9.0), -1.2, 1.2)
	var rest := PackedStringArray()
	for k in foods:
		if k not in Judge.GROUPS.meat:
			rest.append(k)
	_streaks(p, foods, p.area[int(m.y - 8) * p.w + int(m.x)], m + Vector2(0, -8), Vector2(18, 9))
	for i in mini(rest.size() * 2, 6):
		if look_of(rest[i % rest.size()])[0] not in FLAT:
			var t := lerpf(0.35, PI - 0.35, (i + 0.5) / mini(rest.size() * 2, 6))
			_piece(p, rest[i % rest.size()], m + Vector2(cos(t) * 26.0, sin(t) * 9.0), 4.2, t)
	_steam(p, m.x, 11.0)


## a round board with a handle, and on it what came off the grill, with the stripes of its bars
static func _board(p: Page, d: Dictionary, c: Color, foods: PackedStringArray) -> void:
	var m := Vector2(33, 34)
	var wood := WOOD.lightened(0.22)
	p.roll(m + Vector2(27, -7), m + Vector2(39, -13), 3.4, wood.darkened(0.08))
	p.round_(m + Vector2(0, 2.8), Vector2(31, 17), wood.darkened(0.25))
	var top := p.round_(m, Vector2(31, 17), wood)
	for i in 3:
		p.bow(m + Vector2(0, -1 + i), Vector2(27 - i * 7, 13.5 - i * 3.5), 0.5 + i * 0.3, 2.2, 0.0)
	var meat := PackedStringArray()
	var rest := PackedStringArray()
	for k in foods:
		if k in Judge.GROUPS.meat:
			meat.append(k)
		elif look_of(k)[0] not in FLAT:
			rest.append(k)
	var what: String = d.get("what", "grilled")
	if meat and what != "barbecue":                                                                             # the meat has its own colour, not that of all of it together
		c = c.lerp(_pigment(look_of(meat[0])[1]), 0.85 if rest else 0.0)
	var beside := 3 if rest.size() == 1 else mini(rest.size() * 2, 5)                                           # never two of the same side by side alone: they look at one
	for i in beside:                                                                                            # what lies beside it, along the far rim
		var t := lerpf(PI + 0.45, TAU - 0.45, (i + 0.5) / beside)
		_piece(p, rest[i % rest.size()], m + Vector2(cos(t) * 23.0, sin(t) * 10.5), 4.2, t)
	var dark := c.darkened(0.45)
	var on := top
	if what == "ribs":
		on = p.next + 1
		p.next = on
		for i in 6:                                                                                              # bones side by side, the meat between them
			var q := m + Vector2(-17.5 + i * 7.0, 3.0 - i * 1.1)
			p.roll(q + Vector2(3.0, -12.5), q + Vector2(2.4, -9.0), 1.5, Color(0.93, 0.88, 0.76))
		for i in 6:
			var q := m + Vector2(-17.5 + i * 7.0, 3.0 - i * 1.1)
			_part(p, on, q + Vector2(2.0, -8.0), q + Vector2(-2.2, 4.5), 4.6, c)
		for i in 5:
			var q := m + Vector2(-14.0 + i * 7.0, 2.4 - i * 1.1)
			p.ink([q + Vector2(1.8, -7.0), q + Vector2(0.2, -1.0), q + Vector2(-1.6, 4.6)])
	elif what == "barbecue" or meat.size() > 1:
		var others := PackedStringArray()
		for k in meat:
			if k not in ["lamb_ribs", "short_ribs"]:
				others.append(k)
		if others.size() < meat.size():                                                                          # a short rack at the left, the others lie against it
			on = p.next + 1
			p.next = on
			var r := _pigment(look_of("lamb_ribs")[1]).darkened(0.12)
			for i in 3:
				var q := m + Vector2(-17.5 + i * 6.6, 3.0 - i * 0.9)
				p.roll(q + Vector2(3.0, -12.5), q + Vector2(2.4, -9.0), 1.5, Color(0.93, 0.88, 0.76))
			for i in 3:
				var q := m + Vector2(-17.5 + i * 6.6, 3.0 - i * 0.9)
				_part(p, on, q + Vector2(2.0, -8.0), q + Vector2(-2.2, 4.5), 4.6, r)
			for i in 2:
				var q := m + Vector2(-14.2 + i * 6.6, 2.5 - i * 0.9)
				p.ink([q + Vector2(1.8, -7.0), q + Vector2(0.2, -1.0), q + Vector2(-1.6, 4.6)])
			for i in 3:
				_piece(p, others[i % others.size()], m + [Vector2(8, 5), Vector2(11, -6), Vector2(20, 1)][i], 7.4, i * 0.8)
		else:
			for i in 5:
				_piece(p, meat[i % meat.size()], m + [Vector2(-3, -8), Vector2(13, -5), Vector2(-17, -2), Vector2(-5, 4), Vector2(14, 5)][i], 8.2, i * 1.3)
	else:
		for s: Array in ([[Vector2(-1, -2), Vector2(18, 9.6), -0.18]] if what == "steak" else [[Vector2(-11, -2), Vector2(11, 7.4), 0.25], [Vector2(11, 1), Vector2(11.5, 7.4), -0.35]]):
			p.round_(m + s[0] + Vector2(0, 2.6), s[1], c.darkened(0.22), s[2])
			on = p.round_(m + s[0], s[1], c, s[2])
			p.round_(m + s[0] + Vector2(-0.3, -0.36) * s[1], Vector2(s[1].x * 0.34, 1.6), c.lightened(0.24), s[2], false, on)
			for i in 4:                                                                                          # all of them one way, as the bars run
				var x := lerpf(-0.62, 0.62, i / 3.0)
				var half := sqrt(1.0 - x * x) * 0.80
				var a: Vector2 = Vector2(x + 0.14, -half) * s[1]
				var b: Vector2 = Vector2(x - 0.14, half) * s[1]
				p.roll(m + s[0] + a.rotated(s[2]), m + s[0] + b.rotated(s[2]), 0.9, dark, false, on)
	_streaks(p, foods, on, m + Vector2(0, -1), Vector2(18, 8))
	_steam(p, m.x, 11.0)


## no cuts in it: they would go across each other
static func _pizza(p: Page, d: Dictionary, c: Color, foods: PackedStringArray) -> void:
	var m := Vector2(37, 32)
	var crust := Color(0.86, 0.64, 0.36)
	p.round_(m + Vector2(0, 2.5), Vector2(33, 20), crust.darkened(0.25))
	var rim := p.round_(m, Vector2(33, 20), crust)
	for i in 14:
		p.round_(m + Vector2.from_angle(i * TAU / 14.0 + 0.2) * Vector2(30, 18), Vector2(2.6, 1.6), crust.darkened(0.3) if i % 3 else crust.lightened(0.2), 0.0, false, rim)
	var a := p.fill(Rect2(4, 10, 66, 44), func(q: Vector2) -> bool:
		var v := (q - m) / Vector2(26.5, 15.0)
		return v.length() <= 1.0 + 0.04 * sin(v.angle() * 9.0), c)
	for i in 9:
		p.round_(m + Vector2.from_angle(p.rng.randf() * TAU) * sqrt(p.rng.randf()) * Vector2(21, 11), Vector2(p.rng.randf_range(2, 4.5), p.rng.randf_range(1.4, 2.6)), Color(0.96, 0.88, 0.66), 0.0, false, a)
	_streaks(p, foods, a, m, Vector2(22, 12))
	var rest := PackedStringArray()
	for k in foods:
		if k not in ["dough", "flour", "bread", "flatbread"]:
			rest.append(k)
	_scatter(p, rest, d, m, Vector2(23, 12), 4.4, 12)
	_steam(p, m.x, 10.0)


## Whatever somebody piled up, seen from the side: what is heavy below, what melts over it, what is light on top. Buns only if there were some
static func _pile(p: Page, d: Dictionary, c: Color, foods: PackedStringArray) -> void:
	const LOW := {patty = 0, lump = 0, rib = 0, fish = 0, cheese = 1, egg = 2, leaf = 4, sprig = 4, poured = 5}
	var m := 37.0
	var bun := Color(0.80, 0.54, 0.26)
	var buns := false
	var seeds := false
	var layers := []
	for k in foods:
		if k in ["bread", "flatbread", "dough", "flour"]:
			buns = true
		elif k == "sesame":
			seeds = true
		elif look_of(k)[0] not in ["heap", "grains"] and layers.size() < 5:
			layers.append(k)
	layers.sort_custom(func(a: String, b: String) -> bool:
		var x: int = LOW.get(look_of(a)[0], 3)
		var y: int = LOW.get(look_of(b)[0], 3)
		return x < y or x == y and a < b)
	if d.get("patties", 1) > 1 and "patty" in layers:       # one above the other, and what melts between them
		layers.insert(mini(2, layers.size()), "patty")
	_dish(p, Vector2(m, 49), Vector2(31, 6.5), WOOD.lightened(0.15))
	var y := 48.0
	if buns:
		p.fill(Rect2(m - 23, y - 7, 46, 9), func(q: Vector2) -> bool: return pow(absf((q.x - m) / 22.0), 5.0) + pow(absf((q.y - y + 3.0) / 4.0), 3.0) <= 1.0, bun)
		y -= 6.5
	var high := clampf((29.0 if buns else 34.0) / maxf(layers.size(), 1.0) - 1.0, 3.6, 6.4) if layers.size() > 3 else 6.0
	for k: String in layers:
		y -= _layer(p, k, Vector2(m, y), high)
	if buns:
		var tall := clampf(y - 11.0, 8.0, 15.0)
		var a := p.fill(Rect2(m - 24, y - tall - 1, 48, tall + 3), func(q: Vector2) -> bool:
			return q.y <= y + 0.5 and pow(absf((q.x - m) / 23.0), 2.6) + pow(absf((y + 0.5 - q.y) / tall), 2.2) <= 1.0, bun)
		p.round_(Vector2(m - 8, y - tall * 0.66), Vector2(9, tall * 0.17), bun.lightened(0.28), -0.14, false, a)
		if seeds:
			for i in 11:
				p.round_(Vector2(m - 15 + i * 3.0, y - tall * (0.42 + 0.30 * absf(sin(i * 2.1)))), Vector2(1.3, 0.8), Color(0.97, 0.91, 0.74), 0.5 * sin(i * 1.7), false, a)
	if d.get("heat", 60.0) > 35.0:
		_steam(p, m, maxf(10.0, y - (6.0 if layers and look_of(layers[-1])[0] not in LOW else 2.0)) if not buns else 10.0)


## one layer of a pile. `at`: the middle of its underside. Gives back how much higher the next one lies
static func _layer(p: Page, kind: String, at: Vector2, high: float) -> float:
	var l := look_of(kind)
	var c: Color = l[1]
	var light: Color = l[2]
	match l[0]:
		"patty", "lump", "rib", "fish", "slice", "round":
			var off := p.rng.randf() * TAU
			var a := p.fill(Rect2(at.x - 26, at.y - high - 1, 52, high + 3), func(q: Vector2) -> bool:           # it sticks out a bit, and never evenly
				return pow(absf((q.x - at.x) / (23.5 + 0.9 * sin(q.y * 1.3 + off))), 6.0) + pow(absf((q.y - at.y + high * 0.5) / (high * 0.5 + 0.5)), 3.0) <= 1.0, c)
			p.roll(at + Vector2(-17, -high * 0.72), at + Vector2(4, -high * 0.72), 0.9, light, false, a)
			for i in 7:
				p.dot(at + Vector2(p.rng.randf_range(-20, 20), -high * p.rng.randf_range(0.2, 0.5)))
			return high
		"cheese":
			p.fill(Rect2(at.x - 25, at.y - 3, 50, 11), func(q: Vector2) -> bool:                                  # its corners hang down over what is below
				var v := q - at
				var hang := maxf(maxf(5.5 - absf(v.x + 13.0) * 0.8, 7.0 - absf(v.x - 5.0) * 0.8), 4.0 - absf(v.x - 19.0) * 0.9)
				return absf(v.x) < 24.0 and v.y > -2.0 and v.y < maxf(0.6, hang), c)
			return 2.0
		"leaf", "sprig":
			var off := p.rng.randf() * TAU
			p.fill(Rect2(at.x - 27, at.y - 5, 54, 9), func(q: Vector2) -> bool:
				var v := q - at
				return absf(v.x) < 25.0 and v.y > -3.0 + 0.8 * sin(v.x * 0.5 + off) and v.y < 0.6 + 1.8 * sin(v.x * 0.85 + off), c)
			return 2.6
		"poured":
			p.fill(Rect2(at.x - 24, at.y - 3, 48, 12), func(q: Vector2) -> bool:
				var v := q - at
				var hang := maxf(maxf(6.0 - pow(v.x + 7.0, 2.0) * 0.9, 4.0 - pow(v.x - 13.0, 2.0) * 0.9), 3.0 - pow(v.x + 18.0, 2.0) * 0.8)
				return absf(v.x) < 22.0 and v.y > -1.8 and v.y < maxf(0.5, hang), c)
			return 1.6
		"egg":
			p.fill(Rect2(at.x - 26, at.y - 4, 52, 8), func(q: Vector2) -> bool:
				var v := q - at
				return absf(v.x) < 24.5 and v.y > -2.4 and v.y < 0.8 + 1.3 * sin(v.x * 0.42 + 1.0), c)
			p.round_(at + Vector2(3, -3.2), Vector2(7.5, 3.2), light)
			return 4.0
		"coin", "wedge", "half", "arcs", "pod", "sticks", "bow":                                                  # slices, seen from their edge
			for i in 3:
				var q := at + Vector2((i - 1) * 14.6, -1.7 - 0.5 * (i % 2))
				var a := p.roll(q - Vector2(5.6, 0), q + Vector2(5.6, 0), 1.9, c)
				p.roll(q - Vector2(4.0, 0.7), q + Vector2(3.0, 0.7), 0.6, light if l[0] != "pod" else c.lightened(0.3), false, a)
			return 3.8
	for i in 5:
		_piece(p, kind, at + Vector2((i - 2) * 9.0, -2.6), 3.4, p.rng.randf_range(-0.4, 0.4))
	return minf(high, 5.0)


## rolled up in flat bread, open at the upper end; without bread it is a heap of shavings
static func _rolled(p: Page, d: Dictionary, c: Color, foods: PackedStringArray) -> void:
	var bread := false
	var rest := PackedStringArray()
	for k in foods:
		if k in ["bread", "flatbread", "dough", "flour"]:
			bread = true
		else:
			rest.append(k)
	if not bread:
		var on := Vector2(37, 35)
		_dish(p, on, Vector2(33, 16))
		var row := 0
		for many: int in [5, 4, 3, 2]:                                                                           # all lying about the same way
			for i in many:
				var q := on + Vector2((i - (many - 1) * 0.5) * 9.6 + p.rng.randf_range(-1.2, 1.2), 1.0 - row * 4.6 + p.rng.randf_range(-0.8, 0.8))
				var way := Vector2.from_angle(p.rng.randf_range(-0.5, 0.05)) * p.rng.randf_range(3.6, 5.0)
				var a := p.roll(q - way, q + way, 2.9, c.darkened(0.10) if (i + row) % 2 else c)
				p.roll(q - way * 0.7 - Vector2(0, 1.1), q + way * 0.5 - Vector2(0, 1.1), 0.8, c.lightened(0.26), false, a)
			row += 1
		var beside := PackedStringArray()
		for k in rest:
			if look_of(k)[0] not in ["lump", "rib", "patty"]:
				beside.append(k)
		_scatter(p, beside, d, on + Vector2(0, 3), Vector2(26, 8), 4.0, 6)
		_steam(p, on.x, 11.0)
		return
	var low := Vector2(12, 43)
	var up := Vector2(52, 24)
	var way := (up - low).normalized()
	var side := way.rotated(PI / 2)
	var skin := Color(0.90, 0.74, 0.47)
	p.round_(up + way * 0.5, Vector2(4.6, 12.0), skin.darkened(0.30), way.angle())                                # its mouth, what is in it looks out
	var n := 0
	var solid := []
	for k in rest:
		if look_of(k)[0] not in FLAT:
			solid.append(k)
	if solid:
		for i in 5:
			var t := [-0.9, 0.9, -0.45, 0.45, 0.0][i] as float
			_piece(p, solid[n % solid.size()], up + side * t * 8.0 + way * (3.4 + 2.4 * (1.0 - absf(t))), 4.8, way.angle() + t * 0.5, "lump" if look_of(solid[n % solid.size()])[0] == "rib" else "")      # no bones in there
			n += 1
	var a := p.shape([low + side * 6.0 - way * 2.0, low - side * 6.0 - way * 2.0, low - side * 8.4 + way * 5.0, up - side * 12.0, up - side * 5.0 - way * 2.2, up + side * 4.0 - way * 2.4, up + side * 12.0, low + side * 8.4 + way * 5.0], skin)
	for i in 16:
		var t := p.rng.randf()
		p.round_(low + way * lerpf(2.0, 40.0, t) + side * p.rng.randf_range(-0.8, 0.8) * lerpf(7.0, 11.0, t), Vector2(p.rng.randf_range(1.2, 2.8), p.rng.randf_range(0.8, 1.7)), Color(0.64, 0.40, 0.20), way.angle(), false, a)
	p.ink([low - side * 3.0 + way * 1.0, low + side * 0.5 + way * 16.0, low + side * 3.4 + way * 30.0])              # where the bread ends
	for k in rest:
		if look_of(k)[0] == "poured":                                                                            # a sauce runs over the edge
			p.roll(up - side * 4.0 - way * 2.0, up - side * 3.0 - way * 9.0, 1.5, look_of(k)[1])
			break
	_shadow(p, Vector2(40, 51), Vector2(30, 3.5))
	if d.get("heat", 60.0) > 35.0:
		_steam(p, 26.0, 12.0)
