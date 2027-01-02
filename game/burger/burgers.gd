class_name Burgers
extends Node3D
## Smash burgers: the wide iron plate on its own coals (griddle.gd), the smashing iron, and what one hears and sees when a ball of meat is pressed
## flat. Frying does the frying, on the plate as in any pan; here is only what is new. A piece of the kitchen, see core/plugs.gd

const FIRST := 36100             # numbers nobody else gives away

enum { PLATE, SMASHER, MINCE }

var kitchen: Kitchen
var griddle := Griddle.new()
var plate: Item
var towers := Towers.new()
var _lids := {}                  # a bun in its crate -> [the upper half one sees on it, seconds since it was taken]
var _balls := {}                 # a ball that waits in the basin for the hand -> seconds


func _ready() -> void:
	towers.kitchen = kitchen
	towers.name = "Towers"
	add_child(towers)
	griddle.name = "Griddle"
	add_child(griddle)
	plate = kitchen.make("iron_plate", FIRST + PLATE, griddle.seat_of("iron_plate"))
	plate.shelve(true)
	kitchen.make("smasher", FIRST + SMASHER, griddle.seat_of("smasher"))
	_mince().fill_with(mince(FULL))


# ---------------------------------------------------------------- its fire

## The whole of it somewhere else: fire, light, plate and smashing iron, and with the plate what lies on it. `t`: its zero on the counter, -z towards
## the cook. On every device, also while somebody pushes it along. What was carried away from it stays where it is
func stand_at(t: Transform3D) -> void:
	var by := t * griddle.global_transform.affine_inverse()
	for n: int in [PLATE, SMASHER]:
		var it := kitchen.thing(FIRST + n)
		if it == null:
			continue
		it.home = by * it.home                                # where it comes back to when it is lost
		if it.holders.is_empty() and it.inside == null and it.carrier == null and it.global_position.distance_to(griddle.seat_of(it.kind).origin) < 0.12:
			it.global_transform = by * it.global_transform
			it.reset_physics_interpolation()
			if n == PLATE and frying():
				frying().carried(it)
	griddle.global_transform = t


## it can be moved on the cart's table, see moves/on_cart.gd
func counter_pieces() -> Dictionary:
	return {burgers = {at = griddle.global_transform, half = Vector2(0.272, 0.213), off = Vector2(-0.082, -0.026), high = Griddle.HIGH, body = griddle.body}}


func counter_piece_at(_piece: String, to: Transform3D) -> void:
	stand_at(to)


func heat_at(place: Vector3, facing := Vector3.ZERO) -> float:
	return griddle.at(place, facing)


## a kettle that somebody stands on it
func heat_under(v: Item) -> float:
	return smoothstep(0.3, 0.8, griddle.at(v.global_position + Vector3.UP * 0.01))


## put down about here, the plate goes back onto its coals and the smashing iron onto its ledge
func seat(it: Item, at: Vector3) -> Vector3:
	if not it.kind in ["iron_plate", "smasher"]:
		return at
	var goal := griddle.seat_of(it.kind).origin
	return goal if Vector2(at.x - goal.x, at.z - goal.z).length() < (0.30 if it.kind == "iron_plate" else 0.10) else at


func frying() -> Frying:
	return kitchen.get_node_or_null("Frying") as Frying


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


## what a guest eats of it, see cooking/dish.gd: a pile is one dish, whatever is in it
func eats(thing: Item) -> Dictionary:
	var all := Morsels.at(kitchen)
	if all == null or not towers.all.has(thing.id):
		return {}
	var bites := [all.bite(thing)]
	for l: Tower.Layer in towers.all[thing.id].layers:
		if kitchen.thing(l.id):
			bites.append(all.bite(kitchen.thing(l.id)))
	var fried: bool = bites.any(func(b: Dictionary) -> bool: return b.how == "pan")
	var patties := bites.filter(func(b: Dictionary) -> bool: return b.kind == "patty").size()      # out of whatever it comes: meat like this in a bread is a burger
	var hot: float = bites.reduce(func(most: float, b: Dictionary) -> float: return maxf(most, b.heat), 0.0)
	for b: Dictionary in bites:                               # the meat warms bread, cheese and whatever else lies on it
		b.heat = lerpf(b.heat, hot, 0.5)
	return {what = "burger" if fried or patties > 0 else "bread", how = "pan" if fried else "none", bites = bites, patties = patties}


## Somebody eats of a pile, on every device: every bite goes through all of it. See travelers/ware.gd
func eaten_from(thing: Item, share: float) -> void:
	var t: Tower = towers.all.get(thing.id)
	if t == null:
		return
	var b := Bite.of(thing, share) if share > 0.0 else Bite.new()
	for l in t.layers.duplicate():
		var o := kitchen.thing(l.id)
		if o == null:
			continue
		if share > 0.97:                                     # that was all of it
			o.skin.visible = false
			if kitchen.host():
				kitchen.vanish(o)
			continue
		var own := b.seen(thing.drawn().affine_inverse() * o.global_transform) if share > 0.0 else b
		if o is Patty:
			own.paint(o.paint_)
			continue
		if o.has_method("bitten"):                           # it knows itself what its inside looks like
			o.bitten(own if share > 0.0 else null)
			continue
		if melts.has(o.id):
			own.seen(melts[o.id].transform).paint(melts[o.id].paint_)
		if not o.skin.has_meta("whole"):
			o.skin.set_meta("whole", o.skin.mesh)
		var whole: Mesh = o.skin.get_meta("whole")
		o.skin.mesh = own.seen(o.skin.transform).mesh(whole, o.kind in ["bun_top", "bun_bottom"]) if share > 0.0 else whole


## What a hand means that points at this, when it takes food: a closed burger is one thing. See Towers.meant()
static func meant(k: Kitchen, it: Item) -> Item:
	var b := k.get_node_or_null("Burger") as Burgers if it else null
	return b.towers.meant(it) if b else it


## the pan a patty lies in and its place there: [Item, Tumble.Bit], or []
func lies(p: Item) -> Array:
	var fry := frying()
	if fry == null or p.inside == null or not fry.pans.has(p.inside.id):
		return []
	var b: Tumble.Bit = fry.pans[p.inside.id].find(p.id)
	return [p.inside, b] if b else []


func _process(dt: float) -> void:
	griddle.frame(dt)
	_refill(dt)
	for it: Patty in kitchen.every(Patty):
		var at := lies(it)
		if at and _hangs(it, at[0], at[1]):
			shape(it, it.high, it.rag, it.lace)
		it.fries(smoothstep(0.35, 0.7, frying().irons[at[0].id].heat) if at and (at[1].air < 0.05 or at[1].rests) else 0.0, dt)
	_melting(dt)
	_buns(dt)
	_wait(dt)
	_puffs(dt)


# ---------------------------------------------------------------- cheese

const MELTS := ["cheese_block"]
var melts := {}                  # number of a slice -> Melt
var _soft := {}                  # those that were soft already when we joined, see Melt.pack()


## a slice that lies on something hot goes soft
func _melting(dt: float) -> void:
	for id: int in _soft.keys():
		var o := kitchen.thing(id) as Food
		if o:
			if not melts.has(id):
				melts[id] = Melt.from(o, _soft[id])
				o.skin.visible = false
			_soft.erase(id)
	for id: int in towers.all:
		var t: Tower = towers.all[id]
		for i in t.layers.size():
			var l := t.layers[i]
			var o := kitchen.thing(l.id) as Food
			if o == null or not o.kind in MELTS or l.fall > 0.0 or l.half.y > 0.011:
				continue
			var m: Melt = melts.get(l.id)
			var j := l.on[0] if l.on else -1
			var under := kitchen.thing(id if j < 0 else t.layers[j].id)
			var hot: float = (under as Patty).warm if under is Patty else melts[under.id].much * 0.75 if under and melts.has(under.id) else 0.0
			if m == null and hot < 0.05:
				continue
			if m == null:
				m = Melt.new()
				m.dress(o, l.turn.transposed() * Vector3.UP)
				o.skin.visible = false
				melts[l.id] = m
			if hot > 0.05 and m.much < 1.0:
				m.much = minf(1.0, m.much + dt * 0.17 * hot * (1.0 if m.much < 0.75 else 0.35))
			# what it hangs over. A slice on a melted slice follows that one all the way down
			var other: Melt = melts.get(under.id) if under else null
			if other and other.much > 0.05:
				m.on = other.on
				m.mid = other.mid
				m.wraps = other.wraps + other.tall()
				m.drop = other.drop + other.tall()
				m.rag = other.rag
				m.rag_seed = other.rag_seed
				m.rag_way = other.rag_way
			else:
				m.rag = 0.0
				if under is Patty:                                   # a smashed patty's edge goes in and out, and the cheese with it
					m.rag = (under as Patty).rag
					m.rag_seed = (under as Patty).paint_.get_shader_parameter("seed")
					m.rag_way = Basis() if j < 0 else t.layers[j].turn.transposed()
				var foot := t.foot if j < 0 else Vector2(t.layers[j].half.x, t.layers[j].half.z)
				m.on = (under as Patty).broad * 1.025 if under is Patty else minf(foot.x, foot.y) * 1.04
				m.mid = Vector2.ZERO if j < 0 else t.layers[j].at
				m.wraps = 0.0
				m.drop = (under as Patty).high if under is Patty else 0.02
				m.drop += 0.012 if j >= 0 and l.y > 0.03 else 0.0
			var c := m.transform.basis.inverse() * (l.turn.transposed() * Vector3(m.mid.x - l.at.x, 0, m.mid.y - l.at.y))
			m.lie(Vector2(c.x, c.z), l.turn)
			m.show_it()
	for id: int in melts.keys():
		var o := kitchen.thing(id) as Food
		if o == null or o.cuts != melts[id].cuts:
			if o:
				melts[id].queue_free()
				o.skin.visible = true
			melts.erase(id)


func pack() -> Dictionary:
	var out := {}
	for id: int in melts:
		out[id] = melts[id].pack()
	return {soft = out}


func unpack(w: Dictionary) -> void:
	_soft = w.get("soft", {}).duplicate()


# ---------------------------------------------------------------- the bowl of mince beside the iron

const FULL := 780.0              # grams: seven burgers
const LOW := 330.0               # less than that, and there is more in it as soon as nobody has a hand in it
var _low := 0.0                  # seconds since then


## beef with enough fat in it, salted and mixed already: a burger doesn't begin with half an hour at the butcher's block. Whoever wants another one
## still chops and kneads it there
static func mince(g: float) -> Mix:
	return Mix.new({beef = g * 0.85, tail_fat = g * 0.15, "~salt" = g * 0.011, "~black_pepper" = g * 0.002}, 1.0, 0.35, 0.45)


func _mince() -> Basin:
	var it := kitchen.thing(FIRST + MINCE) as Basin
	return it if it else kitchen.make("mince_bowl", FIRST + MINCE, Places.on_counter("mince")) as Basin


## The host looks after it. In the endless game it never runs out; on a journey a piece of beef out of the pantry goes into it, and only when it is all used up
func _refill(dt: float) -> void:
	var b := kitchen.thing(FIRST + MINCE) as Basin
	if b == null or not kitchen.host():
		return
	b.holds_what = "Minced beef" if b.mix.grams() > 35.0 else "Mince bowl, empty"
	_low = _low + dt if b.mix.grams() < (35.0 if Stock.counts else LOW) and b.holders.is_empty() and b.inside == null else 0.0
	if _low < 0.8:
		return
	_low = 0.0
	var g := FULL
	if Stock.counts:
		var store := kitchen.get_node_or_null("Pantry") as Pantry
		if store == null or store.left("meat") < 1:
			return
		store.gets("meat", -1)
	_fill(g)
	if _friends():
		_say_fill.rpc(g)


@rpc("authority", "reliable", "call_remote", 4)
func _say_fill(g: float) -> void:
	_fill(clampf(g, 0.0, FULL))


func _fill(g: float) -> void:
	var b := kitchen.thing(FIRST + MINCE) as Basin
	if b:
		b.fill_with(mince(g), 0.9)


# ---------------------------------------------------------------- balls of meat

const BALL := 110.0              # grams: so much a hand takes out of the basin
const MORE := 45.0               # and so much with every further reach
const BIG := 270.0


## A click on the meat in the basin with an empty hand: a handful of it, rolled round, and the hand takes it. Null: there is too little.
## Asked by input/jobs/kebab_knead.gd
func take_ball(b: Basin, at: Vector3) -> Item:
	var all := b.mix.grams()
	if all < 35.0:
		return null
	var g := all if all < BALL * 1.4 else BALL
	var id := kitchen.new_id()
	var p := b.to_local(at)
	p.y = b.mound.top(Vector2(p.x, p.z))
	_roll(b.id, id, p, g, kitchen.me())
	if _friends():
		_say_roll.rpc(b.id, id, p, g)
	return kitchen.thing(id)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_roll(b: int, id: int, p: Vector3, g: float) -> void:
	if p.is_finite() and p.length() < 0.3 and is_finite(g) and kitchen.thing(id) == null:
		_roll(b, id, p, clampf(g, 10.0, BIG), multiplayer.get_remote_sender_id())


func _roll(from: int, id: int, p: Vector3, g: float, who: int) -> void:
	var b := kitchen.thing(from) as Basin
	if b == null:
		return
	var m := b.take(g)
	var ball := kitchen.make("patty", id, Transform3D(Basis(Vector3.UP, id * 1.7), b.global_transform * p)) as Patty
	_mixed(ball, m)
	ball.global_position.y -= ball.high * 0.45
	ball.set_boss(who)
	ball.shelve(true)                                         # it waits there for the hand
	_balls[id] = 0.0
	Sfx.play("squish", ball.global_position, 0.6, 0.95)


## what is in it, also for those who taste it: beef, fat, onion, and the salt that was kneaded in. `came`: what of it is new
func _mixed(p: Patty, m: Mix, came := m) -> void:
	p.made_of(m)
	var all := Morsels.at(kitchen)
	if all == null:
		return
	var foods := {}
	for k: String in m.parts:
		if not k.begins_with("~"):
			foods[k] = m.parts[k]
	var tastes := all.of(p).tastes.duplicate()                 # somebody may have strewn something on it before
	for k: String in came.parts:
		if k.begins_with("~"):
			tastes[k.substr(1)] = float(tastes.get(k.substr(1), 0.0)) + float(came.parts[k])
	all.tell(p, {mix = foods, tastes = tastes})


func _wait(dt: float) -> void:
	for id: int in _balls.keys():
		var p := kitchen.thing(id)
		_balls[id] += dt
		if p == null or not p.shelved:
			_balls.erase(id)
		elif _balls[id] > 1.6:                               # the hand has gone somewhere else
			p.shelve(false)
			_balls.erase(id)


## somebody has a hand on this one, it doesn't roll away
func waits(p: Patty) -> void:
	if p and _balls.has(p.id):
		_balls[p.id] = 0.0


## can this ball take some more?
func grows(p: Item) -> bool:
	return p is Patty and p.done < 0.10 and p.grams() < BIG - 10.0


func more(p: Patty, b: Basin) -> void:
	_more(p.id, b.id)
	if _friends():
		_say_more.rpc(p.id, b.id)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_more(p: int, b: int) -> void:
	_more(p, b)


func _more(id: int, from: int) -> void:
	var p := kitchen.thing(id) as Patty
	var b := kitchen.thing(from) as Basin
	if p == null or b == null or b.mix.grams() < 1.0:
		return
	var m := p.mix
	var came := b.take(minf(MORE, BIG - p.grams()))
	m.add(came)
	p.rag = 0.0
	p.lace = 0.0
	_mixed(p, m, came)
	Sfx.play("squish", p.global_position, 0.6, 1.05)


# ---------------------------------------------------------------- buns

## A bun lies whole in its crate. Whoever takes it out has both halves in the hand, one on the other
func _buns(dt: float) -> void:
	for it: Item in kitchen.of("bun_bottom"):
		if it.shelved and not _lids.has(it.id):
			var m := MeshInstance3D.new()
			m.mesh = Foods.skin("bun_top")
			m.material_override = Foods.look("bun_top")
			m.position.y = CLOSED
			it.skin.add_child(m)
			_lids[it.id] = [m, -1.0]
	for id: int in _lids.keys():
		var it := kitchen.thing(id)
		var l: Array = _lids[id]
		if it == null:
			_lids.erase(id)
			continue
		if it.shelved:
			continue
		if l[1] < 0.0:
			l[1] = 0.0
			if it.mine():
				var lid := kitchen.new_id()
				_close(id, lid)
				if _friends():
					_say_close.rpc(id, lid)
				continue
		l[1] += dt
		if towers.all.has(id) or l[1] > 1.0:
			l[0].queue_free()
			_lids.erase(id)
	if kitchen.host() and Engine.get_process_frames() % 15 == 0:
		_lid_back()


const CLOSED := 0.0205           # so high over the lower half the upper one lies


@rpc("any_peer", "reliable", "call_remote", 6)
func _say_close(id: int, lid: int) -> void:
	_close(id, lid)


func _close(id: int, lid: int) -> void:
	var it := kitchen.thing(id)
	if it == null or it.kind != "bun_bottom" or kitchen.thing(lid):
		return
	var top := kitchen.make("bun_top", lid, it.global_transform * Transform3D(Basis(), Vector3.UP * CLOSED))
	top.set_boss(it.boss)
	towers._put_now(id, PackedInt32Array([lid]), PackedVector2Array([Vector2.ZERO]), [Basis()] as Array[Basis], true)
	if _lids.has(id):
		_lids[id][0].queue_free()
		_lids.erase(id)


## a lid that was laid back into the crate of the buns: the crate only knows lower halves
func _lid_back() -> void:
	var store := kitchen.get_node_or_null("Pantry") as Pantry
	if store == null:
		return
	for c in store.crates:
		if c.kind == "bun_bottom":
			for it in kitchen.items:
				if it is Food and it.kind == "bun_top" and it.holders.is_empty() and it.inside == null and it.cuts == 0 and it.quiet > 0.3 and c.over(it.global_position):
					kitchen.vanish(it, true)
					return


# ---------------------------------------------------------------- pressing

## It is so high now. Whoever presses it says so, many times a second; everybody works out the rest
func shape(p: Patty, high: float, rag: float, lace: float) -> void:
	p.high = high
	p.rag = rag
	p.lace = lace
	p.reshape()
	var at := lies(p)
	if at.is_empty():
		return
	var b: Tumble.Bit = at[1]
	var t: Tumble = frying().pans[at[0].id]
	var thing := (b.seat if b.rests else t.now.affine_inverse() * b.at) * b.box.affine_inverse()
	var x := p.in_pan_box()
	b.half = x[0]
	b.box = x[1]
	b.flat = p.broad * 0.94
	b.tall = p.high * 0.5
	# it stays on the iron, and inside the rim
	var c := Vector2(thing.origin.x, thing.origin.z).limit_length(maxf(0.0, t.plain + 0.004 - p.broad))
	var up := thing.basis.y.y > 0.0
	thing.origin = Vector3(c.x, t.ground(c.length()).x + (0.0 if up else p.high), c.y)
	b.hold = thing * b.box
	b.seat = b.hold
	b.glides = 0.0
	b.at = t.now * b.hold


## A friend who hasn't heard yet how flat it is by now has said where it lies: it would hang in the air. Then it is laid down again
func _hangs(p: Patty, pan: Item, b: Tumble.Bit) -> bool:
	var t: Tumble = frying().pans[pan.id]
	if t.awake or not b.rests or b.glides > 0.0:
		return false
	var at := b.seat.origin
	if at.y - p.high * 0.5 < t.ground(Vector2(at.x, at.z).length()).x + 0.004:
		return false
	return not t.bits.any(func(o: Tumble.Bit) -> bool: return o != b and Vector2(o.seat.origin.x - at.x, o.seat.origin.z - at.z).length() < p.broad + o.flat)


## iron on meat with a bang. `hard`: 0 to 1. `lost`: how much juice was pressed out of it
func smack(p: Patty, hard: float, lost := 0.0) -> void:
	_smack_now(p, hard, lost)
	if _friends():
		_say_smack.rpc(p.id, hard, lost)


@rpc("any_peer", "unreliable", "call_remote", 7)
func _say_smack(id: int, hard: float, lost: float) -> void:
	var p := kitchen.thing(id) as Patty
	if p and is_finite(hard) and is_finite(lost):
		_smack_now(p, clampf(hard, 0.0, 1.0), clampf(lost, 0.0, 0.3))


## Tells the friends how it is pressed now. Meat only ever gets flatter, so it doesn't matter which of these comes first. `at_last`: this one must arrive
func tell(p: Patty, at_last: bool) -> void:
	if not _friends():
		return
	if at_last:
		_say_last.rpc(p.id, p.high, p.rag, p.lace, p.lost)
	else:
		_say_shape.rpc(p.id, p.high, p.rag, p.lace, p.lost)


@rpc("any_peer", "unreliable", "call_remote", 7)
func _say_shape(id: int, high: float, rag: float, lace: float, lost: float) -> void:
	_hear_shape(id, high, rag, lace, lost)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_last(id: int, high: float, rag: float, lace: float, lost: float) -> void:
	_hear_shape(id, high, rag, lace, lost)


func _hear_shape(id: int, high: float, rag: float, lace: float, lost: float) -> void:
	var p := kitchen.thing(id) as Patty
	if p == null or not [high, rag, lace, lost].all(is_finite):
		return
	p.lost = maxf(p.lost, clampf(lost, 0.0, 1.0))
	shape(p, clampf(high, Patty.THIN, p.high), maxf(p.rag, clampf(rag, 0.0, 1.0)), maxf(p.lace, clampf(lace, 0.0, 0.03)))
	p.show_it()


func _smack_now(p: Patty, hard: float, lost: float) -> void:
	var at := lies(p)
	var fry := frying()
	var from := p.global_position
	Sfx.play("smash", from, clampf(0.35 + hard * 0.5, 0.0, 0.9), lerpf(1.05, 0.80, hard))
	if at.is_empty():
		Sfx.play("soft", from, 0.3 + 0.4 * hard, 0.8)
		return
	var i: Skillet = fry.irons[at[0].id]
	var hot := smoothstep(0.27, 0.66, i.heat)
	p.lost = clampf(p.lost + lost, 0.0, 1.0)
	i.juice += lost * p.grams() * 0.30
	i.greased = minf(1.0, i.greased + 0.35 * hard)
	fry._hiss[at[0].id] = Vector2(maxf(fry._hiss[at[0].id].x, hot * (0.4 + 0.6 * hard)), 1.0)
	Sfx.play("iron", from, 0.10 + 0.22 * hard, 0.75)
	if hot > 0.1:
		Sfx.play("sear", from, (0.30 + 0.60 * hard) * hot, randf_range(0.92, 1.04))
		fry.sounds.shot("spit", from, (0.15 + 0.35 * hard) * hot, randf_range(0.85, 1.0))
		_rings.append([from, 0.0, hard * hot, p.broad])
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	if soups:
		for k in int(3 + 13 * hard):
			var a := randf() * TAU
			var out := Vector3(cos(a), 0, sin(a))
			soups.drops.drop(from + out * p.broad * 0.9 + Vector3.UP * 0.008, out * randf_range(0.35, 1.1) * (0.4 + hard) + Vector3.UP * randf_range(0.25, 0.9), randf_range(0.0008, 0.0017), Color(0.80, 0.42, 0.24) if randf() < 0.5 else Color(0.93, 0.70, 0.30))
	for b: Tumble.Bit in fry.pans[at[0].id].bits:              # the rest on the iron feels it
		if b.id != p.id and not b.wet and hard > 0.3:
			if b.rests:
				fry.pans[at[0].id].wake()
			b.v.y += 0.35 * hard * randf_range(0.6, 1.0)


var _rings := []                 # [place, seconds, how strong, how wide]: steam that shoots out from under the iron
var _cloud := Wisps.new()


func _enter_tree() -> void:
	if _cloud.get_parent() == null:
		_cloud.top_level = true
		add_child(_cloud)


func _puffs(dt: float) -> void:
	var hot := []
	for k in range(_rings.size() - 1, -1, -1):
		var r: Array = _rings[k]
		r[1] += dt
		if r[1] > 1.3:
			_rings.remove_at(k)
			continue
		var s: float = r[1] / 1.3
		var far: float = r[3] + 0.07 * (1.0 - pow(1.0 - minf(1.0, s * 2.0), 3.0))
		for j in 5:
			var a := TAU * j / 5.0 + 0.4
			hot.append([(r[0] as Vector3) + Vector3(cos(a), 0.10 + s * 0.4, sin(a)) * far, 0.055 + 0.05 * s, float(r[2]) * 1.3 * smoothstep(0.0, 0.08, s) * (1.0 - s)])
	_cloud.frame(hot, dt)
