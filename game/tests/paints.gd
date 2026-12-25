extends Node3D
## Lets every paint into the graphics card's store once and writes down how the engine calls it there. Run by tests/paints.sh
const STORE := "user://shader_cache/SceneShaderGLES3/"


func _ready() -> void:
	var c := Camera3D.new()
	add_child(c)
	var n := 0
	var had := {}
	for f in Warm.shaders():
		var s: Shader = load(f)
		if s.get_mode() == Shader.MODE_SPATIAL:
			var m := MeshInstance3D.new()
			m.mesh = BoxMesh.new()
			m.material_override = ShaderMaterial.new()
			m.material_override.shader = s
			m.position = Vector3(0, 0, -5)
			add_child(m)
			await RenderingServer.frame_post_draw
			m.free()
			for d in DirAccess.get_directories_at(STORE):
				for x in DirAccess.get_files_at(STORE + d):
					if not had.has(x) and FileAccess.get_size(STORE + d + "/" + x) != 28:
						had[x] = true
						print("%s %s" % [x.left(8), f])
			n += 1
	print("%d paints" % n)
	get_tree().quit()
