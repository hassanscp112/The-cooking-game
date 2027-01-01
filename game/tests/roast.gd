extends "res://tests/moving.gd"
## Roasting on a cord beside the camp fire, from the raw leg on its peg to the slices in the pan:
##   godot --headless --fixed-fps 60 res://tests/roast.tscn
## (the hands and the walking come from tests/moving.gd)

var r: Roast
var l: Liquids


func tests() -> Array[Callable]:
	r = Roast.at(k)
	l = k.get_node_or_null("Liquids") as Liquids
	return [_stands, _by_hand, _spins, _roasts, _carved, _fat, _brushed, _poured, _pole, _bird, _late_friend, _afresh]


## a new one on the hook
func hang(kind := "lamb_leg") -> Item:
	if r.hung:
		var old := r.hung
		r._off(old)
		k.vanish(old)
	var it: Item
	if Cards.all[kind].has("plan"):
		var n := Animals.at(k)
		it = n._bring(kind, range(k.new_id(), 99999).slice(0, Cards.all[kind].plan.size() + 1), r._bow())
	else:
		it = k.make(kind, k.new_id(), r._bow())
	r._on(it)
	await wait(0.1)
	return it


## beside the tripod, seen from the fire as it was when the pole stood 7 degrees further round
func at_fire(p: Vector2, look: Vector3) -> void:
	var q := p.rotated(deg_to_rad(Places.FIRE.roast_pole[0] - 283.3))
	await stand(Clearing.FIRE.x + q.x, Clearing.FIRE.z + q.y, look)


## seconds beside the fire, `spin` radians a second
func roast(secs: float, spin := 2.0) -> void:
	for i in int(secs / 0.2):
		r.turn = fposmod(r.turn + spin * 0.2, TAU)
		r._move(0.0)
		if r.hung is Animal:
			r.hung._process(0.0)                             # it follows the hook with every picture, and here are none
		for p in r.parts():
			p._follow_body() if p.on_body else null
			r._cook(p, 0.2 * r.speed())
	for p in r.parts():
		p.judged()


func _stands() -> void:
	check("the hook, the pan and the brush are there", is_instance_valid(r.hook) and r.pan.shelved and r.brush.shelved)
	var p := r.pan.global_position - Clearing.FIRE
	check("the pan stands outside of the fire's stones", Vector2(p.x, p.z).length() >= Roast.BESIDE - 0.001, Vector2(p.x, p.z).length())
	check("and under the hook", r.under(r.hook.global_position) or Vector2(r.pan.global_position.x - r.hook.global_position.x, r.pan.global_position.z - r.hook.global_position.z).length() < 0.2)
	var leg := k.thing(r._leg) as Limb
	check("a raw leg waits on its peg", leg != null and leg.shelved and leg.by_crust()[0] < 0.01 and leg.global_position.y > 0.7, leg.global_position if leg else null)
	check("nothing hangs on the hook yet", r.hung == null)
	check("the pole ends where the cord begins", r.along(1.0).distance_to(r._hang.global_position) < 0.14, r.along(1.0).distance_to(r._hang.global_position))


func _by_hand() -> void:
	var leg := k.thing(r._leg) as Limb
	await at_fire(Vector2(-0.95, -1.44), leg.global_transform * leg.heart())
	await wait(0.3)
	await click()
	await wait(1.2)
	check("a click takes the raw leg off its peg", f.hand().held == leg and r._leg == -1, f.hand().held)
	f.look_to(r.hook.global_position + Vector3.DOWN * 0.2)
	await wait(0.5)
	await click()
	await wait(1.2)
	check("a click hangs it on the hook", r.hung == leg and leg.on_body == r.hook, leg.global_position)
	check("the pole bows under it", r._sag < -0.06, r._sag)
	check("its string is tied", r._loop.visible)
	check("no slice may be hung there, no whole sheep either", not r.hangable(thing("sheep")) if thing("sheep") else true)
	f.look_to(leg.global_transform * leg.heart())
	await wait(0.4)
	f.grip = true
	await wait(0.4)
	var was := r.turn
	for i in 20:
		await get_tree().process_frame
		f.drag += Vector2(0.018, 0)
	check("the hand turns it", absf(r.turn - was) > 0.5, r.turn - was)
	f.grip = false
	await wait(0.4)
	check("and it spins on by itself", absf(r.spin) > 1.0, r.spin)
	r.turn = 0.0
	r.spin = 0.0
	await wait(1.0)
	f.look_to(leg.global_transform * leg.heart())
	await wait(0.4)
	await click()
	await wait(1.2)
	check("a short click takes it off again", f.hand().held == leg and r.hung == null, [f.hand().held, r.hung])
	r._due = 0.5
	await wait(1.0)
	check("another raw leg hangs on the peg by now", r._leg >= 0 and k.thing(r._leg) != leg, r._leg)


func _spins() -> void:
	await hang()
	r.flick(8.0)
	var most := 0.0
	var back := 0.0
	for i in 40:
		await wait(0.5)
		most = maxf(most, r.turn)
		if r.turn < most - 0.5:
			back = minf(back, r.spin)
	check("a flick winds the cord up", most > TAU * 2.0, most)
	check("and the cord turns it back", back < -1.0, back)
	r.flick(500.0)
	check("nobody can make it fly", absf(r.spin) <= 11.0, r.spin)


## how a leg gets at this place of the pole, and after how many seconds it is golden brown
func _at_place(swing: float) -> Array:
	var leg := await hang() as Limb
	r.push(swing - r._to_swing)
	r.swing = swing
	r._pole.rotation.y = r._base + swing
	r._move(0.0)
	var t := 0.0
	var out := []
	while t < 480.0:
		roast(10.0)
		t += 10.0
		var by := leg.by_crust()
		var core := leg.crust.done_at(leg.net, leg.net.row[2])
		if out.is_empty() and by[1] > 0.5:
			out = [t, by[0], core]
		if by[1] > 0.95:
			break
	print("MARK pole at %.2f: brown after %s, black after %.0f, done then %.2f" % [swing, out, t, leg.by_crust()[0]])
	return [out, t]


func _roasts() -> void:
	var close: Array = await _at_place(0.0)
	var usual: Array = await _at_place(Roast.START)
	var away: Array = await _at_place(0.36)
	var far: Array = await _at_place(Roast.SWING.y)
	check("brown in two to four minutes where the pole stands at first", usual[0] and usual[0][0] >= 110.0 and usual[0][0] <= 240.0, usual)
	check("close to the flames much sooner", close[0] and close[0][0] < usual[0][0] * 0.7, close)
	check("but there its middle is rarer when its skin is brown", close[0] and close[0][2] < usual[0][2], [close, usual])
	check("further away it takes longer", away[0].is_empty() or away[0][0] > usual[0][0] * 1.3, away)
	check("furthest away it only keeps warm and never burns", far[0].is_empty(), far)
	var leg := await hang() as Limb
	r.push(Roast.START - r._to_swing)
	r.swing = Roast.START
	r._pole.rotation.y = r._base + r.swing
	roast(150.0, 0.0)
	var most := 0.0
	var least := 9.0
	for i in range(RoastCrust.AROUND * 2, RoastCrust.AROUND * 3):
		most = maxf(most, leg.crust.brown[i])
		least = minf(least, leg.crust.brown[i])
	check("nobody turned it: dark in front, pale behind", most > 0.6 and least < 0.12, [most, least])
	check("and the kitchen heard how it is", absf(Morsels.at(k).of(leg).done - leg.by_crust()[0]) < 0.15, [Morsels.at(k).of(leg).done, leg.by_crust()[0]])


func golden(b := 0.42, deep := 0.03) -> void:
	for p in r.parts():
		p.crust.brown.fill(b)
		p.crust.deep.fill(deep)
		p.crust.touched = true
		p.crust.show()


## the knife in the hand, before the fire
func with_knife() -> void:
	if f.hand().held == null or f.hand().held.kind != "knife":
		if f.hand().held:
			k.release(f.hand())
		var at := Places.stand("cutting")
		var knife := (k.get_node("Tools") as ToolRest).tool_of("knife", Vector3(at.x, 1.0, at.y))
		await stand(at.x, at.y, knife.global_position)
		await click()
		await wait(1.0)
	await at_fire(Vector2(-0.95, -1.44), r.hook.global_position + Vector3.DOWN * 0.35)
	await wait(0.5)


func slices() -> Array:
	return k.items.filter(func(i: Item) -> bool: return i is Limb and i.on_body == null and i.root != i.id and not i.holders)


func _carved() -> void:
	for a: float in [0.0, 1.3, 2.6, 3.9, 5.2]:                    # from every side
		var one := await hang() as Limb
		golden()
		r.turn = a
		r.spin = 0.0
		await with_knife()
		r.turn = a
		await click()
		await wait(2.4)
		check("one stroke cuts, turned by %.1f" % a, one.cuts >= 1, [one.cuts, f.job, f.jobs.map(func(j: Variant) -> Variant: return [j._prey.size(), j._d, j._high] if j.title() == "carve" and "_prey" in j else 0).filter(func(x: Variant) -> bool: return x is Array) if "jobs" in f else null])
		for s: Limb in slices():
			k.vanish(s)
	var leg := await hang() as Limb
	golden()
	var all := leg.mass
	await with_knife()
	check("the knife is for carving here", f.job == "carve" or f.ready_job() == "carve" if f.has_method("ready_job") else f.job == "carve", f.job)
	for i in 4:
		f.look_to(r.hook.global_position + Vector3.DOWN * 0.35)
		await click()
		await wait(2.4)
	var got := slices()
	check("four clicks are four strokes: slices came off", got.size() >= 3 and leg.cuts >= 3, [got.size(), leg.cuts])
	check("the rest still hangs there", r.hung == leg and leg.on_body == r.hook)
	var sum := leg.mass
	for s: Limb in got:
		sum += s.mass
		var q := r.pan.to_local(s.global_position)
		check("a slice of %d g lies in the pan" % (s.mass * 1000.0), Vector2(q.x, q.z).length() < 0.17 and q.y > 0.0 and q.y < 0.12, q)
		check("it is done and brown outside", s.by_crust()[0] > 0.5 and s.by_crust()[1] > 0.02, s.by_crust())
	check("nothing got lost", absf(sum - all) < 0.01, [all, sum])
	var bare := 0.0
	for x in leg.seared:
		bare = maxf(bare, x)
	roast(180.0)
	var after := 0.0
	for x in leg.seared:
		after = maxf(after, x)
	check("another spin browns what the knife uncovered", after > 0.28 and after > bare + 0.2, [bare, after])


func _fat() -> void:
	await hang()
	l.drink(r.pan, 1.0) if l.wet(r.pan) else null
	golden(0.4, 0.03)
	RoastCrust.haste = 1.0
	await wait(12.0)
	var b: Brew = l.brews.get(r.pan.id)
	check("fat drips into the pan", b != null and float(b.parts.get("dihn", 0.0)) > 2.0, b.parts if b else null)


func with_brush(what: String) -> void:
	if f.hand().held != r.brush:
		if f.hand().held:
			k.release(f.hand())
		await at_fire(Vector2(-0.95, -1.44), r.brush.global_position)
		await wait(0.3)
		await click()
		await wait(1.0)
	r.brush.take({what: 34.0}, 34.0, Color(0.9, 0.7, 0.2), 0.0, 20.0)


func strokes(n: int) -> void:
	f.look_to(r.hung.global_transform * (r.hung as Food).heart())
	await wait(0.4)
	f.grip = true
	await wait(0.4)
	for i in n:
		for j in 20:
			await get_tree().process_frame
			f.drag += Vector2(0.002, 0.014 if i % 2 else -0.014)
	f.grip = false
	await wait(0.3)


func _brushed() -> void:
	var leg := await hang() as Limb
	golden(0.3, 0.02)
	l.fill(r.pan, {dihn = 60.0}, 90.0)
	await with_brush("dihn")
	check("a click takes the brush", f.hand().held == r.brush, f.hand().held)
	r.brush.take({}, 0.0, Color.WHITE, 0.0, 20.0)
	f.look_to(r.pan.global_position)
	await wait(0.4)
	await click()
	await wait(1.0)
	check("a click on the pan dips it in", r.brush.ml > 10.0 and r.brush.of.has("dihn"), [r.brush.ml, r.brush.of])
	leg.crust.wet.fill(0.0)
	var wet := 0.0
	var had := r.brush.ml
	await strokes(4)
	var wetter := 0.0
	for x in leg.crust.wet:
		wetter += x
	check("strokes put it on the meat", r.brush.ml < had - 3.0 and wetter > wet + 1.0, [had, r.brush.ml, wet, wetter])
	check("fat leaves no crust of its own", Array(leg.crust.coat).max() < 0.1, Array(leg.crust.coat).max())
	await with_brush("honey")
	await strokes(4)
	check("honey stays on it", Array(leg.crust.coat).max() > 0.3 and leg.crust.sweet > 0.5, [Array(leg.crust.coat).max(), leg.crust.sweet])
	await wait(0.4)
	check("and one tastes it", float(Morsels.at(k).of(leg).tastes.get("sweet", 0.0)) > 1.0, Morsels.at(k).of(leg).tastes)
	var plain := RoastCrust.new()
	plain.wet.fill(0.0)
	var glazed := RoastCrust.new()
	glazed.wet.fill(0.0)
	glazed.coat.fill(1.0)
	glazed.sweet = 1.0
	var heats := PackedFloat32Array()
	heats.resize(RoastCrust.ALONG)
	heats.fill(0.7)
	for i in 100:
		for x: RoastCrust in [plain, glazed]:
			x.cook(leg.net, 0.2, heats, Vector3.RIGHT, func(_i: int) -> bool: return true)
	check("honey browns sooner", glazed.brown_all() > plain.brown_all() * 1.5, [glazed.brown_all(), plain.brown_all()])


func _poured() -> void:
	var leg := await hang() as Limb
	golden(0.3, 0.02)
	var ladle := thing("ladle")
	l.fill(ladle, {honey = 60.0}, 20.0) if ladle else null
	var from: Item = ladle if ladle and l.wet(ladle) else r.pan
	var at := r.hook.global_position + Vector3.DOWN * 0.3
	var skin := leg.net.edge(4, Vector3(1, 0, 0))
	at = leg.global_transform * Transform3D(leg.form, Vector3.ZERO) * (skin - leg.mid)
	check("what is poured over it is mine", r.takes_pour(from, at, 20.0, Color(0.9, 0.7, 0.2)))
	check("beside it it isn't", not r.takes_pour(from, at + Vector3(0.3, 0, 0), 20.0, Color(0.9, 0.7, 0.2)))
	check("it runs down over the skin", Array(leg.crust.wet).max() > 0.5, Array(leg.crust.wet).max())


func _pole() -> void:
	await hang()
	golden()
	await with_knife()
	for i in 2:
		f.look_to(r.hook.global_position + Vector3.DOWN * 0.35)
		await click()
		await wait(2.4)
	var lay := slices().filter(func(s: Limb) -> bool: return r.pan.to_local(s.global_position).length() < 0.2)
	k.release(f.hand()) if f.hand().held else null
	await at_fire(Vector2(-1.5, -1.56), r.along(0.30))
	await wait(0.6)
	f.look_to(r.along(0.30))
	await wait(0.4)
	var was := r.swing
	f.grip = true
	await wait(0.4)
	check("an empty hand takes hold of the pole", f.job == "move", [f.job, f.hand().held, f.other().held])
	for i in 40:
		await get_tree().process_frame
		f.drag += Vector2(-0.012, 0)
	f.grip = false
	await wait(1.0)
	check("and swings it", absf(r.swing - was) > 0.08, [was, r.swing])
	check("not further than it goes", r.swing >= Roast.SWING.x - 0.001 and r.swing <= Roast.SWING.y + 0.001, r.swing)
	check("the pan came along", r.pan.global_position.distance_to(r.pan_home().origin) < 0.01)
	for s: Limb in lay:
		check("with the slices in it", r.pan.to_local(s.global_position).length() < 0.2, r.pan.to_local(s.global_position))
	check("there were some", not lay.is_empty(), lay.size())


func _bird() -> void:
	if Animals.at(k) == null:
		return
	var hen := await hang("hen") as Animal
	check("a chicken hangs there too", r.hung == hen and hen.seat_on != null and r.parts().size() == hen.plan.size(), r.parts().size())
	var low := INF
	for p in r.parts():
		low = minf(low, p.low())
	check("over the pan, not in it", low > r.pan.global_position.y + 0.1, low)
	var t := 0.0
	while t < 400.0 and r.parts()[0].by_crust()[1] < 0.5:
		roast(10.0)
		t += 10.0
	check("done in a few minutes", t < 260.0 and r.parts().all(func(p: Limb) -> bool: return p.by_crust()[0] > 0.6), [t, r.parts().map(func(p: Limb) -> float: return p.by_crust()[0])])
	await with_knife()
	var had := hen.left_on()
	for i in 3:
		f.look_to(r.hook.global_position + Vector3.DOWN * 0.3)
		await click()
		await wait(2.4)
	check("the knife takes slices off it", slices().size() >= 2, slices().size())
	check("what is left still hangs there", r.hung == hen and hen.left_on() >= had - 2, hen.left_on())


func _late_friend() -> void:
	var leg := await hang() as Limb
	golden(0.5, 0.03)
	r.push(0.1)
	r.flick(5.0)
	await wait(1.0)
	var w: Dictionary = bytes_to_var(var_to_bytes(r.pack()))
	var turn := r.turn
	r.unpack(w)
	check("a friend who comes late sees it hang there", r.hung == leg and leg.on_body == r.hook and absf(r.turn - turn) < 0.3, r.turn)
	check("and the raw one on its peg", r._leg == int(w.leg), [r._leg, w.leg])
	await wait(0.3)
	check("nothing jumps", leg.global_position.distance_to((r._bow() * r.hangs(leg)).origin) < 0.05)


func _afresh() -> void:
	await hang()
	golden(0.8, 0.05)
	r.push(0.2)
	k.tidy()
	await wait(2.0)
	check("starting over, nothing hangs on the hook", r.hung == null)
	check("a raw leg is on the peg", r._leg >= 0 and k.thing(r._leg) != null and not (k.thing(r._leg) as Limb).crust.touched, r._leg)
	check("the pole stands where it stood", absf(r._to_swing - Roast.START) < 0.01, r._to_swing)
	check("no slices lie about", slices().is_empty(), slices().size())
