class_name Falafels
extends Node
## The falafel maker at work: it takes a heap out of the mix, lets one after the other go, and what doesn't hold falls apart in hot oil.
## The mix itself belongs to the mortar (Mortars.mix_of and take). Without that part in the game there is nothing to scoop.

const CRUMBS := 7
const SOAKS := 1.3               # seconds in hot oil before a bad one falls apart

var kitchen: Kitchen
var fry: Frying
var _wait := {}                  # number of one that won't hold -> seconds in the oil
var _rng := RandomNumberGenerator.new()


func _mortars() -> Node:
	return kitchen.get_node_or_null("Mortars")


## what lies in this vessel, if one can make falafel of it
func mix_in(v: Item) -> Dictionary:
	var m := _mortars()
	if m == null or v == null or not m.has_method("mix_of"):
		return {}
	var w: Dictionary = m.mix_of(v)
	return w if w and float(w.get("grams", 0.0)) > 6.0 else {}


## how high the mix stands there, in the world
func top(v: Item, off: Vector3) -> float:
	var m := _mortars()
	var bed: Object = m.bed(v) if m and m.has_method("bed") else null
	if bed == null:
		return v.global_position.y + 0.03
	var q := v.global_basis.inverse() * off
	return v.global_position.y + bed.top_at(q.x, q.z)


## one more falafel comes into the cup. False: there is nothing left, or it is full
func load_up(it: Mould, v: Item, off: Vector3, first: bool) -> bool:
	if it.count >= Mould.FULL or mix_in(v).is_empty():
		return false
	var q := v.global_basis.inverse() * off
	var what: Dictionary = _mortars().take(v, Falafel.GRAMS, Vector2(q.x, q.z))
	if what.is_empty() or float(what.grams) < 6.0:
		return false
	var w := {mix = what.mix, colour = what.colour, holds = what.holds, fine = what.fine}
	it.heap_up(w, 1)
	fry.sounds.shot("squish", it.global_position, 0.5 if first else 0.35, _rng.randf_range(0.92, 1.1))
	if fry._others():
		_hear_load.rpc(it.id, w)
	return true


static func fits(w: Dictionary) -> bool:
	return w.get("mix") is Dictionary and w.mix.size() < 30 and w.get("colour") is Color and w.get("holds") is float and w.get("fine") is float \
			and w.mix.values().all(func(x: Variant) -> bool: return x is float and is_finite(x) and x >= 0.0)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_load(id: int, w: Dictionary) -> void:
	var it := kitchen.thing(id) as Mould
	if it and fits(w):
		it.heap_up(w, 1)
		fry.sounds.shot("squish", it.global_position, 0.4)


## the thumb pushes, and one falls out here
func let_go(it: Mould, place: Vector3) -> void:
	if it.count <= 0:
		return
	var id := kitchen.new_id()
	var yaw := _rng.randf() * TAU
	_let_go(it, id, place, yaw, kitchen.me())
	if fry._others():
		_hear_go.rpc(it.id, id, place, yaw)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_go(mould: int, id: int, place: Vector3, yaw: float) -> void:
	var it := kitchen.thing(mould) as Mould
	if it and it.count > 0 and place.is_finite() and is_finite(yaw) and kitchen.thing(id) == null:
		it.thumb = 1.0
		_let_go(it, id, place, yaw, multiplayer.get_remote_sender_id())


func _let_go(it: Mould, id: int, place: Vector3, yaw: float, who: int) -> void:
	var here := Transform3D(Basis(Vector3.UP, yaw), place)
	var o: Food
	var w := _other(it)
	if w:                                                    # it shapes any mix: without chickpeas that isn't a falafel, see dough/clump.gd
		o = Clumps.at(kitchen).put_down(id, here, w, who) as Food
	else:
		o = kitchen.make(Falafel.KIND, id, here) as Falafel
		o.set_boss(who)
		(o as Falafel).made_of(it.mix, Falafel.GRAMS)
	it.count -= 1
	o.reset_physics_interpolation()
	if who == kitchen.me():
		o.fly(Vector3.DOWN * 0.35, Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)))
	fry.sounds.shot("press", place, 0.45, _rng.randf_range(0.95, 1.08))


## what is in the cup for Clumps, if it is anything else than falafel, or {}
func _other(it: Mould) -> Dictionary:
	var all := 0.0
	for k: String in it.mix.mix:
		all += float(it.mix.mix[k]) if k != "salt" else 0.0
	if Clumps.at(kitchen) == null or float(it.mix.mix.get("chickpeas", 0.0)) > all * 0.3 or float(it.mix.holds) < Falafel.LIKES:
		return {}
	return Clumps.at(kitchen).of_mix(it.mix.mix, Falafel.GRAMS, it.mix.fine)


# ---------------------------------------------------------------- in the oil

## Whoever has the pan says when a bad one falls apart
func look_after(pan: Item, i: Skillet, dt: float) -> void:
	for b in i.t.bits:
		var o := kitchen.thing(b.id) as Falafel
		if o == null:
			continue
		var s: Skillet.Sear = fry.sears.get(b.id)
		if s:
			b.light = lerpf(0.86, 1.22, smoothstep(0.08, 0.55, s.done))      # it sinks, and comes up when its water has gone
		if o.holds < Falafel.LIKES and pan.mine() and i.fat() > 3.0 and i.heat > 0.36 and not (s and s.average() > 0.3):
			_wait[b.id] = float(_wait.get(b.id, 0.0)) + dt * (1.5 - o.holds * 2.0)
			if _wait[b.id] > SOAKS:
				_wait.erase(b.id)
				_crumble(pan, b, o)
				return


func _crumble(pan: Item, b: Tumble.Bit, o: Falafel) -> void:
	var ids := PackedInt32Array()
	var places := PackedVector2Array()
	var c := fry.i_at(pan, b)
	var n := clampi(roundi(CRUMBS * o.volume() / 25e-6), 2, CRUMBS)
	for k in n:
		ids.append(kitchen.new_id() if ids.is_empty() else fry._after(ids[-1]))
		places.append(c + Vector2.from_angle(k * 2.4 + _rng.randf()) * 0.028 * sqrt((k + 0.5) / n))
	_fall_apart(pan.id, o.id, ids, places, kitchen.me())
	if fry._others():
		_hear_apart.rpc(pan.id, o.id, ids, places)
	kitchen.vanish(o)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_apart(pan: int, id: int, ids: PackedInt32Array, places: PackedVector2Array) -> void:
	if fry.pans.has(pan) and kitchen.thing(id) is Falafel and ids.size() == places.size() and ids.size() <= CRUMBS and Array(places).all(func(p: Vector2) -> bool: return p.is_finite()):
		_fall_apart(pan, id, ids, places, multiplayer.get_remote_sender_id())


func _fall_apart(pan_id: int, id: int, ids: PackedInt32Array, places: PackedVector2Array, who: int) -> void:
	var o := kitchen.thing(id) as Falafel
	var t: Tumble = fry.pans[pan_id]
	var was: Skillet.Sear = fry.sears.get(id, fry._raw)
	t.drop(id)
	o.afloat = false
	o.skin.visible = false
	for k in ids.size():
		if kitchen.thing(ids[k]):
			continue
		var at := t.now * Transform3D(Basis.from_euler(Vector3(k * 2.0, k * 1.7, 0)), Vector3(places[k].x, t.ground(places[k].length()).x + 0.008, places[k].y))
		var c := kitchen.make("falafel_crumb", ids[k], at) as FalafelCrumb
		c.set_boss(who)
		c.made_of(o, o.mass * 1000.0 / ids.size())
		c.reset_physics_interpolation()
		fry._take_in(kitchen.thing(pan_id), c, t.speed + Vector3.UP * 0.12, Vector3.ZERO)
		var s: Skillet.Sear = fry.sears[c.id]
		s.done = was.done
		s.brown = was.brown.duplicate()
		fry._show(c.id, s)
	fry.sounds.shot("spit", kitchen.thing(pan_id).global_position, 0.5)
