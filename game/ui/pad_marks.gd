class_name PadMarks
## The buttons of a controller, drawn. By what they do in the game, so nobody else has to know where that is:
##   PadMarks.draw(self, "throw", at)      right left throw turn away swap jump run menu orders show yes no rub gap
##   PadMarks.stick(self, at, 0, way)      0 the right one, 1 the left one, pushed that way
##   PadMarks.arrows(self, at, Vector2.LEFT)
## Nothing may look like a cross, so the four arrows are four heads with nothing between them, and where a maker has signs instead of letters on the
## round buttons (PadInput.kind "play") they are four dots, and the one that is meant is filled. No maker's own signs.

const CHALK := Marks.CHALK
const INK := Color(0.05, 0.035, 0.03)
const CARROT := Color(0.93, 0.55, 0.24)
const FONT := preload("res://assets/ui/chalk.ttf")
const WORDS := {
	box = {right = "RT", left = "LT", throw = "RB", turn = "LB", below = "A", beside = "B", near = "X", above = "Y"},
	nin = {right = "ZR", left = "ZL", throw = "R", turn = "L", below = "B", beside = "A", near = "Y", above = "X"},
	play = {right = "R2", left = "L2", throw = "R1", turn = "L1"},
}
const PLACES := {jump = "below", away = "beside", swap = "above", hand = "near", rub = "near", gap = "above"}
const SIDES := {below = Vector2.DOWN, beside = Vector2.RIGHT, near = Vector2.LEFT, above = Vector2.UP}


static func draw(on: CanvasItem, what: String, at: Vector2, down := false, slate := false) -> void:
	var words: Dictionary = WORDS[PadInput.kind]
	var place: String = PLACES.get(what, what)
	match what:
		"yes":
			place = "beside" if PadInput.kind == "nin" else "below"
		"no":
			place = "below" if PadInput.kind == "nin" else "beside"
	at = at.round()
	match place:
		"right", "left":
			_trigger(on, at, words[place], 1.0 if place == "right" else -1.0, down, slate)
		"throw", "turn":
			_pill(on, Rect2(at - Vector2(24, 14), Vector2(48, 28)), words[place], down, slate)
		"run":                                               # the left stick, pressed in
			stick(on, at, 1, Vector2.ZERO, down, slate)
			for ink: float in ([0.0] if slate else [3.5, 0.0]):
				on.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -24.0 + ink * 1.4), at + Vector2(-12.0 - ink * 1.5, -42.0 - ink), at + Vector2(12.0 + ink * 1.5, -42.0 - ink)]), INK if ink else CARROT)
		"show":                                              # the arrow down
			arrows(on, at, Vector2.DOWN)
		"menu", "orders":
			_disc(on, at, 17.0, down, slate)
			if place == "menu":
				for i in 3:
					on.draw_rect(Rect2(at + Vector2(-8, -7.5 + i * 6), Vector2(16, 3)), CHALK)
			else:
				for o: Vector2 in [Vector2(-8, -7), Vector2(-3, -3)]:
					on.draw_rect(Rect2(at + o, Vector2(11, 10)), INK)
					on.draw_rect(Rect2(at + o, Vector2(11, 10)), CHALK, false, 2.5)
		_:
			if words.has(place):
				_disc(on, at, 17.0, down, slate)
				on.draw_string(FONT, at + Vector2(-20, 9), words[place], HORIZONTAL_ALIGNMENT_CENTER, 40, 26, INK if down else CHALK)
			else:
				for s: String in SIDES:
					_disc(on, at + SIDES[s] * 15.0, 8.0 if s == place else 6.0, s == place, slate)


## small, in the middle of a line
static func small(on: CanvasItem, what: String, at: Vector2) -> void:
	draw(on, what, at)


static func stick(on: CanvasItem, at: Vector2, side: int, way := Vector2.ZERO, down := false, slate := false) -> void:
	at = at.round()
	var r := 32.0
	if not slate:
		on.draw_circle(at, r + 4.0, Color(INK, 0.55))
		on.draw_arc(at, r, 0, TAU, 40, INK, 8.0)
	on.draw_arc(at, r, 0, TAU, 40, CHALK, 3.0)
	var k := (at + way.limit_length(1.0) * 24.0).round()
	on.draw_circle(k, 21.0, INK)
	on.draw_circle(k, 18.0, CARROT if down else CHALK)
	on.draw_string(FONT, k + Vector2(-20, 9), "L" if side == 1 else "R", HORIZONTAL_ALIGNMENT_CENTER, 40, 26, INK)


## the four arrows: where one is meant that is filled, the others are only there
static func arrows(on: CanvasItem, at: Vector2, way := Vector2.ZERO, slate := false) -> void:
	for d: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		var c := at + d * 20.0
		var side := d.orthogonal()
		if not slate:
			on.draw_colored_polygon(PackedVector2Array([c + d * 17.0, c - d * 9.0 + side * 17.0, c - d * 9.0 - side * 17.0]), INK)
		on.draw_colored_polygon(PackedVector2Array([c + d * 11.0, c - d * 5.0 + side * 10.0, c - d * 5.0 - side * 10.0]), CARROT if d == way else Color(CHALK, 0.45 if way else 1.0))


static func _disc(on: CanvasItem, at: Vector2, r: float, down: bool, slate: bool) -> void:
	if not slate:
		on.draw_circle(at, r + 3.0, INK)
	if down:
		on.draw_circle(at, r, CARROT)
	else:
		on.draw_arc(at, r - 1.5, 0, TAU, 32, CHALK, 3.0)


static func _pill(on: CanvasItem, r: Rect2, t: String, down: bool, slate: bool) -> void:
	_shape(on, _round(r, [9.0, 9.0, 9.0, 9.0]), down, slate)
	_word(on, r, t, down)


## seen from above: the finger lies in its hollow, its outer corner is round
static func _trigger(on: CanvasItem, at: Vector2, t: String, out: float, down: bool, slate: bool) -> void:
	var r := Rect2(at - Vector2(22, 20 if not down else 16), Vector2(44, 40 if not down else 36))
	var big := 20.0
	_shape(on, _round(r, [6.0, big, 7.0, 7.0] if out > 0.0 else [big, 6.0, 7.0, 7.0]), down, slate)
	_word(on, r, t, down)


static func _word(on: CanvasItem, r: Rect2, t: String, down: bool) -> void:
	on.draw_string(FONT, Vector2(r.position.x, r.get_center().y + 9.0), t, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 24, INK if down else CHALK)


static func _shape(on: CanvasItem, p: PackedVector2Array, down: bool, slate: bool) -> void:
	var line := p.duplicate()
	line.append(p[0])
	line.append(p[1])
	if not slate:
		on.draw_polyline(line, INK, 9.0)
	if down or not slate:
		on.draw_colored_polygon(p, CARROT if down else INK)
	on.draw_polyline(line, INK if down and not slate else CHALK, 3.0)


## a box with its corners rounded so far: top left, top right, bottom right, bottom left
static func _round(r: Rect2, by: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	var at := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var to := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for i in 4:
		for k in 6:
			p.append(at[i] + to[i] * by[i] + Vector2.from_angle(PI + i * PI * 0.5 + k / 5.0 * PI * 0.5) * by[i])
	return p
