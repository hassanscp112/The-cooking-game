class_name PanMix
## Falafel mix for the tests of the pan: one that is already crushed, in the mixing bowl of the mortar's table, which stands on the counter then.


## what one handful of it is, see Mortars.mix_of
static func handful(g: float, holds := 0.9) -> Dictionary:
	return {mix = {chickpeas = g * 0.70, onion = g * 0.12, parsley = g * 0.12, garlic = g * 0.03, salt = g * 0.012}, grams = g, salt = g * 0.012, done = {chickpeas = 0.0}, tastes = {}, fine = 0.7, wet = 0.3,
		colour = Color(0.60, 0.63, 0.35), holds = holds}


## the bowl with so many grams in it, in the place of the empty bowl next to the pan
static func bowl(k: Kitchen, grams: float) -> Item:
	var mo := k.get_node("Mortars") as Mortars
	var b: Item = k.items.filter(func(o: Item) -> bool: return o.kind == "mixing_bowl")[0]
	for o in k.items.duplicate():
		if o.kind == "bowl" and o.global_position.z < -0.5:
			b.global_transform = Transform3D(Basis(), Vector3(o.global_position.x, Kitchen.TOP + 0.002, o.global_position.z))
			k.vanish(o)
			break
	b.set_boss(k.me())
	b.reset_physics_interpolation()
	var m := mo.bed(b)
	m.wipe()
	m.fine = {chickpea_raw = grams * 0.76, garlic = grams * 0.04, leaf = grams * 0.18, cumin = grams * 0.01, salt = grams * 0.01}
	m.mill = 0.8
	for i in 12:
		m.lay(cos(i * 2.4) * 0.012 * sqrt(i), sin(i * 2.4) * 0.012 * sqrt(i), grams * 1.1 / 12.0, Color(0.60, 0.63, 0.35))
	return b
