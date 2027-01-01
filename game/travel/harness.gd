class_name Harness
extends Node3D
## What joins the horse to the cart: the two shafts, a leather loop and a chain on each side that hold them to its collar, and the reins.
## All of it is worked out after the horse has made its step and the cooks have moved their hands (process_priority), so everything touches in
## every picture. See travel/travel.gd, which says how far it is done up. Nothing of it moves by itself: a hand lifts the shafts, does up the
## chain, and throws the reins back to the bench (input/jobs/a_travel_harness.gd, a_travel_pair.gd).
## Places on the horse are given in its skeleton at rest: x to its right, -z to its head.
##
## With two horses the shafts are one pole between them (travel/train.gd), and each has its own bar and ropes (travel/traces.gd). The driver still has two reins: the left
## one goes to the left horse, the right one to the right horse, and a short rope ties the two together (travel/couple.gd). Really each rein splits in two and goes to
## both, but the two inner pieces would cross.

const RING := Vector3(0.273, 1.189, -0.535)        # the iron ring that is on the collar already
const HAME := Vector3(0.150, 1.475, -0.440)        # and the one the reins run through, high on its wood
const UNDER := Vector3(0.030, 1.360, -0.600)       # there they are gone under its hood. Nothing is sewn onto the hood: a ring there looks like an eye
const COIL := Vector3(0.300, 1.078, -0.530)          # three loops of rope hang there
const TIP := Vector3(0.0, 0.985, -0.535)           # so high the shafts are at the collar
const HOLDS := -0.10                               # where a chain is fixed to its shaft
const THIN := 0.011                                # half as thick as a rein
const HEAD := 5                                    # points of a rein: from under its hood to the collar,
const BACK := 22                                   # over its back to the hand,
const LOOP := 8                                    # and half of the bow between the two hands
const SIDES := 6
const OVER := [Vector3(-0.12, 1.60, -0.42), Vector3(0.0, 1.68, -0.42), Vector3(0.13, 1.60, -0.42), Vector3(0.24, 1.40, -0.46)]      # and over its neck, as long as they are coiled up
## how high it is in the middle of its back, with the blanket: z, y
const LEATHER := [[-0.26, 1.40], [-0.22, 1.46], [-0.17, 1.478], [-0.11, 1.455], [0.0, 1.437], [0.10, 1.437], [0.18, 1.46], [0.26, 1.503], [0.31, 1.485], [0.34, 1.42]]      # and of the saddle, if it wears one
const BACKBONE := [[-0.36, 1.44], [-0.2, 1.44], [-0.1, 1.415], [0.05, 1.38], [0.2, 1.39], [0.3, 1.42], [0.55, 1.425], [0.66, 1.39], [0.74, 1.31]]

var t: Node3D                                      # who has it: Travel, or whoever else has a horse before a cart, see journey/kitchen_comes.gd
var up := 0.0                                      # 0 the shafts lie on the ground, 1 somebody holds them at its collar
var done := 0.0                                    # 1: loop and chain are done up, and it carries them
var thrown := 0.0                                  # 0 the reins are coiled up on its collar, 1 they lie on the bench
var thrown_two := 0.0                             # the same for the one of the second horse
var _joined := 0.0                                 # 1: the two shafts are one pole, see OpenCart.join
var saddled := false                               # the first horse wears its saddle, see ride/ride.gd
var flick := 1.0                                   # a flick runs along the reins: 0 at the hands, 1 it has arrived
var _iron: ShaderMaterial
var _loops: Array[MeshInstance3D] = []
var _bands: Array[MeshInstance3D] = []
var _chains: Array = [[], []]
var _reins := MeshInstance3D.new()
var _from := [Vector3.ZERO, Vector3.ZERO]          # where the coil was when it was thrown, of the first horse and of the second
var _ends := [Vector3.ZERO, Vector3.ZERO]          # the front ends of the two chains
var _hand := [Vector3.ZERO, Vector3.ZERO]          # where the reins are held, seen from the cart
var _hang := Soft.new(0.05, 1.1, 0.35)             # how much they sag
var _collars := {}                                 # horse -> [its collar, that with its coil of rope, without, and with the coil at its left: there one stands when there are two]
var _rings: Array[MeshInstance3D] = []             # the two on the second horse's collar
var _paint: Material


func _init(holder: Node3D, night: Night) -> void:
	name = "Harness"
	t = holder
	process_priority = 100
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # it is put to the shafts and the horse in every picture: or the chains come after them
	_iron = Tripod.iron()
	if night:
		night.lit(_iron)
	var link := chain_link(0.052, 0.031, 0.0045)
	var loop := chain_link(0.292, 0.076, 0.0075)
	for i in 2:
		_loops.append(t.wood.put(self, loop, Vector3.ZERO, 0.36))
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.017
		torus.outer_radius = 0.026
		torus.rings = 10
		torus.ring_segments = 5
		ring.mesh = torus
		_iron_piece(ring)
		ring.name = "Ring%d" % i
		for x: float in [OpenCart.TIP.x + RING.z - HOLDS, OpenCart.TIP.x + 0.045]:       # an iron band round the shaft: the chain hangs on one, the other keeps the loop from slipping off
			var band := MeshInstance3D.new()
			band.mesh = CylinderMesh.new()
			band.mesh.top_radius = 0.034
			band.mesh.bottom_radius = 0.034
			band.mesh.height = 0.026
			band.mesh.radial_segments = 9
			band.mesh.rings = 1
			_iron_piece(band)
			var whole: Node3D = t.cart.get_node("Shafts")
			var one: Node3D = whole.get_node_or_null("Shaft_r" if i else "Shaft_l")
			band.reparent(one if one else whole, false)
			band.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x, OpenCart.TIP.y * (0.4 if x < OpenCart.TIP.x else 1.15), ((0.364 if x < OpenCart.TIP.x else 0.375) - (OpenCart.APART if one else 0.0)) * (1.0 if i else -1.0)))
			_bands.append(band)
		for n in 17:
			var l := MeshInstance3D.new()
			l.mesh = link
			_iron_piece(l)
			_chains[i].append(l)
	for i in 2:
		var ring := MeshInstance3D.new()
		ring.mesh = (get_node("Ring%d" % i) as MeshInstance3D).mesh
		_iron_piece(ring)
		ring.visible = false
		_rings.append(ring)
	_reins.mesh = ImmediateMesh.new()
	_reins.top_level = true
	_reins.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_reins.custom_aabb = AABB(Vector3(-7, -3, -7), Vector3(14, 8, 14))
	_reins.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_reins)


func _iron_piece(m: MeshInstance3D) -> void:
	m.material_override = _iron
	m.layers = 2
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


## one long link, standing up: `high` and `wide` from outside to outside
static func chain_link(high: float, wide: float, r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := wide * 0.5 - r
	var long := high * 0.5 - wide * 0.5
	var mids: Array[Vector3] = []
	var outs: Array[Vector3] = []
	for i in 12:
		var a := PI * (i % 6) / 5.0 + (PI if i >= 6 else 0.0)
		var d := Vector3(cos(a), sin(a), 0)
		mids.append(Vector3(0, long if i < 6 else -long, 0) + d * half)
		outs.append(d)
	var at := func(i: int, k: int) -> Array:
		var a := TAU * k / 6.0
		var n: Vector3 = outs[i % 12] * cos(a) + Vector3.BACK * sin(a)
		return [mids[i % 12] + n * r, n]
	for i in 12:
		for k in 6:
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var p: Array = at.call(i + q.x, k + q.y)
				st.set_normal(p[1])
				st.set_color(Color(1, 0.25, 0, 0))
				st.set_uv(Vector2((k + q.y) / 6.0, i + q.x))
				st.add_vertex(p[0])
	return st.commit()


## who has the second horse, null: there is only one
func pair() -> Train:
	return (t as Travel).train if t is Travel and is_instance_valid((t as Travel).train) and (t as Travel).train.two() else null


## 0 the first horse, 1 the one at its right
func horse_of(n: int) -> Horse:
	return pair().horse() if n else t.horse


## the horse a rein goes to. `i`: 0 the left one, 1 the right one
func _has(i: int) -> int:
	return i if pair() else 0


## a place on the horse, as it moves now
func on(bone: String, p: Vector3, n := 0) -> Vector3:
	var h := horse_of(n)
	return h.global_transform * h.bones.carried(bone, p)


## and one on its collar, which goes with its chest and a little with its neck
func on_collar(p: Vector3, n := 0) -> Vector3:
	return on("neck_a", p, n).lerp(on("front", p, n), 0.28)


## The horse wears its collar with a coil of rope on it, for the evening. That rope is the reins now
func _coil(h: Horse, there: bool, side: float) -> void:
	if not _collars.has(h):
		var m := h.bones.bones.find_children("Collar", "MeshInstance3D", true, false)[0] as MeshInstance3D
		_collars[h] = [m, m.mesh, without_coil(m.mesh), null]
	var c: Array = _collars[h]
	if there and side < 0.0 and c[3] == null:
		c[3] = without_coil(c[1], true)
	(c[0] as MeshInstance3D).mesh = c[2] if not there else c[1] if side > 0.0 else c[3]


## at which side of a horse its reins are coiled up: 1 its right. In a pair at the outer one, else at the left one: that is where the cooks come from when all
## is packed, and nobody has to run round the cart
func coil_side(n := 0) -> float:
	return pair().traces[n].outer() if pair() and pair().couple else -1.0


## Leaves out the three loops: the only pieces that lie wholly at its right side and are longer than a hand. Or hangs them on its other side
static func without_coil(from: Mesh, other_side := false) -> Mesh:
	var a := from.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var up_ := {}
	var root := func(p: Vector3i) -> Vector3i:
		while up_[p] != p:
			up_[p] = up_[up_[p]]
			p = up_[p]
		return p
	var key := func(p: Vector3) -> Vector3i: return Vector3i((p * 5000.0).round())
	for p in v:
		up_[key.call(p)] = key.call(p)
	for i in range(0, ix.size(), 3):
		var r: Vector3i = root.call(key.call(v[ix[i]]))
		for n in [1, 2]:
			up_[root.call(key.call(v[ix[i + n]]))] = r
	var box := {}
	for p in v:
		var r: Vector3i = root.call(key.call(p))
		box[r] = (box[r] as AABB).expand(p) if box.has(r) else AABB(p, Vector3.ZERO)
	var keep := PackedInt32Array()
	var turned := {}
	for i in range(0, ix.size(), 3):
		var b: AABB = box[root.call(key.call(v[ix[i]]))]
		if b.position.x < 0.24 or b.size.y < 0.15:
			keep.append_array([ix[i], ix[i + 1], ix[i + 2]])
		elif other_side:
			keep.append_array([ix[i], ix[i + 2], ix[i + 1]])
			for n in 3:
				turned[ix[i + n]] = true
	if other_side:
		var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for i: int in turned:
			v[i].x = -v[i].x
			normals[i].x = -normals[i].x
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_INDEX] = keep
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, from.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	m.custom_aabb = from.get_aabb()
	return m


func _process(dt: float) -> void:
	if t.cart == null or not is_instance_valid(t.horse) or t.horse.bones == null:
		return
	var two := pair()
	var by_hand: bool = t is Travel and (t as Travel).rolls and (t as Travel).rolls.on      # somebody rolls it home, and has a shaft in each hand
	var high: float = two.lift if two and not by_hand else t.shaft
	up = lerpf(up, high, 1.0 - exp(-18.0 * dt)) if absf(up - high) > 0.002 else high
	done = move_toward(done, float(two.hung if two else t.hitched), dt / 0.32)
	if t.cart is OpenCart:
		var to: float = (t as Travel).train.pole if t is Travel and (t as Travel).train else 0.0
		_joined = lerpf(_joined, to, 1.0 - exp(-18.0 * dt)) if absf(_joined - to) > 0.002 else to
		(t.cart as OpenCart).join(_joined)
	thrown = move_toward(thrown, float(t.reins), dt / 0.75)
	flick = minf(1.0, flick + dt / 0.45)
	t.horse.reined = t.hitched
	_coil(t.horse, thrown <= 0.0 and t.coil_of == 0, coil_side())
	thrown_two = move_toward(thrown_two, float(two.reins), dt / 0.75) if two else 0.0
	for r in _rings:
		r.visible = two != null
	if two:
		two.horse().reined = two.tied
		_coil(two.horse(), thrown_two <= 0.0 and two.coil_of == 0, coil_side(1))
		for i in 2:
			_rings[i].global_transform = Transform3D(two.horse().global_basis * Basis(Vector3.RIGHT, PI * 0.5), on_collar(HAME * Vector3(1.0 if i else -1.0, 1, 1), 1))
	else:
		for h: Horse in _collars.keys():                   # the journey is over: it has its coil where it was
			if h != t.horse:
				_leaves(h)
	_shafts(dt)
	_ties()
	_draw_reins(dt)


## it is like this already: a late friend, a saved evening
func jump() -> void:
	up = pair().lift if pair() and not (t as Travel).rolls.on else t.shaft
	done = float(pair().hung if pair() else t.hitched)
	_joined = (t as Travel).train.pole if t is Travel and (t as Travel).train else 0.0
	thrown = float(t.reins)
	thrown_two = float(pair() != null and pair().reins)


## the angle at which their ends are at its collar, and how far they turn to the side for it
func _collar() -> Vector2:
	var shafts := t.cart.get_node("Shafts") as Node3D
	var two := pair()
	if two and two.couple:                                    # the end of the pole hangs in the rope between the two
		return two.couple.turned(two.couple.low())
	var to: Vector3 = t.cart.global_transform.affine_inverse() * on("front", TIP) - shafts.position
	return Vector2(-atan2(to.z, to.x), atan2(to.y - OpenCart.TIP.y, Vector2(to.x, to.z).length()))


func _shafts(_dt: float) -> void:
	var shafts := t.cart.get_node("Shafts") as Node3D
	var by_hand: bool = t is Travel and (t as Travel).rolls and (t as Travel).rolls.on
	var at := Vector2(t._bend, 0.0) if by_hand else _collar() if t.ready_for_it() and (pair() == null or pair().second_ready()) else Vector2.ZERO
	var e := maxf(up, done)
	shafts.rotation = Vector3(0, at.x * (1.0 if by_hand else smoothstep(0.5, 1.0, e)), lerpf(-OpenCart.LIES, at.y, e) + 0.05 * sin(PI * _joined))      # pushed together they are lifted a little
	for i in 2:                                               # on the side of a hill the cart leans and the horse doesn't: each shaft stays at its own shoulder
		var one := shafts.get_node_or_null("Shaft_r" if i else "Shaft_l") as Node3D
		if one:
			var alone: bool = pair() == null and not by_hand and t.ready_for_it()
			var at_it := shafts.global_transform.affine_inverse() * on("front", Vector3(OpenCart.TIP.z * (1.0 if i else -1.0), TIP.y, TIP.z)) if alone else OpenCart.TIP
			one.rotation.z = clampf(atan2(at_it.y - OpenCart.TIP.y, OpenCart.TIP.x), -0.09, 0.09) * smoothstep(0.5, 1.0, e)
	shafts.reset_physics_interpolation()                      # or one sees them where they were before they turned


## One of the two, 0 the one at -z, with its zero in the middle between them. The food cart's come off it one by one
func _pole(i: int) -> Transform3D:
	if t.has_method("pole"):
		return t.pole(i)
	return (t.cart.get_node("Shafts/Shaft_r" if i else "Shafts/Shaft_l") as Node3D).global_transform * Transform3D(Basis(), Vector3(0, 0, OpenCart.APART * (-1.0 if i else 1.0)))


func _ties() -> void:
	var two := pair() != null                                 # then the loops are not there, and the two chains lie on the pole
	for i in 2:
		var shaft := _pole(i)
		var side := 1.0 if i else -1.0                        # the cart's z and the horse's x are the same side
		var m := Vector3(side, 1, 1)
		var ring := on_collar(RING * m)
		var hame: Vector3 = on_collar(HAME * m)
		var h := get_node("Ring%d" % i) as Node3D
		h.global_transform = Transform3D(t.horse.global_basis * Basis(Vector3.RIGHT, PI * 0.5), hame)
		var tip := shaft * Vector3(OpenCart.TIP.x, OpenCart.TIP.y, OpenCart.TIP.z * side)
		var along := shaft.basis.x.normalized()
		# the leather loop hangs from the ring, and goes round the end of the shaft
		var l := _loops[i]
		var e := 0.0 if two else smoothstep(0.0, 1.0, done)
		l.visible = not two
		var low := (ring + Vector3.DOWN * 0.232).lerp(tip, e)
		var y := (ring - low).normalized()
		var x := y.cross(along).normalized()
		var long := ring.distance_to(low)
		l.global_transform = Transform3D(Basis(x, y * ((long + 0.062) / 0.292), x.cross(y)), (ring + low) * 0.5)
		# the chain it pulls with. Until it is done up its end lies over the shaft
		var end := shaft * Vector3(OpenCart.TIP.x + RING.z - HOLDS, OpenCart.TIP.y * 0.4 + 0.036, 0.362 * side)
		var front := shaft * Vector3(OpenCart.TIP.x + 0.02, OpenCart.TIP.y * 1.15 + 0.034, 0.377 * side)
		var from := front.lerp(ring - t.horse.global_basis.y * 0.02 + t.horse.global_basis.z * 0.012, e) + Vector3.UP * 0.05 * sin(PI * e)
		_ends[i] = from
		var ground := Clearing.high(Vector2(end.x, end.z)) + 0.012
		var n: int = _chains[i].size()
		var d := end - from
		var pitch := d.length() / n
		for k in n:
			var link: MeshInstance3D = _chains[i][k]
			var u := (k + 0.5) / n
			var slope := (d + Vector3.DOWN * 0.10 * (1.0 - 2.0 * u)).normalized()
			var s := slope.cross(Vector3.UP).normalized()
			var b := Basis(s, slope, s.cross(slope))
			if k % 2:
				b = b * Basis(Vector3.UP, PI * 0.5)
			link.global_transform = Transform3D(b * Basis.from_scale(Vector3(1, clampf(pitch / 0.0425, 0.8, 1.2), 1)), from + d * u + Vector3.DOWN * 0.10 * u * (1.0 - u))
			link.global_position.y = maxf(link.global_position.y, ground)


## the middle of the coil: on its collar, or in the hand of whoever took it off there. `n`: 1 that of the second horse
func coil(n := 0) -> Vector3:
	var c: Cook = t.kitchen.cooks.get(pair().coil_of if n else t.coil_of)
	if c:
		return c.hands[0].shown * Vector3(0, -0.05, -0.03) + Vector3.DOWN * 0.10
	return on_collar(hangs(0.0, n), n)


func hangs(over_it := 0.0, n := 0) -> Vector3:
	return COIL * Vector3(coil_side(n), 1, 1) + Vector3(0, over_it, 0)


## where a chain is held while it is done up. `side`: 1 the cart's z
func chain_end(side: float) -> Vector3:
	return _ends[1 if side > 0.0 else 0]


## the iron ring on the collar that it is hung into
func ring_at(side: float) -> Vector3:
	return on_collar(RING * Vector3(side, 1, 1))


## how high something has to be to lie on its back and not in it; `p` in the horse's body at rest
static func over(p: Vector3, saddle := false) -> float:
	var wide := absf(p.x) / 0.285
	if wide >= 1.0 or p.z < -0.36 or p.z > 0.74:
		return -INF
	var top := 1.38
	for i in BACKBONE.size() - 1:
		if p.z <= BACKBONE[i + 1][0]:
			top = lerpf(BACKBONE[i][1], BACKBONE[i + 1][1], (p.z - BACKBONE[i][0]) / (BACKBONE[i + 1][0] - BACKBONE[i][0]))
			break
	for i in LEATHER.size() - 1 if saddle and p.z > LEATHER[0][0] and wide < 0.72 else 0:
		if p.z <= LEATHER[i + 1][0]:
			top = maxf(top, lerpf(LEATHER[i][1], LEATHER[i + 1][1], (p.z - LEATHER[i][0]) / (LEATHER[i + 1][0] - LEATHER[i][0])))
			break
	return 1.05 + (top - 1.05) * pow(1.0 - pow(wide, 2.3), 1.0 / 2.3) + THIN + 0.012


func _draw_reins(dt: float) -> void:
	var m := _reins.mesh as ImmediateMesh
	m.clear_surfaces()
	var two := pair()
	var far_out := [thrown, thrown_two if two else thrown]    # how far each of the two is thrown
	var there := [thrown > 0.0 or t.coil_of != 0, thrown_two > 0.0 or two.coil_of != 0 if two else thrown > 0.0 or t.coil_of != 0]
	_reins.visible = there[0] or there[1]
	if not _reins.visible:
		return
	_reins.global_transform = Transform3D(Basis(), t.cart.global_position)      # near by: what is far away from its own zero isn't drawn
	if _paint == null:
		_paint = Rope.look()
	var cart: Transform3D = t.cart.global_transform
	var back := cart.affine_inverse()
	var held: Array[Vector3] = [t.rein_end(-1.0), t.rein_end(1.0)]
	_hang.follow(0.085 if t.driver() == 0 else 0.055 - 0.05 * t.tight, dt)
	var ends: Array[PackedVector3Array] = []
	for i in 2:
		var side := 1.0 if i else -1.0
		var n := _has(i)
		var h := horse_of(n)
		var body: Transform3D = h.global_transform * Transform3D(h.bones.turn[h.bones.at.body], h.bones.carried("body", Vector3.ZERO))
		var from_body := body.affine_inverse()
		var want := back * (held[i] as Vector3)
		_hand[i] = want if _hand[i] == Vector3.ZERO or dt == 0.0 else (_hand[i] as Vector3).lerp(want, 1.0 - exp(-22.0 * dt))
		var hand: Vector3 = cart * (_hand[i] as Vector3)
		var hame: Vector3 = on_collar(HAME * Vector3(side, 1, 1), n)
		var bit: Vector3 = on_collar(UNDER * Vector3(side, 1, 1), n)
		var p := PackedVector3Array()
		var out: Vector3 = h.global_basis.x * side
		for k in HEAD:                                        # in under the hem
			var u := k / float(HEAD)
			p.append(bit.lerp(hame, u) + out * 0.02 * sin(PI * u))
		var y := PackedFloat32Array()
		var least := PackedFloat32Array()
		var sway: float = 0.010 * sin(TAU * h._beat + i) * clampf(t.v, 0.0, 1.0)
		for k in BACK + 1:
			var u := k / float(BACK)
			var q := hame.lerp(hand, u) + ((held[i] as Vector3) - hand) * smoothstep(0.55, 1.0, u)      # its end is in the fist, what hangs before it swings after
			var wave := 0.0
			if flick < 1.0:                                      # from the hand to its head
				var d := (1.0 - u) - flick * 1.3
				wave = 0.13 * exp(-d * d * 60.0) * sin(PI * u)
			q += out * sway * sin(PI * u) + Vector3.UP * (wave - _hang.now * 4.0 * u * (1.0 - u))
			var r := from_body * q
			var floor_ := over(r, saddled and n == 0)
			least.append((body * Vector3(r.x, floor_, r.z)).y if floor_ > -10.0 else -INF)
			y.append(maxf(q.y, least[k]))
			p.append(q)
		for turn in 12:                                        # what lies on its back is drawn over it, not bent round every point
			for k in range(1, BACK):
				if least[k - 1] > -INF or least[k + 1] > -INF or least[k] > -INF or turn > 0 and y[k] > p[HEAD + k].y:
					y[k] = maxf(maxf(least[k], p[HEAD + k].y), (y[k - 1] + y[k + 1]) * 0.5 - 0.0012)
		for k in range(1, BACK):
			p[HEAD + k].y = y[k]
		var goes: float = far_out[i]
		if goes < 1.0:                                         # it flies there in a bow
			var mid: Vector3 = _from[n] if goes > 0.0 else coil(n)
			_from[n] = mid
			var s_ := coil_side(n)
			var far_ := (i == 0) == (s_ > 0.0)                       # it comes from the other side
			for k in range(HEAD + 1, p.size()):
				var u := (k - HEAD) / float(BACK)                    # its end is thrown, the rest runs out behind it
				var e := smoothstep(0.0, 1.0, clampf(goes * 1.45 - 0.45 * (1.0 - u), 0.0, 1.0))
				var a := (k - HEAD) * 0.85 + i * 0.4                 # round and round, as one coils a rope up
				var lies := mid + Vector3.UP * 0.10 * cos(a) + cart.basis.x * 0.05 * sin(a) + cart.basis.z * s_ * (0.004 * (k - HEAD) - 0.05 + 0.02 * i)
				if k - HEAD <= OVER.size():                          # from its other side it comes over the neck
					var q: Vector3 = OVER[k - HEAD - 1]
					lies = on_collar(Vector3((q.x if far_ else maxf(q.x, 0.16 + 0.03 * (k - HEAD))) * s_, q.y if far_ else 1.45 - 0.07 * (k - HEAD), q.z), n)
				p[k] = lies.lerp(p[k], e) + Vector3.UP * 0.55 * sin(PI * e) * u
			p = _soft(p, body, from_body, smoothstep(0.0, 0.12, goes), saddled and n == 0)
		ends.append(p)
	# between the hands the rest hangs in a bow. As long as one of two horses still has its own that is the loose end of the other one's
	var a: Vector3 = cart * (_hand[0] as Vector3) if two and thrown < 1.0 else ends[0][-1]
	var b: Vector3 = cart * (_hand[1] as Vector3) if two and thrown_two < 1.0 else ends[1][-1]
	var low := 0.15 if t.driver() else 0.0
	var bow := PackedVector3Array()
	for k in range(1, LOOP * 2):
		var u := k / float(LOOP * 2)
		bow.append(a.lerp(b, u) + (Vector3.DOWN * low + cart.basis.x * (0.05 if low else -0.10)) * sin(PI * u))
	if two and thrown < 1.0:
		bow.reverse()
		if thrown_two >= 1.0:
			ends[1].append_array(bow + PackedVector3Array([a]))
	else:
		ends[0].append_array(bow + PackedVector3Array([b]))
	_last = ends
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _paint)
	for i in 2:
		if there[i]:
			_tube(m, ends[i])
	m.surface_end()


## A rope on its way has no corners. `much`: 0 it is coiled up and only rounder, 1 it flies, and what is drawn into it straightens out
func _soft(p: PackedVector3Array, body: Transform3D, from_body: Transform3D, much: float, saddle := false) -> PackedVector3Array:
	for turn in 6 if much > 0.0 else 0:
		var was := p.duplicate()
		for k in range(HEAD + 1, p.size() - 1):
			var q := was[k].lerp((was[k - 1] + was[k + 1]) * 0.5, 0.7 * much)
			var r := from_body * q
			var floor_ := over(r, saddle)
			if floor_ > r.y:
				q = body * Vector3(r.x, floor_, r.z)
			p[k] = q
	var fine := p.slice(0, HEAD)
	for k in range(HEAD, p.size() - 1):
		for n in 3:
			fine.append(p[k].cubic_interpolate(p[k + 1], p[k - 1], p[mini(k + 2, p.size() - 1)], n / 3.0))
	fine.append(p[-1])
	return fine


func _tube(m: ImmediateMesh, p: PackedVector3Array) -> void:
	var rings: Array[PackedVector3Array] = []
	var x := Vector3.UP
	var far := PackedFloat32Array([0.0])
	for i in p.size():
		var way := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
		x = x - way * x.dot(way)
		x = x.normalized() if x.length() > 0.001 else way.cross(Vector3.RIGHT).normalized()
		var y := way.cross(x)
		var r := PackedVector3Array()
		for s in SIDES:
			r.append(x * cos(TAU * s / SIDES) + y * sin(TAU * s / SIDES))
		rings.append(r)
		if i:
			far.append(far[i - 1] + p[i].distance_to(p[i - 1]))
	for i in p.size() - 1:
		for s in SIDES:
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var n := rings[i + q.x][(s + q.y) % SIDES]
				m.surface_set_normal(n)
				m.surface_set_uv(Vector2((s + q.y) / float(SIDES), far[i + q.x] * 24.0))
				m.surface_add_vertex(p[i + q.x] + n * THIN - _reins.position)


## the reins as they are now, for the tests: left, right
func points() -> Array[PackedVector3Array]:
	return _last


var _last: Array[PackedVector3Array] = []


func _exit_tree() -> void:
	for b in _bands:
		if is_instance_valid(b):
			b.queue_free()
	for h in _collars.keys():
		if is_instance_valid(h):
			_leaves(h)


func _leaves(h: Horse) -> void:
	if is_instance_valid(_collars[h][0]):
		(_collars[h][0] as MeshInstance3D).mesh = _collars[h][1]
	h.reined = false
	_collars.erase(h)
