class_name Grill
extends Node3D
## The barbecue on its three legs: coals, a grate, and at the cook's right hand a shelf with the turner, the sauce, the spices and two boards. Frying does
## the cooking on the grate, as in any pan, and grate.gd knows what bars over coals do. Here is what belongs to the place: the fire under the
## dripping fat, smoke, and where everything lies. A piece of the kitchen, see core/plugs.gd.
##
## Zero is on the ground under the middle of the bowl, you work from -Z.

const FILE := "res://grill/grill.glb"
const FIRST := 36150             # numbers nobody else gives away, see "Numbers" in the README
const SITS := Vector3(0, GrillFire.HIGH, 0)
## on the shelf: where, and how turned
static var PLACES_ON := {
	bbq_pot = Transform3D(Basis(Vector3.UP, 0.6), Vector3(-0.440, GrillFire.SHELF_HIGH, 0.155)),
	rub_bowl = Transform3D(Basis(Vector3.UP, 2.2), Vector3(-0.405, GrillFire.SHELF_HIGH, -0.085)),
	herb_brush = Transform3D(Basis(Vector3.UP, 0.08), Vector3(-0.545, GrillFire.SHELF_HIGH + 0.027, -0.020)),
	grill_turner = Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(-0.430, GrillFire.SHELF_HIGH, -0.200)),
	serving_board = Transform3D(Basis(Vector3.UP, PI - 0.15), Vector3(-0.735, GrillFire.SHELF_HIGH, 0.085)),
}
const LAMP := Vector3(-0.752, 1.118, 0.206)                 # the flame in the lantern over the shelf, the same numbers are in tools/art/grill.py
const NEAR := Vector2(0.38, 0.32)                            # so near one bends over what lies on the grate, and so much lower, see peeks()
const ORDER := ["grate", "grill_turner", "bbq_pot", "rub_bowl", "herb_brush", "serving_board", "serving_board"]

var kitchen: Kitchen
var fire := GrillFire.new()
var glaze := Glaze.new()
var grate: Item
var _flame := MeshInstance3D.new()
var _lamp := OmniLight3D.new()
var _smoke := 0.0
var _hiss := 0.0                 # millilitres that came down since the last hiss
var _next := 1.0

static var _stuff: ShaderMaterial
static var _powders := {}


static func stuff() -> ShaderMaterial:
	if _stuff == null:
		_stuff = _scan(["iron", "wood", "burned"])
	return _stuff


static func powder(c: Color) -> ShaderMaterial:
	if not _powders.has(c):
		var m := _scan(["pale", "pale", "pale"])
		m.set_shader_parameter("tint", c.lerp(Color(0.34, 0.20, 0.10), 0.45) * 1.9)
		_powders[c] = m
	return _powders[c]


static func _scan(tiles: Array) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/scan.gdshader")
	for i in 3:
		m.set_shader_parameter("tile_" + "abc"[i], load("res://assets/scans/%s.png" % tiles[i]))
	return m


func _ready() -> void:
	transform = Places.at("grill")
	fire.name = "Fire"
	add_child(fire)
	glaze.name = "Glaze"
	glaze.kitchen = kitchen
	add_child(glaze)
	_light_lamp()
	var boards := 0
	for i in ORDER.size():
		var k: String = ORDER[i]
		var at: Transform3D = Transform3D(Basis(), SITS) if k == "grate" else PLACES_ON[k]
		if k == "serving_board":
			at.origin.y += 0.0200 * boards
			at.basis = Basis(Vector3.UP, 0.22 * boards) * at.basis
			boards += 1
		var it := kitchen.make(k, FIRST + i, global_transform * at)
		if k == "grate":
			grate = it
			grate.shelve(true)
	for x: float in [0.0, -0.62]:
		var p := to_global(Vector3(x, 0, 0))
		kitchen.blocks.append(Vector3(p.x, p.z, 0.36))
	for n in kitchen.get_parent().get_children():
		if n is Clearing and n.night:
			n.night.lit(stuff())
			for c: Color in _powders:
				n.night.lit(_powders[c])


func _light_lamp() -> void:
	var body := Paint.part(FILE, "Lamp")
	body.material_override = stuff()
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(body)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_flame.mesh = q
	var s := ShaderMaterial.new()
	s.shader = preload("res://look/flame.gdshader")
	s.set_shader_parameter("grit", preload("res://assets/scans/stone.png"))
	s.set_shader_parameter("dots", Vector2(9, 13))
	_flame.material_override = s
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame.transform = Transform3D(Basis.from_scale(Vector3(0.030, 0.052, 0.030)), LAMP)
	add_child(_flame)
	_lamp.light_color = Stations.COLOUR
	_lamp.omni_range = 2.6
	_lamp.omni_attenuation = 1.0
	_lamp.position = LAMP + Vector3(0.06, 0.03, -0.08)
	_burn()
	add_child(_lamp)


## it is lit at dusk, a little before the cart's, as at every station
func _burn() -> void:
	var on := Night.lamp(0, Day.hour - (Stations.AFTER if Day.hour < 12.0 else -Stations.BEFORE))
	_flame.visible = on > 0.02
	_lamp.visible = _flame.visible
	var t := Time.get_ticks_msec() * 0.001
	_lamp.light_energy = 0.95 * on * (0.94 + 0.05 * sin(t * 6.7 + 1.0) + 0.03 * sin(t * 12.1))


## Who stands at it and looks at what lies on the bars bends over it: one wants to see the sizzle (see input/flat_hands.gd). Not with something
## large in the hands, that needs the room
func peeks(c: Cook, hit: Dictionary, already: bool) -> Dictionary:
	var p := to_local(hit.position)
	var me := to_local(Vector3(c.place.x, 0, c.place.y))
	var more := 0.04 if already else 0.0
	if Vector2(p.x, p.z).length() > 0.27 + more or absf(p.y - GrillFire.HIGH) > 0.10 + more or Vector2(me.x, me.z).length() > 1.05 + more * 4.0:
		return {}
	if c.hands.any(func(h: Hand) -> bool: return h.held != null and (h.held.is_vessel() and not h.held.card.has("dry") or h.held.card.has("tray") and not h.held.card.has("flips"))):
		return {}
	return {at = to_global(Vector3(0, GrillFire.HIGH, 0)), near = NEAR.x, low = NEAR.y}


## put down about here, the grate goes back onto its bowl and the tools onto their shelf
func seat(it: Item, at: Vector3) -> Vector3:
	if it == grate:
		var goal := to_global(SITS)
		return goal if Vector2(at.x - goal.x, at.z - goal.z).length() < 0.30 else at
	return at


# ---------------------------------------------------------------- what the others ask, see PARTS in core/kitchen.gd

func heat_at(place: Vector3, facing := Vector3.ZERO) -> float:
	return fire.at(place, facing)


func heat_under(v: Item) -> float:
	return smoothstep(0.3, 0.8, fire.at(v.global_position + Vector3.UP * 0.01))


func frying() -> Frying:
	return kitchen.get_node_or_null("Frying") as Frying


func iron() -> Grate:
	var f := frying()
	return f.irons.get(grate.id) as Grate if f and grate and is_instance_valid(grate) else null


# ---------------------------------------------------------------- the friends

const TELL := 1.1                # seconds: then the host tells how brown one of the things on the grate is, place by place
var _tell := 0.0
var _told := 0


## the lines of the bars stay on what they burnt into, wherever that went since
func pack() -> Dictionary:
	var bars := {}
	for it in kitchen.items:
		if it is Food and (it as Food).barred:
			bars[it.id] = (it as Food).barred.duplicate(true)
	return {bars = bars, glaze = glaze.pack()}


func unpack(w: Dictionary) -> void:
	for id: Variant in w.get("bars", {}):
		var o := kitchen.thing(id) as Food if id is int else null
		_take_lines(o, w.bars[id])
	glaze.unpack(w.get("glaze", {}))


## and whoever burns them on goes on with these
func _take_lines(o: Food, all: Variant) -> void:
	if o and all is Array and all.size() <= 2 and all.all(func(m: Variant) -> bool: return m is Array and m.size() == 2 and m[0] is Vector4 and m[1] is Vector4 and m[0].is_finite() and m[1].is_finite()):
		o.barred = all.duplicate(true)
		o._show_bars()
		var g := iron()
		if g and g.marks.has(o.id):
			g.marks[o.id] = o.bars()


func _tell_crusts(g: Grate, dt: float) -> void:
	_tell += dt
	if _tell < TELL or not kitchen.host() or not kitchen.linked() or multiplayer.get_peers().is_empty():
		return
	_tell = 0.0
	if g.t.bits.is_empty():
		return
	_told = (_told + 1) % g.t.bits.size()
	var id: int = g.t.bits[_told].id
	var o := kitchen.thing(id) as Food
	var l := o as Limb
	var s: Skillet.Sear = frying().sears.get(id)
	if l and l.crust.touched:
		_say_crust.rpc(id, l.crust.pack(), l.seared, l.barred)
	elif l == null and s:
		_say_sides.rpc(id, s.brown, s.wet, o.barred if o else [])


@rpc("authority", "unreliable_ordered", "call_remote", 5)
func _say_crust(id: int, b: PackedByteArray, faces: PackedFloat32Array, lines: Array) -> void:
	var l := kitchen.thing(id) as Limb
	if l and Array(faces).all(func(x: float) -> bool: return is_finite(x)):
		l.crust.unpack(b)
		l.take_seared(faces)
		_take_lines(l, lines)


## everybody works it out alike, but who came in the middle of it, or whose machine stood still for a moment, is behind for ever
@rpc("authority", "unreliable_ordered", "call_remote", 5)
func _say_sides(id: int, brown: PackedFloat32Array, wet: PackedFloat32Array, lines: Array) -> void:
	var s: Skillet.Sear = frying().sears.get(id)
	if s and brown.size() == 6 and wet.size() == 6 and Array(brown + wet).all(func(x: float) -> bool: return is_finite(x)):
		s.brown = brown
		s.wet = wet
		_take_lines(kitchen.thing(id) as Food, lines)


# ---------------------------------------------------------------- every frame

var _stood := Transform3D()


func _process(dt: float) -> void:
	var g := iron()
	if g and not _stood.is_equal_approx(global_transform):   # somebody carries the whole place along: what lies on the grate rides with it
		_stood = global_transform
		frying().carried(grate)
	if g:
		_drips(g, dt)
		_tell_crusts(g, dt)
	fire.frame(dt)
	_burn()


## what came down between the bars: juice hisses, fat flames up, and what fell burns
func _drips(g: Grate, dt: float) -> void:
	var smoky := 0.0
	for id: int in g.licks:
		var b := g.t.find(id)
		if b and g.licks[id] > 0.02:
			fire.licks.append([to_local(b.at.origin), g.licks[id]])
			smoky = maxf(smoky, 0.35 * g.licks[id])
	for d in g.drips:                                        # drops fall by the dozen: one hears every few of them go up in the coals, fat sharper than juice
		_hiss += d.z * (1.0 if d.w > 0.5 else 0.45)
		if _hiss > _next:
			_hiss = 0.0
			_next = randf_range(0.7, 2.2)
			Sfx.play("hiss", grate.to_global(Vector3(d.x, -0.17, d.y)), randf_range(0.10, 0.22) if d.w > 0.5 else randf_range(0.06, 0.12), randf_range(1.2, 1.6))
	g.drips.clear()
	if fire.flare() > 0.05:
		Sfx.hold("grill flames", "fire", to_global(Vector3(0, 0.65, 0)), clampf(fire.flare() * 0.55, 0.0, 0.5), 1.15)
	for b in g.t.bits:
		if b.rests:
			smoky = maxf(smoky, 0.10)
	for id in g.fell:
		var o := kitchen.thing(id)
		if o == null:
			continue
		smoky = 0.9
		var f := frying()
		f.sounds.shot("spit", o.global_position, 0.5, randf_range(0.9, 1.1))
		if kitchen.host():
			kitchen.vanish(o, true)
	g.fell.clear()
	_smoke = maxf(_smoke - dt * 0.25, smoky)
	g.drift = _smoke
