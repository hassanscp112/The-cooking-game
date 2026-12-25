extends Node
## Writes down how every paint is used while a check plays the game: tests/paints.sh puts it into a copy of the game
var geo := []
var got := {}
var n := 0
func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(func(x: Node) -> void:
		if x is GeometryInstance3D or x is Light3D: geo.append(x))
func _physics_process(_d: float) -> void:
	n += 1
	if n % 8: return
	var spots := []
	var omnis := []
	var live := []
	for x in geo:
		if not is_instance_valid(x): continue
		live.append(x)
		if x is SpotLight3D and x.is_visible_in_tree(): spots.append(x)
		elif x is OmniLight3D and x.is_visible_in_tree(): omnis.append(x)
	geo = live
	for x in geo:
		if not x is GeometryInstance3D or not x.is_inside_tree() or not x.is_visible_in_tree(): continue
		var mats := []
		if x.material_override: mats.append(x.material_override)
		else:
			var m: Mesh = x.mesh if "mesh" in x else (x.multimesh.mesh if x is MultiMeshInstance3D and x.multimesh else null)
			if m:
				for i in m.get_surface_count():
					var o: Material = x.get_surface_override_material(i) if x is MeshInstance3D else null
					mats.append(o if o else m.surface_get_material(i))
		if x.material_overlay: mats.append(x.material_overlay)
		var bits := 1 if x is MultiMeshInstance3D or x is CPUParticles3D else 0
		var box: AABB = x.global_transform * x.get_aabb()
		for l in omnis:
			if l.light_cull_mask & x.layers and box.intersects(l.global_transform * l.get_aabb()): bits |= 2
		for l in spots:
			if l.light_cull_mask & x.layers and box.intersects(l.global_transform * l.get_aabb()): bits |= 4
		if x.cast_shadow != 0: bits |= 8
		for m in mats:
			var a: Material = m
			while a:
				if a is ShaderMaterial and a.shader:
					var k := "%s %d" % [a.shader.resource_path, bits]
					if not got.has(k):
						got[k] = 1
						var f := FileAccess.open(OS.get_environment("REC"), FileAccess.READ_WRITE)
						f.seek_end(); f.store_line(k); f.close()
				a = a.next_pass
func _far(b: AABB, p: Vector3) -> float:
	return p.clamp(b.position, b.end).distance_to(p)
