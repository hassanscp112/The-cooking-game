class_name Packed
extends StaticBody3D
## What a cooking station takes along on the cart (Journey.STUFF): a crate like those of the food, with a cloth over it. The cloth lies on what is in it, is tucked
## in at both sides and hangs over the rim in front and behind. Nothing is taken out of it: one only sees that this place is taken.

const IN := Vector2(0.151, 0.124)            # half the room between its boards
const RIM := 0.112                           # so high they are,
const HIGH := 0.062                          # and so much higher the cloth is in the middle, at most
const HANGS := 0.052                         # so far it hangs down outside
const FLAP := 0.128                          # and half as wide it is there
const OFF := 0.006                           # from the wood
const WIDE := 15
const LOOKS := 4

## what bulges under it: middle, how wide, how much
const UNDER := [
	[[-0.055, 0.010, 0.060, 0.9], [0.070, -0.030, 0.040, 0.7]],
	[[0.030, 0.020, 0.075, 0.8], [-0.095, -0.045, 0.030, 0.8]],
	[[0.065, 0.035, 0.050, 0.9], [-0.040, -0.030, 0.055, 0.8]],
	[[-0.015, -0.010, 0.085, 0.8], [0.100, 0.050, 0.028, 0.8]],
]

static var _cloths: Array[ArrayMesh] = []


## `n`: no two beside each other look the same
func _init(n := 0, wood: Material = null) -> void:
	collision_layer = 1
	collision_mask = 0
	var box := MeshInstance3D.new()
	box.mesh = Pantry._box()
	box.material_override = wood
	add_child(box)
	var on := MeshInstance3D.new()
	on.name = "Cloth"
	on.mesh = cloth(n)
	on.material_override = Linen.mat()
	add_child(on)
	for b: Array in [[RIM * 0.5, Pantry.HALF.x, Pantry.HALF.z], [(RIM + HIGH * 0.7) * 0.5, IN.x * 0.72, IN.y * 0.72]]:
		var s := BoxShape3D.new()
		s.size = Vector3(b[1], b[0], b[2]) * 2.0
		s.margin = 0.004
		var c := CollisionShape3D.new()
		c.shape = s
		c.position.y = b[0]
		add_child(c)


static func cloth(n: int) -> ArrayMesh:
	while _cloths.size() < LOOKS:
		_cloths.append(_cloth(_cloths.size()))
	return _cloths[n % LOOKS]


## how high it lies there, inside of the rim. In the corners it pulls into folds
static func _lies(look: int, x: float, z: float) -> float:
	var u := x / IN.x
	var v := z / IN.y
	var high := 0.0
	for b: Array in UNDER[look]:
		high = maxf(high, b[3] * exp(-(Vector2(x - b[0], z - b[1]) / b[2]).length_squared() * 0.7))
	high = lerpf(0.42, 1.0, high) * (1.0 - pow(absf(u), 3.0)) * (1.0 - 0.82 * pow(absf(v), 2.6))
	var a := atan2(v, u)
	var out := Vector2(u, v).length()
	var fold := sin(a * 7.0 + look * 1.7 + 1.3 * sin(a * 3.0)) * 0.0045 * smoothstep(0.25, 0.85, out) * (1.0 - pow(absf(u), 6.0))
	return RIM - 0.006 + HIGH * high + fold - 0.040 * smoothstep(0.90, 1.0, absf(u))


static func _cloth(look: int) -> ArrayMesh:
	var l := Linen.new()
	var way := PackedVector2Array()          # z, and how far down outside of the rim: from the hem in front to the hem behind
	for d: float in [1.0, 0.66, 0.33, 0.0]:
		way.append(Vector2(Pantry.HALF.z + OFF, d * HANGS))
	for i in 15:
		way.append(Vector2(IN.y * (1.0 - 2.0 * i / 14.0), -1.0))
	for d: float in [0.0, 0.33, 0.66, 1.0]:
		way.append(Vector2(-Pantry.HALF.z - OFF, d * HANGS))
	var gone := 0.0
	var at := PackedFloat32Array()
	var mid := PackedVector3Array()
	for w in way:
		mid.append(Vector3(0, _lies(look, 0, w.x) if w.y < 0.0 else RIM + OFF - w.y, w.x))
		if mid.size() > 1:
			gone += mid[-1].distance_to(mid[-2])
		at.append(gone)
	for r in way.size():
		var w := way[r]
		for k in WIDE:
			var u := -1.0 + 2.0 * k / (WIDE - 1)
			var p := Vector3(u * IN.x, 0, w.x)
			var how := 1.0
			if w.y < 0.0:
				p.y = maxf(_lies(look, p.x, p.z), RIM + OFF if absf(w.x) > IN.y - 0.001 and absf(u) < 0.9 else 0.0)
				how = lerpf(1.0, 0.45, smoothstep(0.72, 1.0, absf(u))) * lerpf(0.88, 1.0, clampf((p.y - RIM) / (HIGH * 0.6), 0.0, 1.0))
			else:
				var wave := sin(u * 7.0 + look * 2.1 + signf(w.x)) * 0.5 + 0.5
				p.x = u * lerpf(FLAP, FLAP * 0.94, w.y / HANGS)
				p.y = RIM + OFF - w.y * (1.0 + 0.16 * sin(u * 2.3 + look * 1.3 + signf(w.x) * 0.8))
				p.z += signf(w.x) * wave * 0.007 * w.y / HANGS
				how = lerpf(0.80, 1.0, wave)
			var hem := minf(minf(at[r], gone - at[r]), (1.0 - absf(u)) * IN.x)
			l.put(p, Color(how, 0, 0, 1), Vector2(2.18 + look * 0.03 + (u * 0.5 + 0.5) * 2.0 * IN.x / Linen.loom(), at[r] / Linen.loom() + look * 0.21), hem, 0.25 + 0.12 * look)
	l.net(0, WIDE)
	if l.n[(way.size() / 2) * WIDE + WIDE / 2].y < 0.0:      # its outside is up
		l.order.clear()
		l.net(0, WIDE, true)
	return l.mesh()
