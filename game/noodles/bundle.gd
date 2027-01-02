class_name NoodleBundle
extends Item
## A bundle of noodles, all of them one thing: nobody carries noodles one by one. Between two hands it grows longer and thinner,
## in one hand it hangs, on a table or in a bowl it lies in loose circles, in water it swims.

const HAND := Vector3(0, -0.045, -0.030)      # where a rope goes through a closed hand
const ROPE := 0.50               # metres of rope the lump is rolled out to before it is lifted
const NEST := {count = 30, long = 0.46, grams = 90.0, wide = 5.0}      # dry ones out of a box, flat as ribbons: 1.2 mm thick and 6 wide
const PALMS := 0.62              # how far apart the hands lie on it, as a share of that

enum { ROLLED, HELD, GIVEN }     # what a cook does with it: it lies under both hands, an end in each, both ends in the left

var count := 1                   # how many noodles
var long := 0.3                  # metres each
var grams := 150.0:              # of dough
	set(v):
		grams = v
		mass = maxf(0.002, v * 0.001)
var salt := 0.0                  # grams in it
var eaten := 0.0                 # how much of it has been eaten with the fingers, 0 to 1
var flour := 0.0                 # 0..1 dry flour on it
var wide_ := 1.0                 # cut ones are wider than thick
var cooked := 0.0                # 0 raw, 1 done, 2 a mush
var wet := 0.0                   # 0..1 it has been in water
var brown := Vector2.ZERO        # as in Browning: fried in a pan they get golden and crisp. Its underside, its top
var puller := 0                  # the cook who has it between both hands
var stage := HELD
var on := 0                      # number of what it lies in, or of the sticks it hangs on
var _rode := false
var out := 99.0                  # seconds since it came out of the water: it drips and steams
var strands: Strands
var _how := ""                   # hands, hand, lies, in: what its strings are doing
var _t := 0.0                    # seconds since that began
var _turn := 0.0
var _slapped := 0.0
var _was := Vector3.ZERO         # where the hand was a frame ago
var _dressed := []


func _dress() -> void:
	card = Cards.all[kind]
	if white():
		count = NEST.count
		long = NEST.long
		grams = NEST.grams
		wide_ = NEST.wide
	ShapeMath.add_bodies(card.solid, self)
	skin = MeshInstance3D.new()                              # nobody sees this one: it only says how big the bundle is
	var c := CylinderMesh.new()
	c.top_radius = 0.062
	c.bottom_radius = 0.062
	c.height = 0.034
	c.radial_segments = 6
	c.rings = 1
	var m := ArrayMesh.new()
	var a := c.get_mesh_arrays()
	for i in a[Mesh.ARRAY_VERTEX].size():
		a[Mesh.ARRAY_VERTEX][i] += Vector3(0, 0.017, 0)
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	skin.mesh = m
	if white():                                              # in a basket and in a shop it is a nest of one piece, see Gather.model
		skin.free()
		skin = Paint.part(card.file, card.model)
		skin.material_override = Paint.mat(card.paint, 0.0)
	skin.layers = 0
	add_child(skin)
	_wide = 0.062
	strands = Strands.new()
	add_child(strands)
	_body = MeshInstance3D.new()
	_body.mesh = _mound()
	var b := ShaderMaterial.new()
	b.shader = preload("res://noodles/body.gdshader")
	b.render_priority = 102                                  # after the ink, before its strands
	_body.material_override = b
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.custom_aabb = AABB(Vector3(-0.16, -0.05, -0.16), Vector3(0.32, 0.25, 0.32))
	_body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_body.top_level = true
	_body.visible = false
	add_child(_body)


var _body: MeshInstance3D        # what one sees between the noodles on top, in a bowl
static var _net: ArrayMesh


## a round net, 1 from its middle to its edge
static func _mound() -> ArrayMesh:
	if _net:
		return _net
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	const K := 16
	var rs := [0.0, 0.35, 0.65, 0.85, 1.0]
	for r: float in rs:
		for k in K:
			s.set_normal(Vector3.UP)
			s.add_vertex(Vector3(cos(TAU * k / K), 0, sin(TAU * k / K)) * r)
	for i in rs.size() - 1:
		for k in K:
			var a := i * K + k
			var b := i * K + (k + 1) % K
			for j: int in [a, a + K, b, b, a + K, b + K]:
				s.add_index(j)
	_net = s.commit()
	return _net


## metres across one of them
func thick() -> float:
	return sqrt(4.0 * grams / 1.15e6 / (PI * maxf(count, 1.0) * maxf(long, 0.05) * wide_))


## and as it looks: they drink while they cook
func plump() -> float:
	return thick() * (1.0 + 0.50 * smoothstep(0.1, 1.2, cooked))


## for the cooking: thin ones are done sooner
func thin() -> float:
	return thick() * 3.2


## those made of rice: dry ones out of a box
func white() -> bool:
	return kind == "rice_noodles"


## as they come: dry and hard. One carries the whole nest, nothing of it hangs down. Water makes them soft
func stiff() -> bool:
	return white() and wet < 0.1 and cooked < 0.1


func set_cooked(done: float) -> void:
	cooked = done


## it fries. A nest that lies there gets dark below and stays pale on top until somebody tosses it
func look(done: float, by: PackedFloat32Array) -> void:
	cooked = done
	var round_ := (by[0] + by[2] + by[3] + by[5]) * 0.25
	brown = Vector2(maxf(by[4], round_), maxf(by[1], round_))
	brown += Vector2(brown.y, brown.x) * 0.15
	if brown.x + brown.y > 0.04:
		wet = minf(wet, 1.0 - minf(maxf(brown.x, brown.y) * 2.0, 0.7))


## between two hands, or in something: nothing falls and nobody has to be told where it is
func settle() -> void:
	if on != 0 or _rode:                                     # else it may lie in a pan: that moves it, see pan/frying.gd
		afloat = on != 0
		by_spoon = on != 0
	_rode = on != 0
	super()
	if puller or on:
		collision_layer = 0
		collision_mask = 0
		freeze = true


## what hangs on the sticks doesn't fly by: no free hand snatches it out of the air
func pace() -> Vector3:
	return Vector3.ZERO if puller or on else super()


func _physics_process(dt: float) -> void:
	if puller:
		quiet = 9.0
		return
	super(dt)


func pack() -> PackedByteArray:
	return var_to_bytes([count, long, grams, salt, flour, wide_, cooked, wet, puller, on, stage, brown])


func unpack(data: PackedByteArray) -> void:
	var a: Variant = bytes_to_var(data)
	if not a is Array or a.size() < 11:
		return
	count = clampi(a[0], 1, 2048)
	long = clampf(a[1], 0.05, 3.0)
	grams = clampf(a[2], 1.0, 5000.0)
	salt = a[3]
	flour = a[4]
	wide_ = clampf(a[5], 1.0, 12.0)
	cooked = a[6]
	wet = a[7]
	puller = a[8]
	on = a[9]
	stage = a[10]
	brown = a[11] if a.size() > 11 else Vector2.ZERO
	while strands.live < mini(count, Strands.G):
		strands.live = mini(strands.live * 2, Strands.G)
	settle()


# ---------------------------------------------------------------- what its strings do, every frame

func _now(how: String) -> void:
	if how == _how:
		return
	strands.heavy = 9.8
	strands.bounce = 0.0
	strands.stiff = 0.10
	strands.air = 1.1
	strands.layers = Item.IN_A_POT | 4 if how == "in" else 1      # the coals are under the pot: they made noodles in it yellow
	_body.layers = strands.layers
	_how = how
	_t = 0.0


func _process(dt: float) -> void:
	_t += dt
	_body.visible = on != 0 and _how == "in" and count > 20 and _t > 0.35
	if puller:
		_between(dt)
	elif holders and not stiff():
		_hang(dt)
	elif on == 0 or stiff() and holders:
		_rest(dt)
	else:
		var it := kitchen.thing(on)
		if it is NoodleSticks:
			_lifted(it, dt)
		elif it:
			_lie_in(it, dt)
		elif kitchen.host():                                 # what it lay in is gone
			Noodles.at(kitchen).say("lay", [id, Transform3D(Basis(), global_position)])
	out = minf(out + dt, 99.0)
	_look()


## metres: how big a ball it would be, half
func ball() -> float:
	return pow(3.0 * grams / 1.15e6 / (4.0 * PI), 1.0 / 3.0)


## a lump is this long when it is laid down to be rolled
func lump() -> float:
	return minf(ball() * 2.5, ROPE * 0.6)


## between the two hands of a cook
func _between(dt: float) -> void:
	var c: Cook = kitchen.cooks.get(puller)
	if c == null:
		return
	var a := c.hands[1].shown                                # the left one
	var b := c.hands[0].shown
	strands.global_transform = Transform3D()
	if stage == ROLLED:
		_roll(a.origin, b.origin)
		return
	var from := a * HAND
	var to := b * HAND
	if _how != "hands":
		var lay := _how == "rolled"
		if _how == "lies":
			strands.move_to(Transform3D())
		_now("hands")
		if not lay:
			strands.live = mini(count, Strands.PULLED)
			strands.stretch(from, to, 0.02)
	var half := thick() * 0.5
	strands.ground = kitchen.top_at(Vector2(from.x + to.x, from.z + to.z) * 0.5) + 0.002 + maxf(half, _rope() * 0.35)
	strands.stiff = lerpf(0.07, 0.30, smoothstep(0.005, 0.016, half))
	strands.bounce = 0.40
	strands.heavy = 15.0                                     # it is swung, not only dropped
	var firm := smoothstep(0.0, 0.16, _t)
	var side := maxf(_rope(), half * (2.1 if count > 1 else 0.0))
	if stage == GIVEN:
		var x := a.basis.x.normalized()
		strands.swing(dt, [[0, from - x * 0.015, a.basis.z * side, firm, -1], [Strands.N - 1, from + x * 0.040, a.basis.z * side, firm, 1]])
	else:
		var apart := from.distance_to(to)
		long = maxf(long, apart * 1.05)                      # it gives, and hangs through a little all the same
		strands.long = long
		strands.swing(dt, [[0, from, a.basis.z * side, firm], [Strands.N - 1, to, b.basis.z * side, firm]])
	strands.long = long
	strands.draw()
	strands.shadow_on(strands.ground - half)
	global_position = (from + to) * 0.5
	_slapped += dt
	if strands.fall > 0.8 and _slapped > 0.30:
		_slapped = 0.0
		Noodles.at(kitchen).slap(strands.fell_at, strands.fall * 0.6, flour, a.basis.x)
		flour = minf(flour + 0.10, 0.85)


## Under both palms on the table: the further they are apart, the longer it is, and it turns as they go to and fro
func _roll(a: Vector3, b: Vector3) -> void:
	var mid := (a + b) * 0.5
	var x := ((b - a) * Vector3(1, 0, 1))
	var apart := x.length()
	x = x.normalized()
	var z := x.cross(Vector3.UP)
	if _how != "rolled":
		_now("rolled")
		strands.live = 1
		_was = mid
	long = clampf(apart / PALMS, lump(), ROPE * 1.05)
	var by := (mid - _was).dot(z) * 0.5                      # it rolls half as far as the hands do
	var middle := _was + (mid - _was) - z * by
	middle.y = kitchen.top_at(Vector2(mid.x, mid.z))
	var r := rope_r()
	for i in Strands.N:
		var t := strands.place(i)
		strands.p[i] = middle + x * (t - 0.5) * long + Vector3.UP * r * 0.96
		strands.v[i] = Vector3.ZERO
	rolled = by / r
	strands.long = long
	strands.tell("rolled", rolled)
	strands.draw()
	strands.shadow_on(middle.y)
	global_position = middle


var rolled := 0.0


## still a lump: 1, a rope: 0
func _bulge() -> float:
	return 1.0 - smoothstep(lump(), ROPE * 0.92, long) if _how == "rolled" else 0.0


## half as thick as it is in the middle
func rope_r() -> float:
	return thick() * 0.5 * lerpf(1.0, 1.2247, _bulge())


## how thick the whole rope of them is, half
func _rope() -> float:
	return 0.0 if count == 1 else minf(thick() * sqrt(float(count) * wide_) * 0.62, 0.034)


## the right hand has the loop: twice as many from here on
func folded() -> void:
	count *= 2
	strands.split()
	long = strands.long
	stage = HELD
	_t = 0.0


## over one hand: in two loops
func _hang(dt: float) -> void:
	var h := holders[0]
	var g := drawn() * Vector3(0, 0.026, 0)
	if _how != "hand":
		if _how == "lies" or _how == "in" or _how == "":
			strands.move_to(Transform3D())
			if _how == "":
				strands.stretch(g, g + Vector3.DOWN * 0.1)
		_now("hand")
		strands.v.fill(Vector3.ZERO)
		_was = g
	strands.global_transform = Transform3D()
	strands.long = long
	strands.ground = kitchen.top_at(Vector2(g.x, g.z)) + 0.004
	if kitchen.table_gap(Vector2(g.x, g.z)) > 0.0:
		strands.ground = 0.0
	var firm := smoothstep(0.0, 0.32, _t)
	strands.air = lerpf(18.0, 1.1, smoothstep(0.25, 0.9, _t))      # gathered up, not flung about
	var side := h.shown.basis.x.normalized()
	var way := side * maxf(_rope(), 0.012) * 1.1
	strands.swing(dt, [[0, g, way, firm], [Strands.N / 2, g, way, firm], [Strands.N - 1, g, way, firm]], (g - _was) * lerpf(1.35, 1.0, smoothstep(0.3, 0.7, _t)))
	_was = g
	strands.draw()
	strands.shadow_on(strands.ground - 0.004, 0.22)      # all of them over one spot


## on the table: a loose nest that goes along with the thing itself
func _rest(dt: float) -> void:
	if _how != "lies":
		if _how == "":
			strands.global_transform = drawn()
			strands.lie(9.0, _nest(), 0.002, _high(), 0.0, 99.0)
		else:
			strands.move_to(drawn())
		_now("lies")
		strands.widen(count)
	strands.global_transform = drawn()
	strands.shadow_on(drawn().origin.y if holders.is_empty() else -INF)
	if _t < 1.2:
		strands.long = long
		strands.lie(dt, _nest(), 0.002, _high(), 0.0, lerpf(6.0, 14.0, _t))
		strands.draw()


## how far out it lies, and how high: by how much dough there is
func _nest() -> Vector2:
	return Vector2.ONE * clampf(0.074 * pow(grams / 150.0, 0.36), 0.05, 0.13) * (1.0 if not stiff() else 0.92)


func _high() -> float:
	return clampf(0.030 * pow(grams / 150.0, 0.30), 0.012, 0.055)


## millilitres it takes up: cooked noodles have drunk
func room() -> float:
	return grams / 1.15 * (1.0 + 0.9 * clampf(cooked, 0.0, 1.4))


## In a pot or a bowl. Raw it sinks, done it comes up: that is how one sees it. In a bowl it is a nest that looks out of the broth
func _lie_in(v: Item, dt: float) -> void:
	inside = v
	var at_ := v.drawn()
	var h := Hollow.of(v)
	var first: Dictionary = v.card.solid[0]
	var low: float = h.bottom if h else float(first.get("floor", 0.0))
	if _how != "in":
		if _how == "":
			strands.global_transform = at_
		else:
			strands.move_to(at_)
		_t = 0.0 if _how else 9.0
		_how = "in"
		strands.widen(count)
		_wall_of(h, float(first.wall[-1][0]) if first.has("wall") else 0.1, low)
		strands.shadow_on(-INF)
		_level = -INF
	strands.global_transform = at_
	_body.global_transform = at_
	global_transform = at_ * Transform3D(Basis(), Vector3(0, low, 0))
	if at_.basis.y.y < 0.30 and kitchen.host():              # it was turned over: out they slide
		Noodles.at(kitchen).say("lay", [id, Transform3D(Basis(), at_ * Vector3(0, h.brim.y if h else 0.08, 0) + Vector3.DOWN * 0.02)])
		return
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	var level := -INF
	var stir := 0.0
	var boil := 0.0
	if soups and soups.wet(v) and soups.tops.has(v.id):
		level = soups.tops[v.id].high - at_.origin.y
		if soups.flows.has(v.id):
			stir = soups.flows[v.id].turn
		boil = smoothstep(84.0, 99.0, soups.brews[v.id].heat)
		var c: Color = soups.brews[v.id].colour()
		if absf(c.r - _soup.r) + absf(c.g - _soup.g) + absf(c.b - _soup.b) > 0.01:
			_soup = c
			strands.tell("soup", c)
			strands.tell("cloud", soups.brews[v.id].cloud())
		wet = 1.0
	var high := (h.level(minf(room() / 0.50, h.room * 1.1), 0.0) if h else low + 0.04) + 0.004
	if h and room() / 0.50 > h.room:
		high += 0.02
	var up := 0.0
	var out_ := 0.013 if v.round_part() < Toppings.WIDEST else 0.004      # so far they look out of the broth
	if level + out_ > high + 0.004:                                         # more water than noodles
		up = maxf(0.0, level + out_ - high) * smoothstep(0.25, 0.85, cooked) + maxf(0.0, level - 0.03 - high) * (1.0 - smoothstep(0.25, 0.85, cooked)) * 0.8
	_turn += stir * 0.8 * dt + boil * 0.10 * dt * sin(_now_s * 0.31)
	_now_s += dt
	_shaken = maxf(0.0, _shaken - dt * 2.6)
	if _shaken <= 0.0 and _t > 1.8 and absf(level - _level) < 0.0004 and absf(stir) < 0.02 and boil < 0.02 and absf(up - _up) < 0.0004 and absf(high - _was_high) < 0.0004:
		return
	_level = level
	_was_high = high
	_up = lerpf(_up, up, 1.0 - exp(-2.0 * dt)) if _t > 0.5 else up
	var wide := Vector2(h.at(low + 0.004 + _up) * 0.76 if h else float(first.wall[0][0]) * 0.93, (h.at(minf(high + _up, h.brim.y)) if h else float(first.wall[-1][0])) * 0.93)
	strands.long = long
	_dome = Vector3(low + 0.003 + _up, high + _up, wide.y)
	strands.lie(dt, wide, low + 0.003 + _up, high + _up, _turn, lerpf(2.0, 11.0, smoothstep(0.05, 0.9, _t)), 0.0045 * boil + 0.004 * _shaken * sin(_shaken * 9.0), _now_s * (1.0 + 4.0 * _shaken))
	strands.soaked(level)
	strands.draw()
	var m: ShaderMaterial = _body.material_override
	m.set_shader_parameter("dome", _dome * Vector3(1, 1, 0.97))
	m.set_shader_parameter("turn", _turn)


## what they lie in: the noodles rest on its wall
func _wall_of(h: Hollow, wide: float, low: float) -> void:
	var w := PackedVector2Array()
	if h:
		for q in h.wall:
			if w.size() < 8 and (w.is_empty() or q[0] > w[-1].x + 0.0004):      # a wall that leans in again bears nothing
				w.append(Vector2(q[0], maxf(q[1], low)))
	else:
		w = PackedVector2Array([Vector2(0.0, low), Vector2(wide, low)])
	strands.shape("least", low)
	var m: ShaderMaterial = _body.material_override
	strands.shape("walls", w.size())
	m.set_shader_parameter("walls", w.size())
	w.resize(8)
	strands.shape("wall", w)
	m.set_shader_parameter("wall", w)


## how high they stand in their bowl, so far from its middle
func crest(r: float) -> float:
	return 0.008 + lerpf(_dome.x, _dome.y, 0.98 * (1.0 - minf(r * r / maxf(_dome.z * _dome.z, 1e-6), 1.0) * 0.45))


## something was laid on them
func nudge(heavy: float) -> void:
	_shaken = clampf(heavy * 8.0, 0.25, 1.0)


var _shaken := 0.0
var _soup := Color.BLACK                     # what they swim in, as it was last told
var pressed := PackedFloat32Array()          # what lies on them, see Toppings
var _dome := Vector3(0.012, 0.05, 0.08)      # lowest, highest, how wide
var _level := -INF
var _up := 0.0
var _was_high := 0.0
var _now_s := 0.0


## over the sticks: loops and loose ends, dripping
func _lifted(s: NoodleSticks, dt: float) -> void:
	inside = null
	var at_ := s.drawn()
	var g := at_ * Vector3(0, 0.0, 0.030)
	if _how != "sticks":
		if _how == "":
			strands.stretch(g, g + Vector3.DOWN * 0.1)
			strands.global_transform = Transform3D()
		else:
			strands.move_to(Transform3D())
		_now("sticks")
		strands.shadow_on(-INF)
		_was = g
	strands.global_transform = Transform3D()
	strands.long = minf(long, 0.78)
	strands.ground = kitchen.top_at(Vector2(g.x, g.z)) + 0.004 if kitchen.table_gap(Vector2(g.x, g.z)) <= 0.0 else 0.0
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	var pot := kitchen.vessel_at(g, s)
	var water := -INF
	var reach := 0.0
	var middle := Vector3.ZERO
	if pot:
		middle = pot.global_position
		var h := Hollow.of(pot)
		strands.ground = middle.y + (h.bottom if h else 0.01) + 0.004
		reach = pot.round_part()
		if soups and soups.wet(pot) and soups.tops.has(pot.id):
			water = soups.tops[pot.id].high
	var firm := smoothstep(0.0, 0.22, _t)
	var way := at_.basis.z.normalized() * 0.026
	var q := Strands.N / 4
	strands.swing(dt, [[q, g, way, firm], [Strands.N - 1 - q, g, way, firm]], g - _was if _t > 0.4 else Vector3.ZERO, water, reach, middle)
	_was = g
	strands.soaked(water, reach, middle)
	strands.draw()
	global_transform = Transform3D(Basis(), g)
	if water > g.y - 0.10:
		out = 0.0
	if wet > 0.0 and out < 5.0 and soups:
		_drip += dt * lerpf(26.0, 2.0, smoothstep(0.0, 4.0, out))
		while _drip > 1.0:
			_drip -= 1.0
			var i := (randi() % strands.live) * Strands.N + (0 if randf() < 0.4 else Strands.N - 1 if randf() < 0.6 else Strands.N / 2)
			if strands.p[i].y > water + 0.01:
				soups.drops.drop(strands.p[i], strands.v[i] * 0.3, randf_range(0.0018, 0.0034), Color(0.62, 0.66, 0.62))
				if randf() < 0.12:
					Sfx.play("drip", strands.p[i], 0.25)


var _drip := 0.0


func _look() -> void:
	var now := [count, snappedf(thick(), 0.0001), snappedf(_rope(), 0.001), snappedf(cooked, 0.02), brown.snappedf(0.02), snappedf(wet, 0.05), snappedf(flour, 0.02), _how, stage, skin.material_overlay != null, strands.live]
	if now == _dressed:
		return
	_dressed = now
	strands.dress(count, plump(), wide_)
	var nested := _how == "lies" or _how == "in"
	strands.shape("spread", 0.017 if nested else 0.014 if _how == "sticks" else _rope())
	strands.shape("pinch", Vector3.ZERO if nested or _how == "sticks" else Vector3(1, 0, 1) if _how == "hands" else Vector3.ONE)
	strands.shape("loose", 1.0 if nested or _how == "sticks" else 0.0)
	if _how != "in":
		strands.shape("least", 0.001 if _how == "lies" else -999.0)
		strands.shape("walls", 0)
	strands.shape("bulge", _bulge())
	strands.shape("tip", clampf(thick() / long, 0.0, 1.0) if count == 1 else 0.0)
	strands.shape("uneven", 0.10 * smoothstep(0.006, 0.02, thick()))
	strands.tell("long_", long)
	strands.tell("flour", flour * (1.0 - wet))
	strands.tell("wet", wet)
	var raw := Color(0.80, 0.70, 0.52)
	var done := Color(0.90, 0.70, 0.36)
	var mush := Color(0.80, 0.70, 0.50)
	if white():
		raw = Color(0.77, 0.77, 0.73)
		done = Color(0.78, 0.775, 0.745)
		mush = Color(0.74, 0.73, 0.69)
	var c := raw.lerp(done, smoothstep(0.1, 1.0, cooked)).lerp(mush, smoothstep(1.2, 2.0, cooked))
	strands.tell("colour", c)
	strands.tell("pale", 1.0 if white() else 0.0)
	strands.tell("brown", brown if nested else Vector2.ONE * (brown.x + brown.y) * 0.5)
	(_body.material_override as ShaderMaterial).set_shader_parameter("colour", c)
	(_body.material_override as ShaderMaterial).set_shader_parameter("fine", maxf(plump(), 0.0022))
	(_body.material_override as ShaderMaterial).set_shader_parameter("pale", 1.0 if white() else 0.0)
	strands.tell("clear", smoothstep(0.2, 1.0, cooked) * (1.0 - smoothstep(0.1, 0.5, (brown.x + brown.y) * 0.5)))
	strands.tell("lit", 0.35 if skin.material_overlay else 0.0)


## how far it hangs down from the hand
func drops() -> float:
	return 0.20 if not stiff() else 0.02
