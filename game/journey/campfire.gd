class_name CampFire
extends Node3D
## The first fire at a camping place, built by hand. Hassan, 2026-12-29: "the rocks must touch each other", "the carrying of stuff must be real",
## "i take rocks one by one".
##   where it belongs one sees all that is missing, like chalk on glass
##   stones, dry leaves, sticks and wood lie round the camp, each a thing of its own (piece.gd): one takes it, carries it and lays it where one looks
##   the stones close to a ring without a gap: any of them fits beside any other, see tools/art/fireplace.py
##   the leaves come first, wood leans on them. A stone may come at any time
##   a flint in each hand, three strikes over the leaves: they smoulder, and the flame grows from there
##   the bundle of poles opens into the tripod, and the pot goes up on its chain
## What has happened is told through journey.gd, this is what it is and how it looks. Until the wood burns the place has no fire at all.

const KINDS := ["stone", "leaf", "stick", "log"]
const NEED := {stone = 11, leaf = 3, stick = 3, log = 4}
const RING := 0.575                          # the same numbers as in tools/art/fireplace.py
const SUNK := 0.028
const STONES := 11
const GAPS := [1.09, 0.92, 1.12, 0.95, 1.03, 0.88, 1.10, 0.97, 1.06, 0.90, 0.98]      # no two of them are equally wide
## where they lie at first, from the middle of the fire: x, z, turned by degrees. Stones in three loose heaps, the leaves as the wind has left them
const LIE := {
	stone = [[2.25, 1.15, 200], [2.62, 0.86, 235], [2.17, 0.66, 260], [2.55, 0.42, 250], [-2.30, 0.62, 95], [-2.66, 0.30, 70], [-2.28, 0.10, 100], [-2.62, -0.22, 80], [0.10, -2.42, 10], [-0.33, -2.62, -20], [0.54, -2.66, 25]],
	leaf = [[1.05, 2.00, 0], [1.27, 2.13, 130], [0.98, 2.24, 250]],
	stick = [[-1.62, -2.18, 20], [-1.56, -2.30, 26], [-1.72, -2.43, 15]],
	log = [[1.52, -2.20, -32], [1.60, -2.33, -28], [1.68, -2.45, -36], [1.75, -2.58, -30]],
	flint = [[0.42, 1.12, 40], [0.55, 1.09, 170]],
}
const LIES := Vector3(1.55, 0.09, -0.75)     # the bundle of poles beside the ring, seen from the fire
const STANDS := Vector3(-1.35, 0.0, -0.70)   # and the pot
const AWAY := 40.0                           # so deep under the ground the real pot waits until it hangs
const HITS := 0.38                           # what one good strike brings
const CATCH := 2.6                           # seconds from the last spark to the first flames
const GROWS := 4.5                           # and from there to a good fire

var journey: Journey
var filled := PackedByteArray()              # by slot, eleven stones, three heaps of leaves, three sticks, four logs: 1 + the number of the piece that lies there, 0: none
var glow := 0.0                              # 0..1: how well the leaves have caught
var blown := 0.0                             # 0..1: and how much of it has become a flame
var burns := false
var poles := 0.0                             # 0: a bundle on the ground, 1: the tripod
var up := false                              # the pot hangs
var packed := false                          # poles and pot are with the cart, see travel/travel.gd: nothing of them is here

var _slots: Array[MeshInstance3D] = []       # what lies there, or its outline
var _wears := []                             # slot -> the number of the piece whose shape it shows
var _aimed := -1                             # the gap somebody is about to fill
var _covered := false                         # and the piece is already in it
var _aimed_at := 0                           # and in which picture that was said
var _age := 99.0                             # seconds since the flames came up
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
static var _spots: Array[Dictionary] = []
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
	_stone = FirePiece.mat().duplicate()
	_tinder = FirePiece.mat().duplicate()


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


## All there is, by number, the same for everybody: {kind, nth, at}. What comes after the slots are the flints
static func scatter() -> Array[Dictionary]:
	if _spots:
		return _spots
	for kind: String in KINDS + ["flint"]:
		for i in LIE[kind].size():
			var l: Array = LIE[kind][i]
			var p := Vector2(Clearing.FIRE.x + l[0], Clearing.FIRE.z + l[1])
			var b := Basis(Vector3.UP, deg_to_rad(l[2]))
			var y := 0.0
			if kind in ["stick", "log"]:
				b = b * Basis(Vector3.BACK, PI * 0.5)
				y = timbers_kept()[_wood(kind, i)].slim() * 0.5
			_spots.append({kind = kind, nth = i, at = Transform3D(b, Vector3(p.x, Clearing.high(p) + y + 0.004, p.y))})
	return _spots


## the shape of wood number `i` in scatter()
static func timber(i: int) -> Timber:
	return timbers_kept()[_wood(scatter()[i].kind, scatter()[i].nth)]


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
	position = Clearing.FIRE
	filled.resize(slots())
	_paints()
	for i in slots():
		var m := MeshInstance3D.new()
		m.name = "Slot_%d" % i
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_slots.append(m)
		_wears.append(-1)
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


## the pieces of this kind that lie about or are in somebody's hands
func pieces(kind := "") -> Array[FirePiece]:
	var out: Array[FirePiece] = []
	for it in journey.kitchen.items:
		if it is FirePiece and (kind == "" or it.what() == kind):
			out.append(it)
	return out


## May one of these be laid now? Wood leans on the leaves, so they come first
func may(kind: String) -> bool:
	return kind in KINDS and missing(kind) > 0 and (kind in ["stone", "leaf"] or missing("leaf") == 0)


## The empty gap for this kind that is nearest to where one points, or -1. `from`: where the cook stands; nobody lays a stone behind the fire from before it,
## as long as there is another gap
func gap(kind: String, p: Vector3, from: Vector2) -> int:
	if not may(kind):
		return -1
	var best := -1
	var least := INF
	var me := (from - Vector2(position.x, position.z)).normalized()
	for i in range(first_slot(kind), first_slot(kind) + NEED[kind]):
		if filled[i]:
			continue
		var o := slot_place(i).origin
		var d := Vector2(o.x + position.x - p.x, o.z + position.z - p.z).length()
		if kind == "stone":
			d += 1.4 * maxf(0.0, 0.25 - Vector2(o.x, o.z).normalized().dot(me))
		if d < least:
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


func can_open() -> bool:
	return burns and not up and not packed


## is this place in the ring, or right beside it?
func here(p: Vector3, more := 0.0) -> bool:
	return Vector2(p.x - position.x, p.z - position.z).length() < RING + 0.35 + more


## the nearest piece on the ground that is still needed, or null
func near(p: Vector3, far: float, kind := "") -> FirePiece:
	var best: FirePiece = null
	for it in pieces(kind):
		var d := Vector2(it.global_position.x - p.x, it.global_position.z - p.z).length()
		if d < far and it.holders.is_empty() and may(it.what()):
			far = d
			best = it
	return best


## the piece that lies right beside this place on the ground, or null: a stick is thin and the ground is uneven, nobody hits it exactly
func beside(p: Vector3) -> FirePiece:
	var best: FirePiece = null
	var far := 0.13
	for it in pieces():
		var a := it.global_transform * it.shapes_middle()
		if it.what() in ["stick", "log"]:
			var h := it.global_basis.y * timber(it.number()).half
			a = Geometry3D.get_closest_point_to_segment(p, a - h, a + h)
		if it.holders.is_empty() and a.distance_to(p) < far:
			far = a.distance_to(p)
			best = it
	return best


# ------------------------------------------------------------ and what it does

## Piece `n` lies in this gap now: the hands have set it down there, so nothing has to move any more
func lay(slot: int, n: int) -> void:
	filled[slot] = n + 1
	var kind := slot_kind(slot)
	var at := to_global(slot_place(slot).origin)
	Sfx.play({stone = "stone", leaf = "rustle", stick = "wood_knock", log = "wood_knock"}[kind], at, 0.9, {stone = 0.72, leaf = 0.9, stick = 1.2, log = 0.95}[kind] + 0.02 * (slot % 5))
	if kind == "stone":
		Sfx.play("thud", at, 0.45, 0.95)
		_dust(at, 5, 0.35)
	Sfx.buzz(12)
	if complete():
		_give_wood()
	_show()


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
func slot_place(i: int) -> Transform3D:
	var nth := i - first_slot(slot_kind(i))
	match slot_kind(i):
		"stone":
			return ring_place(nth)
		"leaf":
			var a := TAU * nth / 3.0 + 0.4
			return Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * 0.085, 0.0, sin(a) * 0.085))
	# seven pieces round the leaves, wood and sticks in turn, an odd number: no two of them make one straight line. Their feet stand on the ground, their ends lie on the heap
	var t := timbers_kept()[_wood(slot_kind(i), nth)] if filled[i] == 0 else timber(filled[i] - 1)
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
	for i in int(12 + 26 * much):
		_sparks.append({p = at, v = Vector3(r.randf_range(-0.9, 0.9), r.randf_range(-0.2, 1.1), r.randf_range(-0.9, 0.9)) * (0.6 + 0.7 * much), t = r.randf_range(0.18, 0.5), s = r.randf_range(0.006, 0.012)})
	Sfx.play("stone", at, 0.5 + 0.5 * much, 1.55 + 0.2 * r.randf())
	if complete() and not burns and glow < 1.0:
		glow = minf(1.0, glow + HITS * lerpf(0.65, 1.15, much))
		_blaze = maxf(_blaze, 0.25)
		if glow >= 1.0:
			Sfx.play("ember", global_position, 0.8)
			Sfx.play("hiss", global_position, 0.25, 1.3)


## It burns. `quiet`: it did so already when one came. Otherwise the flames come up out of the leaves by and by
func light(quiet: bool) -> void:
	burns = true
	glow = 1.0
	blown = 1.0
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
	_age = 99.0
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
	_show()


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
	var mine := []
	var cook: Cook = journey.kitchen.my_cook()
	for hand in cook.hands if cook else []:
		if hand.held is FirePiece:
			mine.append(hand.held.what())
	if _aimed_at < Engine.get_process_frames() - 1:
		_aimed = -1
	var ash := clampf((_age - 0.5) / GROWS, 0.0, 1.0) if burns else 0.0
	_stone.set_shader_parameter("soot", clampf(_age / 40.0, 0.0, 1.0) if burns else 0.0)
	_tinder.set_shader_parameter("soot", clampf(0.55 * glow + 0.5 * blown + ash, 0.0, 1.6))
	for i in slots():
		var m := _slots[i]
		var kind := slot_kind(i)
		var lies := filled[i] > 0
		var wood := kind in ["stick", "log"]
		m.visible = kind == "stone" or (not wood or not complete()) and ash < 1.0 and (lies or may(kind) or not wood)
		if i == _aimed and _covered and not lies:
			m.visible = false
		if not m.visible:
			continue
		var n := filled[i] - 1 if lies else i if kind != "leaf" else -2
		if _wears[i] != n:
			_wears[i] = n
			m.mesh = FirePiece.look(n).mesh if n >= 0 else _heap
		m.material_override = WoodPiece.paint() if lies and wood else _stone if lies and kind == "stone" else _tinder if lies else _here if i == _aimed else _meant if kind in mine else _faint
		m.layers = 1 if lies else 2
		var t := slot_place(i)
		if kind == "stone":
			t.basis = t.basis * Basis.from_scale(Vector3(widen(i), 1.0, 1.0))
		elif kind == "leaf":
			t.basis = t.basis * Basis.from_scale(Vector3(1.0, 1.0 - 0.85 * ash, 1.0))
		m.transform = t
	_ghosts.visible = burns and _poles_now <= 0.05 and not up and not packed
	_bundle.get_child(0).disabled = up or packed
	for m in _rods:
		m.visible = not up and not packed
	_pot.visible = not up and not packed


func _process(dt: float) -> void:
	_fly(dt)
	_glitter(dt)
	_hearth().closed = not complete()
	_grow(dt)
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
	_blaze = maxf(0.0, _blaze - dt / 0.5)
	var t := Time.get_ticks_msec() * 0.001
	_light.light_energy = (0.35 * glow + 1.1 * blown) * (0.8 + 0.2 * sin(t * 9.0)) if not burns else 1.6 * maxf(0.0, 1.0 - _age / GROWS)
	_light.light_energy += 0.8 * _blaze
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
	return {pieces = filled.duplicate(), glow = glow, blown = blown, burns = burns, poles = poles, packed = packed}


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
	mend()
	at_once()


## Every piece is either in the fire or somewhere in the camp, never both and never lost
func mend() -> void:
	var k: Kitchen = journey.kitchen
	for i in scatter().size():
		var used := i < slots() and (burns or filled.has(i + 1))
		var it := k.thing(FirePiece.FIRST + i)
		if used and it:
			k.remove_item(it.id)
		elif not used and it == null:
			k.make("fire_" + scatter()[i].kind, FirePiece.FIRST + i, scatter()[i].at)


## the endless camp has none of them
func clear() -> void:
	for it in pieces():
		journey.kitchen.remove_item(it.id)
