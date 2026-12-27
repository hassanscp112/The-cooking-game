class_name Loaves
extends Node
## Shaped dough in the heat, of the oven or any other fire: it rises, gets a crust, and once it is firm it is a Loaf that the knife goes through.
## A child of the Bakery. Everyone works out the baking alike; now and then the host says how it really is, and he says when it has become bread.

const BEAT := 0.2                # seconds between two sums about baking
const SAYS := 4.0                # and until friends hear what the host knows

var bakery: Bakery
var kitchen: Kitchen
var _beat := 0.0
var _tell := {}                  # number -> seconds since friends heard of it
var _hot := {}                   # number -> [place, how wide, how hot, how wet, how much of it burns], for steam and smoke
var _lit := {}                   # what the oven's fire shines on
var _white := Wisps.new()
var _smoke := Wisps.new()


func set_up(in_bakery: Bakery) -> void:
	bakery = in_bakery
	kitchen = bakery.kitchen
	name = "Loaves"
	add_child(_white)
	var s: ShaderMaterial = _smoke.material_override
	s.shader = preload("res://pan/smoke.gdshader")
	s.set_shader_parameter("lamp", Color(0.50, 0.53, 0.58))
	add_child(_smoke)


func _process(dt: float) -> void:
	_beat += dt
	if _beat >= BEAT:
		_bake(_beat)
		_beat = 0.0
	_vapour(dt)
	_firelight()


## bread in the oven glows like everything else in there
func _firelight() -> void:
	var o := kitchen.get_node_or_null("Oven") as Oven
	if o == null:
		return
	for kind: String in ["shaped_dough", Loaf.KIND]:
		for it in kitchen.of(kind):
			var burns := o.glow_at(it.global_position + Vector3.UP * 0.02) if it.is_visible_in_tree() else 0.0
			if burns > 0.0 or _lit.has(it.id):
				var m: ShaderMaterial = (it as Loaf)._paint if it is Loaf else (it as ShapedDough)._mat
				m.set_shader_parameter("burns", burns)
				m.set_shader_parameter("blaze", o.room.to_global(Oven.BLAZE))
				if burns > 0.0:
					_lit[it.id] = true
				else:
					_lit.erase(it.id)


## honey, sugar and milk make a crust brown sooner
static func sweet(mix: Dictionary) -> float:
	return clampf((float(mix.get("sugar", 0.0)) + float(mix.get("honey", 0.0)) + 0.3 * float(mix.get("date_syrup", 0.0))) / maxf(float(mix.get("flour", 0.0)), 1.0) * 6.0, 0.0, 1.0)


func _steam_at(p: Vector3) -> float:
	var o := kitchen.get_node_or_null("Oven")
	return o.steam() if o and o.has_method("steam") and o.inside(p) else 0.0


func _bake(dt: float) -> void:
	_hot.clear()
	var firm: ShapedDough = null
	for it in kitchen.of("shaped_dough"):
		var s := it as ShapedDough
		if s.wound > 0.0 or s.worked:
			continue
		if s.bake(dt, sweet(s.mix), _steam_at(s.global_position)):
			_after(s, s.baking, s.form, s.mix, dt)
		if firm == null and s.baking.heart >= Crusting.FIRM and s.holders.is_empty() and s.inside == null and s.carrier == null:
			firm = s                                         # one at a time, so that a phone never stops for it
	for it in kitchen.of(Loaf.KIND):
		var l := it as Loaf
		if l.inside and Frying.fries(l.inside):              # there the pan sees to it
			continue
		if l.bake(dt, sweet(l.made.mix), _steam_at(l.global_position)):
			_after(l, l.baking, l.build, l.made.mix, dt)
	if firm and kitchen.host():
		become(firm)
	elif kitchen.host():
		_lumps()


## A lump that nobody has rolled lies in the oven just as it is: it becomes a flat round bread
func _lumps() -> void:
	var o := kitchen.get_node_or_null("Oven") as Oven
	if o == null or o.hot < 0.05:
		return
	for it in kitchen.of("dough"):
		var d := it as Dough
		if d.shelved and d.holders.is_empty() and d.inside == null and d.carrier == null and o.inside(d.global_position) and d.bend.is_empty() and not _is_pizza(d):
			var s := bakery.sticks.shape(d, Vector2(1, 0))
			bakery.sticks.say(s, true)
			s.work(false)
			return


func _is_pizza(d: Dough) -> bool:
	var p := kitchen.get_node_or_null("Pizzas")
	return Pizza.fits(d) or p != null and p.all.has(d.id)


func _after(it: Item, b: Crusting, f: LoafForm, mix: Dictionary, dt: float) -> void:
	var sum: Vector2 = (it as Loaf).sum_up() if it is Loaf else b.sum_up()
	var wet := 0.0
	for x in b.wet:
		wet += x / b.wet.size()
	_hot[it.id] = [it.drawn() * it.shapes_middle(), clampf(f.long * 0.35, 0.03, 0.09), b.hot, wet, sum.y]
	if not kitchen.host():
		return
	_knows(it, b, sum, mix)
	_tell[it.id] = float(_tell.get(it.id, 0.0)) + dt
	if _tell[it.id] > SAYS:
		_tell[it.id] = 0.0
		if bakery._friends():
			_hear_baked.rpc(it.id, b.pack())


func _knows(it: Item, b: Crusting, sum: Vector2, mix: Dictionary) -> void:
	Morsels.at(kitchen).tell(it, {done = minf(b.heart / Crusting.DONE, 1.0), brown = sum.x, black = sum.y, dry = smoothstep(1.10, Crusting.MOST, b.heart), how = "oven", heat = lerpf(60.0, 170.0, b.hot), mix = Dough.known(mix)})


@rpc("authority", "reliable", "call_remote", 4)
func _hear_baked(id: int, what: Array) -> void:
	var it := kitchen.thing(id)
	if it is ShapedDough and it.baking.unpack(what):
		it.show_baking()
		it.fit()
	elif it is Loaf and it.baking.unpack(what):
		it.baking.show(it._paint)


# ---------------------------------------------------------------- it is bread now

## Firm all through, it won't change its shape any more. The host sees it, and says so
func become(s: ShapedDough) -> void:
	var id := kitchen.new_id()
	var what := s.for_loaf()
	if bakery._friends():
		_say_loaf.rpc(s.id, id, s.global_transform, what, s.baking.pack())
	_say_loaf(s.id, id, s.global_transform, what, s.baking.pack())
	_knows(kitchen.thing(id), s.baking, s.baking.sum_up(), s.mix)


@rpc("authority", "reliable", "call_remote", 4)
func _say_loaf(dough: int, id: int, at: Transform3D, what: Dictionary, baked: Array) -> void:
	var s := kitchen.thing(dough) as ShapedDough
	if s == null or kitchen.thing(id) or not at.is_finite() or not Loaf.good(what):
		return
	var l := _make(id, at, what, baked)
	l.shelve(s.shelved)
	l.set_boss(s.boss)
	kitchen.remove_item(dough)                               # it lies in the very same place, nobody sees one become the other


func _make(id: int, at: Transform3D, what: Dictionary, baked: Array) -> Loaf:
	Loaf.grown[id] = what
	var l := kitchen.make(Loaf.KIND, id, at) as Loaf
	l.baking.unpack(baked)
	l.baking.show(l._paint)
	return l


## one that is baked already, for tests and pictures: `much` 1 is just done, `brown` as in Browning
func ready_made(at: Vector3, grams: float, long: float, puff: float, much := 1.0, brown := 0.5, degrees := 0.0, how := {}) -> Item:
	var s := bakery.sticks.rope(at, grams, long, degrees)
	s.puff = puff
	s.sat = 1.0
	for k: String in how:
		s.set(k, how[k])
	s.long = maxf(long, s.ball())
	s.baking.heart = much * Crusting.DONE
	s.baking.skin = minf(1.0, much * 1.6)
	s.baking.rise = smoothstep(0.02, 0.50, s.baking.heart)
	s.baking.wet.fill(maxf(0.0, 0.7 - much))
	for i in s.baking.brown.size():
		s.baking.brown[i] = brown * (1.0 + 0.16 * sin(i * 1.7) + (0.12 if i % 8 == 2 else -0.15 if i % 8 in [0, 4] else 0.0))
	s.look()
	s.fit()
	if s.baking.heart < Crusting.FIRM:
		return s
	var id := kitchen.new_id()
	var l := _make(id, s.global_transform, s.for_loaf(), s.baking.pack())
	_knows(l, s.baking, s.baking.sum_up(), s.mix)
	kitchen.remove_item(s.id)
	return l


func _vapour(dt: float) -> void:
	var white := []
	var blue := []
	for id: int in _hot:
		var h: Array = _hot[id]
		white.append([h[0] + Vector3.UP * 0.02, h[1], smoothstep(0.15, 0.6, h[2]) * (0.12 + 0.9 * h[3]) * 0.5, 3])
		if h[4] > 0.05:
			blue.append([h[0], h[1], smoothstep(0.03, 0.4, h[4]), 4])
	var all := Morsels.at(kitchen)
	for it in kitchen.of(Loaf.KIND):                         # and for a while after it came out
		if not _hot.has(it.id) and white.size() < 8:
			var warm := all.of(it).heat(all.now)
			if warm > 62.0 and (it as Loaf).mass > 0.03:
				white.append([it.drawn() * (it as Loaf).heart() + Vector3.UP * 0.03, 0.04, smoothstep(62.0, 120.0, warm) * 0.35, 2])
	_white.frame(white, dt)
	_smoke.frame(blue, dt)


# ---------------------------------------------------------------- when it is eaten

## what is in it, for whoever judges it, see cooking/dish.gd
func eats(l: Loaf) -> Dictionary:
	var all := Morsels.at(kitchen)
	return {what = "bread", how = "oven", bites = [all.of(l).bite("flatbread", l.grams(), 0.01, all.now)]} if all else {}


## what the tests of several players compare
func told() -> Dictionary:
	var out := {}
	for it in kitchen.items:
		if it is Loaf:
			var sum: Vector2 = it.sum_up()
			out["loaf %d" % it.id] = [snappedf(it.mass, 0.001), snappedf(it.lump.volume * 1e6, 0.1), snappedf(it.baking.heart, 0.02), snappedf(sum.x, 0.02), snappedf(it.global_position.x, 0.01), snappedf(it.global_position.z, 0.01)]
		elif it is ShapedDough and not it.baking.raw():
			out["raw %d" % it.id] = [snappedf(it.baking.heart, 0.02), snappedf(it.baking.rise, 0.02), it.slits.size()]
	return out
