class_name CampFire
extends Node3D
## The first fire at a camping place, built by hand (Hassan, 2026-12-27: "should the campfire built be on side by gathering rocks and leaves and sticks and
## wood?"). Never piece by piece, two walks and about a minute:
##   an armful of stones rolls into a ring by itself, only the last one wants a push
##   an armful of leaves, sticks and wood leans together like a small tent
##   two stones are struck until a spark stays in the leaves, and then one blows
##   the bundle of poles opens into the tripod, and the pot goes up on its chain
## What has happened is told through journey.gd, this is what it is and how it looks. Until the wood burns the place has no fire at all.

const RING := 0.60
const STONES := 9
const LAST := 8                              # this one stays beside its gap
const GAP := PI * 0.30                       # and there the gap is: towards the cooks, a little to one side
const HEAPS := {stones = Vector2(2.75, -9.35), kindling = Vector2(-4.55, -6.90)}
const LIES := Vector3(1.55, 0.09, -0.75)     # the bundle of poles beside the ring, seen from the fire
const STANDS := Vector3(-1.35, 0.0, -0.70)   # and the pot
const AWAY := 40.0                           # so deep under the ground the real pot waits until it hangs
const HITS := 0.17                           # what one good strike brings
const BLOW := 2.0                            # seconds of breath

var journey: Journey
var stones := 0                              # 0: none. 1: a ring, but for the last one. 2: closed
var kindled := false                         # leaves and wood lie in it
var glow := 0.0                              # 0..1: how well the leaves have caught
var blown := 0.0                             # 0..1: and how much of it has become a flame
var burns := false
var poles := 0.0                             # 0: a bundle on the ground, 1: the tripod
var up := false                              # the pot hangs
var packed := false                          # poles and pot are with the cart, see travel/travel.gd: nothing of them is here
var closes := 0.0                            # how far the last stone is in
var flints := Node3D.new()                   # the two stones in somebody's hands

var _heaps := {}
var _ring: Array[MeshInstance3D] = []
var _leaves: MeshInstance3D
var _bundle: StaticBody3D
var _rods: Array[MeshInstance3D] = []
var _pot := MeshInstance3D.new()
var _pot_t := 0.0
var _poles_now := 0.0
var _blaze := 0.0
var _flying: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _spark_mesh := MultiMeshInstance3D.new()
var _light := OmniLight3D.new()
var _hid: Array = []                         # [node, was visible]
var _asleep: Array[CollisionShape3D] = []
var _logs: MeshInstance3D
var _logs_was: Mesh
var _blocks: Array[Vector3] = []
static var _made := {}


## what lies in an armful, and later in the fire or round it
static func pieces(what: String) -> Array[Dictionary]:
	if _made.has(what):
		return _made[what]
	var out: Array[Dictionary] = []
	if what == "stones":
		for i in STONES:
			var g := Grey.new()
			g.rock(Vector3.ZERO, 0.125 + 0.018 * sin(i * 2.7), i, 0.34 + 0.05 * sin(i * 1.9))
			var row := i / 3
			out.append({mesh = g.mesh(), mat = Grey.mat(), at = Transform3D(Basis(Vector3.UP, i * 1.3), Vector3(((i % 3) - 1) * 0.165 + 0.03 * (row % 2), 0.075 + 0.105 * row, 0.02 - 0.05 * (i % 2) + 0.03 * row))})
	else:
		for t in timbers():
			var i := out.size()
			out.append({mesh = t.mesh(t.middle()), mat = WoodPiece.paint(), timber = t, at = Transform3D(Basis(Vector3.UP, 0.06 * sin(i * 2.1)) * Basis(Vector3.BACK, PI * 0.5), Vector3(0.02 * sin(i * 1.7), 0.05 + 0.075 * (i / 3), 0.11 * ((i % 3) - 1)))})
		for k in 5:
			var g := Grey.new()
			var r := RandomNumberGenerator.new()
			r.seed = k
			for i in 12:
				g.leaf(Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.7, 0.7), r.randf_range(0, TAU), r.randf_range(-0.7, 0.7))), Vector3(r.randf_range(-0.09, 0.09), r.randf_range(-0.02, 0.05), r.randf_range(-0.09, 0.09))), r.randf_range(0.035, 0.055), r.randf_range(0.40, 0.62))
			out.append({mesh = g.mesh(), mat = Grey.mat(), at = Transform3D(Basis(Vector3.UP, k), Vector3(0.09 * (k - 2), 0.27 + 0.03 * (k % 2), 0.03 * sin(k * 2.0)))})
	_made[what] = out
	return out


## four sticks and four split logs: enough for the first soup
static func timbers() -> Array[Timber]:
	var out: Array[Timber] = []
	for i in 4:
		var t := Timber.whole(320 + i, 0.086, 0.31)
		for n in 2:
			var side := t.best_split()
			t = t.split(side, side.dot(t.middle()), 1 + n)[(i >> n) & 1]
		out.append(t)
	for i in 4:
		out.append(Timber.whole(340 + i, 0.022, 0.40, true))
	return out


func _hearth() -> Hearth:
	return (journey.kitchen.get_node("Fire") as Fire).camp


func _tripod() -> Tripod:
	return journey.kitchen.get_node("Tripod") as Tripod


# ------------------------------------------------------------ the place before there is a fire

func _ready() -> void:
	position = Clearing.FIRE
	var k := journey.kitchen
	for what: String in HEAPS:
		var b := StaticBody3D.new()
		b.name = "Heap_" + what
		b.collision_layer = 1
		b.collision_mask = 0
		b.set_meta("heap", what)
		var at: Vector2 = HEAPS[what]
		b.position = Vector3(at.x, Clearing.high(at), at.y) - position
		var g := Grey.new()
		var r := RandomNumberGenerator.new()
		r.seed = 5
		if what == "stones":
			for i in 15:
				var a := i * 2.4
				var f := sqrt(i / 15.0) * 0.46
				g.rock(Vector3(cos(a) * f, 0.09 + 0.20 * (1.0 - f / 0.46), sin(a) * f), r.randf_range(0.11, 0.16), 20 + i, r.randf_range(0.28, 0.42))
		else:
			for i in 170:                                    # the wind has blown them together
				var f := sqrt(r.randf()) * 0.62
				var a := r.randf_range(0.0, TAU)
				g.leaf(Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.5, 0.5), r.randf_range(0, TAU), r.randf_range(-0.5, 0.5))), Vector3(cos(a) * f, 0.02 + 0.22 * (1.0 - f / 0.62) * r.randf_range(0.6, 1.0), sin(a) * f)), r.randf_range(0.04, 0.065), r.randf_range(0.36, 0.62))
			for i in 7:                                      # side by side, a little askew: two sticks may never lie as a cross
				var a := 0.5 + 0.22 * sin(i * 2.3)
				var d := Vector3(cos(a), 0.10 * sin(i * 2.0), sin(a)) * (0.34 + 0.04 * (i % 3))
				var m := Vector3(-sin(0.5), 0.0, cos(0.5)) * (i - 3) * 0.115 + Vector3(0.05 * sin(i * 3.0), 0.21 - 0.022 * absf(i - 3), 0.05 * cos(i * 2.0))
				g.rod(m - d, m + d, 0.022 + 0.014 * (i % 3), 0.26, 6)
		g.show_on(b)
		var c := CollisionShape3D.new()
		var s := CylinderShape3D.new()
		s.radius = 0.55
		s.height = 0.34
		c.shape = s
		c.position.y = 0.15
		b.add_child(c)
		add_child(b)
		_heaps[what] = b
		_blocks.append(Vector3(at.x, at.y, 0.45))
	for i in STONES:
		var m := MeshInstance3D.new()
		m.mesh = pieces("stones")[i].mesh
		m.material_override = Grey.mat()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_ring.append(m)
	var g := Grey.new()
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in 60:
		var f := sqrt(r.randf()) * 0.26
		var a := r.randf_range(0, TAU)
		g.leaf(Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.6, 0.6), r.randf_range(0, TAU), r.randf_range(-0.6, 0.6))), Vector3(cos(a) * f, 0.03 + 0.12 * (1.0 - f / 0.26) * r.randf(), sin(a) * f)), r.randf_range(0.035, 0.055), r.randf_range(0.40, 0.62))
	_leaves = g.show_on(self, "Leaves")
	_bundle = StaticBody3D.new()
	_bundle.name = "Bundle"
	_bundle.collision_layer = 1
	_bundle.collision_mask = 0
	_bundle.set_meta("poles", true)
	var bc := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.34, 0.30, 2.3)
	bc.shape = bs
	_bundle.add_child(bc)
	add_child(_bundle)
	for i in 3:
		var q := Grey.new()
		q.rod(Vector3.ZERO, Vector3(0, 2.36, 0), 0.044, 0.33 + 0.03 * i, 7, 0.032)
		if i == 0:
			q.rod(Vector3(0, 1.94, 0), Vector3(0, 2.08, 0), 0.075, 0.52, 7)       # the rope round them
		_rods.append(q.show_on(self, "Pole_%d" % i))
	_pot.mesh = (_tripod().pot.skin as MeshInstance3D).mesh
	_pot.material_override = (_tripod().pot.skin as MeshInstance3D).material_override
	_pot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pot)
	_spark_mesh.multimesh = MultiMesh.new()
	_spark_mesh.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_spark_mesh.multimesh.use_colors = true
	var qm := BoxMesh.new()
	qm.size = Vector3.ONE
	_spark_mesh.multimesh.mesh = qm
	_spark_mesh.multimesh.instance_count = 64
	_spark_mesh.multimesh.visible_instance_count = 0
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.vertex_color_use_as_albedo = true
	_spark_mesh.material_override = sm
	_spark_mesh.top_level = true
	_spark_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_spark_mesh)
	_light.light_color = Color("ff9348")
	_light.omni_range = 2.2
	_light.light_energy = 0.0
	_light.position = Vector3(0, 0.25, 0)
	add_child(_light)
	flints.top_level = true
	for s in 2:
		var q := Grey.new()
		q.rock(Vector3.ZERO, 0.045, 60 + s, 0.22 + 0.2 * s)
		q.show_on(flints, "Flint_%d" % s)
	flints.visible = false
	add_child(flints)
	_put_away()
	k.blocks.append_array(_blocks)
	at_once()


## what the endless camp has here from the start
func _put_away() -> void:
	var here := journey.land()
	if here and here.has_node("Logs"):                       # the stones of the ring are one shape with the logs of the camp
		_logs = here.get_node("Logs")
		_logs_was = _logs.mesh
		_logs.mesh = Fire._without(_logs_was, [Vector3(position.x, position.z, 0.95)] as Array[Vector3])
	var f := journey.kitchen.get_node("Fire") as Fire
	for n in f.get_children():
		if n is MeshInstance3D or n == f._lumps:
			_hid.append([n, "burns"])
	for n in [f.camp._flames, f.camp._coals, f.camp._sparks]:
		_hid.append([n, "burns"])
	_hid.append([f.camp._smoke, "glows"])
	if here:
		for n in here.get_children():
			if String(n.name).begins_with("Camp_"):
				_hid.append([n, "burns"])
	var t := _tripod()
	_hid.append([t, "up"])
	for c: CollisionShape3D in t.find_children("*", "CollisionShape3D", true, false):
		_asleep.append(c)
	for i in 3:
		var a := deg_to_rad(Tripod.TURN[i])
		_blocks.append(Vector3(position.x + sin(a) * Tripod.FOOT, position.z - cos(a) * Tripod.FOOT, 0.27))


## it is over: everything as it was
func leave() -> void:
	burns = true
	up = true
	_hang()
	_show()
	if _logs:
		_logs.mesh = _logs_was
	for b: Vector3 in _blocks.slice(0, HEAPS.size()):
		journey.kitchen.blocks.erase(b)
	for n: Array in _hid:
		if is_instance_valid(n[0]):
			n[0].visible = true
	_hearth().cold = false
	_hearth().closed = false


# ------------------------------------------------------------ what can be done now

func can_lay(what: String) -> bool:
	return stones == 0 if what == "stones" else stones > 0 and not kindled


func can_push() -> bool:
	return stones == 1


func can_strike() -> bool:
	return stones == 2 and kindled and not burns


func can_open() -> bool:
	return stones > 0 and not up and not packed


## is this place in the ring, or right beside it?
func here(p: Vector3, more := 0.0) -> bool:
	return Vector2(p.x - position.x, p.z - position.z).length() < RING + 0.35 + more


# ------------------------------------------------------------ and what it does

func lay(what: String, from: Transform3D) -> void:
	var all := pieces(what)
	if what == "stones":
		stones = 1
		closes = 0.0
		for i in STONES:
			_ring[i].visible = false
			_ring[i].set_meta("flies", true)
			fly(all[i], from * (all[i].at as Transform3D), func() -> Transform3D: return global_transform * ring_place(i), 0.42 + 0.03 * i, 0.16, func() -> void:
				_ring[i].remove_meta("flies")
				_ring[i].visible = true
				Sfx.play("stone", global_position, 0.8, randf_range(0.8, 1.1)), i * 0.075, 2.0)
	else:
		if stones == 1:                                      # whoever comes with the wood shoves it in with a foot
			push(1.0)
		kindled = true
		_leaves.scale = Vector3.ONE * 0.05
		var n := 0
		for p in all:
			if p.has("timber") and _hearth().takes(p.timber):
				var slot := _hearth().add(p.timber, true)
				fly(p, from * (p.at as Transform3D), func() -> Transform3D: return _hearth().global_transform * _hearth().place(slot), 0.34, 0.24, func() -> void:
					_hearth().landed_cold()
					Sfx.play("wood_knock", global_position, 0.6, randf_range(0.9, 1.2)), 0.35 + n * 0.10)
				n += 1
			elif not p.has("timber"):
				fly(p, from * (p.at as Transform3D), func() -> Transform3D: return global_transform.translated_local(Vector3(0, 0.08, 0)), 0.30, 0.20, func() -> void:
					_leaves.scale = (_leaves.scale + Vector3.ONE * 0.22).min(Vector3.ONE)
					Sfx.play("leaves_shake", global_position, 0.3), 0.05 * (n + 1))


## how stone `i` lies in the ring
func ring_place(i: int) -> Transform3D:
	var a := GAP + TAU * (i - LAST) / STONES
	var r := RING + 0.02 * sin(i * 2.3)
	var turn := a
	if i == LAST:
		r += 0.34 * (1.0 - closes)
		turn += 1.1 * (1.0 - closes)
		a += 0.22 * (1.0 - closes)
	return Transform3D(Basis(Vector3.UP, -turn), Vector3(cos(a) * r, 0.055, sin(a) * r))


func push(much: float) -> void:
	closes = clampf(maxf(closes, much), 0.0, 1.0)
	if closes >= 1.0 and stones == 1:
		stones = 2
		Sfx.play("stone", to_global(ring_place(LAST).origin), 1.0, 0.75)
		Sfx.play("thud", to_global(ring_place(LAST).origin), 0.5)
		Sfx.buzz(30)


## two stones have met: `much` 0..1, how hard
func strike(much: float, at: Vector3) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = Time.get_ticks_msec()
	for i in int(5 + 15 * much):
		_sparks.append({p = at, v = Vector3(r.randf_range(-0.9, 0.9), r.randf_range(-0.2, 1.1), r.randf_range(-0.9, 0.9)) * (0.6 + 0.7 * much), t = r.randf_range(0.18, 0.5), s = r.randf_range(0.006, 0.012)})
	Sfx.play("stone", at, 0.5 + 0.5 * much, 1.55 + 0.2 * r.randf())
	if can_strike() and glow < 1.0:
		glow = minf(1.0, glow + HITS * lerpf(0.45, 1.15, much))
		if glow >= 1.0:
			Sfx.play("ember", global_position, 0.8)
			Sfx.play("hiss", global_position, 0.25, 1.3)


func blow(much: float) -> void:
	if not can_strike() or glow < 1.0:
		return
	blown = minf(1.0, blown + much)
	if blown >= 1.0:
		light(false)


## it burns. `quiet`: it did so already when one came
func light(quiet: bool) -> void:
	burns = true
	glow = 1.0
	blown = 1.0
	var h := _hearth()
	h.cold = false
	h.closed = false
	if quiet:
		return
	h.flame = 0.35
	h.embers = 0.30
	for b in h.wood:
		b.lit = maxf(b.lit, 0.35)
	h._since = 0.0
	h._fresh = 1.0
	_blaze = 1.0
	Sfx.play("whoosh", global_position, 0.8, 0.8)
	Sfx.play("ember", global_position, 1.0)
	Sfx.buzz(60)


func open(much: float) -> void:
	poles = clampf(maxf(poles, much), 0.0, 1.0)


## the tripod goes with the cart, or comes back from it and stands
func pack_up(away: bool) -> void:
	packed = away
	poles = 0.0 if away else 1.0
	at_once()


# ------------------------------------------------------------ how it looks

## no more flying: as it is
func at_once() -> void:
	_flying.clear()
	for m in _ring:
		m.remove_meta("flies")
	_leaves.scale = Vector3.ONE
	_poles_now = poles
	_pot_t = 1.0 if poles >= 1.0 else 0.0
	up = poles >= 1.0
	var h := _hearth()
	h.cold = not burns
	h.closed = stones == 0
	_hang()
	_show()


## the real pot, with its soup, its chain and its ladle, waits far below until it can hang here
func _hang() -> void:
	var t := _tripod()
	t.pot.top = t.position + Vector3(0, Tripod.PIVOT - (0.0 if up else AWAY), 0)
	t.pot.global_transform = t.pot.hanging(Vector2.ZERO)
	for c in _asleep:
		if is_instance_valid(c):
			c.disabled = not up
	for b: Vector3 in _blocks.slice(HEAPS.size()):
		journey.kitchen.blocks.erase(b)
	if up:
		journey.kitchen.blocks.append_array(_blocks.slice(HEAPS.size()))


func _show() -> void:
	for n: Array in _hid:
		if is_instance_valid(n[0]):
			n[0].visible = up if n[1] == "up" else burns or n[1] == "glows" and glow >= 1.0
	for i in STONES:
		_ring[i].visible = stones > 0 and not _ring[i].has_meta("flies")
		_ring[i].transform = ring_place(i)
	_leaves.visible = kindled and not burns
	_heaps.stones.visible = true
	_bundle.get_child(0).disabled = up or packed
	for m in _rods:
		m.visible = not up and not packed
	_pot.visible = not up and not packed


func _process(dt: float) -> void:
	_fly(dt)
	_glitter(dt)
	_hearth().closed = stones == 0
	if not up and not packed:
		var was := _poles_now
		_poles_now = move_toward(_poles_now, poles, dt * maxf(0.4, absf(poles - _poles_now) * 9.0))
		if _poles_now >= 1.0 and was < 1.0:
			Sfx.play("thud", global_position, 1.0)
			Sfx.play("rope", global_position + Vector3.UP * 1.9, 0.6)
			Sfx.play("chain", global_position + Vector3.UP * 1.6, 0.8)
		if _poles_now >= 1.0:
			_pot_t += dt / 0.85
			if _pot_t >= 1.0:
				up = true
				_hang()
				_tripod().pot.nudge(Vector2(0.10, 0.05))
				Sfx.play("bail", global_position + Vector3.UP * 0.9, 1.0)
	_place_poles()
	_blaze = maxf(0.0, _blaze - dt / 0.8)
	var t := Time.get_ticks_msec() * 0.001
	_light.light_energy = (0.35 * glow + 1.1 * blown) * (0.8 + 0.2 * sin(t * 9.0)) if not burns else 2.0 * _blaze
	_show()


## 0: they lie beside the ring. Up to a third they come over it, still closed; then they open, and their feet come down
func _place_poles() -> void:
	var e := _poles_now
	var lift := smoothstep(0.0, 0.34, e)
	var wide := smoothstep(0.34, 1.0, e)
	var mid := Vector3(LIES.x, LIES.y, LIES.z).lerp(Vector3(0, 0.42 * (1.0 - wide), 0), lift)
	mid.y += 0.35 * sin(PI * lift)
	var lean := Basis(Vector3.RIGHT, PI * 0.5 * (1.0 - lift))
	var start := Vector3(0, 0, -1.15) * (1.0 - lift)
	for i in 3:
		var a := deg_to_rad(Tripod.TURN[i])
		var foot := Vector3(sin(a), 0, -cos(a)) * lerpf(0.065, Tripod.FOOT, wide)
		var top := Vector3(0, Tripod.CROSS + 0.12 * (1.0 - wide), 0) + Vector3(cos(a), 0, sin(a)) * lerpf(0.02, Tripod.PASS, wide)
		var y := (top - foot).normalized()
		var x := y.cross(Vector3.FORWARD).normalized()
		_rods[i].transform = Transform3D(lean, mid + start) * Transform3D(Basis(x, y, x.cross(y)), foot)
	_bundle.transform = Transform3D(lean * Basis(Vector3.RIGHT, PI * 0.5), mid + start + lean * Vector3(0, 1.15, 0))
	var k := smoothstep(0.0, 1.0, clampf(_pot_t, 0.0, 1.0))
	_pot.position = STANDS.lerp(Vector3(0, Tripod.PIVOT - Hung.LONG, 0), k) + Vector3.UP * 0.35 * sin(PI * k)


## `to` says every frame where it goes, `then` what happens when it is there
func fly(piece: Dictionary, from: Transform3D, to: Callable, secs: float, arc: float, then: Callable, late := 0.0, spin := 0.6) -> void:
	var m := MeshInstance3D.new()
	m.mesh = piece.mesh
	m.material_override = piece.mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.top_level = true
	add_child(m)
	m.global_transform = from
	_flying.append({node = m, from = from, to = to, t = -late, secs = secs, arc = arc, then = then, spin = spin})


func _fly(dt: float) -> void:
	for f in _flying.duplicate():
		if not (f.to as Callable).is_valid():                # where it was going is gone
			_flying.erase(f)
			f.node.queue_free()
			continue
		f.t += dt
		var k := clampf(f.t / f.secs, 0.0, 1.0)
		var to: Transform3D = f.to.call()
		var e := k * k * (3.0 - 2.0 * k)
		var q := (f.from.basis as Basis).get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), e)
		var side := (to.origin - f.from.origin as Vector3).cross(Vector3.UP).normalized()
		var roll := Basis(side, -f.spin * TAU * (1.0 - e)) if side.length() > 0.5 and f.t > 0.0 else Basis()
		f.node.global_transform = Transform3D(roll * Basis(q), (f.from.origin as Vector3).lerp(to.origin, e) + Vector3.UP * f.arc * sin(PI * k))
		if k >= 1.0:
			_flying.erase(f)
			f.node.queue_free()
			f.then.call()


## sparks, and what glows in the leaves
func _glitter(dt: float) -> void:
	var mm := _spark_mesh.multimesh
	var n := 0
	for s in _sparks.duplicate():
		s.t -= dt
		s.v += Vector3.DOWN * 5.0 * dt
		s.p += s.v * dt
		if s.t <= 0.0:
			_sparks.erase(s)
		elif n < 64:
			mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * s.s), s.p))
			mm.set_instance_color(n, Color(1.0, 0.75, 0.30).lerp(Color(1.0, 0.35, 0.10), clampf(1.0 - s.t * 3.0, 0.0, 1.0)))
			n += 1
	for g in _glows() if glow > 0.0 and not burns else []:
		if n < 64:
			mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * g[1]), g[0]))
			mm.set_instance_color(n, Color(1.0, 0.30 + 0.35 * blown, 0.08))
			n += 1
	mm.visible_instance_count = n


## the places in the leaves that glow
func _glows() -> Array:
	var out := []
	for i in int(ceilf(12.0 * glow + 10.0 * blown)):
		var a := i * 2.4
		var f := 0.022 * sqrt(i) * (1.0 + 0.6 * blown)
		out.append([global_position + Vector3(cos(a) * f, 0.10 + 0.02 * sin(i * 1.3) + 0.05 * blown * absf(sin(i * 2.0 + Time.get_ticks_msec() * 0.008)), sin(a) * f), 0.010 + 0.008 * blown])
	return out


func pack() -> Dictionary:
	return {stones = stones, kindled = kindled, glow = glow, blown = blown, burns = burns, poles = poles, packed = packed}


func unpack(w: Dictionary) -> void:
	stones = w.get("stones", 0)
	closes = 1.0 if stones == 2 else 0.0
	kindled = w.get("kindled", false)
	glow = w.get("glow", 0.0)
	blown = w.get("blown", 0.0)
	burns = w.get("burns", false)
	poles = 1.0 if w.get("poles", 0.0) >= 1.0 else 0.0
	packed = w.get("packed", false)
	at_once()
