class_name Catch
extends Item
## A fish out of the water, with the little felt hood still stuck on its front. It has no face, and nobody ever sees one:
## when a cook pulls the hood off, the front comes off with it.
## It hangs and flaps on the line, slips out of hands, and hops back to the water if one lets it lie on the jetty.

const FIT := {catch_small = Vector3(0.32, 0.25, 0.42), catch_middle = Vector3(0.62, 0.52, 0.72), catch_big = Vector3.ONE, catch_old = Vector3.ONE, catch_grand = Vector3(1.12, 0.92, 1.30), catch_giant = Vector3.ONE}      # the hood on each
const FOODS := {catch_small = "small_fish", catch_middle = "bunni", catch_big = "carp", catch_old = "carp", catch_grand = "shabbout", catch_giant = "mangar_front"}      # what is left without it: the seafood part's
const HATS := {catch_old = "Helmet", catch_giant = "Cauldron"}                   # who has something else on its head, and what it hangs by
const LOOPS := {catch_old = Vector3(0.010, -0.004, -0.285), catch_giant = Vector3(0.004, 0.0, -0.288)}
const HOODS := [Color("a0523c"), Color("8a8f4c"), Color("a98a4c"), Color("5d6f7a")]
static var _felts := {}

var fishing: Fishing
var hood: MeshInstance3D
var hooded := true
var life := 1.0                  # how lively it still is
var long := 0.42
var fit := Vector3.ONE
var _m := ShaderMaterial.new()
var _hm := ShaderMaterial.new()
var _beat := randf() * 6.0
var _burst := 0.0                # seconds it flaps on
var _calm := 0.4                 # seconds until it flaps again
var _curl := Vector2.ZERO        # radians a metre, and how fast that changes
var _side := 1.0
var _spin := 0.0                 # which way its belly hangs
var pail: Item                   # the vessel it stands in, head down
var place := 0                   # which place in there
var _held_for := 0.0
var _hop := 0.6                  # seconds until it hops again
var _ground := 0.0               # seconds nobody came for it

const SLIPS := {catch_small = INF, catch_middle = 5.0, catch_big = 4.0, catch_old = 3.0, catch_grand = 3.5, catch_giant = INF}      # seconds two mittens can hold it while it is lively


## felt, not wet skin
static func felt(tint: Color) -> ShaderMaterial:
	if not _felts.has(tint):
		var m := ShaderMaterial.new()
		m.shader = preload("res://fishing/fish.gdshader")
		m.set_shader_parameter("paint", load("res://fishing/art/tackle.png"))
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("wet", 0.12)
		_felts[tint] = m
	return _felts[tint]


func _dress() -> void:
	super()
	long = card.long
	fit = FIT[kind]
	var much: Vector3 = card.get("stretch", Vector3.ONE)
	skin.scale = much
	_m.shader = preload("res://fishing/fish.gdshader")
	_m.set_shader_parameter("paint", load(card.paint))
	_m.set_shader_parameter("body_long", long / much.z)
	_m.set_shader_parameter("tint", Color(0.72, 0.70, 0.60) if kind == "catch_old" else Color.WHITE)
	skin.material_override = _m
	hood = Paint.part("res://fishing/art/tackle.glb", HATS.get(kind, "Hood_Shut"))
	_hm = felt(Color.WHITE).duplicate()
	_hm.set_shader_parameter("along", -long * 0.5 / fit.z)
	_hm.set_shader_parameter("body_long", long / fit.z)
	hood.material_override = _hm
	hood.transform = Transform3D(Basis.from_scale(fit), Vector3(0, 0, -long * 0.5))
	wear(id % HOODS.size())
	add_child(hood)
	for m in [skin, hood]:
		m.extra_cull_margin = 0.2
		Mirror.shows(m)


## whose hood it is in
func wear(which: int) -> void:
	hue = which
	_hm.set_shader_parameter("tint", Color.WHITE if HATS.has(kind) else HOODS[which])


var hue := 0


## where the line is tied, in the fish's own space
func loop() -> Vector3:
	return hood.transform * (LOOPS.get(kind, FishingRod.LOOP) as Vector3)


## there is something for the kitchen under this hood
func opens() -> bool:
	return Foods.has(FOODS[kind])


## a cook pulls at its hood, 0..1: it gets longer and longer
func tug(much: float, at: Vector3) -> void:
	var t := Transform3D(Basis.from_scale(fit * Vector3(1.0 - 0.18 * maxf(much, 0.0), 1.0 - 0.18 * maxf(much, 0.0), 1.0 + 0.45 * maxf(much, 0.0))), Vector3(0, 0, -long * 0.5 - 0.02 * maxf(much, 0.0)))
	hood.transform = t
	var down := at if much >= 0.0 else Vector3.INF
	if (down == Vector3.INF) != (held_down == Vector3.INF):
		held_down = down
		if mine():
			settle()
			if down != Vector3.INF:                             # and it bumps into nothing while it is turned about
				freeze = true
				collision_layer = CARRIED
				collision_mask = 0


var flung := 0.0                 # seconds: it comes out of the water in a high arc, past the edge of the jetty and not against it
var held_down := Vector3.INF     # a hand lies on it


func _process(dt: float) -> void:
	var h := minf(dt, 0.033)
	if pail:
		_stand(dt)
	_calm -= h
	if _calm <= 0.0 and life > 0.02:
		_burst = randf_range(0.35, 0.9)
		_calm = _burst + randf_range(0.5, 1.8) / maxf(life, 0.2)
		_side = -_side
	_burst = maxf(0.0, _burst - h)
	var wild := smoothstep(0.0, 0.15, _burst) * life * (1.0 if held_down == Vector3.INF else 0.12)      # a hand lies on it: it only trembles
	_beat += h * lerpf(3.0, 34.0, wild)
	var want := _side * sin(_beat * 0.5) * 2.6 / maxf(long, 0.2) * wild + sin(_beat * 0.2) * 0.25
	_curl.y += ((want - _curl.x) * 260.0 - _curl.y * 14.0) * h
	_curl.x += _curl.y * h
	var much: Vector3 = skin.scale
	_m.set_shader_parameter("curl", _curl.x * much.z)
	_m.set_shader_parameter("beat", _beat)
	_m.set_shader_parameter("swim", long * (0.03 + 0.10 * wild) / much.x)
	if hooded:
		_hm.set_shader_parameter("curl", _curl.x * fit.z)
		_hm.set_shader_parameter("beat", _beat)
		_hm.set_shader_parameter("swim", long * (0.03 + 0.10 * wild) / fit.x)


## it throws itself about on the line
func wriggle(line: FishLine, _dt: float) -> void:
	if _burst > 0.0 and randf() < 0.22:
		var a := randf() * TAU
		line.push(Vector3(cos(a), randf() * 0.7, sin(a)) * 0.55 * life)


## it hangs by its hood: `at` the end of the line, `up` along it
func hang(at: Vector3, up: Vector3, dt: float) -> void:
	_spin += dt * (0.5 + 2.5 * sin(_beat * 0.13)) * (0.3 + life)
	if up.length() < 0.5:
		up = Vector3.UP
	var b := FishingRod._upright(up) * Basis(Vector3.UP, _spin) * Basis(Vector3.RIGHT, PI / 2)
	global_transform = Transform3D(b, at - b * loop())


# ---------------------------------------------------------------- in hands and on land

## while one hand pulls at the hood, the other one holds it by its tail
func easy_grip(side: float, near: Vector3, arm: Vector3, at := global_transform) -> Transform3D:
	return super(side, near, arm, at) if held_down == Vector3.INF else Grips._place(card.grips[0], side, Vector3(0, 0, long * 0.27), arm)


## it wriggles in the hand that holds it
func follow(dt: float) -> void:
	super(dt)
	var w := smoothstep(0.0, 0.15, _burst) * life
	if w > 0.0:
		var a := sin(_beat) * 0.10 * w
		global_transform = global_transform * Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.BACK, a * 0.6), Vector3(sin(_beat * 0.7) * 0.012 * w, 0, 0))


func hold_changed() -> void:
	_held_for = 0.0
	if holders and pail:
		_free()
	elif holders and afloat:                                 # a friend takes it off your line
		afloat = false
		for r in fishing.rods:
			if r.catch == self:
				r.on_loose(Vector3.ZERO)
	super()


## it hangs on this line from now on, and goes where that goes. Everybody works that out alike
func tie(r: FishingRod) -> void:
	ride(null)
	inside = r
	afloat = true
	settle()


func untie(v: Vector3) -> void:
	_free()
	settle()
	reset_physics_interpolation()
	if mine():
		fly(v, Vector3.ZERO)


func _free() -> void:
	pail = null
	afloat = false
	inside = null
	hood.transform = Transform3D(Basis.from_scale(fit), Vector3(0, 0, -long * 0.5))


## Never hops home to the table as other things do: it wants back into the water, and it goes there itself
func _physics_process(dt: float) -> void:
	_lost = 0.0
	super(dt)
	if flung > 0.0:
		flung -= dt
		collision_layer = 0
		collision_mask = 0
		if flung <= 0.0 or holders:
			flung = 0.0
			settle()
		return
	if not mine() or fishing == null or pail:
		return
	if holders:
		_held_for += dt
		life = maxf(0.0, life - dt * 0.010)
		if _held_for > float(SLIPS[kind]) * (0.7 + 0.6 * fposmod(id * 0.37, 1.0)) / maxf(life, 0.1) and life > 0.35 and holders[0].cook == kitchen.my_cook():
			_slip()
	elif not freeze and held_down == Vector3.INF:
		_loose(dt)


## out between your fingers
func _slip() -> void:
	var h := holders[0]
	var c := h.cook
	for o in holders.duplicate():
		if o != h and o.cook == c:
			kitchen.release(o)
	var out := c.facing() * Vector3(randf_range(-0.9, 0.9), 0, -1.3)
	kitchen.toss(h, out + Vector3.UP * 3.0, Vector3(randf_range(-6, 6), randf_range(-4, 4), randf_range(-6, 6)))
	_burst = 0.8
	Sfx.play("squish", global_position, 0.9, 1.4)
	Sfx.play("flop", global_position, 0.6, 1.1)
	Sfx.buzz(35)


func _loose(dt: float) -> void:
	var p := global_position
	var level := fishing.water_at(p)
	if level > -INF and p.y < level + 0.07 and linear_velocity.y < 0.3:      # home again
		fishing.swam_off(self)
		return
	var ground := kitchen.floor_at(Vector2(p.x, p.z), -INF)
	if level == -INF and p.y < ground - 0.05:                # squeezed into the earth by something heavier
		global_position.y = ground + 0.06
		linear_velocity = Vector3.UP
	if linear_velocity.y < 0.5:                              # into a bucket, also one that somebody holds under it
		var v := kitchen.vessel_at(p, self, 0.05)
		if v and absf(p.y - kitchen.rim_of(v)) < 0.16 and fishing.takes_fish(v, self):
			fishing.put_in(self, v)
			return
		if v and p.y < kitchen.rim_of(v) and life > 0.1:       # any other pot is too small for it, or too hot: out again
			_burst = 0.9
			linear_velocity = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 1.5 + Vector3.UP * 3.4
			angular_velocity = Vector3(randf_range(-7, 7), 0, randf_range(-7, 7))
			Sfx.play("splash" if kitchen.ask("wet", v) else "flop", p, 0.8)
			return
	_ground += dt
	_hop -= dt
	if kind == "catch_old" and _ground < 5.0:                # it has to get its breath back too
		return
	if _hop > 0.0 or linear_velocity.length() > 0.6:
		return
	_hop = randf_range(0.45, 1.0) / maxf(life, 0.3)
	if life < 0.06:
		return
	life = maxf(0.0, life - (0.012 if Item.near_ground(p, 0.8) else 0.06))
	var way := fishing.to_water(p) if Item.near_ground(p) else Vector3.ZERO
	var far := 1.0 if way != Vector3.ZERO else 0.35
	if way == Vector3.ZERO:
		way = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	var wild := minf(0.5 + _ground * 0.06, 2.4)               # whoever lies there for long also tries round the corner
	_burst = maxf(_burst, 0.35)
	sleeping = false
	quiet = 0.0
	linear_velocity = (way.rotated(Vector3.UP, randf_range(-wild, wild)) * randf_range(0.7, 1.4) * far + Vector3.UP * randf_range(1.5, 2.5) * lerpf(0.5, 1.0, far)) * sqrt(maxf(life, 0.15))
	angular_velocity = Vector3(randf_range(-7, 7), randf_range(-4, 4), randf_range(-7, 7)) * life
	Sfx.play("flop", p, (0.35 + 0.35 * minf(1.0, long)) * life, 1.25 - 0.45 * minf(1.0, long))


## head down in the bucket, so only a wagging tail looks out. The same for everybody, nobody has to tell
func stand_in(v: Item, n: int) -> void:
	pail = v
	place = n
	inside = v
	afloat = true
	ride(null)
	settle()
	hood.transform = Transform3D(Basis.from_scale(fit * Vector3(1.0, 1.0, 0.42)), Vector3(0, 0, -long * 0.5))      # squashed on the bottom
	_stand(0.0)


func _stand(_dt: float) -> void:
	if not is_instance_valid(pail) or pail.is_queued_for_deletion():
		fall_out(Vector3.ZERO)
		return
	var t := pail.drawn()
	if t.basis.y.y < 0.35:                                   # tipped over
		if pail.mine():
			set_boss(kitchen.me())
			fishing.tell("out", [id, t.basis.y * 0.8])
		return
	var first: Dictionary = pail.card.solid[0]
	var room: float = maxf(0.0, float(first.wall[0][0]) - fit.x * 0.052)
	var a := place * 2.39996 + 0.7
	var r := room * sqrt(fposmod(place * 0.38 + 0.25, 1.0))
	var foot := Vector3(cos(a) * r, maxf(float(first.floor) + 0.20 * fit.z * 0.42, float(first.wall[-1][1]) + 0.09 + 0.03 * sin(a * 3.0) - long), sin(a) * r)
	var lean := Vector3(cos(a), 0, sin(a)) * (0.10 + 0.28 * r / maxf(room, 0.01)) + Vector3(sin(_beat * 0.31), 0, cos(_beat * 0.23)) * 0.05
	var up := (Vector3.UP + lean).normalized()
	var b := FishingRod._upright(up) * Basis(Vector3.UP, a + sin(_beat * 0.1) * 0.3) * Basis(Vector3.RIGHT, -PI / 2)      # its tail, +Z, is up
	global_transform = t * Transform3D(b, foot + up * long * 0.5)


func fall_out(v: Vector3) -> void:
	untie(v)


## what a late friend must know
func pack() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(8)
	out.encode_u16(0, pail.id if pail else 65535)
	out.encode_u8(2, place)
	out.encode_u8(3, hue)
	out.encode_float(4, life)
	return out


func unpack(data: PackedByteArray) -> void:
	life = data.decode_float(4)
	wear(data.decode_u8(3) % HOODS.size())
	fishing = kitchen.get_node("Fishing")
	var v := kitchen.thing(data.decode_u16(0))
	if v:
		stand_in(v, data.decode_u8(2))
