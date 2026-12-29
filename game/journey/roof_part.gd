class_name RoofPart
extends Item
## A piece of the cart's cloth roof: one of four hoops, the shelf, the roll of cloth. Real things: when the rope round the bundle is cut they lie by the
## cart, one takes them one by one with both hands and puts them where they belong. Hassan, 2026-12-29: "the carrying of stuff must be real, not them
## flying into my hands". What one carries is exactly what stands on the cart afterwards, see roof.gd. How it gets there: input/jobs/journey_roof.gd

const FIRST := 39893
const MANY := 6
const KINDS := ["roof_hoop", "roof_hoop", "roof_hoop", "roof_hoop", "roof_shelf", "roof_cloth"]
const LOW := 0.27                            # so high above a hoop's foot the lower hand has it,
const HIGH := 0.58                           # and the upper one
const BEFORE_ME := Vector3(0.15, 0.50, -0.56)  # the leg one holds: to the right, its foot above the ground, before you
const READY := Vector2(0.54, 0.32)           # at a table it is held so much higher, and leans back so far, that the other leg goes over everything there

static var _meshes := {}


func number() -> int:
	return id - FIRST


func hoop() -> bool:
	return number() < 4


## the same wood as the cart's. The cloth is still plain
static func mat(i: int) -> Material:
	return Joinery.wood() if i < 5 else Grey.mat()


static func look(i: int) -> Mesh:
	if not _meshes.has(KINDS[i]):
		var g := Joinery.new() if i < 5 else Grey.new()
		match KINDS[i]:
			"roof_hoop": JourneyRoof.hoop(g)
			"roof_shelf": JourneyRoof.shelf(g)
			"roof_cloth":
				g.row = 2
				JourneyRoof.roll(g)
		_meshes[KINDS[i]] = g.mesh()
	return _meshes[KINDS[i]]


func _dress() -> void:
	card = Cards.all[kind].duplicate(true)
	skin = MeshInstance3D.new()
	skin.mesh = look(number())
	skin.material_override = mat(number())
	add_child(skin)
	if hoop():
		var way := JourneyRoof.hoop_way()
		card.solid = range(way.size() - 1).map(func(k: int) -> Dictionary: return {bar = way[k], to = way[k + 1], r = JourneyRoof.THICK})
		card.grips = [-1, 1].map(func(s: int) -> Dictionary: return {bar = _leg(s, 0.0), to = _leg(s, 1.05), r = JourneyRoof.THICK, any = true, diag = 0.0})
	ShapeMath.add_bodies(card.solid, self)
	_wide = {roof_hoop = 0.62, roof_shelf = 0.54, roof_cloth = 0.60}[kind]


## a point on one of the hoop's two legs, so high above its foot
static func _leg(s: float, high: float) -> Vector3:
	var way := JourneyRoof.hoop_way()
	return Vector3(0, high, s * lerpf(absf(way[0].z), absf(way[1].z), clampf(high / way[1].y, 0.0, 1.0)))


# ------------------------------------------------------------ the hands on it

## which leg of the hoop is on this side: 1 or -1
func leg_to(at: Transform3D, from: Vector3) -> float:
	return -1.0 if (at.affine_inverse() * from).z < 0.0 else 1.0


## Both hands on the leg that is nearer to you, one above the other: the right one nearer to the arch
func _on_leg(side: float, s: float, high: float, arm: Vector3) -> Transform3D:
	return Grips.beside(card, _leg(s, high), side, arm)


## under the edge that looks to you, on both arms
func _under(side: float, s: float) -> Transform3D:
	var y := 0.026 if kind == "roof_shelf" else -0.022
	var z := 0.13 if kind == "roof_shelf" else 0.03
	return Transform3D(Basis(Vector3.UP, 0.0 if s > 0.0 else PI) * Basis(Vector3.BACK, PI) * Basis(Vector3.RIGHT, 0.10), Vector3(side * s * 0.21, y, z * s))


func easy_grip(side: float, near: Vector3, arm: Vector3, at := global_transform) -> Transform3D:
	var who := kitchen.my_cook()
	var from := who.head if who else at * arm
	if not hoop():
		return _under(side, 1.0 if kind == "roof_shelf" else leg_to(at, from))      # the shelf always by its back, that is how it goes onto the cart
	var s := leg_to(at, from)
	var up := 1.0 if who == null or (at.basis.y).dot(who.facing().x) >= 0.0 else -1.0
	return Grips.easy({grips = [card.grips[0 if s < 0.0 else 1]]}, side, _leg(s, HIGH if side * up > 0.0 else LOW), arm, at.basis.inverse() * Vector3.UP)


func use_grip(side: float, was: Transform3D, _arm: Vector3) -> Transform3D:
	if not hoop():
		return _under(side, 1.0 if kind == "roof_shelf" else turned_to(was))
	var s := turned_to(was)
	var high := was.origin.y > (LOW + HIGH) * 0.5
	return _on_leg(side, s, HIGH if high else LOW, Vector3(side * s * 0.22, 0.10 if high else 0.30, s * 0.42))


func grip_for(side: float, near: Vector3, arm: Vector3) -> Transform3D:
	return easy_grip(side, near, arm)


## which side of it looks to whoever has it like this: 1 or -1
func turned_to(use: Transform3D) -> float:
	return -1.0 if (use.origin.z if hoop() else use.basis.z.z) < 0.0 else 1.0


## A hoop is carried upright by one leg, and the arch goes on ahead of you: you see it from its edge, and past it
func carried(c: Cook, h: Hand, dt: float) -> Transform3D:
	var s := turned_to(h.use)
	var p := c.head + c.facing() * Vector3(BEFORE_ME.x - 0.05 * clampf(_ready.x, 0.0, 1.0), 0, BEFORE_ME.z)
	var ahead := -c.facing().z
	var gap := 9.0
	for far: float in [0.4, 0.9, 1.3]:
		gap = minf(gap, kitchen.table_gap(Vector2(p.x + ahead.x * far, p.z + ahead.z * far)))
	_ready = Glide.ease_to(_ready.x, _ready.y, 1.0 - smoothstep(0.05, 0.40, gap), 0.22, dt)
	var up := clampf(_ready.x, 0.0, 1.0)
	p += ahead * 0.13 * up                                   # leaning back, but not into your eyes
	p.y = Clearing.high(c.place) + BEFORE_ME.y + READY.x * up
	var b := c.facing() * Basis(Vector3.BACK, -0.05) * Basis(Vector3.RIGHT, READY.y * up) * Basis(Vector3.UP, 0.0 if s > 0.0 else PI)
	return Transform3D(b, p - b * _leg(s, 0.0))


## Something is in its way and holds it off, but only to the side: a hoop as long as an arm would come right before your eyes
func off_eyes(c: Cook, want: Transform3D, held: Transform3D) -> Transform3D:
	var back := c.facing().z
	held.origin -= back * maxf(0.0, (held.origin - want.origin).dot(back) - 0.03)
	return held


var _ready := Vector2.ZERO


# ------------------------------------------------------------ where it lies

## it stays where it was put or fell, see FirePiece.stays()
func stays() -> float:
	var s := super()
	return s if s < 3.0 else INF


## it fell out of the bundle: this is only what one sees, it lies where it lies from the start
func falls(way: Callable, late: float) -> void:
	skin.transform = global_transform.affine_inverse() * (way.call(0.0) as Transform3D)
	var t := create_tween()
	t.tween_interval(late)
	t.tween_method(func(k: float) -> void:
		if holders.is_empty() and shelved:
			skin.transform = global_transform.affine_inverse() * (way.call(k * k) as Transform3D), 0.0, 1.0, 0.62)
	t.tween_callback(func() -> void:
		skin.transform = Transform3D()
		if holders.is_empty():
			Sfx.play("wood_knock", global_position, 0.9, randf_range(0.8, 1.05)))


func _physics_process(dt: float) -> void:
	super(dt)
	if holders:
		skin.transform = Transform3D()
	elif mine() and not shelved and quiet > 0.15 and carrier == null and inside == null:      # it lies still: now it costs nothing
		shelve(true)
