class_name Vulkan
extends RefCounted
## The headset's picture is drawn with Vulkan: the engine's OpenGL can neither draw ink lines nor square dots for two eyes (Godot 4.8).
## Vulkan reckons with light, OpenGL with the numbers of the picture, and all our paints were mixed for the second way. So here every
## paint is told to mix as before and to turn the result into light at the very end. The files stay as they are.

static var _kept := {}                   # path -> what was read, so that nobody reads it anew from the file


static func here() -> bool:
	return RenderingServer.get_current_rendering_method() != "gl_compatibility"


## before anything is painted
static func mix_as_before() -> void:
	if not here() or _kept:
		return
	for f in Warm.shaders():
		var s := load(f) as Shader
		if s and s.code.contains("shader_type spatial"):
			_shared(s.code, f)
			_kept[f] = s
			s.code = _to_light(_plain(s.code))


## what a paint has in common with others, in files of its own
static func _shared(code: String, from: String) -> void:
	for m in RegEx.create_from_string("#include\\s*\"([^\"]+)\"").search_all(code):
		var f := m.get_string(1)
		if not f.begins_with("res://"):
			f = from.get_base_dir().path_join(f).simplify_path()
		if not _kept.has(f):
			var s := load(f) as ShaderInclude
			_kept[f] = s
			_shared(s.code, f)
			s.code = _to_light(_plain(s.code))


## colours stay the numbers they are in the picture
static func _plain(code: String) -> String:
	code = RegEx.create_from_string("source_color\\s*,\\s*").sub(code, "", true)
	return RegEx.create_from_string("(,|:)\\s*source_color").sub(code, "", true)


static func _to_light(code: String) -> String:
	var from := code.find("void fragment()")
	if from < 0:
		return code
	var i := code.find("{", from)
	var deep := 0
	while i < code.length():
		if code[i] == "{":
			deep += 1
		elif code[i] == "}":
			deep -= 1
			if deep == 0:
				break
		i += 1
	var end := "\tALBEDO = pow(max(ALBEDO, vec3(0.0)), vec3(2.2));\n"
	if code.contains("EMISSION"):
		end += "\tEMISSION = pow(max(EMISSION, vec3(0.0)), vec3(2.2));\n"
	return code.substr(0, i) + end + code.substr(i)
