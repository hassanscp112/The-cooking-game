class_name Animals
extends Node3D
## Whole animals. The raw ones lie on their cart. One carries one to the spit, where it turns with the bar and roasts from the skin inwards, or to the bench
## or a table. As many hang side by side as the bar has room for. Raw or roasted, the cleaver takes them apart, and every part is a food like any other then.
##
## Who does what: animal.gd is what the parts hang on, limb.gd a part, crust.gd what the fire did to it, bench.gd the bench, cart.gd the cart and what lies
## where on it. Which animals there are stands in part.gd. The spit belongs to spit/, the cutting to cutting/. Every device cooks for itself, the host's crust counts.

const FIRST := 39300                         # numbers of the first animal and its parts, ten for each place on the cart. Those that come later get new ones from the host
const CLEAVER := FIRST + 90                  # the one in the slit of the bench
const SOON := 25.0                           # seconds until another one is brought where one was taken
const MOST := 12                             # so many there may be at once
const STEP := 0.12                           # each part looks at the fire this often, one after the other
const TELL := 0.25
const JUDGE := 0.5
const THICK := 0.088                         # metres: a part thicker than this still gets done in the same time, a whole back is no log of wood
const PATIENT := 0.2                         # A large one gets more out of a gentle fire than what is small: golden after 6 minutes, not after 10
const TURN := Basis(Vector3.UP, PI)

var kitchen: Kitchen
var bench: AnimalBench
var cart: AnimalCart
var all: Array[Animal] = []
var _mount: Mount                            # what hangs on the spit
var _next := 0                               # whose turn it is to be cooked
var _cooked := {}                            # number of a limb -> when, seconds
var _now := 0.0
var _tell := 0.0
var _told := 0
var _judge := 0.0
var _gone: Array[float] = []                 # how long each place on the cart has been empty
var _looks := 0.0
var _drip := 0.0
var _loud := 0.0
var _ask := 0.0
var _fries := 0.0                    # kilos that have a crust and are hot
var _hands := -1.0                           # when the free hand has caught something
var _bar := StaticBody3D.new()               # thicker than the bar, so that one can mean it with an animal in hand. Only a look can find it, and only then
var care: LimbCare                           # what came off: none of it falls from the bench


## the animals on the bar as the spit knows them
class Mount:
	extends Node3D
	var animals: Array[Animal] = []

	func heavy() -> float:
		return animals.reduce(func(g: float, a: Animal) -> float: return g + a.kilos(), 0.0)

	func wide() -> float:
		return animals.reduce(func(w: float, a: Animal) -> float: return maxf(w, a.card.wide), 0.0)

	func turned(_a: float, _dt: float) -> void:
		pass


static func at(k: Kitchen) -> Animals:
	return k.get_node_or_null("Animals") as Animals


static func plan(kind: String) -> Array:
	return Cards.all[kind].plan


func _ready() -> void:
	bench = AnimalBench.make()
	cart = AnimalCart.make()
	const SCANS := "res://assets/scans/%s.png"
	_stands(bench, "Bench", [SCANS % "wood", SCANS % "log_end", SCANS % "bark"], [-0.42, 0.0, 0.42], 0.25)
	_stands(cart, "Cart", [SCANS % "wood", "res://animals/straw.png", SCANS % "log_end"], [-0.50, 0.0, 0.50], 0.50)
	var cuts := kitchen.get_node_or_null("Cuts")
	if cuts:
		cuts.off_body.connect(_came_off)
	care = LimbCare.new(kitchen)
	kitchen.child_entered_tree.connect(care.fresh)
	var thick := CollisionShape3D.new()
	thick.shape = BoxShape3D.new()
	thick.shape.size = Vector3(2.0, 0.34, 0.30)
	_bar.add_child(thick)
	_bar.collision_layer = 0
	_bar.collision_mask = 0
	add_child(_bar)
	if Cards.all.has("cleaver"):
		kitchen.make("cleaver", CLEAVER, bench.slit()).shelve(true)
	for i in AnimalCart.SLOTS.size():
		_gone.append(0.0)
		_bring(AnimalCart.SLOTS[i][0], range(FIRST + i * 10, FIRST + i * 10 + 10), cart.slot(i))


## a table of mine and its look
func _stands(t: Table, name_: String, tiles: Array, blocks: Array, r: float) -> void:
	add_child(t)
	kitchen.tables.append(t)
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/scan.gdshader")
	for i in 3:
		m.set_shader_parameter("tile_" + "abc"[i], load(tiles[i]))
	for n in kitchen.get_parent().get_children():
		if n is Clearing and n.night:
			n.night.lit(m)
	var look := Paint.part("res://animals/%s.glb" % name_.to_lower(), name_)
	look.material_override = m
	look.layers = 2
	t.add_child(look)
	for x: float in blocks:
		var p := t.to_global(Vector3(x, 0, 0))
		kitchen.blocks.append(Vector3(p.x, p.z, r))


func _exit_tree() -> void:
	if spit() and spit().is_inside_tree() and _mount and spit().load_ == _mount:
		spit().take_off()
	if _mount:
		_mount.queue_free()


func spit() -> Spit:
	return kitchen.get_node_or_null("Spit") as Spit


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


# ------------------------------------------------------------ bringing one

## on every device, with the same numbers: one for itself, and one for each part
func _bring(kind: String, ids: Array, at_: Transform3D, gone := []) -> Animal:
	var a := kitchen.make(kind, ids[0], at_) as Animal
	for i in a.plan.size():
		if i in gone:
			continue
		var l := kitchen.thing(ids[i + 1]) as Limb
		if l == null:
			l = kitchen.make(a.plan[i].kind, ids[i + 1], at_ * a.plan[i].at)
		_hang(a, i, l)
	all.append(a)
	a.shelve(true)
	return a


func _hang(a: Animal, i: int, l: Limb) -> void:
	a.limbs[i] = l
	l.sit_on(a, (a.plan[i].at as Transform3D) * Transform3D(Basis(), l.form * l.mid))
	a.add_collision_exception_with(l)                        # or it fights with its own legs as soon as it lies on the open ground
	l.process_priority = 0


func _on_bench(it: Item) -> Transform3D:
	if it.card.has("flat"):                                  # a fish on its side
		return bench.global_transform * Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), Vector3(0, AnimalBench.TOP + float(it.card.flat) - 0.012, 0.0))
	return bench.global_transform * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, AnimalBench.TOP + float(it.card.low) - 0.018, 0.0))


func _new_one(slot: int) -> void:
	var kind: String = AnimalCart.SLOTS[slot][0]
	var ids := []
	for i in plan(kind).size() + 1:
		ids.append(kitchen.new_id())
		kitchen.by_id[ids[-1]] = null                        # not given again before it is made
	for i: int in ids:
		kitchen.by_id.erase(i)
	if _friends():
		_say_new.rpc(slot, ids)
	_say_new(slot, ids)


@rpc("authority", "reliable", "call_remote", 4)
func _say_new(slot: int, ids: Array) -> void:
	if ids.any(func(i: int) -> bool: return kitchen.thing(i) != null):
		return
	var a := _bring(AnimalCart.SLOTS[slot][0], ids, cart.slot(slot))
	Sfx.play("soft", a.global_position, 0.7, 0.6)


# ------------------------------------------------------------ where it lies

## where it belongs when somebody who carries it points here
func home_for(it: Item, hit: Dictionary) -> Variant:
	if it.id == CLEAVER and not hit.is_empty() and bench.is_ancestor_of(hit.collider):
		return bench.slit()
	if not it is Animal or hit.is_empty():
		return null
	var c: Object = hit.collider
	var s := spit()
	if s and s.here and (c == _bar or c == s.stones or c == s.wheel or _near_bar(hit.position)):
		var x := room_at(it, s.to_local(hit.position).x)
		return _over_bar(it, x) if x < 9.0 else null
	if c is Node and bench.is_ancestor_of(c) and it.card.has("two") and _is_free(bench, it):
		return _on_bench(it)
	if c is Node and cart.is_ancestor_of(c) or c is Limb and c.on_body in all and cart.gap(Vector2(hit.position.x, hit.position.z)) <= 0.0:
		var i := free_slot(it, hit.position)
		return cart.slot(i) if i >= 0 else null
	return null


func _near_bar(p: Vector3) -> bool:
	var q := spit().to_local(p)
	return absf(q.x) < 1.2 and absf(q.z) < 0.62 and q.y > 0.1


func _is_free(t: Table, but: Item) -> bool:
	for a in all:
		if a != but and not a.holders and a.seat_on == null and a.global_position.y < t.top + 0.5 and t.gap(Vector2(a.global_position.x, a.global_position.z)) <= 0.0:
			return false
	return true


## the nearest place on the cart where one of its kind is missing, or -1
func free_slot(it: Item, p: Vector3) -> int:
	var best := -1
	var near := 9.0
	for i in AnimalCart.SLOTS.size():
		if AnimalCart.SLOTS[i][0] != it.kind or not _slot_free(i, it):
			continue
		var d := cart.slot(i).origin.distance_to(p)
		if d < near:
			near = d
			best = i
	return best


func _slot_free(i: int, but: Item = null) -> bool:
	var p := cart.slot(i).origin
	return not all.any(func(a: Variant) -> bool: return is_instance_valid(a) and a != but and a.holders.is_empty() and a.seat_on == null and a.global_position.distance_to(p) < 0.12)


## Where along the bar it would hang, as near as can be to where one points. The others move over if there is room for all. 9: there is none
func room_at(it: Item, x: float) -> float:
	return squeezed(it, x).get(it.id, 9.0)


## number of each animal on the bar -> where along it, with this one among them. A large one wants to hang in the middle. {}: they don't fit.
## It goes between those two where it hangs nearest to x, so that asking again with the answer gives the same answer
func squeezed(it: Item, x: float) -> Dictionary:
	var s := spit()
	var mine := [0.0 if it.card.has("two") else x, it]
	var others := []
	if s.load_ == _mount and _mount:
		for a in turning():
			if a != it:
				others.append([a.slide, a])
	elif not s.is_free() and kitchen.get_node_or_null("Shawarma") == null:
		return {}
	others.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var best := {}
	for i in others.size() + 1:
		var line := others.duplicate(true)
		line.insert(i, mine.duplicate())
		var out := _in_a_row(line)
		if out and (best.is_empty() or absf(out[it.id] - mine[0]) < absf(best[it.id] - mine[0]) - 0.0001):
			best = out
	return best


## these in this order, each as near as can be to where it wants to be
func _in_a_row(line: Array) -> Dictionary:
	var gap := func(i: int) -> float: return line[i][1].card.long + line[i + 1][1].card.long + 0.012
	for i in line.size() - 1:
		line[i + 1][0] = maxf(line[i + 1][0], line[i][0] + gap.call(i))
	var last := line.size() - 1
	line[last][0] = minf(line[last][0], Spit.FREE - line[last][1].card.long)
	for i in range(last - 1, -1, -1):
		line[i][0] = minf(line[i][0], line[i + 1][0] - gap.call(i))
	line[0][0] = maxf(line[0][0], line[0][1].card.long - Spit.FREE)
	for i in last:
		if line[i + 1][0] < line[i][0] + gap.call(i) - 0.0001:
			if i + 1 == last and line[last][0] >= Spit.FREE - line[last][1].card.long - 0.0001:
				return {}
			line[i + 1][0] = line[i][0] + gap.call(i)
	if line[last][0] > Spit.FREE - line[last][1].card.long + 0.0001:
		return {}
	var out := {}
	for l: Array in line:
		out[l[1].id] = l[0]
	return out


## with the bar through it, its back up, its neck towards the wheel or away from it, as it is held
func _over_bar(it: Item, x := 0.0) -> Transform3D:
	var s := spit()
	var b := (s.global_basis * Basis(Vector3.UP, PI * 0.5)).orthonormalized()
	if it.global_basis.z.dot(b.z) < 0.0:
		b = b * TURN
	return Transform3D(b, s.to_global(Vector3(x, _bar_for(it), 0)))


## so high the bar is with this one on it
func _bar_for(it: Item) -> float:
	return maxf(spit().high if _mount and spit().load_ == _mount else Spit.LOW, Spit.HIGH if float(it.card.wide) > 0.17 else Spit.LOW)


## a hand has let go of it here
func put_down(a: Animal) -> void:
	var pot := AnimalPots.under(a)
	if pot:
		_in_pot.call_deferred(a, pot)
		return
	var cord := Roast.at(kitchen)
	if cord and cord.put_down(a):
		return
	var s := spit()
	var to := a.global_transform
	if s:
		var q := s.to_local(to.origin)
		if absf(q.y - _bar_for(a)) < 0.05 and absf(q.z) < 0.05 and absf(q.x) < Spit.FREE and (s.is_free() or s.load_ != _mount or absf(room_at(a, q.x) - q.x) < 0.03):
			var back := to.basis.z.dot((s.global_basis * Basis(Vector3.UP, PI * 0.5)).z) < 0.0
			var where := squeezed(a, q.x)
			if _friends():
				_say_on.rpc(a.id, s.angle, back, where)
			_put_on(a, s.angle, back, where)
			return
	if to.origin.distance_to(_on_bench(a).origin) < 0.08 or AnimalCart.SLOTS.size() > range(AnimalCart.SLOTS.size()).filter(func(i: int) -> bool: return to.origin.distance_to(cart.slot(i).origin) >= 0.05).size():
		if _friends():
			_say_lies.rpc(a.id)
		_say_lies(a.id)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_on(id: int, angle: float, back: bool, where: Dictionary) -> void:
	var a := kitchen.thing(id) as Animal
	if a and is_finite(angle) and where.has(id) and where.values().all(func(x: Variant) -> bool: return x is float and absf(x) < Spit.FREE):
		_put_on(a, angle, back, where)


## Over a pot it goes in: with a splash if there is soup, else down on the bottom
func _in_pot(a: Animal, v: Item) -> void:
	if not is_instance_valid(a) or not is_instance_valid(v) or a.holders or a.afloat or not a.mine():
		return
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	if soups and soups.wet(v):
		a.shelve(false)
		_swim(a, v, soups)
	else:
		var to := AnimalPots.rests(a, v)
		_say_rests(a.id, to)
		if _friends():
			_say_rests.rpc(a.id, to)
		kitchen.knock(a, v.card.sound, 0.5)


func _swim(a: Animal, v: Item, soups: Liquids) -> void:
	soups._go(a.id, v.id, a.global_transform * (a.card.solid[0].box as Vector3), Vector3.DOWN * 0.3)
	await get_tree().create_timer(AnimalPots.FALLS).timeout      # by then everybody has heard that no hand holds it any more
	if is_instance_valid(a) and is_instance_valid(v) and a.afloat and a.inside == v:
		soups._plop(a, v.id)
		soups._send(Liquids.HAND, v.id, {Liquids._name(a.id): 1}, 20.0)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_rests(id: int, to: Transform3D) -> void:
	var a := kitchen.thing(id) as Animal
	if a and to.is_finite() and a.holders.is_empty() and not a.afloat:
		a.global_transform = to.orthonormalized()
		a.reset_physics_interpolation()
		a.shelve(true)


## Those that lie in a pot into which somebody has poured something since
func _soaks() -> void:
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	for a: Variant in all:
		if soups and is_instance_valid(a) and a.shelved and not a.afloat and a.seat_on == null and a.holders.is_empty() and a.card.get("flat") == null:
			if a.get_meta("no_pot", Vector3.INF) == a.global_position:      # nobody puts a pot round it while it lies there
				continue
			var v := kitchen.vessel_at(a.global_transform * (a.card.solid[0].box as Vector3), a)
			if v == null:
				a.set_meta("no_pot", a.global_position)
			if v and v.holders.is_empty() and soups.wet(v) and AnimalPots.under(a) == v:
				a.shelve(false)
				_swim(a, v, soups)


## the soup asks how much room is taken in this pot, see Liquids._taken
func displaces(v: Item) -> Vector2:
	var there: Array = _big.get(v.id, [])
	return AnimalPots.room(v, there.filter(func(o: Variant) -> bool: return is_instance_valid(o) and o.inside == v), kitchen.get_node("Liquids")) if there else Vector2.ZERO


var _big := {}                               # number of a pot -> what swims in it that is as big as that


func _count_big() -> void:
	_big.clear()
	for o in kitchen.items:
		if o.afloat and o.inside and (o is Animal or o is Limb and o.on_body == null and o.mass > 0.4):
			_big.get_or_add(o.inside.id, []).append(o)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_lies(id: int) -> void:
	var a := kitchen.thing(id) as Animal
	if a and a.seat_on == null:
		a.shelve(true)


func _put_on(a: Animal, angle: float, back: bool, where: Dictionary) -> void:
	var s := spit()
	if s == null or a.seat_on:
		return
	if s.load_ != _mount or _mount == null:
		if not s.is_free() and not _clear():
			return
		_mount = Mount.new()
	var seat := Node3D.new()
	_mount.add_child(seat)
	_mount.animals.append(a)
	for b in turning():                                         # the axle's own Z runs along the bar, as the spit's X does
		b.slide = where.get(b.id, b.slide)
	seat.transform = Transform3D(Basis(Vector3.BACK, -angle) * (TURN if back else Basis()), Vector3(0, 0, a.slide))
	if s.load_ == _mount:
		s._loaded()                                             # it may have to hang higher now
	else:
		s.put_on(_mount)
	a.seat_on = seat
	a.skin.visible = true
	a.settle()
	Sfx.play("wood", a.global_position, 0.7, 0.6)
	Sfx.play("creak", a.global_position, 0.5, 0.7)


## The roll of shawarma that turned there goes on the lower board of the bench. Whoever presses on it hangs it back once the bar is free
func _clear() -> bool:
	var w := kitchen.get_node_or_null("Shawarma")
	return w != null and w.put_away(bench.below())


## somebody has it in both hands
func taken(a: Animal) -> void:
	a.skin.visible = false
	var cord := Roast.at(kitchen)
	if cord:
		cord.taken(a)
	if a.seat_on == null:
		return
	var seat := a.seat_on
	a.seat_on = null
	a.fire = 0.0
	if _mount:
		_mount.animals.erase(a)
	if is_instance_valid(seat):
		seat.queue_free()
	var s := spit()
	if _mount and _mount.animals.is_empty():
		if s and s.load_ == _mount:
			s.take_off()
		_mount.queue_free()
		_mount = null
	elif s and _mount and s.load_ == _mount:
		s._loaded()
	for l in a.limbs:
		if is_instance_valid(l):
			l.set_fire(0.0)
	a.settle()


## all that hang on the bar
func turning() -> Array[Animal]:
	if _mount == null:
		return [] as Array[Animal]
	return _mount.animals.filter(func(a: Variant) -> bool: return is_instance_valid(a))


## the first of them, or null
func on_spit() -> Animal:
	var t := turning()
	return t[0] if t else null


# ------------------------------------------------------------ over the fire

func _physics_process(dt: float) -> void:
	for l in care.move(dt):
		_keep(l)


## a shoulder that rolls over the edge of the bench thinks better of it
func _keep(l: Limb) -> void:
	var q := bench.to_local(l.global_position)
	var off := Vector3(signf(q.x) * maxf(0.0, absf(q.x) - AnimalBench.HALF_.x + 0.05), 0, signf(q.z) * maxf(0.0, absf(q.z) - AnimalBench.HALF_.y + 0.05))
	if off == Vector3.ZERO or off.length() > 0.40 or q.y > AnimalBench.TOP + 0.35 or q.y < AnimalBench.TOP - 0.45 or l.linear_velocity.length() > 3.0:
		return
	var v := bench.to_global(-off.normalized() * 0.55) - bench.global_position
	l.linear_velocity.x = v.x
	l.linear_velocity.z = v.z
	if q.y < AnimalBench.TOP + 0.05:
		l.linear_velocity.y = maxf(l.linear_velocity.y, 1.5)


func _process(dt: float) -> void:
	_now += dt
	if _mount:
		for a in turning():                                     # who has to make room slides along the bar
			a.seat_on.position.z = move_toward(a.seat_on.position.z, a.slide, dt * 0.9)
		_roast(dt)
		_sizzles(dt)
	_looks -= dt
	if _looks < 0.0:
		var since := 0.2 - _looks                               # a slow machine gets here later
		_looks = 0.2
		var st := kitchen.get_node_or_null("Stock") as Stock
		for s: Array in AnimalCart.SLOTS if st else []:          # so many of each there are at most, see Stock.pile()
			st.pile(s[0], s[0], cart, AnimalCart.SLOTS.filter(func(o: Array) -> bool: return o[0] == s[0]).size())
		_fold()
		if Stock.counts and kitchen.host():
			_counts(since)
		_count_big()
		if kitchen.host():
			_soaks()
	var tool := kitchen.thing(CLEAVER)
	if tool and tool.holders.is_empty() and not tool.shelved and tool.carrier == null and tool.global_position.distance_to(bench.slit().origin) < 0.02:
		tool.global_transform = bench.slit()
		tool.shelve(true)
	if not kitchen.host():
		return
	all = all.filter(func(x: Variant) -> bool: return is_instance_valid(x) and not x.is_queued_for_deletion())
	for i in 0 if Stock.counts else _gone.size():
		_gone[i] = _gone[i] + dt if _slot_free(i) else 0.0
		if _gone[i] > SOON and all.size() < MOST and not _something_lies_at(cart.slot(i).origin):
			_gone[i] = 0.0
			_new_one(i)


## Where food runs out nobody brings another one by himself: each of them has a tag at the butcher's (Worth.WARES), and when that is paid it lies here. Not before
## your eyes, as long as it can be helped
func _counts(dt: float) -> void:
	var st := kitchen.get_node_or_null("Stock") as Stock
	if st == null:
		return
	var late := false
	var here := Vector2(cart.global_position.x, cart.global_position.z)
	var seen := kitchen.cooks.values().any(func(c: Cook) -> bool: return c.place.distance_to(here) < NEAR)
	for kind: String in st.piles:
		if st.piles[kind].node != cart:
			continue
		var old: bool = st.piles[kind].told                     # as a save or the host says
		var lie := all.filter(func(a: Variant) -> bool: return is_instance_valid(a) and not a.is_queued_for_deletion() and a.kind == kind and _lies_here(a))
		var n := st.missing(kind, lie.size())
		while n < 0:
			n += 1
			_goes(lie.pop_back())
			st.brought(kind, -1)
		late = late or n > 0
		if n > 0 and (old or _unseen > HIDES or not seen):
			for i in AnimalCart.SLOTS.size():
				if n > 0 and AnimalCart.SLOTS[i][0] == kind and _slot_free(i) and not _something_lies_at(cart.slot(i).origin):
					n -= 1
					_new_one(i)
					st.brought(kind, 1)
	_unseen = _unseen + dt if late and seen else 0.0


const NEAR := 7.0
const HIDES := 30.0                          # so many seconds somebody may stand there before it comes all the same
var _unseen := 0.0


## raw and whole, in its place on the cart
func _lies_here(a: Animal) -> bool:
	return a.holders.is_empty() and a.seat_on == null and a.is_new() and range(AnimalCart.SLOTS.size()).any(func(i: int) -> bool: return AnimalCart.SLOTS[i][0] == a.kind and a.global_position.distance_to(cart.slot(i).origin) < 0.12)


func _goes(a: Animal) -> void:
	all.erase(a)
	for l: Variant in a.limbs:
		if is_instance_valid(l) and l.on_body == a:
			kitchen.vanish(l)
	kitchen.vanish(a)


## Something that somebody left there. Not the legs of the bird beside it, which lies where it belongs
func _something_lies_at(p: Vector3) -> bool:
	return kitchen.items.any(func(it: Item) -> bool:
		var of: Variant = it.on_body if it is Limb else it
		return it.holders.is_empty() and it.global_position.distance_squared_to(p) < 0.04 and not (of is Animal and _lies_here(of)))


## Raw ones that only lie there are drawn in one go. Whoever has the blade in hand sees their parts, and so does everybody once something was cut
func _fold() -> void:
	var blade := false
	var one := false
	for h in kitchen.my_cook().hands if kitchen.my_cook() else []:
		blade = blade or h.held != null and h.held.kind in ["cleaver", "knife"]
		one = one or h.held is Animal
	_bar.collision_layer = Item.CARRIED if one and spit() and spit().here else 0
	if one and spit():
		_bar.global_transform = Transform3D(spit().global_basis.orthonormalized(), spit().to_global(Vector3(0, spit().high + 0.02, 0)))
	for a: Variant in all:
		if is_instance_valid(a):
			a.fold(not blade and a.seat_on == null and a.is_new())


## what already has a crust sizzles, a whole sheep louder than a chicken
func _sizzles(dt: float) -> void:
	_ask -= dt
	if _ask < 0.0:
		_ask = 0.3
		_fries = 0.0
		for a in turning():
			for l: Variant in a.limbs:
				if is_instance_valid(l) and l.on_body == a:
					_fries += l.crust.hot * smoothstep(0.02, 0.20, l.crust.brown_all()) * l.mass
	_loud = lerpf(_loud, _fries, 1.0 - exp(-2.0 * dt))
	if _loud > 0.03 and spit():
		Sfx.hold("animal", "sizzle", spit().to_global(Vector3(0, spit().high, 0)), clampf(0.05 + 0.16 * sqrt(_loud), 0.0, 0.65))


## one part after the other
func _roast(dt: float) -> void:
	var s := spit()
	var parts := []                                             # [animal, which of its parts]
	for a in turning():
		for i in a.limbs.size():
			if is_instance_valid(a.limbs[i]) and a.limbs[i].on_body == a:
				parts.append([a, a.limbs[i]])
	if s == null or parts.is_empty():
		return
	_next = (_next + 1) % parts.size()
	var a: Animal = parts[_next][0]
	var l: Limb = parts[_next][1]
	var secs: float = _now - _cooked.get(l.id, _now)
	if secs >= STEP or not _cooked.has(l.id):
		_cooked[l.id] = _now
		_cook(a, l, s, minf(secs, 1.0))
	if kitchen.host():
		_tell += dt
		if _tell > TELL and _friends():
			_tell = 0.0
			_told = (_told + 1) % parts.size()
			var o: Limb = parts[_told][1]
			if o.crust.touched:
				_say_crust.rpc(o.id, o.crust.pack())
		_judge += dt
		if _judge > JUDGE / parts.size():
			_judge = 0.0
			if l.crust.touched:
				l.judged()


func _cook(a: Animal, l: Limb, s: Spit, secs: float) -> void:
	var n := l.net
	var at_ := l.global_transform * Transform3D(Basis(), -(l.form * l.mid))
	var down := (Vector3.DOWN * at_.basis).normalized()
	var heats := PackedFloat32Array()
	heats.resize(RoastCrust.ALONG)
	var bar := s.to_local(a.global_position).y
	var more := pow(minf(Turner.glows(s.fire), 1.0), -PATIENT) if a.card.has("two") else 1.0
	for j in range(0, RoastCrust.ALONG, 2):
		var p := s.to_local(at_ * n.edge(j, down))
		p.y = minf(p.y, bar - 0.105)           # what is thin hangs higher over the embers, but the hot air rises round it: neck and tail don't stay pale
		heats[j] = sqrt(s.rises(p)) * more       # hot air fills the place between the embers and all of it: a thin loin is not left out
	for j in range(1, RoastCrust.ALONG, 2):
		heats[j] = (heats[j - 1] + heats[mini(j + 1, RoastCrust.ALONG - 2)]) * 0.5
	l.crust.cook(n, secs, heats, down, func(i: int) -> bool: return not is_instance_valid(a.limbs[i]) or a.limbs[i].on_body != a, maxf(1.0, n.most / THICK), (s.axle.global_basis.z * at_.basis).normalized())
	l.crust.show()
	l.set_fire(l.crust.hot)
	a.fire = maxf(l.crust.hot, a.fire - 0.02)
	# fat that has gone clear runs down and drips off where it hangs lowest
	_drip += l.crust.hot * secs * 0.8 * smoothstep(0.08, 0.35, l.crust.brown_all())
	if _drip > 0.6:
		_drip = randf_range(-0.3, 0.1)
		s.drip(at_ * n.row[randi() % RoastCrust.ALONG] + Vector3.DOWN * 0.08)


@rpc("authority", "unreliable_ordered", "call_remote", 5)
func _say_crust(id: int, b: PackedByteArray) -> void:
	var l := kitchen.thing(id) as Limb
	if l and l.on_body:
		l.crust.unpack(b)


# ------------------------------------------------------------ taking it apart

## something has come off an animal, on every device
func _came_off(body: Item, part: Food, piece: Food) -> void:
	var a := body as Animal
	if a == null or not part is Limb:
		return
	(piece as Limb).set_fire(0.0)
	part.skin.visible = true                                    # it may have been folded into the one mesh of a raw animal
	piece.skin.visible = true
	care.loose.append(piece)
	var i := a.limbs.find(part)
	var mine := piece.mine()
	if piece == part and i >= 0:
		a.limbs[i] = null
		if mine:
			var cuts := kitchen.get_node("Cuts")
			for k: int in a.plan[i].holds:
				if is_instance_valid(a.limbs[k]) and a.limbs[k].on_body == a:
					cuts.take_off.call_deferred(a.limbs[k])
			if a.left_on() == 1:
				for l in a.limbs:
					if is_instance_valid(l) and l.on_body == a:
						cuts.take_off.call_deferred(l)
	if kitchen.host():
		care.later.call_deferred(part, piece)
	if mine and a.afloat and a.inside:                         # it stays in the soup
		_stays_in.call_deferred(piece, a.inside)
	if mine and a.seat_on and not (Roast.at(kitchen) and Roast.at(kitchen).falls(a, piece)):
		_catch(piece, a)
	if a.left_on() == 0:
		_empty(a)


func _stays_in(piece: Food, v: Item) -> void:
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	if soups and is_instance_valid(piece) and is_instance_valid(v) and piece.holders.is_empty() and not piece.afloat:
		soups._go(piece.id, v.id)
		soups._send(Liquids.HAND, v.id, {Liquids._name(piece.id): 1}, 20.0)


## nothing hangs on it any more
func _empty(a: Animal) -> void:
	taken(a)
	all.erase(a)
	kitchen.remove_item.call_deferred(a.id)


## over the fire nothing may fall into the embers: a big part stays in the free hand, the rest lands on the bench
func _catch(piece: Food, _a: Animal) -> void:
	var cook := kitchen.my_cook()
	for h in cook.hands:
		if h.held == null and piece.mass > 0.35 and h.side < 0.0 and _now - _hands > 0.1:
			_hands = _now
			kitchen.grab.call_deferred(h, piece, piece.grip_for(h.side, piece.to_local(h.global_position), piece.global_basis.inverse() * (cook.head - piece.global_position)))
			return
	_hop.call_deferred(piece)


## through the air to the bench
func _hop(piece: Limb) -> void:
	if not is_instance_valid(piece) or piece.holders:
		return
	piece.let_go()
	var to := bench.to_global(Vector3(_free_end(piece), AnimalBench.TOP + 0.10, randf_range(-0.05, 0.05)))
	var way := to - piece.global_position
	var side := way.cross(Vector3.UP).normalized()                       # round the cook, on the side where there is nobody
	var me := kitchen.my_cook().head - piece.global_position
	piece.fly(Vector3.UP, Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3)))
	piece.leap(to, 0.8, side * (0.55 if side.dot(me - way * 0.5) < 0.0 else -0.55))


## where along the bench there is most room
func _free_end(but: Item) -> float:
	var best := 0.0
	var most := -1.0
	for x: float in [-0.42, 0.40, -0.21, 0.19, 0.0]:
		var p := bench.to_global(Vector3(x, AnimalBench.TOP, 0))
		var room := 0.6
		for it in kitchen.items:
			if it != but and not it.shelved and it.holders.is_empty():
				var q: Vector3 = it.goal() if it is Limb else it.global_position
				room = minf(room, q.distance_to(p))
		if room > most + 0.02:
			most = room
			best = x
	return best


# ------------------------------------------------------------ friends who come later, and the start

func pack() -> Dictionary:
	var out := {animals = [], crusts = care.pack()}
	for a in all:
		if is_instance_valid(a) and not a.is_queued_for_deletion():
			var ids := []
			for l in a.limbs:
				ids.append(l.id if is_instance_valid(l) and l.on_body == a else -1)
			out.animals.append([a.kind, a.id, ids, a.shelved, Transform3D(a.seat_on.basis, Vector3(0, 0, a.slide)) if a in turning() else null])
	return out


func unpack(w: Dictionary) -> void:
	for a in all:
		if is_instance_valid(a):
			taken(a)
	all.clear()
	for n: Array in w.animals:
		var a := kitchen.thing(n[1]) as Animal
		if a == null:
			continue
		for i in a.limbs.size():
			a.limbs[i] = null
			var l := kitchen.thing(n[2][i]) as Limb if n[2][i] >= 0 else null
			if l:
				_hang(a, i, l)
		all.append(a)
		a.shelve(n[3])
		if n[4] != null:
			_put_on(a, 0.0, false, {a.id: n[4].origin.z})
			if a.seat_on:
				a.seat_on.transform = n[4]
	care.unpack(w.crusts)


## starting over: raw ones lie on the cart, each in its place. Only the host is asked
func tidy() -> void:
	for it in kitchen.items.duplicate():
		if it is Limb and it.on_body == null and not it.shelved:      # one that hangs beside the camp fire is not mine
			kitchen.vanish(it)
	var seen := []
	for a: Variant in all.duplicate():
		if not is_instance_valid(a) or a.is_queued_for_deletion():
			continue
		var i := range(AnimalCart.SLOTS.size()).filter(func(n: int) -> bool: return not n in seen and a.kind == AnimalCart.SLOTS[n][0] and a.global_position.distance_to(cart.slot(n).origin) < 0.02)
		if i and a.shelved and a.is_new():
			seen.append(i[0])
			continue
		_goes(a)
	care.loose.clear()
	for i in AnimalCart.SLOTS.size():
		if not i in seen:
			_gone[i] = 0.0
			_new_one(i)
