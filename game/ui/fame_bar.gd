class_name FameBar
extends Control
## How well known the cart is: a star with the level in it, and a bar that fills up until the next one. It comes for a moment when
## somebody has liked what it got, stays longer when the star grows, and hangs under the slips while one looks at all of them
## (evening/order_fan.gd). Otherwise the picture is empty: one is alone with the food. What counts says fame/fame.gd.

const SIZE := Vector2(340, 72)
const BAR := Rect2(66, 38, 262, 20)
const STAR := Vector2(36, 38)
const DOT := 5.0
const STAYS := 3.0                           # seconds, after it has filled up
const STAYS_LONG := 5.5
const GOLD := Color(0.96, 0.70, 0.28)

var kitchen: Kitchen
var held := false                            # somebody looks at all the slips
var away := false                            # the big slate is up, or nobody cooks
var _heard: Fame                             # whose news we get
var _from := 0.0                             # what the bar shows, in points
var _to := 0.0
var _by := 0
var _t := 99.0                               # seconds since the news
var _long := STAYS
var _a := 0.0
var _pop := 0.0                              # 1..0, the star has just grown
var _sparks: Array[Vector2] = []


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = SIZE
	visible = false


func fame() -> Fame:
	return kitchen.get_node_or_null("Fame") as Fame if kitchen else null


func _process(dt: float) -> void:
	var f := fame()
	if f == null:
		visible = false
		return
	if f != _heard:
		_heard = f
		f.rose.connect(_on_rose)
		f.grew.connect(_on_grew)
		_from = f.shown
		_to = f.shown
	_t += dt
	if f.shown != _to and _t > 0.5:                          # another cart, or a friend's
		_from = f.shown
		_to = f.shown
		_by = 0
	_a = move_toward(_a, 1.0 if held or _t < _long else 0.0, dt / 0.12)
	_pop = maxf(0.0, _pop - dt / 0.55)
	visible = _a > 0.0 and not away
	if not visible:
		_from = _to
		return
	if _t > 0.35 and _from < _to:                            # first one sees where it was
		var was := Fame.level_at(int(_from))
		_from = minf(_to, _from + dt * maxf(6.0, (_to - _from) * 3.0))
		if Fame.level_at(int(_from)) > was:
			_pop = 1.0
			_sparks.clear()
			for i in 11:
				_sparks.append(Vector2.from_angle(TAU * (i + 0.25) / 11.0) * (0.8 + 0.35 * fposmod(i * 0.618, 1.0)))
	modulate.a = _a
	queue_redraw()


func _on_rose(by: int) -> void:
	_to = _heard.shown
	_by = by if _t > _long or _by == 0 else _by + by
	_t = 0.0
	_long = STAYS


func _on_grew(_level: int) -> void:
	_long = STAYS_LONG


func _draw() -> void:
	var l := Fame.level_at(int(_from))
	var first := Fame.begins(l)
	var wide := float(Fame.begins(l + 1) - first)
	_word("Fame", Vector2(BAR.position.x + 4, BAR.position.y - 7), Hud.CHALK)
	if _by > 0 and _t < _long:
		var t := "+%d" % _by
		var hop := 5.0 * sin(clampf(_t / 0.25, 0.0, 1.0) * PI)
		_word(t, Vector2(BAR.end.x - Hud.FONT.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.SMALL).x - 2, BAR.position.y - 7 - hop), GOLD)
	draw_rect(BAR.grow(5), Color(Hud.INK, 0.92))
	draw_rect(BAR, Color(0.20, 0.155, 0.13, 0.95))
	var inner := BAR.grow(-3)
	var now := clampf((_from - first) / wide, 0.0, 1.0)
	var will := clampf((_to - first) / wide, 0.0, 1.0)
	draw_rect(Rect2(inner.position, Vector2(roundf(inner.size.x * will), inner.size.y)), Color(Hud.CHALK, 0.55))
	draw_rect(Rect2(inner.position, Vector2(roundf(inner.size.x * now), inner.size.y)), GOLD)
	draw_rect(Rect2(inner.position, Vector2(roundf(inner.size.x * now), 4)), Color(1.0, 0.86, 0.52))
	draw_rect(BAR, Color(Hud.CHALK, 0.85), false, 2.0)
	if _pop > 0.0:
		for s in _sparks:
			var at := STAR + s * (26.0 + 46.0 * (1.0 - _pop))
			draw_rect(Rect2((at - Vector2(4, 4)).round(), Vector2(8, 8)), Color(Hud.INK, minf(_pop * 2.0, 0.9)))
			draw_rect(Rect2((at - Vector2(2, 2)).round(), Vector2(5, 5)), Color(GOLD, minf(_pop * 2.0, 1.0)))
	var k := 1.0 + 0.45 * sin(_pop * PI) * _pop
	draw_set_transform(STAR, 0.0, Vector2(k, k))
	for d: Vector2 in [Vector2(-5, 0), Vector2(5, 0), Vector2(0, -5), Vector2(0, 5), Vector2(-4, -4), Vector2(4, -4), Vector2(-4, 4), Vector2(4, 4)]:
		Marks.draw(self, "star", d, DOT, Hud.INK)
	Marks.draw(self, "star", Vector2.ZERO, DOT, GOLD)
	var n := str(l)
	var big := 26 if n.length() < 3 else 20
	var w := Hud.FONT.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	draw_string(Hud.FONT, Vector2(-w * 0.5, 12), n, HORIZONTAL_ALIGNMENT_LEFT, -1, big, Hud.INK)
	draw_set_transform(Vector2.ZERO)


func _word(t: String, at: Vector2, c: Color) -> void:
	draw_string_outline(Hud.FONT, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.SMALL, Hud.EDGE, Hud.INK)
	draw_string(Hud.FONT, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.SMALL, c)
