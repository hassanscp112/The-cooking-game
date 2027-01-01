class_name Gather
extends Acts
## Gathering in the forest: baskets, and the places where mushrooms, herbs, walnuts, sumac and truffles grow.
##
## Playing together: only small deeds travel ("number 4 of that patch into that basket"). What grows where, everybody works out from the day.
## For others: card field `trug = true` lets a thing into the basket; `model(kind)` shows how it lies in there.

const FILE := "res://gather/gather.glb"
const PAINT := "res://gather/gather.png"
const SHAPES := preload("res://gather/shapes.gd")
const TRUGS := [39510, 39511, 39512, 39513]  # two for the forest, two for the pantry. Their numbers, the same for everybody; nobody else gives these away
const SADDLE := [39514, 39515]               # and two that belong to the horse's saddle, see ride/ride.gd
static var HOOKS := [[_outside(-1.0), 90.0], [_outside(1.0), 90.0]]      # outside on the two posts at the end where no tea is made
const PANTRY := [[Vector3(-0.795, 0.54, 0.395), -90.0], [Vector3(0.795, 0.54, 0.395), 90.0]]      # and on the posts of the pantry's wagon, seen from its rack
static var FIXED := HOOKS.size() + PANTRY.size()      # so many hooks the camp has. Those after them are on the saddle and go about with the horse, see ride/ride.gd
const FORGOTTEN := 45.0                      # so long an empty basket of the pantry stands about before it hangs at the wagon again, seconds
const BY := 2.3                              # so near a basket has to be to come onto your arm by itself, metres
const PEG := 0.232                           # so far out on its hook a basket hangs
const REACH := 0.17                          # a plant counts as aimed at when it is this near to the line of sight, metres

## Until the bigger forest is there: a few of everything round the camp. The camp's own list wins, see camp.json, "gather"
const HERE := [
	{kind = "chanterelle", at = [5.1, 1.2], r = 0.9}, {kind = "penny_bun", at = [-7.3, 3.9], r = 0.5}, {kind = "mint", at = [1.0, -3.1], r = 0.6},
	{kind = "sorrel", at = [-5.9, 0.4], r = 0.7}, {kind = "garlic", at = [-4.6, -2.0], r = 0.6}, {kind = "thyme", at = [5.2, 5.6], r = 0.6},
	{kind = "sumac", at = [5.1, 9.2], r = 0.3, spots = [[5.3, 9.6, 0.5]]}, {kind = "mushroom", at = [-3.4, 8.6], r = 0.6},
]
const NAMES := {"dip": "chanterelle", "garlic": "wild_garlic"}       # what the map calls it
const TRUNK := {at = Vector2(-10.9, 7.9), spots = [Vector3(-9.6, 9.0, 0), Vector3(-9.95, 8.6, 0), Vector3(-10.3, 8.25, 0), Vector3(-10.7, 7.9, 0), Vector3(-11.05, 7.5, 0), Vector3(-11.4, 7.1, 0)]}      # the big fallen trunk beside the camp

const LIFT := {"Wild_Mint": 1.05, "Wild_Wild_Garlic": 0.95, "Wild_Sorrel": 0.75, "Wild_Thyme": 1.25, "Sumac_Bush": 0.85, "Clods": 0.62, "Mound": 0.62}

const TONE := {"Wild_Mint": Vector3(1.60, 1.12, 0.80), "Wild_Wild_Garlic": Vector3(1.35, 1.0, 0.78), "Wild_Sorrel": Vector3(1.40, 1.0, 0.78)}

## the light in the shade on what grows. Chanterelles are yellow, so that none is taken for a fallen maple leaf
const WARM := {"chanterelle": Vector3(1.02, 0.86, 0.40), "penny_bun": Vector3(0.62, 0.49, 0.30), "walnut": Vector3(1.15, 0.90, 0.58), "oyster_mushroom": Vector3(0.92, 0.80, 0.60)}

const NOON := Vector3(0.96, 1.05, 0.93)       # how bright the sky is then, see look/hours.gd

## on the trunks the storm has blown over
const STORM := {at = Vector2(24.4, -6.0), spots = [Vector3(21.9, -7.9, 0), Vector3(22.9, -7.3, 0), Vector3(25.8, -5.3, 0), Vector3(26.9, -6.0, 0), Vector3(23.0, -3.7, 0), Vector3(24.6, -2.6, 0), Vector3(26.8, -2.6, 0)]}

static var _models := {}

var patches: Array[WildPatch] = []
var day := 1
var hooks: Array[StaticBody3D] = []
var knob := Item.new()                       # what a hand aims at in a patch: that plant, as a thing. It is in no list
var aimed := [-1, -1]                        # which one that is
var _air: Array[Dictionary] = []             # what flies into a basket, only for the eye
var _pull: MeshInstance3D                    # the plant your hand is pulling at
var _pulled := [-1, -1]
var _hand_t := 0.0
var _sky_in := 0.0                           # seconds until it is worked out again how bright the finds are
var hazel: HazelBush                         # by the pond, for the fishing rods


# ---------------------------------------------------------------- how things look

## How a whole thing of this kind looks lying in a basket: mesh, mat, mid (its middle), r (as if it were round), long
static func model(kind: String, grows := false) -> Dictionary:
	if grows and Foods.has(kind):                            # in the shade under the trees it still catches the eye
		var k := kind + "|grows"
		if not _models.has(k):
			_models[k] = model(kind).duplicate()
			_models[k].mat = _models[k].mat.duplicate()
			_models[k].warm = WARM.get(kind, Vector3(0.80, 0.56, 0.24))
			_models[k].mat.set_shader_parameter("warmth", _models[k].warm)
		return _models[k]
	if not _models.has(kind):
		var card: Dictionary = Cards.all[kind]
		var it: Item = load(card.own).new() if card.has("own") else Food.new() if Foods.has(kind) else Item.new()
		it.kind = kind
		it._dress()
		var big: float = card.get("scale", 1.0)
		if big != 1.0:                                       # a sack isn't drawn as large as it was made
			var st := SurfaceTool.new()
			st.append_from(it.skin.mesh, 0, Transform3D(Basis().scaled(Vector3.ONE * big), Vector3.ZERO))
			it.skin.mesh = st.commit()
		var b := it.skin.mesh.get_aabb()
		var h := b.size * 0.5
		_models[kind] = {mesh = it.skin.mesh, mat = it.skin.material_override, mid = b.get_center(), r = pow(h.x * h.y * h.z, 1.0 / 3.0) * 0.86, long = maxf(h.x, h.z) > h.y * 1.9}
		it.free()
	return _models[kind]


## the points of it that stick out farthest, as many as say where it ends
static func ends(kind: String) -> PackedVector3Array:
	var m := model(kind)
	if not m.has("ends"):
		var all: PackedVector3Array = m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var out := PackedVector3Array()
		for i in 48:                                         # evenly round a ball
			var y := 1.0 - (i + 0.5) / 24.0
			var way := Vector3(cos(i * 2.39996) * sqrt(1.0 - y * y), y, sin(i * 2.39996) * sqrt(1.0 - y * y))
			var far := -INF
			var end := Vector3.ZERO
			for v in all:
				var d := v.dot(way)
				if d > far:
					far = d
					end = v
			if not end in out:
				out.append(end)
		m.ends = out
	return m.ends


## how it looks while it grows
static func wild(part: String, kind: String) -> Dictionary:
	if not _models.has(part):
		var s := ShaderMaterial.new()
		s.shader = load("res://gather/wild.gdshader")
		s.set_shader_parameter("paint", load(Foods.ALL[kind].paint if kind else PAINT))
		s.set_shader_parameter("sway", 0.0 if part in ["Mound", "Clods"] else 0.02 if kind == "" else 0.06)
		s.set_shader_parameter("leafy", 0.0 if part == "Clods" else 0.4 if part == "Mound" else 1.0)
		s.set_shader_parameter("lift", LIFT.get(part, 1.0))
		s.set_shader_parameter("tone", TONE.get(part, Vector3.ONE))
		s.set_shader_parameter("bark_from", 0.5 if part.begins_with("Hazel") else 2.0)
		_models[part] = {mesh = shape(part), mat = s, mid = Vector3(0, 0.055, 0)}
	return _models[part]


static func shape(part: String) -> Mesh:
	var m := Paint.part(FILE, part)
	var out := m.mesh
	m.free()
	return out


# ---------------------------------------------------------------- building it

func _ready() -> void:
	bring_sounds("res://gather/sound/")
	knob.kitchen = kitchen
	knob.kind = "find"
	knob.card = {mass = 0.05, sound = "soft", solid = [{ball = Vector3.ZERO, r = 0.02}], grips = [{ball = Vector3.ZERO, r = 0.02}]}
	knob.skin = MeshInstance3D.new()
	knob.add_child(knob.skin)
	knob.collision_layer = 0
	knob.collision_mask = 0
	knob.freeze = true
	knob.shelved = true
	knob.top_level = true
	add_child(knob)
	knob.skin.visible = false
	for h: Array in HOOKS:
		_hook(Transform3D(Basis(Vector3.UP, deg_to_rad(h[1])), h[0]))
	var wagon := Table.on(Pantry.SPOT)
	for h: Array in PANTRY:
		_hook(Pantry.rack(wagon) * Transform3D(Basis(Vector3.UP, deg_to_rad(h[1])), h[0]))
	wagon.free()
	for i in SADDLE.size():                                  # ride.gd brings them to the horse, if it has a saddle
		_hook(Transform3D(Basis(), Vector3(0, -30, 0)), true)
		hooks[-1].collision_layer = 0
	for i in TRUGS.size():
		hang(TRUGS[i])
	for g: Dictionary in Clearing.camp().get("gather", HERE):
		var kind: String = NAMES.get(g.kind, g.kind)
		if kind == "hazel" and hazel == null:
			var s: Array = g.spots[0]
			hazel = HazelBush.new()
			hazel.kitchen = kitchen
			hazel.position = Vector3(s[0], Clearing.high(Vector2(s[0], s[1])), s[1])
			hazel.name = "Hazel"
			add_child(hazel)
		if not WildPatch.GROWS.has(kind):
			continue
		var spots: Array[Vector3] = []
		if g.has("spots"):
			for s: Array in g.spots:
				spots.append(Vector3(s[0], s[1], s[2]))
		else:
			for i in 9:
				var p := Vector2(g.at[0], g.at[1]) + Vector2.from_angle(i * 2.39996) * sqrt((i + 0.5) / 9.0) * float(g.r)
				spots.append(Vector3(p.x, p.y, 0.1))
		_patch(kind, Vector2(g.at[0], g.at[1]), float(g.r) + 0.3, spots)
	var on_it: Array[Vector3] = []
	on_it.assign(TRUNK.spots)
	_patch("oyster_mushroom", TRUNK.at, 1.8, on_it)
	if Clearing.camp().bars.size() > 12:                     # and where the storm has blown trees down
		var blown: Array[Vector3] = []
		blown.assign(STORM.spots)
		_patch("oyster_mushroom", STORM.at, 4.0, blown)
	_new_day.call_deferred()


## the tree that stands nearest to this place: x, z, how thick
static func trunk(p: Vector2) -> Vector3:
	var best := Vector3(p.x, p.y, 0.5)
	var near := 6.0
	for r: Array in Clearing.camp().circles:
		var d := p.distance_to(Vector2(r[0], r[1]))
		if r[2] > 0.5 and d < near:
			near = d
			best = Vector3(r[0], r[1], r[2])
	return best


static func of(n: Node) -> Gather:
	return n.get_parent() as Gather


## this material is lit like the forest from now on, hour by hour
func light(m: ShaderMaterial) -> void:
	for n in kitchen.get_parent().get_children():
		if n is Clearing:
			n.night.lit(m)


## what grows is only as bright as the sky over it: by night no mushroom shines
func _with_the_sky() -> void:
	for n in kitchen.get_parent().get_children():
		if n is Clearing and n.night.now:
			var much: Vector3 = n.night.now.up / NOON
			much *= clampf(much.dot(Vector3.ONE) / 3.0 * 1.2, 0.2, 1.0)      # what is yellow stands out in the dark more than anything else
			for k: String in _models:
				if _models[k].has("warm"):
					_models[k].mat.set_shader_parameter("warmth", _models[k].warm * much)


## `bare`: one sees it already, it belongs to something else
func _hook(at: Transform3D, bare := false) -> void:
	var b := StaticBody3D.new()
	b.transform = at
	b.collision_layer = 1
	b.collision_mask = 0
	if not bare:
		var skin := Paint.part(FILE, "Hook")
		skin.material_override = Paint.mat(PAINT)
		b.add_child(skin)
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(0.10, 0.14, 0.32)
	c.shape = s
	c.position = Vector3(0, 0.02, 0.15)
	b.add_child(c)
	add_child(b)
	hooks.append(b)


## a place for a hook on the outer face of a post of the cart
static func _outside(z: float) -> Vector3:
	var p := ThinCart.post(1.0, z)
	return Vector3(p.x + ThinCart.post_half() - 0.004, 1.42, p.z)


## how a basket hangs on hook number `i`
func hung(i: int) -> Transform3D:
	return hooks[i].transform * Transform3D(Basis(), Vector3(0, 0.021 - Trug.HANDLE, PEG))


## an empty basket on its own hook: a new cart gets the second and the others later, see evening/kits.gd
func hang(number: int) -> Trug:
	var i := (TRUGS + SADDLE).find(number)
	if kitchen.thing(number):
		return kitchen.thing(number)
	var t := kitchen.make("trug", number, hung(i)) as Trug
	t.lay(hung(i), true, i)
	t._t = 9.0
	return t


## the basket that hangs on this hook
func on_hook(what: Object) -> Trug:
	var i := hooks.find(what) if what is StaticBody3D else -1
	if i >= 0:
		for t in trugs():
			if t.hooked and t.hook == i:
				return t
	return null


func free_hook(i: int) -> bool:
	return hooks[i].collision_layer != 0 and on_hook(hooks[i]) == null


func _patch(kind: String, at: Vector2, wide: float, spots: Array[Vector3]) -> void:
	var p := WildPatch.new()
	p.kind = kind
	p.at = at
	p.wide = wide
	p.spots = spots
	p.number = patches.size()
	p.name = "%s_%d" % [kind, p.number]
	add_child(p)
	patches.append(p)


## the day has its own part of the kitchen, once it is joined
func _new_day() -> void:
	var d := kitchen.get_node_or_null("Day")
	if d and d.has_signal("dawned") and not d.dawned.is_connected(dawned):
		d.dawned.connect(dawned)
	grow(day)
	for k: String in _models:                                # after it: the sumac's bushes only stand there once something has grown
		var m: Material = _models[k].mat
		if m is ShaderMaterial and m.shader.resource_path.ends_with("wild.gdshader"):
			light(m)


func dawned(number: int) -> void:
	grow(number)


func grow(number: int) -> void:
	day = number
	let_go_plant()
	for p in patches:
		p.grow(day)
	if hazel:
		hazel.grow()


# ---------------------------------------------------------------- asking

func trugs() -> Array[Trug]:
	var out: Array[Trug] = []
	out.assign(kitchen.every(Trug))
	return out


## the basket on this cook's arm
func trug_of(who: int) -> Trug:
	for t in trugs():
		if t.worn == who:
			return t
	return null


## The basket that takes one more of these for this cook: the one on their arm, or one within a step or two, the emptiest first
func trug_for(who: int, kind: String) -> Trug:
	var mine := trug_of(who)
	if mine and mine.room(kind):
		return mine
	var best: Trug = null
	var feet: Vector2 = kitchen.cooks[who].place
	for t in trugs():
		if t.worn == 0 and t.room(kind) and Vector2(t.global_position.x, t.global_position.z).distance_to(feet) < BY \
				and (best == null or t.things.size() < best.things.size() or t.things.size() == best.things.size() and t.global_position.distance_to(kitchen.cooks[who].head) < best.global_position.distance_to(kitchen.cooks[who].head)):
			best = t
	return best


## the hooks on the wagon go where it goes, and the baskets with them
func station_takes(station: String) -> Array:
	return hooks.slice(HOOKS.size(), FIXED) + trugs().filter(func(t: Trug) -> bool: return t.hooked and t.hook >= HOOKS.size() and t.hook < FIXED) if station == "pantry" else []


## The plant you look at: [patch, number], or [-1, -1]. `far`: no further away than this
func plant_at(from: Vector3, way: Vector3, far: float, feet: Vector2) -> Array:
	var best := [-1, -1]
	var near := REACH
	for p in patches:
		if feet.distance_to(p.at) > p.wide + 2.6:
			continue
		for i in p.plants.size():
			if not p.there[i]:
				continue
			var m := p.middle(i)
			var along := (m - from).dot(way)
			if along < 0.1 or along > far + 0.35 or Vector2(m.x - feet.x, m.z - feet.y).length() > FlatHands.REACH:
				continue
			var d := (from + way * along).distance_to(m)
			if d < near:
				near = d
				best = [p.number, i]
	return best


## and the next one round this place
func plant_near(at: Vector3, round_: float, feet: Vector2) -> Array:
	var best := [-1, -1]
	var near := round_
	for p in patches:
		if Vector2(at.x, at.z).distance_to(p.at) > p.wide + round_:
			continue
		for i in p.plants.size():
			if p.there[i]:
				var m := p.stem(i)
				var d := Vector2(m.x - at.x, m.z - at.z).length() + absf(m.y - at.y) * 0.6
				if d < near and Vector2(m.x - feet.x, m.z - feet.y).length() < FlatHands.REACH:
					near = d
					best = [p.number, i]
	return best


## a place to put your hand, no thing
func point_at(p: Vector3) -> void:
	aimed = [-1, -1]
	knob.skin.visible = false
	knob.global_position = p


## shows the plant you aim at as something to take
func show_knob(p: int, i: int) -> void:
	if aimed == [p, i] and knob.skin.visible:
		return
	aimed = [p, i]
	var w := patches[p]
	knob.global_transform = w.plants[i]
	knob.skin.mesh = w.look().mesh
	knob.skin.material_override = w.look().mat
	if w.closed(i):
		knob.skin.mesh = wild("Clods", "").mesh
		knob.skin.material_override = wild("Clods", "").mat
		knob.global_transform = w._clods[i].global_transform
	knob.skin.scale = Vector3.ONE * 1.004
	knob.skin.visible = not w.closed(i) or w.open[i] == 0


## and a rod on the hazel bush
func show_rod(i: int) -> void:
	aimed = [-1, -1]
	knob.global_transform = hazel.stands(i)
	knob.skin.mesh = hazel.rods[i].mesh
	knob.skin.material_override = hazel.rods[i].material_override
	knob.skin.scale = Vector3(1.05, 1.0, 1.05)
	knob.skin.visible = hazel.rods[i].global_transform.is_equal_approx(hazel.stands(i))


# ---------------------------------------------------------------- your hand at a plant: only you see that

## it gives way to the hand: `much` 0..1, `to`: where the hand pulls it
func pull(p: int, i: int, much: float, to: Vector3) -> void:
	var w := patches[p]
	if _pull == null:
		_pull = MeshInstance3D.new()
		_pull.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_pull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_pull)
	if _pulled != [p, i]:
		let_go_plant()
		_pulled = [p, i]
		_pull.mesh = w.look().mesh
		_pull.material_override = w.look().mat
		_pull.visible = true
		w.hide_one(i)
	_pull.global_transform = bent(w.plants[i], w.stem(i), much, to)


## bent and stretched towards a hand, while its foot stays in the ground
static func bent(at: Transform3D, stem: Vector3, much: float, to: Vector3) -> Transform3D:
	var up := stem - at.origin
	if up.length() < 0.005:                                  # a shelf on a trunk: it comes away outwards
		return Transform3D(at.basis, at.origin + (to - at.origin).limit_length(0.014) * much)
	var want := to - at.origin
	var way := up.normalized().slerp(want.normalized(), 0.55 * much) if want.length() > 0.02 else up.normalized()
	var turn := Basis(Quaternion(up.normalized(), way))
	var long := 1.0 + 0.20 * much
	var slim := 1.0 - 0.07 * much
	var axis := (turn * at.basis.y).normalized()
	var b := turn * at.basis
	for k in 3:                                              # longer along its stem, a little thinner across
		var v: Vector3 = b[k]
		b[k] = v * slim + axis * v.dot(axis) * (long - slim)
	return Transform3D(b, at.origin)


## let go without picking it: it springs back
func let_go_plant() -> void:
	if _pulled[0] >= 0:
		var w := patches[_pulled[0]]
		if _pulled[1] < w.plants.size() and w.there[_pulled[1]]:
			w._mm.multimesh.set_instance_transform(_pulled[1], Transform3D(w.plants[_pulled[1]].basis, w.plants[_pulled[1]].origin - w.position))
	_pulled = [-1, -1]
	if _pull:
		_pull.visible = false


## herbs give way to the hand that goes through them
func stir(at: Vector3) -> void:
	_hand_t = 0.25
	for k: String in ["Wild_Mint", "Wild_Thyme", "Wild_Wild_Garlic", "Wild_Sorrel"]:
		if _models.has(k):
			_models[k].mat.set_shader_parameter("hand", Vector4(at.x, at.y, at.z, 1.0))


# ---------------------------------------------------------------- deeds

func _still(p: int, i: int) -> bool:
	return p >= 0 and p < patches.size() and i >= 0 and i < patches[p].there.size() and patches[p].there[i] == 1


## one clod of dry earth away
func _do_dig(_who: int, p: int, i: int, d: int) -> void:
	if d == day and _still(p, i):
		patches[p].dig(i)
		Sfx.play("dig", patches[p].plants[i].origin, 0.7, randf_range(0.9, 1.15))


## somebody shoves the walnut tree, for the `n`th time today
func _may_shake(_who: int, p: int, _from: Vector2, n: int, d: int) -> bool:
	return d == day and p >= 0 and p < patches.size() and n == patches[p].shakes.size()


func _do_shake(who: int, p: int, from: Vector2, n: int, d: int) -> void:
	if not _may_shake(who, p, from, n, d):
		return
	patches[p].shake(from)
	var t := Gather.trunk(patches[p].at)
	Sfx.play("tree_thud", Vector3(t.x, 1.4, t.y), 0.9)
	Sfx.play("leaves_shake", Vector3(t.x, 4.0, t.y), 0.8)


## a rod off the hazel bush. What it is then, the fishing part knows
func _may_break(_who: int, i: int, _new: int, _at: Transform3D, d: int) -> bool:
	return d == day and hazel != null and HazelBush.gives() and i >= 0 and i < hazel.there.size() and hazel.there[i] == 1


func _do_break(who: int, i: int, new: int, at: Transform3D, d: int) -> void:
	if not _may_break(who, i, new, at, d):
		return
	hazel.broke(i)
	knob.skin.visible = false
	Sfx.play("axe_crack", at.origin, 0.8, 1.15)
	Sfx.play("leaves_shake", at * Vector3(0, 0, -1.4), 0.7, 1.1)
	var it := kitchen.make("hazel_stick", new, at.orthonormalized())
	it.set_boss(who)
	it.reset_physics_interpolation()


## a nut on its way down: does it fall into somebody's basket? The host decides
func falls_into(w: WildPatch, a: Dictionary, p: Vector3, was: float) -> bool:
	if not kitchen.host():
		return false
	for t in trugs():
		var rim := t.global_transform * Vector3(0, Trug.BRIM, 0)
		if was > rim.y and a.y <= rim.y and Vector2(p.x - rim.x, p.z - rim.z).length() < 0.28 and t.room(w.kind):
			act("caught", [w.number, a.i, t.id, day])
			return true
	return false


func _do_caught(_who: int, p: int, i: int, id: int, d: int) -> void:
	if d != day or p >= patches.size() or i >= patches[p].there.size():
		return
	patches[p].caught(i)
	var t := kitchen.thing(id) as Trug
	if t:
		var e := t.add(patches[p].kind)
		t.landed(e)
		Sfx.play("into_trug", t.global_position, 0.8, 1.1)


## out of the ground, into a basket
func _may_pick(_who: int, p: int, i: int, id: int, _d: int) -> bool:
	return _still(p, i) and not patches[p].closed(i) and kitchen.thing(id) is Trug


func _do_pick(who: int, p: int, i: int, id: int, d: int) -> void:
	if d != day or not _may_pick(who, p, i, id, d):
		return
	var w := patches[p]
	var from: Transform3D = _pull.global_transform if who == kitchen.me() and _pulled == [p, i] else w.plants[i]
	_out(who, p, i)
	_throw(w.kind, from, kitchen.thing(id))


func _out(who: int, p: int, i: int) -> void:
	var w := patches[p]
	w.take(i)
	if who == kitchen.me():
		knob.skin.visible = false
		_pulled = [-1, -1]
		if _pull:
			_pull.visible = false
	Sfx.play("pluck_leaf" if WildPatch.GROWS[w.kind].has("wild") else "pluck", w.stem(i), 0.8, randf_range(0.92, 1.1))


## and one into the bare hand
func _may_pluck(_who: int, p: int, i: int, _new: int, _d: int) -> bool:
	return _still(p, i) and not patches[p].closed(i)


func _do_pluck(who: int, p: int, i: int, new: int, d: int) -> void:
	if d != day or not _still(p, i):
		return
	var at: Transform3D = _pull.global_transform if who == kitchen.me() and _pulled == [p, i] else patches[p].plants[i]
	_out(who, p, i)
	_real(who, patches[p].kind, PackedByteArray(), new, at)


func _real(who: int, kind: String, data: PackedByteArray, new: int, at: Transform3D) -> Item:
	var it := kitchen.make(kind, new, at.orthonormalized())
	if not data.is_empty():
		it.unpack(data)
	it.home = Places.on_counter("tray_1", 0.1)
	it.set_boss(who)
	it.reset_physics_interpolation()
	return it


func _do_wear(who: int, id: int) -> void:
	var t := kitchen.thing(id) as Trug
	if t == null or trug_of(who):
		return
	t.wear(who)
	Sfx.play("wicker", t.global_position, 0.6)


func _may_wear(who: int, id: int) -> bool:
	return kitchen.thing(id) is Trug and (kitchen.thing(id) as Trug).worn == 0 and trug_of(who) == null


func _do_lay(_who: int, id: int, at: Transform3D, on_hook: bool) -> void:
	var t := kitchen.thing(id) as Trug
	if t:
		t.lay(at, on_hook, hook_at(at.origin) if on_hook else -1)


func hook_at(p: Vector3) -> int:
	var best := 0
	for i in hooks.size():
		if hung(i).origin.distance_to(p) < hung(best).origin.distance_to(p):
			best = i
	return best


## One out of a crate of the pantry, whose heap never ends. `n`: the how manieth in a row
func _may_stock(who: int, id: int, kind: String, _n: int, _data: PackedByteArray) -> bool:
	var t := kitchen.thing(id) as Trug
	var p := kitchen.get_node_or_null("Pantry") as Pantry
	return t != null and t.worn == who and p != null and p.left(kind) > 0 and Foods.has(kind) and t.things.size() < Trug.MOST


func _do_stock(who: int, id: int, kind: String, n: int, data: PackedByteArray) -> void:
	if not _may_stock(who, id, kind, n, data):
		return
	var at := (kitchen.get_node("Pantry") as Pantry).dips(kind, n)
	if at.origin == Vector3.INF:
		return
	_throw(kind, at, kitchen.thing(id), data)
	(kitchen.thing(id) as Trug).fill_t = 0.6
	Sfx.play("grab", at.origin, 0.35, randf_range(1.0, 1.2))


## something from your hand goes in
func _may_put_in(_who: int, id: int, thing: int) -> bool:
	return kitchen.thing(id) is Trug and kitchen.thing(thing) != null and Trug.likes(kitchen.thing(thing), kitchen)


func _do_put_in(who: int, id: int, thing: int) -> void:
	if not _may_put_in(who, id, thing):
		return
	var it := kitchen.thing(thing)
	_throw(it.kind, it.drawn(), kitchen.thing(id), it.pack() if it.card.get("trug", false) else PackedByteArray())
	kitchen.remove_item(thing)


## one out of it, into your hand; or tipped out: then it falls from `at`
func _may_take_out(_who: int, id: int, kind: String, _data: PackedByteArray, _new: int, _at: Transform3D, _v: Vector3) -> bool:
	var t := kitchen.thing(id) as Trug
	return t != null and t.things.any(func(e: Dictionary) -> bool: return e.kind == kind)


func _do_take_out(who: int, id: int, kind: String, data: PackedByteArray, new: int, at: Transform3D, v: Vector3) -> void:
	var t := kitchen.thing(id) as Trug
	if t == null:
		return
	t.pop(kind)
	var it := _real(who, kind, data, new, at)
	if v != Vector3.ZERO:
		if who == kitchen.me():
			it.fly(v, Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2)))
			var was := it.angular_damp                       # it comes out of a heap and goes into one: a tomato doesn't roll away over the table by itself
			it.angular_damp = 9.0
			it.create_tween().tween_callback(func() -> void: it.angular_damp = was).set_delay(2.5)
		else:
			var p := at.origin
			p.y = kitchen.top_at(Vector2(p.x, p.z)) + 0.015
			t.tip_at(tipped(p, t.global_basis.x if t._held_t > 0.0 else -kitchen.cooks[who].facing().x if kitchen.cooks.has(who) else Vector3.LEFT))
		if t.things.size() % 2 == 0:
			Sfx.play("tumble", at.origin, 0.5, randf_range(0.9, 1.15))


## A basket tipped out over this place: whatever of it hangs lowest, its rim or its handle, is just above it. `side`: to which side it is held
static func tipped(over: Vector3, side: Vector3, much := 1.0) -> Transform3D:
	side.y = 0.0
	side = side.normalized()
	var to := -side                                          # it empties over its long side
	var up := (Vector3.UP * cos(1.95 * much) + to * sin(1.95 * much)).normalized()
	var z := Vector3.UP.cross(side).normalized()
	var x := up.cross(z).normalized()
	var b := Basis(x, up, x.cross(up))
	var low := 0.0
	for p: Vector3 in [Vector3(0.125, 0, 0), Vector3(0.150, 0.14, 0), Vector3(0.142, 0.16, 0), Vector3(0.115, 0.28, 0), Vector3(0.10, 0.32, 0), Vector3(0, 0.372, 0)]:
		low = minf(low, minf((b * p).y, (b * (p * Vector3(-1, 1, 1))).y) - 0.012)
	return Transform3D(b, over + side * 0.20 * much - Vector3.UP * low)


## everything back, a fresh morning
func tidy() -> void:
	act("start", [])


func _do_start(_who: int) -> void:
	for i in hooks.size():
		var t := kitchen.thing((TRUGS + SADDLE)[i]) as Trug
		if t:
			t.things.clear()
			t._dirty = true
			t.lay(hung(i), true, i)
	grow(day)


## is there something to take on the ground this cook looks at?
func _finds_there(c: Cook) -> bool:
	var way := c.gaze() * Vector3.FORWARD
	if way.y > -0.5:
		return false
	var low := Clearing.high(c.place)
	var at := c.head + way * ((c.head.y - low) / -way.y)
	return plant_near(at, 0.55, c.place)[0] >= 0 or on_floor(at, 0.45, c.place)


## do sticks lie there?
func on_floor(at: Vector3, round_: float, feet: Vector2) -> bool:
	var w := kitchen.get_node_or_null("Woods") as Woods
	return w != null and w.twigs != null and w.twigs.near(at, round_, feet) >= 0


# ---------------------------------------------------------------- flying into the basket, only for the eye

## `wait`: it still lies there so long, seconds
func _throw(kind: String, from: Transform3D, to: Trug, data := PackedByteArray(), wait := 0.0) -> void:
	var e := to.add(kind, data, true)
	var n := MeshInstance3D.new()
	n.mesh = model(kind).mesh
	n.material_override = model(kind).mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)
	n.global_transform = from
	_air.append({n = n, from = from.orthonormalized(), to = to, e = e, t = -wait, long = clampf(0.20 + from.origin.distance_to(to.global_position) * 0.14, 0.22, 0.40)})


func _process(dt: float) -> void:
	for c: Cook in kitchen.cooks.values():
		var t := trug_of(c.peer)
		if t:
			t.aside = move_toward(t.aside, 1.0 if _finds_there(c) else 0.0, dt * 3.5)
			t.fill_t = maxf(0.0, t.fill_t - dt)
			t.fills = move_toward(t.fills, 1.0 if t.fill_t > 0.0 else 0.0, dt * 4.0)
		c.burden = Trug.arm_place(c, t.tucked(c), t.aside, smoothstep(0.0, 1.0, t.fills)) if t else null
	for t in trugs():
		if t.hooked:                                         # its hook may be on its way with the whole wagon
			t.hangs_at(hung(t.hook))
		elif t.worn == 0 and t.things.is_empty() and t.id > TRUGS[HOOKS.size() - 1] and kitchen.host():
			_back(t, dt)
		t.frame(dt)
		if t.worn and kitchen.host() and not kitchen.cooks.has(t.worn):      # its cook has left the game
			var p := t.global_position
			act("lay", [t.id, Transform3D(Basis(), Vector3(p.x, Clearing.high(Vector2(p.x, p.z)), p.z)), false])
	for a in _air.duplicate():
		a.t += dt
		if a.t < 0.0:
			continue
		var s: float = minf(1.0, a.t / a.long)
		var gone: bool = not is_instance_valid(a.to) or not a.to.has_place(a.e)
		if not gone:
			var goal: Transform3D = a.to.global_transform * a.to.place(a.e)
			var g: Transform3D = a.from.interpolate_with(goal, smoothstep(0.0, 1.0, s))
			g.origin.y += 0.20 * 4.0 * s * (1.0 - s)
			var squash := 1.0 + 0.25 * sin(s * PI * 3.0) * (1.0 - s)         # it has just come loose
			a.n.global_transform = Transform3D(g.basis.scaled(Vector3(2.0 - squash, squash, 2.0 - squash).lerp(Vector3.ONE, 0.35)), g.origin)
		if s >= 1.0 or gone:
			_air.erase(a)
			a.n.queue_free()
			if not gone:
				a.to.landed(a.e)
				Sfx.play("into_trug", a.to.global_position + Vector3.UP * 0.1, 0.5, randf_range(0.9, 1.15))
	_sky_in -= dt
	if _sky_in < 0.0:
		_sky_in = 0.5
		_with_the_sky()
	if _hand_t > 0.0:
		_hand_t -= dt
		for k: String in ["Wild_Mint", "Wild_Thyme", "Wild_Wild_Garlic", "Wild_Sorrel"]:
			if _models.has(k):
				var v: Vector4 = _models[k].mat.get_shader_parameter("hand")
				v.w = clampf(_hand_t / 0.25, 0.0, 1.0)
				_models[k].mat.set_shader_parameter("hand", v)
	var f := kitchen.flat
	if knob.skin.visible and (f == null or f.over != knob or f.working()):
		knob.skin.visible = false


## an empty one of the pantry's that somebody left standing somewhere
func _back(t: Trug, dt: float) -> void:
	for c: Cook in kitchen.cooks.values():
		if c.place.distance_to(Vector2(t.global_position.x, t.global_position.z)) < 3.0:
			t.left = 0.0
			return
	t.left += dt
	if t.left > FORGOTTEN:
		t.left = 0.0
		var all := range(FIXED - 1, -1, -1)
		if t.id in SADDLE:
			all = range(FIXED, hooks.size())
		for i: int in all:
			if free_hook(i):
				act("lay", [t.id, hung(i), true])
				return


func _exit_tree() -> void:
	_models.clear()


# ---------------------------------------------------------------- friends who come later

# ---------------------------------------------------------------- strewing the leaves of a bunch, see strew/strew.gd

## what hangs on a bunch, in grams, and how it falls
const LEAVES := {
	mint = {dry = "mint", grain = "leaf", pinch = 4.0, dust = Color(0.20, 0.42, 0.14), grams = 14.0},
	thyme = {dry = "thyme", grain = "leaf", pinch = 2.0, dust = Color(0.36, 0.47, 0.26), grams = 9.0},
	sumac = {dry = "sumac", grain = "powder", pinch = 2.0, dust = Color(0.52, 0.11, 0.12), grams = 10.0},
}


func strews(it: Item) -> Dictionary:
	if not LEAVES.has(it.kind) or it is Food and it.cuts > 0:
		return {}
	var l: Dictionary = LEAVES[it.kind].duplicate()
	l.left = float(it.get_meta("leaves", l.grams))
	return l


func strewed(it: Item, grams: float) -> void:
	if not LEAVES.has(it.kind):
		return
	var all: float = LEAVES[it.kind].grams
	var was: float = it.get_meta("leaves", all)
	it.set_meta("leaves", was - grams)
	if was - grams <= 0.001:
		kitchen.vanish.call_deferred(it)
	elif ceili(was / all * 6.0) != ceili((was - grams) / all * 6.0):
		act("thin", [it.id, was - grams])


## a bunch has only so many leaves left: it gets thinner
func _do_thin(_who: int, id: int, left: float) -> void:
	var it := kitchen.thing(id)
	if it and LEAVES.has(it.kind):
		it.set_meta("leaves", left)
		var s := lerpf(0.45, 1.0, clampf(left / LEAVES[it.kind].grams, 0.0, 1.0))
		it.skin.scale = Vector3(s, s, 1) if it.kind != "sumac" else Vector3(s, 1, s)


func pack() -> Dictionary:
	return {day = day, hazel = hazel.there if hazel else PackedByteArray(), all = patches.map(func(p: WildPatch) -> Array: return [p.there, p.open, p.shakes])}


func unpack(w: Dictionary) -> void:
	grow(int(w.day))
	if hazel and w.hazel.size() == hazel.there.size():
		hazel.there = w.hazel.duplicate()
		hazel.draw()
	for i in mini(patches.size(), w.all.size()):
		for from: Vector2 in w.all[i][2]:
			patches[i].shake(from, true)
		var t: PackedByteArray = w.all[i][0]
		if t.size() == patches[i].there.size():
			patches[i].there = t.duplicate()
			patches[i].open = (w.all[i][1] as PackedByteArray).duplicate()
			patches[i].draw()
