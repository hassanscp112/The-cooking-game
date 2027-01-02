class_name Signs
extends Control
## The signs that lie over the picture where something is: what a friend shows you (showing.gd), and where a tool is that you miss (missing.gd).
## A hood in the friend's colour and a solid arrow head, no line behind it. Is it out of the picture, it stands at the edge on that side.

const FONT := preload("res://assets/ui/chalk.ttf")
const INK := Color(0.05, 0.035, 0.03)
const EDGE := 12
const APART := 72.0
const COMES := 0.22              # seconds

var kitchen: Kitchen
var view: PixelView
var hud: Hud
var shown := []                  # what was drawn the last time: [place on the glass, at the edge?, colour, name, word], for the checks
var _was := false
var _lost := 0.0                 # how much of the sign on a missing tool is there, 0 to 1


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(dt: float) -> void:
	var s := Showing.at(kitchen) if kitchen else null
	var lost: bool = is_instance_valid(Missing.now) and hud.word_shown()
	_lost = move_toward(_lost, 1.0, dt / COMES) if lost else 0.0
	var now: bool = visible and (s != null and not s.all.is_empty() or lost)
	if now or _was:
		queue_redraw()
	_was = now


func _draw() -> void:
	shown.clear()
	var c := kitchen.my_cook() if kitchen else null
	var s := Showing.at(kitchen) if kitchen else null
	if c == null or c.camera == null or s == null or view == null:
		return
	for who: int in s.all:
		var o: Cook = kitchen.cooks.get(who)
		var at := s.place(s.all[who])
		if o and at != Vector3.INF:
			var t: float = s.all[who].t
			sign_at(c.camera, at, Cook.COLORS[o.seat % 4], "" if o.local else o.title, s.all[who].word, minf(t / COMES, clampf((Showing.STAYS - t) / 0.5, 0.0, 1.0)))
	var it: Variant = Missing.now
	if is_instance_valid(it) and _lost > 0.0:                # the word is under the dot already
		var has: Cook = it.holders[0].cook if it.holders else null
		sign_at(c.camera, Showing.top_of(it) + Vector3.UP * Showing.HIGH, Cook.COLORS[has.seat % 4] if has else Marks.CHALK, "", "", _lost, has != null)


## `come`: 0 to 1, how much of it is there
func sign_at(cam: Camera3D, at: Vector3, color: Color, name_: String, word: String, come: float, hood := true) -> void:
	var light := color.lightened(0.18)
	var room := hud.free_room()
	var p := Smell.edge(cam, at, room)
	var out := p != Vector2.INF
	var way := Vector2.DOWN
	if out:
		way = (p - room.get_center()).normalized()
	else:
		p = cam.unproject_position(at) / Vector2(view.view.size) * size
		p.y -= 26.0 * pow(1.0 - come, 2.0)
		p = p.clamp(Vector2(40, 96), size - Vector2(40, 20))
	while shown.any(func(o: Array) -> bool: return absf(o[0].x - p.x) < 150.0 and absf(o[0].y - p.y) < APART - 1.0):
		p.y -= APART                                         # never one over the other
	shown.append([p, out, color, name_, word])
	var dot := 4.0
	var a := clampf(come * 1.6, 0.0, 1.0)
	var mid := p
	if out:                                                  # the head outside, the hood inside
		_head_(p, way, light, a)
		mid = p - way * 42.0
	else:
		_head_(p - Vector2(0, 14), way, light, a)
		mid = p - Vector2(0, 52)
	if hood:
		for o: Vector2 in [Vector2(-3, 0), Vector2(3, 0), Vector2(0, -3), Vector2(0, 3)]:
			Marks.draw(self, "hood", mid + o, dot, Color(INK, a))
		draw_rect(Rect2(mid - Vector2(12, 9), Vector2(24, 21)), Color(INK, a))      # all dark in there: only the two eyes
		Marks.draw(self, "hood", mid, dot, Color(light, a))
	var lines := []
	if name_:
		lines.append([name_, color.lightened(0.55), 28])
	if word:
		lines.append([word, Marks.CHALK, 28])
	if lines.is_empty():
		return
	var wide := 0.0
	for l: Array in lines:
		wide = maxf(wide, FONT.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[2]).x)
	var left := mid.x + 28.0
	if left + wide > size.x - 12.0:                          # no room on the right: then on the other side
		left = mid.x - 28.0 - wide
	var y := mid.y + 9.0 - 15.0 * (lines.size() - 1)
	for l: Array in lines:
		draw_string_outline(FONT, Vector2(left, y).round(), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[2], EDGE, Color(INK, a))
		draw_string(FONT, Vector2(left, y).round(), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[2], Color(l[1], a))
		y += 30.0


func _head_(at: Vector2, way: Vector2, color: Color, a: float) -> void:
	var side := way.orthogonal()
	draw_colored_polygon(PackedVector2Array([at + way * 17.0, at - way * 9.0 + side * 20.0, at - way * 9.0 - side * 20.0]), Color(INK, a))
	draw_colored_polygon(PackedVector2Array([at + way * 11.0, at - way * 6.0 + side * 13.5, at - way * 6.0 - side * 13.5]), Color(color, a))
