class_name CampFire
extends Node3D
## The first fire at a camping place, built by hand. Hassan, 2026-12-29: "the rocks must touch each other", "the carrying of stuff must be real";
## 2026-12-30: "more easy and gamified", "i still want immersion in stuff that are effortless to the player". So there is little to do and much to see:
##   where it belongs one sees all that is missing, like chalk on glass
##   three stacks of stones and one armful of wood and dry leaves lie round the camp (load.gd): a click takes one up, you carry it over
##   hold the button there: your hands set the stack down gap by gap, and in every gap its lowest stone stays (input/jobs/journey_ring.gd)
##   the stones close to a ring without a gap: any of them fits beside any other, see tools/art/fireplace.py
##   the same with the wood: on your knees, leaves first, then stick after stick leans on them (journey_wood.gd)
##   then you take the two flints that lie there and strike them, once if you let go in the right moment, else three times (journey_spark.gd)
##   the bundle of poles and the pot lie beside it: one carries them over the fire oneself, see travel/travel.gd
## What has happened is told through journey.gd, this is what it is and how it looks. Until the wood burns the place has no fire at all.

const KINDS := ["stone", "leaf", "stick", "log"]
const NEED := {stone = 11, leaf = 3, stick = 3, log = 4}
const RING := 0.575                          # the same numbers as in tools/art/fireplace.py
const SUNK := 0.028
const STONES := 11
const GAPS := [1.09, 0.92, 1.12, 0.95, 1.03, 0.88, 1.10, 0.97, 1.06, 0.90, 0.98]      # no two of them are equally wide
const LOADS := [[0.88, 1.92, 200], [-1.98, 0.42, 80], [-0.42, -2.05, 5], [0.66, -2.12, -32]]      # where they lie at first, from the middle of the fire: x, z, turned by degrees. Three stacks of stones, then the wood
const FLINTS := [[0.19, 0.81, 40], [0.32, 0.77, 170]]      # and the two flints, right beside the ring
const LIES := Vector3(1.55, 0.09, -0.75)       # the bundle of poles beside the ring, seen from the fire
const STANDS := Vector3(1.55, 0.0, 1.75)       # and the pot, where you come by with the poles
const HITS := 0.34                           # what one strike brings; one in the right moment is enough
const CATCH := 1.5                           # seconds from the last spark to the first flames
const ASHES := 11.0                          # and until ash and embers lie everywhere
const GROWS := 4.0                           # and from there to a good fire

var journey: Journey
var middle := Clearing.FIRE                  # of this fire, on the ground: everything here is seen from there
var filled := PackedByteArray()              # by slot, eleven stones, three heaps of leaves, three sticks, four logs: 1 + the number of the piece that lies there, 0: none
var glow := 0.0                              # 0..1: how well the leaves have caught
var blown := 0.0                             # 0..1: and how much of it has become a flame
var burns := false
var poles := 0.0                             # 1: the tripod stands here, 0: it is a bundle, wherever that is
var up := false                              # the pot hangs
var packed := false                          # poles and pot are with the cart, see travel/travel.gd: nothing of them is here

var _soon := {}                              # slot -> [piece, seconds]: my own hands have laid it there, and the host hasn't said so yet
var _passes := {}                            # peer -> [piece, slot, hand, its picture]: what is just on its way from somebody's arm into the fire
var striker := 0                             # who has the two flints, 0: they lie beside the ring
var _flints: Array[MeshInstance3D] = []
var _slots: Array[MeshInstance3D] = []       # what lies there, or its outline
var _wears := []                             # slot -> the number of the piece whose shape it shows
var _aimed := -1                             # the gap somebody is about to fill
var _covered := false                         # and the piece is already in it
var _aimed_at := 0                           # and in which picture that was said
var _age := 99.0                             # seconds since the flames came up
var _blaze := 0.0
var _sparks: Array[Dictionary] = []
var _spark_mesh := MultiMeshInstance3D.new()
var _light := OmniLight3D.new()
var _hid: Array = []                         # [node, was visible]
var _asleep: Array[CollisionShape3D] = []
var _logs: MeshInstance3D
var _logs_was: Mesh
var _blocks: Array[Vector3] = []
static var _heap: SphereMesh                 # the outline of a heap of leaves: single leaves would only be a white tangle
static var _faint: ShaderMaterial            # what is missing
static var _meant: ShaderMaterial            # what is missing, and you have one in your hands
static var _here: ShaderMaterial             # and there it would go
static var _stone: ShaderMaterial            # the ring, that gets black
static var _tinder: ShaderMaterial           # and the leaves in it


static func _paints() -> void:
	if _faint:
		return
	_heap = SphereMesh.new()
	_heap.radius = 0.12
	_heap.height = 0.10
	_heap.is_hemisphere = true
	_heap.radial_segments = 20
	_heap.rings = 5
	_faint = Grey.ghost().duplicate()
	_meant = Grey.ghost().duplicate()
	_here = Grey.ghost().duplicate()
	_faint.set_shader_parameter("want", 0.0)
	_meant.set_shader_parameter("want", 0.45)
	_here.set_shader_parameter("want", 1.4)
	for g: ShaderMaterial in [_faint, _meant, _here]:
		g.set_shader_parameter("strong", 0.62)
	_stone = FireLoad.mat().duplicate()
	_tinder = FireLoad.mat().duplicate()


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


static func now() -> CampFire:
	return Journey.fire_now()


## where load `n` lies at first
func lies(n: int) -> Transform3D:
	var l: Array = LOADS[n]
	var p := Vector2(middle.x + l[0], middle.z + l[1])
	return Transform3D(Basis(Vector3.UP, deg_to_rad(l[2])), Vector3(p.x, Clearing.high(p) + 0.004, p.y))


## and flint `i`
func flint_lies(i: int) -> Transform3D:
	var l: Array = FLINTS[i]
	var p := Vector2(middle.x + l[0], middle.z + l[1])
	return Transform3D(Basis(Vector3.UP, deg_to_rad(l[2])), Vector3(p.x, Clearing.high(p) + 0.004, p.y))


## the shape of the wood that is piece `i`
static func timber(i: int) -> Timber:
	return timbers_kept()[_wood(slot_kind(i), i - first_slot(slot_kind(i)))]


## logs first, then sticks: as the hearth has them
static func _wood(kind: String, nth: int) -> int:
	return nth if kind == "log" else NEED.log + nth


## four split logs and three sticks: enough for the first soup
static func timbers() -> Array[Timber]:
	var out: Array[Timber] = []
	for i in 4:
		var t := Timber.whole(320 + i, 0.086, 0.31)
		for n in 2:
			var side := t.best_split()
			t = t.split(side, side.dot(t.middle()), 1 + n)[(i >> n) & 1]
		out.append(t)
	for i in 3:
		out.append(Timber.whole(340 + i, 0.022, 0.40, true))
	return out


func _hearth() -> Hearth:
	return (journey.kitchen.get_node("Fire") as Fire).camp


func _tripod() -> Tripod:
	return journey.kitchen.get_node("Tripod") as Tripod


# ------------------------------------------------------------ the place before there is a fire

func _ready() -> void:
	position = middle
	filled.resize(slots())
	_paints()
	for i in slots():
		var m := MeshInstance3D.new()
		m.name = "Slot_%d" % i
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_slots.append(m)
		_wears.append(-1)
	for i in 2:
		var m := MeshInstance3D.new()
		m.name = "Flint_%d" % i
		m.mesh = FireLoad.look(slots() + i).mesh
		m.material_override = FireLoad.mat()
		m.top_level = true
		add_child(m)
		_flints.append(m)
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
	_hid.append([t, "stands"])
	for c: CollisionShape3D in t.find_children("*", "CollisionShape3D", true, false):
		_asleep.append(c)
	for i in 3:
		var a := deg_to_rad(Tripod.TURN[i])
		_blocks.append(Vector3(position.x + sin(a) * Tripod.FOOT, position.z - cos(a) * Tripod.FOOT, 0.27))
		_blocks.append(Vector3(position.x + sin(a) * Tripod.FOOT * 0.76, position.z - cos(a) * Tripod.FOOT * 0.76, 0.22))


## it is over: everything as it was
func leave() -> void:
	burns = true
	up = true
	poles = 1.0
	_solid()
	_show()
	if _logs:
		_logs.mesh = _logs_was
	for n: Array in _hid:
		if is_instance_valid(n[0]):
			n[0].visible = true
	_spreads(1.0)
	_hearth().seats.clear()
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


## the loads that lie about or are in somebody's hands
func loads() -> Array[FireLoad]:
	var out: Array[FireLoad] = []
	for it in journey.kitchen.items:
		if it is FireLoad:
			out.append(it)
	return out


## has the fire got this piece? Also if only my own hands know it so far
func has(piece: int) -> bool:
	return filled.has(piece + 1) or _soon.values().any(func(s: Array) -> bool: return s[0] == piece) or _passes.values().any(func(q: Array) -> bool: return q[0] == piece)


## is there room in this gap? The same
func is_open(slot: int) -> bool:
	return filled[slot] == 0 and not _soon.has(slot)


## May one of these be laid now? Wood leans on the leaves, so they come first
func may(kind: String) -> bool:
	return kind in KINDS and missing(kind) > 0 and (kind in ["stone", "leaf"] or range(first_slot("leaf"), first_slot("leaf") + NEED.leaf).all(func(i: int) -> bool: return not is_open(i)))


## The empty gap that comes next for this stone or piece of wood, or -1. `from`: where the cook stands. A stone goes into the gap that is nearest to there, or,
## with `last`, to the gap before; wood and leaves are laid from where one kneels: what is farthest away first, so that no arm goes through what stands already
func gap(kind: String, from: Vector2, last := -1) -> int:
	if not may(kind):
		return -1
	var me := (from - Vector2(position.x, position.z)).normalized()
	if last >= 0 and kind == "stone":
		var o := slot_place(last).origin
		me = Vector2(o.x, o.z).normalized()
	var best := -1
	var least := INF
	for i in range(first_slot(kind), first_slot(kind) + NEED[kind]):
		if not is_open(i):
			continue
		var o := slot_place(i).origin
		var d := Vector2(o.x, o.z).dot(me) if kind != "stone" else absf(me.angle_to(Vector2(o.x, o.z)))
		if d < least - 0.001:
			least = d
			best = i
	return best


## this gap is meant right now: its outline is brighter. `there`: the piece itself is in it, so the outline goes
func aim(slot: int, there := false) -> void:
	_aimed = slot
	_covered = there
	_aimed_at = Engine.get_process_frames()


## all of it is there
func complete() -> bool:
	return not filled.has(0)


func can_strike() -> bool:
	return complete() and not burns


## is this place in the ring, or right beside it?
func here(p: Vector3, more := 0.0) -> bool:
	return Vector2(p.x - position.x, p.z - position.z).length() < RING + 0.35 + more


## the nearest load on the ground that is still needed, or null. Of the wood one, if `wood`
func near(p: Vector3, far: float, wood := false) -> FireLoad:
	var best: FireLoad = null
	for it in loads():
		var d := Vector2(it.global_position.x - p.x, it.global_position.z - p.z).length()
		if d < far and it.holders.is_empty() and (it.stones() != wood):
			far = d
			best = it
	return best


# ------------------------------------------------------------ and what it does

## My own hands have set it down there. One hears it at once, and it lies there, also if the host says so a little later
func set_down(slot: int, piece: int) -> void:
	_soon[slot] = [piece, 2.5]
	_sounds(slot)
	_refresh()


## Piece `n` lies in this gap now, for everybody: the hands have set it down there, so nothing has to move any more
func lay(slot: int, n: int) -> void:
	filled[slot] = n + 1
	for who: int in _passes.keys():
		if _passes[who][0] == n:
			pass_on(who)
	if _soon.has(slot) and _soon[slot][0] == n:
		_soon.erase(slot)
	else:
		_soon.erase(slot)
		_sounds(slot)
	if complete():
		_give_wood()
	_refresh()
	_show()


func _refresh() -> void:
	for l in loads():
		l.refresh()


func _sounds(slot: int) -> void:
	var kind := slot_kind(slot)
	var at := to_global(slot_place(slot).origin)
	Sfx.play({stone = "stone", leaf = "rustle", stick = "wood_knock", log = "wood_knock"}[kind], at, 0.9, {stone = 0.72, leaf = 0.9, stick = 1.2, log = 0.95}[kind] + 0.02 * (slot % 5))
	if kind == "stone":
		Sfx.play("thud", at, 0.45, 0.95)
		_dust(at, 5, 0.35)
	Sfx.buzz(12)


## Somebody's hand has taken this piece out of the armful and brings it into that gap. piece -1: no more
func pass_on(who: int, piece := -1, slot := -1, hand := 0) -> void:
	if _passes.has(who):
		_passes[who][3].queue_free()
		_passes.erase(who)
	if piece >= 0:
		var l := FireLoad.look(piece)
		var m := MeshInstance3D.new()
		m.mesh = l.mesh
		m.material_override = l.mat
		m.top_level = true
		add_child(m)
		_passes[who] = [piece, slot, hand, m]
	_refresh()


## where the hand has this piece, seen from it: a handful of leaves from above, wood near the end that will be up
static func held_at(piece: int) -> Vector3:
	return Vector3(0, 0.055, 0) if slot_kind(piece) == "leaf" else Vector3(0, timber(piece).half * 0.55, 0)


## how it lies when it is `k` of the way from the armful into its gap
func on_its_way(piece: int, slot: int, k: float, from: Transform3D) -> Transform3D:
	var to := global_transform * slot_place(slot)
	var e := smoothstep(0.0, 1.0, k)
	var b := Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), e))
	return Transform3D(b, (from * held_at(piece)).lerp(to * held_at(piece), e) + Vector3.UP * 0.10 * sin(PI * k) - b * held_at(piece))


## the piece is where the hand is
func _carry_over() -> void:
	for who: int in _passes.keys():
		var q: Array = _passes[who]
		var c: Cook = journey.kitchen.cooks.get(who)
		var l := journey.kitchen.thing(FireLoad.FIRST + FireLoad.of(q[0])) as FireLoad
		if c == null or l == null:
			pass_on(who)
			continue
		if c.local:
			continue                                               # his own hand says it exactly, see journey_wood.gd
		var a := l.piece_at(q[0]) * held_at(q[0])
		var b := global_transform * slot_place(q[1]) * held_at(q[0])
		var p: Vector3 = c.hands[q[2]].global_transform * Fingers.hollow(0.02)
		var k := clampf((p - a).dot(b - a) / maxf(0.0001, (b - a).length_squared()), 0.0, 1.0)
		var t := on_its_way(q[0], q[1], k, l.piece_at(q[0]))
		(q[3] as MeshInstance3D).global_transform = Transform3D(t.basis, p - t.basis * held_at(q[0]))


func passing(who: int, at: Transform3D) -> void:
	if _passes.has(who):
		(_passes[who][3] as MeshInstance3D).global_transform = at


## the hearth has it now
func _give_wood() -> void:
	var h := _hearth()
	h.wood.clear()
	h.seats.clear()
	for i in slots():
		if slot_kind(i) in ["stick", "log"]:
			var t := timber(filled[i] - 1)
			h.seats[t.log] = h.global_transform.affine_inverse() * global_transform * slot_place(i)
			h.add(t, true)
			h.wood[-1].late = false
	h._build()


static var _timbers: Array[Timber] = []

static func timbers_kept() -> Array[Timber]:
	if _timbers.is_empty():
		_timbers = timbers()
	return _timbers


## where gap `i` is, seen from the fire
func slot_place(i: int, piece := -2) -> Transform3D:
	if piece == -2:
		piece = filled[i] - 1
	var nth := i - first_slot(slot_kind(i))
	match slot_kind(i):
		"stone":
			return ring_place(nth)
		"leaf":
			var a := TAU * nth / 3.0 + 0.4
			return Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * 0.085, 0.0, sin(a) * 0.085))
	# seven pieces round the leaves, wood and sticks in turn, an odd number: no two of them make one straight line. Their feet stand on the ground, their ends lie on the heap
	var t := timbers_kept()[_wood(slot_kind(i), nth)] if piece < 0 else timber(piece)
	var a := TAU * (nth * 2 + int(slot_kind(i) == "stick")) / 7.0 + 0.62 + 0.06 * sin(i * 2.3)
	var lean := 0.31 + 0.03 * sin(i * 1.7)
	var out := Vector3(cos(a), 0, sin(a))
	var d := -out * cos(lean) + Vector3.UP * sin(lean)
	var foot := out * 0.415 + Vector3.UP * (t.slim() * 0.5 * cos(lean) + 0.006)
	return Transform3D(Basis(Quaternion(Vector3.UP, d)) * Basis(Vector3.UP, i * 1.9), foot + d * t.half)


## how wide the gap for stone `i` is, against one of eleven that are all the same
static func widen(i: int) -> float:
	return tan(_turn(i + 1) * 0.5 - _turn(i) * 0.5) / tan(PI / STONES)


## where gap `i` begins, radians
static func _turn(i: int) -> float:
	var sum := 0.0
	var to := 0.0
	for k in STONES:
		sum += GAPS[k]
		to += GAPS[k] if k < i else 0.0
	return TAU * to / sum


## How the stone in gap `i` lies, before it is widened. Side by side they always touch: both ends of every one lie on the line to its neighbour
static func ring_place(i: int) -> Transform3D:
	var a := (_turn(i) + _turn(i + 1)) * 0.5 + 0.3
	var out := Vector3(cos(a), 0, sin(a))
	return Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), out * RING + Vector3.DOWN * SUNK)


## two stones have met: `much` 0..1, how hard
func strike(much: float, at: Vector3) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = Time.get_ticks_msec()
	var there := (global_position + Vector3.UP * 0.10 - at) * 1.6      # most of them fall into the leaves
	for i in int(12 + 26 * much) + (50 if much >= 0.999 else 0):
		_sparks.append({p = at, v = there * r.randf_range(0.2, 1.3) + Vector3(r.randf_range(-0.7, 0.7), r.randf_range(-0.1, 1.0), r.randf_range(-0.7, 0.7)) * (0.6 + 0.7 * much), t = r.randf_range(0.18, 0.5), s = r.randf_range(0.006, 0.012)})
	Sfx.play("stone", at, 0.5 + 0.5 * much, 1.55 + 0.2 * r.randf())
	if complete() and not burns and glow < 1.0:
		glow = 1.0 if much >= 0.999 else minf(1.0, glow + HITS)
		_blaze = maxf(_blaze, 0.25)
		if glow >= 1.0:
			Sfx.play("ember", global_position, 0.8)
			Sfx.play("hiss", global_position, 0.25, 1.3)


## It burns. `quiet`: it did so already when one came. Otherwise the flames come up out of the leaves by and by
func light(quiet: bool) -> void:
	burns = true
	glow = 1.0
	blown = 1.0
	_solid()
	var h := _hearth()
	h.cold = false
	h.closed = false
	if quiet:
		_age = 99.0
		return
	_age = 0.0
	h.flame = 0.10
	h.embers = 0.10
	h._shown = Vector2(0.10, 0.10)
	Sfx.play("ember", global_position, 0.8)
	Sfx.play("whoosh", global_position, 0.30, 0.75)
	Sfx.buzz(40)


## the first seconds: small flames in the leaves, then the sticks catch, then the logs
func _grow(dt: float) -> void:
	_age += dt
	if not burns or _age > GROWS:
		return
	var k := _age / GROWS
	var h := _hearth()
	h.flame = maxf(h.flame, lerpf(0.10, 1.0, k * k * (3.0 - 2.0 * k)))
	h.embers = maxf(h.embers, lerpf(0.10, 0.45, k))
	for b in h.wood:
		b.lit = maxf(b.lit, clampf(k * (1.5 if b.t.twig else 1.0) - (0.0 if b.t.twig else 0.35), 0.0, 0.75))


## what jumps up from the ground
func _dust(at: Vector3, many: int, fast: float) -> void:
	for i in many:
		var a := TAU * (i + randf()) / many
		_sparks.append({p = at + Vector3(cos(a) * 0.08, 0.02, sin(a) * 0.08), v = Vector3(cos(a), randf_range(0.5, 1.3), sin(a)) * fast * randf_range(0.5, 1.0), t = randf_range(0.2, 0.45), s = randf_range(0.012, 0.024), g = 4.0, c = Color(0.30, 0.24, 0.17)})


## Where poles and pot are, travel/travel.gd says in every picture: `stands` here over the fire, the pot `hangs` there, or both are `away` with the cart
func gear(stands: bool, hangs: bool, away: bool) -> void:
	packed = away
	up = hangs
	if stands != (poles >= 1.0) or stands != _firm:
		poles = float(stands)
		_solid()


# ------------------------------------------------------------ how it looks

## no growing, no dust: as it is
func at_once() -> void:
	_age = 99.0
	up = poles >= 1.0
	var h := _hearth()
	h.cold = not burns
	h.closed = not complete()
	if not burns:
		h.wood.clear()
		if complete():
			_give_wood()
		h._build()
	_solid()
	_show()
	var t := journey.kitchen.get_node_or_null("Travel") as Travel
	if t:
		t.as_told()


var _firm := false


## where poles stand nobody walks through
func _solid() -> void:
	_firm = poles >= 1.0
	for c in _asleep:
		if is_instance_valid(c):
			c.disabled = not _firm
	for b in _blocks:
		journey.kitchen.blocks.erase(b)
	if _firm:
		journey.kitchen.blocks.append_array(_blocks)
	var embers := Vector3(Fire.PATCH.x, Fire.PATCH.z, 0.30)      # and where embers are raked together nothing is, as long as nothing burns
	journey.kitchen.blocks.erase(embers)
	if burns:
		journey.kitchen.blocks.append(embers)


func _show() -> void:
	var embers := journey.kitchen.get_node("Fire") as Fire
	_spreads(clampf(_age / ASHES, 0.0, 1.0) if burns else 0.0)
	for n: Array in _hid:
		if is_instance_valid(n[0]):
			n[0].visible = _firm if n[1] == "stands" else burns and (n[0] != embers._lumps or _age > ASHES) or n[1] == "glows" and glow > 0.0
	var mine := []
	var cook: Cook = journey.kitchen.my_cook()
	for hand in cook.hands if cook else []:
		if hand.held is FireLoad:
			mine.append_array(["stone"] if hand.held.stones() else ["leaf", "stick", "log"])
	if _aimed_at < Engine.get_process_frames() - 1:
		_aimed = -1
	var ash := clampf((_age - 0.5) / GROWS, 0.0, 1.0) if burns else 0.0
	_stone.set_shader_parameter("soot", clampf(_age / 40.0, 0.0, 1.0) if burns else 0.0)
	_tinder.set_shader_parameter("soot", clampf(0.55 * glow + 0.5 * blown + ash, 0.0, 1.6))
	for i in slots():
		var m := _slots[i]
		var kind := slot_kind(i)
		var has_ := filled[i] if filled[i] > 0 else int(_soon[i][0]) + 1 if _soon.has(i) else 0
		var lies := has_ > 0
		var wood := kind in ["stick", "log"]
		m.visible = kind == "stone" or (not wood or not complete()) and ash < 1.0 and (lies or may(kind) or not wood)
		if i == _aimed and _covered and not lies:
			m.visible = false
		if not m.visible:
			continue
		var n := has_ - 1 if lies else i if kind != "leaf" else -2
		if _wears[i] != n:
			_wears[i] = n
			m.mesh = FireLoad.look(n).mesh if n >= 0 else _heap
		m.material_override = WoodPiece.paint() if lies and wood else _stone if lies and kind == "stone" else _tinder if lies else _here if i == _aimed else _meant if kind in mine else _faint
		m.layers = 1 if lies else 2
		var t := slot_place(i, has_ - 1)
		if kind == "stone":
			t.basis = t.basis * Basis.from_scale(Vector3(widen(i), 1.0, 1.0))
		elif kind == "leaf":
			t.basis = t.basis * Basis.from_scale(Vector3(1.0, 1.0 - 0.85 * ash, 1.0))
		m.transform = t


var _spread := -1.0


## the ash comes out of the fire by and by, and last it lies where embers are raked together
func _spreads(to: float) -> void:
	if to != _spread:
		_spread = to
		(journey.kitchen.get_node("Fire") as Fire)._bed.set_shader_parameter("spread", to)


func _process(dt: float) -> void:
	for i: int in _soon.keys():
		_soon[i][1] -= dt
		if _soon[i][1] <= 0.0:                                 # somebody else was quicker: I still have it
			_soon.erase(i)
			_refresh()
	_carry_over()
	_two_flints()
	_glitter(dt)
	_hearth().closed = not complete()
	_grow(dt)
	if glow >= 1.0 and not burns:
		blown = minf(1.0, blown + dt / CATCH)
		if blown >= 1.0:
			light(false)
	_blaze = maxf(0.0, _blaze - dt / 0.5)
	var t := Time.get_ticks_msec() * 0.001
	_light.light_energy = (0.35 * glow + 1.1 * blown) * (0.8 + 0.2 * sin(t * 9.0)) if not burns else 1.6 * maxf(0.0, 1.0 - _age / GROWS)
	_light.light_energy += 0.8 * _blaze
	_show()


## They lie beside the ring, or are in the hands of whoever strikes them
func _two_flints() -> void:
	var c: Cook = journey.kitchen.cooks.get(striker) if striker else null
	if striker and c == null:
		striker = 0
	for i in 2:
		var mid := _flints[i].mesh.get_aabb().get_center()
		if c == null:
			_flints[i].global_transform = flint_lies(i)
		else:
			_flints[i].global_transform = c.hands[i].global_transform * flint_in_hand(c.hands[i].side, mid)


## a flint in the fist, seen from the hand; it looks out between thumb and fingers
static func flint_in_hand(side: float, mid: Vector3) -> Transform3D:
	var b := Basis(Vector3.UP, side * 0.4)
	return Transform3D(b, Fingers.hollow(0.026) - b * mid)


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
	return {pieces = filled.duplicate(), glow = glow, blown = blown, burns = burns, poles = poles, packed = packed, striker = striker}


## `stones` and `kindled`: all of it lies there, as the travel part says it
func unpack(w: Dictionary) -> void:
	filled.fill(0)
	if w.has("pieces"):
		for i in mini(filled.size(), w.pieces.size()):
			filled[i] = w.pieces[i]
	elif w.has("stones") or w.get("burns", false):
		for i in slots():
			filled[i] = i + 1 if w.get("burns", false) or (w.get("stones", 0) == 2 if slot_kind(i) == "stone" else w.get("kindled", false)) else 0
	glow = w.get("glow", 0.0)
	blown = w.get("blown", 0.0)
	burns = w.get("burns", false)
	poles = 1.0 if w.get("poles", 0.0) >= 1.0 else 0.0
	packed = w.get("packed", false)
	_soon.clear()
	for who: int in _passes.keys():
		pass_on(who)
	striker = w.get("striker", 0)
	mend()
	_refresh()
	at_once()


## Every piece is either in the fire or in a load somewhere in the camp, never both and never lost
func mend() -> void:
	var k: Kitchen = journey.kitchen
	for n in FireLoad.OF.size():
		var used: bool = burns or FireLoad.OF[n].all(func(i: int) -> bool: return filled.has(i + 1))
		var it := k.thing(FireLoad.FIRST + n)
		if used and it:
			k.remove_item(it.id)
		elif not used and it == null:
			k.make("fire_stones" if n < 3 else "fire_wood", FireLoad.FIRST + n, lies(n)).shelve(true)


## the endless camp has none of them
func clear() -> void:
	for it in loads():
		journey.kitchen.remove_item(it.id)
