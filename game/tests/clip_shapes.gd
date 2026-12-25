class_name ClipShapes
extends RefCounted
## Writes the shape of everything one sees into a file, bent bones and all, for tools/clip/find.py. See clip_dump.gd and clip_tools.gd.

static func _owner(main: Main, n: Node) -> String:
	var p := n
	while p and p != main.world:
		if p is Item:
			return "%s#%d%s" % [p.kind, p.id, "@hand" if p.holders else "@in:%d" % p.inside.id if p.inside else ""]
		if p is Hand:
			return "HAND_%s_%s" % [p.cook.name, p.name]
		if p is Traveler or p is Cook or p is Horse or p is CampCat or p is Kitten or p is Table:
			return "%s:%s" % [p.get_script().get_global_name(), p.name]
		p = p.get_parent()
	return ""


## all of it, or what comes within `far` metres of the cook's head
static func dump(main: Main, file: String, far := 0.0) -> void:
	var f := FileAccess.open(file, FileAccess.WRITE)
	var blind := DisplayServer.get_name() == "headless"       # it doesn't know where the pieces of a crowd are then
	var eye := main.kitchen.my_cook().head if main.kitchen.my_cook() else Vector3.ZERO
	f.store_line("EYE %f %f %f" % [eye.x, eye.y, eye.z])
	for g: GeometryInstance3D in main.world.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree() or not (g is MeshInstance3D or g is MultiMeshInstance3D):
			continue
		if far > 0.0:
			var b: AABB = g.global_transform * g.get_aabb()
			if eye.clamp(b.position, b.end).distance_to(eye) > far:
				continue
		if g.visibility_range_begin > 0.0 or g.transparency > 0.9 or main.place.is_ancestor_of(g) and String(g.name).begins_with("Low"):
			continue                                     # what is only there for far away
		var who := _owner(main, g)
		if who == "":
			who = "part/" + String(main.world.get_path_to(g)).replace(" ", "_") + "|" + _made_of(g)
		var path := String(main.world.get_path_to(g)).replace(" ", "_")
		if g is MultiMeshInstance3D and blind:
			continue
		if g is MultiMeshInstance3D:
			if g.multimesh == null or g.multimesh.mesh == null:
				continue
			var many: int = g.multimesh.visible_instance_count if g.multimesh.visible_instance_count >= 0 else g.multimesh.instance_count
			if many > 400 or many == 0:
				continue
			var v := _tris(g.multimesh.mesh)
			for i in many:
				_put(f, who, "%s[%d]" % [path, i], v, g.global_transform * g.multimesh.get_instance_transform(i))
			continue
		var mesh: Mesh = g.mesh
		if mesh == null:
			continue
		if g.skeleton and g.get_node_or_null(g.skeleton) is Skeleton3D and g.skin:
			_put(f, who, path, _bent(g), Transform3D())
		else:
			_put(f, who, path, _tris(mesh), g.global_transform)
	f.close()


## the picture or shader it is painted with says best what a nameless piece is
static func _made_of(g: GeometryInstance3D) -> String:
	var m := g.material_override
	var me: Mesh = g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh else g.mesh if g is MeshInstance3D else null
	if m == null and me and me.get_surface_count():
		m = me.surface_get_material(0)
	var t := (me.resource_path.get_file() if me else "") + ":"
	if m is ShaderMaterial and m.shader:
		t += m.shader.resource_path.get_file()
		for u in ["tex", "albedo", "picture", "skin"]:
			var x: Variant = m.get_shader_parameter(u)
			if x is Texture2D:
				t += "," + x.resource_path.get_file()
	return t.replace(" ", "_")


static func _put(f: FileAccess, who: String, path: String, v: PackedVector3Array, t: Transform3D) -> void:
	if v.is_empty():
		return
	f.store_line("MESH %s %s %d" % [who if who else "-", path, v.size()])
	f.store_buffer((t * v).to_byte_array())


static func _tris(m: Mesh) -> PackedVector3Array:
	return m.get_faces()


## a body as its bones hold it now
static func _bent(g: MeshInstance3D) -> PackedVector3Array:
	var sk: Skeleton3D = g.get_node(g.skeleton)
	var binds: Array[Transform3D] = []
	for i in g.skin.get_bind_count():
		var b := g.skin.get_bind_bone(i)
		if g.skin.get_bind_name(i):
			b = sk.find_bone(g.skin.get_bind_name(i))
		binds.append(sk.global_transform * sk.get_bone_global_pose(b) * g.skin.get_bind_pose(i))
	var all := PackedVector3Array()
	for s in g.mesh.get_surface_count():
		var a := g.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bo: Variant = a[Mesh.ARRAY_BONES]
		var we: Variant = a[Mesh.ARRAY_WEIGHTS]
		if bo == null:
			continue
		var per: int = bo.size() / v.size()
		var now := PackedVector3Array()
		now.resize(v.size())
		for i in v.size():
			var p := Vector3.ZERO
			for k in per:
				var q: float = we[i * per + k]
				if q > 0.0:
					p += binds[bo[i * per + k]] * v[i] * q
			now[i] = p
		var ix: Variant = a[Mesh.ARRAY_INDEX]
		if ix:
			for i: int in ix:
				all.append(now[i])
		else:
			all.append_array(now)
	return all
