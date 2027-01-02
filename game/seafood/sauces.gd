class_name Sauces
extends Node3D
## Iraqi masgouf gets its sauces by hand. In clay bowls on the low table stand tamarind, amba (sour yellow mango) and cooked tomato with onion.
## The herb brush carries what is thin, the wooden spoon what is thick; both take whatever stands in any vessel, also the soup of the day.
## What is poured over an open fish out of a ladle, a bowl or a jug stays on it too.
##
## A child of Seafood. Whoever strokes tells the others where; everybody paints alike. The tastes go to the shared rules (cooking/morsels.gd) once.

const TELL := 0.10
const FIRST := 38810                     # numbers of what I bring

## where my things stand on the low table: what, x along it (+ is the end next to the cart), z (+ is away from the fire), turned by
const STANDS := [["sauce_pot", 0.690, 0.155, 0.5], ["tamarind_bowl", 0.700, -0.175, 0.3], ["amba_bowl", 0.505, -0.195, 1.9], ["sauce_spoon", 0.455, 0.072, 1.50], ["herb_brush", 0.460, -0.045, 1.66],
	["salt_cellar", 0.485, 0.215, 0.4], ["turmeric_bowl", 0.335, -0.210, 1.0], ["fish_tray", -0.410, 0.0, 0.0], ["onion_bowl", 0.170, -0.200, 0.7], ["pickle_bowl", 0.290, 0.210, 2.1]]

var kitchen: Kitchen
var sea: Seafood
var dips := Dips.new()
var _tell := 0.0
var _strokes := []                       # what my friends don't know yet
var _tastes := {}                        # number of a fish -> Flavour amounts to be told
var _lumps := {}                         # number of a vessel -> the lumps that swim on what is in it


func _ready() -> void:
	dips.name = "Dips"
	dips.kitchen = kitchen
	add_child(dips)
	for n in STANDS.size():
		if kitchen.thing(FIRST + n) == null and Cards.all.has(STANDS[n][0]):
			kitchen.make(STANDS[n][0], FIRST + n, _stand(n))


func _stand(n: int) -> Transform3D:
	var s: Array = STANDS[n]
	var t := sea.table
	var p := t.out(Vector2(s[1], s[2]))
	var card: Dictionary = Cards.all[s[0]]
	var up: float = card.get("rests", 0.001)
	return Transform3D(Basis(Vector3.UP, t.turn + float(s[3])) * Basis.from_euler(Vector3(card.get("lay", Vector3.ZERO)) * PI / 180.0), Vector3(p.x, t.top + up, p.y))


func _liquids() -> Liquids:
	return kitchen.get_node_or_null("Liquids") as Liquids


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


# ------------------------------------------------------------ putting it on

## One stroke over the fish, from here to there: metres in the open fish. An empty tool only smears what lies there
func stroke(tool: SauceTool, c: Carp, from: Vector2, to: Vector2) -> void:
	var r: float = tool.card.wide
	var some := minf(tool.ml, float(tool.card.coat) * 2.0 * r * maxf(from.distance_to(to), 0.004) * 1000.0)
	_stroked(tool, c, from, to, some)
	if _friends():
		_strokes.append([tool.id, c.id, from, to, some])


func _stroked(tool: SauceTool, c: Carp, from: Vector2, to: Vector2, some: float) -> void:
	var r: float = tool.card.wide
	var streaks := 0.0 if tool.card.get("scoops", false) else 1.0
	var hue := tool.hue
	var pulpy := tool.pulpy
	var what := tool.give(some)
	var thin := 0.0                                          # tamarind is a glaze: it lies on the meat like varnish and browns with it
	var clear_ := 0.0
	for k: String in what:
		if k == "tamarind":
			thin += what[k]
		elif not k.begins_with("~") and float(Brew.KINDS[k].get("tint", 1.0)) < 0.5:
			clear_ += what[k]                                 # water and lemon only make it wet
	if thin > 0.0:
		var many := maxi(1, ceili(from.distance_to(to) / 0.02))
		for i in many:
			var p := from.lerp(to, (i + 1.0) / many)
			c.strew("tamarind", c.global_transform * c.flat_spot(p), thin / many * 1.05, r * 1.35)
		c.coated().varnish(from, to, thin, r, streaks)
	if clear_ > 0.0:
		c.moisten(to, r * 1.5)
	c.coated().stroke(from, to, maxf(0.0, some - thin - clear_), hue, pulpy, r, streaks)
	c.changed = true
	if boss_of(tool):
		Flavour.add(_tastes.get_or_add(c.id, {}), Flavour.of_liquid(what))


func boss_of(tool: Item) -> bool:
	return tool.mine()


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_strokes(all: Array) -> void:
	if not kitchen.cooks.has(multiplayer.get_remote_sender_id()) or all.size() > 60:
		return
	for s: Variant in all:
		if not (s is Array and s.size() == 5 and s[0] is int and s[1] is int and s[2] is Vector2 and s[3] is Vector2 and s[4] is float) or not (s[2].is_finite() and s[3].is_finite() and is_finite(s[4])):
			return
		var t := kitchen.thing(s[0]) as SauceTool
		var c := kitchen.thing(s[1]) as Carp
		if t and c and c.opened():
			_stroked(t, c, s[2].clamp(Vector2(-0.2, -0.1), Vector2(0.2, 0.4)), s[3].clamp(Vector2(-0.2, -0.1), Vector2(0.2, 0.4)), clampf(s[4], 0.0, 60.0))


# ------------------------------------------------------------ pouring it over

## the open fish that lies under this place, or null
func under(p: Vector3) -> Carp:
	for it in kitchen.items:
		if it is Carp and it.opened() and it.global_basis.y.y > 0.75 and it.global_position.distance_squared_to(p) < 0.12:
			var q: Vector2 = it.flat_place(p)
			if absf((it.global_transform.affine_inverse() * p).y) < 0.09 and Coat.on(q):
				return it
	return null


## Something liquid lands here, see Liquids._land. Every PC works out the stream by itself, so nobody has to be told
func takes_pour(from: Item, place: Vector3, ml: float, hue: Color) -> bool:
	var c := under(place)
	if c == null:
		return false
	var q := c.flat_place(place)
	var p := Dips.poured(_liquids().brews.get(from.id), ml)
	var what: Dictionary = p.what
	var pulpy: float = p.pulp
	var body: float = p.body
	var stays := ml * smoothstep(0.12, 0.55, body) * (1.0 - smoothstep(90.0, 220.0, c.coated().much()))
	if stays > 0.05:
		c.coated().pour(q, stays, hue, pulpy)
	if what.has("tamarind"):                               # and leaves its dark film
		c.coated().soak(q, what.tamarind)
	if ml - stays > 0.5:                                     # what is thin runs off again
		c.moisten(q, 0.05)
	c.changed = true
	if kitchen.host():
		for k: String in what:
			what[k] *= 0.25 + 0.75 * stays / maxf(ml, 0.001)
		Flavour.add(_tastes.get_or_add(c.id, {}), Flavour.of_liquid(what))
	return true


# ------------------------------------------------------------ every frame

## tomato and onion swim on top of a sauce that is full of them
func _swim() -> void:
	var l := _liquids()
	if l == null:
		return
	for id: int in _lumps.keys():
		if kitchen.thing(id) == null:
			_lumps[id].queue_free()
			_lumps.erase(id)
	for id: int in l.tops:
		var top: Surface = l.tops[id]
		var b: Brew = l.brews.get(id)
		var full := 0.0
		if b and b.parts.has("masgouf_sauce"):
			full = float(b.parts.masgouf_sauce) / maxf(b.amount(), 0.001)
		var m: MeshInstance3D = _lumps.get(id)
		if full > 0.4 and m == null:
			m = MeshInstance3D.new()
			m.mesh = Surface._disc(1, 20)
			var paint := ShaderMaterial.new()
			paint.shader = preload("res://seafood/lumps.gdshader")
			paint.set_shader_parameter("pulp", preload("res://seafood/art/pulp.png"))
			paint.set_shader_parameter("sauce", Brew.KINDS.masgouf_sauce.colour)
			m.material_override = paint
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(m)
			_lumps[id] = m
		if m:
			var v := kitchen.thing(id)
			m.visible = full > 0.4 and top.visible and v != null
			if m.visible:
				m.global_position = Vector3(v.global_position.x, top.high + 0.0016, v.global_position.z)
				m.scale = Vector3(top.wide * 0.97, 1.0, top.wide * 0.97)

func _process(dt: float) -> void:
	_swim()
	_tell += dt
	if _tell < TELL:
		return
	_tell = 0.0
	if _strokes and _friends():
		_say_strokes.rpc(_strokes.slice(0, 60))
	_strokes = _strokes.slice(60) if _strokes.size() > 60 else []
	var m := Morsels.at(kitchen)
	for id: int in _tastes:
		if m and kitchen.thing(id):
			m.season(kitchen.thing(id), _tastes[id])
	_tastes.clear()
