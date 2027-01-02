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
const GREEN := {mint = 14.0, thyme = 26.0}           # fresh from the forest, they are quicker
const GIVES := 1.5                                   # and a gram of them makes so many millilitres taste of nothing else
const MOST := 40.0                                   # grams of leaves that have room in the small pot
const IS_TEA := 0.08                                  # less of it in a glass, and it is called something else
const FEW := 5.0                                     # and in a glass
const STEP := 0.5
const BOILS := 98.4
const FIRST := 35000                                 # its things have fixed numbers, the same for everybody
static var coals := Places.on_counter("coals")       # where the trough of coals stands now: players may move it, see moves/on_cart.gd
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
var _known := -1
var _open := {}                                      # small pot -> how far its lid is open, and how fast that changes
var _step := 0.0
var _told := {}
var _told_leaves := {}
var _fire := Node3D.new()
var _coals := ShaderMaterial.new()
var _light := OmniLight3D.new()
var _t := 0.0
var _damp := 0.0                                     # how wet the coals are, 0 to 1
var _froth := {}                                     # small pot -> how far foam stands out from under its lid, 0 to 1
var _foam := {}                                      # small pot -> that foam
var _spits := 0.0
var _turn := 0.0
var _near := true
var _afar: Array[MultiMeshInstance3D] = []           # saucers, glasses, tea: all of the tray at once, for somebody who is far away


func _ready() -> void:
	liquids = kitchen.get_node_or_null("Liquids")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_trough()
	kitchen.went.connect(_lost)
	for p in _places():
		if kitchen.thing(p[1]) == null:
			kitchen.make(p[0], p[1], p[2])


## what belongs to it: [kind, number, place]
func _places() -> Array:
	var AT := Places.on_counter("tea").origin                # the tray
	var TROUGH := Places.on_counter("coals").origin
	var tins := Places.on_counter("leaves").origin           # the middle of the row
	var t := func(p: Vector3, turn := 0.0) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), p + Vector3.UP * 0.002)
	var out := [["tray", FIRST, t.call(AT)]]
	for i in 6:
		var a := TAU * (i + 0.5) / 6.0
		out.append(["glass", FIRST + 1 + i, t.call(AT + Vector3(cos(a) * RING, 0.0032, sin(a) * RING), 40.0 + i * 53.0)])
	var stove := t.call(TROUGH + Vector3(HOT.x, HIGH, HOT.y), 90.0) as Transform3D
	out.append(["kettle", FIRST + 10, stove])
	out.append(["quri", FIRST + 11, stove * Transform3D(Basis(), Vector3(0, SEAT, 0))])
	var gap := 0.0 if Places.other.has("leaves") else 0.045      # room for two fingers between them
	var x := tins.x - 0.196 - gap * 2.0
	for w in [["tea_tin", 0.045], ["sugar_bowl", 0.047], ["cardamom", 0.034], ["noomi", 0.040], ["cinnamon", 0.030]]:
		x += w[1]
		out.append([w[0], FIRST + 12 + out.size() - 9, t.call(Vector3(x, Kitchen.TOP, tins.z), x * 900.0)])
		x += w[1] + gap
	return out


const SEAT := 0.1375                                 # how high the small pot sits in the kettle


func _trough() -> void:
	coals = Places.on_counter("coals")
	add_child(_fire)
	_fire.global_transform = coals
	var n := Paint.part(FILE, "Trough")
	n.material_override = Paint.mat("res://tea/art/tea.png")
	n.transform = Transform3D(Basis(Vector3.UP, PI))
	_fire.add_child(n)
	_coals.shader = preload("res://liquid/coals.gdshader")
	_coals.set_shader_parameter("ash", preload("res://liquid/art/coals.png"))
	var c := Paint.part(FILE, "Coals")
	c.material_override = _coals
	c.transform = Transform3D(Basis(Vector3.UP, PI))
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fire.add_child(c)
	_light.light_color = Color("ff6a24")
	_light.omni_range = 0.34
	_light.omni_attenuation = 1.2
	_light.light_energy = 0.3
	_light.light_cull_mask = 1
	_light.position = Vector3(0, 0.055, 0)
	_fire.add_child(_light)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.name = "Body"
	ShapeMath.add_bodies([{box = Vector3(0, HIGH * 0.5, 0), half = Vector3(0.160, HIGH * 0.5, 0.096)}], body)
	_fire.add_child(body)


func counter_pieces() -> Dictionary:
	return {tea = {at = _fire.global_transform, half = Vector2(0.160, 0.096), high = HIGH, body = _fire.get_node("Body")}}


func counter_piece_at(_piece: String, to: Transform3D) -> void:
	coals = to
	_fire.global_transform = to


func _exit_tree() -> void:
	coals = Places.on_counter("coals")


func _process(dt: float) -> void:
	_t += dt
	_damp = maxf(0.0, _damp - dt / DRIES)
	_light.light_energy = (0.30 + 0.04 * sin(_t * 2.1) + 0.03 * sin(_t * 5.3 + 1.0)) * (1.0 - 0.75 * _damp)
	_coals.set_shader_parameter("damp", _damp)
	if not is_instance_valid(liquids):
		liquids = kitchen.get_node_or_null("Liquids") as Liquids
		if liquids == null:
			return
	_look_round()
	for id: int in glasses:
		glasses[id].liquids = liquids
		glasses[id].sugar = sugar.get(id, 0.0)
		var green: Array = steeps.get(id, {}).get("mint", [0.0, 0.0])
		glasses[id].mint = Vector2(green[0], float(green[1]) / maxf(green[0], 0.01))
		glasses[id].frame(dt)
	_from_afar()
	_sits_on()
	for id: int in lids:
		_boils(kitchen.thing(id), dt)
		_lid(kitchen.thing(id), dt)
	for v: Item in kitchen.of("kettle"):
		if liquids.brews.has(v.id) and liquids.brews[v.id].amount() > 100.0:
			var sings := smoothstep(88.0, 99.0, liquids.brews[v.id].heat)
			if sings > 0.0:
				Sfx.hold("kettle %d" % v.id, "kettle", v.global_position + Vector3.UP * 0.07, 0.10 + 0.45 * sings, 1.0)
	_step += dt
	if _step >= STEP:
		if kitchen.host():
			_steep(_step)
			_melt(_step)
			_tell_leaves()
		_step = 0.0


## The small pot on the kettle closes it, and goes where the kettle goes: a hand on its lid keeps it there, also while the kettle pours
func _sits_on() -> void:
	for v: Item in kitchen.of("kettle"):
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
	for it in kitchen.in_hands():
		if it == q or it.kind == "glass" or not (it.card.has("dry") or it.is_vessel()):
			continue
		var mouth: Vector3 = it.global_transform * (it.card.spout as Vector3) if it.card.has("spout") else it.global_position
		var d := mouth - q.global_position
		if d.y > 0.10 and d.y < 0.75 and Vector2(d.x, d.z).length() < (0.14 if it.card.has("spout") else 0.24) and it.global_basis.y.y < 0.97:
			goal = 1.0
	var o: Vector2 = _open.get(q.id, Vector2.ZERO)
	var was := o.x
	o = Glide.ease_to(o.x, o.y, goal, 0.16, dt)
	_open[q.id] = o
	if goal > 0.5 and was < 0.05 and o.x >= 0.05 or goal < 0.5 and was > 0.04 and o.x <= 0.04:
		Sfx.play("clay", q.global_position + Vector3.UP * 0.1, 0.22, 1.5)
	var hinge := Vector3(0.034, 0.0925, 0)                   # on the side of the handle
	lids[q.id].transform = Transform3D(Basis(), hinge) * Transform3D(Basis(Vector3.BACK, -o.x * 1.75), Vector3.ZERO) * Transform3D(Basis(), -hinge)
	var jumps := _rattle(q) * (1.0 - o.x)                    # the steam lifts it
	if jumps > 0.02:
		var beat := absf(sin(_t * 23.0)) * (0.55 + 0.45 * sin(_t * 7.3))
		lids[q.id].transform *= Transform3D(Basis(Vector3(sin(_t * 5.1), 0, cos(_t * 5.1)).normalized(), beat * jumps * 0.075), Vector3(0, beat * jumps * 0.0030, 0))
		Sfx.hold("lid %d" % q.id, "lid_dance", q.global_position + Vector3.UP * 0.09, 0.10 + 0.50 * jumps, 1.0)


func _rattle(q: Item) -> float:
	var b: Brew = liquids.brews.get(q.id)
	return smoothstep(97.6, 99.6, b.heat) * smoothstep(10.0, 60.0, b.amount()) if b else 0.0


## Over the hot end the small pot boils over: foam lifts the lid, runs down and hisses on the coals. They get damp from it, so it calms down,
## and comes again.
func _boils(q: Item, dt: float) -> void:
	if q == null or not liquids.brews.has(q.id):
		return
	var b: Brew = liquids.brews[q.id]
	var goal := 0.0
	if b.heat > 98.4 and q.holders.is_empty() and heat_under(q) > 0.15:
		goal = smoothstep(98.4, 99.4, b.heat) * smoothstep(0.25, 0.65, b.amount() / Hollow.of(q).room) * (1.0 if steeps.has(q.id) or b.parts.has("tea") else 0.62) * (1.0 - 0.8 * smoothstep(0.55, 1.0, _damp))
	var f := move_toward(float(_froth.get(q.id, 0.0)), goal, dt * (0.40 if goal > 0.0 else 0.5))
	_froth[q.id] = f
	_show_foam(q, f, b)
	if f < 0.45:
		return
	var ml := minf(OVER * (f - 0.35) * dt, b.amount())
	var colour := b.colour().lightened(0.18)
	if liquids._mine(q):
		liquids._send(q.id, -1, b.take(ml), b.heat)
	_spits += ml
	if _spits < 1.1:
		return
	_turn += 2.39996                                         # all round, never twice at the same place
	var side := Vector3(cos(_turn), 0, sin(_turn))
	liquids.drops.drop(q.global_transform * (side * 0.060 + Vector3.UP * 0.026), side * 0.05, 0.0045, colour)
	wetted(q.global_position + side * 0.065, _spits)
	_spits = 0.0


## The foam is a skin round the pot, tea/boil_over.gdshader shows as much of it as has come out
const SKIN := [[0.0945, 0.0385], [0.0920, 0.0402], [0.0880, 0.0402], [0.0850, 0.0440], [0.0770, 0.0550], [0.0630, 0.0646], [0.0480, 0.0666], [0.0330, 0.0632], [0.0190, 0.0540]]


func _show_foam(q: Item, f: float, b: Brew) -> void:
	if f <= 0.02:
		if _foam.has(q.id) and is_instance_valid(_foam[q.id]):
			_foam[q.id].visible = false
		return
	if not _foam.has(q.id) or not is_instance_valid(_foam[q.id]):
		var n := MeshInstance3D.new()
		n.mesh = _skin()
		var m := ShaderMaterial.new()
		m.shader = preload("res://tea/boil_over.gdshader")
		m.set_shader_parameter("grit", preload("res://liquid/art/grit.png"))
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.add_child(n)
		_foam[q.id] = n
	var n: MeshInstance3D = _foam[q.id]
	n.visible = true
	var m: ShaderMaterial = n.material_override
	m.set_shader_parameter("much", f)
	m.set_shader_parameter("tea", b.colour())


static func _skin() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ROUND := 39
	var far := [0.0]
	for i in range(1, SKIN.size()):
		far.append(far[i - 1] + Vector2(SKIN[i][0] - SKIN[i - 1][0], SKIN[i][1] - SKIN[i - 1][1]).length())
	for i in SKIN.size() - 1:
		for k in ROUND:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var a := TAU * (k + c.x) / ROUND
				var p: Array = SKIN[i + c.y]
				st.set_uv(Vector2(float(k + c.x) / ROUND, far[i + c.y] / far[-1]))
				st.set_normal(Vector3(cos(a), 0.5, sin(a)).normalized())
				st.add_vertex(Vector3(cos(a) * p[1], p[0], sin(a) * p[1]))
	return st.commit()


const AFAR := 3.2                                    # metres: from there on a glass is a few pixels wide

## Six glasses are eighteen pictures to draw. From afar they are drawn all at once, in three, and all of them look like the fullest one
func _from_afar() -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var some: Array[GlassLook] = []
	for id: int in glasses:
		var g: GlassLook = glasses[id]
		var far := g.item.holders.is_empty() and eye.global_position.distance_squared_to(g.item.global_position) > AFAR * AFAR and _on_tray(g.item)
		g.visible = not far
		g.item.skin.visible = not far
		if far:
			some.append(g)
	var near := eye.global_position.distance_squared_to(coals.origin) < AFAR * AFAR
	if near != _near:                                        # the shadows of the little bowls can't be seen from there either
		_near = near
		var small: Array[MeshInstance3D] = []
		for it in kitchen.items:
			if it.id >= FIRST + 12 and it.id < FIRST + 20:
				small.append(it.skin)
		for n in small:
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _afar.is_empty():
		if some.is_empty():
			return
		for what: String in ["Glass_Saucer", "Glass", "Tea"]:
			var n := MultiMeshInstance3D.new()
			n.multimesh = MultiMesh.new()
			n.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			n.multimesh.mesh = some[0].item.skin.mesh if what == "Glass_Saucer" else some[0].mesh_of(what)
			n.multimesh.instance_count = 24
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			n.custom_aabb = AABB(Vector3(-40, -2, -40), Vector3(80, 6, 80))
			add_child(n)
			_afar.append(n)
	var full: GlassLook = null
	var teas := 0
	for i in mini(some.size(), 24):
		var at := some[i].item.drawn()
		_afar[0].multimesh.set_instance_transform(i, at)
		_afar[1].multimesh.set_instance_transform(i, at)
		if some[i].has_tea():
			_afar[2].multimesh.set_instance_transform(teas, at)
			teas += 1
			if full == null or some[i].amount() > full.amount():
				full = some[i]
	var many := [mini(some.size(), 24), mini(some.size(), 24), teas]
	for i in 3:
		_afar[i].visible = many[i] > 0
		_afar[i].multimesh.visible_instance_count = many[i]
	if some:
		_afar[0].material_override = some[0].item.skin.material_override
		_afar[1].material_override = (full if full else some[0]).paint_of("Glass")
	if full:
		_afar[2].material_override = full.paint_of("Tea")


func _on_tray(it: Item) -> bool:
	for o in kitchen.items:
		if o.card.has("tray") and Vector2(o.global_position.x - it.global_position.x, o.global_position.z - it.global_position.z).length() < 0.16 and absf(o.global_position.y - it.global_position.y) < 0.05:
			return true
	return false


## what is in a glass, and the lid, sat on them and went with them
func _lost(id: int) -> void:
	glasses.erase(id)
	lids.erase(id)


## new glasses on the table, or gone ones?
func _look_round() -> void:
	if _known == kitchen.comings:
		return
	_known = kitchen.comings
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

const DRIES := 14.0                                  # seconds until wet coals glow again
const OVER := 24.0                                   # millilitres a second at the worst


## how high the coals lie there, metres above the table
func high(p: Vector3) -> float:
	var q := coals.affine_inverse() * p
	return 0.044 if absf(q.x) < 0.150 and absf(q.z) < 0.086 else 0.0


## something wet fell there: onto the coals?
func wetted(at: Vector3, ml: float) -> bool:
	if high(at) == 0.0 or at.y > coals.origin.y + 0.4:
		return false
	_damp = minf(1.0, _damp + ml / 55.0)
	liquids._sizzle(Vector3(at.x, coals.origin.y + 0.05, at.z), 0.25 + 0.75 * _damp)
	return true


## how hot it is under a vessel, 0 to 1
func heat_under(v: Item) -> float:
	var p := coals.affine_inverse() * v.global_position
	if p.y > HIGH - 0.01 and p.y < HIGH + 0.03 and absf(p.x) < 0.17 and absf(p.z) < 0.09:
		var mild := smoothstep(0.03, -0.06, p.x)
		if mild > 0.5 and is_instance_valid(liquids) and liquids.brews.has(v.id) and liquids.brews[v.id].heat > 95.0:
			return 0.0                                       # there are few coals at this end: it keeps hot and never boils
		return lerpf(0.62, 0.42, mild) * (1.0 - 0.7 * _damp)
	if v.kind == "quri" and is_instance_valid(liquids) and v.holders.is_empty():      # on the kettle it gets as warm as the steam, and never boils
		for k in kitchen.items:
			if k.kind == "kettle" and _on_kettle(v, k) and liquids.brews.has(k.id) and liquids.brews.has(v.id):
				return 0.30 if liquids.brews[v.id].heat < liquids.brews[k.id].heat - 5.0 else 0.0
	return 0.0


## it stands on the bars, not half beside them; and the small pot on the kettle
func seat(v: Item, at: Vector3) -> Vector3:
	var q := coals.affine_inverse() * at
	if v.kind in ["kettle", "quri"] and absf(q.x) < 0.22 and absf(q.z) < 0.16 and at.y > Kitchen.TOP + 0.02:
		var spot := HOT if v.kind == "kettle" or q.x > 0.0 else MILD
		return coals * Vector3(spot.x, HIGH + 0.001, spot.y)
	return at


# ---------------------------------------------------------------- the leaves

## what falls out of somebody's tin or bowl, see strew/strew.gd
func strewn(on: Item, what: String, grams: float, _place: Vector3) -> bool:
	if on.kind == "glass" and what in ["sugar", "mint"]:
		pass
	elif not (on.is_vessel() and Hollow.of(on) and on.kind != "glass" and not on.has_meta("shut") and (what == "tea_leaves" or on.card.has("spout") and (what in ["cardamom", "dried_lime", "cinnamon"] or GREEN.has(what)))):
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
	var most := FEW if glasses.has(id) else MOST
	if l[0] > most:                                          # the spent ones make room
		var out := minf(float(l[0]) - most, float(l[1]))
		l[0] = minf(float(l[0]) - out, most)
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
		if liquids.water_at(v.global_position) > v.global_position.y + 0.02 or glasses.has(id) and v.global_basis.y.y < -0.2:      # rinsed in the stream, or tipped out
			steeps.erase(id)
			continue
		if b.amount() < 5.0:
			continue
		var hot := smoothstep(45.0, 91.0, b.heat) * (1.0 + 0.8 * smoothstep(95.0, 100.0, b.heat))
		for what: String in steeps[id]:
			var l: Array = steeps[id][what]
			var more: float = (float(l[0]) - float(l[1])) * (1.0 - exp(-dt * hot / (DRAWS if what == "tea_leaves" else GREEN.get(what, SPICE))))
			if more <= 0.0:
				continue
			if what == "tea_leaves":
				var ml := minf(more * ML, float(b.parts.get("water", 0.0)))
				liquids.turn(v, "water", "tea", ml)
				l[1] = float(l[1]) + ml / ML
			elif GREEN.has(what):                                # it stays a part of the tea of its own: who drinks it can tell what it is
				liquids.turn(v, "water" if float(b.parts.get("water", 0.0)) > float(b.parts.get("tea", 0.0)) else "tea", what, more * GIVES)
				l[1] = float(l[1]) + more
			else:
				l[1] = float(l[1]) + more
				_season(v, Flavour.of(what, more).merged({what: more}))      # and that it was this, for whoever has asked for it: "~cardamom" has no taste of its own
		var leaves: Array = steeps[id].get("tea_leaves", [0.0, 0.0])
		if leaves[0] > 0.0 and leaves[1] > leaves[0] * 0.75:
			var harsh := lerpf(1.0 / 900.0, 1.0 / 45.0, smoothstep(96.0, 99.6, b.heat)) * smoothstep(70.0, 90.0, b.heat)
			liquids.turn(v, "tea", "stewed", float(b.parts.get("tea", 0.0)) * (1.0 - exp(-dt * harsh)))


## leaves in a glass float where everybody sees them. What is in a pot nobody sees
func _tell_leaves() -> void:
	if not kitchen.linked() or multiplayer.get_peers().is_empty():
		return
	var news := {}
	for id: int in glasses:
		var now: Array = steeps.get(id, {}).get("mint", [0.0, 0.0])
		var was: Array = _told_leaves.get(id, [0.0, 0.0])
		if absf(now[0] - was[0]) > 0.15 or absf(now[1] - was[1]) > 0.15 * maxf(now[0], 1.0) or now[0] == 0.0 and was[0] > 0.0:
			news[id] = [snappedf(now[0], 0.01), snappedf(now[1], 0.01)]
	if news:
		_told_leaves.merge(news, true)
		_hear_leaves.rpc(news)


@rpc("authority", "reliable", "call_remote", 5)
func _hear_leaves(news: Dictionary) -> void:
	for id: int in news:
		if news[id][0] > 0.0:
			steeps[id] = {mint = news[id]}
		else:
			steeps.erase(id)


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
			for id: int in news:
				if news[id] > 0.0:
					_told[id] = news[id]
				else:
					_told.erase(id)


@rpc("authority", "reliable", "call_remote", 5)
func _hear_sugar(news: Dictionary) -> void:
	for id: int in news:
		if news[id] > 0.0:
			sugar[id] = news[id]
		else:
			sugar.erase(id)


## for a friend who comes later, and for the next evening at the same cart
func pack() -> Dictionary:
	return {sugar = sugar.duplicate(), steeps = steeps.duplicate(true)}


func unpack(w: Dictionary) -> void:
	sugar = w.get("sugar", {}).duplicate()
	steeps = w.get("steeps", {}).duplicate(true)


## everything back to the start; only the host is asked
func tidy() -> void:
	_damp = 0.0
	_froth.clear()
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
	var is_one := tea > b.amount() * IS_TEA or GREEN.keys().any(func(k: String) -> bool: return float(b.parts.get(k, 0.0)) > 2.0) or b.melted.keys().any(func(k: String) -> bool: return k.trim_prefix("~") not in Flavour.ALL and Larder.has(k.trim_prefix("~")))      # or something drew in the pot: a dried lime, cardamom
	var other := b.amount() - tea - float(b.parts.get("water", 0.0))
	for green: String in GREEN:
		other -= float(b.parts.get(green, 0.0))
	var all := b
	if sugar.has(thing.id):                                  # who drinks it stirs it first
		all = Brew.new(b.everything(), b.heat)
		for t: String in Flavour.of("sugar", sugar[thing.id]):
			if Flavour.of("sugar", sugar[thing.id])[t] > 0.0:
				all.add({"~" + t: Flavour.of("sugar", sugar[thing.id])[t]}, b.heat)
	if not is_one:                                           # lemon water, ayran, soup: what it is follows from what is in it, see OneDish
		return {brew = all}
	return {what = "tea", how = "coals", brew = all, strength = tea / b.amount(), harsh = float(b.parts.get("stewed", 0.0)) / maxf(tea, 0.01),
		foam = glasses[thing.id].foam if glasses.has(thing.id) else 0.0, strange = maxf(other, 0.0) / b.amount(), full = b.amount() / Hollow.of(thing).room}
