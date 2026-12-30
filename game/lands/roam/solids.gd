class_name Solids
extends Node3D
## What one cannot walk through on the big map, and what one can stand on besides the ground: made out of the shapes that are drawn anyway, only round whoever walks.
## Trees are posts, rocks and houses are their own shape, bridges and steps carry (layer 2). What is lower than a knee is stepped over.

const NEAR := 26.0                                           # so far round the walker things are solid
const STEP := 5.0                                            # looked at anew after so many metres
const CARRIES := "^(bridge|planks|deck|slabs|steps|stage|raft|jetty|pier)"
const ROCK := "^(stone|boulder|block|rock|tor|crag|wall|kopje|hill|gate|rag|isle|hall|home|hut|rubble|balancing|fallen|cliff|pillars|camp|yard|reef|arch|cock|hurdle|hedge|cone|kerb|old_wall|tunnel|bath|round|dry)"
const TREE := "^(maple|fir|spruce|pine|birch|fan|beech|aspen|old|palm|acacia|baobab|olive|cypress|oak|giant|slim|elm|willow|pear|plum|snag|screw|almond|wood|mangrove|tama|broad|fig|treefern|cactus|lampole)"
const NOT := "_l$|_far$|_f$|^far|^willows|^fallen_leaves|^birchs"
const WALLS := ["wall", "rock", "low", "slab", "cliff", "basalt", "tower", "cave", "crag"]       # paints of the big single shapes

var realm: Realm
var _at := Vector3.INF
var _up := {}                                                # key: body
var _kinds := {}                                             # mesh id: {shape, tall} or {r, tall}
var _big := {}                                               # what is a rock wall: node id: body
var _works := []                                             # [task, node, shape]
static var _words := {}


static func _is(what: String, words: String) -> bool:
	if not _words.has(words):
		_words[words] = RegEx.create_from_string(words)
	return _words[words].search(what) != null


func _process(_dt: float) -> void:
	for w: Array in _works.duplicate():
		if WorkerThreadPool.is_task_completed(w[0]):
			WorkerThreadPool.wait_for_task_completion(w[0])
			_works.erase(w)
			if is_instance_valid(w[1]):
				_big[w[1].get_instance_id()] = [w[1], _body(w[2], w[1].global_transform, 1)]
			return


func round(p: Vector3) -> void:
	if p.distance_to(_at) < STEP:
		return
	_at = p
	var want := {}
	for plot: Plot in realm.plots.values():
		if not plot.there or realm._off(p, plot.square) > NEAR:
			continue
		for c: Throng in plot.crowds:
			_crowd(c, p, want)
		if plot is Stay and plot.land:
			_walls(plot.land)
	for k: String in _up.keys():
		if not want.has(k):
			_up[k].queue_free()
			_up.erase(k)
	for k: int in _big.keys():
		if not is_instance_valid(_big[k][0]):
			_big[k][1].queue_free()
			_big.erase(k)


func _crowd(c: Throng, p: Vector3, want: Dictionary) -> void:
	var n := String(c.name)
	if c._many.is_empty() or _is(n, NOT):
		return
	var carries := _is(n, CARRIES)
	var tree := not carries and _is(n, TREE)
	if not carries and not tree and not _is(n, ROCK):
		return
	var mesh: Mesh = c._many[0][0][1].mesh
	var at := c.global_position
	for i in c._cells.size():
		var cell: Array = c._cells[i]
		var mid: Vector3 = cell[0] + at
		if Vector2(mid.x - p.x, mid.z - p.z).length() > cell[1] + NEAR:
			continue
		var rows: PackedFloat32Array = cell[2]
		for j in rows.size() / Throng.ROW:
			var o := j * Throng.ROW
			var t := Transform3D(Vector3(rows[o], rows[o + 4], rows[o + 8]), Vector3(rows[o + 1], rows[o + 5], rows[o + 9]), Vector3(rows[o + 2], rows[o + 6], rows[o + 10]), Vector3(rows[o + 3], rows[o + 7], rows[o + 11]))
			t.origin += at
			var k := _kind(mesh, tree)
			var far: float = Vector2(t.origin.x - p.x, t.origin.z - p.z).length() - k.wide * t.basis.x.length()
			if far > NEAR or k.tall * t.basis.y.length() < (1.6 if tree else 0.55) and not carries:
				continue
			var key := "%d_%d_%d" % [c.get_instance_id(), i, j]
			want[key] = true
			if _up.has(key):
				continue
			if tree:
				var s := CylinderShape3D.new()
				s.radius = clampf(k.r * t.basis.x.length(), 0.12, 3.2)
				s.height = 4.0
				_up[key] = _body(s, Transform3D(Basis(), t.origin + Vector3.UP * 1.5), 1)
			else:
				_up[key] = _body(k.shape, t, 2 if carries else 1)


## the finest shape of a kind, looked at once
func _kind(mesh: Mesh, tree: bool) -> Dictionary:
	var id := mesh.get_rid().get_id()
	if _kinds.has(id):
		return _kinds[id]
	var box := mesh.get_aabb()
	var k := {tall = box.end.y, wide = maxf(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z)))}
	if tree:                                                 # how thick it is where one's shoulders go by: leaves hang further out than the wood
		var rs := []
		for v: Vector3 in mesh.get_faces():
			if v.y > 0.25 and v.y < 1.5:
				rs.append(Vector2(v.x, v.z).length())
		rs.sort()
		k.r = rs[rs.size() / 5] if rs else 0.2
		k.wide = k.r
	else:
		var s := ConcavePolygonShape3D.new()
		s.backface_collision = true
		s.set_faces(mesh.get_faces())
		k.shape = s
	_kinds[id] = k
	return k


func _walls(land: Land) -> void:
	for n in land.get_children():
		if not n is MeshInstance3D or n.name.begins_with("glass") or _big.has(n.get_instance_id()):
			continue
		var paint := ""
		for w: String in WALLS:
			if land._mats.has(w) and n.material_override == land._mats[w]:
				paint = w
		if paint == "" or n.mesh == null:
			continue
		_big[n.get_instance_id()] = [n, Node.new()]
		var s := ConcavePolygonShape3D.new()
		s.backface_collision = true
		var m: Mesh = n.mesh
		_works.append([WorkerThreadPool.add_task(func() -> void: s.set_faces(m.get_faces())), n, s])


func _body(s: Shape3D, t: Transform3D, layer: int) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = s
	b.collision_layer = layer
	b.collision_mask = 0
	b.add_child(c)
	b.transform = t
	b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(b)
	return b


## how high one stands here: the ground, or a bridge or a step over it, if it isn't above one's hips
func floor_at(p: Vector3) -> float:
	var g := realm.floor_at(p.x, p.z)
	var top := maxf(p.y, g) + 0.8
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.z), Vector3(p.x, minf(g, top - 1.6), p.z), 2)
	q.hit_back_faces = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return maxf(g, hit.position.y) if hit else g
