extends Control
## The whole land in the corner: where one is, which way one looks, camp, village, the sea, and how far off they are in a straight line. M makes it big, with names and the ways by road.
## The road is a row of dots and pauses where it goes over a river (land.json `over`, map.py), so that the two lines never run across one another.

const WIDE := 6656.0
const CREAM := Color(0.94, 0.92, 0.86)
const DARK := Color(0.06, 0.05, 0.05, 0.9)
const FIRE := Color(0.96, 0.55, 0.22)
const ROOF := Color(0.97, 0.90, 0.62)
const SEA := Color(0.36, 0.56, 0.72)
const ME := Color(1.0, 0.84, 0.25)
const NAMES := ["Camp", "Village", "Wide hill", "Sea bay", "North coast", "Deep wood"]

var main: Node
var big := false
var _map: ImageTexture
var _sea: PackedByteArray
var _font: Font
var _t := 0.0
var _spots: Array[Vector2] = []
var _k := 1.0                                                 # a dot of a screen of 720 lines


func lay(m: Node) -> void:
	main = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = load("res://assets/ui/chalk.ttf")
	var i := Image.new()
	i.load_png_from_buffer(FileAccess.get_file_as_bytes("res://data/map.dat"))
	i.generate_mipmaps()
	_map = ImageTexture.create_from_image(i)
	i = Image.new()
	i.load_png_from_buffer(FileAccess.get_file_as_bytes("res://data/sea.dat"))
	_sea = i.get_data()
	var d: Dictionary = main.land.info
	for k: String in ["camp", "village", "hill", "bay", "north", "wood"]:
		_spots.append(Vector2(d[k][0], d[k][1]))


func _process(dt: float) -> void:
	_t -= dt
	if _t <= 0.0 and main:
		_t = 0.06
		queue_redraw()


func to_sea(p: Vector2) -> float:
	var q := (p / 16.0 - Vector2(0.5, 0.5)).clamp(Vector2.ZERO, Vector2(414.99, 414.99))
	var x := int(q.x)
	var y := int(q.y)
	var n := func(a: int, b: int) -> float: return float(_sea.decode_u16((b * 416 + a) * 2))
	return lerpf(lerpf(n.call(x, y), n.call(x + 1, y), q.x - x), lerpf(n.call(x, y + 1), n.call(x + 1, y + 1), q.x - x), q.y - y)


static func far(m: float) -> String:
	return "%d m" % (roundi(m / 10.0) * 10) if m < 995.0 else "%.1f km" % (m / 1000.0)


func _word(at: Vector2, t: String, size_ := 28.0, c := CREAM) -> void:
	var s := int(size_ * _k)
	draw_string_outline(_font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, int(8 * _k), DARK)
	draw_string(_font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, c)


func _wide(t: String, size_ := 28.0) -> float:
	return _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size_ * _k)).x


## the sign of a place: the camp a fire's round glow, the village a house, all others a ring
func _sign(at: Vector2, n: int, r: float) -> void:
	r *= _k
	if n == 0:
		draw_circle(at, r + 2.0 * _k, DARK)
		draw_circle(at, r, FIRE)
	elif n == 1:
		var house := func(g: float) -> PackedVector2Array: return PackedVector2Array([at + Vector2(-g, g * 0.9), at + Vector2(-g, -g * 0.1), at + Vector2(0, -g * 1.1), at + Vector2(g, -g * 0.1), at + Vector2(g, g * 0.9)])
		draw_colored_polygon(house.call(r + 2.4 * _k), DARK)
		draw_colored_polygon(house.call(r), ROOF)
	else:
		draw_circle(at, r * 0.72 + 2.0 * _k, DARK)
		draw_circle(at, r * 0.72, CREAM)
		draw_circle(at, r * 0.34, DARK)


func _draw() -> void:
	if main == null or _map == null:
		return
	_k = size.y / 720.0
	var w := (640.0 if big else 236.0) * _k
	var box := Rect2(Vector2(size.x * 0.5 - 590.0 * _k, 40.0 * _k) if big else Vector2(size.x - w - 18.0 * _k, 18.0 * _k), Vector2(w, w))
	if big:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.05, 0.06, 0.62))
	draw_rect(box.grow(3.0 * _k), DARK)
	draw_texture_rect(_map, box, false)
	var m := w / WIDE                                           # dots a metre
	# ---- the road
	var d: Dictionary = main.land.info
	var gap := (8.0 if big else 4.2) * _k
	var rest: Array[Vector2] = []
	for n in d.bridges.size():
		if d.over[n]:
			var a: Array = d.road[(int(d.bridges[n].a) + int(d.bridges[n].b)) / 2]
			rest.append(box.position + Vector2(a[0], a[1]) * m)
	var every := (6.5 if big else 3.9) * _k
	var was := Vector2.INF
	for r: Array in d.road:
		var p := box.position + Vector2(r[0], r[1]) * m
		if p.distance_to(was) < every:
			continue
		was = p
		var free := true
		for q in rest:
			free = free and q.distance_to(p) > gap
		if free:
			draw_circle(p, (1.9 if big else 1.25) * _k, Color(0.98, 0.92, 0.74))
	# ---- places
	for n in range(_spots.size() - 1, -1, -1):
		if big or n < 2:
			_sign(box.position + _spots[n] * m, n, 8.0 if big else 5.5)
	if big:
		for n in _spots.size():
			var p := box.position + _spots[n] * m
			var wide := _wide(NAMES[n])
			_word(Vector2(clampf(p.x - wide * 0.5, box.position.x + 6 * _k, box.end.x - wide - 6 * _k), p.y - 15.0 * _k if n != 4 else p.y + 34.0 * _k), NAMES[n])
	# ---- scale, in the sea of the north-east corner, where nobody rides
	var km := 1000.0 * m
	var e := Vector2(box.end.x, box.position.y) + Vector2((-18.0 if big else -9.0) * _k, (50.0 if big else 34.0) * _k)
	draw_rect(Rect2(e - Vector2(km + 1.5 * _k, 5.5 * _k), Vector2(km + 3.0 * _k, 7.0 * _k)), DARK)
	draw_rect(Rect2(e - Vector2(km, 4.0 * _k), Vector2(km, 4.0 * _k)), CREAM)
	_word(e - Vector2(km * 0.5 + _wide("1 km") * 0.5 if big else _wide("1 km"), 11.0 * _k), "1 km")
	# ---- where one is, and which way one looks
	var me: Vector2 = main.me
	var yaw: float = main.yaw
	var at := box.position + me.clamp(Vector2.ZERO, Vector2(WIDE, WIDE)) * m
	var f := Vector2(-sin(yaw), -cos(yaw))
	var s := Vector2(-f.y, f.x)
	var g := (15.0 if big else 10.0) * _k
	var arrow := func(o: float) -> PackedVector2Array: return PackedVector2Array([at + f * (g + o * 1.9), at - f * (g * 0.75 + o) + s * (g * 0.72 + o * 1.3), at - f * g * 0.35, at - f * (g * 0.75 + o) - s * (g * 0.72 + o * 1.3)])
	draw_colored_polygon(arrow.call(2.6 * _k), DARK)
	draw_colored_polygon(arrow.call(0.0), ME)
	# ---- how far
	var x := box.end.x + 34.0 * _k if big else box.position.x + 4.0 * _k
	var y := box.position.y + 30.0 * _k if big else box.end.y + 32.0 * _k
	if big:
		_word(Vector2(x, y), "From here, straight:")
		y += 38.0 * _k
	var off := [me.distance_to(_spots[0]), me.distance_to(_spots[1]), to_sea(me)]
	for n in 3:
		var o := Vector2(x + 9.0 * _k, y - 9.0 * _k)
		if n < 2:
			_sign(o, n, 7.0)
		else:
			draw_rect(Rect2(o - Vector2(9, 6) * _k, Vector2(18, 12) * _k), DARK)
			draw_rect(Rect2(o - Vector2(7, 4) * _k, Vector2(14, 8) * _k), SEA)
		_word(Vector2(x + 27.0 * _k, y), ["Camp", "Village", "Sea"][n])
		var t := far(off[n])
		_word(Vector2((x + 236.0 * _k if big else box.end.x - 2.0 * _k) - _wide(t), y), t)
		y += 34.0 * _k
	if big:
		y += 30.0 * _k
		for t: Array in [["By road:", ""], ["Village to camp", far(d.at_camp - d.street.size() * 0.5)], ["Camp to sea bay", far(d.road.size() - d.at_camp)], ["", ""], ["The whole land:", ""], ["%.1f km wide, %.1f km long" % [WIDE / 1000.0, WIDE / 1000.0], ""], ["North is up", ""], ["", ""], ["M   small again", ""]]:
			_word(Vector2(x, y), t[0])
			if t[1]:
				_word(Vector2(x + 310.0 * _k - _wide(t[1]), y), t[1])
			y += 34.0 * _k if t[0] else 22.0 * _k
