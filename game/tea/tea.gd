class_name Tea
extends Node3D
## The tea corner at the end of the cart: a small iron trough of coals, on it the kettle of boiling water and on that the small pot
## in which the tea steeps, and a copper tray of waisted glasses.
##
## Kettle, pot and glasses are vessels like all the others, what is in them belongs to the Liquids. This looks after the coals,
## the steeping, and how it all looks.

const ML := 30.0                                     # so much water a gram of leaves makes as strong as tea can be
const DRAWS := 37.0                                  # seconds: after that two thirds of it are out of the leaves
const SPICE := 55.0
const MOST := 40.0                                   # grams of leaves that have room in the small pot
const STEP := 0.5
const BOILS := 98.4
const FIRST := 35000                                 # its things have fixed numbers, the same for everybody
const AT := Vector3(-1.52, Kitchen.TOP, 0.075)       # the tray
const COALS := Vector3(-1.52, Kitchen.TOP, -0.29)    # the trough
const HOT := Vector2(0.087, 0.0)                    # its hot end, under the kettle; seen from its middle
const MILD := Vector2(-0.084, 0.0)                   # and the gentle end on your side, where only the small pot has room
const HIGH := 0.0665                                 # top of its bars
const RING := 0.106
const FILE := "res://tea/art/tea.glb"

var kitchen: Kitchen
var liquids: Liquids
var lids := {}                                       # small pot's item id -> its lid
var glasses := {}                                    # item id -> GlassLook
var steeps := {}                                     # vessel -> {tea_leaves = [grams, how many of them have given everything], cardamom = ...}
var sugar := {}                                      # glass -> grams that lie on its bottom, not melted yet
var _known := Vector2i(-1, -1)
var _open := {}                                      # small pot -> how far its lid is open, and how fast that changes
var _step := 0.0
var _told := {}
var _coals := ShaderMaterial.new()
var _light := OmniLight3D.new()
var _t := 0.0


func _ready() -> void:
	liquids = kitchen.get_node_or_null("Liquids")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_trough()
	for p in _places():
		if kitchen.thing(p[1]) == null:
			kitchen.make(p[0], p[1], p[2])


## what belongs to it: [kind, number, place]
func _places() -> Array:
	var t := func(p: Vector3, turn := 0.0) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), p + Vector3.UP * 0.002)
	var out := [["tray", FIRST, t.call(AT)]]
	for i in 6:
		var a := TAU * (i + 0.5) / 6.0
		out.append(["glass", FIRST + 1 + i, t.call(AT + Vector3(cos(a) * RING, 0.0032, sin(a) * RING), 40.0 + i * 53.0)])
	var stove := t.call(COALS + Vector3(HOT.x, HIGH, HOT.y), 90.0) as Transform3D
	out.append(["kettle", FIRST + 10, stove])
	out.append(["quri", FIRST + 11, stove * Transform3D(Basis(), Vector3(0, SEAT, 0))])
	var x := -1.665
	for w in [["tea_tin", 0.045], ["sugar_bowl", 0.047], ["cardamom", 0.034], ["noomi", 0.040], ["cinnamon", 0.030]]:
		x += w[1]
		out.append([w[0], FIRST + 12 + out.size() - 9, t.call(Vector3(x, Kitchen.TOP, -0.475), x * 900.0)])
		x += w[1]
	return out


const SEAT := 0.1375                                 # how high the small pot sits in the kettle


func _trough() -> void:
	var n := Paint.part(FILE, "Trough")
	n.material_override = Paint.mat("res://tea/art/tea.png")
	n.transform = Transform3D(Basis(Vector3.UP, PI), COALS)
	add_child(n)
	_coals.shader = preload("res://liquid/coals.gdshader")
	_coals.set_shader_parameter("ash", preload("res://liquid/art/coals.png"))
	var c := Paint.part(FILE, "Coals")
	c.material_override = _coals
	c.transform = Transform3D(Basis(Vector3.UP, PI), COALS)
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(c)
	_light.light_color = Color("ff6a24")
	_light.omni_range = 0.34
	_light.omni_attenuation = 1.2
	_light.light_energy = 0.3
	_light.light_cull_mask = 1
	_light.position = COALS + Vector3(0, 0.055, 0)
	add_child(_light)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = COALS
	ShapeMath.add_bodies([{box = Vector3(0, HIGH * 0.5, 0), half = Vector3(0.160, HIGH * 0.5, 0.096)}], body)
	add_child(body)


func _process(dt: float) -> void:
	_t += dt
	_light.light_energy = 0.30 + 0.04 * sin(_t * 2.1) + 0.03 * sin(_t * 5.3 + 1.0)
	if not is_instance_valid(liquids):
		liquids = kitchen.get_node_or_null("Liquids") as Liquids
		if liquids == null:
			return
	_look_round()
	for id: int in glasses:
		glasses[id].liquids = liquids
		glasses[id].sugar = sugar.get(id, 0.0)
		glasses[id].frame(dt)
	_sits_on()
	for id: int in lids:
		_lid(kitchen.thing(id), dt)
	_step += dt
	if _step >= STEP:
		if kitchen.host():
			_steep(_step)
			_melt(_step)
		_step = 0.0


## The small pot on the kettle closes it, and goes where the kettle goes: a hand on its lid keeps it there, also while the kettle pours
func _sits_on() -> void:
	for v in kitchen.items:
		if v.kind != "kettle":
			continue
		var on: Item = null
		for id: int in lids:
			var q := kitchen.thing(id)
			if q and q.holders.is_empty() and _on_kettle(q, v):
				on = q
		if on and not v.has_meta("shut"):
			v.set_meta("shut", true)
		elif on == null and v.has_meta("shut"):
			v.remove_meta("shut")
		if v.holders:
			v.piled = on != null
		if on and v.holders:
			liquids.calm(on, 0.3)


func _on_kettle(q: Item, v: Item) -> bool:
	var p := v.global_transform.affine_inverse() * q.global_position
	return Vector2(p.x, p.z).length() < 0.03 and p.y > 0.12 and p.y < 0.17


## the lid opens by itself when somebody brings leaves or water over it
func _lid(q: Item, dt: float) -> void:
	if q == null:
		return
	var goal := 0.0
	for it in kitchen.items:
		if it.holders.is_empty() or it == q or it.kind == "glass" or not (it.card.has("dry") or it.is_vessel()):
			continue
		var mouth: Vector3 = it.global_transform * (it.card.spout as Vector3) if it.card.has("spout") else it.global_position
		var d := mouth - q.global_position
		if d.y > 0.10 and d.y < 0.75 and Vector2(d.x, d.z).length() < (0.14 if it.card.has("spout") else 0.24) and it.global_basis.y.y < 0.97:
			goal = 1.0
	var o: Vector2 = _open.get(q.id, Vector2.ZERO)
	o = Glide.ease_to(o.x, o.y, goal, 0.16, dt)
	_open[q.id] = o
	var hinge := Vector3(0.034, 0.0925, 0)                   # on the side of the handle
	lids[q.id].transform = Transform3D(Basis(), hinge) * Transform3D(Basis(Vector3.BACK, -o.x * 1.75), Vector3.ZERO) * Transform3D(Basis(), -hinge)


## new glasses on the table, or gone ones?
func _look_round() -> void:
	var now := Vector2i(kitchen.items.size(), kitchen.items[-1].id if kitchen.items else -1)
	if _known == now:
		return
	_known = now
	for id: int in glasses.keys():
		if kitchen.thing(id) == null:
			glasses.erase(id)
	for it in kitchen.items:
		if it.kind == "quri" and not lids.has(it.id):
			var l := Paint.part(FILE, "Quri_Lid")
			l.material_override = it.skin.material_override
			l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			it.add_child(l)
			lids[it.id] = l
		if it.kind == "glass" and not glasses.has(it.id):
			var g := GlassLook.new()
			g.item = it
			g.liquids = liquids
			it.add_child(g)
			glasses[it.id] = g


# ---------------------------------------------------------------- the coals

## how hot it is under a vessel, 0 to 1
func heat_under(v: Item) -> float:
	var p := v.global_position - COALS
	if p.y > HIGH - 0.01 and p.y < HIGH + 0.03 and absf(p.x) < 0.17 and absf(p.z) < 0.09:
		var mild := smoothstep(0.03, -0.06, p.x)
		if mild > 0.5 and is_instance_valid(liquids) and liquids.brews.has(v.id) and liquids.brews[v.id].heat > 95.0:
			return 0.0                                       # there are few coals at this end: it keeps hot and never boils
		return lerpf(0.62, 0.42, mild)
	if v.kind == "quri" and is_instance_valid(liquids) and v.holders.is_empty():      # on the kettle it gets as warm as the steam, and never boils
		for k in kitchen.items:
			if k.kind == "kettle" and _on_kettle(v, k) and liquids.brews.has(k.id) and liquids.brews.has(v.id):
				return 0.30 if liquids.brews[v.id].heat < liquids.brews[k.id].heat - 5.0 else 0.0
	return 0.0


## it stands on the bars, not half beside them; and the small pot on the kettle
func seat(v: Item, at: Vector3) -> Vector3:
	if v.kind in ["kettle", "quri"] and absf(at.x - COALS.x) < 0.22 and absf(at.z - COALS.z) < 0.16 and at.y > Kitchen.TOP + 0.02:
		var spot := HOT if v.kind == "kettle" or at.x > COALS.x else MILD
		return COALS + Vector3(spot.x, HIGH + 0.001, spot.y)
	return at


# ---------------------------------------------------------------- the leaves

## what falls out of somebody's tin or bowl, see strew/strew.gd
func strewn(on: Item, what: String, grams: float, _place: Vector3) -> bool:
	if on.kind == "glass" and what == "sugar":
		pass
	elif not (on.is_vessel() and Hollow.of(on) and on.kind != "glass" and not on.has_meta("shut") and (what == "tea_leaves" or on.card.has("spout") and what in ["cardamom", "dried_lime", "cinnamon"])):
		return false
	if grams > 0.0:
		if kitchen.host():
			_take(on.id, what, grams)
		elif kitchen.linked():
			_please_take.rpc_id(1, on.id, what, grams)
	return true


@rpc("any_peer", "reliable", "call_remote", 5)
func _please_take(id: int, what: String, grams: float) -> void:
	var on := kitchen.thing(id)
	if on and kitchen.host() and is_finite(grams) and grams > 0.0 and grams < 50.0 and kitchen.cooks.has(multiplayer.get_remote_sender_id()) and strewn(on, what, 0.0, Vector3.ZERO):
		_take(id, what, grams)


func _take(id: int, what: String, grams: float) -> void:
	if what == "sugar":
		sugar[id] = minf(float(sugar.get(id, 0.0)) + grams, 40.0)
		return
	var in_there: Dictionary = steeps.get_or_add(id, {})
	var l: Array = in_there.get_or_add(what, [0.0, 0.0])
	l[0] = float(l[0]) + grams
	if l[0] > MOST:                                          # the spent ones make room
		var out := minf(float(l[0]) - MOST, float(l[1]))
		l[0] = minf(float(l[0]) - out, MOST)
		l[1] = float(l[1]) - out


## Hot water draws the tea out of the leaves, slowly, and the hotter the faster. When they have given nearly everything, tea that stays on the
## fire gets dark and harsh: over many minutes on the kettle, in one minute when it boils.
func _steep(dt: float) -> void:
	for id: int in steeps.keys():
		var v := kitchen.thing(id)
		if v == null or not liquids.brews.has(id):
			steeps.erase(id)
			continue
		var b: Brew = liquids.brews[id]
		if liquids.water_at(v.global_position) > v.global_position.y + 0.02:      # rinsed in the stream
			steeps.erase(id)
			continue
		if b.amount() < 5.0:
			continue
		var hot := smoothstep(45.0, 91.0, b.heat) * (1.0 + 0.8 * smoothstep(95.0, 100.0, b.heat))
		for what: String in steeps[id]:
			var l: Array = steeps[id][what]
			var more: float = (float(l[0]) - float(l[1])) * (1.0 - exp(-dt * hot / (DRAWS if what == "tea_leaves" else SPICE)))
			if more <= 0.0:
				continue
			if what == "tea_leaves":
				var ml := minf(more * ML, float(b.parts.get("water", 0.0)))
				liquids.turn(v, "water", "tea", ml)
				l[1] = float(l[1]) + ml / ML
			else:
				l[1] = float(l[1]) + more
				_season(v, Flavour.of(what, more))
		var leaves: Array = steeps[id].get("tea_leaves", [0.0, 0.0])
		if leaves[0] > 0.0 and leaves[1] > leaves[0] * 0.75:
			var harsh := lerpf(1.0 / 900.0, 1.0 / 45.0, smoothstep(96.0, 99.6, b.heat)) * smoothstep(70.0, 90.0, b.heat)
			liquids.turn(v, "tea", "stewed", float(b.parts.get("tea", 0.0)) * (1.0 - exp(-dt * harsh)))


func _season(v: Item, tastes: Dictionary) -> void:
	var out := {}
	for t: String in tastes:
		if tastes[t] > 0.0:
			out["~" + t] = tastes[t]
	liquids.season(v, out)


## sugar melts in hot tea: at once under a stream, slowly by itself
func _melt(dt: float) -> void:
	for id: int in sugar.keys():
		var v := kitchen.thing(id)
		if v == null:
			sugar.erase(id)
			continue
		if v.global_basis.y.y < -0.2:                        # turned over: it falls out
			sugar.erase(id)
			continue
		var b: Brew = liquids.brews.get(id)
		if b == null or b.amount() < 3.0 or not glasses.has(id):
			continue
		var g: GlassLook = glasses[id]
		var quick := lerpf(1.0 / 26.0, 1.0 / 1.8, clampf(g.churn + absf(g.spin) * 0.25, 0.0, 1.0)) * smoothstep(5.0, 85.0, b.heat)
		var gone: float = minf(sugar[id], sugar[id] * (1.0 - exp(-dt * quick)) + 0.02 * dt)
		sugar[id] = float(sugar[id]) - gone
		if sugar[id] < 0.05:
			sugar.erase(id)
		_season(v, Flavour.of("sugar", gone))
	# the others only have to see it
	if kitchen.linked() and multiplayer.get_peers():
		var news := {}
		for id: int in sugar:
			if absf(float(sugar[id]) - float(_told.get(id, 0.0))) > 0.25:
				news[id] = snappedf(sugar[id], 0.01)
		for id: int in _told:
			if not sugar.has(id):
				news[id] = 0.0
		if news:
			_hear_sugar.rpc(news)
			_told = sugar.duplicate()


@rpc("authority", "reliable", "call_remote", 5)
func _hear_sugar(news: Dictionary) -> void:
	for id: int in news:
		if news[id] > 0.0:
			sugar[id] = news[id]
		else:
			sugar.erase(id)


func pack() -> Dictionary:
	return {sugar = sugar.duplicate()}


func unpack(w: Dictionary) -> void:
	sugar = w.get("sugar", {}).duplicate()


## everything back to the start; only the host is asked
func tidy() -> void:
	steeps.clear()
	sugar.clear()


# ---------------------------------------------------------------- what a guest gets, see cooking/dish.gd

func eats(thing: Item) -> Dictionary:
	if thing.kind != "glass":
		return {}
	var b: Brew = liquids.brews.get(thing.id) if is_instance_valid(liquids) else null
	if b == null or b.amount() < 5.0:
		return {}
	var tea := float(b.parts.get("tea", 0.0)) + float(b.parts.get("stewed", 0.0))
	var other := b.amount() - tea - float(b.parts.get("water", 0.0))
	var all := b
	if sugar.has(thing.id):                                  # who drinks it stirs it first
		all = Brew.new(b.everything(), b.heat)
		for t: String in Flavour.of("sugar", sugar[thing.id]):
			if Flavour.of("sugar", sugar[thing.id])[t] > 0.0:
				all.add({"~" + t: Flavour.of("sugar", sugar[thing.id])[t]}, b.heat)
	return {what = "tea", how = "coals", brew = all, strength = tea / b.amount(), harsh = float(b.parts.get("stewed", 0.0)) / maxf(tea, 0.01),
		foam = glasses[thing.id].foam if glasses.has(thing.id) else 0.0, strange = maxf(other, 0.0) / b.amount(), full = b.amount() / Hollow.of(thing).room}
