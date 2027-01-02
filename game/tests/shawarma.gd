extends "res://tests/moving.gd"
## Shawarma, lying over the coals and standing before them:   godot --headless --fixed-fps 60 res://tests/shawarma.tscn [-- _shaving ...]
## JOURNEY=1 before it: the same on a journey, where the hands are asked other questions first
## (the hands and the walking come from tests/moving.gd)

static var SPIT := OnTable.by("spit", Vector2(-5.13, 5.16))           # where a cook stands
static var TOWER := OnTable.by("tower", Vector2(4.20, 5.22))


func _enter_tree() -> void:
	OnTable.before()                                         # these checks were written for the cart's table as it was


func tests() -> Array[Callable]:
	return [_a_roll, _cutting_it, _short_ones, _shaving, _handful_of_it, _into_a_bread, _toppings, _pressing, _one_dense_piece, _without_moving, _the_fire, _turning, _tower, _making_room, _by_finger, _fire_by_finger, _friends_get_it, _what_it_costs, _carried_off, _come_and_go]


## the hand turns round a handle by itself: what counts is how it is drawn. While it just takes hold, both turn into each other: then its grip says where it is
func _process(_dt: float) -> void:
	var h := f.hand() if c else null
	if h and h.held:
		_gap = maxf(_gap, h.shown.origin.distance_to(h.held.global_transform * (h.grip if h._bar.is_empty() or h.turning() else h._so).origin))


func wait(secs: float) -> void:
	if k and OS.has_environment("JOURNEY") and not Journey.on:
		(k.get_node("Journey") as Journey).sets_out(Journey.with_both_carts().parts.Journey)
		print("on a journey ", Journey.on)
	await super(secs)


func part() -> Shawarma:
	return k.get_node("Shawarma")


func full(mix: int, secs: float) -> Roll:
	part().fresh_roll(0, mix, secs)
	return part().seats[0].roll


## of its whole outside: [brown, share that is burnt, how deep it is done]
func skin(r: Roll) -> Array:
	var b := 0.0
	var burnt := 0.0
	var deep := 0.0
	var n := 0
	for c in Roll.SECTORS:
		for i in r.brown[c].size():
			if (i % Roll.RINGS) * Roll.GAP < r.long():
				b += r.brown[c][i]
				burnt += float(r.brown[c][i] > 1.0)
				deep += r.into[c][i]
				n += 1
	return [b / n, burnt / n, deep / n]


func drag(by: Vector2, secs: float) -> void:
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		f.drag += by * get_process_delta_time() / secs


## points at a place on the meat, seen from where one stands
func at_meat(s: Shawarma.Seat, along: float) -> Vector3:
	var a := (s.from + s.to) * 0.5
	return s.point(along, a, s.roll.touch(along, a - s.angle()))


# ------------------------------------------------------------ the roll

func _a_roll() -> void:
	var r := full(0, 0.0)
	var red := r.kinds.count(Roll.RED)
	check("a full one is heavy", r.kinds.size() == Roll.SLICES and r.grams() > 25000.0 and r.grams() < 60000.0, r.grams())
	check("red meat with some tail fat", red > Roll.SLICES * 0.6 and r.kinds.count(Roll.FAT) > 4 and r.kinds.count(Roll.CHICKEN) == 0, r.kinds)
	check("nothing more goes on", r.press(Roll.RED, 4) == 0 and r.kinds.size() == Roll.SLICES)
	check("raw at first", skin(r)[0] < 0.05, skin(r))
	r = full(0, 61.0)
	var s := skin(r)
	check("a minute with turning browns it", s[0] > 0.45 and s[0] < 0.95 and s[1] < 0.15, s)
	r = full(1, 61.0)
	check("chicken too", r.kinds.count(Roll.CHICKEN) > Roll.SLICES * 0.6 and skin(r)[0] > 0.45, skin(r))
	burns(0, 0.5)
	r = full(0, 0.0)
	var seat := part().seats[0]
	for i in 640:
		for c in Roll.SECTORS:
			r.cook(0.25, seat.rises, seat.fire)
	s = skin(r)
	check("who doesn't turn it burns one side", s[1] > 0.10 and s[0] < 0.8, s)
	burns(0, 0.0)
	r = full(-1, 0.0)
	check("and it can be empty", r.kinds.is_empty() and r.grams() == 0.0)


func _cutting_it() -> void:
	var r := full(0, 61.0)
	var had := r.grams()
	var d := r.touch(0.4, 1.0) - 0.008
	var got := r.cut(0.2, 0.6, 1.0, d, d)
	check("a cut takes some off", got.grams() > 40.0, got.grams())
	check("the roll loses what the knife gets", absf(had - r.grams() - got.grams()) < maxf(2.0, got.grams() * 0.12), [had - r.grams(), got.grams()])
	check("mostly the brown outside", got.brown > 0.35 and got.raw < 0.3, [got.brown, got.raw])
	check("the same place again gives nothing", r.cut(0.2, 0.6, 1.0, d, d).volume < got.volume * 0.02)
	var deep := r.cut(0.2, 0.6, 1.0, d - 0.03, d - 0.03)
	check("too deep is raw meat", deep.raw > 0.4, deep.raw)
	var one := Roll.new()
	one.unpack(bytes_to_var(var_to_bytes(r.pack())))
	check("a friend who comes late gets the cut roll", absf(one.touch(0.4, 1.0) - r.touch(0.4, 1.0)) < 0.001 and absf(one.grams() - r.grams()) < 30.0, [one.grams(), r.grams()])
	one.free()


## Hassan: "mostly smaller (shorter) with some bigger ones"
func _short_ones() -> void:
	var short := 0
	var big := 0
	for i in 1000:
		var l := Shawarma._breaks_at((i + 0.5) / 1000.0)
		short += int(l < 0.053)
		big += int(l > 0.10)
	check("mostly short pieces with some big ones", short > 650 and big > 30 and big < 120, [short, big])


# ------------------------------------------------------------ with the mouse

func take_knife(nth: int, at: Vector2) -> Item:
	var it := k.thing(Shawarma.FIRST + nth)
	await stand(at.x, at.y, it.global_position)
	f.look_to(it.global_transform * Vector3(0, 0, 0.05))
	await wait(0.15)
	await click()
	await wait(0.7)
	check("one click takes the long knife", f.hand().held == it, f.hand().held)
	return it


func _shaving() -> void:
	var w := part()
	var s := w.seats[0]
	full(0, 61.0)
	await take_knife(0, SPIT)
	f.look_to(at_meat(s, 0.4))
	await wait(0.5)
	check("the knife knows what it is for", f.job == "shave", f.job)
	var had := s.roll.grams()
	f.grip = true
	await wait(0.1)
	for i in 3:
		await drag(Vector2(0.45, 0), 0.7)
		await drag(Vector2(-0.45, 0), 0.4)
	f.grip = false
	await wait(1.5)
	var lost := had - s.roll.grams()
	check("drawing it along the meat shaves", lost > 30.0, lost)
	check("and what comes off lies in the pan", s.pile.grams > lost * 0.75 and s.pile.grams < lost * 1.2, [s.pile.grams, lost])
	var short := 0
	for one in s.pile.strips:
		short += int(one[Strips.LONG] < 0.055)
	check("in many pieces, most of them short", s.pile.strips.size() > 8 and short > s.pile.strips.size() * 0.6, [s.pile.strips.size(), short])
	check("no hand is torn off", _gap < 0.03, _gap)
	f.look_to(s.on.stones.global_position if s.on.stones is Node3D else s.on.global_position)
	await wait(0.4)
	await click()
	await wait(0.8)


func _handful_of_it() -> void:
	var w := part()
	var s := w.seats[0]
	if s.pile.grams < 260.0:
		var i := 0
		while s.pile.grams < 400.0:
			i += 1
			var lo := fmod(i * 0.618, 1.0)
			s.pile.add(PackedFloat32Array([0.03 + 0.03 * lo, 0.028, 0.6, 0.7, 0.0, 0.1, 0.05, lo]), lerpf(-0.2, 0.2, lo), lerpf(-0.03, 0.03, fmod(lo * 7.0, 1.0)))
		w._show_pile(s)
	var had := s.pile.grams
	await stand(SPIT.x, SPIT.y, s.pan.global_position)
	await wait(0.3)
	check("an empty hand wants to go in", f.job == "take" or f.job == "grab", f.job)
	f.grip = true
	await wait(0.9)
	f.grip = false
	await wait(0.4)
	var it := f.hand().held as Shavings
	check("and takes a handful out", it != null, f.hand().held)
	if it == null:
		return
	check("it weighs what the pan lost", absf(had - s.pile.grams - it.grams()) < 1.0 and it.grams() > 60.0 and it.grams() < 200.0, [had - s.pile.grams, it.grams()])
	var d := Dish.of(k, it)
	check("it can be eaten", not d.is_empty() and d.what == "shawarma" and d.bad == "", d)
	var more := w.scoop_up(s, s.pan.global_position)
	var both := it.grams() + more.grams()
	w.join(more, it)
	await wait(0.1)
	check("two handfuls make one heap", absf(it.grams() - both) < 1.0 and not is_instance_valid(more), it.grams())
	var one: Shavings = k.make("shavings", k.new_id(), Transform3D(Basis(), Vector3(0, 1.2, 0.3)))
	one.unpack(bytes_to_var(var_to_bytes(it.pack())))
	check("a friend sees the same heap", absf(one.grams() - it.grams()) < 1.0 and one.pile.strips.size() == it.pile.strips.size(), one.grams())
	k.vanish(one)


## so much shaved meat lies in this pan
func fill_pan(s: Shawarma.Seat, grams: float) -> void:
	for i in 200:
		if s.pile.grams < grams:
			var lo := fmod(i * 0.618, 1.0)
			s.pile.add(PackedFloat32Array([Shawarma._breaks_at(lo), 0.028, 0.6, 0.7, 0.0, 0.1, 0.05, lo]), lerpf(-0.2, 0.2, lo), lerpf(-0.03, 0.03, fmod(lo * 7.0, 1.0)))
	part()._show_pile(s)


func a_bread(at: Vector3) -> Flatbread:
	return k.make("flatbread", k.new_id(), Transform3D(Basis(Vector3.UP, 1.2), at))


func _into_a_bread() -> void:
	var w := part()
	var s := w.seats[0]
	for h in c.hands:
		if h.held:
			k.vanish(h.held)
	for it in k.of("shavings").duplicate():                  # an earlier check has put its handful back
		k.vanish(it)
	await wait(0.3)
	fill_pan(s, 400.0)
	_gap = 0.0
	await stand(-1.10, -1.15, Vector3(-1.115, Kitchen.TOP + 0.05, -0.46))
	await wait(0.2)
	await click()
	await wait(0.8)
	var b := f.hand().held as Flatbread
	if Journey.on and b == null:                             # this pile isn't on the first cart, see Journey.GONE
		b = a_bread(Vector3(-0.40, Kitchen.TOP + 0.04, 0.50))
		k.grab(f.hand(), b, b.easy_grip(f.hand().side, Vector3.ZERO, Vector3.BACK))
		await wait(0.6)
		_gap = 0.0                                           # it came from afar
	check("a bread comes along from the pile", b != null, f.hand().held)
	if b == null:
		return
	await stand(SPIT.x, SPIT.y, s.pan.global_position)
	await wait(0.4)
	check("with a bread in the hand the pan means: fill it", f.job == "fill", f.job)
	var had := s.pile.grams
	await click()
	await wait(1.6)
	var into := WrapFilling.grams_in(b)
	check("the other hand has put a handful into it", into > 60.0 and f.other().held == null and f.hand().held == b, [into, f.other().held])
	check("just what the pan lost", absf(had - s.pile.grams - into) < 1.0, [had - s.pile.grams, into])
	var bu: WrapFilling = w._bundles.get(b.id)
	check("one sees it there", bu != null and bu._drawn.many == bu.pile.strips.size() and bu.pile.strips.size() > 8, bu.pile.strips.size() if bu else -1)
	check("it is bent up round the meat, and still open", b.how == "wrap" and b.roll.w > 0.4 and b.roll.w < 0.9, [b.how, b.roll])
	await click()
	await wait(1.6)
	check("a second handful goes in too", WrapFilling.grams_in(b) > into + 50.0 and WrapFilling.grams_in(b) <= WrapFilling.MOST, WrapFilling.grams_in(b))
	check("then it is full", not w.room_in(b, Shavings.HANDFUL) and f.job == "full", f.job)
	await click()
	await wait(0.4)
	check("one more press doesn't throw it away", f.hand().held == b, f.hand().held)
	var d := Dish.of(k, b)
	check("whoever eats it tastes meat and bread", d.get("what") == "shawarma" and d.get("bad", "?") == "" and d.has("grams") and d.grams > WrapFilling.grams_in(b) + 60.0, d)
	check("no hand is torn off the bread", _gap < 0.03, _gap)
	b.holders[0].cook.kitchen.release(f.hand())
	k.vanish(b)
	var lies := a_bread(Vector3(-0.40, Kitchen.TOP + 0.04, 0.50))
	await wait(0.6)
	var one := w.scoop_up(s, s.pan.global_position)
	k.grab(f.hand(), one, one.easy_grip(1.0, Vector3.ZERO, Vector3.BACK))
	await stand(-0.40, 1.35, lies.global_position)
	await wait(0.5)
	check("a handful can go on to a bread that lies there", f.job == "fill" and f.over == lies, [f.job, f.over])
	var g := one.grams()
	await click()
	await wait(1.2)
	check("and there it is", absf(WrapFilling.grams_in(lies) - g) < 1.0 and f.hand().held == null, [WrapFilling.grams_in(lies), g, f.hand().held])
	f.look_to(lies.global_position + Vector3.UP * 0.01)
	await wait(0.4)
	check("a bare hand folds it", f.job == "fold", f.job)
	f.grip = true
	await wait(0.1)
	await drag(Vector2(0, -0.6), 0.8)
	f.grip = false
	await wait(0.8)
	check("shut all round", lies.shut() and lies.roll.w > 0.95, lies.roll)
	bu = w._bundles.get(lies.id)
	var out := 0
	for i in bu._drawn.many:
		var p := bu._drawn.multimesh.get_instance_transform(i).origin
		out += int(absf(p.x) > lies.shown.y * 0.5 or p.y > lies.shown.z + 0.004 or p.y < -0.002)
	check("no meat looks out at its sides", out == 0, out)
	lies.eaten_to(0.5)
	await wait(0.2)
	check("half eaten, half the meat is gone", bu._drawn.many < bu.pile.strips.size() * 0.75 and bu._drawn.many > bu.pile.strips.size() * 0.25, [bu._drawn.many, bu.pile.strips.size()])
	k.vanish(lies)
	await wait(0.2)
	_gap = 0.0                                               # the handful came into the hand by itself, from far away


## pickles out of their bowl and amba off the spoon, on the open bread in the other hand and on one that lies
func _toppings() -> void:
	var w := part()
	for h in c.hands:
		if h.held:
			k.vanish(h.held)
	fill_pan(w.seats[0], 400.0)
	var pickles: Item = null
	var amba: Item = null
	var spoon: SauceTool = null
	for it in k.items:
		pickles = it if it.kind == "pickle_bowl" else pickles
		amba = it if it.kind == "amba_bowl" else amba
		spoon = it if it.kind == "sauce_spoon" else spoon
	check("pickles, amba and the spoon stand on the low table", pickles != null and amba != null and spoon != null)
	if pickles == null or amba == null or spoon == null:
		return
	var cook: Vector2 = Places.GROUND.low_table.cook
	var b := a_bread(Vector3(-0.40, Kitchen.TOP + 0.04, 0.50))
	w.fill(w.scoop_up(w.seats[0], w.seats[0].pan.global_position), b)
	await stand(-0.40, 1.35, b.global_position)
	k.grab(f.other(), b, b.easy_grip(f.other().side, Vector3.ZERO, Vector3.BACK))
	await stand(cook.x, cook.y, pickles.global_position)
	await wait(0.4)
	if f.hand().held == b:
		check("the free hand can have the pickles", f.job == "take" and f.over == pickles, [f.job, f.over])
	await click()
	await wait(0.8)
	check("bread in one hand, pickles in the other", f.hand().held == pickles and f.other().held == b, [f.hand().held, f.other().held])
	f.look_to(OnTable.beside("low_table", Vector3(2.35, 0.62, 3.95)))
	await wait(0.3)
	f.grip = true
	await wait(1.4)
	check("keep pressing, and they are strewn on it", f.job == "strew", f.job)
	await drag(Vector2(0.08, 0), 0.4)
	await wait(0.6)
	f.grip = false
	await wait(0.8)
	var bu := w.bundle_of(b)
	var there := func(what: String) -> Array: return bu._bits.filter(func(x: Array) -> bool: return x[8] == what)
	var grams := w.topping.grams_of(b, "pickles")
	check("they lie on the meat", there.call("pickles").size() >= 6 and grams > 5.0, [there.call("pickles").size(), grams])
	check("the bread knows them", w.topping._drafts.is_empty() and b.filling.size() >= 2 and b.filling.size() < 12 and there.call("pickles").all(func(x: Array) -> bool: return not x[7]), b.filling.size())
	check("still both in the hands", f.hand().held == pickles and f.other().held == b)
	var free := f.hand()
	k.release(free)
	pickles.global_transform = pickles.home
	await wait(0.2)
	k.grab(free, spoon, spoon.easy_grip(free.side, Vector3.ZERO, Vector3.BACK))
	f.look_to(amba.global_position + Vector3.UP * 0.02)
	await wait(0.6)
	check("the spoon can be dipped with a bread in the other hand", f.job == "dip", f.job)
	await click()
	await wait(1.0)
	check("there is amba on it", spoon.ml > 20.0 and spoon.of.has("amba"), [spoon.ml, spoon.of])
	var had := spoon.ml
	f.look_to(OnTable.beside("low_table", Vector3(2.35, 0.62, 3.95)))
	await wait(0.3)
	f.grip = true
	await wait(1.0)
	await drag(Vector2(0.20, 0), 0.4)
	await drag(Vector2(-0.35, 0.02), 0.6)
	await drag(Vector2(0.30, 0.0), 0.6)
	check("over the bread it is a stroke", f.job == "brush", f.job)
	f.grip = false
	await wait(0.8)
	check("a line of amba lies on it", there.call("sauce").size() >= 12, there.call("sauce").size())
	check("and is gone from the spoon", spoon.ml < had - 5.0 and absf(had - spoon.ml - w.topping.grams_of(b, "sauce")) < 1.5, [had, spoon.ml, w.topping.grams_of(b, "sauce")])
	var d := Dish.of(k, b)
	check("whoever eats it finds pickles and tastes the amba", d.get("what") == "shawarma" and d.get("bad", "?") == "" and d.kinds.has("pickles") and Morsels.at(k).of(b).tastes.get("sour", 0.0) > 0.5, [d.get("kinds"), Morsels.at(k).of(b).tastes])
	check("it is a meat shawarma with pickles, as somebody has ordered it", Orders.off(Orders.compare(d, Orders.order("shawarma_meat"))) == 0, [Orders.compare(d, Orders.order("shawarma_meat")), d.seen])
	check("a friend who comes late gets it all", b.pack().size() < 6000, b.pack().size())
	var late: Flatbread = k.make("flatbread", k.new_id(), Transform3D(Basis(), Vector3(-1.2, Kitchen.TOP + 0.10, 0.5)))
	late.unpack(b.pack())
	await wait(0.2)
	check("piece by piece", w.bundle_of(late)._bits.size() == bu._bits.size() and w.bundle_of(late).pile.strips.size() == bu.pile.strips.size(), [w.bundle_of(late)._bits.size(), bu._bits.size()])
	k.vanish(late)
	k.release(free)
	spoon.global_transform = spoon.home
	k.vanish(b)
	await wait(0.2)
	var lies := a_bread(Vector3(-0.40, Kitchen.TOP + 0.04, 0.50))
	w.fill(w.scoop_up(w.seats[0], w.seats[0].pan.global_position), lies)
	k.grab(f.hand(), pickles, pickles.easy_grip(f.hand().side, Vector3.ZERO, Vector3.BACK))
	await stand(-0.40, 1.35, lies.global_position)
	await wait(0.5)
	check("a bread that lies there can have them, too", f.job == "strew", f.job)
	f.grip = true
	await wait(1.4)
	f.grip = false
	await wait(0.8)
	bu = w.bundle_of(lies)
	check("there they are", bu._bits.size() >= 4, bu._bits.size())
	k.release(f.hand())
	pickles.global_transform = pickles.home
	f.look_to(lies.global_position + Vector3.UP * 0.01)
	await wait(0.4)
	f.grip = true
	await wait(0.1)
	await drag(Vector2(0, -0.6), 0.8)
	f.grip = false
	await wait(0.8)
	check("and it is folded shut round them", lies.shut(), lies.roll)
	var out := 0
	for which: String in bu._draws:
		var mm: MultiMesh = bu._drawn_by(which)
		for i in mm.visible_instance_count:
			var p := mm.get_instance_transform(i).origin
			out += int(absf(p.x) > lies.shown.y * 0.5 or p.y > lies.shown.z + 0.004 or p.y < -0.002)
	check("nothing looks out at its sides", out == 0, out)
	check("shut, nothing can be strewn into it any more", not w.topping.strewn(lies, "pickles", 0.0, lies.global_position))
	lies.eaten_to(0.6)
	await wait(0.2)
	var seen := 0
	for which: String in bu._draws:
		seen += bu._drawn_by(which).visible_instance_count
	check("bitten off, they are gone with the bite", seen < bu._bits.size(), [seen, bu._bits.size()])
	k.vanish(lies)
	await wait(0.2)
	_gap = 0.0


func _pressing() -> void:
	var w := part()
	var s := w.seats[0]
	full(0, 0.0)
	w.fresh_roll(0, -1, 0.0)
	var red: Slices = k.thing(w._lies[0])
	await stand(SPIT.x, SPIT.y, red.global_position)
	f.look_to(red.global_position + Vector3.UP * 0.08)
	await wait(0.2)
	await click()
	await wait(0.9)
	check("both hands take a stack of slices", f.hand().held == red and f.other().held == red, [f.hand().held, f.other().held])
	var had := red.kinds.size()
	f.look_to(s.point(0.05, (s.from + s.to) * 0.5, 0.03))
	await wait(0.6)
	check("it can go on to the bare sheesh", f.job == "press", f.job)
	f.grip = true
	await wait(0.2)
	for i in 3:
		await drag(Vector2(0.25, 0), 0.35)
		await drag(Vector2(-0.25, 0), 0.30)
	await wait(1.5)
	f.grip = false
	await wait(0.4)
	var on := s.roll.kinds.size()
	check("pushing presses slices on", on >= 8, on)
	check("and they are gone from the stack", red.kinds.size() + on == had if is_instance_valid(red) else on == had, [had, on])


## the outside from ring to ring: the greatest step between two of them, metres
func step(r: Roll) -> float:
	var most := 0.0
	var was := 0.0
	for i in int(r.long() / Roll.GAP) + 1:
		var sum := 0.0
		for k_ in Roll.SPOKES:
			sum += r._shape[(k_ * Roll.RINGS + i) * 2]
		sum /= Roll.SPOKES
		if i > 0:
			most = maxf(most, absf(sum - was))
		was = sum
	return most


func thin(r: Roll, from: float, to: float, d: float) -> void:
	for i in 32:
		r.cut(from, to, TAU * i / 32.0, d, d)


## Hassan: "There are a lot of gaps between them"
func _one_dense_piece() -> void:
	var w := part()
	var r := full(0, 30.0)
	check("a full roll of thick meat takes no more", r.room() == 0, r.room())
	check("and nothing in it gives way", r.squeeze() == Roll.SLICES, r.kinds.size())
	thin(r, 0.1, 0.7, 0.05)
	var grams := r.grams()
	var brown: float = skin(r)[0]
	var same := Roll.new()                                                # a friend's
	same.unpack(r.pack())
	check("shaved thin it has a ledge", step(r) > 0.05, step(r))
	check("and room again", r.room() > 20, r.room())
	var n := r.squeeze()
	check("one push makes it shorter", n < Roll.SLICES and n > Roll.SLICES * 0.6, n)
	var is_ := r.top()
	await wait(Roll.GIVES * 0.5)
	check("one sees it give way", r.top() < is_ - 0.02 and r.top() > n * Roll.THICK + 0.005, [is_, r.top(), n * Roll.THICK])
	await wait(0.4)
	check("until it lies there", absf(r.top() - n * Roll.THICK) < 0.003, r.top())
	check("no meat gets lost", absf(r.grams() - grams) < grams * 0.04, [grams, r.grams()])
	same.squeeze(n)
	check("a friend has the same then", same.kinds == r.kinds and absf(same.grams() - r.grams()) < 120.0, [same.grams(), r.grams()])
	same.free()
	for i in 6:
		r.squeeze()
	await wait(0.4)
	check("a few pushes make it one even piece", step(r) < 0.010, step(r))
	check("still the same meat", absf(r.grams() - grams) < grams * 0.08, [grams, r.grams()])
	check("its crust is still on it", skin(r)[0] > brown * 0.6, [brown, skin(r)[0]])
	thin(r, 0.0, 0.8, 0.03)
	var was := r.kinds.size()
	while r.kinds.size() < Roll.SLICES:
		r.squeeze()
		for i in mini(4, Roll.SLICES - r.kinds.size()):
			r.press(Roll.RED, 1)
	for i in 8:
		r.squeeze()
	check("shaved down to the iron it can be filled again", was >= 1 and r.grams() > 20000.0 and r.kinds.size() > 40, [was, r.kinds.size(), r.grams()])
	var t := Time.get_ticks_usec()
	thin(r, 0.1, 0.5, 0.06)
	r.cuts += 1
	t = Time.get_ticks_usec()
	r.squeeze()
	print("cost: one push %.2f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	r._process(1.0)
	check("birds are pale, and nobody stacks sausages", Slices.kind_of("turkey_leg") == Roll.CHICKEN and Slices.kind_of("duck_breast") == Roll.CHICKEN and Slices.kind_of("venison") == Roll.RED
			and Slices.kind_of("lamb_shank") == Roll.RED and not Slices.suits("sausage") and not Slices.suits("beef_liver") and Slices.suits("camel"), "")


## Hassan: "I want easier control". A click does one of it, and holding goes on without any movement
func _without_moving() -> void:
	var w := part()
	var s := w.seats[1]
	w.fresh_roll(1, 1, 61.0)
	await take_knife(1, TOWER)
	f.look_to(at_meat(s, 0.5))
	await wait(0.6)
	var had := s.roll.grams()
	await click()
	await wait(1.9)
	var one := had - s.roll.grams()
	check("a click with the knife shaves one stroke", one > 8.0 and f.job == "shave", one)
	had = s.roll.grams()
	await wait(0.7)
	check("and only one", absf(had - s.roll.grams()) < 0.01, had - s.roll.grams())
	var turned := s.on.angle
	f.grip = true
	await wait(6.0)
	check("holding goes on by itself", had - s.roll.grams() > one * 2.0, had - s.roll.grams())
	check("and the meat turns along", absf(angle_difference(turned, s.on.angle)) > 0.3, [turned, s.on.angle])
	f.grip = false
	await wait(0.25)
	had = s.roll.grams()
	await wait(0.7)
	check("letting go stops it", had - s.roll.grams() < 0.01, had - s.roll.grams())
	f.back = true
	await wait(1.2)
	w.fresh_roll(1, 1, 30.0)
	thin(s.roll, 0.1, 0.6, 0.05)
	s.on.speed = 0.0
	var it: Slices = k.thing(w._lies[3])
	var before := s.point(0.4, PI, 0.74)
	await stand(before.x, before.z, it.global_position)
	await wait(0.8)                                          # the head comes up from the knife first
	f.look_to(it.global_position + Vector3.UP * 0.13)
	await wait(0.3)
	await click()
	await wait(1.0)
	check("a stack for the tower", f.hand().held == it, f.hand().held)
	f.look_to(s.point(s.roll.long() * 0.5, (s.from + s.to) * 0.5, 0.05))
	await wait(0.7)
	check("a thin roll wants it, however many slices it once was", f.job == "press", [f.job, s.roll.kinds.size()])
	_gap = 0.0
	var mine := it.kinds.size()
	await click()
	await wait(1.0)
	check("a click presses once", it.kinds.size() == mine - 4, [mine, it.kinds.size()])
	f.grip = true
	await wait(2.6)
	check("holding presses on the rest", not is_instance_valid(it) or it.kinds.is_empty() or k.thing(it.id) == null, it)
	f.grip = false
	await wait(0.5)
	check("both hands are empty then", f.hand().held == null and f.other().held == null, [f.hand().held, f.other().held])
	check("no hand is torn off while it gives way", _gap < 0.03, _gap)
	check("and nothing hangs over thin air", step(s.roll) < 0.022, step(s.roll))


## the iron in this one's embers lies like this, and they have glown like that for a while
func burns(n: int, v: float) -> void:
	var t := part().seats[n].on
	t._burns_at(v)
	for b in t.beds:
		b.settled()
	part()._rises(part().seats[n])


## [brown, burnt] after so many seconds over the fire as it is. `turns`: radians a second
func later(n: int, secs: float, turns := 0.0) -> Array:
	var s := part().seats[n]
	for i in int(secs * 2.0):
		for c in Roll.SECTORS:
			s.roll.cook(0.5, s.rises, s.fire.rotated(-i * 0.5 * turns))
	return skin(s.roll)


## Hassan, 2027-01-01: "add the ability to increase and decrease the fire, so it doesn't get burnt right away. Because when I start the game, it's always burnt"
func _the_fire() -> void:
	var w := part()
	w.tidy()
	for n in 2:
		var s := w.seats[n]
		var name_: String = ["the lying one", "the tower"][n]
		var b := skin(s.roll)
		check(name_ + " begins golden, nothing is burnt", b[0] > 0.18 and b[0] < 0.45 and b[1] == 0.0, b)
		check("over a gentle fire", s.on.fire == 0.0 and Names.of(s.on.iron) == "Gentle fire", [s.on.fire, Names.of(s.on.iron)])
		b = later(n, 600.0)
		check("ten minutes nobody comes, and nothing burns", b[1] == 0.0, b)
		w.fresh_roll(n, n, 40.0)
		b = later(n, 600.0, 0.3)
		check("turned all the time it gets brown there, in its own time", b[1] == 0.0 and b[0] > 0.45, b)
		var heat := []
		for v: float in [0.0, 0.5, 1.0]:
			burns(n, v)
			heat.append(s.rises[30])
			w.fresh_roll(n, n, 0.0)
			heat.append(later(n, 20.0, 0.3)[0])
		check("gentle, good, fierce: each one hotter, but not too hot", heat[0] > 0.33 and heat[0] < heat[2] * 0.7 and heat[2] * 1.1 < heat[4] and heat[4] <= 1.0, heat)
		check("and each one browns it sooner", heat[1] * 2.0 < heat[3] and heat[3] * 1.2 < heat[5], heat)
		burns(n, 0.0)
		w.fresh_roll(n, n, 40.0)
		await _by_the_iron(n, name_)


## somebody carries the whole station to another place: its iron goes along, and there it is as good as before
func _carried_off() -> void:
	var m := Moves.at(k)
	for st: String in ["spit", "tower"]:
		var t: Turner = part().seats[["spit", "tower"].find(st)].on
		var was := m.stands(st)
		var iron := t.iron
		var lay := was.affine_inverse() * iron.global_transform
		var to := Moves.flat(Vector2(was.origin.x, was.origin.z) + (Vector2(0.9, 1.3) if st == "spit" else Vector2(-1.3, 0.5)), was.basis.get_euler().y + 1.0)      # beside the tower stands the stall from far away
		m.lift(st)
		m.pose(st, to)
		await wait(0.1)
		check(st + " is carried, its iron too", (to.affine_inverse() * iron.global_transform).is_equal_approx(lay), to.affine_inverse() * iron.global_position)
		m.put(st, to)
		await wait(0.5)
		check("and it stays at it where it is put down", (to.affine_inverse() * iron.global_transform).is_equal_approx(lay) and iron.home.is_equal_approx(iron.global_transform), to.affine_inverse() * iron.home.origin)
		k.tidy()
		await wait(0.3)
		check("also when somebody tidies up", (m.stands(st).affine_inverse() * iron.global_transform).is_equal_approx(lay), m.stands(st).affine_inverse() * iron.global_position)
		var cook := m.stands(st) * (was.affine_inverse() * Vector3([SPIT, TOWER][int(st == "tower")].x, 0, [SPIT, TOWER][int(st == "tower")].y))
		await stand(cook.x, cook.z, iron.global_position)
		await wait(0.4)
		var had := t.goal
		check("an empty hand finds it there", f.job == "fire" and f.over == iron, [f.job, f.over])
		await click()
		await wait(1.1)
		check("and it still works", t.goal > had, [had, t.goal])
		m.put(st, was)
		await wait(0.4)


func _by_the_iron(n: int, name_: String) -> void:
	var s := part().seats[n]
	var t := s.on
	var at: Vector2 = [SPIT, TOWER][n]
	await stand(at.x, at.y, t.iron.global_position)
	await wait(0.4)
	check("an empty hand at the iron of " + name_, f.job == "fire" and f.over == t.iron, [f.job, f.over])
	_gap = 0.0
	var seen := []
	for i in 3:
		await click()
		await wait(1.1)
		seen.append(t.fire)
	check("a click: one notch more, and from the top back down", seen == [0.5, 1.0, 0.0], seen)
	await click()
	await wait(0.12)
	await click()
	await wait(1.2)
	check("two quick clicks: two notches", t.fire == 1.0, t.fire)
	await click()
	await wait(1.2)
	check("and the hand is free again", f.state != FlatHands.WORK and f.hand().held == null, f.state)
	f.grip = true
	await wait(1.2)
	var a := t.fire
	await wait(0.5)
	check("holding: it rises by itself", a > 0.15 and t.fire > a + 0.12 and t.fire < 1.0, [a, t.fire])
	f.grip = false
	await wait(0.4)
	a = t.fire
	await wait(0.6)
	check("letting go stops it there", a == t.fire and a > 0.2, [a, t.fire])
	f.grip = true
	await wait(0.2)
	await drag(Vector2(0, 0.10), 0.3)
	var lower := t.goal
	await drag(Vector2(0, -0.35), 0.5)
	var higher := t.goal
	f.grip = false
	await wait(0.5)
	check("towards you is less, away from you is more", lower < a - 0.15 and higher > lower + 0.5, [a, lower, higher])
	check("what you pull stays in the hand", _gap < 0.03, _gap)
	await wait(1.6)
	check("and the embers follow in a second or two", t.beds[0].hot[20] > 0.72 * 1.1, t.beds[0].hot[20])
	var w: Array = bytes_to_var(var_to_bytes(t.pack()))
	t._burns_at(0.0)
	t.unpack(w)
	check("who comes late gets the same fire", absf(t.fire - higher) < 0.01 and absf(t.iron.skin.position.z + t.fire * FireIron.SLIDES[t.iron.kind]) < 0.001, [t.fire, higher])
	if n == 0:                                               # this one lies nearly along the bar, or seen from behind the two would look like a cross
		var along := (t.iron.berth.basis.z * Vector3(1, 0, 1)).normalized()
		check("its iron lies nearly along the bar", absf(along.x) > 0.90, along)
		f.look_to(t.iron.global_position)
		await wait(0.5)
		f.grip = true
		await wait(0.1)
		await drag(Vector2(0.30, 0), 0.5)
		lower = t.goal
		await drag(Vector2(-0.30, 0), 0.5)
		check("the way it points is more too, back is less", lower < higher - 0.3 and t.goal > lower + 0.3, [higher, lower, t.goal])
		f.grip = false
		await wait(0.5)
		f.look_to(t.to_global(Vector3(0.50, Spit.BED + 0.05, 0.08)))
		await wait(0.5)
		check("or simply into the embers", f.job == "fire" and f.over == t.iron, [f.job, f.over])
	await take_knife(n, at)
	f.look_to(t.iron.global_position)
	await wait(0.6)
	check("with the knife in one hand the other one does it", f.job == "fire", f.job)
	await click()
	await wait(1.2)
	check("back to gentle", t.fire == 0.0 and f.hand().held != null, [t.fire, f.hand().held])
	f.back = true
	await wait(1.2)


func _turning() -> void:
	var on := part().seats[0].on
	full(0, 0.0)
	on.speed = 0.0
	var was := on.angle
	for i in 30:
		on.shove(1.0, 1.0 / 60)
		await get_tree().process_frame
	await wait(1.0)
	check("a push turns it, meat and all", absf(on.angle - was) > 0.2 and is_equal_approx(part().seats[0].angle(), on.angle), [was, on.angle])


func _tower() -> void:
	var w := part()
	var s := w.seats[1]
	check("the other one stands upright", s.stands() and absf(s.along().y) > 0.99, s.along())
	check("with chicken", s.roll.kinds.count(Roll.CHICKEN) > Roll.SLICES / 2, s.roll.kinds.count(Roll.CHICKEN))
	w.fresh_roll(1, 1, 61.0)
	s.pile.clear()
	w._show_pile(s)
	await take_knife(1, TOWER)
	f.look_to(at_meat(s, 0.5))
	await wait(0.5)
	check("the knife fits the tower too", f.job == "shave", f.job)
	var had := s.roll.grams()
	f.grip = true
	await wait(0.1)
	for i in 3:
		await drag(Vector2(0, 0.4), 0.7)
		await drag(Vector2(0, -0.4), 0.4)
	f.grip = false
	await wait(1.5)
	check("from top to bottom it shaves", had - s.roll.grams() > 30.0 and s.pile.grams > 15.0, [had - s.roll.grams(), s.pile.grams])
	check("and no hand is torn off there", _gap < 0.03, _gap)


## a whole animal wants the spit
func _making_room() -> void:
	var w := part()
	var s := w.seats[0]
	var on := s.on
	full(0, 61.0)
	await wait(0.2)
	var brown: float = skin(s.roll)[0]
	var at := Transform3D(Basis(Vector3.UP, deg_to_rad(Places.ground("animal_bench").turn)), Vector3(Places.ground("animal_bench").at.x, 0.93, Places.ground("animal_bench").at.y))       # the animals' bench
	check("the roll makes room", w.put_away(at) and on.is_free() and w.is_away(), on.load_)
	check("said twice it is the same", w.put_away(at) and s.moves == 1, s.moves)
	await get_tree().process_frame
	check("it is lifted over, not switched", s.load_.global_position.distance_to(on.frame.global_position) < 0.3, s.load_.global_position)
	var sheep := Node3D.new()
	on.put_on(sheep)
	on.speed = 1.0
	await wait(1.0)
	var a := s.load_.global_transform
	check("it lies on the bench", Vector2(a.origin.x - at.origin.x, a.origin.z - at.origin.z).length() < 0.02 and absf(absf(a.basis.z.dot(at.basis.x)) - 1.0) < 0.001, a.origin)
	check("on it, not in it or over it", absf(a.origin.y - w._lowest(s) - 0.785) < 0.004, a.origin.y - w._lowest(s))
	await wait(3.0)
	check("there it neither turns nor cooks", s.load_.global_basis.is_equal_approx(a.basis) and absf(skin(s.roll)[0] - brown) < 0.003, [brown, skin(s.roll)[0]])
	check("nobody can shave it", w.seat_of(s.body) == null and w.resting(s.body) == s)
	check("nor put it back while something else hangs there", not w.put_back() and w.is_away())
	await stand(Places.ground("animal_bench").cook.x, Places.ground("animal_bench").cook.y, a.origin)
	f.look_to(a.origin + Vector3.UP * 0.10)
	await wait(0.4)
	check("and a hand has nothing to do with it", f.job != "lift", f.job)
	on.take_off()
	sheep.free()
	await wait(0.3)
	check("with the spit free it can be lifted", f.job == "lift", f.job)
	await click()
	await wait(1.5)
	check("a press, and it is back on its bar", on.load_ == s.load_ and not w.is_away() and s.load_.transform.is_equal_approx(Transform3D()), [on.load_, s.load_.transform])
	check("it can be shaved again", w.seat_of(s.body) == s and s.body.get_parent() == on.frame)
	# a friend put it back while a sheep still hung there on this device
	w.put_away(at)
	sheep = Node3D.new()
	on.put_on(sheep)
	w._say_place(0, false, Transform3D(), s.moves + 1)
	await wait(0.3)
	check("it waits until the bar is free here too", on.load_ == sheep and is_instance_valid(s.load_) and s.load_.is_inside_tree())
	on.take_off()
	sheep.free()
	await wait(1.0)
	check("and then it goes on", on.load_ == s.load_ and s.load_.transform.is_equal_approx(Transform3D()), on.load_)
	w._say_place(0, true, at, s.moves)
	check("old news change nothing", not w.is_away())
	# who comes late
	w.put_away(at)
	var told := w.pack()
	w.put_back()
	told[2][0][2] = s.moves + 1
	w.unpack(told)
	check("who comes late finds it on the bench", w.is_away() and s.load_.global_position.distance_to(a.origin) < 0.02, s.load_.global_position)
	w.tidy()
	check("starting over it is on the spit", on.load_ == s.load_ and not w.is_away())


# ------------------------------------------------------------ with a finger

func _by_finger() -> void:
	main.hud.touch = true
	main.hud.cooking(true)
	var w := part()
	var s := w.seats[0]
	full(0, 61.0)
	var it := k.thing(Shawarma.FIRST)
	if not it.shelved:
		k.go_home(it)
	await stand(SPIT.x, SPIT.y, it.global_position)
	var p := _on_glass(it.global_transform * Vector3(0, 0, 0.05))
	_finger(0, p, 1)
	await wait(0.08)
	_finger(0, p, -1)
	await wait(0.8)
	check("a tap takes the long knife", f.hand().held == it, f.hand().held)
	f.look_to(at_meat(s, 0.4))
	await wait(0.3)
	var had := s.roll.grams()
	p = _on_glass(at_meat(s, 0.4))
	_finger(0, p, 1)
	await wait(0.35)
	for i in 3:
		await _drag(0, p, p + Vector2(main.view.size.y * 0.35, 0), 0.7)
		await _drag(0, p + Vector2(main.view.size.y * 0.35, 0), p, 0.4)
	_finger(0, p, -1)
	await wait(1.2)
	check("a finger along the meat shaves", had - s.roll.grams() > 30.0, had - s.roll.grams())
	main.hud.touch = false


## the iron in the embers: a tap is a notch, a finger that rests there moves it, and a swipe over it only looks around
func _fire_by_finger() -> void:
	main.hud.touch = true
	main.hud.cooking(true)
	var t := part().seats[0].on
	t.stir(0.0)
	await wait(0.3)
	await stand(SPIT.x, SPIT.y, t.iron.global_position)
	await wait(0.4)
	for want: float in [0.5, 1.0, 0.0]:
		var p := _on_glass(t.iron.global_position)
		_finger(0, p, 1)
		await wait(0.08)
		_finger(0, p, -1)
		await wait(1.4)
		check("a tap on the iron: the fire is at %.1f" % want, absf(t.fire - want) < 0.01, t.fire)
	var high := main.view.size.y
	var p := _on_glass(t.iron.global_position)
	_finger(0, p, 1)
	await wait(0.35)
	await _drag(0, p, p - Vector2(0, high * 0.22), 0.5)
	_finger(0, p, -1)
	await wait(0.6)
	check("rest on it and push up: more", t.fire > 0.4, t.fire)
	var was := t.fire
	await take_knife(0, SPIT)
	f.look_to(t.iron.global_position)
	await wait(0.6)
	var yaw := k.my_cook().yaw
	p = _on_glass(t.iron.global_position)
	_finger(0, p, 1)
	await _drag(0, p, p + Vector2(high * 0.3, 0), 0.25)
	_finger(0, p, -1)
	await wait(0.6)
	check("a swipe over it with the knife in the hand looks around", absf(angle_difference(yaw, k.my_cook().yaw)) > 0.15 and absf(t.fire - was) < 0.02, [rad_to_deg(angle_difference(yaw, k.my_cook().yaw)), was, t.fire])
	f.back = true
	await wait(1.2)
	main.hud.touch = false


# ------------------------------------------------------------ friends, and the phone

func _friends_get_it() -> void:
	var w := part()
	full(0, 61.0)
	var s := w.seats[0]
	var r := s.roll
	r.cut(0.1, 0.5, 2.0, 0.13, 0.13)
	var roll := r.pack()
	var pile := s.pile.pack()
	print("told: a roll %d bytes, its pan with %d g %d, a part of the roll %d, what everybody gets at the door %d" % [roll.size(), s.pile.grams, pile.size(), r.pack_sector(0).size(), var_to_bytes(w.pack()).size()])
	check("not too much to tell", r.pack_sector(0).size() < 1100 and roll.size() < 8000 and var_to_bytes(w.pack()).size() < 300, roll.size())
	var brown: float = skin(r)[0]
	var grams := r.grams()
	r.clear()
	w._say_roll(0, roll)
	w._say_pile(0, pile)
	check("who comes late sees the same", absf(skin(r)[0] - brown) < 0.02 and absf(r.grams() - grams) < 40.0, [brown, skin(r)[0], grams, r.grams()])


func _what_it_costs() -> void:
	var w := part()
	var r := full(0, 30.0)
	var t := Time.get_ticks_usec()
	for i in 160:
		r.cook(0.25, w.seats[0].rises, w.seats[0].fire)
	var a := (Time.get_ticks_usec() - t) / 160000.0
	t = Time.get_ticks_usec()
	for i in 200:
		var d := 0.140 - i * 0.0004
		r.cut(0.003 * i, 0.003 * i + 0.006, 1.0, d, d)
	var b := (Time.get_ticks_usec() - t) / 200000.0
	t = Time.get_ticks_usec()
	for i in 60:
		r._new_shape = true
		r._new_skin = true
		r._process(0.016)
	print("cost: cooking one part %.3f ms, a bit of a cut %.3f ms, showing it %.3f ms" % [a, b, (Time.get_ticks_usec() - t) / 60000.0])
	check("cheap enough", a < 1.0 and b < 1.0)


## a cart that buys it later, or never
func _come_and_go() -> void:
	for h in c.hands:
		if h.held:
			k.release(h)
	for it in k.items.duplicate():                               # what earlier tests have left
		if it.kind in ["shavings", "slices", "long_knife"]:
			k.vanish(it, true)
	var count := func() -> Array: return [k.items.size(), k.blocks.size(), k.tables.size(), k.parts.size()]
	k.drop_part("Shawarma")
	await wait(0.3)
	var spit := k.get_node("Spit") as Spit
	check("without it the spit is bare", spit.is_free() and spit.axle.get_child_count() == 1 and not spit.find_children("*", "Roll", true, false), spit.axle.get_children())
	k.drop_part("Spit")
	k.drop_part("Tower")
	await wait(0.2)
	var was: Array = count.call()
	for i in 2:
		for p: String in Worth.gift("shawarma").parts:
			k.bring_part(p)
		await wait(0.4)
		var w := part()
		check("spit, tower and both rolls come", w.seats.size() == 2 and w.seats.all(func(s: Shawarma.Seat) -> bool: return s.turns() and s.roll.kinds.size() == Roll.SLICES), w.seats.size())
		check("with four stacks of slices and two knives", k.items.filter(func(it: Item) -> bool: return it.kind == "slices").size() == 4 and k.items.filter(func(it: Item) -> bool: return it.kind == "long_knife" and w.is_mine(it)).size() == 2)
		for p: String in ["Shawarma", "Tower", "Spit"] if i else ["Spit", "Tower", "Shawarma"]:
			k.drop_part(p)
		await wait(0.2)
		check("and go without a trace", count.call() == was, [was, count.call()])
	k.bring_part("Spit")                                         # a sheep hangs there already when somebody brings the shawarma
	spit = k.get_node("Spit")
	var sheep := Node3D.new()
	spit.put_on(sheep)
	k.bring_part("Tower")
	k.bring_part("Shawarma")
	await wait(0.4)
	check("its roll waits for the bar", spit.load_ == sheep and part().seats.size() == 2 and part().seats[1].turns() and not part().seats[0].load_.is_visible_in_tree())
	spit.take_off()
	sheep.free()
	await wait(1.0)
	check("and takes it", part().seats[0].turns() and part().seats[0].load_.is_visible_in_tree())
