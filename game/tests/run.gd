extends Node
## Checks the rules of the kitchen without a screen:
##   godot --headless --fixed-fps 60 res://tests/run.tscn
## The hands are moved freely in space here, the way a VR controller would, not through mouse or touch.

var main := Main.new()
var k: Kitchen
var bad := 0
var good := 0


func _ready() -> void:
	OnTable.before()
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	OnTable.ladle(k)                                       # it hangs in the big pot otherwise
	OnTable.loose(k)
	var all := [_grips, _two_free_hands, _full_bowl, _dough_amount, _dough_travels, _falls_off, _hand_over, _tidy, _pouring, _in_and_out, _putting_down, _kneading, _stirring, _fingers, _quick, _a_player]
	var only := OS.get_cmdline_user_args()                   # run.tscn -- _pouring _fingers: just these
	for t: Callable in all:
		if only and String(t.get_method()) not in only:
			continue
		await t.call()
		for h in k.my_cook().hands:                             # the next one starts with empty hands
			k.release(h)
		k.tidy()
		await wait(0.6)
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(what: String, ok: bool, more: Variant = "") -> void:
	if ok:
		good += 1
	else:
		bad += 1
		print("WRONG  ", what, "  ", more)


func thing(kind: String, nth := 0) -> Item:
	for it in k.items:
		if it.kind == kind:
			if nth == 0:
				return it
			nth -= 1
	return null


## a pair of hands that nobody's mouse is moving
func hands() -> Array[Hand]:
	_flat = k.flat
	k.flat = null
	return k.my_cook().hands


func give_back() -> void:
	if _flat:
		k.flat = _flat
		_flat = null


var _flat: FlatHands


## moves a hand smoothly from where it is, like an arm would
func glide(h: Hand, to: Transform3D, secs: float) -> void:
	var from := h.aim
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		t += 1.0 / 60.0
		h.aim = from.interpolate_with(to, smoothstep(0, 1, minf(1.0, t / secs)))


func take(h: Hand, it: Item, near: Vector3) -> void:
	var arm := it.global_basis.inverse() * (k.my_cook().shoulder(h.side) - it.global_position)
	h.grip = it.grip_for(h.side, near, arm)
	h.aim = it.global_transform * h.grip
	k.grab(h, it, h.grip)


# ------------------------------------------------------------

func _grips() -> void:
	for it in k.items:
		if it is Bucket or it is Animal or it is Haul:       # its handle turns, tests/soup.gd looks at it. A whole sheep is held by its shanks, see tests/animals.gd. A station: tests/stations_move.gd
			continue
		for side in [1.0, -1.0]:
			for near in [Vector3(0.1, 0.05, 0), Vector3(-0.1, 0.05, 0.02), Vector3(0, 0.05, 0.1), Vector3(0, 0.02, -0.1)]:
				var g := it.grip_for(side, near, Vector3(0.1 * side, 0.4, -0.5))
				var far := minf(ShapeMath.distance(it.shapes(), g.origin), ShapeMath.distance(it.card.grips.filter(func(b: Dictionary) -> bool: return b.has("bar")), g.origin))      # a sheep's legs are no bodies
				check("%s: the palm lies on it" % it.kind, far > -0.004 and far < 0.09, far)
				check("%s: a hand is not mirrored" % it.kind, absf(g.basis.determinant() - 1.0) < 0.01)


func _two_free_hands() -> void:
	var h := hands()
	var pot := thing("pot")
	take(h[0], pot, Vector3(-0.198, 0.13, 0))
	take(h[1], pot, Vector3(0.198, 0.13, 0))
	check("both hands hold the pot", pot.holders.size() == 2)
	check("each has its own handle", h[0].grip.origin.distance_to(h[1].grip.origin) > 0.3)
	var up := Transform3D(Basis(Vector3.UP, 0.6) * Basis(Vector3.RIGHT, 0.4), Vector3(0.1, 1.45, -0.2))
	var a := h[0].aim
	var b := h[1].aim
	var t := 0.0
	var at := pot.global_transform
	while t < 1.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		var now := at.interpolate_with(up, smoothstep(0, 1, t))
		h[0].aim = now * at.affine_inverse() * a
		h[1].aim = now * at.affine_inverse() * b
	await wait(0.4)
	check("the pot goes where two hands carry it", pot.global_position.distance_to(up.origin) < 0.002, pot.global_position)
	check("and turns with them", pot.global_basis.y.angle_to(up.basis.y) < 0.06, pot.global_basis.y)
	k.release(h[0])
	check("one hand still holds it", pot.holders.size() == 1 and pot.mine())
	k.release(h[1])
	await wait(1.2)
	check("let go, it lands on the table", absf(pot.global_position.y - 1.0) < 0.35 and pot.linear_velocity.length() < 0.3, pot.global_position)
	give_back()


func _full_bowl() -> void:
	var h := hands()
	var bowl := thing("bowl")
	take(h[0], bowl, Vector3(-0.08, 0.06, 0))
	var full := k.riders(bowl).size()
	check("eight walnuts in the bowl", full == 8, full)
	var start := h[0].aim
	await glide(h[0], start.translated(Vector3(-0.35, 0.22, 0.1)), 0.45)
	await glide(h[0], start.translated(Vector3(0.1, 0.10, 0.0)), 0.45)
	await wait(0.2)
	var lost := k.items.filter(func(i: Item) -> bool: return i.kind == "walnut" and i not in k.riders(bowl)).map(func(i: Item) -> Vector3: return i.global_position - bowl.global_position)
	check("a quick walk with a level bowl spills nothing", lost.is_empty(), lost)
	var over := bowl.global_transform
	over.origin += Vector3(0, 0.15, 0)
	over.basis = Basis(Vector3.BACK, 2.2) * over.basis
	await glide(h[0], over * h[0].grip, 0.5)
	await wait(0.6)
	check("tipped over, it empties", k.riders(bowl).size() == 0, k.riders(bowl).size())
	k.release(h[0])
	give_back()


func _dough_amount() -> void:
	var d := thing("dough") as Dough
	var before := d.amount()
	var wide := d.radius
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 120:
		d.press([[rng.randf_range(-0.05, 0.05), rng.randf_range(-0.05, 0.05), rng.randf_range(0.004, 0.03), 0.033], [rng.randf_range(-0.08, 0.08), rng.randf_range(-0.08, 0.08), 0.01, 0.0125]])
	d._new_body()
	check("pressing never makes or loses dough", absf(d.amount() / before - 1.0) < 0.002, d.amount() / before)
	check("pressed dough gets wider", d.radius > wide * 1.15, d.radius)
	check("but not endlessly", d.radius < 0.22, d.radius)
	var low := 9.0
	for y in d.h:
		low = minf(low, y)
	check("no holes, no broken numbers", low > 0.0005 and is_finite(d.amount()), low)


func _dough_travels() -> void:
	var d := thing("dough") as Dough
	d.press([[0.01, 0.0, 0.02, 0.036], [0.03, 0.03, 0.02, 0.0125]])
	var other := Dough.new()
	other.setup("dough", 1, d.home, k)
	other.unpack(d.pack())
	var far := 0.0
	for i in Dough.N:
		far = maxf(far, absf(other.h[i] - d.h[i]))
	check("a late friend gets the same lump", far < 0.0015, far)
	check("the message is small", d.pack().size() < 6000, d.pack().size())
	other.free()


func _falls_off() -> void:
	var o := thing("onion")
	o.global_position = Vector3(0.0, 1.2, -1.5)
	o.reset_physics_interpolation()
	await wait(1.2)
	check("what misses the table falls", o.global_position.y < 0.5, o.global_position)
	await wait(2.6)
	check("and lies there for whoever picks it up", o.global_position.y > -0.1 and o.global_position.y < 0.5, o.global_position)
	o._lost = o.stays() - 0.3
	await wait(1.6)
	check("forgotten, it comes back by itself", o.global_position.y > 0.95, o.global_position)


func _hand_over() -> void:
	var friend := k.add_cook(77, 1, "Friend")
	var bowl := thing("bowl")
	var h := hands()
	take(h[0], bowl, Vector3(-0.08, 0.05, 0))
	var full := bowl.cargo.size()
	check("the walnuts come along", full == 8, full)
	k._hold(77, 0, bowl.id, bowl.grip_for(1.0, Vector3(0.08, 0.05, 0), Vector3(0, 0.4, 0.5)))
	friend.hands[0].aim = bowl.global_transform * friend.hands[0].grip
	check("a friend takes the bowl out of your hand", bowl.holders.size() == 1 and bowl.boss == 77 and not bowl.mine() and h[0].held == null)
	check("and nothing of it stays with you", bowl.cargo.is_empty())
	bowl.hear(Transform3D(Basis(), Vector3(0, 1.3, 0.3)), Vector3.ZERO)
	await wait(0.6)
	check("who only watches it sees it move", bowl.global_position.distance_to(Vector3(0, 1.3, 0.3)) < 0.01, bowl.global_position)
	take(h[0], bowl, Vector3(-0.08, 0.05, 0))
	check("and you can take it back", bowl.holders.size() == 1 and bowl.mine() and friend.hands[0].held == null)
	k.release(h[0])
	k._hold(77, 0, bowl.id, Transform3D())
	k.drop_cook(77)
	check("a friend who leaves drops it, and the host looks after it", bowl.holders.is_empty() and bowl.mine())
	give_back()


func _tidy() -> void:
	thing("basket").global_position = Vector3(0.3, 1.2, 0.2)
	k.tidy()
	await wait(0.5)
	for it in k.items:
		check("%s stands in its place" % it.kind, it.global_position.distance_to(it.home.origin) < 0.10, it.global_position - it.home.origin)
	var all := k.whole()
	if Net.small(all).size() >= 40000:                        # it goes in slices and is there within a second. Who adds much sees here what takes the room
		for part: Variant in all:
			print("     %s: %d" % [part, var_to_bytes(all[part]).size()])
	check("the whole kitchen is small enough for somebody who joins", Net.small(all).size() < 40000, [var_to_bytes(all).size(), Net.small(all).size()])
	check("and comes out of it as it was", var_to_bytes(Net.large(Net.small(all))) == var_to_bytes(all))


# ------------------------------------------------------------ from here on with one button, like a mouse or a finger

## turns the head to a spot on a thing
func look(it: Item, spot := Vector3(0, 0.02, 0), secs := 0.25) -> void:
	await look_at_place(func() -> Vector3: return it.global_transform * spot, secs)


func look_at_place(at: Callable, secs := 0.25) -> void:
	var c := k.my_cook()
	var yaw := c.yaw
	var pitch := c.pitch
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		k.flat.look_to(at.call())
		k.flat.look = Vector2(0.01, 0) if t < secs * 0.5 else Vector2.ZERO
		var e := smoothstep(0, 1, minf(1.0, t / secs))
		c.yaw = lerp_angle(yaw, c.yaw, e)
		c.pitch = lerpf(pitch, c.pitch, e)
	await get_tree().process_frame


func stand(x: float, z := -1.05) -> void:
	give_back()
	var c := k.my_cook()
	c.place = Vector2(x, z)
	c.yaw = PI if z < 0 else 0.0
	c.pitch = -0.6
	k.flat.by_finger = false
	k.flat.grip = false
	await wait(0.2)


func click() -> void:
	k.flat.grip = true
	for i in 4:
		await get_tree().process_frame
	k.flat.grip = false
	await wait(0.5)


## the emptiest place on the counter, not further than this from the cook's edge
func free_spot(most_z := 0.36) -> Vector3:
	var best := Vector3.ZERO
	var most := -1.0
	for i in 27:
		for j in 12:
			var p := Vector2(-1.17 + i * 0.09, -0.62 + j * 0.09)
			var room := 9.0
			for o in k.items:
				if o.global_position.y > Kitchen.TOP - 0.1 and o.holders.is_empty() and o.skin.mesh:
					room = minf(room, Vector2(o.global_position.x, o.global_position.z).distance_to(p) - o.wide())
			if p.y <= most_z and room > most:
				most = room
				best = Vector3(p.x, Kitchen.TOP, p.y)
	return best


func held() -> Item:
	return k.flat.hand().held


func drag(by: Vector2, secs: float) -> void:
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		k.flat.drag += by * get_process_delta_time() / secs


func pick(it: Item, spot := Vector3(0, 0.03, 0)) -> void:
	var c := k.my_cook()
	var from := c.place
	var there := it.global_position
	await look(it, spot)
	if absf(from.y + 1.08) < 0.12 and absf(there.z) < 0.74 and absf(there.x) < 1.72:
		for x: float in [from.x, there.x, there.x + 0.45, there.x - 0.45]:      # along the counter until nothing stands before it, and back
			c.place.x = clampf(x, -1.40, 1.20)
			await look(it, spot)
			if k.flat.over == it and k.flat.job == "take":
				break
			await wait(0.4)                                  # the head leans over the table
			await look(it, spot)
			if k.flat.over == it and k.flat.job == "take":
				break
	await click()
	check("one click takes the " + it.kind, held() == it, held().kind if held() else "nothing")
	if c.place != from:
		c.place = from
		await wait(0.3)


## clicks on a place on the table
func put(x: float, z: float) -> void:
	await look_at_place(func() -> Vector3: return Vector3(x, 1.0, z))
	await click()


func inside(it: Item, pot: Item) -> bool:
	var d := it.global_position - pot.global_position
	return Vector2(d.x, d.z).length() < 0.15 and d.y < 0.16 and d.y > -0.01


func _pouring() -> void:
	for secs: float in [0.15, 0.4, 1.2]:
		await stand(0.1)
		var pot := thing("pot")
		var was := pot.global_position
		var bowl := thing("bowl")
		await pick(bowl, Vector3(0.078, 0.07, 0))
		await look(pot, Vector3(0, 0.08, 0))
		k.flat.grip = true
		await wait(0.25)
		check("over the pot you pour", k.flat.state == FlatHands.POUR, k.flat.job)
		await drag(Vector2(0, 0.55), secs)
		await wait(1.5)                                      # a bowl turns over in about a second, however fast the hand pulls
		var n := k.items.filter(func(i: Item) -> bool: return i.kind == "walnut" and inside(i, pot)).size()
		check("one pull empties the bowl into the pot (%.1f s)" % secs, n == 8, n)
		check("the pot stays where it is (%.1f s)" % secs, pot.global_position.distance_to(was) < 0.01, pot.global_position - was)
		k.flat.grip = false
		await wait(0.4)
		check("and the bowl is still in your hand", held() == bowl)
		await put(0.2, 0.42)
		check("until you put it down", held() == null and bowl.global_basis.y.y > 0.98 and absf(bowl.global_position.y - 1.0) < 0.01, bowl.global_position)
		k.tidy()
		await wait(0.5)
	# half a pull and back again: some of it stays
	await stand(0.1)
	await pick(thing("bowl"), Vector3(0.078, 0.07, 0))
	await look(thing("pot"), Vector3(0, 0.08, 0))
	k.flat.grip = true
	await wait(0.25)
	await drag(Vector2(0, 0.09), 0.3)
	await wait(0.3)
	k.flat.grip = false
	await wait(0.5)
	check("a small pull pours nothing out", held().cargo.size() == 8, held().cargo.size())
	await put(0.56, -0.30)


func _in_and_out() -> void:
	await stand(0.1)
	var pot := thing("pot")
	var was := pot.global_position
	var out := func(what: String) -> void:
		check(what + " leaves the pot in its place", pot.global_position.distance_to(was) < 0.01, pot.global_position - was)
	for n in 3:
		await pick(thing("onion", n) if n < 2 else thing("carrot"))
		await look(pot, Vector3(0, 0.08, 0))
		await click()
		await wait(0.4)
		check("click on the pot and it falls in (%d)" % n, inside(thing("onion", n) if n < 2 else thing("carrot"), pot))
	out.call("throwing things in")
	var ladle := thing("ladle")
	await pick(ladle, Vector3(0, 0.25, 0.237))
	await look(pot, Vector3(0, 0.08, 0))
	await click()
	await wait(0.8)
	check("a click with the empty ladle is one scoop", held() == ladle and k.ask("pours", ladle), held())
	await look(pot, Vector3(0, 0.08, 0))
	await click()
	await wait(0.6)
	check("and with the full one it stays in there: the ladle lies across the pot", ladle in k.riders(pot) and held() == null, ladle.global_position - pot.global_position)
	check("its handle leans over the rim", (ladle.global_transform * Vector3(0, 0.318, 0.287)).y > k.rim_of(pot), ladle.global_transform * Vector3(0, 0.318, 0.287))
	out.call("the ladle")
	await pick(ladle, Vector3(0, 0.265, 0.248))
	await put(0.48, -0.62)                                   # at the edge before you: over the pan it would pour out the soup it has brought along
	check("and comes out again", not inside(ladle, pot) and held() == null, ladle.global_position)
	var lid := thing("lid")
	await pick(lid, Vector3(0, 0.08, 0))
	await look(pot, Vector3(0, 0.12, 0))
	await click()
	await wait(0.4)
	var d := lid.global_position - pot.global_position
	check("the lid lies on the pot", d.y > 0.14 and d.y < 0.19 and Vector2(d.x, d.z).length() < 0.02 and lid.global_basis.y.y > 0.97, "%s up %.2f" % [d, lid.global_basis.y.y])
	out.call("the lid")
	var all := k.items.filter(func(o: Item) -> bool: return o.inside == pot)       # the lid and what swims; the ladle may have caught one of the onions
	await pick(pot, Vector3(0.198, 0.13, 0))
	check("both hands carry the pot", pot.holders.size() == 2)
	var along := k.items.filter(func(o: Item) -> bool: return o in pot.cargo or o.afloat and o.inside == pot).size()
	check("with all that is in it", along == all.size() + int(not lid in all) and along >= 3, along)       # the lid as cargo, what swims goes with the soup
	await put(0.0, 0.1)
	await wait(0.4)
	check("and set it down full", held() == null and all.all(func(o: Item) -> bool: return inside(o, pot) or o == lid) and lid.global_position.y - pot.global_position.y > 0.14)


## whatever you click, things find a free place and nothing else moves
func _putting_down() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for kind: String in ["bowl", "pot", "basket", "board", "ladle", "loaf_1", "carrot", "lid"]:
		await stand(rng.randf_range(-0.3, 0.3))
		var it := thing(kind)
		for turn in 4:
			if held() == null:
				await look(it, Vector3(0, 0.25, 0.237) if kind == "ladle" else (Vector3(0.198, 0.13, 0) if kind == "pot" else (Vector3(0, 0.03, 0.2) if kind == "board" else (Vector3(-0.19, 0.08, 0) if kind == "basket" else (Vector3(0.078, 0.07, 0) if kind == "bowl" else Vector3(0, 0.03, 0))))))
				await click()
			if held() != it:
				k.tidy()                                          # something stands in front of it: that is not a fault
				await wait(1.5)                                   # until the ladle has fallen over and the carrot lies
				if held():
					await put(0.0, -0.6)
				continue
			var before := {}
			for o in k.items:
				if o != it and o not in it.cargo and o.sleeping:      # what still rolls or falls over moves by itself
					before[o] = o.global_position
			await put(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.7, 0.1))
			if k.flat.state == FlatHands.POUR:                # there was a bowl under it: then all that is in it goes in there
				await wait(2.5)
				continue
			await wait(0.3)
			if held():
				k.flat.done.erase("x")                           # no room there, or it fits into something: also fine
			for o: Item in before:
				if o.holders or o.inside:                          # you clicked right on it: the other hand took it. And what swims in the pot drifts about
					continue
				check("putting the %s down moves no %s" % [kind, o.kind], Vector2(o.global_position.x - before[o].x, o.global_position.z - before[o].z).length() < 0.012, o.global_position - before[o])      # a carrot may turn on to its side by itself
			if held() == null:
				var on := it.global_position.y > 0.99 and it.global_position.y < 1.3
				check("the %s lies on the table, or if that is full on the ground before you" % kind, on or it.global_position.y < 0.1 and it.laid and kind in ["board", "basket"], it.global_position)
		if held():
			await put(0.0, -0.6)
			await put(-0.9, -0.5)
		k.tidy()
		await wait(1.5)


func _kneading() -> void:
	var c := k.my_cook()                                    # its table is the one at the cook's left end
	var home: Vector2 = Places.TABLES.end_left[0]
	c.place = home - Vector2(0.76, 0)
	c.yaw = c.table_yaw()
	await wait(0.2)
	var d := thing("dough") as Dough
	var amount := d.amount()
	var wide := d.radius
	await look(d, Vector3(0, 0.03, 0))
	k.flat.grip = true
	await wait(0.5)
	check("holding the button leans on the dough", k.flat.state == FlatHands.WORK and k.flat.job == "knead" and d.presses > 0, d.presses)
	for i in 6:                                            # small circles only press it flat
		await drag(Vector2(0.02, 0.02 if i % 2 else -0.02), 0.25)
		await drag(Vector2(-0.02, 0.0), 0.25)
	var now := (d.far_out(Vector2.RIGHT) + d.far_out(Vector2.LEFT)) * 0.5
	check("leaning on it makes it wider", now > wide * 1.02, now / wide)
	check("nothing was folded yet", d.kneaded == 0.0, d.kneaded)
	for i in 5:                                            # out and back: pushed away and folded over
		await drag(Vector2(0.0, -0.26), 0.35)
		await drag(Vector2(0.0, 0.24), 0.4)
		await wait(0.35)
	check("out and back folds it over", d.kneaded > 0.2, d.kneaded)
	k.flat.grip = false
	await wait(1.8)
	check("it draws itself up into a round lump again", d.radius < 0.13 and d.tall > 0.035, [d.radius, d.tall])
	check("and loses nothing", absf(d.amount() / amount - 1.0) < 0.002)
	check("the dough stays where it was", d.global_position.distance_to(d.home.origin) < 0.13, d.global_position.distance_to(d.home.origin))
	await pick(d, Vector3(0, 0.02, 0))
	await put(home.x - 0.15, home.y + 0.30)           # the free wood at its other end
	await wait(0.4)
	check("a click picks the dough up and puts it down", held() == null and d.global_position.y < 1.05 and d.global_position.distance_to(d.home.origin) > 0.2, [d.global_position, k.flat.job, k.flat.state, k.flat._place_ok, d.radius, k.flat._spot])


func _stirring() -> void:
	await stand(0.1)
	var pot := thing("pot")
	await pick(thing("onion"))
	await look(pot, Vector3(0, 0.08, 0))
	await click()
	await wait(0.3)
	await pick(thing("ladle"), Vector3(0, 0.25, 0.237))
	await look(pot, Vector3(0, 0.08, 0))
	k.flat.grip = true
	await wait(0.3)
	check("the ladle in the pot stirs", k.flat.state == FlatHands.STIR, k.flat.job)
	var turned := 0.0
	var last := thing("onion").global_position - pot.global_position
	var t := 0.0
	while t < 3.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		k.flat.drag += Vector2.from_angle(t * 6.0) * 0.9 * get_process_delta_time()
		var now := thing("onion").global_position - pot.global_position
		turned += absf(angle_difference(atan2(last.x, last.z), atan2(now.x, now.z)))
		last = now
	check("and the onion goes round with it", turned > 4.0, turned)
	check("without jumping out", inside(thing("onion"), pot))
	k.flat.grip = false
	await wait(0.3)
	await put(-0.1, -0.6)


# ------------------------------------------------------------ real touches

func _finger(i: int, p: Vector2, what: int, by := Vector2.ZERO) -> void:
	var size := main.view.size
	if what == 0:
		var d := InputEventScreenDrag.new()
		d.index = i
		d.position = p * size
		d.relative = by * size
		main.touch._unhandled_input(d)
	else:
		var t := InputEventScreenTouch.new()
		t.index = i
		t.position = p * size
		t.pressed = what > 0
		main.touch._unhandled_input(t)


func _on_glass(p: Vector3) -> Vector2:
	return k.my_cook().camera.unproject_position(p) / Vector2(main.view.view.size)


func _slide(i: int, a: Vector2, b: Vector2, secs: float) -> void:
	var t := 0.0
	var was := a
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		var now := a.lerp(b, minf(1.0, t / secs))
		_finger(i, now, 0, now - was)
		was = now


func _fingers() -> void:
	main.hud.touch = true
	main.hud.cooking(true)
	await stand(0.1)
	var onion := thing("onion")
	var pot := thing("pot")
	var p := _on_glass(onion.global_position + Vector3.UP * 0.03)
	_finger(0, p, 1)
	await wait(0.08)
	_finger(0, p, -1)
	await wait(0.5)
	check("a tap takes the onion", held() == onion)
	p = _on_glass(pot.global_position + Vector3.UP * 0.1)
	_finger(0, p, 1)
	await wait(0.08)
	_finger(0, p, -1)
	await wait(0.9)
	check("a tap on the pot drops it in", inside(onion, pot) and held() == null, k.flat.state)
	# dragging a thing over the table
	var o2 := thing("onion", 1)
	var a := _on_glass(o2.global_position + Vector3.UP * 0.03)
	var b := _on_glass(Vector3(0.55, 1.0, -0.64))
	_finger(0, a, 1)
	await wait(0.3)                                          # it rests a moment: a swipe at once would look around
	await _slide(0, a, b, 0.6)
	await wait(0.1)
	_finger(0, b, -1)
	await wait(0.8)
	check("a thing can be dragged across the table", held() == null and Vector2(o2.global_position.x - 0.55, o2.global_position.z + 0.64).length() < 0.1, o2.global_position)
	# pouring with one finger: drag the bowl over the pot, wait a moment, pull down
	var bowl := thing("bowl")
	a = _on_glass(bowl.global_position + Vector3.UP * 0.05)
	_finger(0, a, 1)
	await wait(0.3)
	b = _on_glass(pot.global_position + Vector3.UP * 0.1)
	await _slide(0, a, b, 0.5)
	await wait(0.6)
	check("a bowl dragged over the pot starts to pour", k.flat.state == FlatHands.POUR, [k.flat.state, k.flat.job, held(), k.flat._dwell, k.flat.at, b, k.flat._hit.get("collider"), held().cargo.size() if held() else -1])
	await _slide(0, b, b + Vector2(0, 0.5), 0.6)
	await wait(1.0)
	var n := k.items.filter(func(i: Item) -> bool: return i.kind == "walnut" and inside(i, pot)).size()
	check("and one finger empties it", n == 8, n)
	_finger(0, b, -1)
	await wait(0.5)
	# looking around, walking
	var yaw := k.my_cook().yaw
	_finger(0, Vector2(0.8, 0.2), 1)
	await _slide(0, Vector2(0.8, 0.2), Vector2(0.4, 0.2), 0.3)
	_finger(0, Vector2(0.4, 0.2), -1)
	check("dragging looks around", absf(angle_difference(yaw, k.my_cook().yaw)) > 0.3, angle_difference(yaw, k.my_cook().yaw))
	check("and keeps the bowl in the hand", held() == bowl)
	var at := k.my_cook().place
	var s := main.hud.stick_at() / main.hud.size
	_finger(1, s, 1)
	await _slide(1, s, s + Vector2(0.05, 0.06), 0.5)
	_finger(1, s, -1)
	check("the stick walks", k.my_cook().place.distance_to(at) > 0.2, k.my_cook().place - at)
	await wait(0.1)
	check("and stops", k.flat.walk == Vector2.ZERO)
	main.hud.touch = false
	main.hud.cooking(true)
	main.touch.used = false


## a touchpad click and a light tap can start and end between two frames
func _quick() -> void:
	await stand(0.1)
	var onion := thing("onion")
	await look(onion)
	k.flat.grip = true
	k.flat.grip = false
	await wait(0.6)
	check("a click shorter than a frame takes the onion", held() == onion, "%s held %s job %s over %s" % [onion.global_position, held(), k.flat.job, k.flat.over])
	await look_at_place(func() -> Vector3: return Vector3(0.1, 1.0, 0.45))
	k.flat.grip = true
	k.flat.grip = false
	await wait(0.8)
	check("and the next one puts it down", held() == null)
	main.hud.touch = true
	main.hud.cooking(true)
	var o2 := thing("onion", 1)
	await look(o2)
	var p := _on_glass(o2.global_position + Vector3.UP * 0.03)
	_finger(0, p, 1)
	_finger(0, p, -1)
	await wait(0.6)
	check("a tap shorter than a frame takes one too", held() == o2)
	main.hud.touch = false
	main.hud.cooking(true)
	main.touch.used = false


# ------------------------------------------------------------ somebody who just tries everything

func _a_player() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	await stand(0.0)
	var low := 0
	var fell := {}
	var had := {}                                            # what they took into their hands they may also throw away
	for turn in 60:
		if rng.randf() < 0.15:
			k.flat.walk = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			await wait(rng.randf_range(0.2, 0.8))
			k.flat.walk = Vector2.ZERO
		var all := k.items.filter(func(x: Item) -> bool: return not x.kind.begins_with("big"))      # not the big pot over there: nothing there can fall off the cart
		var it: Item = all[rng.randi() % all.size()]
		if rng.randf() < 0.7:
			await look(it, Vector3(0, 0.03, 0), rng.randf_range(0.08, 0.3))
		else:
			await look_at_place(func() -> Vector3: return Vector3(it.global_position.x + 0.2, 1.0, it.global_position.z * 0.5), 0.2)
		k.flat.grip = true
		await wait(rng.randf_range(0.03, 0.5))
		if rng.randf() < 0.6:
			await drag(Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.2, 0.6)), rng.randf_range(0.1, 0.6))
		for i in 2:
			if i:
				k.flat.grip = false
				await wait(rng.randf_range(0.05, 0.4))
			for h in k.my_cook().hands:
				if h.held:
					had[h.held.id] = true
					for o in h.held.cargo:                          # and what lies in it they may pour out, beside the cart too
						had[o.id] = true
		for o in k.items:
			if not o.global_position.is_finite():
				check("everything stays somewhere", false, o.kind)
			elif o.global_position.y < k.top_at(Vector2(o.global_position.x, o.global_position.z)) - 0.1 and o.holders.is_empty() and o.inside == null and not o.card.has("hangs") and not o.shelved and not o is Bucket and not o is Trug and not had.has(o.id) and o.home.origin.y > 0.6 and o.global_position.distance_to(o.home.origin) > 0.3:
				low += 1
				fell[o.kind + str(o.id)] = o.global_position
	check("clicking around for a while knocks next to nothing off the cart", low < 12, [low, fell])
	for h in k.my_cook().hands:
		check("no hand is stuck in a job", k.flat.state in [FlatHands.FREE, FlatHands.CARRY], k.flat.state)
	if held():
		await put(0.0, -0.6)
		if held():
			k.release(k.flat.other()) if k.flat.other().held else null
			k.release(k.flat.hand())
