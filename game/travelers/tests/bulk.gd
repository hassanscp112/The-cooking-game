class_name Bulk
## What a traveler really fills right now, for the checks: hat, cloak, lantern, what it has in its hands and on its back, with every bone where it is.
## Cut into slices BAND high; of each slice how far it reaches in 16 directions. Two of them touch when a slice of both does

const BAND := 0.12
const GRID := 0.045                                      # of the corners of its skin so close together one is kept
const DIRS := 16
const HIGH := 20                                         # slices

static var _dirs := PackedVector2Array()
static var _arms := {}                                   # kind -> is that point on a hand or a forearm?
static var _skins := {}                                  # kind -> [points, their bones, their weights]

var t: Traveler
var far: Array[PackedFloat32Array] = []                  # slice -> how far it reaches in each direction, in the world; empty: nothing there
var body: Array[PackedFloat32Array] = []                 # the same without hands and forearms: a family holds hands, and pats a head
var at := Vector2.ZERO
var bare := 0.0                                          # the same without what it carries
var wide := 0.0                                          # the furthest from its middle


static func dirs() -> PackedVector2Array:
	if _dirs.is_empty():
		for i in DIRS:
			_dirs.append(Vector2.from_angle(TAU * i / DIRS))
	return _dirs


static func _skin(who: Traveler) -> Array:
	if _skins.has(who.kind):
		return _skins[who.kind]
	var sk := who.puppet.bones
	var pts := []
	var arms := []
	for m: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or m.skin == null:
			continue
		var bone_of := []
		for i in m.skin.get_bind_count():
			var b := m.skin.get_bind_bone(i)
			bone_of.append(b if b >= 0 and m.skin.get_bind_name(i) == &"" else sk.find_bone(m.skin.get_bind_name(i)))
		for s in m.mesh.get_surface_count():
			var a := m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var bs: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var per := bs.size() / v.size()
			var seen := {}
			for i in v.size():
				var one := []
				var most := 0
				for j in per:
					if ws[i * per + j] > 0.05:
						one.append([bone_of[bs[i * per + j]], ws[i * per + j], m.skin.get_bind_pose(bs[i * per + j]) * v[i]])
						if ws[i * per + j] > ws[i * per + most]:
							most = j
				var cell := [Vector3i((v[i] / GRID).round()), bs[i * per + most]]
				if seen.has(cell):
					continue
				seen[cell] = true
				pts.append(one)
				var on := sk.get_bone_name(bone_of[bs[i * per + most]])
				arms.append(["elbow_", "hand_", "finger_", "thumb_"].any(func(n: String) -> bool: return on.begins_with(n)))
	_skins[who.kind] = pts
	_arms[who.kind] = arms
	return pts


func _init(who: Traveler) -> void:
	t = who
	look()


## again, where it is now
func look() -> void:
	far.clear()
	far.resize(HIGH)
	wide = 0.0
	at = Vector2(t.global_position.x, t.global_position.z)
	var sk := t.puppet.bones
	var g := sk.global_transform
	var bones: Array[Transform3D] = []
	for i in sk.get_bone_count():
		bones.append(g * sk.get_bone_global_pose(i))
	var skin := _skin(t)
	var arms: Array = _arms[t.kind]
	for arm: bool in [false, true]:
		for n in skin.size():
			if arms[n] != arm:
				continue
			var q := Vector3.ZERO
			var w := 0.0
			for o: Array in skin[n]:
				q += (bones[o[0]] * (o[2] as Vector3)) * (o[1] as float)
				w += o[1]
			_take(q / w)
		if not arm:
			body = far.duplicate(true)
	bare = wide
	if t._holding and is_instance_valid(t.bowl):
		_box(t.bowl.skin)
	if t.load_ and is_instance_valid(t.load_.node):
		_boxes(t.load_.node)
	if is_instance_valid(t._stick):
		_boxes(t._stick)


func _boxes(n: Node) -> void:
	if n is MeshInstance3D:
		_box(n)
	for o in n.get_children():
		_boxes(o)


func _box(n: MeshInstance3D) -> void:
	if n == null or n.mesh == null or not n.is_visible_in_tree():
		return
	var b := n.mesh.get_aabb()
	for i in 8:
		_take(n.global_transform * b.get_endpoint(i))


func _take(q: Vector3) -> void:
	var h := clampi(int((q.y - t.global_position.y) / BAND), 0, HIGH - 1)
	var d := dirs()
	if far[h].is_empty():
		far[h].resize(DIRS)
		far[h].fill(-INF)
	var p := Vector2(q.x, q.z)
	wide = maxf(wide, p.distance_to(at))
	for i in DIRS:
		far[h][i] = maxf(far[h][i], p.dot(d[i]))


const ELBOWS := 0.03                                     # so much it may be when an elbow is beside somebody: an arm that reaches out counts as thick as a cone

## how deep the two are in each other, metres; below 0: so far apart. And in which slice. `cross`: from this slice to before that one their
## arms may cross each other, but no arm may be in a body
static func deep(a: Bulk, b: Bulk, cross := Vector2i.ZERO) -> Vector2:
	var out := Vector2(-INF, -1)
	if a.at.distance_to(b.at) > a.wide + b.wide:
		return Vector2(-(a.at.distance_to(b.at) - a.wide - b.wide), -1)
	var up := int(round((b.t.global_position.y - a.t.global_position.y) / BAND))
	var own := Berth.kin(a.t, b.t)
	var fa := a.body if own else a.far
	var fb := b.body if own else b.far
	for h in HIGH:
		var o := h - up
		if o < 0 or o >= HIGH or fa[h].is_empty() or fb[o].is_empty():
			continue
		var least := INF
		if h >= cross.x and h < cross.y:
			least = maxf(_in_each_other(a.far[h], b.body[o]), _in_each_other(a.body[h], b.far[o])) - ELBOWS
		else:
			least = _in_each_other(fa[h], fb[o])
		if least > out.x:
			out = Vector2(least, h)
	return out


static func _in_each_other(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	if a.is_empty() or b.is_empty():
		return -INF
	var least := INF
	for i in DIRS:
		least = minf(least, a[i] + b[(i + DIRS / 2) % DIRS])
	return least


## how far it reaches towards somebody else in that slice, and where that is for it: degrees to its right, 0 straight ahead
func towards(o: Bulk, h: int) -> String:
	var d := o.at - at
	var i := int(round(d.angle() / TAU * DIRS + DIRS)) % DIRS
	var right := rad_to_deg(wrapf(d.angle() - Vector2(-sin(t.yaw), -cos(t.yaw)).angle(), -PI, PI))
	return "%.2f at %d" % [far[h][i] - at.dot(dirs()[i]) if not far[h].is_empty() else 0.0, roundi(right)]


## how far it reaches from its own middle to its right, left, front and back, over all heights from `low` to `high` metres
func sides(low := 0.0, high := 9.0) -> Vector4:
	var out := Vector4(0, 0, 0, 0)
	var ahead := Vector2(-sin(t.yaw), -cos(t.yaw))
	var right := Vector2(cos(t.yaw), -sin(t.yaw))
	var ways := [right, -right, ahead, -ahead]
	for h in HIGH:
		if far[h].is_empty() or h * BAND < low or h * BAND > high:
			continue
		for s in 4:
			var i := int(round(ways[s].angle() / TAU * DIRS + DIRS)) % DIRS      # right only when it stands along the axes
			out[s] = maxf(out[s], far[h][i] - at.dot(dirs()[i]))
	return out
