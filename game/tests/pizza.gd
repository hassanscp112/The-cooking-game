extends "res://tests/moving.gd"
## The pizza from the first sauce to the last slice:   godot --headless --fixed-fps 60 res://tests/pizza.tscn
## (the hands and the walking come from tests/moving.gd)

var z: Pizzas
var t: Table
var _r := RandomNumberGenerator.new()


func tests() -> Array[Callable]:
	z = k.get_node("Pizzas")
	t = k.bring_table("end_left")
	for i in k.items.duplicate():                            # the bakers' own things would be in the way
		if t.gap(Vector2(i.global_position.x, i.global_position.z)) < 0.01 and z.shelf.gap(Vector2(i.global_position.x, i.global_position.z)) > 0.01 and not i.shelved:
			k.vanish(i)
	return [_topping, _by_hand, _rest_goes_home, _all_alone, _baking, _cutting, _slices_to_eat, _ordered, _no_square_cuts, _too_dark, _late_friend]


## not the old one in its pot
func dough() -> Dough:
	for i in k.items:
		if i is Dough and not i.shelved and i.global_position.y > 0.6:
			return i
	return null


## a flat dough on its table
func flat(r := 0.155) -> Dough:
	var d := dough()
	if d == null:
		d = k.make("dough", k.new_id(), Transform3D()) as Dough
	var by := r / d.radius
	for i in d.N:
		d.x[i] *= by
		d.z[i] *= by
		d.v[i] *= 0.52
	for i in 60:
		d._level(0.2)
	d._dirty = true
	d.kneaded = 1.0
	d.new = false
	d._new_body()
	var p := t.out(Vector2(0.12, -0.08))
	d.global_position = Vector3(p.x, t.top + 0.002, p.y)
	d.reset_physics_interpolation()
	await wait(0.4)
	return d


func spot(d: Dough, inside: float) -> Vector2:
	return Vector2.from_angle(_r.randf() * TAU) * sqrt(_r.randf()) * (d.radius - inside)


func piece(kind: String, d: Dough, at: Vector2) -> Food:
	var whole := Foods.whole(kind)
	var span := whole.along(Vector3.UP)
	var o := Food.new()
	o.lump = whole.cut(Vector3.UP, lerpf(span.x, span.y, 0.5)).over.cut(Vector3.UP, lerpf(span.x, span.y, 0.5) + 0.007).under
	o.root = -5
	o.setup(kind, k.new_id(), Transform3D(Basis(), d.global_position + Vector3(at.x, 0.05, at.y)), k)
	k.add_item(o)
	return o


## a dough with a bit of everything on it
func topped() -> Pizza:
	_r.seed = 7
	var d := await flat()
	var p := z.at(d)
	for i in 30:
		p.pour(spot(d, 0.05), 3.0, Color(0.60, 0.10, 0.035))
	for i in 70:
		p.strew(spot(d, 0.035), 1.0, _r.randf() * TAU)
	for i in 14:
		p.strew(spot(d, 0.035), 1.4, _r.randf() * TAU, "black_olives")
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var o := piece("mushroom", d, Vector2.from_angle(a) * 0.08)
		p.lay(o, p.rest(o), false)
	await wait(0.6)
	return p


func bake(p: Pizza, secs: float, hot := 0.8) -> void:
	for i in int(secs / 0.2):
		p.bake(0.2, func(_at: Vector3, _f: Vector3) -> float: return hot)
	p.warm = 1.0


func slices() -> Array:
	return k.items.filter(func(o: Item) -> bool: return o is PizzaSlice)


func _topping() -> void:
	var p := await topped()
	check("the sauce stays on it", absf(p.sauce_ml() - 90.0) < 8.0, p.sauce_ml())
	check("cheese and olives", absf(p.amount("melting_cheese") - 70.0) < 0.1 and p.strewn.black_olives.n == 14)
	check("mushrooms lie on it as their own things", p.laid.size() == 6 and p.laid.values().all(func(l: Array) -> bool: return l[0].inside == p.dough))
	check("it is no meal yet", Dish.of(k, p.dough).is_empty() or Dish.of(k, p.dough).what != "pizza")
	var o: Item = p.laid.values()[0][0]
	check("a hand can take one off again", o.collision_layer != 0)
	p.lift(o.id)
	check("and then it is a loose thing", not p.laid.has(o.id) and o.inside == null and o.skin.visible)


func _by_hand() -> void:
	var d := await flat()
	var from := t.out(Vector2(-0.10, -0.72))
	var tub: Pizzas.Tub = z.tubs[0]
	await stand(from.x, from.y, tub.global_position + Vector3.UP * 0.08)
	await wait(0.3)
	await click()
	await wait(0.8)
	check("a handful of cheese", f.hand().held is Handful, f.hand().held.kind if f.hand().held else f.job)
	f.look_to(d.global_position + Vector3(0.03, 0.01, 0.0))
	await wait(0.4)
	f.grip = true
	for i in 90:
		f.drag = Vector2(cos(i * 0.2), sin(i * 0.2)) * 0.02
		await get_tree().process_frame
	f.grip = false
	await wait(0.8)
	check("it falls where the hand is", z.all.has(d.id) and z.at(d).amount("melting_cheese") > 8.0, z.at(d).amount("melting_cheese"))
	var off := 0
	for s: Transform3D in z.at(d).strewn.get("melting_cheese", {seats = []}).seats:
		off += int(Vector2(s.origin.x, s.origin.z).length() > z.at(d).far(Vector2(s.origin.x, s.origin.z).angle()))
	check("and nothing beside it", off == 0, off)


## R with the rest of a handful: into its own bowl, from the bench and from some way off, and nothing is left lying about
func _rest_goes_home() -> void:
	var from := t.out(Vector2(-0.10, -0.72))
	for tub: Pizzas.Tub in [z.tubs[1], z.tubs[z.tubs.size() - 1], z.tubs[0]]:
		for far in [false, true]:
			await stand(from.x, from.y, tub.global_position + Vector3.UP * 0.08)
			await wait(0.3)
			await click()
			await wait(0.8)
			var h := f.hand().held as Handful
			check("a handful of %s" % tub.kind, h != null and h.kind == tub.kind, f.hand().held)
			if h == null:
				continue
			h.become(h.kind, h.full() * 0.4)
			if far:
				await stand(from.x + 1.5, from.y + 1.5, tub.global_position)
				await wait(0.2)
			f.back = true
			await wait(2.2)
			var about := k.items.filter(func(o: Item) -> bool: return o is Handful and not o.shelved)
			check("its rest is back in the bowl, %s" % ("from far" if far else "from here"), about.is_empty() and f.hand().held == null and not is_instance_valid(h), about)


func drop_all() -> void:
	for h: Hand in [f.other(), f.hand()]:
		if h.held:
			k.release(h)
	await wait(0.2)


## Nothing but pressing the button: sauce over all of it, cheese over all of it, and the wheel makes six slices
func _all_alone() -> void:
	for o in slices():
		k.vanish(o)
	var d := await flat()
	var from := t.out(Vector2(-0.05, -0.72))
	await stand(from.x, from.y, k.thing(Pizzas.CROCK).global_position + Vector3.UP * 0.09)
	await wait(0.3)
	await click()
	await wait(0.8)
	check("the crock gives its ladle, full of sauce", f.hand().held and f.hand().held.id == Pizzas.CROCK + 1, f.hand().held.kind if f.hand().held else f.job)
	f.look_to(d.global_position + Vector3(0, 0.01, 0))
	await wait(0.4)
	f.grip = true
	await wait(7.5)
	f.grip = false
	await wait(0.5)
	check("it becomes a pizza", z.all.has(d.id), f.job)
	if not z.all.has(d.id):
		return
	var p := z.at(d)
	var red := 0
	for i in 200:
		red += int(p.sauce_at(Vector2.from_angle(i * 2.4) * sqrt((i + 0.5) / 200.0) * (d.radius - 0.042)) > 0.35)
	check("sauce all over it, and the rim stays free", red > 180 and p.sauce_ml() > 70.0 and p.sauce_ml() < 150.0, "%d of 200, %.0f ml" % [red, p.sauce_ml()])
	await drop_all()
	await stand(from.x, from.y, z.tubs[0].global_position + Vector3.UP * 0.08)
	await wait(0.3)
	await click()
	await wait(0.8)
	f.look_to(d.global_position + Vector3(0, 0.01, 0))
	await wait(0.4)
	f.grip = true
	await wait(7.0)
	f.grip = false
	await wait(0.6)
	var parts := PackedInt32Array()
	parts.resize(8)
	for s: Transform3D in p.strewn.get("melting_cheese", {seats = []}).seats:
		var at := Vector2(s.origin.x, s.origin.z)
		parts[(4 if at.length() > d.radius * 0.5 else 0) + int(fposmod(at.angle(), TAU) / TAU * 4.0) % 4] += 1
	check("cheese on every part of it", Array(parts).min() >= 4, parts)
	bake(p, 14.0)
	await drop_all()
	var wheel := k.thing(Pizzas.WHEEL)
	var by := t.out(Vector2(0.62, -0.68))
	await stand(by.x, by.y, wheel.global_transform * Vector3(0, 0, 0.13))      # its handle
	await wait(0.3)
	f.look_to(wheel.global_transform * Vector3(0, 0, 0.13))           # once more: you have bent down by now
	await wait(0.2)
	await click()
	await wait(0.7)
	await stand(from.x, from.y, d.global_position)
	await wait(0.5)
	check("the wheel is for it", f.hand().held == wheel and f.job == "cut", f.job)
	f.grip = true
	await wait(6.5)
	f.grip = false
	await wait(0.6)
	check("six slices", slices().size() == 6, slices().size())
	await drop_all()
	for o in slices():
		k.vanish(o)


func _baking() -> void:
	var p := await topped()
	var low := p.top(Vector2(p.dough.radius - 0.012, 0))
	bake(p, 14.0)
	await wait(0.2)
	var s: Vector2 = p.state_at(Vector2(0.05, 0.0))
	check("cheese has melted, the crust is brown but not dark", p.baked() and s.y > 0.7 and s.x > 0.12 and s.x < 0.5, s)
	check("the rim has puffed up", p._raw(0, p.dough.radius - 0.012) + p._lifts(Vector2(p.dough.radius - 0.012, 0)) > low + 0.006, [p._raw(0, p.dough.radius - 0.012), p._lifts(Vector2(p.dough.radius - 0.012, 0)), low])      # the raw rim is a little thicker itself
	check("nothing can be picked off it any more", p.laid.size() == 6 and p.laid.values().all(func(l: Array) -> bool: return l[0].collision_layer == 0))
	var d := Dish.of(k, p.dough)
	check("a traveler gets a pizza", d.get("what") == "pizza" and d.how == "oven" and d.bad == "", d)
	check("with all that is on it", d.kinds.has("mushroom") and d.kinds.has("melting_cheese") and d.kinds.has("black_olives") and d.right > 0.8, d.kinds)
	var from := t.out(Vector2(0.12, -0.74))
	await stand(from.x, from.y, p.dough.global_position)
	await wait(0.3)
	await click()
	await wait(0.8)
	check("it is carried whole, from below", f.hand().held == p.dough and p.laid.size() == 6 and f.hand().shown.origin.y < p.dough.global_position.y + 0.012, f.job)


## the knife in the hand, over the pizza
func knife_over(p: Vector3) -> void:
	var it := thing("knife")
	await take(it)
	var from := t.out(Vector2(0.12, -0.74))
	await stand(from.x, from.y, p)
	await wait(0.5)


## aims at a place and pulls the knife through
func pull(at: Vector3) -> void:
	f.look_to(at)
	await wait(0.35)
	f.grip = true
	await wait(0.05)
	for i in 50:
		f.drag = Vector2(0, 0.02)
		await get_tree().process_frame
	f.grip = false
	await wait(0.6)


func _cutting() -> void:
	var p := await topped()
	bake(p, 14.0)
	await wait(0.3)
	var mid := p.dough.global_position
	var all: float = Dish.of(k, p.dough).grams
	await knife_over(mid)
	check("the knife is for it", f.job == "cut" and f._job.get_script().resource_path.ends_with("pizza_cut.gd"), f.job)
	var side := (t.out(Vector2(1, 0)) - t.out(Vector2(0, 0)))
	var ahead := Vector3(-side.y, 0, side.x).normalized()
	await pull(mid + ahead * 0.10)
	var two := slices()
	check("one pull, two halves", two.size() == 2 and dough() == null, two.size())
	if two.size() != 2:
		return
	var g: float = two[0].grams() + two[1].grams()
	check("nothing is lost", absf(g - all) < all * 0.03, "%.0f of %.0f g" % [g, all])
	check("cut in the middle", absf(two[0].piece.area - two[1].piece.area) < two[0].whole.area * 0.06)
	for turn: float in [1.05, -1.05]:
		await pull(mid + ahead.rotated(Vector3.UP, turn) * 0.10)
	var six := slices()
	check("three pulls, six slices", six.size() == 6, six.size())
	var small := INF
	var big := 0.0
	for s: PizzaSlice in six:
		small = minf(small, s.piece.area)
		big = maxf(big, s.piece.area)
		check("closed and lying still", s.global_basis.y.y > 0.999 and s.global_position.distance_to(mid) < 0.12 and absf(s.global_position.y - mid.y) < 0.004, s.global_position)
	check("about even", small > big * 0.6, "%.4f %.4f" % [small, big])


## somebody has ordered one pizza and no other: see evening/orders.gd
func _ordered() -> void:
	var p := await topped()
	bake(p, 14.0)
	await wait(0.2)
	var all := Dish.of(k, p.dough)
	var o := {name = "", what = ["pizza"], of = ["cheese", "mushroom", "black_olives"]}
	check("sauce, cheese, olives, mushrooms: exactly that", Orders.off(Orders.compare(all, o)) == 0, [Orders.compare(all, o), all.get("seen")])
	check("and nearly an olive pizza", Orders.compare(all, Orders.order("pizza_olives")).missing == ["green_olives"] and Orders.compare(all, Orders.order("pizza_olives")).extra == ["mushroom"], Orders.compare(all, Orders.order("pizza_olives")))
	check("for a mushroom pizza there are olives on it", Orders.compare(all, Orders.order("pizza_mushroom")).missing.is_empty(), Orders.compare(all, Orders.order("pizza_mushroom")))
	check("no margherita: no basil", "basil" in Orders.compare(all, Orders.order("margherita")).missing and "tomato_sauce" not in Orders.compare(all, Orders.order("margherita")).missing, Orders.compare(all, Orders.order("margherita")))
	z.cut([p.dough] as Array[Item], p.dough.global_position, Vector3.FORWARD)
	await wait(0.3)
	for s: PizzaSlice in slices():
		var half := Dish.of(k, s)
		check("half of it is that, too", Orders.off(Orders.compare(half, o)) == 0, [Orders.compare(half, o), half.get("seen")])


func _slices_to_eat() -> void:
	var p := await topped()
	bake(p, 14.0)
	await wait(0.2)
	var mid := p.dough.global_position
	for i in 3:
		var them: Array[Item] = []
		them.assign([p.dough] if i == 0 else slices())
		z.cut(them, mid, Vector3.FORWARD.rotated(Vector3.UP, i * PI / 3.0))
	await wait(0.3)
	check("cheese holds them together", z.strings._all.size() > 12, z.strings._all.size())
	var from := t.out(Vector2(0.12, -0.74))
	var near: PizzaSlice = null
	for s: PizzaSlice in slices():
		if near == null or Vector2(s.global_position.x, s.global_position.z).distance_to(from) < Vector2(near.global_position.x, near.global_position.z).distance_to(from):
			near = s
	await stand(from.x, from.y, near.global_position)
	await wait(0.3)
	await click()
	await wait(0.25)
	var slow := near.mass
	await wait(1.6)
	check("one slice comes along", f.hand().held == near and slices().size() == 6, f.job)
	check("slowly while the cheese holds it", slow > 1.0 and near.mass < 0.5, [slow, near.mass, near.clings])
	var d := Dish.of(k, near)
	check("one slice is a pizza to eat", d.get("what") == "pizza" and d.grams > 90.0 and d.grams < 260.0 and d.bad == "" and d.taste.salt < 1.6, d)
	f.look_to(f.cook.head + Vector3(0, 0.5, 0) + f.cook.facing() * Vector3(0, 0, -1.0))
	await wait(0.3)
	check("up there it goes to the mouth", f.job == "eat", f.job)
	var full: float = near.grams()
	f.grip = true
	await wait(0.5)
	f.grip = false
	await wait(0.6)
	check("a bite of the slice is gone, the crust still in the hand", is_instance_valid(near) and f.hand().held == near and near.grams() < full * 0.93 and near.grams() > full * 0.5, [full, near.grams() if is_instance_valid(near) else 0.0])
	near.eaten_to(0.0)
	var dish := k.thing(Plates.FIRST + Plates.MANY - 3)
	var on_ := t.out(Vector2(0.30, -0.05))
	var others := slices().filter(func(s: PizzaSlice) -> bool: return s != near)
	for s: PizzaSlice in others.slice(1):                    # or the plate stands on them and throws its slice off
		k.vanish(s, false)
	_lay(dish, Vector3(on_.x, t.top + 0.004, on_.y))
	_lay(others[0], dish.global_position + Vector3.UP * 0.05)
	await wait(0.6)
	check("a slice on a plate is a meal", k.get_node("Guests")._good(dish), [k.riders(dish), dish.global_position, Dish.of(k, dish).get("what")])
	for s in k.riders(dish):
		k.vanish(s, false)
	_lay(dish, Vector3(6, 0.5, 6))
	var q := t.out(Vector2(-0.30, -0.05))
	f.look_to(Vector3(q.x, t.top, q.y))
	await wait(0.4)
	await click()
	await wait(1.4)
	check("and lies down flat again", near.holders.is_empty() and near.global_basis.y.y > 0.99 and absf(near.global_position.y - t.top) < 0.01, near.global_position)


func _lay(it: Item, at: Vector3) -> void:
	it.set_boss(k.me())
	it.freeze = false
	it.global_transform = Transform3D(Basis(), at)
	it.linear_velocity = Vector3.ZERO
	it.angular_velocity = Vector3.ZERO
	it.reset_physics_interpolation()


func _no_square_cuts() -> void:
	var p := await topped()
	bake(p, 14.0)
	await wait(0.2)
	var job: Variant = null
	for j in f.jobs:
		if j.get_script().resource_path.ends_with("pizza_cut.gd"):
			job = j
	var worst := 0.0
	for i in 180:
		for lines: Array in [[Vector2(0.4, 0.0)], [Vector2(0.4, 0.0), Vector2(1.45, 0.0)], [Vector2(-1.2, 0.0), Vector2(0.0, 0.0), Vector2(0.9, 0.0)]]:
			for middle: bool in [true, false]:
				var a: float = job._even(deg_to_rad(i), lines, middle)
				for l: Vector2 in lines:
					worst = maxf(worst, job._between(a, l.x))
	check("no cut ever goes straight across another", worst < deg_to_rad(81.0), rad_to_deg(worst))


func _too_dark() -> void:
	var p := await topped()
	bake(p, 60.0, 1.0)
	await wait(0.2)
	var d := Dish.of(k, p.dough)
	check("forgotten in the oven nobody can eat it", d.bad == "burnt", d.burnt)


func _late_friend() -> void:
	var p := await topped()
	bake(p, 14.0)
	await wait(0.2)
	var mid := p.dough.global_position
	z.cut([p.dough] as Array[Item], mid, Vector3.FORWARD)
	z.cut([slices()[0]] as Array[Item], mid, Vector3.FORWARD.rotated(Vector3.UP, PI / 3.0))
	var mine := slices()
	check("three pieces", mine.size() == 3, mine.size())
	var other_dough := k.make("dough", k.new_id(), Transform3D(Basis(), mid + Vector3(0, 0.0, 0))) as Dough
	var q := t.out(Vector2(-0.35, -0.05))
	other_dough.global_position = Vector3(q.x, t.top + 0.002, q.y)
	var by := 0.12 / other_dough.radius
	for i in other_dough.N:
		other_dough.x[i] *= by
		other_dough.z[i] *= by
		other_dough.v[i] *= 0.4
	for i in 60:
		other_dough._level(0.2)
	other_dough._dirty = true
	other_dough._new_body()
	await wait(0.2)
	var p2 := z.at(other_dough)
	for i in 20:
		p2.pour(spot(other_dough, 0.05), 2.0, Color(0.60, 0.10, 0.035))
		p2.strew(spot(other_dough, 0.035), 1.0, _r.randf() * TAU, "corn")
	bake(p2, 6.0)
	await wait(0.2)
	var bytes := var_to_bytes(k.whole())
	var part := var_to_bytes(z.pack())
	var world := Node3D.new()
	var box := SubViewport.new()
	box.own_world_3d = true
	add_child(box)
	box.add_child(world)
	var other := Kitchen.new()
	other.view = k.view
	world.add_child(other)
	var took := Time.get_ticks_msec()
	other.become(bytes_to_var(bytes))
	took = Time.get_ticks_msec() - took
	await wait(0.4)
	var same := 0
	for s: PizzaSlice in mine:
		var o := other.thing(s.id) as PizzaSlice
		same += int(o != null and o.piece != null and absf(o.piece.area - s.piece.area) < 0.00005 and absf(o.piece.things.size() - s.piece.things.size()) <= 1 and absf(o.grams() - s.grams()) < 1.5 and o.global_position.distance_to(s.global_position) < 0.002)
	check("a friend who comes late has the same slices", same == 3, "%d, %d kB of %d, %d ms" % [same, part.size() / 1024, bytes.size() / 1024, took])
	var there: Pizza = other.get_node("Pizzas").all.get(other_dough.id)
	check("and the same pizza", there != null and there.strewn.corn.n == 20 and absf(there.sauce_ml() - p2.sauce_ml()) < 0.1 and there.baked() and there.state_at(Vector2(0.03, 0.02)).distance_to(p2.state_at(Vector2(0.03, 0.02))) < 0.001)
	box.queue_free()
