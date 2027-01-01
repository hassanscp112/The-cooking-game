class_name Papers
extends Node3D
## The slips in the rail on the counter, and the one you are reading: it comes before your eyes when you look at a slip or at whoever wrote it.
## With a bowl in your hand the slip it would go to comes up out of the rail, so that nobody has to guess.

const MODEL := "res://evening/art/evening.glb"
const DOTS := Vector2i(256, 180)
const STAYS := 4.5                                           # seconds a new answer shows itself
const GIFT := -10                                            # what they brought has numbers too: -10, -11
const BACK := Vector3(0, -0.44, 0.90)                        # which way its blank side looks
const UP := 0.026                                            # so far a slip comes out of the rail for a bowl
const AWAY := 1.5                                            # and a slip that is done with flies in the wind

var kitchen: Kitchen
var evening: Evening
var card := Paper.new()
var reading := -1                                            # whose slip is before your eyes
var hidden := false                                          # the menu is open, or somebody measures
var spread := false                                          # all of them are before your eyes already, see order_fan.gd
var _slips := {}                                             # traveler -> {node, tex, mat, line, part}
var _news := {}                                              # traveler -> seconds its answer still shows itself
var _in := 0.0                                               # how far the card has come in
var _tilt := 0.0
var _aside := 0.0                                            # how far it has moved out of the way of a face, in its own widths
var _side := 1.0
var _last := -1
var _t := 0.0
var _brush: SubViewport
var _queue: Array[int] = []
var _busy := false
var offered := -1                                            # whose slip the bowl in your hand is over
var _feel := 0.0


func _exit_tree() -> void:
	if not is_instance_valid(card):
		return
	if card.get_parent() == null:
		card.free()
	elif card.is_inside_tree():                              # else the whole game closes, and whoever has it takes it along
		card.queue_free()


## a slip, blank until the ink is on it. The traveler can hold it before it stands there
func paper(n: int) -> MeshInstance3D:
	if _slips.has(n) and is_instance_valid(_slips[n].node):
		return _slips[n].node
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/world.gdshader")
	m.set_shader_parameter("paint", preload("res://evening/art/paper.png"))
	var front := Paint.part(MODEL, "Written")
	front.material_override = m
	var back := Paint.part(MODEL, "Blank")
	back.material_override = Paint.mat("res://evening/art/paper.png", 0.0, Color(0.93, 0.90, 0.86))
	front.add_child(back)
	front.visibility_range_end = 9.0
	back.visibility_range_end = 9.0
	front.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # every lantern would draw it once more
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(front)
	front.visible = false
	_slips[n] = {node = front, back = back, mat = m, away = 0.0}
	_write(n)
	return front


func lay(n: int, at_: Transform3D) -> void:
	var p := paper(n)
	for m: int in _slips.keys():                             # somebody's who is on the way home
		if m != n and has(m) and _slips[m].node.get_parent() == self and at(m).distance_to(at_.origin) < 0.06:
			take_away(m)
	if p.get_parent() != self:
		p.reparent(self)
	p.global_transform = at_
	p.visible = true
	Sfx.play("page", at_.origin, 0.6)


func has(n: int) -> bool:
	return _slips.has(n) and _slips[n].node.visible and _slips[n].away == 0.0


func at(n: int) -> Vector3:
	return _slips[n].node.global_position


## their answer: it shows itself for a moment, wherever you look
func answer(n: int) -> void:
	_news[n] = STAYS
	_slips.get(n, {}).part = 0.0
	if _slips.has(n):
		_write(n)
		Sfx.play("nib", at(n), 0.5)


func take_away(n: int) -> void:
	_news.erase(n)
	if _slips.has(n) and _slips[n].away == 0.0:
		if _slips[n].node.visible:
			_slips[n].away = 0.001
			Sfx.play("page", at(n), 0.35, 1.2)
		else:
			_forget(n)


func _forget(n: int) -> void:
	_slips[n].node.queue_free()
	_slips.erase(n)


func clear() -> void:
	for n: int in _slips.keys():
		_forget(n)
	_news.clear()
	_queue.clear()


# ------------------------------------------------------------ ink on the little ones

func _write(n: int) -> void:
	if n not in _queue and DisplayServer.get_name() != "headless":
		_queue.append(n)
		_next()


## one after the other: the picture is drawn once, copied, and then costs nothing any more
func _next() -> void:
	if _busy or _queue.is_empty() or not is_inside_tree():
		return
	_busy = true
	if _brush == null:
		_brush = SubViewport.new()
		_brush.size = DOTS
		_brush.disable_3d = true
		_brush.add_child(Paper.new())
		(_brush.get_child(0) as Paper).small = true
		add_child(_brush)
	var n: int = _queue.pop_front()
	var s: Dictionary = evening.slips.get(n, {})
	var dish := evening.remembers(n)
	while dish and not Sketch.ahead(dish):                   # it is still being drawn, beside the game
		await get_tree().process_frame
		if not is_inside_tree():
			return
	if s and _slips.has(n):
		(_brush.get_child(0) as Paper).sign_it(evening.sign_of(n))
		(_brush.get_child(0) as Paper).put(s.by, s.say, evening.answer_of(n), 1.0, dish, s.get("draws", ""), s.get("side", -1), s.get("order", {}), s.get("right", []))
		_brush.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			return
		var img := _brush.get_texture().get_image()
		if img and _slips.has(n):
			img.convert(Image.FORMAT_RGB8)
			img.generate_mipmaps()
			_slips[n].mat.set_shader_parameter("paint", ImageTexture.create_from_image(img))
	_busy = false
	_next()


# ------------------------------------------------------------ what you read

## the food in this cook's hand: before whose slip is it? Asked now and then, looking into a pot takes time
func _offers(dt: float) -> void:
	_feel -= dt
	if _feel <= 0.0:
		_feel = 0.12
		offered = -1
		var c := kitchen.my_cook()
		var g := evening.guests()
		for h: Hand in c.hands if c and g and evening.on else []:
			var p := h.held.global_position if h.held else Vector3.ZERO
			if h.held and kitchen.flat and h == kitchen.flat.hand() and kitchen.flat.puts_at() != Vector3.INF:      # with a mouse or a finger: where you point
				p = kitchen.flat.puts_at()
			if h.held and p.z > Places.front("served") and p.y > 0.9 and p.y < 1.7 and g._good(h.held):
				offered = evening.whose(p)
	for n: int in _slips:
		var s: Dictionary = _slips[n]
		var to := float(n == offered and has(n) and s.node.get_parent() == self)
		if s.get("up", 0.0) != to and has(n):
			s.up = move_toward(s.get("up", 0.0), to, dt / 0.16)
			s.node.global_transform = evening.slip_place(n).translated(Vector3.UP * UP * smoothstep(0.0, 1.0, s.up))


func _process(dt: float) -> void:
	_t += dt
	_offers(dt)
	var eye := get_viewport().get_camera_3d()
	for n: int in _slips.keys():                             # the wind takes what nobody needs any more
		var s: Dictionary = _slips[n]
		if s.has("part"):
			s.part = minf(1.0, s.part + dt / 1.3)
		if s.away == 0.0:                                    # while it stands there, one mostly sees one side of it: that is all a phone has to draw
			s.back.visible = not has(n) or eye == null or s.node.get_parent() != self or BACK.dot(s.node.to_local(eye.global_position) - Vector3(0, 0.096, 0)) > 0.0
			continue
		s.back.visible = true
		s.away += dt / AWAY
		var p: Node3D = s.node
		var w := smoothstep(0.0, 0.4, s.away)
		p.global_position += Vector3(1.5 + 0.8 * sin(_t * 5.0), 0.75 * (0.55 - s.away) + 0.4 * sin(_t * 8.0) * w, 1.1) * w * dt
		p.rotate(Vector3(0.6, 1.0, 0.4).normalized(), w * dt * 5.0)
		p.scale = Vector3.ONE * (1.0 - smoothstep(0.85, 1.0, s.away) * 0.98)
		if s.away >= 1.0:
			_forget(n)
	for n: int in _news.keys():
		_news[n] -= dt
		if _news[n] <= 0.0:
			_news.erase(n)
	reading = _look()
	_show(dt)


## the slate with the menu is held up: no paper in front of it
func _menu() -> bool:
	var m := kitchen.view.get_parent() as Main if kitchen.view else null
	return m != null and m.hud.board.open()


## from the eye through the middle of the picture, or through the finger that is down
func _ray(c: Cook) -> Array[Vector3]:
	var f := kitchen.flat
	if f and f.by_finger and f.grip:
		return [c.camera.project_ray_origin(f.at), c.camera.project_ray_normal(f.at)]
	return [c.camera.global_position, -c.camera.global_basis.z]


## the slip itself that you point at, or -1
func pointed() -> int:
	var c := kitchen.my_cook()
	if c == null:
		return -1
	var ray := _ray(c)
	var best := -1
	var least := 1.0
	for n: int in evening.slips:
		if has(n):
			var o := at(n) + Vector3.UP * 0.05 - ray[0]
			var far := o.dot(ray[1])
			if far > 0.2 and far < 3.2:
				var off := (o - ray[1] * far).length() / (0.085 + far * 0.018)
				if off < least:
					least = off
					best = n
	return best


## whose slip you look at, by the slip itself or by its traveler; else the newest answer; else nobody's
func _look() -> int:
	var c := kitchen.my_cook()
	if c == null or hidden or spread or _menu():
		return -1
	var best := pointed()
	if best >= 0:
		return best
	if offered >= 0:
		return offered
	var ray := _ray(c)
	var a := ray[0]
	var d := ray[1]
	var least := 0.34
	for i in evening.gifts.slots.size():                     # or at what somebody brought: the note on it
		if evening.gifts.slots[i].get("how", "") == "waits" and evening.gifts.left(i) > 0:
			var m := evening.gifts.middle(i)
			var far := (m - a).dot(d)
			if far > 0.2 and far < 4.6 and (m - a - d * far).length() < least:
				least = (m - a - d * far).length()
				best = GIFT - i
	if best != -1:
		return best
	for n: int in evening.slips:
		var t := evening.traveler(n)
		if t == null or not has(n):
			continue
		var high := 1.15 if t.sitting > 0.5 else 1.65
		var p := Geometry3D.get_closest_points_between_segments(a, a + d * 9.0, t.global_position + Vector3.UP * 0.4, t.global_position + Vector3.UP * high)
		var off := p[0].distance_to(p[1])
		if off < least:
			least = off
			best = n
	if best == -1:
		for n: int in _news:
			if best < 0 or _news[n] > _news[best]:
				best = n
	return best


## where the head of this traveler is on the glass; INF: far away, behind you, or nobody
func _head(n: int, room: Vector2) -> Vector2:
	var t := evening.traveler(n) if n >= 0 else null
	var c := kitchen.my_cook()
	if t == null or c == null:
		return Vector2.INF
	var p := t.puppet.joint("head") + Vector3.UP * 0.08
	if c.camera.is_position_behind(p) or c.camera.global_position.distance_to(p) > 3.2:
		return Vector2.INF
	return c.camera.unproject_position(p) / Vector2(c.camera.get_viewport().get_visible_rect().size) * room


func _show(dt: float) -> void:
	if reading != -1 and _last != reading and _in < 0.25:
		_last = reading
		_tilt = randf_range(-0.035, 0.035)
	var want := 1.0 if reading != -1 and reading == _last else 0.0
	_in = move_toward(_in, want, dt / (0.16 if want > 0.0 else 0.11))
	if _in > 0.0 and card.get_parent() == null and kitchen.view and kitchen.view.get_parent():
		var over := kitchen.view.get_parent()                # over the picture and under the menus, at full size like all words
		over.add_child(card)
		over.move_child(card, kitchen.view.get_index() + 1)
	card.visible = _in > 0.0 and card.is_inside_tree()
	if not card.visible:
		return
	var s: Dictionary = evening.slips.get(_last, {})
	if _last <= GIFT:
		s = evening.gifts.slots[GIFT - _last]
		s = {by = s.by, say = Worth.gift(s.id).get("say", "")} if s else {}
	if s:
		card.sign_it(evening.sign_of(_last))
		card.put(s.by, s.say, evening.answer_of(_last), _slips.get(_last, {}).get("part", 1.0), evening.remembers(_last), s.get("draws", ""), s.get("side", -1), s.get("order", {}), s.get("right", []))
	var room := card.get_viewport_rect().size
	var k := minf(room.y * 0.38 / Paper.SIZE.y, room.x * 0.44 / Paper.SIZE.x)
	card.size = Paper.SIZE * k
	card.pivot_offset = card.size * 0.5
	var e := 1.0 - pow(1.0 - _in, 3.0)
	card.rotation = _tilt + (1.0 - e) * 0.10
	var aside := _last <= GIFT                               # the price and the bowl are in the middle then
	var want_aside := 0.0
	var head := _head(_last, room)
	if head != Vector2.INF:                                  # who wrote it stands right behind it, and its face says more than the paper
		var free := card.size.x * 0.5 + room.y * 0.13
		var off := head.x - room.x * 0.5
		if absf(off) < free and head.y < card.size.y + room.y * (0.17 if _aside > 0.05 else 0.14):
			if _aside < 0.05:
				_side = -1.0 if off > 0.0 else 1.0
			want_aside = maxf(0.0, free + off * _side) / card.size.x
	_aside = lerpf(_aside, want_aside, 1.0 - exp(-9.0 * dt)) if _in > 0.3 else want_aside
	var x := (room.x - card.size.x) * (0.14 if aside else 0.5) + _aside * _side * card.size.x
	card.position = Vector2(clampf(x, 0.0, room.x - card.size.x), lerpf(-card.size.y * 1.15, room.y * (0.06 if aside else 0.025), e))
