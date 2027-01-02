extends Node
## Chopping with the button held, sweeping the pieces up and tipping them in:   godot --headless --fixed-fps 60 res://tests/sweeping.tscn

const BESIDE := Vector3(-0.575, 1.034, -0.53)         # on the board, next to the first slice. Nearer to the cook the knife's own place is meant, in this old camp

var main := Main.new()
var k: Kitchen
var f: FlatHands
var heap: Heap
var bad := 0
var good := 0


func _ready() -> void:
	OnTable.wide()
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	f = k.flat
	heap = k.get_node("Cuts").heap
	await wait(0.8)
	var only := OS.get_cmdline_user_args()
	for t: Callable in _all():
		if only and String(t.get_method()) not in only:
			continue
		await t.call()
		f.grip = false
		f.walk = Vector2.ZERO
		await wait(0.4)
		if f.hand().held:
			k.release(f.other()) if f.other().held else null
			k.release(f.hand())
		for it: Item in k.items.duplicate():                    # what the last check cut up is not in the way of the next one
			if it is Food and it.id >= 7000 and it.id < 35000:
				k.vanish(it)
		k.tidy()
		k.my_cook().place = Vector2(-0.2, -1.05)
		k.my_cook().yaw = k.my_cook().table_yaw()
		await wait(1.0)
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


## the back first: the carrot that stands in for the fish rolls onto its side once the table has been tidied
func _all() -> Array:
	return [_along_the_back, _chop_sweep_tip, _click_does_it, _in_one_go, _empty_hand, _whole_board, _beef, _walking_off, _lay_down, _by_finger, _squashed, _smaller, _thick_end, _beside_a_half, _click_on_heap, _lies_wrong]


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(what: String, ok: bool, more: Variant = "") -> void:
	good += int(ok)
	bad += int(not ok)
	print("%s %s  %s" % ["fine  " if ok else "WRONG ", what, more])


func thing(kind: String) -> Item:
	for it in k.items:
		if it.kind == kind and it.id < 1000:
			return it
	return null


func look(p: Vector3) -> void:
	for i in 14:                                          # the head bends while it turns
		f.look_to(p)
		await get_tree().process_frame


func click(p: Vector3) -> void:
	await look(p)
	f.grip = true
	await wait(0.05)
	f.grip = false
	await wait(0.02)


## the button is down and the hand goes this far, in heights of the picture
func swipe(far: float, secs: float) -> void:
	var t := 0.0
	while t < secs:
		var dt := get_process_delta_time()
		f.drag += Vector2(far * dt / secs, 0)
		t += dt
		await get_tree().process_frame


func _finger(p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = p
	e.pressed = down
	main.touch._unhandled_input(e)


func _on_glass(p: Vector3) -> Vector2:
	return k.my_cook().camera.unproject_position(p) / Vector2(main.view.view.size) * main.view.size


func tap(p: Vector3) -> void:
	var at := _on_glass(p)
	_finger(at, true)
	await wait(0.08)
	_finger(at, false)


## a finger comes down there, goes this far in heights of the picture, and is lifted
func stroke(p: Vector3, far: float, secs: float) -> void:
	var at := _on_glass(p)
	_finger(at, true)
	await wait(0.12)
	var way := Vector2(far * main.view.size.y, 0)
	var t := 0.0
	while t < secs:
		var dt := minf(get_process_delta_time(), secs - t)
		var e := InputEventScreenDrag.new()
		at += way * dt / secs
		e.position = at
		e.relative = way * dt / secs
		main.touch._unhandled_input(e)
		t += dt
		await get_tree().process_frame
	_finger(at, false)


func slices(root: int) -> Array:
	return k.items.filter(func(o: Item) -> bool: return o is Food and o.root == root and o.id != root)


func inside(what: Array, v: Item) -> int:
	return what.filter(func(o: Item) -> bool: return k.vessel_at(o.global_position, o) == v and (o.inside == null or o.afloat)).size()


## takes the knife and chops the carrot on the board. Gives back its slices
func chop() -> Array:
	var c := thing("carrot")
	await click(thing("knife").global_position)
	await wait(0.8)
	await look(c.global_transform * Vector3(0, 0.02, -0.09))
	f.grip = true
	await wait(0.3)
	await swipe(-0.45, 2.2)
	f.grip = false
	await wait(0.5)
	return slices(c.id)


func _chop_sweep_tip() -> void:
	var s := await chop()
	check("holding chops on and on", s.size() >= 8, s.size())
	var thick := s.map(func(o: Food) -> float: return o.thin())
	check("into slices as thick as the hand is fast", thick.filter(func(x: float) -> bool: return x > 0.004 and x < 0.03).size() >= s.size() - 2)
	await wait(0.6)
	check("the rest lies still", thing("carrot").linear_velocity.length() < 0.05 and thing("carrot").holders.is_empty(), thing("carrot").linear_velocity)
	await look(BESIDE)
	f.grip = true
	await wait(0.1)
	await swipe(-0.60, 0.9)                                 # past the last slice
	f.grip = false
	await wait(1.0)
	var knife := f.hand().held
	check("one swipe has nearly all of them on the blade", knife.kind == "knife" and knife.cargo.size() >= s.size() - 2, knife.cargo.size())
	var far := 0.0
	for o in knife.cargo:
		far = maxf(far, o.global_position.distance_to(knife.global_transform * Vector3(0, 0, -0.175)))
	check("and there they lie, none beyond the blade", far < 0.105, far)
	var n := knife.cargo.size()
	await click(thing("pot").global_position)
	await wait(1.5)
	check("one click and they are in the pot", inside(s, thing("pot")) >= n and knife.cargo.is_empty(), inside(s, thing("pot")))
	check("and the knife is a knife again", not knife.piled and not heap.loaded(knife))


func _click_does_it() -> void:
	var s := await chop()
	await click(BESIDE)
	await wait(1.7)
	check("a click fetches the whole trail", f.hand().held.cargo.size() >= s.size() - 1, "%d of %d" % [f.hand().held.cargo.size(), s.size()])


func _in_one_go() -> void:
	var s := await chop()
	await look(BESIDE)
	f.grip = true
	await wait(0.1)
	await swipe(-0.45, 0.8)
	var t := 0.0
	while t < 1.6:                                          # on to the pot, the button still down
		var d := thing("pot").global_position - f._job.work_at()
		f.drag += Vector2(-signf(d.x) * minf(absf(d.x), 0.02), -signf(d.z) * minf(absf(d.z), 0.02)) if absf(d.x) + absf(d.z) > 0.03 else Vector2.ZERO
		t += get_process_delta_time()
		await get_tree().process_frame
	f.grip = false
	await wait(1.2)
	check("board to pot without letting go", inside(s, thing("pot")) >= s.size() - 3, "%d of %d" % [inside(s, thing("pot")), s.size()])


func _empty_hand() -> void:
	var s := await chop()
	await click(ToolRest.home_of(thing("knife")).origin + Vector3.UP * 0.02)
	await wait(1.0)
	check("the knife lies down", f.hand().held == null)
	await click(s[s.size() / 2].global_position)
	await wait(1.4)
	var it := f.hand().held
	check("an empty hand takes a handful", it is Food and it.cargo.size() >= 3, it.cargo.size() if it else 0)
	if it == null:
		return
	var n := it.cargo.size() + 1
	await click(thing("pot").global_position)
	await wait(1.6)
	check("and drops it into the pot, one may miss", f.hand().held == null and inside(s, thing("pot")) >= n - 1, "%d of %d" % [inside(s, thing("pot")), n])


func _whole_board() -> void:
	var s := await chop()
	await click(ToolRest.home_of(thing("knife")).origin + Vector3.UP * 0.02)
	await wait(1.0)
	await click(thing("board").global_transform * Vector3(-0.1, 0.03, -0.2))
	await wait(1.0)
	check("both hands lift the board with everything on it", f.hand().held == thing("board") and f.hand().held.cargo.size() >= s.size(), f.hand().held.cargo.size() if f.hand().held else 0)
	await click(thing("pot").global_position)
	await wait(2.4)
	check("and tip it into the pot", inside(s, thing("pot")) >= s.size() - 2, "%d of %d" % [inside(s, thing("pot")), s.size()])


func _beef() -> void:
	var m := thing("meat")
	(thing("carrot") as Food).global_position += Vector3(0, 0, 9)
	m.fly(Vector3.ZERO, Vector3.ZERO)
	m.global_transform = Transform3D(Basis(Vector3.UP, PI / 2), thing("board").global_position + Vector3(0, 0.05, 0))
	await wait(0.6)
	await click(thing("knife").global_position)
	await wait(0.8)
	await look(m.global_transform * Vector3(0, 0.03, -0.07))
	f.grip = true
	await wait(0.3)
	await swipe(-0.34, 2.6)
	f.grip = false
	await wait(0.5)
	var s := slices(m.id)
	check("beef is sliced without getting stuck", s.size() >= 5, s.size())
	var end: Food = s.reduce(func(a: Food, b: Food) -> Food: return a if a.global_position.distance_to(m.global_position) > b.global_position.distance_to(m.global_position) else b)
	await click(Vector3(end.global_position.x, Kitchen.TOP, end.global_position.z + end.wide() + 0.03))
	await wait(1.7)
	check("thick slices come along too", f.hand().held.cargo.size() >= 5, f.hand().held.cargo.size())


func _walking_off() -> void:
	await chop()
	await look(BESIDE)
	f.grip = true
	await wait(0.1)
	await swipe(-0.15, 0.3)
	var n := f.hand().held.cargo.size()
	f.walk = Vector2(0, -1)
	await wait(0.6)
	check("walking off ends the sweep", f.state == FlatHands.CARRY, f.state)
	f.walk = Vector2.ZERO
	f.grip = false
	await wait(0.5)
	check("and the pile stays on the knife", n > 0 and f.hand().held.cargo.size() >= n - 1, "%d, then %d" % [n, f.hand().held.cargo.size()])


func _lay_down() -> void:
	await chop()
	await click(BESIDE)
	await wait(1.7)
	var pile: Array = f.hand().held.cargo.duplicate()
	var spot := Vector3(-0.36, Kitchen.TOP, -0.14)
	await click(spot)
	await wait(1.6)
	check("a click on the table lays the pile down there", f.hand().held.cargo.is_empty() and pile.all(func(o: Item) -> bool: return Vector2(o.global_position.x - spot.x, o.global_position.z - spot.z).length() < 0.2 and o.global_position.y > Kitchen.TOP - 0.01), pile.map(func(o: Item) -> Vector3: return (o.global_position - spot).snappedf(0.01)))


func _by_finger() -> void:
	main.hud.touch = true
	main.hud.cooking(true)
	var c := thing("carrot")
	await look(c.global_position)
	await tap(thing("knife").global_transform * Vector3(0, 0, 0.02))
	await wait(0.9)
	check("a tap takes the knife", f.hand().held == thing("knife"))
	await stroke(c.global_transform * Vector3(0, 0.02, -0.09), -0.28, 2.2)
	await wait(0.6)
	var s := slices(c.id)
	check("a finger that slides along the carrot chops it", s.size() >= 7, s.size())
	await stroke(BESIDE, -0.42, 0.45)
	await wait(1.2)
	check("a finger that swipes over the slices gathers them", f.hand().held.cargo.size() >= s.size() - 2, "%d of %d" % [f.hand().held.cargo.size(), s.size()])
	var n := f.hand().held.cargo.size()
	await look(Vector3(-0.2, 1.0, -0.3))
	await tap(thing("pot").global_position + Vector3.UP * 0.08)
	await wait(1.7)
	check("a tap on the pot tips them in", inside(s, thing("pot")) >= n - 1, "%d of %d" % [inside(s, thing("pot")), n])
	var o := thing("onion")
	await look(o.global_position - Vector3(0, 0, 0.1))
	await tap(o.global_position + Vector3.UP * 0.03)
	await wait(1.0)
	check("a tap on food that lies on no board: the other hand takes it", o in k.my_cook().hands.map(func(h: Hand) -> Item: return h.held) and slices(o.id).is_empty())
	await look(thing("board").global_position)
	await tap(thing("board").global_position + Vector3(0.19, 0.03, 0.08))      # not close to a slice that may be left, and not where the knife hangs in the picture: that would change hands
	await wait(1.2)
	check("a tap on the board and it lies there", o.holders.is_empty() and k.get_node("Cuts").on_board(o), o.global_position)
	await look(o.global_position)
	await tap(o.global_position + Vector3.UP * 0.03)
	await wait(0.6)
	check("a tap on food on the board is one cut", slices(o.id).size() == 1, slices(o.id).size())
	var fish: Food = k.items.filter(func(i: Item) -> bool: return i.kind == "carrot" and i.id != c.id and i.id < 1000)[0]
	fish.traits = fish.traits.duplicate()                    # as in _along_the_back
	fish.traits.back = {line = PackedVector3Array([Vector3(0, 0.044, -0.02), Vector3(0, 0.049, 0.07)]), deep = 0.016, opens = "meat"}
	await look(fish.global_position)
	await tap(fish.global_transform * Vector3(0, 0.045, 0.03))
	await wait(0.8)
	check("a tap on a back that opens cuts nothing", fish.cuts == 0, f.job)
	fish.traits = Foods.ALL.carrot
	main.touch.used = false
	main.hud.touch = false
	f.by_finger = false


## Something that opens along its back, like a whole fish. A carrot stands in for it: its thick half has a back, its thin half has none
func _along_the_back() -> void:
	var cuts := k.get_node("Cuts")
	var c := thing("carrot") as Food
	var other: Food = k.items.filter(func(i: Item) -> bool: return i.kind == "carrot")[1]
	var id := c.id
	c.traits = c.traits.duplicate()
	c.traits.back = {line = PackedVector3Array([Vector3(0, 0.044, -0.02), Vector3(0, 0.049, 0.07)]), deep = 0.016, opens = "meat"}
	await click(thing("knife").global_position)
	await wait(0.8)
	var back := c.global_transform * Vector3(0, 0.045, 0.03)
	await look(back)
	await wait(0.4)                                          # the head leans over the work: then the pointer is somewhere else
	await look(back)
	check("aiming at the back is not a cut across", not (f._job and f._job.has_method("_along_blade")) and f._hit.collider == c and cuts.along_back(c, f._hit.position), f.job)
	await look(c.global_transform * Vector3(0, 0.018, -0.07))
	await wait(0.2)
	check("aiming anywhere else is", f.job == "cut", f.job)
	check("past the back means the back, low on the side doesn't", cuts.along_back(c, c.global_transform * Vector3(0, 0.08, 0.03)) and not cuts.along_back(c, c.global_transform * Vector3(0.02, 0.012, 0.03)))
	check("what has no back is never opened", not cuts.along_back(other, other.global_transform * Vector3(0, 0.045, 0.03)))
	var way := c.global_basis * Vector3(0, 0, 0.24)
	check("a real blade opens it lying along the back, 30 degrees off as well, and cuts it across at 45",
		cuts.along_back(c, back, way) and cuts.along_back(c, back, way.rotated(Vector3.UP, deg_to_rad(30))) and not cuts.along_back(c, back, way.rotated(Vector3.UP, deg_to_rad(45))) and not cuts.along_back(c, back, way.rotated(Vector3.UP, PI / 2)))
	check("a real blade far below the back doesn't", not cuts.along_back(c, c.global_transform * Vector3(0, 0.0, 0.03), way))
	# while it opens
	f.grip = true
	for i in 60:
		c.leave_alone()
		await get_tree().process_frame
	f.grip = false
	check("while it opens no knife goes through it", c.cuts == 0 and slices(id).is_empty() and f.hand().held == thing("knife"))
	# open
	check("it becomes only what it can become", not cuts.turn_into(c, "onion") and not cuts.turn_into(other, "meat") and c.kind == "carrot")
	var at := c.global_position
	var yes: bool = cuts.turn_into(c, "meat")
	await wait(0.6)
	check("then it is the other food, same number, same place", yes and k.thing(id) == c and c.kind == "meat" and c.lump == Foods.whole("meat") and absf(c.mass - c.lump.volume * c.density) < 0.001 and c.global_position.distance_to(at) < 0.05, c.global_position.distance_to(at))
	check("with one body and not two", c.get_children().filter(func(n: Node) -> bool: return n is CollisionShape3D).size() == Cards.all.meat.solid.size())
	await look(c.global_transform * Vector3(0, 0.05, -0.04))
	f.grip = true
	await wait(0.3)
	await swipe(-0.22, 2.2)
	f.grip = false
	await wait(0.5)
	var n := slices(id).size()
	check("and is cut like any other", n >= 2, n)
	var was := {}
	for o: Food in k.items.filter(func(i: Item) -> bool: return i is Food and i.root == id):
		was[o.id] = [o.kind, o.cuts, roundi(o.volume() * 1e9)]
	cuts.unpack(cuts.pack())
	var now := {}
	for o: Food in k.items.filter(func(i: Item) -> bool: return i is Food and i.root == id):
		now[o.id] = [o.kind, o.cuts, roundi(o.volume() * 1e9)]
	check("who comes later gets the same pieces", was == now and was.size() == n + 1, now)
	k.tidy()
	await wait(0.2)
	c = k.thing(id)
	check("a fresh table has the old one again", c.kind == "carrot" and c.cuts == 0 and c.lump == Foods.whole("carrot") and slices(id).is_empty(), c.kind)


## pressed flat, broken without a knife, cooked too long, and what juice does to the board
func _squashed() -> void:
	var cuts := k.get_node("Cuts")
	thing("carrot").global_position += Vector3(0, 0, 9)      # it lay where the beetroot goes
	var c := k.make("beetroot", k.new_id(), Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-0.40, 1.036, -0.46))) as Food
	c.home = c.global_transform
	await wait(0.6)
	var low := c._lowest()
	var high := c.top() - low
	var had := c.volume()
	cuts.press(c, Vector3.DOWN, 0.5)
	await wait(0.3)
	check("pressed to half it is half as high, as heavy as before and lies where it lay", absf((c.top() - c._lowest()) / high - 0.5) < 0.05 and absf(c._lowest() - low) < 0.004 and is_equal_approx(c.volume(), had) and absf(c.form.determinant() - 1.0) < 0.001, [c.top() - c._lowest(), high])
	var at := c.global_transform * c.heart() + Vector3(0.012, 0, 0)
	var piece: Food = cuts.part(c, Vector3.RIGHT, at)
	check("broken without a knife", piece != null and c.cuts == 1 and piece.root == c.id and absf(piece.volume() + c.volume() - had) < had * 0.001)
	check("exactly there, although it is squashed", absf(piece.span(Vector3.RIGHT).x - at.x) < 0.0006 and absf(c.span(Vector3.RIGHT).y - at.x) < 0.0006, [piece.span(Vector3.RIGHT).x - at.x, c.span(Vector3.RIGHT).y - at.x])
	check("the piece is just as flat", piece.form == c.form and piece.top() - piece._lowest() < high * 0.56)
	var p: ShaderMaterial = c.skin.material_override
	c.set_cooked(0.6)
	var half := [p.get_shader_parameter("cooked"), p.get_shader_parameter("over")]
	c.set_cooked(1.7)
	check("cooked goes from raw over done to overdone", is_equal_approx(half[0], 0.6) and half[1] == 0.0 and p.get_shader_parameter("cooked") == 1.0 and is_equal_approx(p.get_shader_parameter("over"), 0.7))
	check("nothing has touched the board yet", cuts.stains._on.is_empty())
	k.vanish(c)
	k.vanish(piece)
	var b := k.make("beetroot", k.new_id(), Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-0.40, 1.036, -0.46))) as Food
	b.home = b.global_transform
	await wait(0.4)
	await click(thing("knife").global_position)
	await wait(0.8)
	await look(b.global_transform * Vector3(0, 0.03, -0.03))
	f.grip = true
	await wait(0.3)
	await swipe(-0.2, 2.0)
	f.grip = false
	await wait(0.5)
	var n := slices(b.id).size()
	var red: Array = cuts.stains._on.get(thing("board").id, [null, []])[1]
	check("a cut beetroot leaves its red on the board", n >= 2 and red.size() == n * 2 and red.all(func(m: Array) -> bool: return absf(m[0].origin.x) < 0.155 and absf(m[0].origin.z) < 0.23), [n, red.size()])
	k.tidy()
	await wait(0.2)
	check("a tidied board is clean, and nothing stays flat", cuts.stains._on.values().all(func(o: Array) -> bool: return o[1].is_empty()))


func _chips(all: Array) -> int:
	return all.reduce(func(sum: int, o: Food) -> int: return sum + (o.dice.chips.size() if o.dice else 1), 0)


## the carrot in slices, and with the button still down back over them: the hand pushes them together, and the knife goes on
func _smaller() -> void:
	var c := thing("carrot") as Food
	var gone := c.volume()
	await click(thing("knife").global_position)
	await wait(0.8)
	await look(c.global_transform * Vector3(0, 0.02, -0.09))
	f.grip = true
	await wait(0.3)
	await swipe(-0.62, 2.4)
	await wait(0.3)
	var all := slices(c.id) + [c]
	var before := all.size()
	check("the carrot is in slices, none of them smaller yet", before > 9 and _chips(all) == before, "%d, %d chips" % [before, _chips(all)])
	await swipe(0.25, 0.5)
	await wait(0.4)
	all = slices(c.id) + [c]
	check("back over them, and they lie in one patch", _spread(all) < 0.115, _spread(all))
	for i in 3:
		await swipe(0.25 * (-1 if i % 2 else 1), 0.5)
	var first := _chips(slices(c.id) + [c])
	check("one pass makes sticks", first > before * 1.7, first)
	for i in 4:
		await swipe(0.25 * (-1 if i % 2 else 1), 0.5)
	var second := _chips(slices(c.id) + [c])
	check("the way back makes cubes", second > before * 3.0, second)
	for i in 14:
		await swipe(0.25 * (-1 if i % 2 else 1), 0.5)
	all = slices(c.id) + [c]
	var third := _chips(all)
	check("and it gets finer and finer", third > second * 1.5, "%d chips, fine %.2f" % [third, Morsels.at(k).of(all[0]).fine])
	check("it is still as few things as before", all.size() < before + 9, all.size())
	check("and nothing is lost", absf(all.reduce(func(sum: float, o: Food) -> float: return sum + o.volume(), 0.0) / gone - 1.0) < 0.01)
	f.grip = false
	await wait(0.7)                                            # hands that are just pushing it together finish that
	var where := all.map(func(o: Food) -> Vector3: return o.global_position)
	await wait(1.2)
	var far := 0.0
	for i in all.size():
		far = maxf(far, where[i].distance_to(all[i].global_position))
	check("let go, the heap stays where it is", far < 0.03, far)
	var m: Vector3 = all.reduce(func(sum: Vector3, o: Food) -> Vector3: return sum + o.global_position, Vector3.ZERO) / all.size()
	await look(m + Vector3(0.11, 0, 0))
	f.grip = true
	await wait(0.1)
	await swipe(0.35, 0.6)
	f.grip = false
	await wait(0.9)
	var up := all.filter(func(o: Food) -> bool: return o.inside == thing("knife")).size()
	check("one swipe takes nearly all of it", up >= all.size() * 0.8, "%d of %d" % [up, all.size()])
	var pot := thing("pot")
	await click(pot.global_position + Vector3(0, 0.14, 0))
	await wait(2.0)
	check("and one click tips it into the pot", inside(all, pot) >= up, inside(all, pot))


## half an onion is chopped and the other half stays lying beside it: no chip looks out of that one
func _beside_a_half() -> void:
	var c := thing("carrot") as Food
	var board := thing("board")
	c.fly(Vector3.ZERO, Vector3.ZERO)
	c.global_position += Vector3(0, 0, 9)                     # out of the way until the next check
	var o := thing("onion") as Food
	o.global_transform = Transform3D(Basis(Vector3.UP, PI / 2), board.global_position + Vector3(0, 0.056, 0))
	await wait(1.0)
	var cuts: Node = k.get_node("Cuts")
	var span := o.span(Vector3.LEFT)
	for i in 9:                                              # slices from the end that is on the cook's right, up to the middle
		cuts.part(o, Vector3.LEFT, Vector3.LEFT * (lerpf(span.y, (span.x + span.y) * 0.5, (i + 1) / 9.0) - o.global_position.dot(Vector3.LEFT)) + o.global_position)
	await wait(0.8)
	await click(thing("knife").global_position)
	await wait(0.8)
	var most: float = slices(o.id).map(func(q: Food) -> float: return -q.span(Vector3.LEFT).x).max()
	o.global_position.x += most + 0.004 + o.span(Vector3.LEFT).y              # the half lies close beside them
	await wait(0.3)
	await look(slices(o.id)[4].global_position)
	f.grip = true
	await wait(0.3)
	for i in 10:
		await swipe(0.15 * (-1 if i % 2 else 1), 0.4)
	f.grip = false
	await wait(1.0)
	var all: Array = slices(o.id) + [o]
	var big: Food = all.reduce(func(a: Food, b: Food) -> Food: return a if a.volume() > b.volume() else b)
	var chopped := all.filter(func(a: Food) -> bool: return a != big and a.dice != null)
	check("half of the onion is chopped, the other isn't", chopped.size() > 2 and big.dice == null and big.volume() > 60e-6, "%d, %.0f ml left" % [chopped.size(), big.volume() * 1e6])
	var into := 0
	for a: Food in chopped:
		for i in a.dice.chips.size():
			var way: Transform3D = big.global_transform.affine_inverse() * a.global_transform * a.dice.seats[i]
			if Array(a.dice.chips[i].tri_p).any(func(q: Vector3) -> bool: return _within(big, way * q)):
				into += 1
	check("no chip is in the half beside them", into == 0, into)


## is a place inside a piece: a line from there goes out through its skin an odd number of times
func _within(o: Food, at: Vector3) -> bool:
	var yes := 0
	for way: Vector3 in [Vector3(0.31, 0.83, 0.47), Vector3(-0.71, 0.23, 0.66), Vector3(0.13, -0.57, -0.81)]:      # one alone may graze an edge and count wrong
		var out := 0
		for i in range(0, o.lump.t.size(), 3):
			if Geometry3D.ray_intersects_triangle(at + o.mid, way, o.lump.p[o.lump.t[i]], o.lump.p[o.lump.t[i + 1]], o.lump.p[o.lump.t[i + 2]]) != null:
				out += 1
		yes += out % 2
	return yes >= 2


## what is left of the carrot is too thick for a slice: it is chopped with the others all the same, nobody has to see to it
func _thick_end() -> void:
	for it in k.items.duplicate():                           # what another test has left on the board
		if it.kind == "beetroot":
			k.remove_item(it.id)
	var c := thing("carrot") as Food
	var cuts: Node = k.get_node("Cuts")
	var way: Vector3 = c.global_basis.z
	var span := c.span(way)
	for i in 7:                                             # from the thin end, up to the last three centimetres
		cuts.part(c, way, way * (span.x + (span.y - span.x - 0.030) * (i + 1) / 7.0 - c.global_position.dot(way)) + c.global_position)
	await wait(0.8)
	var all := slices(c.id)
	check("a thick end is left, no slice", all.size() == 7 and not cuts.heap.slice(c) and c.volume() < 80e-6, "%d, %.0f ml" % [all.size(), c.volume() * 1e6])
	await click(thing("knife").global_position)
	await wait(0.8)
	await look(all[4].global_position)
	f.grip = true
	await wait(0.4)
	for i in 8:
		await swipe(0.25 * (-1 if i % 2 else 1), 0.5)
	f.grip = false
	await wait(0.6)
	var of_it := slices(c.id) + [c]                        # the end itself may have fallen in two first
	check("chopped with the others", of_it.size() > 8 and c.volume() < 43e-6, of_it.map(func(o: Food) -> String: return "%.0f ml %d" % [o.volume() * 1e6, o.ops.size()]))
	await click(c.global_position)
	await wait(1.4)
	check("and swept up with them", c.inside == thing("knife"), c.inside)


## a click beside the chopped heap or right on it takes all of it, wherever it is
func _click_on_heap() -> void:
	for off: float in [0.0, 0.05, 0.10, 0.14]:
		var c := thing("carrot") as Food
		await click(thing("knife").global_position)
		await wait(0.8)
		await look(c.global_transform * Vector3(0, 0.02, -0.09))
		f.grip = true
		await wait(0.3)
		await swipe(-0.62, 2.4)
		for i in 12:
			await swipe(0.25 * (-1 if i % 2 else 1), 0.5)
		f.grip = false
		await wait(0.8)
		var all: Array = slices(c.id) + [c]
		var m: Vector3 = all.reduce(func(sum: Vector3, o: Food) -> Vector3: return sum + o.global_position, Vector3.ZERO) / all.size()
		await click(m - Vector3(0, 0, off))
		await wait(1.5)
		var up := all.filter(func(o: Food) -> bool: return o.inside == thing("knife")).size()
		check("a click %d cm beside the middle of the heap takes it" % roundi(off * 100), up >= all.size() * 0.8, "%d of %d" % [up, all.size()])
		k.release(f.hand())
		k.tidy()
		await wait(1.0)


func _spread(all: Array) -> float:
	var m: Vector3 = all.reduce(func(sum: Vector3, o: Food) -> Vector3: return sum + o.global_transform * o.heart(), Vector3.ZERO) / all.size()
	return all.map(func(o: Food) -> float: return (o.global_transform * o.heart()).distance_to(m)).max()


## A carrot lies there pointing at you, and slices of the food before beside it. Pressing and going to the side still cuts it all the way
func _lies_wrong() -> void:
	var s := await chop()
	var on := Vector3(-0.40, Kitchen.TOP + 0.045, -0.47)
	var p := k.make("carrot", k.new_id(), Transform3D(Basis(Vector3.UP, -0.10), on)) as Food
	for i in 3:
		var o: Food = s[i]
		o.global_position = on + Vector3([0.055, 0.05, -0.055][i], 0.0, [0.0, 0.03, -0.01][i])
		o.linear_velocity = Vector3.ZERO
		o.reset_physics_interpolation()
	await wait(0.6)
	await look(p.global_transform * Vector3(0, 0.02, -0.07))
	f.grip = true
	await wait(0.8)
	await swipe(-0.45, 2.0)
	f.grip = false
	await wait(0.5)
	check("a carrot that points at you is turned and cut all along, slices beside it or not", slices(p.id).size() >= 4, slices(p.id).size())
	check("and nothing jumped off the board", s.all(func(o: Food) -> bool: return is_instance_valid(o) and absf(o.global_position.y - on.y) < 0.06 and Vector2(o.global_position.x + 0.40, o.global_position.z + 0.49).length() < 0.30), s.map(func(o: Food) -> Vector3: return o.global_position.snappedf(0.01)))
