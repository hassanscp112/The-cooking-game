class_name Steaming
## Over boiling water it is as hot as the water and never hotter, so nothing browns there and nothing dries out. Whatever stands or lies over an open pot
## gets that: dumplings in a basket on its rim, a fish on a plate that stands in it, a bowl of beaten egg. With something on top like a lid it is twice
## as quick. Nobody has to say that this is a steamer: the place alone does it.

const HIGH := 0.24               # so far over the rim it is still hot
const HOT := 96.0                # degrees
const OPEN := 0.85               # how well it cooks, where boiling soup is 1. And with a lid on top
const SHUT := 1.35
const WATER := 60.0              # millilitres of something that can boil away
const SWELLS := 44.0             # seconds, until dry grains are soft over it
const LID := 0.07                # as wide as this something has to be to keep the steam in


## how hard each of these pots steams: [[vessel, where its opening is, how wide, from how high, strength], ...]
static func pots(soups: Liquids) -> Array:
	var out := []
	for v in soups._vessels:
		if not is_instance_valid(v) or not soups.brews.has(v.id) or v.card.get("dips", false) or v.global_basis.y.y < 0.9:
			continue
		var b: Brew = soups.brews[v.id]
		if b.heat < 80.0 or b.liquid() - b.parts.get("oil", 0.0) - b.parts.get("dihn", 0.0) < WATER:
			continue
		var h := Hollow.of(v)
		var s := smoothstep(84.0, 98.0, b.heat) * (0.25 + 0.75 * soups.boils(v))
		if s > 0.05:
			var top := v.global_position.y + h.floor_at(0.0)      # what lies in the water itself is afloat there, and no business of this
			out.append([v, v.global_position, h.brim.x + 0.02, top, s, v.global_position.y + h.brim.y])
	return out


## does this place stand in the steam of that pot?
static func reaches(pot: Array, p: Vector3) -> bool:
	return p.y > pot[3] - 0.01 and p.y < pot[5] + HIGH and Vector2(p.x - pot[1].x, p.z - pot[1].z).length() < pot[2]


## how well it steams there, 0 to 1
static func at(pot: Array, p: Vector3, covers: Array[Item]) -> float:
	for c in covers:
		var q := c.global_position
		if q.y > p.y - 0.01 and q.y < pot[5] + HIGH + 0.10 and Vector2(q.x - pot[1].x, q.z - pot[1].z).length() < pot[2] * 0.6:
			return SHUT * pot[4]
	return OPEN * pot[4] * (1.0 - 0.5 * smoothstep(pot[5] + HIGH * 0.5, pot[5] + HIGH, p.y))


static func step(all: Morsels, soups: Liquids, dt: float) -> void:
	var some := pots(soups)
	if some.is_empty():
		return
	var covers: Array[Item] = []
	var foods: Array[Item] = []
	for it in all.kitchen.items:
		if not is_instance_valid(it):
			continue
		var p := it.global_position
		var near := false
		for w: Array in some:
			var dx: float = p.x - w[1].x
			var dz: float = p.z - w[1].z
			if dx * dx + dz * dz < w[2] * w[2] and p.y > w[3] - 0.05:
				near = true
				break
		if not near:
			continue
		if it.card.get("food", false) or it is Dough:
			foods.append(it)
		elif covers_up(it):
			covers.append(it)
	for it in foods:
		var o := Morsels._body(it)
		if o.afloat or it is Animal or it is Catch or o.inside and o.inside.card.has("pool"):
			continue
		for w in some:
			if o != w[0] and reaches(w, o.global_position):
				if it is Dough:
					if all.kitchen.host() and it.holders.is_empty() and it.linear_velocity.length() < 0.05:
						(all.kitchen.get_node("Bakery/Turnovers") as Turnovers).let_in.call_deferred(it)
				else:
					_cook(all, it, at(w, o.global_position, covers), dt)
				break
	_grains(all, soups, some, covers, dt)
	for v in soups._vessels:                                     # what stands in a bowl over it gets hot, and gently
		if is_instance_valid(v) and soups.brews.has(v.id) and not v.card.has("pool") and soups.brews[v.id].amount() > 1.0:
			var mid := v.global_position + Vector3.UP * Hollow.of(v).brim.y * 0.6      # it may well stand in the water
			for w in some:
				if v != w[0] and reaches(w, mid):
					var b: Brew = soups.brews[v.id]
					b.heat = maxf(b.heat, move_toward(b.heat, HOT - 3.0, dt * at(w, mid, covers) * 3.0 * clampf(400.0 / maxf(b.amount(), 100.0), 0.5, 3.0)))
					break


## couscous, sticky rice: what lies loose in a basket gets hot, and swells with the steam alone. How done it is then says grains/cooking.gd
static func _grains(all: Morsels, soups: Liquids, some: Array, covers: Array[Item], dt: float) -> void:
	var loose := Grains.at(all.kitchen)
	if loose == null:
		return
	for id: int in loose.lots:
		var v := all.kitchen.thing(id)
		var l: Lot = loose.lots[id]
		if v == null or l.empty() or soups.brews.has(id) and soups.brews[id].amount() > GrainCooking.DRY:
			continue
		var mid := v.global_position + Vector3.UP * 0.02
		for w in some:
			if v != w[0] and reaches(w, mid):
				var strong := at(w, mid, covers)
				l.heat = maxf(l.heat, lerpf(l.heat, HOT, 1.0 - exp(-dt * strong / 7.0)))
				if l.heat > 80.0:
					l.drunk = maxf(l.drunk, minf(l.drunk + l.thirst() * dt * strong / SWELLS, l.thirst()))
				break


## it lies over the food like a lid: a lid, or a plate or a bowl upside down. Another basket on top does it as well
static func covers_up(it: Item) -> bool:
	if not it.holders.is_empty():
		return false
	if "lid" in it.kind:
		return true
	return it.card.solid[0].has("wall") and float(it.card.solid[0].wall[-1][0]) > LID and it.global_basis.y.y < -0.7


static func _cook(all: Morsels, it: Item, strong: float, dt: float) -> void:
	var m := all._own(it)
	var was := m.done
	m.done = Larder.cook(it.kind, m.done, all.thickness(it), strong, dt)
	if m.how in ["", "none"] or m.how == "pot" and was < 0.3:      # what was fried stays fried
		m.how = "steam"
	m.gave = maxf(m.gave, float(Larder.line(it.kind).gives) * clampf(m.done, 0.0, 1.0) * 0.25)      # it keeps nearly all of its taste
	all._ages(it, m, strong, dt)
	m.dry = maxf(0.0, m.dry - dt / 90.0)
	m.set_heat(lerpf(m.heat(all.now), HOT, 1.0 - exp(-dt * strong / 7.0)), all.now)
	all._look(it, m, Morsels.SLOW)
