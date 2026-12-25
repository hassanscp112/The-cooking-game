class_name Tea
extends Node3D
## The tea corner at the end of the cart: a small iron trough of coals, on it the kettle of boiling water and on that the small pot
## in which the tea steeps, and a copper tray of waisted glasses.
##
## Kettle, pot and glasses are vessels like all the others, what is in them belongs to the Liquids. This looks after the coals,
## the steeping, and how it all looks.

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
var _known := Vector2i(-1, -1)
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
	_look_round()
	for id: int in glasses:
		glasses[id].frame(dt)
	_sits_on()


## the small pot on the kettle closes it
func _sits_on() -> void:
	for v in kitchen.items:
		if v.kind != "kettle":
			continue
		var on := false
		for id: int in lids:
			var q := kitchen.thing(id)
			var p := v.global_transform.affine_inverse() * q.global_position
			on = on or Vector2(p.x, p.z).length() < 0.03 and p.y > 0.12 and p.y < 0.17
		if on and not v.has_meta("shut"):
			v.set_meta("shut", true)
		elif not on and v.has_meta("shut"):
			v.remove_meta("shut")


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
		return lerpf(1.0, 0.42, smoothstep(0.03, -0.06, p.x))
	return 0.0


## it stands on the bars, not half beside them; and the small pot on the kettle
func seat(v: Item, at: Vector3) -> Vector3:
	if v.kind in ["kettle", "quri"] and absf(at.x - COALS.x) < 0.22 and absf(at.z - COALS.z) < 0.16 and at.y > Kitchen.TOP + 0.02:
		var spot := HOT if v.kind == "kettle" or at.x > COALS.x else MILD
		return COALS + Vector3(spot.x, HIGH + 0.001, spot.y)
	return at
