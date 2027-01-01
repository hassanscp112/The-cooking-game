extends "res://tests/moving.gd"
## Stations that players carry to other places (moves/):   godot --headless --fixed-fps 60 --path . res://tests/stations_move.tscn [-- _every]

var m: Moves


func tests() -> Array[Callable]:
	m = Moves.at(k)
	return [_by_hand, _turning, _every, _nobody_shut_in, _not_bought, _packed, _with_pieces, _not_in_the_fire, _nobody_remembers, _where_to_hold]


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
	for piece: String in OnCart.ALL:                         # the fires and the rest that stand on a table of their own
		if m.cart.here(piece) and m.cart.haul(piece) and m._on_it(s, m.cart.line(piece).at.origin):
			out[piece] = inv * m.cart.line(piece).at
	for it in k.items:                                       # the big ladle swims in its pot
		if not it is Haul and not it is BigLadle and it.holders.is_empty() and m._on_it(s, it.global_position):
			out[it] = inv * it.global_transform
	return out


func off_by(s: String, was: Dictionary) -> Array:
	var inv := m.stands(s).affine_inverse()
	var worst := 0.0
	var who := ""
	for it: Variant in was:
		if it is String:
			var far: float = (inv * m.cart.line(it).at).origin.distance_to(was[it].origin)
			if far > worst:
				worst = far
				who = it
		elif is_instance_valid(it):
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


## while the wheel turns it the hands go along its edge: they never reach across it, and never swap sides
func _turning() -> void:
	for s: String in ["flour", "manqal", "oven"]:
		var base := m.stands(s)
		await go_to(s)
		await hold(0.9)
		await wait(0.4)
		var far := 0.0
		var calm := maxf((c.hands[0].shown.origin - c.shoulder(c.hands[0].side)).length(), (c.hands[1].shown.origin - c.shoulder(c.hands[1].side)).length())
		var least := INF
		for i in 80:
			f.turn = PI / 2.0 / 42.0 / Laying.STEP * Laying.NOTCH if i < 42 else 0.0
			await get_tree().process_frame
			var x: Array[float] = []
			for h in c.hands:
				var q := c.facing().inverse() * (h.shown.origin - c.shoulder(h.side))
				far = maxf(far, q.length())
				x.append((c.facing().inverse() * (h.shown.origin - c.head)).x * h.side)
			least = minf(least, x[0] + x[1])
		f.turn = 0.0
		check("%s: a quarter turn, no hand reaches across" % s, far < calm + 0.25, [far, calm])
		check("  and they stay side by side", least > 0.10, least)
		for h in c.hands:
			if h.held:
				k.release(h)
		m.goes(s, base)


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


func flat(x: float, z: float, deg: float) -> Transform3D:
	return Moves.flat(Vector2(x, z), deg_to_rad(deg))


func _draw_net(st: String, to: Transform3D) -> void:
	var net := m._net(st)
	var inv := to.affine_inverse()
	var wide := Geometry2D.offset_polygon(m.up[st].hull, Moves.FEET - 0.03)
	var seen := m._flood(net, Vector2(0, -1.15))
	for y in Moves.WIDE.y:
		var l := "   %5.1f " % (Moves.CORNER.y + y * Moves.CELL)
		for x in Moves.WIDE.x:
			var p := Moves.CORNER + Vector2(x, y) * Moves.CELL
			var q := inv * Vector3(p.x, 0, p.y)
			l += "R" if Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), wide[0]) else "." if seen[y * Moves.WIDE.x + x] else "#" if net[y * Moves.WIDE.x + x] else "o"
		print(l)


func _nobody_shut_in() -> void:
	for s: String in Moves.ALL:                              # each may stand where it stands, by its own rules
		var u := m.lift(s)
		var on := u.base
		u.base = Transform3D(Basis(), Vector3(0, 0, 99))
		var no := m.has_room(s, on)
		u.base = on
		m.put(s, on)
		check("where it stands in a new game it may stand: " + s, no == "", no)
	m.lift("pantry")
	check("over the fire nothing stands", m.may_stand("pantry", flat(0, 3.6, 0)) != "", m.may_stand("pantry", flat(0, 3.6, 0)))
	check("nor in the cart", m.may_stand("pantry", flat(0.4, 0.2, 0)) != "", m.may_stand("pantry", flat(0.4, 0.2, 0)))
	check("nor in another station", m.may_stand("pantry", flat(4.6, -1.0, 90)) != "", m.may_stand("pantry", flat(4.6, -1.0, 90)))
	check("nor in the stream", m.may_stand("pantry", flat(0.6, -4.2, 0)) != "", m.may_stand("pantry", flat(0.6, -4.2, 0)))
	c.place = Vector2(-1.0, -2.0)
	check("nor where a friend stands", m.has_room("pantry", flat(-1.5, -2.3, 0)) == "somebody is there", m.has_room("pantry", flat(-1.5, -2.3, 0)))
	c.place = Vector2(0.6, -1.1)
	check("but on free ground", m.may_stand("pantry", flat(-1.5, -2.3, 0)) == "", m.may_stand("pantry", flat(-1.5, -2.3, 0)))
	m.put("pantry", m.up.pantry.base)
	# three stations and the cart round a cook. Only through the stream is no way out of here: there one wades (Hassan: "i should walk over anything")
	var pantry := m.stands("pantry")
	var rice := m.stands("rice")
	m.goes("pantry", flat(-1.6, -1.83, 90))
	m.goes("rice", flat(2.0, -1.83, 90))
	m.lift("mortar")
	c.place = Vector2(0.2, -1.23)
	check("two sides are closed, one is open", m._shut_off("mortar", m.up.mortar.base) == "", m._shut_off("mortar", m.up.mortar.base))
	var no := m._shut_off("mortar", flat(-0.06, -2.83, 0))
	check("whoever is behind the counter still gets out", no != "", no)
	c.place = Vector2(4.0, 1.0)
	no = m._shut_off("mortar", flat(-0.06, -2.83, 0))
	check("and nobody loses the way to the counter", no != "", no)
	if no == "":
		_draw_net("mortar", flat(-0.06, -2.83, 0))
	m.put("mortar", m.up.mortar.base)
	m.goes("pantry", pantry)
	m.goes("rice", rice)
	var ways := m._goals("")
	for g: String in ["the fire", "the road", "the stream", "the bowls", "the pond", "the wood"]:
		check("in the beginning one gets to " + g, ways.has(g))
	print("   ", ways.size(), " places are looked after: ", ways.keys())


## a station that isn't bought yet finds its place, even when another one stands there now
func _not_bought() -> void:
	var tower := m.stands("tower")
	k.drop_part("Shawarma")
	k.drop_part("Tower")
	await wait(0.2)
	check("the tower is gone", not m.here("tower"))
	var bench := m.stands("bench")
	m.goes("bench", tower)
	check("then something else may stand there", m.stands("bench").origin.distance_to(tower.origin) < 0.01)
	var t := Time.get_ticks_usec()
	m._keep_room()
	print("   a new place took ", (Time.get_ticks_usec() - t) / 1000.0, " ms: ", m.stands("tower").origin, " instead of ", tower.origin)
	var to := m.stands("tower").origin
	check("it gets the next free place", to.distance_to(tower.origin) > 0.5 and to.distance_to(tower.origin) < 3.0, to)
	k.bring_part("Tower")
	k.bring_part("Shawarma")
	await wait(0.3)
	check("and there it stands when somebody brings it", m.here("tower") and k.get_node("Tower").global_position.distance_to(to) < 0.02, k.get_node("Tower").global_position)
	m.goes("tower", tower.translated(Vector3(0, 0, -20)))
	m.goes("bench", bench)
	m.goes("tower", tower)


func _packed() -> void:
	var before := {}
	for it in k.items:
		before[it] = it.global_position
	m.all_go({mortar = m.stands("rice"), rice = m.stands("mortar")})
	check("two stand where the other one stood", m.stands("rice").origin.distance_to(m.first("mortar").origin) < 0.001 and m.stands("mortar").origin.distance_to(m.first("rice").origin) < 0.001)
	m.unpack({})
	await wait(0.1)
	var gone := before.keys().filter(func(it: Item) -> bool: return is_instance_valid(it) and not it is Haul and it.global_position.distance_to(before[it]) > 0.03)
	check("a new game: both go home, each with its own things", gone.is_empty(), gone.map(func(it: Item) -> Array: return [it.kind, before[it], it.global_position]))
	var to := {pantry = flat(-4.4, 0.6, 250), rice = flat(-4.6, -2.2, 150), oven = flat(4.4, 4.0, -70)}
	var was := {}
	for s: String in to:
		was[s] = m.stands(s)
		m.goes(s, to[s])
	var w := k.whole()
	var things := {}
	for it in k.items:
		things[it.id] = it.global_transform
	for s: String in to:
		m.goes(s, was[s])
	check("everything is where it was in a new game", _moved().is_empty(), _moved())
	k.become(w)
	await wait(0.1)
	for s: String in to:
		check("the saved game puts it there again: " + s, m.stands(s).origin.distance_to(to[s].origin) < 0.001 and absf(wrapf(m.stands(s).basis.get_euler().y - to[s].basis.get_euler().y, -PI, PI)) < 0.001, m.stands(s))
	var worst := 0.0
	var who := ""
	for it in k.items:
		if things.has(it.id) and it.global_position.distance_to(things[it.id].origin) > worst:
			worst = it.global_position.distance_to(things[it.id].origin)
			who = "%s %d" % [it.kind, it.id]
	check("with everything on it", worst < 0.03, [worst, who])
	var kept := m.keep()
	for s: String in to:
		m.goes(s, was[s])
	m.kept(JSON.parse_string(JSON.stringify(kept)))
	check("also in another version of the game", _moved().size() == 3, _moved())
	var elder := kept.duplicate(true)
	elder.erase("plan")
	m.kept(elder)
	check("a save from before the camp was laid out anew: all at its first place", _moved().is_empty(), _moved())
	for s: String in to:
		m.goes(s, was[s])


## Hassan: "he reaches and first touches the middle of the fire, and this is not realistic". From the press until it is up no hand may be over anything but its edge
func _not_in_the_fire() -> void:
	for s: String in Moves.ALL:
		if not m.here(s):
			continue
		var p := m._cook_at(s)
		var at := m.stands(s).origin
		var worst := 0.0
		var seen := 0
		var where := []
		var hull := m.hull_of(s)
		for aside: float in [0.0, 0.35, -0.35, INF]:
			for h: float in [0.95, 0.75, 0.55, 0.35, 0.15]:
				if aside == INF:                             # not by looking at its middle: then wherever it can be held
					if seen:
						break
					await go_to(s)
				else:
					await stand(p.x, p.y, Vector3(at.x, h, at.z) + Basis(Vector3.UP, m.stands(s).basis.get_euler().y).x * aside)
					await wait(0.12)
				if f.job != "lift" or m.cart.of(f._hit.get("collider")) or m.which(Vector2(f._hit.position.x, f._hit.position.z)) != s:
					continue
				seen += 1
				if seen > 7:
					continue
				f.grip = true
				for i in 40:
					await get_tree().process_frame
					var inv := m.stands(s).affine_inverse()
					for n in c.hands:
						var q := inv * n.shown.origin
						var g: Vector3 = inv * (f._job._edge[n.side] as Transform3D).origin if f._job and not m.up.has(s) and f._job._edge.has(n.side) else n.grip.origin      # an oven is no box: where it is held may be behind its step
						var d := depth(hull, Vector2(q.x, q.z)) - depth(hull, Vector2(g.x, g.z))
						if q.y < Moves.ALL[s].holds + 0.30 and d > worst:
							worst = d
							where = [i, n.side, q.snappedf(0.01), g.snappedf(0.01), m.up.has(s), h, aside]
				f.grip = false
				for n in c.hands:
					if n.held:
						k.release(n)
				await wait(0.3)
		check("%s: no hand goes further in than where it holds it" % s, worst < 0.08 and seen > 0, [worst, "%d looks" % seen, where])


## how far inside an outline a point is, 0 outside
static func depth(hull: PackedVector2Array, p: Vector2) -> float:
	if not Geometry2D.is_point_in_polygon(p, hull):
		return 0.0
	var least := INF
	for i in hull.size():
		least = minf(least, p.distance_to(Geometry2D.get_closest_point_to_segment(p, hull[i], hull[(i + 1) % hull.size()])))
	return least


## a table of their own goes away with the fires and the knives on it, for friends and the saved game too
func _with_pieces() -> void:
	var o := m.cart
	var first := _stand_all()
	o.lift("pan")                                            # the pan stands on the knives' table now
	o.put("pan", Transform3D(o.line("pan").at.basis, Places.on_table("cutting", 0.74, -0.05, Kitchen.TOP)))
	var to := {cutting = flat(3.2, -2.9, 75), stoves = flat(-3.6, -7.4, -60)}
	for s: String in to:
		m.goes(s, to[s])
	await wait(0.4)
	var by := {}
	for piece: String in ["rest_2", "breads", "pan"]:
		by[piece] = "cutting"
	for piece: String in ["pot_2", "burgers", "irons", "eggs"]:
		by[piece] = "stoves"
	for piece: String in by:
		var at: Transform3D = o.line(piece).at
		check("%s stands on the table that went away" % piece, m.gap(by[piece], Vector2(at.origin.x, at.origin.z)) == 0.0, at.origin)
		check("  and so do both hands that would lift it", o.haul(piece).global_position.distance_to(at.origin) < 0.01 or piece == "pan", o.haul(piece).global_position)
	var bed: Vector3 = o.line("pot_2").at.origin
	check("the second pot is on its fire", Embers.BEDS[1].distance_to(bed) < 0.01 and k.of("pot").any(func(p: Item) -> bool: return Vector2(p.global_position.x - bed.x, p.global_position.z - bed.z).length() < 0.05), [Embers.BEDS[1], bed])
	var p := m.pack()
	check("only the pan is noted down: the others are where they belong", p.cart.pieces.keys() == ["pan"] and p.has("cutting") and p.has("stoves"), p.cart.pieces.keys())
	var there := _stand_all()
	var w := k.whole()
	m.unpack({})
	await wait(0.3)
	check("a new game: all at home again", _far(first, _stand_all())[0] < 0.01, _far(first, _stand_all()))
	k.become(w)
	await wait(0.3)
	check("a friend who comes later has them where I have them", _far(there, _stand_all())[0] < 0.01, _far(there, _stand_all()))
	m.unpack({})
	m.kept(JSON.parse_string(JSON.stringify(m.keep())))
	await wait(0.2)
	o.lift("pot_2")                                          # somebody holds the pot while the table under it is moved, and leaves
	m.goes("stoves", to.stoves)
	var base: Transform3D = o.up.pot_2.base
	check("whoever holds a pot can still put it back on its table", m.gap("stoves", Vector2(base.origin.x, base.origin.z)) == 0.0, base.origin)
	o.put("pot_2", base)
	m.unpack({})
	await wait(0.2)
	check("and all is as it was", _far(first, _stand_all())[0] < 0.02, _far(first, _stand_all()))


func _stand_all() -> Dictionary:
	var out := {}
	for piece: String in OnCart.ALL:
		if m.cart.here(piece):
			out[piece] = m.cart.line(piece).at.origin
	for it in k.items:
		if it.shelved and not it is Haul and not it is Trug:
			out[it.id] = it.global_position
	return out


func _far(a: Dictionary, b: Dictionary) -> Array:
	var worst := [0.0, ""]
	for w: Variant in a:
		if b.has(w) and a[w].distance_to(b[w]) > worst[0]:
			worst = [a[w].distance_to(b[w]), w, a[w], b[w]]
	return worst


func _moved() -> Array:
	return m.pack().keys().filter(func(s: String) -> bool: return s in Moves.ALL)


## Every station goes far away, and then nothing that anybody keeps in a variable may still lie where it stood
func _nobody_remembers() -> void:
	for s: String in Moves.ALL:
		if not m.here(s):
			continue
		var old := m.stands(s)
		var loose := m.loose(s)                              # whoever carries it takes these along, like a tray, and nobody carries it here
		_edge = m.lift(s).hull
		m.put(s, old)
		_where = old
		m.put(s, Transform3D(Basis(Vector3.UP, 0.7), Vector3(40, 0, 0)) * old)
		await wait(0.5)
		_seen.clear()
		_found.clear()
		for n in k.get_children():
			if not n is Cook and n != m and not n in loose:
				_search(n, "%s %d" % [n.kind, n.id] if n is Item else str(n.name), 0)
			if n is Item and n.mine():                       # asked only while somebody else moves it, and set anew then
				_found.erase("%s %d._goal" % [n.kind, n.id])
		for known: String in FINE:
			for q: String in _found.keys():
				if q.match(known):
					_found.erase(q)
		check(s + ": nobody thinks it is still there", _found.is_empty(), _found)
		m.put(s, old)
		await wait(0.1)


## what lies there and has nothing to do with the station
const FINE := ["Evening._fresh*", "*.home", "*liquid_sounds.gd*", "bigladle*", "Cat*", "*cat*", "Guests*", "haul *", "cauldron *._was*", "trug *._from", "Liquids/embers.gd._begin*", "Liquids/drops.gd._spots*", "*sauce.gd._was", "*surface.gd._said*",
	"Frying._bed*", "Frying/pool.gd stands", "Frying/pan_sounds.gd*", "@Node@*._seen{}"]      # three are only for as long as something is carried, `_was` is a place in its pan, and an empty pan looks for its oil, its sounds and its bed only when something is in it again. The last is core/shades.gd, which looks anew when a thing is elsewhere
var _seen := {}
var _found := {}
var _where: Transform3D
var _edge: PackedVector2Array


func _there(p: Vector3) -> bool:
	if not p.is_finite() or absf(p.y) > 2.6 or Vector2(p.x, p.z).length() < 1.6:
		return false
	var q := _where.affine_inverse() * p
	return Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), _edge)


func _search(o: Object, path: String, deep: int) -> void:
	if o == null or not is_instance_valid(o) or _seen.has(o.get_instance_id()) or deep > 5 or o is Moves:
		return
	_seen[o.get_instance_id()] = true
	if o is Node3D and _there(o.global_position):
		_found[path + " stands"] = o.global_position
	if o.get_script():
		for p in o.get_property_list():
			if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				_value(o.get(p.name), path + "." + p.name, deep)
	if o is Node:
		for n in o.get_children():
			if not n is Item and not n is Cook:
				_search(n, path + "/" + (str(n.get_script().resource_path.get_file()) if n.get_script() else str(n.get_class())), deep)


func _value(v: Variant, path: String, deep: int) -> void:
	match typeof(v):
		TYPE_VECTOR3:
			if _there(Vector3(v.x, 0, v.y) if "block" in path else v):      # a block is x, z and how wide
				_found[path] = v
		TYPE_VECTOR2:
			if _there(Vector3(v.x, 0, v.y)):
				_found[path] = v
		TYPE_TRANSFORM3D:
			if _there(v.origin):
				_found[path] = v.origin
		TYPE_ARRAY:
			for i in mini(v.size(), 60):
				_value(v[i], path + "[]", deep + 1)
		TYPE_DICTIONARY:
			for i: Variant in v.keys().slice(0, 60):
				_value(v[i], path + "{%s}" % (i if i is String else ""), deep + 1)
		TYPE_PACKED_VECTOR3_ARRAY:
			if v.size() and _there(v[0]):
				_found[path] = v[0]
		TYPE_OBJECT:
			if v is RefCounted and v.get_script():
				_search(v, path + ">" + v.get_script().resource_path.get_file(), deep + 1)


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
