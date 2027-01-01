extends Node
## Food in the frying pan: it falls in, lies still, slides, is thrown and caught, by mouse and by finger, and tips out.
##   godot --headless --fixed-fps 60 res://tests/pan.tscn          also at 30
##   godot --headless --fixed-fps 60 res://tests/pan.tscn -- _flick      only one of them

var main := Main.new()
var k: Kitchen
var f: FlatHands
var fry: Frying
var pan: Item
var t: Tumble
var bad := 0
var good := 0


func _ready() -> void:
	OnTable.before()
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	f = k.flat
	fry = k.get_node("Frying")
	pan = InPan.pan(k)
	t = fry.pans[pan.id]
	await wait(0.8)
	var only := OS.get_cmdline_user_args()
	for c: Callable in [_falls_in, _flick, _hard, _one_big, _shake, _click_takes_it, _tips_out, _by_finger, _finger_fries, _costs, _slice_turns, _fries, _too_full, _sticks, _oil_stands, _pours, _told,
			_turner_turns, _turner_turns_big, _turner_pushes, _turner_lifts,
			_egg_cracks, _egg_in_tomatoes, _egg_sets, _egg_cold, _egg_turned, _egg_slides_out, _eggs_share, _egg_scrambled, _egg_beaten, _egg_dropped, _egg_nest,
			_falafel_shaped, _falafel_fries, _falafel_falls_apart, _falafel_cut,
			_chopped_spreads, _chopped_golden, _chopped_mince, _chopped_out,
			_makhlama, _makhlama_turned, _makhlama_scrambled,
			_catches_fire, _lid_puts_it_out, _water_on_it, _lid_cooks, _spits,
			_onto_a_plate, _two_onto_a_plate, _onto_the_board, _egg_hangs,
			_butter, _butter_cold, _butter_in_soup, _saved]:
		if only and String(c.get_method()) not in only:
			continue
		await _fresh()
		await c.call()
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


func _fresh() -> void:
	f.grip = false
	f.walk = Vector2.ZERO
	await wait(0.3)
	if f.hand().held:
		k.release(f.hand())
	k.tidy()
	for it in k.items.duplicate():
		if it is Food and it.root != it.id:
			k.vanish(it)
	k.my_cook().place = Vector2(0.30, -1.05)
	k.my_cook().yaw = k.my_cook().table_yaw()
	await wait(0.6)


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(what: String, ok: bool, more: Variant = "") -> void:
	good += int(ok)
	bad += int(not ok)
	print("%s %s  %s" % ["fine  " if ok else "WRONG ", what, more])


func look() -> void:
	for i in 20:
		f.look_to(pan.global_position + Vector3.UP * 0.02)
		await get_tree().process_frame


## the hand goes this far in heights of the picture, y away from you
func move(way: Vector2, secs: float) -> void:
	var s := 0.0
	while s < secs:
		var dt := minf(get_process_delta_time(), secs - s)      # as far in all on a slow screen as on a fast one
		f.drag += Vector2(way.x, -way.y) * dt / secs
		s += maxf(dt, 0.0001)
		await get_tree().process_frame


## presses, flicks, watches, and gives back how high everything flew: [highest, how many flew, how many fell beside, seconds until all was calm]
func flick(far: float, secs: float) -> Dictionary:
	await look()
	var down := {}
	for b in t.bits:
		down[b.id] = b.side
	var n := t.bits.size()
	f.grip = true
	await wait(0.35)
	await move(Vector2(0, far), secs)
	f.grip = false
	var high := 0.0
	var flew := {}
	var s := 0.0
	while s < 2.5 and (f.state == FlatHands.WORK or t.awake or s < 0.4):
		if "trace" in OS.get_cmdline_user_args():
			var j: HandJob = f._job
			print("  %.3f state %d job %s js %s fast %.2f most %.2f y %.3f dip %.2f pv %.2f by %.3f bv %.2f air %.2f awake %s" % [s, f.state, f.job, j._state if j and "_state" in j else -1, j._fast if j and "_fast" in j else 0.0, j._most if j and "_most" in j else 0.0, pan.global_position.y - 1.062, j._dip if j and "_dip" in j else 0.0, t.speed.y, t.bits[0].at.origin.y - 1.062, t.bits[0].v.y, t.bits[0].air, t.awake])
		for b in t.bits:
			var y := b.at.origin.y - fry.coals.position.y - PanCoals.TALL
			high = maxf(high, y)
			if b.air > 0.06:
				flew[b.id] = true
		s += get_process_delta_time()
		await get_tree().process_frame
	var turned := 0
	for b in t.bits:
		turned += int(down.get(b.id, b.side) != b.side)
	return {high = high, flew = flew.size(), lost = n - t.bits.size(), secs = s, turned = turned, all = n}


func deepest() -> float:
	var worst := 0.0
	for b in t.bits:
		var l := t.now.affine_inverse() * b.at.origin
		worst = maxf(worst, t.ground(Vector2(l.x, l.z).length()).x - l.y)
	return worst


## how far the worst corner of a slice comes out on the other side of the pan's wall, metres
func through() -> float:
	var worst := 0.0
	for b in t.bits:
		var o := k.thing(b.id) as Food
		var at := t.now.affine_inverse() * o.global_transform
		for q: Vector3 in o.lump.p:
			var l := at * (q - o.mid)
			var r := Vector2(l.x, l.z).length()
			if r < t.brim.x:
				if t.ground(r).x - l.y > 0.006 and "trace" in OS.get_cmdline_user_args():
					print("  %d %s mm at %s, middle %s, half %s, axes %s %s, side %d under %s" % [b.id, o.kind, l * 1000, t.now.affine_inverse() * b.at.origin * 1000, b.half * 1000, b.at.basis.x, b.at.basis.y, b.side, b.under])
				worst = maxf(worst, t.ground(r).x - l.y)
			elif l.y < t.brim.y:                              # right through it
				worst = maxf(worst, minf(t.brim.y - l.y, r - t.brim.x + 0.006))
	return worst


## how far a piece could still fall before its corners meet the iron or another piece, metres: the worst one
func hovers() -> float:
	var low := {}
	var inv := t.now.affine_inverse()
	var clouds := {}
	for b in t.bits:
		var o := k.thing(b.id) as Food
		var at := inv * o.global_transform
		var pts := PackedVector3Array()
		var mid := at * (o.lump.middle - o.mid)
		var skip := maxi(1, o.lump.p.size() / 14)
		for i in range(0, o.lump.p.size(), skip):
			var l := at * (o.lump.p[i] - o.mid)
			pts.append(l)
			pts.append(l.lerp(mid, 0.5))
		clouds[b.id] = pts
	var worst := 0.0
	for a: int in clouds:
		var gap := 1.0
		for l: Vector3 in clouds[a]:
			gap = minf(gap, l.y - t.ground(minf(Vector2(l.x, l.z).length(), t.brim.x)).x)
		for o: int in clouds:
			if o != a:
				for l: Vector3 in clouds[a]:
					for m: Vector3 in clouds[o]:
						if absf(l.x - m.x) < 0.012 and absf(l.z - m.z) < 0.012 and l.y > m.y - 0.006:
							gap = minf(gap, maxf(0.0, l.y - m.y))
		worst = maxf(worst, gap)
	return worst


# ----------------------------------------------------------------

func _falls_in() -> void:
	var all := InPan.dinner(k)
	await wait(2.5)
	check("everything that falls in stays in", t.bits.size() == all.size(), "%d of %d" % [t.bits.size(), all.size()])
	check("it comes to rest", not t.awake, InPan.lies(t))
	check("nothing sinks through the iron", deepest() < 0.0005, deepest())
	check("no slice sticks through the wall", through() < 0.010, through())
	var air := hovers()
	check("nothing hangs in the air", air < 0.018, air)
	check("the pan is no soup", not k.get_node("Liquids").wet(pan))


func _flick() -> void:
	var all := InPan.dinner(k)
	await wait(2.0)
	var turned := 0
	var lost := 0
	for go: Array in [[0.20, 0.12], [0.30, 0.12], [0.25, 0.08]]:
		var r := await flick(go[0], go[1])
		turned += r.turned
		lost += r.lost
		check("a flick throws it %s" % [go], r.high > 0.09 and r.high < 0.6 and r.flew > all.size() * 0.7, r)
		check("no slice sticks through the wall", through() < 0.010, through())
		var air := hovers()
		check("nothing hangs in the air", air < 0.018, air)
		check("the pan stands on its fire again", pan.holders.is_empty() and pan.global_position.distance_to(Places.on_counter("pan").origin + Vector3.UP * PanCoals.TALL) < 0.01, pan.global_position)
	check("all of it lands in the pan again, one slice may miss it", lost <= 1, lost)
	check("a good part has turned over each time", turned > all.size() * 0.9, "%d in three tosses, of %d" % [turned, all.size()])


func _hard() -> void:
	InPan.dinner(k)
	await wait(2.0)
	var r := await flick(0.8, 0.12)
	check("a wild one goes high", r.high > 0.28, r)


func _one_big() -> void:
	var m := InPan.whole(k, "meat")[0]
	var some := InPan.cut(k, m, 0.022)
	var one: Array[Food] = [some[1]]
	InPan.fill(k, one)
	await wait(2.0)
	var b: Tumble.Bit = t.bits[0]
	var turns := 0
	for i in 6:
		var was := b.side
		var r := await flick(0.24, 0.10)
		turns += int(b.side != was)
		print("   %s side %d to %d lies %s" % [r, was, b.side, InPan.lies(t)])
	check("a slice of beef turns over when it is thrown", turns >= 5, "%d of 6" % turns)
	check("and never leaves the pan", t.bits.size() == 1)


func _shake() -> void:
	InPan.dinner(k)
	await wait(2.0)
	await look()
	var was := InPan.lies(t)
	f.grip = true
	await wait(0.3)
	var most := 0.0
	for i in 6:
		await move(Vector2(0.22 if i % 2 else -0.22, 0), 0.18)
		for b in t.bits:
			most = maxf(most, b.at.origin.y - Places.on_counter("pan").origin.y - PanCoals.TALL)
	f.grip = false
	await wait(0.8)
	check("shaking slides it about, nothing flies", most < 0.12, most)
	check("it lies otherwise than before", InPan.lies(t) != was)
	check("nothing is lost", t.out.is_empty() and t.bits.size() > 8, t.bits.size())


func _click_takes_it() -> void:
	InPan.dinner(k)
	await wait(2.0)
	var n := t.bits.size()
	await look()
	f.grip = true
	await wait(0.05)
	f.grip = false
	for i in 30:
		if "trace" in OS.get_cmdline_user_args():
			print("  %d tilt %.2f at %s feel %.2f bits %d state %d speed %.2f spin %s" % [i, t.now.basis.y.angle_to(Vector3.UP), t.now.origin, t.feel, t.bits.size(), f.state, t.speed.length(), t.spin])
		await get_tree().process_frame
	check("a click takes the pan", f.hand().held == pan, f.state)
	k.my_cook().yaw += 1.2
	await wait(0.4)
	f.walk = Vector2(-1, 0)
	await wait(0.8)
	f.walk = Vector2.ZERO
	await wait(0.6)
	check("nothing falls out on the way", t.bits.size() == n, "%d of %d" % [t.bits.size(), n])


func _tips_out() -> void:
	InPan.dinner(k)
	await wait(2.0)
	var n := t.bits.size()
	await look()
	f.grip = true
	await wait(0.05)
	f.grip = false
	await wait(0.5)
	var bowl: Item = null
	for it in k.items:
		if it.kind == "bowl" and (bowl == null or it.global_position.distance_to(pan.global_position) < bowl.global_position.distance_to(pan.global_position)) and k.riders(it).is_empty():
			bowl = it
	k.my_cook().place = Vector2(bowl.global_position.x + 0.25, -1.05)
	for i in 30:
		f.look_to(bowl.global_position + Vector3.UP * 0.04)
		await get_tree().process_frame
	check("over a bowl it wants to pour", f.job == "pour", f.job)
	if "trace" in OS.get_cmdline_user_args():
		k.left.connect(func(o: Item, _p: Item, into: Item) -> void: print("  out %s by %s into %s v %s tilt %.2f" % [o.global_position - bowl.global_position, o.id, into.kind if into else "nothing", o.linear_velocity, t.now.basis.y.angle_to(Vector3.UP)]))
	f.grip = true
	await wait(0.4)
	await move(Vector2(0, -0.6), 0.8)
	await wait(1.6)
	f.grip = false
	await wait(0.8)
	var got := k.riders(bowl).size()
	check("the pan is empty", t.bits.is_empty(), t.bits.size())
	check("most of it is in the bowl", got > n * 0.7, "%d of %d" % [got, n])


func _finger(p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = p
	e.pressed = down
	main.touch._unhandled_input(e)


## a finger comes down on the pan, waits, and flicks up that far in heights of the glass
func _by_finger() -> void:
	InPan.dinner(k)
	await wait(2.0)
	main.hud.touch = true
	main.hud.cooking(true)
	for far: float in [0.18, 0.28]:
		await look()
		var n := t.bits.size()
		var at := k.my_cook().camera.unproject_position(pan.global_position) / Vector2(main.view.view.size) * main.view.size
		_finger(at, true)
		await wait(0.3)
		var s := 0.0
		while s < 0.11:
			var dt := minf(get_process_delta_time(), 0.11 - s)
			var e := InputEventScreenDrag.new()
			e.relative = Vector2(0, -far * main.view.size.y * dt / 0.11)
			at += e.relative
			e.position = at
			main.touch._unhandled_input(e)
			s += dt
			await get_tree().process_frame
		_finger(at, false)
		var high := 0.0
		s = 0.0
		while s < 2.4:
			for b in t.bits:
				high = maxf(high, b.at.origin.y - Places.on_counter("pan").origin.y - PanCoals.TALL)
			s += get_process_delta_time()
			await get_tree().process_frame
		check("a finger that flicks %.2f throws it" % far, high > 0.12 and high < 0.6, high)
		check("and it is caught", t.bits.size() >= n - 1, "%d of %d" % [t.bits.size(), n])
	main.touch.used = false
	main.hud.touch = false
	f.by_finger = false


var _tip := Vector2.ZERO           # where the finger is


func finger_at(p: Vector3) -> void:
	for i in 25:
		f.look_to(p)
		await get_tree().process_frame
	_tip = k.my_cook().camera.unproject_position(p) / Vector2(main.view.view.size) * main.view.size
	_finger(_tip, true)


func finger_moves(way: Vector2, secs: float) -> void:
	var s := 0.0
	while s < secs:
		var dt := minf(get_process_delta_time(), secs - s)
		var e := InputEventScreenDrag.new()
		e.relative = Vector2(way.x, -way.y) * main.view.size.y * dt / secs
		_tip += e.relative
		e.position = _tip
		main.touch._unhandled_input(e)
		s += dt
		await get_tree().process_frame


## everything else one does at the pan, with a finger on glass
func _finger_fries() -> void:
	await hot(0.6, 12.0)
	main.hud.touch = true
	main.hud.cooking(true)
	var shell := store_egg()
	await finger_at(shell.global_position)
	await wait(0.08)
	_finger(_tip, false)
	await wait(1.0)
	check("a tap takes the egg", f.hand().held == shell, f.hand().held)
	await finger_at(pan.global_position + Vector3(0, 0.02, 0))
	await wait(0.5)
	await finger_moves(Vector2(0, -0.26), 0.5)
	await wait(0.4)
	_finger(_tip, false)
	await wait(0.8)
	var e: Egg = eggs()[0] if eggs() else null
	check("pressed and pulled down, it is in the pan and whole", e != null and not e.broken and t.bits.size() == 1, t.bits.size())
	if e == null:
		return
	await fry_on(16.0)
	await finger_at(thing("pan_turner").global_transform * Vector3(0, 0.122, 0.235))
	await wait(0.08)
	_finger(_tip, false)
	await wait(1.0)
	check("a tap takes the turner", f.hand().held == thing("pan_turner"), f.hand().held)
	var side := t.find(e.id).side
	await finger_at(t.find(e.id).at.origin)
	await wait(0.08)
	_finger(_tip, false)
	await wait(1.6)
	check("a tap on the egg turns it over", t.find(e.id) != null and t.find(e.id).side != side, "%d %d" % [side, t.find(e.id).side])
	await finger_at(t.find(e.id).at.origin)
	await wait(1.1)
	_finger(_tip, false)
	await wait(0.6)
	check("held still it comes up on the blade", e in f.hand().held.cargo, f.hand().held.cargo)
	main.touch.used = false
	main.hud.touch = false
	f.by_finger = false


## what one drawn frame costs on this machine, thousandths of a second. A weak phone needs six to ten times as long
func _costs() -> void:
	InPan.dinner(k, 3)
	await wait(2.0)
	var times: Array[float] = []
	var over := pan.global_transform
	for i in 150:
		var at := over
		at.origin.y += 0.02 * sin(i * 0.9)                    # shaken all the time, so nothing ever lies still
		var from := Time.get_ticks_usec()
		t.frame(at, 1.0 / 60.0)
		times.append((Time.get_ticks_usec() - from) / 1000.0)
	times.sort()
	print("%d pieces in movement: usual %.2f ms, 95 of 100 under %.2f ms" % [t.bits.size(), times[75], times[142]])
	await wait(2.5)
	var from := Time.get_ticks_usec()
	for i in 200:
		t.frame(over, 1.0 / 60.0)
	print("lying still: %.3f ms" % ((Time.get_ticks_usec() - from) / 200000.0))
	check("cheap enough", times[75] < 2.0 and t.bits.size() > 20, times[75])


# ---------------------------------------------------------------- heat, oil, browning

func iron() -> Skillet:
	return fry.irons[pan.id]


func soups() -> Liquids:
	return k.get_node("Liquids")


func oil(ml: float) -> void:
	soups().fill(pan, {oil = ml}, 20.0)
	await wait(0.2)


## two sides, each until it is brown
func _fries() -> void:
	iron().heat = 0.7
	await oil(30.0)
	var some := InPan.cut(k, InPan.whole(k, "meat")[0], 0.016).slice(1, 2)
	InPan.fill(k, some)
	await wait(1.5)
	var s := 0.0
	var b := t.bits[0]
	for o in t.bits:
		if not o.under:
			b = o
	var first := b.side
	var bubbled: float = iron().fizz.map(func(z: Vector4) -> float: return z.w).max()
	while fry.sears[b.id].brown[first] < 0.55 and s < 60.0:
		s += 0.25
		await wait(0.25)
	check("a slice of beef is brown below in 10 to 35 s", s > 10.0 and s < 35.0, "%.1f s, heat %.2f, done %.2f" % [s, iron().heat, fry.sears[b.id].done])
	check("and still raw on top", fry.sears[b.id].brown[(first + 3) % 6] < 0.12, fry.sears[b.id].brown)
	check("the oil bubbles around it", bubbled > 0.4, "%.2f" % bubbled)
	await flick(0.16, 0.10)
	await wait(1.0)
	var turned := t.bits.filter(func(o: Tumble.Bit) -> bool: return o.id == b.id)
	check("a toss turns it over", turned and turned[0].side == (first + 3) % 6)
	if "trace" in OS.get_cmdline_user_args():
		print("  after the toss: ", t.bits.map(func(o: Tumble.Bit) -> Array: return [o.id == b.id, o.side, o.under, ((t.now.affine_inverse() * o.at.origin) * 1000).round(), fry.sears[o.id].done]), " heat ", iron().heat, " oil ", iron().fat())
	await wait(s)
	if "trace" in OS.get_cmdline_user_args():
		print("  then: ", t.bits.map(func(o: Tumble.Bit) -> Array: return [o.id == b.id, o.side, o.under, ((t.now.affine_inverse() * o.at.origin) * 1000).round(), fry.sears[o.id].done]), " heat ", iron().heat, " oil ", iron().fat())
	var m := Morsels.at(k).of(k.thing(b.id))
	check("then it is done or nearly", m.done > 0.6 and m.done < 1.4, "done %.2f brown %.2f black %.2f how %s oil %s" % [m.done, m.brown, m.black, m.how, m.soaked])
	var d := Dish.of(k, pan)
	check("whoever judges it sees fried beef", d.get("what", "") == "fried" and d.get("kinds", {}).has("beef"), [d.get("what"), d.get("kinds"), d.get("word"), d.get("right")])


## a heap of wet food cools the iron and boils in its own water
func _too_full() -> void:
	iron().heat = 0.72
	await oil(15.0)
	InPan.fill(k, InPan.cut(k, InPan.whole(k, "mushroom")[0], 0.010))
	await wait(9.0)
	var few := iron().heat
	var n := t.bits.size()
	await _fresh()
	iron().heat = 0.72
	await oil(15.0)
	var all: Array[Food] = []
	for o in InPan.whole(k, "onion") + InPan.whole(k, "mushroom"):
		all += InPan.cut(k, o, 0.011, 1)
	InPan.fill(k, all)
	await wait(9.0)
	check("a few pieces leave the iron hot, a heap doesn't", few > 0.55 and iron().heat < few - 0.12, "%d: %.2f   %d: %.2f, %.1f ml of juice" % [n, few, t.bits.size(), iron().heat, iron().juice])


## dry iron holds it, fat lets it go
func _sticks() -> void:
	iron().heat = 0.6
	iron().greased = 0.0
	var some := InPan.cut(k, InPan.whole(k, "potato")[0] if InPan.whole(k, "potato") else InPan.whole(k, "mushroom")[0], 0.012)
	InPan.fill(k, some)
	await wait(6.0)
	var held := t.bits.filter(func(b: Tumble.Bit) -> bool: return b.glued).size()
	var down := t.bits.filter(func(b: Tumble.Bit) -> bool: return not b.under).size()      # the others lie on top of them, and can't stick
	check("without fat it sticks", held >= 1 and held >= down - 1, "%d of %d that touch the iron, %d pieces" % [held, down, t.bits.size()])
	var r := await flick(0.12, 0.12)
	check("a soft toss leaves what sticks fast", r.flew < r.all, "%d of %d flew" % [r.flew, r.all])
	r = await flick(0.42, 0.08)
	check("a hard one tears it off, and its crust stays on the iron", iron().crusts.size() >= 1, "%d flew, %d crusts" % [r.flew, iron().crusts.size()])
	await _fresh()
	iron().heat = 0.6
	await oil(20.0)
	InPan.fill(k, InPan.cut(k, InPan.whole(k, "mushroom")[0], 0.012))
	await wait(6.0)
	check("in fat nothing sticks", t.bits.all(func(b: Tumble.Bit) -> bool: return not b.glued))


## as much stands in it as was poured in, level and tipped
func _oil_stands() -> void:
	for ml: float in [8.0, 40.0, 380.0]:
		k.tidy()
		await wait(0.2)
		soups().brews[pan.id] = Brew.new({oil = ml})
		await wait(0.5)
		var p := iron().pool
		var had := 0.0
		for i in p._at.size():
			had += maxf(0.0, p.high - (p.up.x * p._at[i].x + p.up.z * p._at[i].z) / p.up.y - p._at[i].y) * p._area[i] * 1e6
		check("%.0f ml of oil stand in the pan" % ml, absf(had - ml) < 1.0 + ml * 0.03, "%.1f ml, %.1f mm deep in the middle" % [had, p.depth(0, 0) * 1000.0])


## the cruet pours into it, and tipped over a bowl it runs out again
func _pours() -> void:
	var cruet: Item = null
	for it in k.items:
		if it.kind == "oil_cruet":
			cruet = it
	check("the oil cruet is full", cruet != null and soups().brews[cruet.id].parts.get("oil", 0.0) > 300.0, soups().brews[cruet.id].parts if cruet else "none")
	if cruet == null:
		return
	k.grab(f.hand(), cruet, Grips.best(cruet.card, 1.0, Vector3(0.07, 0.09, 0), Vector3(0, 0, 1)))
	await wait(0.3)
	await look()
	f.grip = true
	await wait(0.4)
	await move(Vector2(0, -0.43), 0.4)
	if "trace" in OS.get_cmdline_user_args():
		for i in 24:
			await wait(0.05)
			print("  tip %.2f up %.2f in the cruet %.0f, in the pan %.1f, in the air %d" % [f._tip, cruet.global_basis.y.y, soups().brews[cruet.id].amount(), iron().fat(), soups()._falling.size()])
	else:
		await wait(1.2)
	var got := iron().fat()
	await move(Vector2(0, 0.43), 0.3)
	await wait(0.3)
	f.grip = false
	await wait(1.0)
	check("pouring from the cruet fills the pan", got > 15.0, "%.0f ml" % iron().fat())


## what the host knows, all know
func _told() -> void:
	iron().heat = 0.7
	await oil(30.0)
	InPan.dinner(k, 0.0)
	await wait(3.0)
	var w: Dictionary = fry.pack()
	check("a friend who comes later gets the iron, the browning and the places", w.irons.has(pan.id) and w.sears.size() == t.bits.size() and w.lies[pan.id].size() == t.bits.size() * Frying.EACH)
	fry.unpack(w)
	await wait(0.5)
	check("and it is the same", absf(iron().heat - w.irons[pan.id][0]) < 0.1 and t.bits.size() * Frying.EACH == w.lies[pan.id].size())


# ---------------------------------------------------------------- the turner

func thing(kind: String) -> Item:
	for it in k.items:
		if it.kind == kind:
			return it
	return null


func take(it: Item) -> void:
	for i in 20:
		f.look_to(it.global_position + Vector3.UP * 0.01)
		await get_tree().process_frame
	if "trace" in OS.get_cmdline_user_args():
		print("TAKE %s at %s: over %s job %s hit %s" % [it.kind, it.global_position, f.over.kind if f.over else "-", f.job, f._hit.get("collider")])
	f.grip = true
	await wait(0.05)
	f.grip = false
	await wait(0.7)
	if "trace" in OS.get_cmdline_user_args():
		print("GOT ", f.hand().held, " other ", f.cook.hands[1 - f.lead].held)


func look_at_bit(b: Tumble.Bit) -> void:
	for i in 20:
		f.look_to(b.at.origin)
		await get_tree().process_frame


func _turner_turns() -> void:
	InPan.fill(k, InPan.cut(k, InPan.whole(k, "meat")[0], 0.020).slice(1, 3))
	await wait(1.6)
	await take(thing("pan_turner"))
	check("it is in the hand", f.hand().held and f.hand().held.kind == "pan_turner")
	var over := 0
	for i in 6:
		var b: Tumble.Bit = t.bits[i % t.bits.size()]
		var other: Tumble.Bit = t.bits[(i + 1) % t.bits.size()]
		await look_at_bit(b)
		check("over the pan it wants to turn", f.job == "flip once", f.job) if i == 0 else null
		var was := [b.side, other.side]
		f.grip = true
		await wait(0.06)
		f.grip = false
		var high := 0.0
		var s := 0.0
		if "trace" in OS.get_cmdline_user_args():
			print("  before: %s" % [t.bits.map(func(o: Tumble.Bit) -> String: return "%s side %d under %s flat %.3f tall %.3f" % [((t.now.affine_inverse() * o.at.origin) * 1000).round(), o.side, o.under, o.flat, o.tall])])
		while s < 1.3:
			s += get_process_delta_time()
			high = maxf(high, b.at.origin.y - t.now.origin.y)
			if "each" in OS.get_cmdline_user_args() and s < 0.9:
				print("    %.2f at %s v %s w %s air %.2f over %.2f side %d js %d turner %s" % [s, ((t.now.affine_inverse() * b.at.origin) * 1000).round(), b.v.snappedf(0.01), b.w.snappedf(0.1), b.air, b.over_blade, b.side, f._job._state if f._job and "_state" in f._job else -1, ((t.now.affine_inverse() * thing("pan_turner").drawn().origin) * 1000).round()])
			await get_tree().process_frame
		over += int(b.side != was[0] and other.side == was[1])
		if "trace" in OS.get_cmdline_user_args():
			print("  side %d to %d, the other %d to %d, high %.3f, %s" % [was[0], b.side, was[1], other.side, high, f.hand().held.kind])
	check("a click turns one slice over and leaves the other", over >= 5, "%d of 6" % over)
	check("nothing is lost", t.bits.size() == 2)


## and whatever is big or long lands on its other side too, with one click. With `every`: every food there is
func _turner_turns_big() -> void:
	await take(thing("pan_turner"))
	var on := OnStation.new(k)
	var kinds: Array = ["meat", "tomahawk", "chicken_leg", "chicken_fillet", "brisket", "lamb_ribs", "trout", "sujuk", "aubergine"]
	if "every" in OS.get_cmdline_user_args():
		kinds = Cards.all.keys().filter(func(c: String) -> bool: return Cards.all[c].get("food", false))
	var back: Array[String] = []
	var n := 0
	for kind: String in kinds:
		for how: String in ["whole", "half"]:
			if not Cards.all.has(kind) or how == "half" and not Foods.has(kind):
				continue
			on.clean("pan")
			await wait(0.1)
			var some := on.pieces(kind, how, 1)
			await on.put("pan", some)
			if t.bits.is_empty() or t.bits[0].flat < 0.02 or t.bits[0].wet:
				on.clean("pan")
				for o in some:
					if is_instance_valid(o) and k.thing(o.id):
						k.vanish(o, false)
				continue
			var b: Tumble.Bit = t.bits[0]
			var was := b.side
			await look_at_bit(b)
			f.grip = true
			await wait(0.06)
			f.grip = false
			await wait(1.3)
			n += 1
			if b.side == was or t.find(b.id) == null:
				back.append("%s %s (%s)" % [kind, how, "gone" if t.find(b.id) == null else str((b.half * 1000).round())])
	on.clean("pan")
	check("big and long ones turn over too", back.is_empty() and n > 8, "%d of %d do not: %s" % [back.size(), n, ", ".join(back)])


func _turner_pushes() -> void:
	InPan.fill(k, InPan.cut(k, InPan.whole(k, "onion")[0], 0.014, 1))
	await wait(1.8)
	var n := t.bits.size()
	await take(thing("pan_turner"))
	for i in 20:
		f.look_to(pan.global_position + Vector3(0, 0.01, 0))
		await get_tree().process_frame
	var mean := func() -> Vector3:
		var m := Vector3.ZERO
		for b in t.bits:
			m += t.now.affine_inverse() * b.at.origin / t.bits.size()
		return m
	var before: Vector3 = mean.call()
	var way := pan.global_basis.inverse() * k.my_cook().facing().x
	var across := pan.global_basis.inverse() * k.my_cook().facing().z
	# those in the blade's way, and how many of them are on the right
	var right := func(some: Array) -> int: return some.filter(func(b: Tumble.Bit) -> bool: return (t.now.affine_inverse() * b.at.origin).dot(way) > 0.03).size()
	f.grip = true
	await wait(0.05)
	if "each" in OS.get_cmdline_user_args():
		var at := 0.0
		while at < 0.25:
			var dt := get_process_delta_time()
			f.drag += Vector2(-0.22, 0) * dt / 0.25
			at += dt
			await get_tree().process_frame
			if fmod(at + 0.0001, 1.0 / 60.0) < dt:
				var tu := thing("pan_turner")
				var side := k.my_cook().facing().x
				var o := tu.drawn().origin - pan.global_position
				print("   %.3f blade %.3f high %.3f state %d v %s in %d awake %s | %s" % [at, o.dot(side), o.y, f._job._state, (fry._blades[tu.id][1] as Vector3).snappedf(0.01), fry._in_here(pan).size(), t.awake, " ".join(t.bits.map(func(b: Tumble.Bit) -> String: return "%.0f/%.0f" % [(b.at.origin - pan.global_position).dot(side) * 1000, (b.at.origin - pan.global_position).y * 1000]))])
	else:
		await move(Vector2(-0.22, 0), 0.25)
	var left: Vector3 = mean.call()
	var blade: Vector3 = t.now.affine_inverse() * thing("pan_turner").drawn().origin
	var those: Array = t.bits.filter(func(b: Tumble.Bit) -> bool:
		var l := t.now.affine_inverse() * b.at.origin
		return absf((l - blade).dot(across)) < 0.045 and (l - blade).dot(way) > 0.02 and l.y < 0.035)
	var few: int = right.call(those)
	for i in 10:
		await move(Vector2(0.044, 0), 0.05)
		if "trace" in OS.get_cmdline_user_args():
			var side := k.my_cook().facing().x
			print("  blade %.3f | %s" % [(thing("pan_turner").global_position - pan.global_position).dot(side), " ".join(t.bits.map(func(b: Tumble.Bit) -> String: return "%.0f/%.0f" % [(b.at.origin - pan.global_position).dot(side) * 1000, (b.at.origin - pan.global_position).y * 1000]))])
	await wait(0.1)
	var many: int = right.call(those)
	f.grip = false
	await wait(0.6)
	check("swiped to the left, it goes to the left", (left - before).dot(way) < -0.04, (left - before).dot(way))
	check("and back again what lies in its way", those.size() >= 1 and many >= those.size() * 0.7, "%d of %d, then %d" % [few, those.size(), many])
	check("and stays in the pan", t.bits.size() == n, "%d of %d" % [t.bits.size(), n])
	check("nothing sticks through the iron", deepest() < 0.006, deepest())
	# a broad slice, shoved to all sides as fast as one likes
	for b in t.bits.duplicate():
		k.vanish(k.thing(b.id))
	InPan.fill(k, InPan.cut(k, InPan.whole(k, "meat")[0], 0.020).slice(1, 2))
	await wait(1.6)
	var far := []
	for i in 12:
		if t.bits.is_empty():
			break
		await look_at_bit(t.bits[0])
		f.grip = true
		await wait(0.05)
		await move(Vector2.from_angle(TAU * i * 5 / 12.0) * 0.5, 0.12 if i % 2 else 0.35)
		await wait(0.2)
		f.grip = false
		await wait(0.4)
		if t.bits:
			var l := t.now.affine_inverse() * t.bits[0].at.origin
			far.append(snappedf(Vector2(l.x, l.z).length(), 0.001))
	check("nor does a slice go over the rim", far.size() == 12, far)


func _turner_lifts() -> void:
	InPan.fill(k, InPan.cut(k, InPan.whole(k, "meat")[0], 0.020).slice(1, 3))
	await wait(1.6)
	var turner := thing("pan_turner")
	await take(turner)
	await look_at_bit(t.bits[0])
	f.grip = true
	if "trace" in OS.get_cmdline_user_args():
		for i in 50:
			var j: HandJob = f._job
			print("  state %d job %s js %s t %.2f under %s held %s cargo %d at %s" % [f.state, f.job, j.get("_state") if j else -1, j.get("_t") if j else 0.0, j.get("_under") if j else [], f.hand().held.kind if f.hand().held else "-", turner.cargo.size(), j.get("_at") if j else 0])
			await get_tree().process_frame
	await wait(0.9)
	f.grip = false
	await wait(0.5)
	check("held still it lifts the slice", turner.cargo.size() == 1 and t.bits.size() == 1, "%d on it, %d in the pan" % [turner.cargo.size(), t.bits.size()])
	var o: Item = turner.cargo[0] if turner.cargo else null
	if o == null:
		return
	await wait(0.4)
	check("it lies on the blade", (turner.global_transform.affine_inverse() * o.global_position).length() < 0.04, turner.global_transform.affine_inverse() * o.global_position)
	var bowl := thing("bowl#1")
	for it in k.items:
		if it.kind == "bowl" and it.global_position.x < 0.2 and it.global_position.x > -0.1:
			bowl = it
	for i in 30:
		f.look_to(bowl.global_position + Vector3.UP * 0.03)
		await get_tree().process_frame
	check("over a bowl it lays it down", f.job == "lay", f.job)
	f.grip = true
	await wait(0.05)
	f.grip = false
	await wait(1.4)
	check("the blade is empty", turner.cargo.is_empty(), turner.cargo.size())
	check("it lies in the bowl", o in k.riders(bowl), o.global_position - bowl.global_position)


# ---------------------------------------------------------------- eggs

func eggs() -> Array:
	return k.items.filter(func(o: Item) -> bool: return o is Egg and not o.is_queued_for_deletion())


func store_egg() -> Item:
	for it in k.items:
		if it is EggShell and it.shelved:
			return it
	return null


func egg_in(x: float, z: float, broken := false) -> Egg:
	var id := k.new_id()
	fry._open_now(-1, pan.id, id, pan.global_position + Vector3(x, 0.09, z), x * 40.0, broken, k.me())
	return k.thing(id)


func hot(h: float, oil := 6.0) -> void:
	fry.irons[pan.id].heat = h
	if oil > 0.0:
		k.get_node("Liquids").fill(pan, {oil = oil}, 20.0)
	await wait(0.1)


## as much faster than the clock as the pan still counts right: no picture longer than a tenth of a second
func hurry() -> float:
	return clampf(0.095 * Engine.get_frames_per_second() if DisplayServer.get_name() != "headless" else 0.095 / get_process_delta_time() * Engine.time_scale, 1.0, 8.0)


## it goes on frying, much faster than the clock
func fry_on(secs: float) -> void:
	var i: Skillet = fry.irons[pan.id]
	var h := i.heat
	for n in int(secs / 0.05):
		fry._run_eggs(pan, i, t.speed, 0.05)
		i.heat = h
		i.cook(0.05, fry.sears, k, fry._show)
	await wait(0.2)


## looks there, and opens the egg in the hand over it
func open_over(v: Item, high: float, far := 0.26, secs := 0.4) -> void:
	for n in 20:
		f.look_to(v.global_position + Vector3.UP * high)
		await get_tree().process_frame
	f.grip = true
	await wait(0.5)
	await move(Vector2(0, -far), secs)
	await wait(0.2)
	f.grip = false
	await wait(0.6)


func _egg_cracks() -> void:
	await hot(0.6)
	var one := store_egg()
	check("an egg lies on top of the nest", one != null)
	await take(one)
	check("it is in the hand", f.hand().held == one, f.hand().held)
	await look()
	check("over the pan it wants to crack", f.job == "crack", f.job)
	f.grip = true
	await wait(0.6)
	check("it knocked on the rim", one.cracked)
	check("but it is still closed", eggs().is_empty())
	f.grip = false
	await wait(0.3)
	check("let go, it waits in the hand with its crack", f.hand().held == one)
	f.grip = true
	await wait(0.1)
	await move(Vector2(0, -0.24), 0.45)
	await wait(0.2)
	f.grip = false
	await wait(0.5)
	check("pulled down, it opens and falls into the pan", eggs().size() == 1 and t.bits.size() == 1, eggs().size())
	check("gently: the yolk is whole", eggs().size() == 1 and not eggs()[0].broken)
	check("the hand is empty and ready", f.hand().held == null and f.state == FlatHands.FREE, f.state)
	check("the next egg came up in the nest", store_egg() != null)
	await take(store_egg())
	await open_over(pan, 0.02, 0.5, 0.03)
	check("torn open with a jerk, the yolk breaks", eggs().size() == 2 and eggs()[1].broken, eggs().size())


## tomatoes that gave all their juice: the pan is full of hot water then, but it is no pot to boil an egg in
func _egg_in_tomatoes() -> void:
	await hot(0.5, 10.0)
	InPan.fill(k, InPan.cut(k, OnStation.new(k).pieces("tomato", "whole")[0], 0.020))
	await wait(0.8)
	await fry_on(70.0)
	k.get_node("Liquids").fill(pan, {water = 60.0}, 90.0)
	await wait(0.2)
	check("the tomatoes gave sauce and juice", fry.irons[pan.id].sauce > 5.0 and fry.irons[pan.id].water() > 30.0, [fry.irons[pan.id].sauce, fry.irons[pan.id].water()])
	await take(store_egg())
	await look()
	check("an egg over them is to be opened, not boiled", f.job == "crack", f.job)
	await wait(0.5)
	check("the hand is somewhere", f.hand().held != null and f.hand().held.global_transform.is_finite())
	await open_over(pan, 0.02, 0.5)
	await wait(0.5)
	check("and it lies between them", eggs().size() == 1 and eggs()[0].global_transform.is_finite(), eggs().size())
	var c: Color = fry.irons[pan.id].pool.mat.get_shader_parameter("tint")
	check("the juice round it is red or golden, never green", c.r > c.g, c)


func _egg_sets() -> void:
	await hot(0.62)
	var e := egg_in(0, 0)
	await wait(1.0)
	check("it has run out flat", e.broad() > 0.038 and e.broad() < 0.065, e.broad())
	check("still raw", e.doneness() < 0.4, e.doneness())
	await fry_on(3.0)
	check("its edge sets before its middle", e.edge() > e.mid + 0.2, [e.edge(), e.mid])
	await fry_on(10.0)
	check("after a quarter of a minute the white is set and the yolk still runs", e.doneness() > 0.75 and e.firm < 0.4, [e.doneness(), e.firm])
	check("now it is a thing that slides", not e.wet and not t.bits[0].wet)
	check("with some brown lace", e.brown() > 0.1 and e.brown() < 0.6, e.brown())
	await wait(0.6)
	check("whoever judges it sees fried egg", str(fry.eats(pan)).contains("egg_yolk"), str(fry.eats(pan)).left(180))
	await fry_on(70.0)
	check("forgotten, it burns", e.brown() > 0.8 and e.firm > 0.9, [e.brown(), e.firm])


func _egg_cold() -> void:
	await hot(0.1)
	var e := egg_in(0, 0)
	await wait(0.4)
	await fry_on(20.0)
	check("on cold iron it stays raw", e.doneness() < 0.1 and e.wet, e.doneness())


func _egg_turned() -> void:
	var good_ := 0
	var broke := 0
	for n in 5:
		await _fresh()
		await hot(0.6)
		var e := egg_in(0.01 * n - 0.02, 0.0)
		await wait(0.3)
		await fry_on(14.0)
		await flick(0.24, 0.16)
		await wait(0.3)
		good_ += int(t.bits.size() == 1 and e.turned)
		broke += int(e.broken)
	check("a toss turns a fried egg over", good_ >= 4, "%d of 5, %d yolks broke" % [good_, broke])
	check("mostly the yolk stays whole", broke <= 2, broke)


func _egg_slides_out() -> void:
	await hot(0.6)
	var e := egg_in(0, 0)
	await wait(0.3)
	await fry_on(14.0)
	var b := thing("bowl")
	await take(pan)
	for n in 20:
		f.look_to(b.global_position + Vector3.UP * 0.04)
		await get_tree().process_frame
	f.grip = true
	await wait(0.2)
	await move(Vector2(0, -0.5), 1.0)
	await wait(1.6)
	f.grip = false
	await wait(0.6)
	var d := e.global_position - b.global_position
	check("tipped over a bowl the egg lands there in one piece", t.bits.is_empty() and Vector2(d.x, d.z).length() < 0.09, d)


func _eggs_share() -> void:
	await hot(0.6)
	var all := []
	for p: Vector2 in [Vector2(-0.01, 0.02), Vector2(0.02, 0.02), Vector2(0.0, -0.02), Vector2(0.01, 0.0)]:
		all.append(egg_in(p.x, p.y))
		await wait(0.4)
	await wait(1.0)
	var least := 1.0
	for a in 4:
		for b in a:
			least = minf(least, t.bits[a].at.origin.distance_to(t.bits[b].at.origin))
	check("four eggs on one spot make room for each other", least > 0.055, least)
	await fry_on(16.0)
	await wait(1.0)
	check("all four stay four", t.bits.size() == 4 and all.all(func(e: Egg) -> bool: return not e.wet and not e.broken), t.bits.size())
	check("and none sticks through the pan", deepest() < 0.004, deepest())


func _egg_scrambled() -> void:
	await hot(0.62)
	egg_in(0, 0)
	egg_in(0.05, 0.03)
	await wait(0.4)
	await take(thing("pan_turner"))
	await look()
	f.grip = true
	await wait(0.1)
	for n in 40:
		await move(Vector2(-0.2 if n % 2 else 0.2, 0.06 * sin(n * 1.0)), 0.3)
		if n > 12 and eggs().is_empty():
			break
	f.grip = false
	await wait(0.6)
	var curds := k.items.filter(func(o: Item) -> bool: return o is Curd)
	check("stirred with the turner it is scrambled egg", eggs().is_empty() and curds.size() >= 12, "%d eggs, %d lumps" % [eggs().size(), curds.size()])
	check("all of it in the pan", t.bits.size() == curds.size(), t.bits.size())
	var g := 0.0
	for c: Curd in curds:
		g += c.white + c.yolk
	check("nothing got lost", absf(g - 108.0) < 0.5, g)
	await fry_on(12.0)
	await wait(0.6)
	check("and it gets done", str(fry.eats(pan)).contains("egg_white"), str(fry.eats(pan)).left(140))


func _egg_beaten() -> void:
	await hot(0.6)
	var bowl := thing("bowl")
	var soups: Liquids = k.get_node("Liquids")
	for n in 2:
		await take(store_egg())
		await open_over(bowl, 0.05)
	check("two eggs in a bowl are liquid", soups.brews[bowl.id].amount() > 100.0, soups.brews[bowl.id].parts)
	await take(bowl)
	await look()
	f.grip = true
	await wait(0.2)
	await move(Vector2(0, -0.5), 0.8)
	await wait(2.5)
	f.grip = false
	await wait(1.4)
	var e: Egg = eggs()[0] if eggs().size() == 1 else null
	check("poured into the pan they are one omelette", e != null and e.beaten > 0.9, eggs().size())
	if e:
		check("with all that was poured", absf(e.white + e.yolk - 108.0) < 22.0, e.white + e.yolk)
		await fry_on(16.0)
		check("it sets", not e.wet and e.doneness() > 0.7, e.doneness())


func _egg_dropped() -> void:
	await take(store_egg())
	k.toss(f.hand(), Vector3(0, 2.0, 2.4), Vector3.ZERO)
	await wait(1.4)
	check("a thrown egg breaks and lies there open", eggs().size() == 1 and eggs()[0].broken, eggs().size())
	await wait(16.5)
	check("for a while", eggs().is_empty(), eggs().size())


func _egg_nest() -> void:
	var nest := fry.stores[0]
	var one := store_egg()
	await take(one)
	await wait(0.8)
	var next := store_egg()
	check("the next one is there", next != null and next != one)
	for n in 20:
		f.look_to(nest.crate.global_position + Vector3.UP * 0.05)
		await get_tree().process_frame
	f.grip = true
	await wait(0.05)
	f.grip = false
	await wait(2.2)
	var n := k.items.filter(func(o: Item) -> bool: return o is EggShell).size()
	check("laid back, it is gone into the heap", n == 1, n)


# ---------------------------------------------------------------- falafel

func all_of(kind: String) -> Array:
	return k.items.filter(func(o: Item) -> bool: return o.kind == kind and not o.is_queued_for_deletion())


func look_there(p: Vector3) -> void:
	for n in 20:
		f.look_to(p)
		await get_tree().process_frame


func fall_in(n: int, holds := 0.9) -> void:
	for i in n:
		var a := i * 2.4
		var o := k.make("falafel", k.new_id(), Transform3D(Basis(Vector3.UP, a), pan.global_position + Vector3(cos(a), 0, sin(a)) * 0.09 * sqrt((i + 0.3) / n) + Vector3.UP * 0.05)) as Falafel
		o.made_of(PanMix.handful(25.0, holds), 25.0)
		o.fly(Vector3.DOWN * 0.2, Vector3.ZERO)
	await wait(0.5)


func _falafel_shaped() -> void:
	await hot(0.6, 330.0)
	var bowl := PanMix.bowl(k, 260.0)
	await wait(0.6)
	var mix: Dictionary = k.get_node("Mortars").mix_of(bowl)
	check("the mortar's mix holds together", mix.get("holds", 0.0) > 0.7 and absf(mix.get("grams", 0.0) - 260.0) < 4.0, mix)
	var mould := thing("falafel_mould") as Mould
	await take(mould)
	check("the falafel maker is in the hand", f.hand().held == mould)
	await look_there(bowl.global_position + Vector3.UP * 0.03)
	check("over the mix it wants to go in", f.job == "press", [f.job, f._job.get_script().resource_path if f._job else ""])
	f.grip = true
	await wait(0.22)
	f.grip = false
	await wait(0.5)
	check("a short press brings one", mould.count == 1, mould.count)
	await look_there(bowl.global_position + Vector3.UP * 0.03)
	f.grip = true
	await wait(1.4)
	f.grip = false
	await wait(0.5)
	check("a longer one fills it", mould.count == Mould.FULL, mould.count)
	mix = k.get_node("Mortars").mix_of(bowl)
	check("so much is gone from the bowl", absf(mix.get("grams", 0.0) - 110.0) < 12.0, mix.get("grams"))
	await look_there(pan.global_position + Vector3(0.06, 0.02, -0.04))
	check("over the pan it wants to let go", f.job == "drop", f.job)
	f.grip = true
	await wait(0.05)
	f.grip = false
	await wait(0.6)
	check("a click lets one go", mould.count == 5 and all_of("falafel").size() == 1, "%d in it, %d out" % [mould.count, all_of("falafel").size()])
	await look_there(pan.global_position + Vector3(0.06, 0.02, 0.04))
	f.grip = true
	await wait(0.2)
	await move(Vector2(0.36, 0.0), 0.8)
	await move(Vector2(0.0, 0.18), 0.4)
	await move(Vector2(-0.36, 0.0), 0.8)
	await wait(0.2)
	f.grip = false
	await wait(0.8)
	check("held and moved, the others follow", mould.count <= 1, mould.count)
	check("all in the pan", t.bits.size() == Mould.FULL - mould.count, "%d of %d" % [t.bits.size(), Mould.FULL - mould.count])
	var least := 1.0
	for a in t.bits.size():
		for b in a:
			least = minf(least, t.bits[a].at.origin.distance_to(t.bits[b].at.origin))
	check("side by side, not in one heap", least > 0.030, least)
	check("they are what the mix was", str((all_of("falafel")[0] as Falafel).mix).contains("chickpeas"), (all_of("falafel")[0] as Falafel).mix)


func _falafel_fries() -> void:
	await hot(0.62, 450.0)
	await fall_in(6)
	check("six lie in the oil", t.bits.size() == 6, t.bits.size())
	check("fresh ones sink", t.bits[0].light < 1.0, t.bits[0].light)
	await fry_on(15.0)
	await flick(0.24, 0.16)
	await wait(1.0)
	await fry_on(15.0)
	await wait(0.6)
	var s: Array = t.bits.map(func(b: Tumble.Bit) -> Skillet.Sear: return fry.sears[b.id])
	check("after half a minute they are done", s.all(func(x: Skillet.Sear) -> bool: return x.done > 0.8 and x.done < 1.5), s.map(func(x: Skillet.Sear) -> float: return snappedf(x.done, 0.01)))
	check("golden to brown where they lay in the oil, and none is black", s.all(func(x: Skillet.Sear) -> bool: return Array(x.brown).max() > 0.25 and x.average() < 0.75), s.map(func(x: Skillet.Sear) -> String: return "%.2f/%.2f" % [x.average(), Array(x.brown).max()]))
	check("now they come up", t.bits[0].light > 1.1, t.bits[0].light)
	var w: Dictionary = fry.eats(pan)
	check("whoever judges them knows the mix", w.bites.size() == 6 and w.bites[0].mix.has("chickpeas") and w.bites[0].done > 0.7, str(w.bites[0]).left(220))
	check("all six are still in the pan", t.bits.size() == 6, t.bits.size())


func _falafel_falls_apart() -> void:
	await hot(0.62, 330.0)
	await fall_in(3, 0.1)
	await wait(4.0)
	check("a mix that doesn't hold falls apart in the oil", all_of("falafel").is_empty(), all_of("falafel").size())
	check("into crumbs, all in the pan", all_of("falafel_crumb").size() == 18 and t.bits.size() == 18, "%d, %d in the pan" % [all_of("falafel_crumb").size(), t.bits.size()])
	var g := 0.0
	for c: Item in all_of("falafel_crumb"):
		g += c.mass * 1000.0
	check("nothing got lost", absf(g - 75.0) < 8.0, g)
	await fry_on(8.0)
	check("one can eat them", fry.eats(pan).bites[0].mix.has("chickpeas"))


func _falafel_cut() -> void:
	await fall_in(1)
	var o := all_of("falafel")[0] as Falafel
	fry._free(t, o.id)
	var cuts: Node = k.get_node("Cuts")
	var id := k.new_id()
	var half: Falafel = cuts._split(o, Vector3.RIGHT, 0.0, id, true, k.me())
	check("a knife goes through", half is Falafel, half)
	if half:
		check("both halves know what they are made of", half.mix == o.mix and half.tone == o.tone)
		check("and each is half as heavy", absf(half.mass - o.mass) < 0.002 and absf(half.mass + o.mass - 0.025) < 0.004, [half.mass, o.mass])


# ---------------------------------------------------------------- chopped food

func _onion(n: int) -> void:
	InPan.fill(k, InPan.chopped(k, InPan.whole(k, "onion")[0], 0.007, 0.006).slice(4, 4 + n))
	await wait(1.6)


func _chopped_spreads() -> void:
	await hot(0.3)
	await _onion(8)
	check("eight heaps are in the pan", t.bits.size() == 8, t.bits.size())
	check("they fall apart by themselves", t.bits.all(func(b: Tumble.Bit) -> bool: return b.loose > 0.95), t.bits[0].loose)
	var sum := 0.0
	for b in t.bits:
		sum += (t.now.affine_inverse() * b.at.origin).length() / 8.0
	check("and lie next to each other, not in one heap", t.bits.filter(func(b: Tumble.Bit) -> bool: return b.under).size() < 4 and sum > 0.035, sum)
	var m: ShaderMaterial = k.thing(t.bits[-1].id).skin.material_override
	var o := k.thing(t.bits[-1].id) as Food
	var many: float = m.get_shader_parameter("count")
	var big := pow(o.lump.volume / many, 1.0 / 3.0)
	check("every chip for itself", m.shader == PanChips.LOOK and many >= 20.0, many)
	check("each big enough to see what it is", big > 0.0085 and big < 0.014, big)
	var c := fry.chips.all[t.bits[0].id] as PanChips.Loose
	var was := c.stirred
	var r := await flick(0.24, 0.12)
	check("tossed they fly and mix", r.high > 0.05 and c.stirred > was + 1.0, "%s %.1f" % [r, c.stirred - was])
	await wait(0.6)
	check("and come down again, all of them", t.bits.size() == 8 and c.fly == 0.0, t.bits.size())


## the same over a real fire: water boils away, the iron gets colder and hotter. Quicker than the clock
func on_fire(secs: float, fire: float) -> void:
	var i: Skillet = fry.irons[pan.id]
	for n in int(secs / 0.05):
		fry._run_eggs(pan, i, t.speed, 0.05)
		i.warm(fire, 0.05)
		i.cook(0.05, fry.sears, k, fry._show)
	await get_tree().process_frame


func _chopped_golden() -> void:
	await hot(0.62, 20.0)
	await _onion(8)
	var s := func() -> Array: return t.bits.map(func(b: Tumble.Bit) -> Skillet.Sear: return fry.sears[b.id])
	var of := func(what: String) -> String: return str(s.call().map(func(x: Skillet.Sear) -> float: return snappedf(x.average() if what == "brown" else x.get(what), 0.01)))
	var secs := 0.0
	var clear := 0.0
	while secs < 90.0 and s.call().any(func(x: Skillet.Sear) -> bool: return x.average() < 0.30):
		await on_fire(2.0, 0.85)
		secs += 2.0
		if clear == 0.0 and s.call().all(func(x: Skillet.Sear) -> bool: return x.done > 0.8):
			clear = secs
			check("first it only gets soft and clear", s.call().all(func(x: Skillet.Sear) -> bool: return x.average() < 0.12), of.call("brown"))
		if int(secs) % 12 == 0:
			await flick(0.24, 0.12)
	check("then golden, in less than a minute", secs > 18.0 and secs < 50.0, "clear %.0f s, golden %.0f s %s heat %.2f" % [clear, secs, of.call("brown"), fry.irons[pan.id].heat])
	check("everywhere alike", s.call().all(func(x: Skillet.Sear) -> bool: return x.average() < 0.60), of.call("brown"))
	check("it has shrunk", k.thing(t.bits[0].id).shrunk < 0.80, k.thing(t.bits[0].id).shrunk)
	var more := 0.0
	while more < 60.0 and s.call().all(func(x: Skillet.Sear) -> bool: return x.average() < 0.85):
		await on_fire(1.0, 0.85)
		more += 1.0
	check("there is time to take it off before it is burnt", more > 6.0 and more < 40.0, "%.0f s heat %.2f" % [more, fry.irons[pan.id].heat])


func _chopped_mince() -> void:
	await hot(0.6, 10.0)
	InPan.fill(k, InPan.chopped(k, InPan.whole(k, "meat")[0], 0.009, 0.005).slice(4, 8))
	await wait(1.6)
	check("raw mince holds together", t.bits.all(func(b: Tumble.Bit) -> bool: return b.loose < 0.35), t.bits.map(func(b: Tumble.Bit) -> float: return snappedf(b.loose, 0.01)))
	await take(thing("pan_turner"))
	await look()
	f.grip = true
	await wait(0.3)
	for i in 6:
		await move(Vector2(0.22 if i % 2 else -0.22, 0.08 if i % 3 else -0.08), 0.35)
	f.grip = false
	await wait(0.5)
	check("the turner breaks it up", t.bits.filter(func(b: Tumble.Bit) -> bool: return b.loose > 0.75).size() >= 3, t.bits.map(func(b: Tumble.Bit) -> float: return snappedf(b.loose, 0.01)))
	check("nothing is lost", t.bits.size() == 4, t.bits.size())


func _chopped_out() -> void:
	await hot(0.3)
	await _onion(5)
	var o := k.thing(t.bits[0].id) as Food
	fry._free(t, o.id)
	o.global_position += Vector3(0.0, 0.4, 0.5)
	await wait(0.1)
	var m: ShaderMaterial = o.skin.material_override
	check("out of the pan it is a heap like any other", m.shader == Foods.DICED and not fry.chips.all.has(o.id))


# ---------------------------------------------------------------- makhlama: mince and onion under eggs

func _filling() -> void:
	await hot(0.62, 10.0)
	InPan.fill(k, InPan.chopped(k, InPan.whole(k, "onion")[0], 0.007, 0.006).slice(4, 8) + InPan.chopped(k, InPan.whole(k, "meat")[0], 0.009, 0.005).slice(4, 7))
	await wait(1.6)
	for n in 3:
		await fry_on(8.0)
		await flick(0.22, 0.12)
	await wait(0.6)


func _bound() -> int:
	var n := 0
	for egg: int in fry.holds.all:
		n += fry.holds.all[egg].size()
	return n


func _makhlama() -> void:
	await _filling()
	var all := t.bits.size()
	fry.irons[pan.id].heat = 0.6
	for p: Vector2 in [Vector2(-0.04, 0.02), Vector2(0.05, 0.03), Vector2(0.0, -0.05)]:
		egg_in(p.x, p.y)
	await wait(0.6)
	check("while the eggs are raw all lies loose", _bound() == 0 and t.bits.size() == all + 3, t.bits.size())
	await fry_on(14.0)
	var held := _bound()
	check("when they set they close around what lies under them", held >= 2, "%d of %d" % [held, all])
	check("nothing got lost", held + t.bits.size() == all + 3, [held, t.bits.size()])
	var egg: Item = k.thing(fry.holds.all.keys()[0])
	var ids: Array = fry.holds.all[egg.id].keys()
	var off := func() -> Vector3: return egg.global_transform.affine_inverse() * k.thing(ids[0]).global_position
	var was: Vector3 = off.call()
	await flick(0.24, 0.14)
	await wait(0.5)
	check("thrown, they stay in it", (off.call() - was).length() < 0.001 and _bound() == held, (off.call() - was).length())
	check("whoever eats the egg eats the filling", fry.eats(egg).bites.size() == ids.size() + 1, fry.eats(egg).bites.size())
	check("and it counts in the pan", fry.eats(pan).bites.size() == all + 3, fry.eats(pan).bites.size())
	k.vanish(egg)
	await wait(0.3)
	check("eaten, both are gone", ids.all(func(id: int) -> bool: return k.thing(id) == null) and not fry.holds.all.has(egg.id if is_instance_valid(egg) else -1))
	check("the rest is still there", t.bits.size() + _bound() == all + 3 - 1 - ids.size(), [t.bits.size(), _bound()])


func _makhlama_turned() -> void:
	await _filling()
	fry.irons[pan.id].heat = 0.6
	var e := egg_in(0.0, 0.0)
	await wait(0.5)
	await fry_on(15.0)
	var ids: Array = fry.holds.all.get(e.id, {}).keys()
	await take(thing("pan_turner"))
	await look_at_bit(t.find(e.id))
	f.grip = true
	await wait(0.9)
	f.grip = false
	await wait(0.4)
	var turner := thing("pan_turner")
	check("the turner lifts the egg", e in turner.cargo, turner.cargo.size())
	check("and what is in it comes along", ids.size() > 0 and ids.all(func(id: int) -> bool: return k.thing(id).global_position.distance_to(e.global_position) < e.broad() + 0.02), ids.size())
	var bowl := thing("bowl")
	for i in 30:
		f.look_to(bowl.global_position + Vector3.UP * 0.03)
		await get_tree().process_frame
	f.grip = true
	await wait(0.05)
	f.grip = false
	await wait(1.4)
	check("laid into a bowl it is one dish", Dish.of(k, bowl).get("kinds", {}).size() >= 2, Dish.of(k, bowl).get("kinds"))


func _makhlama_scrambled() -> void:
	await _filling()
	var all := t.bits.size()
	fry.irons[pan.id].heat = 0.6
	egg_in(0.0, 0.0)
	await wait(0.4)
	await take(thing("pan_turner"))
	await look()
	f.grip = true
	await wait(0.1)
	for n in 40:
		await move(Vector2(-0.2 if n % 2 else 0.2, 0.06 * sin(n * 1.0)), 0.3)
		if n > 8 and eggs().is_empty():
			break
	f.grip = false
	await wait(0.6)
	check("stirred in, it is scrambled egg with the filling loose in it", eggs().is_empty() and _bound() == 0 and t.bits.size() >= all + 5, [eggs().size(), _bound(), t.bits.size(), all])


# ---------------------------------------------------------------- fire, lid and water

func _lid_on() -> Item:
	var lid := thing("lid")
	lid.set_boss(k.me())
	lid.global_transform = Transform3D(Basis(), pan.global_position + Vector3(0.004, 0.056, 0.0))
	lid.reset_physics_interpolation()
	lid.fly(Vector3.ZERO, Vector3.ZERO)
	await wait(0.5)
	return lid


func _catches_fire() -> void:
	var i: Skillet = fry.irons[pan.id]
	await hot(0.2, 25.0)
	var secs := 0.0
	var smoked := -1.0
	Engine.time_scale = hurry()
	while secs < 150.0 and not fry.blaze.on(pan.id):
		await get_tree().process_frame
		secs += get_process_delta_time()
		if smoked < 0.0 and i.smoke > 0.3:
			smoked = secs
	Engine.time_scale = 1.0
	check("oil that is forgotten on the fire catches fire", secs > 25.0 and secs < 120.0, "after %.0f s, heat %.2f" % [secs, i.heat])
	check("long before that it smokes", smoked > 0.0 and smoked < secs - 10.0, "%.0f s" % smoked)
	InPan.fill(k, InPan.cut(k, InPan.whole(k, "meat")[0], 0.020).slice(1, 3))
	await wait(1.4)
	await fry_on(11.0)
	check("what lies in it turns black", fry.sears[t.bits[0].id].black() > 0.4, fry.sears[t.bits[0].id].average())
	secs = 0.0
	Engine.time_scale = hurry()
	while secs < 60.0 and fry.blaze.on(pan.id):
		await get_tree().process_frame
		secs += get_process_delta_time()
	Engine.time_scale = 1.0
	check("it goes out by itself when the oil is burnt up", secs > 5.0 and secs < 40.0 and i.fat() < 1.0, "%.0f s, %.1f ml" % [secs, i.fat()])


func _lid_puts_it_out() -> void:
	await hot(0.9, 40.0)
	fry.blaze.light(pan, true)
	await wait(0.8)
	check("it burns", fry.blaze.on(pan.id) and fry.blaze.burns[pan.id] > 0.5, fry.blaze.burns)
	var lid := thing("lid")
	k.my_cook().place = Vector2(-0.45, -1.05)
	await wait(0.3)
	await take(lid)
	k.my_cook().place = Vector2(0.30, -1.05)
	await wait(0.3)
	await look()
	check("with the lid in the hand one covers the pan", f.job == "cover", f.job)
	f.grip = true
	await wait(0.05)
	f.grip = false
	await wait(1.6)
	check("it lies on it", fry.lids.get(pan.id, -1) == lid.id, lid.global_position - pan.global_position)
	check("and the fire is out", not fry.blaze.on(pan.id))
	check("most of the oil is still there", fry.irons[pan.id].fat() > 30.0, fry.irons[pan.id].fat())
	await look()
	check("nobody can toss it with the lid on", f.job != "toss", f.job)


func _water_on_it() -> void:
	await hot(0.9, 40.0)
	fry.blaze.light(pan, true)
	await wait(0.5)
	k.get_node("Liquids").fill(pan, {water = 60.0}, 20.0)
	await wait(0.3)
	check("water makes one huge flame", fry.blaze.huge.has(pan.id))
	check("and the hood of the cook smokes", fry.blaze.singed.get(k.me(), 0.0) > 55.0, fry.blaze.singed)
	await wait(2.4)
	check("then it is out and the pan is empty", not fry.blaze.on(pan.id) and fry.irons[pan.id].fat() < 1.0, fry.irons[pan.id].fat())


func _lid_cooks() -> void:
	await hot(0.6)
	var e := egg_in(0, 0)
	await wait(0.5)
	await _lid_on()
	check("the lid lies on the pan", fry.lids.has(pan.id))
	await wait(0.5)
	var firm := e.firm
	await fry_on(12.0)
	check("under the lid the yolk gets firm from above", e.firm - firm > 0.25, e.firm - firm)


func _spits() -> void:
	await hot(0.7, 20.0)
	var drops: Drops = k.get_node("Liquids").drops
	k.get_node("Liquids").fill(pan, {water = 12.0}, 20.0)
	var most := 0
	for n in 60:
		most = maxi(most, drops._drops.size())
		await get_tree().process_frame
	check("water in hot oil spits", most > 0, most)
	await wait(6.0)
	check("until it has boiled away", fry.irons[pan.id].water() < 1.0, fry.irons[pan.id].water())


# ---------------------------------------------------------------- served

## a pan with this in it is tipped over there
func _tip_over(v: Item) -> void:
	if f.hand().held != pan:
		await take(pan)
	for n in 20:
		f.look_to(v.global_position + Vector3.UP * 0.02)
		await get_tree().process_frame
	check("over it the pan pours", f.job == "pour", f.job)
	f.grip = true
	await wait(0.2)
	await move(Vector2(0, -0.5), 1.0)
	for i in 16:
		await wait(0.1)
		if "trace" in OS.get_cmdline_user_args():
			print("  up %.2f awake %s | %s" % [t.now.basis.y.y, t.awake, " ".join(t.bits.map(func(b: Tumble.Bit) -> String: return "%s v%.2f%s" % [((t.now.affine_inverse() * b.at.origin) * 1000).round(), b.v.length(), "r" if b.rests else ""]))])
	f.grip = false
	await wait(0.8)


func _plate(at: Vector3) -> Item:
	var p := k.make("plate", k.new_id(), Transform3D(Basis(), at))
	p.set_boss(k.me())
	return p


func _onto_a_plate() -> void:
	await hot(0.6)
	var e := egg_in(0, 0)
	await wait(0.3)
	await fry_on(14.0)
	await take(pan)
	var at := Vector3(-0.36, Kitchen.TOP + 0.03, -0.47)       # on the board
	for o in k.items.duplicate():                             # the vegetables there would lie on the plate too
		if o.id < Pantry.FIRST and o.kind in ["carrot", "onion", "mushroom", "meat"] and Vector2(o.global_position.x - at.x, o.global_position.z - at.z).length() < 0.30:
			k.vanish(o)
	var p := _plate(at)
	k.my_cook().place = Vector2(-0.10, -1.05)
	await wait(0.5)
	await _tip_over(p)
	var d := e.global_position - p.global_position
	check("the egg lies on the plate", t.bits.is_empty() and Vector2(d.x, d.z).length() < 0.07 and d.y < 0.03 and e.global_basis.y.y > 0.95, [d, e.global_basis.y.y])
	check("and is one dish", Dish.of(k, p).get("kinds", {}).has("egg_white"), Dish.of(k, p).get("kinds"))
	k.vanish(p)


## two fried eggs side by side have to share it, whichever way they lay in the pan
func _two_onto_a_plate() -> void:
	var at := Vector3(-0.36, Kitchen.TOP + 0.03, -0.47)
	var fell := 0
	var hidden := 0
	for n in 4:
		await _fresh()
		await hot(0.6)
		var a := n * 0.8
		var two := [egg_in(cos(a) * 0.045, sin(a) * 0.045), egg_in(-cos(a) * 0.045, -sin(a) * 0.045)]
		await wait(0.3)
		await fry_on(14.0)
		await take(pan)
		for o in k.items.duplicate():
			if o.id < Pantry.FIRST and o.kind in ["carrot", "onion", "mushroom", "meat"] and Vector2(o.global_position.x - at.x, o.global_position.z - at.z).length() < 0.30:
				k.vanish(o)
		var p := _plate(at)
		k.my_cook().place = Vector2(-0.10, -1.05)
		await wait(0.5)
		await _tip_over(p)
		for e: Item in two:
			var d := e.global_position - p.global_position
			var on := Vector2(d.x, d.z).length() < 0.075 and d.y > 0.0 and d.y < 0.06 and e.global_basis.y.y > 0.85
			fell += int(not on)
			print("  %d egg %s of %.3f up %.2f %s" % [n, d.snappedf(0.001), p.round_part(), e.global_basis.y.y, "" if on else "OFF"])
		var gap: Vector3 = two[0].global_position - two[1].global_position
		hidden += int(Vector2(gap.x, gap.z).length() < 0.035)
		k.vanish(p)
	check("two eggs lie on one plate, both of them", fell == 0, fell)
	check("side by side, so that one sees two yolks", hidden <= 1, hidden)


func _onto_the_board() -> void:
	await hot(0.5, 5.0)
	InPan.fill(k, InPan.cut(k, InPan.whole(k, "onion")[0], 0.014, 1))
	await wait(1.6)
	var n := t.bits.size()
	k.my_cook().place = Vector2(-0.05, -1.05)
	await wait(0.4)
	var board := thing("board")
	await _tip_over(board)
	var on := k.riders(board).size()
	check("what is in the pan lies on the board", t.bits.size() <= 2 and on >= n - 5, "%d of %d on it, %d in the pan" % [on, n, t.bits.size()])


func _egg_hangs() -> void:
	await hot(0.6)
	var e := egg_in(0, 0)
	await wait(0.3)
	await fry_on(14.0)
	await take(thing("pan_turner"))
	await look_at_bit(t.find(e.id))
	f.grip = true
	await wait(0.9)
	f.grip = false
	await wait(1.4)
	var low := 0.0
	for r in e.rays:
		low = maxf(low, r.z)
	check("on the blade the edge of the egg hangs down", low > 0.008, low)
	check("but its middle is held", e.rays.count(e.rays[0]) < Egg.RAYS and Array(e.rays).any(func(r: Vector4) -> bool: return r.z < 0.010), low)


func _butter() -> void:
	var pot: PanStore = fry.stores[1]
	var o := k.thing(pot.crate.ids[0]) as ButterLump
	check("butter lies in its pot, ready to be taken", o != null and o.shelved, pot.crate.ids)
	await take(o)
	await wait(0.6)
	check("and the next one comes", k.thing(pot.crate.ids[0]) != null and pot.crate.ids[0] != o.id, pot.crate.ids)
	fry.irons[pan.id].heat = 0.5
	await look()
	check("over the pan it wants to let go", f.job == "drop", f.job)
	f.grip = true
	await wait(0.05)
	f.grip = false
	await wait(1.6)
	check("in the pan it slides and gets small", t.find(o.id) != null and o.left < 0.99, o.left)
	var from := t.find(o.id).at.origin if t.find(o.id) else Vector3.ZERO
	var far := 0.0
	var id := o.id
	for n in 40:
		await wait(0.1)
		if t.find(id):
			far = maxf(far, t.find(id).at.origin.distance_to(from))
	check("it wanders about on its own film", far > 0.012 and far < 0.09, far)
	await wait(8.0)
	var b: Brew = fry.irons[pan.id].brew
	check("then all of it has run out into the pan", k.thing(id) == null and absf(b.parts.get("dihn", 0.0) - ButterLump.GRAMS) < 1.5, b.parts if b else {})
	check("and it is fat to fry in", fry.irons[pan.id].fat() > 12.0 and fry.irons[pan.id].greased > 0.95, fry.irons[pan.id].fat())


func _butter_cold() -> void:
	fry.irons[pan.id].heat = 0.0
	var o := k.make("dihn", 6100, Transform3D(Basis(), pan.global_position + Vector3.UP * 0.05)) as ButterLump
	await wait(3.0)
	check("in a cold pan it stays as it is", is_instance_valid(o) and o.left > 0.9 and t.find(6100) != null, o.left)


func _butter_in_soup() -> void:
	var pot := thing("pot")
	var soups := k.get_node("Liquids") as Liquids
	soups.brews[pot.id].heat = 95.0
	var o := k.make("dihn", 6101, Transform3D(Basis(), pot.global_position + Vector3.UP * 0.25))
	await wait(1.0)
	check("a lump swims in the pot", is_instance_valid(o) and o.inside == pot, o.inside)
	await wait(13.0)
	check("and is melted fat on the soup", k.thing(6101) == null and soups.brews[pot.id].parts.get("dihn", 0.0) > 12.0, soups.brews[pot.id].parts)


# ---------------------------------------------------------------- the cart is saved and goes on another day

func in_eggs() -> int:
	var n := 0
	for egg: int in fry.holds.all:
		n += fry.holds.all[egg].size()
	return n


func _saved() -> void:
	iron().heat = 0.55
	k.get_node("Liquids").fill(pan, {oil = 30.0}, 120.0)
	InPan.fill(k, InPan.chopped(k, InPan.whole(k, "onion")[0], 0.007, 0.007).slice(0, 4) + InPan.cut(k, InPan.whole(k, "mushroom")[0], 0.012).slice(0, 2))
	egg_in(0.02, 0.02)
	await wait(8.0)
	var look := func() -> Dictionary:
		var out := {}
		for b in t.bits:
			out[b.id] = [pan.global_transform.affine_inverse() * b.at.origin, fry.sears[b.id].average() if fry.sears.has(b.id) else -1.0, k.thing(b.id).kind]
		return out
	var was: Dictionary = look.call()
	var heat := iron().heat
	var held := in_eggs()
	var oil: float = k.get_node("Liquids").brews[pan.id].amount()
	var w: Dictionary = bytes_to_var(var_to_bytes(k.whole()))       # as the file has it
	for b in t.bits.duplicate():                              # somebody cooks something else meanwhile
		k.vanish(k.thing(b.id))
	await wait(0.4)
	check("the pan is empty now", t.bits.is_empty(), t.bits.size())
	w.cooks = []
	w.holds = []
	k.become(w)
	await wait(1.0)
	var now: Dictionary = look.call()
	var far := 0.0
	var other := 0.0
	for id: int in was:
		if now.has(id):
			far = maxf(far, (was[id][0] as Vector3).distance_to(now[id][0]))
			other = maxf(other, absf(was[id][1] - now[id][1]))
	check("another day everything lies in the pan again", was.size() >= 2 and now.keys().all(func(i: int) -> bool: return was.has(i)) and now.size() == was.size(), "%d, then %d" % [was.size(), now.size()])
	check("  also what the egg had closed around", held >= 1 and in_eggs() == held, "%d, then %d" % [held, in_eggs()])
	check("  in its place", far < 0.02, far)
	check("  as brown as before", other < 0.08, other)
	check("  the iron still hot, the oil still in it", absf(iron().heat - heat) < 0.08 and absf(k.get_node("Liquids").brews[pan.id].amount() - oil) < 5.0, [heat, iron().heat, oil, k.get_node("Liquids").brews[pan.id].amount()])


## one slice alone: it comes down standing on its edge and must fall over, and nearly every toss turns it
func _slice_turns() -> void:
	iron().heat = 0.3
	await oil(20.0)
	InPan.fill(k, InPan.cut(k, InPan.whole(k, "meat")[0], 0.016).slice(1, 2))
	await wait(1.5)
	var b := t.bits[0]
	var up := func() -> float: return (t.now.basis.inverse() * b.at.basis)[b.half.min_axis_index()].y
	check("a slice never stands on its edge", absf(up.call()) > 0.9, up.call())
	var over := 0
	for i in 9:
		var was: float = up.call()
		await flick([0.16, 0.22, 0.32][i % 3], 0.11)
		await wait(0.2)
		over += int(was * up.call() < 0.0)
	check("a toss turns it over nearly every time", over >= 8, "%d of 9" % over)
