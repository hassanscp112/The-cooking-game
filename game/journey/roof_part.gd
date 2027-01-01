class_name RoofPart
extends Item
## A piece of the cart's cloth roof: the roof itself, folded together on its four hoops, or the shelf. Real things: when the rope round the bundle is cut
## they stand by the cart, and one takes them with both hands. Hassan, 2026-12-29: "the carrying of stuff must be real, not them flying into my hands".
## What one carries is exactly what stands on the cart afterwards, see roof.gd. How it gets there: input/jobs/journey_roof.gd, journey_shelf.gd

const FIRST := 39893
const KINDS := ["roof_hood", "roof_shelf"]
const LOW := 0.27                            # so high above a hoop's foot the lower hand has it,
const HIGH := 0.58                           # and the upper one
const OUTER := 1.5 * JourneyRoof.APART       # the outer hoops, from the middle: one hand on each
const BEFORE_ME := Vector3(0.24, 0.50, -0.58)  # the legs one holds: to the right, their feet above the ground, before you
const READY := Vector2(0.54, 0.32)           # at a table it is held so much higher, and leans back so far, that the other legs go over everything there

static var _meshes := {}


func number() -> int:
	return id - FIRST


## is it the roof itself?
func hoop() -> bool:
	return number() == JourneyRoof.HOOD


static func look(i: int) -> Mesh:
	if not _meshes.has(i):
		var g := Joinery.new()
		if i == JourneyRoof.HOOD:
			var l := Linen.new()
			JourneyRoof.hood(g, l)
			_meshes.cloth = l.mesh()
		else:
			JourneyRoof.shelf(g)
		_meshes[i] = g.mesh()
	return _meshes[i]


static func cloth() -> Mesh:
	look(JourneyRoof.HOOD)
	return _meshes.cloth


func _dress() -> void:
	card = Cards.all[kind].duplicate(true)
	skin = MeshInstance3D.new()
	skin.mesh = look(number())
	skin.material_override = Joinery.wood()
	add_child(skin)
	if hoop():
		var c := MeshInstance3D.new()
		c.name = "Cloth"
		c.mesh = cloth()
		c.material_override = Linen.mat()
		skin.add_child(c)
		var way := JourneyRoof.hoop_way()
		card.solid = []
		for x: float in [-OUTER, OUTER]:
			for k in way.size() - 1:
				card.solid.append({bar = way[k] + Vector3(x, 0, 0), to = way[k + 1] + Vector3(x, 0, 0), r = JourneyRoof.THICK})
		card.grips = []
		for s: float in [-1.0, 1.0]:
			for x: float in [-OUTER, OUTER]:
				card.grips.append({bar = _leg(s, 0.0, x), to = _leg(s, 1.05, x), r = JourneyRoof.THICK, any = true, diag = 0.0})
	ShapeMath.add_bodies(card.solid, self)
	_wide = 0.62 if hoop() else 0.54


## the light on it while one looks at it, on wood and cloth
func light(yes: bool) -> void:
	for m: MeshInstance3D in [skin] + skin.get_children():
		m.material_overlay = Paint.aimed(m) if yes else null


## a point on one of a hoop's two legs, so high above its foot; `x`: of which hoop
static func _leg(s: float, high: float, x := 0.0) -> Vector3:
	var way := JourneyRoof.hoop_way()
	return Vector3(x, high, s * lerpf(absf(way[0].z), absf(way[1].z), clampf(high / way[1].y, 0.0, 1.0)))


# ------------------------------------------------------------ the hands on it

## which leg of the hoop is on this side: 1 or -1
func leg_to(at: Transform3D, from: Vector3) -> float:
	return -1.0 if (at.affine_inverse() * from).z < 0.0 else 1.0


## Both hands on the legs that are nearer to you, one from each side: the right one nearer to the bow
func _on_leg(side: float, s: float, high: float, arm: Vector3) -> Transform3D:
	return Grips.beside(card, _leg(s, high, side * s * OUTER), side, arm)


## under the edge that looks to you, on both arms
func _under(side: float, s: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 0.0 if s > 0.0 else PI) * Basis(Vector3.BACK, PI) * Basis(Vector3.RIGHT, 0.10), Vector3(side * s * 0.21, JourneyRoof.BOARD - 0.049, 0.132 * s))


func easy_grip(side: float, near: Vector3, arm: Vector3, at := global_transform) -> Transform3D:
	var who := kitchen.my_cook()
	var from := who.head if who else at * arm
	if not hoop():
		return _under(side, 1.0)                             # always by its back: that is how it goes onto the cart
	var s := leg_to(at, from)
	return Grips.easy({grips = [card.grips[(0 if s < 0.0 else 2) + (0 if side * s < 0.0 else 1)]]}, side, _leg(s, HIGH if side > 0.0 else LOW, side * s * OUTER), arm, at.basis.inverse() * Vector3.UP)


func use_grip(side: float, was: Transform3D, _arm: Vector3) -> Transform3D:
	if not hoop():
		return _under(side, 1.0)
	var s := turned_to(was)
	var high := was.origin.y > (LOW + HIGH) * 0.5
	return _on_leg(side, s, HIGH if high else LOW, Vector3(side * s * 0.22, 0.10 if high else 0.30, s * 0.42))


func grip_for(side: float, near: Vector3, arm: Vector3) -> Transform3D:
	return easy_grip(side, near, arm)


## which side of it looks to whoever has it like this: 1 or -1
func turned_to(use: Transform3D) -> float:
	return -1.0 if (use.origin.z if hoop() else use.basis.z.z) < 0.0 else 1.0


## It is carried upright by the legs on one side, and the bow goes on ahead of you: you see it from its edge, and past it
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


## Something is in its way and holds it off, but only to the side: as long as an arm it would come right before your eyes
func off_eyes(c: Cook, want: Transform3D, held: Transform3D) -> Transform3D:
	var back := c.facing().z
	held.origin -= back * maxf(0.0, (held.origin - want.origin).dot(back) - 0.03)
	return held


var _ready := Vector2.ZERO


# ------------------------------------------------------------ where it lies

## it stays where it was put or fell, see FireLoad.stays()
func stays() -> float:
	var s := super()
	return s if s < 3.0 else INF


## The rope is gone and it leans over: this is only what one sees, it is there from the start
func falls(way: Callable, late: float) -> void:
	skin.transform = global_transform.affine_inverse() * (way.call(0.0) as Transform3D)
	var t := create_tween()
	t.tween_interval(late)
	t.tween_method(func(k: float) -> void:
		if holders.is_empty() and shelved:
			skin.transform = global_transform.affine_inverse() * (way.call(k * k) as Transform3D), 0.0, 1.0, 0.35)
	t.tween_callback(func() -> void:
		skin.transform = Transform3D()
		if holders.is_empty():
			Sfx.play("wood_knock", global_position, 0.9, 0.9))


func _physics_process(dt: float) -> void:
	super(dt)
	if holders:
		skin.transform = Transform3D()
	elif mine() and not shelved and quiet > 0.15 and carrier == null and inside == null:      # it lies still: now it costs nothing
		shelve(true)
