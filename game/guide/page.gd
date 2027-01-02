class_name GuidePage
extends Control
## How the guide looks: one sheet of paper in the upper left corner, with a picture, a few words and under them why. What is done gets a tick, and the next sheet
## comes down. Over the thing that is meant stands an arrow; if that is somewhere else, it stands at the edge of the picture on that side.
## The line with the reason goes away after a while, and then the sheet is small. hud.gd has one of these. What it says: guide.gd and basics.gd.

const BIG := 34
const SMALL := 28
const LINE := [37.0, 30.0]       # from one line to the next
const WIDE := 290.0              # no line is longer: in the middle hangs the slip of whoever waits for food (evening/papers.gd)
const DOT := 5.0                 # the picture is thirteen of these wide
const EDGE := 20.0
const LETTERS := 42.0            # in a second
const WHY := 9.0                 # seconds the second line stays
const TICK := 0.55
const CORNER := Vector2(16, 14)

var hud: Hud
var _sheet := {}                 # what is on the paper
var _words := []
var _big: Array = []             # the same in lines
var _why: Array = []
var _in := 0.0                   # 0 gone .. 1 there
var _away := false
var _leaves := false             # another one comes
var _tick := -1.0                # seconds since it was done
var _t := 0.0                    # and since it came
var _part := 0.0
var _small := 0.0                # 0 with its reason, 1 without
var _from: Guide
var _tip := 0.0                  # how clearly one sees the arrow
var _heard := 0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST


func _ease() -> float:
	return 1.0 - pow(1.0 - _in, 3.0)


func _process(dt: float) -> void:
	var g := Guide.at(hud.kitchen) if hud.kitchen else null
	if g != _from:
		_from = g
		if g:
			g.learned.connect(_done)
	var now: Dictionary = g.sheet if g else {}
	if _sheet.is_empty() and now.is_empty():
		_tip = 0.0
		return
	if not visible:                                          # the slate is up: nobody reads it meanwhile
		return
	_t += dt
	var same: bool = now.get("key", "") == _sheet.get("key", "")
	_leaves = not same
	if _tick >= 0.0:
		_tick += dt
		_away = _tick > TICK
	elif not same:
		_away = true
	if same and _tick < 0.0:
		_away = _in_the_way()
		_sheet = now
		g.unread = _away
	_in = move_toward(_in, 0.0 if _away else 1.0, dt / (0.22 if _away else 0.38))
	if _away and _in <= 0.0 and not (same and _tick < 0.0):
		_away = false
		_tick = -1.0
		_sheet = {}
		if now:
			_comes(now)
	if _sheet:
		_part = lerpf(_part, _sheet.get("part", 0.0), 1.0 - exp(-dt * 5.0))
		var far := maxf(_t - WHY, 0.0) if _sheet.get("step", -1) >= 0 and _sheet.key != "soft" else 0.0
		_small = clampf(far / 0.4, 0.0, 1.0)
		var n := int(_t * LETTERS)
		if n > _heard and _heard < _words[1].length():       # the pen
			_heard = n + 3
			_sound("nib", 0.16, randf_range(0.95, 1.1))
	queue_redraw()


func _comes(now: Dictionary) -> void:
	_sheet = now
	_words = Basics.of(now.key)
	_big = Learnt.lines(_words[1], BIG, WIDE)
	_why = Learnt.lines(_words[2], SMALL, WIDE)
	_t = -0.25
	_heard = 0
	_small = 0.0
	_part = now.get("part", 0.0)
	_sound("page", 0.45, randf_range(0.95, 1.08))


func _done(key: String) -> void:
	if _sheet.get("key", "") == key and _tick < 0.0:
		_tick = 0.0
		if _sheet.get("step", -1) >= 0:
			_sound("nib", 0.6, 0.8)


func _sound(what: String, loud: float, pitch: float) -> void:
	var c := hud.kitchen.my_cook() if hud.kitchen else null
	if c and c.camera and visible:
		Sfx.play(what, c.camera.global_position - c.camera.global_basis.z * 0.5, loud, pitch)


## a slip that had to go aside lies here now, or all of them are held up
func _in_the_way() -> bool:
	if hud.orders.on:
		return true
	var e := hud.kitchen.get_node_or_null("Evening") as Evening
	var card: Control = e.papers.card if e and e.papers else null
	return card != null and card.is_visible_in_tree() and card.position.x < hud._safe.position.x + CORNER.x + _size().x


func _steps() -> bool:
	return _sheet.get("step", -1) >= 0


## how far it reaches into the picture, 0: nothing hangs there
func ends() -> float:
	return hud._safe.position.x + CORNER.x + _size().x if is_visible_in_tree() and _sheet and _in > 0.0 else 0.0


func _size() -> Vector2:
	if _words.is_empty():
		return Vector2.ZERO
	var k := smoothstep(0.0, 1.0, _small)
	var w := Vector2.ZERO
	for l: String in _big:
		w.x = maxf(w.x, Chalk.FONT.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, BIG).x)
	for l: String in _why:
		w.y = maxf(w.y, Chalk.FONT.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL).x)
	var h: float = _big.size() * LINE[0] + _why.size() * LINE[1] * (1.0 - k)
	return Vector2(EDGE * 2.0 + 13.0 * DOT + 16.0 + maxf(w.x, w.y * (1.0 - k)), maxf(h, 13.0 * DOT) + 32.0 + (14.0 if _steps() else 0.0))


func _draw() -> void:
	if _sheet.is_empty() or hud.kitchen == null:
		return
	_point()
	var s := _size()
	var down := _ease()
	var mid: Vector2 = hud._safe.position + Vector2(CORNER.x, lerpf(-s.y - 30.0, CORNER.y, down)) + s * 0.5
	draw_set_transform(mid.round(), -0.014 + 0.05 * (1.0 - down), Vector2.ONE)
	var r := Rect2(-s * 0.5, s)
	var torn := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y)])
	var n := int(s.x / 26.0)
	for i in n + 1:                                          # torn off below
		torn.append(Vector2(lerpf(r.end.x, r.position.x, float(i) / n), r.end.y + 3.0 * sin(i * 2.4) + 2.0 * sin(i * 5.1 + 1.0)))
	var under := PackedVector2Array()
	var rim := PackedVector2Array()
	var uv := PackedVector2Array()
	for p in torn:
		under.append(p + Vector2(5, 8))
		rim.append(p + (p / (s * 0.5)).sign() * 3.5)
		uv.append(Vector2(0.06, 0.08) + (p - r.position) / Vector2(maxf(s.x, 560.0), 230.0) * 0.86)
	draw_colored_polygon(under, Color(0, 0, 0, 0.30))
	draw_colored_polygon(rim, Hud.INK)
	draw_colored_polygon(torn, Color(1.16, 1.14, 1.10), uv, preload("res://evening/art/paper.png"))
	var pic := r.position + Vector2(EDGE, 16.0)
	draw_texture_rect(Basics.picture(_words[0], int(maxf(_t, 0.0) * 2.0) % 2), Rect2(pic, Vector2(13, 13) * DOT), false)
	var x := pic.x + 13.0 * DOT + 16.0
	var shown := int(maxf(_t, 0.0) * LETTERS)
	var why := 1.0 - smoothstep(0.0, 0.35, _small)           # gone before the paper gets small
	var tall: float = _big.size() * LINE[0] + _why.size() * LINE[1] * (1.0 - smoothstep(0.0, 1.0, _small))
	var y := pic.y - 4.0 + maxf(0.0, 13.0 * DOT + 8.0 - tall) * 0.5      # few words stand beside the middle of the picture
	for l: String in _big:
		draw_string(Chalk.FONT, Vector2(x, y + 27.0).round(), l.left(maxi(shown, 0)), HORIZONTAL_ALIGNMENT_LEFT, -1, BIG, Paper.INK)
		shown -= l.length() + 1
		y += LINE[0]
	shown -= 4
	for l: String in _why if why > 0.02 else []:
		draw_string(Chalk.FONT, Vector2(x, y + 22.0).round(), l.left(maxi(shown, 0)), HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL, Color(Color(0.42, 0.17, 0.10), why))
		shown -= l.length() + 1
		y += LINE[1]
	if _steps():
		_marks(r)
	if _tick >= 0.0:
		_ticked(pic + Vector2(6.5, 6.5) * DOT)
	draw_set_transform(Vector2.ZERO)


## along the lower edge: what is done, how far this one is, what comes
func _marks(r: Rect2) -> void:
	var n := Guide.MARKS.size()
	var step: int = _sheet.step
	for i in n:
		var c := Vector2(r.end.x - 24.0 - (n - 1 - i) * 21.0, r.end.y - 13.0).round()
		var part := 1.0 if i < step or i == step and _tick >= 0.0 else _part if i == step else 0.0
		draw_rect(Rect2(c - Vector2(7, 5), Vector2(14, 10)), Color(Paper.INK, 1.0 if i <= step else 0.45), false, 2.0)
		if part > 0.0:
			draw_rect(Rect2(c - Vector2(5, 3), Vector2(10.0 * part, 6)), Color(0.80, 0.36, 0.10))


## a tick, drawn with a thick pen
func _ticked(c: Vector2) -> void:
	var u := clampf(_tick / 0.22, 0.0, 1.0)
	var all := [c + Vector2(-26, 2), c + Vector2(-8, 22), c + Vector2(32, -26)]
	var line := PackedVector2Array([all[0], all[0].lerp(all[1], minf(u / 0.35, 1.0))])
	if u > 0.35:
		line.append(all[1].lerp(all[2], (u - 0.35) / 0.65))
	draw_polyline(line, Paper.INK, 15.0)
	draw_polyline(line, Color(0.42, 0.60, 0.20), 9.0)


# ------------------------------------------------------------ the arrow

func _point() -> void:
	var c := hud.kitchen.my_cook()
	var f := hud.kitchen.flat
	var want := _target()
	if c == null or c.camera == null or f == null or want == Vector3.INF or _leaves or _tick >= 0.0:
		_tip = 0.0
		return
	var of: Variant = _sheet.get("of")
	var there: bool = is_instance_valid(of) and (f.over == of or f.working())      # one looks at it already
	_tip = move_toward(_tip, 0.0 if there else 1.0, 0.07)
	if _tip <= 0.01:
		return
	var room := hud._safe.grow_individual(-64, -190, -64, -110 if not hud.touch else -size.y * 0.42)
	var at := Smell.edge(c.camera, want, room)
	var beat := sin(Time.get_ticks_msec() / 1000.0 * 5.0)
	var way := Vector2.DOWN
	var tip := Vector2.ZERO
	if at == Vector2.INF:
		var p := c.camera.unproject_position(want) / Vector2(hud.view.view.size) * size
		tip = Vector2(p.x, maxf(p.y, 60.0)) - Vector2(0, 16.0 + 7.0 * beat)
	else:
		way = (at - room.get_center()).normalized()
		tip = at + way * (26.0 + 6.0 * beat)
	if _on_button():                                         # on a phone that is a small button
		way = Vector2.DOWN
		tip = hud.away_at() - Vector2(0, hud.jump_wide() + 8.0 + 7.0 * beat)
	var side := way.orthogonal()
	draw_colored_polygon(PackedVector2Array([tip + way * 7.0, tip - way * 32.0 + side * 25.0, tip - way * 23.0, tip - way * 32.0 - side * 25.0]), Color(Hud.INK, _tip))
	draw_colored_polygon(PackedVector2Array([tip, tip - way * 26.0 + side * 17.0, tip - way * 18.0, tip - way * 26.0 - side * 17.0]), Color(Hud.CARROT.lightened(0.12 + 0.10 * beat), _tip))


func _on_button() -> bool:
	return _sheet.get("key", "") in ["away", "full"] and hud.touch and hud.can_put_away()


## over the thing, or over the place
func _target() -> Vector3:
	var of: Variant = _sheet.get("of")
	if is_instance_valid(of):
		var it: Item = of
		if it.holders and hud.kitchen.my_cook() in it.holders.map(func(h: Hand) -> Cook: return h.cook):
			return Vector3.INF
		return Vector3(it.global_position.x, hud.kitchen.rim_of(it) + 0.02, it.global_position.z) if it.is_vessel() else it.global_transform * it.shapes_middle() + Vector3.UP * 0.05
	return _sheet.get("at", Vector3.INF)
