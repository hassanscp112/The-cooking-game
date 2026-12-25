extends "res://tests/pan_play.gd"
const Lifts := preload("res://input/jobs/z_station.gd")
## Like pan_play.tscn, with a few words more for stations that are carried (moves/):
##   sta NAME (goes to a station and looks at a side where a hand can lift it), lift NAME (and lifts it), before NAME X Z DEGREES (stands there, looking that way),
##   piece NAME, take NAME (the same for a fire, the tray, ... on the cart's table), look X Z (looks there on the table),
##   set (puts down what is carried; says why not), places WORD (where every station is with all that stands on it, to compare tables)


func _do(c: String) -> void:
	var w := c.split(" ", false)
	if w.is_empty():
		return
	var k := main.kitchen
	match w[0]:
		"sta":
			await _side(w[1])
		"lift":
			await _side(w[1])
			k.flat.grip = true
			await get_tree().create_timer(0.7).timeout
			k.flat.grip = false
			await get_tree().create_timer(0.5).timeout
			print("LIFTED ", w[1], " ", Moves.at(k).haul(w[1]).holders.size())
		"before":                                            # before X Z DEGREES: walks there with whatever is held, 2 m a second
			var me := k.my_cook()
			var to := Vector2(float(w[1]), float(w[2]))
			var left := 7.0
			while me.place.distance_to(to) > 0.02:
				left -= get_process_delta_time()
				if left < 0.0:
					print("STUCK at ", me.place, " on the way to ", to)
					break
				me.place = me.place.move_toward(to, get_process_delta_time() * 2.0)
				me.yaw = rotate_toward(me.yaw, deg_to_rad(float(w[3])), get_process_delta_time() * 3.0)
				await get_tree().process_frame
			me.yaw = deg_to_rad(float(w[3]))
		"fits":
			for s: String in Moves.ALL:
				var h := Moves.at(k).haul(s)
				if h.holders:
					print("FITS ", s, " at ", h.on_ground(h.global_transform).origin.snappedf(0.01), " cook ", h.cook().place.snappedf(0.01), " yaw ", roundi(rad_to_deg(h.cook().yaw)), " '", h.fits, "'")
		"piece":
			await _side_of(w[1])
		"take":
			await _side_of(w[1])
			k.flat.grip = true
			await get_tree().create_timer(0.7).timeout
			k.flat.grip = false
			await get_tree().create_timer(0.5).timeout
			print("LIFTED ", w[1], " ", Moves.at(k).cart.haul(w[1]).holders.size(), " ", k.flat.hand().held)
		"look":
			k.flat.look_to(Vector3(float(w[1]), Kitchen.TOP + 0.04, float(w[2])))
			await get_tree().create_timer(1.0).timeout
		"set":
			for s: String in Moves.ALL.keys() + OnCart.ALL:
				var h: Haul = Moves.at(k).haul(s) if Moves.ALL.has(s) else Moves.at(k).cart.haul(s)
				if h.holders and h.holders[0].cook == k.my_cook():
					print("SET ", s, " at ", h.on_ground(h.global_transform).origin.snappedf(0.01), " '", h.fits, "'")
			await super("click")
			await get_tree().create_timer(0.5).timeout
			print("SET held ", k.flat.hand().held)
		"places":
			_places(w[1])
		_:
			await super(c)


func _side_of(s: String) -> void:
	var k := main.kitchen
	var l := Moves.at(k).cart.line(s)
	var at: Transform3D = l.at
	var me := k.my_cook()
	me.place = Vector2(clampf(at.origin.x, -1.3, 1.3), -1.12)
	me.yaw = me.table_yaw()
	await get_tree().create_timer(0.4).timeout               # until the head has come along, or what it looks at slides away
	var all := OnCart.outline(l)
	if not l.has("round"):
		for i in 4:
			all.insert(0, (OnCart.outline(l)[i] + OnCart.outline(l)[(i + 1) % 4]) * 0.5)
	for ring in all:
		for h: float in [0.6, 0.9, 0.3]:
			for back: float in [0.0, 0.012, 0.03]:
				var p := at * Vector3(ring.x, 0, ring.y).move_toward(Vector3.ZERO, back)
				k.flat.look_to(Vector3(p.x, at.origin.y + l.high * h, p.z))
				for n in 3:
					await get_tree().process_frame
				if k.flat._job is Lifts and Moves.at(k).cart.of(k.flat._hit.collider) == s:
					return
	print("NO SIDE ", s)


func _side(s: String) -> void:
	var k := main.kitchen
	var m := Moves.at(k)
	var me := k.my_cook()
	me.place = m._cook_at(s) if m.stands(s).origin.distance_to(Moves.first(s).origin) < 0.01 else _before(m, s)
	var mid := Vector2(m.stands(s).origin.x, m.stands(s).origin.z)
	for turn: float in [0.0, 0.12, -0.12, 0.25, -0.25, 0.4, -0.4, 0.55, -0.55]:
		var way := (mid - me.place).normalized().rotated(turn)
		var p := me.place
		while p.distance_to(me.place) < 2.0 and m.gap(s, p) > 0.0:
			p += way * 0.02
		for h: float in [0.60, 0.50, 0.40, 0.70, 0.30, 0.20, 0.10, 0.80]:
			k.flat.look_to(Vector3(p.x, h, p.y))
			for n in 3:
				await get_tree().process_frame
			if k.flat.job == "lift" and m.which(Vector2(k.flat._hit.position.x, k.flat._hit.position.z)) == s:
				return
	print("NO SIDE ", s)


## where its cook stands now that it is somewhere else
func _before(m: Moves, s: String) -> Vector2:
	var p := Moves.first(s).affine_inverse() * Vector3(m._cook_at(s).x, 0, m._cook_at(s).y)
	if m._cook_at(s).distance_to(Vector2(m.stands(s).origin.x, m.stands(s).origin.z)) < 2.0:
		return m._cook_at(s)
	p = m.stands(s) * p
	return Vector2(p.x, p.z)


func _places(word: String) -> void:
	var k := main.kitchen
	var m := Moves.at(k)
	print("T%.1f %s cooks" % [Time.get_ticks_msec() / 1000.0, word])
	for s: String in Moves.ALL:
		if not m.here(s):
			continue
		var t := m.stands(s)
		print("STATION %s %.4f %.4f %.4f %.4f %d" % [s, t.origin.x, t.origin.y, t.origin.z, t.basis.get_euler().y, m.haul(s).holders.size()])
		var inv := t.affine_inverse()
		for it in m.haul(s).cargo + m.haul(s).train if m.up.has(s) else m.loose(s):
			var p := inv * it.global_position
			print("ON %s %d %s %.4f %.4f %.4f" % [s, it.id, it.kind, p.x, p.y, p.z])
	var cart := m.cart
	for s: String in OnCart.ALL:
		if not cart.here(s):
			continue
		var h := cart.haul(s)
		var t: Transform3D = cart.up[s].now if cart.up.has(s) else cart.line(s).at
		print("STATION %s %.4f %.4f %.4f %.4f %d" % [s, t.origin.x, t.origin.y, t.origin.z, t.basis.get_euler().y, h.holders.size()])
		for it in h.cargo + h.train if cart.up.has(s) else cart.loose(s):
			var p := t.affine_inverse() * it.global_position
			print("ON %s %d %s %.4f %.4f %.4f" % [s, it.id, it.kind, p.x, p.y, p.z])
	for it in k.items:                                        # and the small things that make room
		if absf(it.global_position.x) < 1.8 and absf(it.global_position.z) < 0.8 and it.global_position.y > 0.9 and it.holders.is_empty() and not it is Haul:
			print("ON table %d %s %.4f %.4f %.4f" % [it.id, it.kind, it.global_position.x, it.global_position.y, it.global_position.z])
	var sum := Vector3.ZERO
	for b in k.blocks:
		sum += b
	print("BLOCKS %d %.3f %.3f %.3f" % [k.blocks.size(), sum.x, sum.y, sum.z])
	print("END")
