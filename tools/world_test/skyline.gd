class_name Skyline
extends Land
## What of a land stands so high that one sees it over the whole country: its cliffs, towers, waterfalls and the clouds on them. It doesn't come and go with its square but stands there from
## the beginning, the same shapes in the same paint, so from far away it looks like from near by and nothing ever has to take its place. The engine draws it with fewer triangles the further
## away it is (the steps are made when a model is imported).

const HIGH := 18.0                                            # metres. Lower things come with their square
const FLAT_THINGS := ["near", "far", "river", "brook", "water", "pool"]
const ALSO := {cliffs = {cliff = {beds = "beds.png", foam_map = "res://lands/sea/foam.png"}}}      # pictures that only the land's own script gives to its paint. In the real world they stand in the look
static var all := {}                                          # land: its Skyline
static var on := true                                         # false: as it was, for comparing
static var triangles := 0


## are this land's great shapes up already?
static func has_it(of: Land, n: MeshInstance3D) -> bool:
	return all.has(of.land) and is_great(n)


static func is_great(n: MeshInstance3D) -> bool:
	var paint := String(n.mesh.surface_get_material(0).resource_name)
	return not paint in FLAT_THINGS and n.mesh.get_aabb().size.y > HIGH


## puts up those of every land, and tells the far land where it need not pretend
static func raise(r: Realm) -> void:
	all.clear()
	triangles = 0
	var where := Image.create(512, 512, false, Image.FORMAT_R8)
	if on:
		for l: String in r.each:
			r.fetch_parts(l)
			var s := Skyline.new(l)
			s.realm = r
			s.place = r.each[l].at
			s.owner_is = r.each[l].k
			if s._gather(where):
				all[l] = s
				r.add_child(s)
				s.set_process(false)
			else:
				s.free()
	RenderingServer.global_shader_parameter_set("world_walls", ImageTexture.create_from_image(where))


func _gather(where: Image) -> bool:
	var whole: Node = (load(path("land.glb")) as PackedScene).instantiate()
	for n: MeshInstance3D in whole.find_children("*", "MeshInstance3D", true, false):
		if not is_great(n) or realm.not_here(self, String(n.name), n.mesh.get_aabb()):
			continue
		var paint := String(n.mesh.surface_get_material(0).resource_name)
		n.get_parent().remove_child(n)
		n.owner = null
		n.mesh = realm.part_of(land, String(n.name), n.mesh)
		n.material_override = mat(paint)
		var more: Dictionary = ALSO.get(land, {}).get(paint, {})
		for k: String in more:
			n.material_override.set_shader_parameter(k, load(more[k] if (more[k] as String).begins_with("res://") else path(more[k])))
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.layers = 2 | Mirror.LAYER
		add_child(n)
		_mark(n.mesh, where)
	whole.free()
	if get_child_count() == 0:
		return false
	var told: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path("places.json")))
	if told.has("veils"):
		_veils(told.veils.filter(func(v: Array) -> bool: return maxf(absf(v[0]), absf(v[2])) < 280.0))      # some hang a mile off, for the picture a land was made for. Here they would stand as grey panes in other lands
	for m in _all:
		m.set_shader_parameter("level", told.get("water", -1e6))
		m.set_shader_parameter("plain", 0.0)
		realm._own[land].append(m)
	return true


## every place a steep triangle stands over, and two dots round it: the far land's own slope there is coarser and leans out
func _mark(mesh: Mesh, where: Image) -> void:
	for i in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(i)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		triangles += ix.size() / 3
		for k in range(0, ix.size(), 3):
			var p := v[ix[k]]
			var q := v[ix[k + 1]]
			var r := v[ix[k + 2]]
			var up := (q - p).cross(r - p)
			if absf(up.y) > 0.7 * up.length():
				continue
			var n := ceili(maxf(maxf(Vector2(p.x - q.x, p.z - q.z).length(), Vector2(p.x - r.x, p.z - r.z).length()), Vector2(q.x - r.x, q.z - r.z).length()) / 24.0) + 1
			for s in n:
				for t in n - s:
					var w := p + (q - p) * (float(s) / n) + (r - p) * (float(t) / n) + place
					where.fill_rect(Rect2i(floori(w.x / 16.0) + 254, floori(w.z / 16.0) + 254, 5, 5), Color.WHITE)
