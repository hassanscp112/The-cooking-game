class_name CampFire
extends Node3D
## The first fire at a camping place. Hassan, 2026-12-28: "the campfire setup isnt fun fix it, make it like the forest".
##   where it belongs one sees all that is missing, like chalk on glass, and over it how many of each
##   stones, leaves, sticks and wood lie scattered round the camp. Take one, and all you run past jump onto your arms
##   at the outline one press throws everything in, faster and faster, each piece to a place that was empty. In any order, by anybody
##   three strikes with two stones, and it goes up by itself
##   the bundle of poles opens into the tripod, and the pot goes up on its chain
## What has happened is told through journey.gd, this is what it is and how it looks. Until the wood burns the place has no fire at all.

const KINDS := ["stone", "leaf", "stick", "log"]
const NEED := {stone = 9, leaf = 3, stick = 4, log = 4}
const LIE := {stone = 13, leaf = 5, stick = 7, log = 6}        # some more than one needs: nobody has to search for the last one
const RING := 0.60
const STONES := 9
const LIES := Vector3(1.55, 0.09, -0.75)     # the bundle of poles beside the ring, seen from the fire
const STANDS := Vector3(-1.35, 0.0, -0.70)   # and the pot
const AWAY := 40.0                           # so deep under the ground the real pot waits until it hangs
const HITS := 0.38                           # what one good strike brings
const CATCH := 1.3                           # seconds from the last spark to the flames
const SHUN := [Vector3(0, -5.5, 2.2), Vector3(-0.95, -4.62, 0.7), Vector3(-7.9, -1.8, 1.0), Vector3(-2.0, -10.1, 1.0), Vector3(6.5, -12.4, 1.8), Vector3(1.55, -6.25, 1.5)]      # x, z, how wide: where nothing lies

var journey: Journey
var filled := PackedByteArray()              # by slot: nine stones, three heaps of leaves, four sticks, four logs
var gone := PackedByteArray()                # by number in scatter(): somebody took it
var glow := 0.0                              # 0..1: how well the leaves have caught
var blown := 0.0                             # 0..1: and how much of it has become a flame
var burns := false
var poles := 0.0                             # 0: a bundle on the ground, 1: the tripod
var up := false                              # the pot hangs
var packed := false                          # poles and pot are with the cart, see travel/travel.gd: nothing of them is here
var flints := Node3D.new()                   # the two stones in somebody's hands

var _slots: Array[MeshInstance3D] = []       # what lies there, or its outline
var _way := {}                               # slot -> true: it is still in the air
var _pop := {}                               # slot -> seconds since it landed
var _handed := false                         # the hearth draws the wood now
var _loose: Array[MultiMeshInstance3D] = []
var _many := {}                              # by number in scatter(): [which of _loose, its number in there]
var _over := Node3D.new()                    # how many are missing
var _counts := {}
var _ghosts := Node3D.new()                  # the tripod that isn't there yet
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
static var _spots: Array[Dictionary] = []


static func slot_kind(slot: int) -> String:
	for k: String in KINDS:
		if slot < NEED[k]:
			return k
		slot -= NEED[k]
	return ""


static func first_slot(kind: String) -> int:
	var n := 0
	for k: String in KINDS:
		if k == kind:
			return n
		n += NEED[k]
	return n


static func slots() -> int:
	return first_slot("")


## one of each: the same on the ground, in your arms and in the fire. {mesh, mat}
static func thing(kind: String) -> Dictionary:
	if _made.has(kind):
		return _made[kind]
	var g := Grey.new()
	match kind:
		"stone":
			g.rock(Vector3.ZERO, 0.135, 3, 0.50)
		"leaf":
			g.row = 1
			var r := RandomNumberGenerator.new()
			r.seed = 6
			for i in 26:
				var f := sqrt(r.randf()) * 0.15
				var a := r.randf_range(0.0, TAU)
				g.leaf(Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.8, 0.8), a, r.randf_range(-0.8, 0.8))), Vector3(cos(a) * f, 0.12 * (1.0 - f / 0.15) * r.randf_range(0.5, 1.0), sin(a) * f)), r.randf_range(0.045, 0.070), r.randf_range(0.15, 0.95))
	if kind in ["stone", "leaf"]:
		_made[kind] = {mesh = g.mesh(), mat = Grey.mat()}
	else:
		var t: Timber = timbers()[4 if kind == "stick" else 0]
		_made[kind] = {mesh = t.mesh(t.middle()), mat = WoodPiece.paint()}
	return _made[kind]


## Where they lie round the camp, the same for everybody: once round the fire, so that one runs a lap and not to and fro. {kind, at}
static func scatter() -> Array[Dictionary]:
	if _spots:
		return _spots
	var r := RandomNumberGenerator.new()
	r.seed = 21
	var rest := LIE.duplicate()
	var all := 0
	for k: String in KINDS:
		all += LIE[k]
	var kind := ""
	var same := 0
	for i in all:
		if same <= 0 or rest[kind] == 0:                     # two or three of a kind lie together
			var most := 0.0
			var was := kind
			for k: String in KINDS:
				var w: float = rest[k] / float(LIE[k]) + r.randf_range(0.0, 0.25) - (1.0 if k == was else 0.0)
				if rest[k] > 0 and w > most - 9.0 * float(most == 0.0):
					most = w
					kind = k
			same = r.randi_range(2, 3)
		same -= 1
		rest[kind] -= 1
		var p := Vector2.ZERO
		for q in 40:
			var a := TAU * (i + r.randf_range(-0.35, 0.35)) / all
			p = Vector2(Clearing.FIRE.x, Clearing.FIRE.z) + Vector2.from_angle(a) * (3.9 + 0.8 * sin(a * 3.0) + r.randf_range(-0.6, 0.6) * (1.0 + q * 0.06))
			if p.y < -1.9 and not SHUN.any(func(s: Vector3) -> bool: return p.distance_to(Vector2(s.x, s.y)) < s.z) and not _spots.any(func(o: Dictionary) -> bool: return Vector2(o.at.origin.x, o.at.origin.z).distance_to(p) < 0.42):
				break
		var b := Basis(Vector3.UP, r.randf_range(0.0, TAU))
		var y := 0.03
		if kind in ["stick", "log"]:
			b = b * Basis(Vector3.BACK, PI * 0.5)
			y = 0.02 if kind == "stick" else 0.05
		elif kind == "leaf":
			y = 0.01
		_spots.append({kind = kind, at = Transform3D(b.scaled(Vector3.ONE * (r.randf_range(0.85, 1.12) if kind == "stone" else 1.0)), Vector3(p.x, Clearing.high(p) + y, p.y))})
	return _spots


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
	filled.resize(slots())
	gone.resize(scatter().size())
	var wood := timbers()
	for i in slots():
		var m := MeshInstance3D.new()
		var kind := slot_kind(i)
		m.name = "Slot_%d" % i
		m.mesh = thing(kind).mesh
		if kind in ["stick", "log"]:                         # each its own shape: just as the hearth draws it later
			var t: Timber = wood[_hearth_slot(i)]
			m.mesh = t.mesh(t.middle())
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_slots.append(m)
	for k: String in KINDS:
		var n := MultiMeshInstance3D.new()
		n.name = "Loose_" + k
		n.multimesh = MultiMesh.new()
		n.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		n.multimesh.mesh = thing(k).mesh
		n.multimesh.instance_count = LIE[k]
		n.material_override = thing(k).mat
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.top_level = true
		add_child(n)
		_loose.append(n)
		var j := 0
		for i in scatter().size():
			if scatter()[i].kind == k:
				_many[i] = [n.multimesh, j]
				j += 1
	_make_counts()
	add_child(_ghosts)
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
	for i in 4:
		var m := MeshInstance3D.new()
		m.mesh = _rods[i].mesh if i < 3 else ((_tripod().pot.skin as MeshInstance3D).mesh as Mesh)
		m.transform = _pole(i, 1.0) if i < 3 else Transform3D(Basis(), Vector3(0, Tripod.PIVOT - Hung.LONG, 0))
		m.material_override = Grey.ghost()
		m.layers = 2
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ghosts.add_child(m)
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
	_spark_mesh.multimesh.instance_count = 160
	_spark_mesh.multimesh.visible_instance_count = 0
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.vertex_color_use_as_albedo = true
	_spark_mesh.material_override = sm
	_spark_mesh.top_level = true
	_spark_mesh.layers = 2                                   # like flames: no ink round them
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
	for n: Array in _hid:
		if is_instance_valid(n[0]):
			n[0].visible = true
	_hearth().cold = false
	_hearth().closed = false


# ------------------------------------------------------------ what can be done now

## how many of these are still missing
func missing(kind: String) -> int:
	var n := 0
	var a := first_slot(kind)
	for i in NEED[kind]:
		n += int(filled[a + i] == 0)
	return n


## and how many of them nobody has in their arms yet
func wanted(kind: String) -> int:
	var n := missing(kind)
	for l in loads():
		if l.holders:
			n -= l.count(kind)
	return maxi(0, n)


func loads() -> Array[JourneyLoad]:
	var out: Array[JourneyLoad] = []
	for it in journey.kitchen.items:
		if it is JourneyLoad:
			out.append(it)
	return out


## all of it is there
func complete() -> bool:
	return not filled.has(0)


func can_strike() -> bool:
	return complete() and _way.is_empty() and not burns


func can_open() -> bool:
	return burns and not up and not packed


## is this place in the ring, or right beside it?
func here(p: Vector3, more := 0.0) -> bool:
	return Vector2(p.x - position.x, p.z - position.z).length() < RING + 0.35 + more


## the nearest loose piece one can use, or -1
func near(p: Vector3, far: float) -> int:
	var best := -1
	var want := {}
	for i in gone.size():
		var s := scatter()[i]
		if gone[i]:
			continue
		var d := Vector2(s.at.origin.x - p.x, s.at.origin.z - p.z).length()
		if d >= far:
			continue
		if not want.has(s.kind):
			want[s.kind] = wanted(s.kind)
		if want[s.kind] > 0:
			far = d
			best = i
	return best


# ------------------------------------------------------------ and what it does

## All these fly in, one after the other and faster and faster. `all`: [number in scatter() or -1, kind, where it comes from]
func throw_in(all: Array) -> void:
	var late := 0.0
	var n := 0
	for a: Array in all:
		var kind: String = a[1]
		var slot := first_slot(kind)
		while slot < first_slot(kind) + NEED[kind] and filled[slot]:
			slot += 1
		if slot >= first_slot(kind) + NEED[kind]:            # one too many: it lies where it was
			if a[0] >= 0:
				gone[a[0]] = 0
				_set_loose()
			continue
		filled[slot] = 1
		_way[slot] = true
		var high := n
		fly(thing(kind), a[2], func() -> Transform3D: return global_transform * slot_place(slot), 0.34, 0.42, _lands.bind(slot, high), late, 1.0 if kind != "log" else 0.5)
		late += maxf(0.05, 0.19 * pow(0.86, n))
		n += 1
	if complete():
		_give_wood()


func _lands(slot: int, n: int) -> void:
	_way.erase(slot)
	_pop[slot] = 0.0
	var kind := slot_kind(slot)
	var at := to_global(slot_place(slot).origin)
	Sfx.play({stone = "stone", leaf = "leaves_shake", stick = "wood_knock", log = "wood_knock"}[kind], at, 0.9, (0.80 if kind != "stick" else 1.1) + 0.045 * n)
	Sfx.play("thud", at, 0.22, 1.2)
	Sfx.buzz(12)
	_dust(at, 5, 0.6)
	if complete() and _way.is_empty():                       # there it is: everything hops once
		for i in slots():
			_pop[i] = -0.012 * i
		_dust(global_position, 26, 1.5)
		Sfx.play("thud", global_position, 1.0, 0.8)
		Sfx.play("puff", global_position, 0.7)
		Sfx.buzz(50)


## the hearth has it now, but doesn't draw it before all of it has landed
func _give_wood() -> void:
	var h := _hearth()
	h.wood.clear()
	for t in timbers():
		h.add(t, true)
	_handed = false


func _hearth_slot(slot: int) -> int:
	return slot - first_slot("log") if slot_kind(slot) == "log" else 4 + slot - first_slot("stick")


## where slot `i` is, seen from the fire
func slot_place(i: int) -> Transform3D:
	match slot_kind(i):
		"stone":
			return ring_place(i)
		"leaf":
			var a := TAU * i / 3.0 + 0.4
			return Transform3D(Basis(Vector3.UP, a).scaled(Vector3(1.05, 1.0, 1.05)), Vector3(cos(a) * 0.10, 0.03, sin(a) * 0.10))
	var h := _hearth()
	return global_transform.affine_inverse() * h.global_transform * h._seat(timbers_kept()[_hearth_slot(i)], _hearth_slot(i))


static var _timbers: Array[Timber] = []

static func timbers_kept() -> Array[Timber]:
	if _timbers.is_empty():
		_timbers = timbers()
	return _timbers


## how stone `i` lies in the ring
func ring_place(i: int) -> Transform3D:
	var a := TAU * i / STONES + 0.3
	var r := RING + 0.02 * sin(i * 2.3)
	return Transform3D(Basis(Vector3.UP, i * 1.9).scaled(Vector3.ONE * (0.98 + 0.12 * sin(i * 2.7))), Vector3(cos(a) * r, 0.055, sin(a) * r))


## two stones have met: `much` 0..1, how hard
func strike(much: float, at: Vector3) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = Time.get_ticks_msec()
	for i in int(12 + 26 * much):
		_sparks.append({p = at, v = Vector3(r.randf_range(-0.9, 0.9), r.randf_range(-0.2, 1.1), r.randf_range(-0.9, 0.9)) * (0.6 + 0.7 * much), t = r.randf_range(0.18, 0.5), s = r.randf_range(0.006, 0.012)})
	Sfx.play("stone", at, 0.5 + 0.5 * much, 1.55 + 0.2 * r.randf())
	if complete() and not burns and glow < 1.0:
		glow = minf(1.0, glow + HITS * lerpf(0.65, 1.15, much))
		_blaze = maxf(_blaze, 0.25)
		if glow >= 1.0:
			Sfx.play("ember", global_position, 0.8)
			Sfx.play("hiss", global_position, 0.25, 1.3)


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
	h.flame = 1.0
	h.embers = 0.45
	h._shown = Vector2(1.0, 0.45)
	for b in h.wood:
		b.lit = maxf(b.lit, 0.6)
	h._since = 0.0
	h._fresh = 1.0
	_blaze = 1.0
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for i in 90:                                             # up it goes
		var a := r.randf_range(0.0, TAU)
		_sparks.append({p = global_position + Vector3(cos(a) * 0.12, 0.2, sin(a) * 0.12), v = Vector3(cos(a) * r.randf_range(0.1, 1.3), r.randf_range(1.8, 5.2), sin(a) * r.randf_range(0.1, 1.3)), t = r.randf_range(0.5, 1.5), s = r.randf_range(0.010, 0.022), g = 2.2})
	_dust(global_position, 20, 2.0)
	Sfx.play("whoosh", global_position, 1.0, 0.62)
	Sfx.play("puff", global_position, 1.0, 0.7)
	Sfx.play("ember", global_position, 1.0)
	Sfx.buzz(120)


## what jumps up from the ground
func _dust(at: Vector3, many: int, fast: float) -> void:
	for i in many:
		var a := TAU * (i + randf()) / many
		_sparks.append({p = at + Vector3(cos(a) * 0.08, 0.02, sin(a) * 0.08), v = Vector3(cos(a), randf_range(0.5, 1.3), sin(a)) * fast * randf_range(0.5, 1.0), t = randf_range(0.2, 0.45), s = randf_range(0.012, 0.024), g = 4.0, c = Color(0.30, 0.24, 0.17)})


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
	for f in _flying:
		f.node.queue_free()
	_flying.clear()
	_way.clear()
	_pop.clear()
	_poles_now = poles
	_pot_t = 1.0 if poles >= 1.0 else 0.0
	up = poles >= 1.0
	var h := _hearth()
	h.cold = not burns
	h.closed = not complete()
	if not burns:
		h.wood.clear()
		if complete():
			_give_wood()
		h._build()
	_hang()
	_set_loose()
	_show()


func _set_loose() -> void:
	for i: int in _many:
		var at: Transform3D = scatter()[i].at
		_many[i][0].set_instance_transform(_many[i][1], at if gone[i] == 0 else Transform3D(Basis.from_scale(Vector3.ONE * 0.001), at.origin + Vector3.DOWN * 5.0))


## somebody has it on their arms now
func take(i: int) -> void:
	gone[i] = 1
	_set_loose()


## the real pot, with its soup, its chain and its ladle, waits far below until it can hang here
func _hang() -> void:
	var t := _tripod()
	t.pot.top = t.position + Vector3(0, Tripod.PIVOT - (0.0 if up else AWAY), 0)
	t.pot.global_transform = t.pot.hanging(Vector2.ZERO)
	for c in _asleep:
		if is_instance_valid(c):
			c.disabled = not up
	for b in _blocks:
		journey.kitchen.blocks.erase(b)
	if up:
		journey.kitchen.blocks.append_array(_blocks)


func _show() -> void:
	for n: Array in _hid:
		if is_instance_valid(n[0]):
			n[0].visible = up if n[1] == "up" else burns or n[1] == "glows" and glow > 0.0
	for i in slots():
		var m := _slots[i]
		var kind := slot_kind(i)
		var is_ := filled[i] == 1 and not _way.has(i)
		m.visible = not (burns and kind != "stone") and not (_handed and kind in ["stick", "log"])
		m.material_override = thing(kind).mat if is_ else Grey.ghost()
		m.layers = 1 if is_ else 2
		var t := slot_place(i)
		if _pop.has(i):
			var k := clampf(_pop[i] / 0.32, 0.0, 1.0)
			t.origin.y += 0.07 * sin(PI * k) * (1.0 - k)
			t.basis = Basis.from_scale(Vector3(1.0 + 0.22 * sin(TAU * k) * (1.0 - k), 1.0 - 0.30 * sin(TAU * k) * (1.0 - k), 1.0 + 0.22 * sin(TAU * k) * (1.0 - k))) * t.basis
		m.transform = t
	for n in _loose:                                         # what is left over lies there until the next morning
		n.visible = not burns or Day.number <= 1
	_ghosts.visible = burns and _poles_now <= 0.05 and not up and not packed
	_bundle.get_child(0).disabled = up or packed
	for m in _rods:
		m.visible = not up and not packed
	_pot.visible = not up and not packed


# ------------------------------------------------------------ how many are missing

func _make_counts() -> void:
	_over.top_level = true
	add_child(_over)
	for k: String in KINDS:
		var n := Node3D.new()
		var m := MeshInstance3D.new()
		m.mesh = thing(k).mesh
		m.material_override = thing(k).mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.scale = Vector3.ONE * {stone = 0.62, leaf = 0.55, stick = 0.55, log = 0.62}[k]
		m.rotation = Vector3(0.35, 0.5, 0.0) if k in ["stone", "leaf"] else Vector3(0.0, 0.0, 0.75)
		n.add_child(m)
		var l := Label3D.new()
		l.font = preload("res://assets/ui/name.ttf")
		l.font_size = 32
		l.outline_size = 10
		l.pixel_size = 0.0062
		l.modulate = Color(0.95, 0.93, 0.86)
		l.outline_modulate = Color(0.06, 0.05, 0.04)
		l.position = Vector3(0.0, -0.19, 0.06)
		l.layers = 2
		n.add_child(l)
		_over.add_child(n)
		_counts[k] = [n, l]


func _count() -> void:
	var cam := get_viewport().get_camera_3d()
	_over.visible = cam != null and not complete()
	if not _over.visible:
		return
	var at := global_position + Vector3.UP * 0.98
	var far := Vector2(cam.global_position.x - at.x, cam.global_position.z - at.z)
	_over.global_transform = Transform3D(Basis(Vector3.UP, atan2(far.x, far.y)).scaled(Vector3.ONE * clampf(far.length() * 0.34, 0.80, 2.4)), at + Vector3.UP * clampf(far.length() * 0.07, 0.0, 0.50))
	var full := journey.kitchen.my_cook() and journey.kitchen.my_cook().hands.any(func(h: Hand) -> bool: return h.held is JourneyLoad)
	Grey.ghost().set_shader_parameter("want", 1.0 if full else 0.0)
	var row := []
	for k: String in KINDS:
		var n := wanted(k)
		_counts[k][0].visible = n > 0
		if n > 0:
			_counts[k][1].text = str(n)
			row.append(_counts[k][0])
	for i in row.size():
		row[i].position = Vector3((i - (row.size() - 1) * 0.5) * 0.34, 0.0, 0.0)


func _process(dt: float) -> void:
	_fly(dt)
	_glitter(dt)
	_hearth().closed = not complete()
	for i: int in _pop.keys():
		_pop[i] += dt
		if _pop[i] > 0.32:
			_pop.erase(i)
	if complete() and _way.is_empty() and _pop.is_empty() and not _handed:
		_handed = true
		for b in _hearth().wood:
			b.late = false
		_hearth()._build()
	if glow >= 1.0 and not burns:
		blown = minf(1.0, blown + dt / CATCH)
		if blown >= 1.0:
			light(false)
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
	_blaze = maxf(0.0, _blaze - dt / 1.1)
	var t := Time.get_ticks_msec() * 0.001
	_light.light_energy = (0.35 * glow + 1.1 * blown) * (0.8 + 0.2 * sin(t * 9.0)) if not burns else 7.0 * _blaze * _blaze
	_light.omni_range = 2.2 + 7.0 * _blaze
	_show()
	_count()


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
		_rods[i].transform = Transform3D(lean, mid + start) * _pole(i, wide)
	_bundle.transform = Transform3D(lean * Basis(Vector3.RIGHT, PI * 0.5), mid + start + lean * Vector3(0, 1.15, 0))
	var k := smoothstep(0.0, 1.0, clampf(_pot_t, 0.0, 1.0))
	_pot.position = STANDS.lerp(Vector3(0, Tripod.PIVOT - Hung.LONG, 0), k) + Vector3.UP * 0.35 * sin(PI * k)


func _pole(i: int, wide: float) -> Transform3D:
	var a := deg_to_rad(Tripod.TURN[i])
	var foot := Vector3(sin(a), 0, -cos(a)) * lerpf(0.065, Tripod.FOOT, wide)
	var top := Vector3(0, Tripod.CROSS + 0.12 * (1.0 - wide), 0) + Vector3(cos(a), 0, sin(a)) * lerpf(0.02, Tripod.PASS, wide)
	var y := (top - foot).normalized()
	var x := y.cross(Vector3.FORWARD).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), foot)


## `to` says every frame where it goes, `then` what happens when it is there
func fly(piece: Dictionary, from: Transform3D, to: Callable, secs: float, arc: float, then: Callable, late := 0.0, spin := 0.6) -> void:
	var m := MeshInstance3D.new()
	m.mesh = piece.mesh
	m.material_override = piece.mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.top_level = true
	add_child(m)
	m.global_transform = from
	_flying.append({node = m, from = from, to = to, t = -late, secs = secs, arc = arc, then = then, spin = spin, grow = piece.get("grow", Vector3.ONE)})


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
		if f.grow != Vector3.ONE:                            # it unfolds on its way
			f.node.basis = f.node.basis * Basis.from_scale((f.grow as Vector3).lerp(Vector3.ONE, e))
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
		s.v += Vector3.DOWN * float(s.get("g", 5.0)) * dt
		s.p += s.v * dt
		if s.t <= 0.0:
			_sparks.erase(s)
		elif n < 160:
			mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * s.s), s.p))
			mm.set_instance_color(n, s.c if s.has("c") else Color(1.0, 0.75, 0.30).lerp(Color(1.0, 0.35, 0.10), clampf(1.0 - s.t * 3.0, 0.0, 1.0)))
			n += 1
	for g in _glows() if glow > 0.0 and not burns else []:
		if n < 160:
			mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * g[1]), g[0]))
			mm.set_instance_color(n, Color(1.0, 0.30 + 0.35 * blown, 0.08))
			n += 1
	if not complete():                                       # what one still needs winks now and then
		var want := {}
		var now := Time.get_ticks_msec() * 0.001
		for i in gone.size():
			var kind: String = scatter()[i].kind
			if not want.has(kind):
				want[kind] = wanted(kind)
			var beat := fposmod(now * 0.45 + i * 0.381, 1.0) * 6.0
			if gone[i] == 0 and want[kind] > 0 and beat < 1.0 and n < 160:
				mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * 0.034 * sin(PI * beat)), scatter()[i].at.origin + Vector3(0.05, 0.13 + 0.10 * beat, 0.02)))
				mm.set_instance_color(n, Color(0.95, 0.96, 0.88))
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
	return {filled = filled.duplicate(), gone = gone.duplicate(), glow = glow, blown = blown, burns = burns, poles = poles, packed = packed}


## `stones` and `kindled`: how it was told before one could throw everything in in any order
func unpack(w: Dictionary) -> void:
	filled.fill(0)
	gone.fill(0)
	if w.has("filled"):
		for i in mini(filled.size(), w.filled.size()):
			filled[i] = w.filled[i]
		for i in mini(gone.size(), w.gone.size()):
			gone[i] = w.gone[i]
	else:
		for i in slots():
			filled[i] = int(w.get("stones", 0) == 2 if slot_kind(i) == "stone" else w.get("kindled", false))
	glow = w.get("glow", 0.0)
	blown = w.get("blown", 0.0)
	burns = w.get("burns", false)
	poles = 1.0 if w.get("poles", 0.0) >= 1.0 else 0.0
	packed = w.get("packed", false)
	at_once()


## Begun again, and somebody's armful is lost: then enough lies there again
func mend() -> void:
	for k: String in KINDS:
		var short := missing(k)
		for l in loads():
			short -= l.count(k)
		for i in gone.size():
			short -= int(scatter()[i].kind == k and gone[i] == 0)
		for i in gone.size():
			if short > 0 and scatter()[i].kind == k and gone[i] and not loads().any(func(l: JourneyLoad) -> bool: return i in l.has):
				gone[i] = 0
				short -= 1
	_set_loose()
