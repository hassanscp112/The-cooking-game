extends "res://tests/moving.gd"
## Stations that players carry to other places (moves/):   godot --headless --fixed-fps 60 --path . res://tests/stations_move.tscn [-- _every]

var m: Moves


func tests() -> Array[Callable]:
	m = Moves.at(k)
	return [_by_hand, _every, _where_to_hold]


## the place on a station's side that a cook standing before it can lay a hand on
func side_of(s: String) -> Vector3:
	var c2 := c.place
	var mid := Vector2(m.stands(s).origin.x, m.stands(s).origin.z)
	for turn: float in [0.0, 0.12, -0.12, 0.25, -0.25, 0.4, -0.4, 0.55, -0.55]:
		var way := (mid - c2).normalized().rotated(turn)
		var p := c2
		while p.distance_to(c2) < 2.0 and m.gap(s, p) > 0.0:
			p += way * 0.02
		for h: float in [0.60, 0.50, 0.40, 0.70, 0.30, 0.20, 0.10, 0.80]:
			f.look_to(Vector3(p.x, h, p.y))
			for n in 3:
				await get_tree().process_frame
			if f.job == "lift" and m.which(Vector2(f._hit.position.x, f._hit.position.z)) == s:
				return f._hit.position
	return Vector3.INF


func go_to(s: String) -> Vector3:
	var p := m._cook_at(s)
	var at := m.stands(s).origin
	await stand(p.x, p.y, Vector3(at.x, 0.6, at.z))
	await wait(0.2)
	return await side_of(s)


func hold(secs: float) -> void:
	f.grip = true
	await wait(secs)
	f.grip = false
	await wait(0.05)


## everything that belongs to a station, seen from it
func about(s: String) -> Dictionary:
	var inv := m.stands(s).affine_inverse()
	var out := {}
	for it in k.items:
		if not it is Haul and it.holders.is_empty() and m._on_it(s, it.global_position):
			out[it] = inv * it.global_transform
	return out


func off_by(s: String, was: Dictionary) -> Array:
	var inv := m.stands(s).affine_inverse()
	var worst := 0.0
	var who := ""
	for it: Item in was:
		if is_instance_valid(it):
			var d: float = (inv * it.global_transform).origin.distance_to(was[it].origin)
			if d > worst:
				worst = d
				who = "%s %d" % [it.kind, it.id]
	return [worst, who, was.size()]


func _by_hand() -> void:
	var s := "mortar"
	var at := await go_to(s)
	check("a hand on the stump's side may lift it", at != Vector3.INF, [f.job, at])
	var base := m.stands(s)
	await click()
	await wait(0.4)
	check("a click doesn't", f.hand().held == null and not m.up.has(s), f.hand().held)
	f.look_to(at)
	await wait(0.2)
	var was := about(s)
	await hold(0.8)
	var h := m.haul(s)
	check("holding the button does, with both hands", f.hand().held == h and f.other().held == h, [f.hand().held, f.other().held, f.job])
	await wait(0.8)
	check("a hand's width over the ground", absf(m.stands(s).origin.y - Haul.UP) < 0.02, m.stands(s).origin)
	print("   before the cook: ", (Transform3D(Basis(Vector3.UP, c.yaw), Vector3(c.place.x, 0, c.place.y)).affine_inverse() * m.stands(s)).origin, " fits '", h.fits, "'")
	var o := off_by(s, was)
	check("all that is on it comes along", o[0] < 0.02, o)
	for n in c.hands:
		check("the hand is at its edge", absf((n.shown.origin - h.global_transform * n.grip.origin).length()) < 0.02, [n.shown.origin, m.gap(s, Vector2(n.shown.origin.x, n.shown.origin.z))])
	c.yaw += PI * 0.5
	await wait(1.2)
	print("   turned about: ", (Transform3D(Basis(Vector3.UP, c.yaw), Vector3(c.place.x, 0, c.place.y)).affine_inverse() * m.stands(s)).origin, " fits '", h.fits, "' ", c.place)
	f.walk = Vector2(0, -1)
	await wait(0.5)
	f.walk = Vector2.ZERO
	await wait(0.6)
	print("   walked: ", c.place, " ", m.stands(s).origin, " fits '", h.fits, "'")
	o = off_by(s, was)
	check("also on the way", o[0] < 0.02, o)
	check("the job is to put it", f.job == "put", f.job)
	if h.fits == "":
		await click()
		await wait(0.6)
		check("a click sets it down", f.hand().held == null and f.other().held == null and not m.up.has(s), [f.hand().held, h.fits])
		f.look_to(m.stands(s).origin + Vector3(0, 0.5, 0))
		await wait(1.5)
		for n in c.hands:
			check("and the hand comes back to its cook", (n.shown.origin - c.rest_place(n.number).origin).length() < 0.35, [n.shown.origin, n.aim.origin, c.rest_place(n.number).origin, n.mood, n.tied, f._l_does, f.job, f.state])
		check("somewhere else, on the ground", m.stands(s).origin.distance_to(base.origin) > 0.5 and absf(m.stands(s).origin.y) < 0.001, m.stands(s).origin)
		o = off_by(s, was)
		check("with everything on it", o[0] < 0.03, o)
		var t: Table = k.tables.filter(func(t2: Table) -> bool: return t2.spot == "back_left")[0]
		check("one works at it there", t.at.distance_to(Vector2(m.stands(s).origin.x, m.stands(s).origin.z)) < 0.001, t.at)
	m.put(s, base)
	await wait(0.3)
	o = off_by(s, was)
	check("and back again", o[0] < 0.03, o)


func _every() -> void:
	for s: String in Moves.ALL:
		if not m.here(s):
			print("   ", s, " isn't there")
			continue
		var base := m.stands(s)
		var at := await go_to(s)
		if at == Vector3.INF:
			check(s + ": there is a side to lay a hand on", false, [c.place, f.job, f.over, f._hit.get("collider")])
			continue
		var was := about(s)
		await hold(0.8)
		check(s + ": lifted", m.up.has(s) and f.hand().held == m.haul(s), [f.hand().held, f.job, at])
		if not m.up.has(s):
			continue
		await wait(0.6)
		var o := off_by(s, was)
		check(s + ": all that is on it comes along", o[0] < 0.03, o)
		var inv := Transform3D(Basis(Vector3.UP, c.yaw), Vector3(c.place.x, 0, c.place.y)).affine_inverse()
		print("   ", s, " before the cook at ", (inv * m.stands(s)).origin.snappedf(0.01), " feet moved to ", c.place.snappedf(0.01), " fits: '", m.haul(s).fits, "'")
		k.release(f.other())
		k.release(f.hand())
		await wait(0.5)
		check(s + ": let go without a word it goes back", m.stands(s).origin.distance_to(base.origin) < 0.001 and not m.up.has(s), m.stands(s).origin)
		o = off_by(s, was)
		check(s + ": with everything", o[0] < 0.03, o)


## from everywhere round it: how much of what one sees of a station is good for lifting it, and what is there instead
func _where_to_hold() -> void:
	for s: String in Moves.ALL:
		if not m.here(s):
			continue
		var on := m.stands(s)
		var hull := m.lift(s).hull
		m.put(s, on)
		var jobs := {}
		var fine := 0
		var places := 0
		for i in 12:
			var way := Vector2.from_angle(TAU * i / 12.0)
			var p := Vector2(on.origin.x, on.origin.z) + way * 0.6
			while m.gap(s, p) < 0.42 or k.blocks.any(func(b: Vector3) -> bool: return p.distance_to(Vector2(b.x, b.y)) < b.z + 0.02):
				p += way * 0.05
			if k.room_for(p, p).distance_to(p) > 0.02:
				continue
			places += 1
			c.place = p
			c.stride.v = Vector2.ZERO
			var here_ := 0
			var edge_ := p
			while m.gap(s, edge_) > 0.0:
				edge_ -= way * 0.02
			for h: float in [0.15, 0.35, 0.55, 0.75, 0.9]:
				for side: float in [-0.3, 0.0, 0.3]:
					var q := edge_ + way.orthogonal() * side
					f.look_to(Vector3(q.x, h, q.y))
					for n in 4:
						await get_tree().process_frame
					if f.job == "lift" and m.which(Vector2(f._hit.position.x, f._hit.position.z)) == s:
						here_ += 1
					else:
						jobs[f.job] = jobs.get(f.job, 0) + 1
			fine += here_
			if here_ == 0:
				print("   -", s, ": nothing from ", rad_to_deg(way.angle()), " ", p)
		print("   -", s, ": ", fine, " of ", places * 15, " looks from ", places, " places lift it, the others: ", jobs)
