class_name Burgers
extends Node3D
## Smash burgers: the wide iron plate over half of the manqal, the smashing iron, and what one hears and sees when a ball of meat is pressed
## flat. Frying does the frying, on the plate as in any pan; here is only what is new. A piece of the kitchen, see core/plugs.gd

const FIRST := 36100             # numbers nobody else gives away: the manqal's end below them
const OVER := Vector3(-0.190, Manqal.RIM + 0.0085, 0.0)      # where the plate lies, seen from the middle of the manqal: over four of its eight places

enum { PLATE, SMASHER }

var kitchen: Kitchen
var plate: Item
var towers := Towers.new()
var _last := {}                  # number of a patty -> when we last told how it is pressed


func _ready() -> void:
	towers.kitchen = kitchen
	towers.name = "Towers"
	add_child(towers)
	_bring.call_deferred()                                    # the manqal comes after us


func _bring() -> void:
	var m := manqal()
	if m == null:
		return
	plate = kitchen.make("iron_plate", FIRST + PLATE, m.global_transform * Transform3D(Basis(), OVER))
	plate.shelve(true)
	kitchen.make("smasher", FIRST + SMASHER, plate.global_transform * Transform3D(Basis(Vector3.UP, 0.7), Vector3(-0.098, 0.0056, 0.098)))      # it waits at the edge of the plate, where one sees it


func manqal() -> Manqal:
	return kitchen.get_node_or_null("Manqal") as Manqal


func frying() -> Frying:
	return kitchen.get_node_or_null("Frying") as Frying


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


## the pan a patty lies in and its place there: [Item, Tumble.Bit], or []
func lies(p: Item) -> Array:
	var fry := frying()
	if fry == null or p.inside == null or not fry.pans.has(p.inside.id):
		return []
	var b: Tumble.Bit = fry.pans[p.inside.id].find(p.id)
	return [p.inside, b] if b else []


func _process(dt: float) -> void:
	for it in kitchen.items:
		if it is Patty:
			var at := lies(it)
			it.fries(smoothstep(0.35, 0.7, frying().irons[at[0].id].heat) if at and (at[1].air < 0.05 or at[1].rests) else 0.0, dt)
	_melting(dt)
	_puffs(dt)


# ---------------------------------------------------------------- cheese

const MELTS := ["cheese_block"]
var melts := {}                  # number of a slice -> Melt


## a slice that lies on something hot goes soft
func _melting(dt: float) -> void:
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
			# what it hangs over
			var foot := t.foot if j < 0 else Vector2(t.layers[j].half.x, t.layers[j].half.z)
			var at := Vector2.ZERO if j < 0 else t.layers[j].at
			m.on = minf(foot.x, foot.y) * 1.04
			var c := m.transform.basis.inverse() * (l.turn.transposed() * Vector3(at.x - l.at.x, 0, at.y - l.at.y))
			m.off = Vector2(c.x, c.z)
			m.drop = (under as Patty).high if under is Patty else 0.02
			m.drop += 0.012 if j >= 0 and l.y > 0.03 else 0.0
			m.show_it()
	for id: int in melts.keys():
		var o := kitchen.thing(id) as Food
		if o == null or o.cuts != melts[id].cuts:
			if o:
				melts[id].queue_free()
				o.skin.visible = true
			melts.erase(id)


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
	var x := p.box()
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
	b.at = t.now * b.hold


## iron on meat with a bang. `hard`: 0 to 1. `lost`: how much juice was pressed out of it
func smack(p: Patty, hard: float, lost := 0.0) -> void:
	_smack_now(p, hard, lost)


func _smack_now(p: Patty, hard: float, lost: float) -> void:
	var at := lies(p)
	var fry := frying()
	var from := p.global_position
	Sfx.play("squish", from, clampf(0.35 + hard * 0.5, 0.0, 0.9), lerpf(1.0, 0.72, hard))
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
		fry.sounds.shot("spit", from, (0.25 + 0.45 * hard) * hot, randf_range(0.85, 1.0))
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
var _cloud := Steam.new()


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
