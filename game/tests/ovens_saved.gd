extends "res://tests/moving.gd"
## Stop in the middle of everything that bakes and roasts, and go on another day. Two runs, as with a real save, see tests/ovens_saved.sh:
##   godot --headless --fixed-fps 60 res://tests/ovens_saved.tscn -- _leave
##   godot --headless --fixed-fps 60 res://tests/ovens_saved.tscn -- _come_back

const Raw := preload("res://tests/tannour_try.gd")
const Buns := preload("res://tests/oven_try.gd")
const FACTS := "facts.txt"

var o: Oven
var t: Tannour
var r: Roast
var n: Animals
var z: Pizzas
var soups: Liquids


func tests() -> Array[Callable]:
	Saved.dir = "user://ovens_saved/"
	o = k.get_node("Oven")
	t = Tannour.at(k)
	r = Roast.at(k)
	n = Animals.at(k)
	z = k.get_node("Pizzas")
	soups = k.get_node("Liquids")
	return [_leave, _come_back]


func at(x: float, y: float, d: float) -> Transform3D:
	return o.room.global_transform * Transform3D(Basis(), Vector3(x, y, d))


# ------------------------------------------------------------ everything half done

func _pizza() -> int:
	var d := k.make("dough", k.new_id(), at(0.14, 0.004, 0.16)) as Dough
	var by := 0.10 / d.radius
	for i in d.N:
		d.x[i] *= by
		d.z[i] *= by
		d.v[i] *= 0.35
	for i in 60:
		d._level(0.2)
	d._dirty = true
	d.kneaded = 1.0
	d.new = false
	d._new_body()
	await wait(0.3)
	var p := z.at(d)
	var luck := RandomNumberGenerator.new()
	luck.seed = 3
	for i in 60:
		var q := Vector2.from_angle(luck.randf() * TAU) * sqrt(luck.randf()) * 0.075
		if i < 14:
			p.pour(q, 3.0, Color(0.60, 0.10, 0.035))
		elif i < 50:
			p.strew(q, 1.0, luck.randf() * TAU)
		else:
			p.strew(q, 1.4, luck.randf() * TAU, "black_olives")
	for i in 30:
		p.bake(0.2, func(_at: Vector3, _f: Vector3) -> float: return 0.8)
	return d.id


func _loaf() -> int:
	var s := Buns.bun(k, 180.0, 0.12, at(-0.13, 0.03, 0.18).origin)
	var l := (k.get_node("Bakery") as Bakery).loaves
	var id := k.new_id()
	var b := l._make(id, s.global_transform, s.for_loaf(), s.baking.pack()) as Loaf
	k.vanish(s)
	b.shelve(true)
	for i in 100:
		b.bake(0.2, 0.7, 0.5)
	return id


func _on_the_wall() -> Array:
	var ids := []
	for w: Array in [[-0.8, 0.5, 9.0], [0.9, 0.55, 20.0]]:
		var b := Raw.raw(k, t.global_transform * Tannour.on_wall(w[0], w[1], 0.0, 0.05))
		t.cushion.lay(b)
		t.slap(t.cushion, w[0], w[1], 0.0, 1.0)
		var s := t._of(b)
		for i in int(w[2] / 0.2):
			s.secs += 0.2
			t._bake(s, 0.2)
		ids.append(b.id)
	return ids


func _leg() -> int:
	var leg := k.make("lamb_leg", k.new_id(), r._bow()) as Limb
	r._on(leg)
	r.push(0.12)
	await wait(0.4)
	for i in 400:                                            # nearly only one side of it
		r.turn = fposmod(sin(i * 0.05) * 0.8, TAU)
		r._move(0.0)
		leg._follow_body()
		r._cook(leg, 0.2 * r.speed())
	leg.judged()
	return leg.id


func _sheep() -> int:
	var a: Animal
	for x in n.all:
		a = x if x.kind == "sheep" else a
	a.shelve(false)
	a.global_transform = n._over_bar(a, 0.0)
	n.put_down(a)
	await wait(0.3)
	var s := n.spit()
	s.speed = 0.0
	for i in 900:
		s.angle = fposmod(sin(i * 0.02) * 1.0, TAU)
		s.axle.basis = Basis(Vector3.BACK, s.angle)
		a._process(0.0)
		for l in a.limbs:
			if l.on_body == a:
				l._follow_body()
				n._cook(a, l, s, 0.1)
	for l in a.limbs:
		l.judged()
	k.get_node("Cuts").take_off(a.limbs[6])                  # one leg is off it already
	await wait(1.0)
	return a.id


## what one would see: numbers only, so that a file can hold them
func facts(ids: Dictionary) -> Dictionary:
	var out := {
		oven = [o.hot, o.ash, o.glow, o.steam(), o.shut(), o.hearth.wood.size(), o.hearth.embers, o.hearth.flame],
		tannour = [t.hot, t.hearth.embers, t.on.size()],
		pole = [r._to_swing],
	}
	var d := k.thing(ids.pizza) as Dough
	if d:
		var p: Pizza = z.all.get(d.id)
		if p:
			var s := p.state_at(Vector2(0.03, 0.02))
			out.pizza = [p.sauce_ml(), p.amount("melting_cheese"), p.strewn.black_olives.n, s.x, s.y, o.inside(d.global_position)]
	var l := k.thing(ids.loaf) as Loaf
	if l:
		out.loaf = [l.baking.heart, l.baking.skin, l.baking.rise, l.grams(), o.inside(l.global_position)]
	for i in 2:
		var b := k.thing(ids.wall[i]) as Flatbread
		var s := t._of(b) if b else null
		if s:
			out["bread %d" % i] = [s.at, s.high, s.secs, b.bent.y]
	var leg := k.thing(ids.leg) as Limb
	if leg:
		out.leg = [r.hung == leg, leg.mass] + leg.by_crust() + Array(leg.crust.brown.slice(200, 206))
	var a := k.thing(ids.sheep) as Animal
	if a:
		out.sheep = [a in n.turning(), a.left_on(), a.kilos()]
		for i in a.limbs.size():
			if is_instance_valid(a.limbs[i]) and a.limbs[i].on_body == a:
				out.sheep.append_array(a.limbs[i].by_crust())
	var off := k.thing(ids.off) as Limb
	if off:
		out["the leg that is off"] = [off.on_body == null, off.mass] + off.by_crust()
	var v := k.thing(ids.pot)
	if v and soups.brews.has(v.id):
		out.pot = [soups.brews[v.id].amount(), o.inside(v.global_position)]
	return out


func _leave() -> void:
	o.hearth.start()
	o.hot = 0.62
	o.ash = 0.8
	o.glow = 0.66
	var ids := {}
	ids.pizza = await _pizza()
	ids.loaf = _loaf()
	ids.wall = _on_the_wall()
	ids.leg = await _leg()
	var limb: int
	for x in n.all:
		limb = x.limbs[6].id if x.kind == "sheep" else limb
	ids.sheep = await _sheep()
	ids.off = limb
	ids.pot = k.new_id()
	var v := k.make("pot", ids.pot, at(0.0, 0.002, 0.42))
	await wait(0.4)
	soups.fill(v, {water = 700.0}, 70.0)
	o.door.global_transform = o.shut_place()
	o.door.shelve(true)
	await wait(1.0)
	var was := facts(ids)
	check("everything is half done", was.size() == 11, was.keys())
	check("it is written down", Saved.write({game = Saved.game(), cart = {day = 2, coins = 5}, whole = k.whole()}))
	FileAccess.open(Saved.dir + FACTS, FileAccess.WRITE).store_var([ids, was])


func _come_back() -> void:
	var file: Array = FileAccess.open(Saved.dir + FACTS, FileAccess.READ).get_var()
	var ids: Dictionary = file[0]
	var was: Dictionary = file[1]
	k.get_node("Guests").coming = true                       # as in the real game: it goes on with the cart as it was left
	await wait(0.4)
	check("the cart is the one that was left", (k.get_node("Evening") as Evening).open and Day.number == 2, Day.number)
	_same("", was, facts(ids), 0.05)
	var places := {}
	for i: int in [ids.pizza, ids.loaf, ids.leg, ids.pot] + ids.wall:
		places[i] = k.thing(i).global_position if k.thing(i) else Vector3.INF
	await wait(3.0)
	for i: int in places:
		var it := k.thing(i)
		check("%s stays where it was" % (it.kind if it else str(i)), it != null and it.global_position.distance_to(places[i]) < (0.05 if i == ids.leg else 0.006), [places[i], it.global_position if it else null])
	for what: String in ["oven", "tannour", "bread 0", "bread 1"]:      # these go on burning and baking meanwhile
		was.erase(what)
	_same("three seconds later: ", was, facts(ids), 0.12)
	check("and the bread on the wall goes on baking", t.on.size() == 2 and t._of(k.thing(ids.wall[0])).secs > 14.0)
	for file_name in DirAccess.get_files_at(Saved.dir):
		DirAccess.remove_absolute(Saved.dir + file_name)
	DirAccess.remove_absolute(Saved.dir)


func _same(when: String, was: Dictionary, now: Dictionary, off: float) -> void:
	for what: String in was:
		var a: Array = was[what]
		var b: Array = now.get(what, [])
		var ok := a.size() == b.size()
		for i in (a.size() if ok else 0):
			ok = ok and (absf(float(a[i]) - float(b[i])) <= off + absf(float(a[i])) * off)
		check("%s%s is as it was" % [when, what], ok, "" if ok else "\n    %s\n    %s" % [a, b])
