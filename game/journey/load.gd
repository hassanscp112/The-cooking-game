class_name FireLoad
extends Item
## What the first fire is made of, as one carries it: a stack of stones before you with both arms, or one armful of wood and dry leaves. There are three
## stacks and one armful, and they get smaller stone by stone and log by log while the hands lay them where they belong: input/jobs/journey_ring.gd and
## journey_wood.gd. Hassan, 2026-12-30: "make the campfire more easy and gamified", "i still want immersion in stuff that are effortless to the player".
## Every stone in it is one that lies in the ring afterwards. Which ones are left follows from what the fire already has, see CampFire.filled

const FIRST := 39870
const MODEL := "res://journey/fire.glb"
const OF := [[0, 1, 2, 3], [4, 5, 6, 7], [8, 9, 10], [11, 12, 13, 14, 15, 16, 17, 18, 19, 20]]      # pieces by number, see CampFire.KINDS: stones, leaves, sticks, logs
const NEST := 0.014                          # so deep one stone sits in the one below
const BEFORE_ME := Vector3(0.0, -1.03, -0.56)      # the foot of a stack, seen from your eyes
const BY_BELT := Vector3(0.0, -0.98, -0.40)
const IN_ARM := Vector3(0.10, -0.47, -0.44)  # and the armful of wood
const LEANS := 0.075                         # metres the top of a stack of four goes to the side when you brake hard

static var _mat: ShaderMaterial
static var _rests := []                      # piece -> how it lies in its load
var _is := {}                                # piece -> its picture
var _has := []
var _sway := Vector2.ZERO
var _sway_v := Vector2.ZERO
var _was_at := Vector3.ZERO
var _was_v := Vector3.ZERO


## number of the load: 0 to 2 are stones, 3 is wood
func number() -> int:
	return id - FIRST


func stones() -> bool:
	return number() < 3


## which load this piece came with
static func of(piece: int) -> int:
	for n in OF.size():
		if piece in OF[n]:
			return n
	return -1


static func mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://journey/fire.gdshader")
		_mat.set_shader_parameter("paint", load("res://journey/fire.png"))
	return _mat


## how piece number `i` looks: {mesh, mat}. After the pieces come the two flints
static func look(i: int) -> Dictionary:
	var k := CampFire.slot_kind(i)
	if k in ["stick", "log"]:
		var t := CampFire.timber(i)
		return {mesh = t.mesh(t.middle()), mat = WoodPiece.paint()}
	var n := i - CampFire.first_slot(k)
	return {mesh = Paint.mesh(MODEL, {stone = "Stone_%d", leaf = "Leaves_%d"}.get(k, "Flint_%d") % n), mat = mat()}


## How piece `i` lies in its load. A stack stays as it is while the lowest stone comes off: nothing in it ever jumps
static func rest(i: int) -> Transform3D:
	if _rests.is_empty():
		for n in 3:
			var high := 0.0
			for p: int in OF[n]:
				var r := RandomNumberGenerator.new()
				r.seed = 71 + p
				var b := (look(p).mesh as Mesh).get_aabb()
				var turn := Basis(Vector3.UP, r.randf_range(-0.20, 0.20))
				_rests.append(Transform3D(turn, Vector3(r.randf_range(-0.012, 0.012), high, 0) - turn * Vector3(b.get_center().x, 0, b.get_center().z)))
				high += b.size.y - NEST
		var lies := Basis(Vector3.BACK, PI * 0.5)
		for k in 3:                                          # the leaves on top
			_rests.append(Transform3D(Basis(Vector3.UP, k * 2.1), Vector3(k * 0.10 - 0.10, 0.175 + 0.012 * (k % 2), 0.01 * k)))
		for k in 3:
			_rests.append(Transform3D(lies * Basis(Vector3.UP, k * 1.3), Vector3(0.02 * k - 0.02, 0.186, 0.062 * (k - 1))))
		for k in 4:
			_rests.append(Transform3D(lies * Basis(Vector3.UP, k * 1.7), Vector3(0.012 * (k % 3) - 0.01, 0.048 + 0.088 * int(k > 1), 0.052 * (1 if k % 2 else -1))))
	return _rests[i]


func _dress() -> void:
	card = Cards.all[kind].duplicate(true)
	skin = MeshInstance3D.new()                              # only says how big it is; one sees the pieces
	skin.layers = 0
	skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(skin)
	for i: int in OF[number()]:
		var l := look(i)
		var m := MeshInstance3D.new()
		m.mesh = l.mesh
		m.material_override = l.mat
		m.transform = rest(i)
		skin.add_child(m)
		_is[i] = m
	_shape(OF[number()])


func _ready() -> void:
	refresh()


## the pieces it still has, the lowest stone first
func pieces() -> Array:
	return _has


## what the fire has got is no longer here
func refresh() -> void:
	var fire := CampFire.now()
	var left: Array = OF[number()].filter(func(i: int) -> bool: return fire == null or not fire.has(i))
	if left == _has:
		return
	_shape(left)


func _shape(left: Array) -> void:
	_has = left
	if left.is_empty():                                      # the hands are still at it, for a moment
		for i: int in _is:
			_is[i].visible = false
		return
	var box := AABB()
	card.solid = []
	for c in get_children():
		if c is CollisionShape3D:
			c.free()
	for i: int in OF[number()]:
		_is[i].visible = i in left
		if i not in left:
			continue
		var b: AABB = (_is[i] as MeshInstance3D).mesh.get_aabb()
		box = rest(i) * b if box.size == Vector3.ZERO else box.merge(rest(i) * b)
		if not stones():
			continue
		var h := ConvexPolygonShape3D.new()                      # as big as it is, a little rounder than a box
		h.points = ((_is[i] as MeshInstance3D).mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		h.margin = 0.004
		var c := CollisionShape3D.new()
		c.shape = h
		c.transform = rest(i)
		add_child(c)
		card.solid.append({egg = rest(i) * b.get_center(), half = b.size * 0.5})
	if not stones():
		card.solid = [{box = box.get_center(), half = box.size * 0.5}]
		ShapeMath.add_bodies(card.solid, self)
	var whole := BoxMesh.new()
	whole.size = box.size
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(whole, 0, Transform3D(Basis(), box.get_center()))
	skin.mesh = st.commit()
	_wide = maxf(box.size.x, box.size.z) * 0.5


## the light on it while one looks at it
func light(yes: bool) -> void:
	for i: int in _is:
		_is[i].material_overlay = Paint.aimed(_is[i]) if yes else null


## where this piece is, in the world
func piece_at(i: int) -> Transform3D:
	return global_transform * rest(i)


## this stone is made as wide as its gap
func widen(piece: int, k: float) -> void:
	_is[piece].transform = rest(piece) * Transform3D(Basis.from_scale(Vector3(k, 1, 1)))


# ------------------------------------------------------------ the hands on it

## A hand at each end of a stone in the stack. `under`: its weight lies in the hands, 0: they hold it from the sides
func at_end(side: float, under: float, which := 0) -> Transform3D:
	if _has.is_empty():
		return Transform3D()
	var i: int = _has[mini(which, _has.size() - 1)]
	var mesh: Mesh = _is[i].mesh
	var mid := mesh.get_aabb().get_center()
	var out := Vector3(side * cos(under), -sin(under), 0)
	var y := out
	var z := Vector3(side * 0.18, 0.10, 1.0)                 # the fingers point away from the cook and a little inwards
	z = (z - y * z.dot(y)).normalized()
	var on := 0.0
	for p: Vector3 in (mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if absf(p.z - mid.z) < 0.05:
			on = maxf(on, (p - mid).dot(out))
	return rest(i) * Transform3D(Basis(y.cross(z), y, z), mid + out * (on + 0.016) + z * 0.020)


## the open hand under the armful, the wood lies across it
func _under() -> Transform3D:
	return Transform3D(Basis(Vector3.BACK, PI) * Basis(Vector3.RIGHT, 0.10), Vector3(0, -0.020, 0.05))


func easy_grip(side: float, _near: Vector3, _arm: Vector3, _at := global_transform) -> Transform3D:
	return at_end(side, 0.0) if stones() else _under()


func use_grip(side: float, _was: Transform3D, _arm: Vector3) -> Transform3D:
	return at_end(side, 0.62) if stones() else _under()


func grip_for(side: float, near: Vector3, arm: Vector3) -> Transform3D:
	return use_grip(side, Transform3D(), arm)


## It is always upright: a stack before you, the stones above each other, or the wood in your arm
func carried(c: Cook, side: float) -> Transform3D:
	var b := c.facing()
	if stones():
		var low: float = rest(_has[0]).origin.y if _has else 0.0      # what is left of it hangs as low as the whole stack did
		var few := smoothstep(4.0, 1.0, _has.size())         # one or two are held close to your belt: whoever looks down still sees the ring behind them
		return Transform3D(b, c.head + b * BEFORE_ME.lerp(BY_BELT, few) + Vector3.DOWN * 0.90 * low)
	return Transform3D(b * Basis(Vector3.UP, side * 0.25), c.head + b * Vector3(IN_ARM.x * side, IN_ARM.y, IN_ARM.z))


## a stack wobbles when you start and when you brake
func _process(dt: float) -> void:
	if dt <= 0.0 or not stones():
		return
	if holders.is_empty() and _sway == Vector2.ZERO:
		_was_at = global_position
		return
	var v := (global_position - _was_at) / dt
	var a := global_basis.inverse() * (v - _was_v) / dt
	_was_at = global_position
	_was_v = _was_v.lerp(v, 1.0 - exp(-14.0 * dt))
	var to := Vector2(-a.x, -a.z).limit_length(14.0) / 14.0 if holders else Vector2.ZERO
	_sway_v += ((to - _sway) * 190.0 - _sway_v * 9.0) * dt
	_sway += _sway_v * dt
	if holders.is_empty() and _sway.length() < 0.01:
		_sway = Vector2.ZERO
	_sway = _sway.limit_length(1.0)
	var low: float = rest(_has[0]).origin.y if _has else 0.0
	for i: int in _has:
		var high := (rest(i).origin.y - low) / 0.60
		var off := _sway * LEANS * pow(maxf(high, 0.0), 1.4)
		var x := (_is[i].transform.basis.x as Vector3).length()
		_is[i].transform = Transform3D(Basis.from_euler(Vector3(_sway.y, 0, -_sway.x) * 0.14 * high), Vector3(off.x, 0, off.y)) * rest(i) * Transform3D(Basis.from_scale(Vector3(x, 1, 1)))


## It stays where it was put or fell. Only out of the water and out of the ground it comes back
func stays() -> float:
	var s := super()
	return s if s < 3.0 else INF


func _upright() -> void:
	global_transform = _on(Vector2(global_position.x, global_position.z), global_rotation.y)


func _on(p: Vector2, turn: float) -> Transform3D:
	var low: float = rest(_has[0]).origin.y if _has and stones() else 0.0
	return Transform3D(Basis(Vector3.UP, turn), Vector3(p.x, Clearing.high(p) + 0.004 - low, p.y))


## where it is put down when somebody points there: on the ground, the nearest place with room for it
func stands(c: Cook, there: Vector3) -> Transform3D:
	var me := c.place
	var way := Vector2(there.x, there.z) - me
	if way.length() < 0.1:
		way = Vector2(-c.facing().z.x, -c.facing().z.z)
	var p := me + way.normalized() * clampf(way.length(), 0.62, 1.05)
	for k in 40:
		var q := p + Vector2.from_angle(k * 2.39996) * 0.09 * sqrt(k)
		if q.distance_to(me) < 0.50 or q.distance_to(me) > 1.25 or kitchen.table_gap(q) < 0.24:
			continue
		if kitchen.blocks.any(func(b: Vector3) -> bool: return Vector2(b.x, b.y).distance_to(q) < b.z + 0.24):
			continue
		if kitchen.items.any(func(o: Item) -> bool: return o != self and o.holders.is_empty() and Vector2(o.global_position.x, o.global_position.z).distance_to(q) < 0.24 + minf(o.wide(), 0.3) and Item.near_ground(o.global_position)):
			continue
		p = q
		break
	return _on(p, c.yaw)


func _physics_process(dt: float) -> void:
	super(dt)
	if holders.is_empty() and mine() and not shelved and (quiet > 0.15 or laid) and carrier == null and inside == null:      # it lies still: now it costs nothing
		if global_basis.y.y < 0.95:                              # a stack that fell over stands again
			_upright()
		shelve(true)
