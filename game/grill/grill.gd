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
const ORDER := ["grate", "grill_turner", "bbq_pot", "rub_bowl", "herb_brush", "serving_board", "serving_board"]

var kitchen: Kitchen
var fire := GrillFire.new()
var glaze := Glaze.new()
var grate: Item
var _smoke := 0.0
var _hiss := 0.0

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


# ---------------------------------------------------------------- every frame

var _stood := Transform3D()


func _process(dt: float) -> void:
	var g := iron()
	if g and not _stood.is_equal_approx(global_transform):   # somebody carries the whole place along: what lies on the grate rides with it
		_stood = global_transform
		frying().carried(grate)
	if g:
		_drips(g, dt)
	fire.frame(dt)


## what came down between the bars: juice hisses, fat flames up, and what fell burns
func _drips(g: Grate, dt: float) -> void:
	var smoky := 0.0
	for id: int in g.licks:
		var b := g.t.find(id)
		if b and g.licks[id] > 0.02:
			fire.licks.append([to_local(b.at.origin), g.licks[id]])
			smoky = maxf(smoky, 0.35 * g.licks[id])
	var wet := 0.0
	for d in g.drips:
		wet += d.z
	g.drips.clear()
	_hiss = maxf(0.0, _hiss - dt * 1.5) + minf(wet, 1.0) * 0.3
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
