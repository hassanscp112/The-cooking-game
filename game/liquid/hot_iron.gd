class_name HotIron
extends RefCounted
## A pot without soup over the fire: what lies in it fries (Morsels works out how brown it gets), and here is what one sees and hears of it.
## Then water goes in: it hisses, a cloud goes up, it boils at once, and all that got brown is in the soup.

const FRIES := 0.24              # so hot, and it begins to sizzle
const BURST := 2.6               # seconds the first wild boiling lasts
const FOND := 0.075              # millilitres of glaze that a gram of nicely browned food leaves
const SOOT := 0.012              # and of black from a burnt one

var l: Liquids
var _hot := {}                   # vessel id -> how hot its bottom was a moment ago
var _wet := {}                   # and how much there was in it that is not oil
var _burst := {}                 # seconds left
var _foods := {}                 # vessel id -> [how much lies there 0..1, how much of that still sizzles, how much is black, grams that are brown, grams that are black]
var _warm := []                  # those whose bottom is hot, looked up now and then
var _look := 0.0
var _rng := RandomNumberGenerator.new()


func _init(of: Liquids) -> void:
	l = of


static func dry_part(b: Brew) -> float:
	return b.amount() - float(b.parts.get("oil", 0.0)) - float(b.parts.get("dihn", 0.0))


## how wildly it boils right after somebody poured something in, 0..1
func wild(v: Item) -> float:
	return smoothstep(0.0, 1.4, _burst.get(v.id, 0.0))


## food in hot oil makes it bubble, oil alone lies still
func in_oil(v: Item) -> float:
	var f: Array = _foods.get(v.id, [])
	return 0.0 if f.is_empty() else clampf(f[0] * (0.35 + 0.65 * f[1]) * smoothstep(FRIES, 0.6, _hot.get(v.id, 0.0)), 0.0, 1.0)


func forget(id: int) -> void:
	for m: Dictionary in [_hot, _wet, _burst, _foods]:
		m.erase(id)


func clear() -> void:
	for m: Dictionary in [_hot, _wet, _burst, _foods]:
		m.clear()


func frame(dt: float, hot: Array) -> void:
	var all := Morsels.at(l.kitchen)
	if all == null:
		return
	_look -= dt
	var again := _look <= 0.0
	if again:
		_look = 0.25
		_warm.clear()
	for one: Variant in l._vessels if again else _warm.duplicate():
		var v: Item = one if is_instance_valid(one) else null
		if v == null or not l.brews.has(v.id) or v.card.has("pool") or v.card.has("dips"):
			continue
		var was: float = _hot.get(v.id, 0.0)
		var iron := all.iron_of(v)
		if iron <= 0.0 and was <= 0.0 and not _burst.has(v.id):
			continue
		if again:
			_warm.append(v)
		var b: Brew = l.brews[v.id]
		var wet := dry_part(b)
		var had: float = _wet.get(v.id, wet)
		_wet[v.id] = wet
		_hot[v.id] = iron
		var at := v.global_transform * Vector3(0, Hollow.of(v).bottom + 0.01, 0)
		var wide: float = Hollow.of(v).wall[0][0]
		if was > 0.32 and wet > had + 1.5:
			if wet > Morsels.THIN and had <= Morsels.THIN:
				_quench(v, b, was, at)
			else:
				l._sizzle(at, clampf((wet - had) / 12.0, 0.1, 0.7))
		if _burst.has(v.id):
			_burst[v.id] -= dt
			if _burst[v.id] <= 0.0:
				_burst.erase(v.id)
			else:
				hot.append([at + Vector3.UP * 0.04, wide * 1.6, 3.6 * wild(v)])
				hot.append([at + Vector3.UP * 0.12, wide * 1.2, 2.8 * wild(v)])
		if wet > Morsels.THIN or iron < FRIES:
			_foods.erase(v.id)
			continue
		if l.kitchen.host() and wet > 0.05:                  # a few drops of water are gone at once
			for k in ["water", "broth"]:
				l.turn(v, k, "", dt * 14.0 * iron)
		if again:
			_foods[v.id] = _look_in(v, all)
		if _foods.has(v.id) and _foods[v.id][0] > 0.0:
			_fries(v, b, _foods[v.id], smoothstep(FRIES, 0.6, iron), at, wide, dt, hot)


func _look_in(v: Item, all: Morsels) -> Array:
	var grams := 0.0
	var fresh := 0.0
	var black := 0.0
	var brown := 0.0
	var things: Array[Item] = l.kitchen.riders(v)
	for id in l.bits.of_things(v.id):
		if l.kitchen.thing(id):
			things.append(l.kitchen.thing(id))
	for o in things:
		if not o.card.get("food", false):
			continue
		var m := all.of(o)
		var g := all.grams(o)
		grams += g
		fresh += g * (1.0 - smoothstep(0.35, 0.95, m.brown))
		black += g * smoothstep(Browning.DARK, Browning.COAL, m.brown)
		brown += g * smoothstep(0.15, 0.6, m.brown) * (1.0 - smoothstep(0.9, 1.1, m.brown))
	return [smoothstep(0.0, 160.0, grams), fresh / maxf(grams, 0.01), black / maxf(grams, 0.01), brown, black]


func _fries(v: Item, b: Brew, f: Array, heat: float, at: Vector3, wide: float, dt: float, hot: Array) -> void:
	var oil := smoothstep(2.0, 20.0, b.amount())
	var loud: float = heat * (0.35 + 0.65 * f[0]) * (0.25 + 0.75 * f[1])
	l.sounds.keep("fry", v.id, at, loud * lerpf(0.55, 0.9, oil), 0.94 + 0.08 * oil)
	hot.append([at, wide, 0.55 * loud])
	if f[2] > 0.05:
		l._smoke.append([at, wide * 0.8, clampf(f[2] * 1.4, 0.0, 1.0) * heat, 6, 1.0])
	if _rng.randf() < dt * loud * (2.0 + 9.0 * oil):         # it spits
		var a := _rng.randf() * TAU
		l.drops.drop(at + Vector3(cos(a), 0.4, sin(a)) * wide * 0.6 * _rng.randf(), Vector3(_rng.randfn(0, 0.07), _rng.randf_range(0.45, 0.95), _rng.randfn(0, 0.07)),
				_rng.randf_range(0.0013, 0.0024), Color(0.93, 0.76, 0.32))


## the big moment: water into a hot pot full of brown onions
func _quench(v: Item, b: Brew, iron: float, at: Vector3) -> void:
	_burst[v.id] = BURST * smoothstep(0.25, 0.7, iron)
	Sfx.play("hiss", at, 0.7 + 0.5 * iron, 0.85)
	var c := l._looks(v)
	for i in 9:
		var a := _rng.randf() * TAU
		l.drops.drop(at + Vector3(cos(a), 1.5, sin(a)) * 0.03, Vector3(cos(a) * _rng.randf_range(0.05, 0.22), _rng.randf_range(0.7, 1.35), sin(a) * _rng.randf_range(0.05, 0.22)), _rng.randf_range(0.0022, 0.0045), c)
	if not l.kitchen.host():
		return
	b.heat = maxf(b.heat, lerpf(b.heat, 100.0, clampf(iron * 250.0 / maxf(b.amount(), 1.0), 0.0, 0.9)))
	var f := _look_in(v, Morsels.at(l.kitchen))
	var gives := {}
	if f[3] > 0.0:
		gives.glaze = f[3] * FOND
	if f[4] > 0.0:
		gives.burnt = f[4] * SOOT
	if gives:
		l.fill(v, gives, b.heat)
