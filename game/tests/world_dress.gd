extends Node
## What each land's own script gives to its paints (fields, wind, a second picture of what lies where), so that its ground and its plants look the same on a border and from far away,
## where that script does not run. Once after building the lands:  godot res://tests/world_dress.tscn -- [LAND ...]
## Writes res://assets/lands/world/dress.txt: land -> paint -> {name: value, or "res://..." for a picture}, "moves": the names whose value changes with the hour.

const OUT := "res://assets/lands/world/dress.txt"
const NEVER := ["hours_a", "hours_b", "sun_to", "sun_light", "sky_up", "sky_down", "air", "air_glow", "haze", "clouds", "top", "fire_at", "fire_light", "near_at", "far_at", "land_at", "roof", "roof_is", "roof_tint", "eye_sky",
		"shade_near_a", "shade_near_b", "shade_far_a", "shade_far_b", "faces", "lies", "mirror", "into", "level", "lamps", "lamp_light", "high", "ground", "floor_y", "owners_at", "owner", "folds", "way_is", "lies_at", "owners", "ways", "leans"]


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var out: Dictionary = str_to_var(FileAccess.get_file_as_string(OUT)) if FileAccess.file_exists(OUT) else {}
	var cam := Camera3D.new()
	add_child(cam)
	cam.position.y = 60.0
	cam.make_current()
	var ask := OS.get_cmdline_user_args()
	for n: String in ask if ask else JSON.parse_string(FileAccess.get_file_as_string("res://assets/lands/world/country.json")).lands:
		var land := Land.new(n)
		land.ink = ShaderMaterial.new()
		land.ink.shader = load("res://look/ink.gdshader") if ResourceLoader.exists("res://look/ink.gdshader") else null
		add_child(land)
		var seen := []
		for h: float in [12.0, 21.5]:
			land.show_hour(h)
			for i in 4:
				await get_tree().process_frame
			var all := {}
			for what: String in land._mats:
				all[what] = _all(land._mats[what])
			seen.append(all)
		var mine := {}
		for what: String in seen[0]:
			var fresh := _all(land.new_mat(land.look, what, land.path(""), land.path(""), land.path("")))
			var got := {}
			var moves := []
			for k: String in seen[0][what]:
				if k in NEVER:
					continue
				if seen[0][what][k] != fresh.get(k):
					got[k] = seen[0][what][k]
				if seen[0][what][k] != seen[1][what][k]:
					moves.append(k)
					got[k] = seen[0][what][k]
			if got:
				mine[what] = got
				if moves:
					mine[what]["moves"] = moves
		var ink := {}
		for k: String in ["fade_start", "fade_end", "crease_fade_start", "crease_fade_end"]:
			ink[k] = land.ink.get_shader_parameter(k)
		mine["ink"] = ink
		mine["no_puffs"] = land.sky.get_shader_parameter("puffs").resource_path == ""
		out[n] = mine
		print("DRESS ", n, " ", mine.keys().map(func(w: String) -> String: return w + ":" + (",".join(mine[w].keys()) if mine[w] is Dictionary else str(mine[w]))))
		remove_child(land)
		land.queue_free()
		await get_tree().process_frame
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(var_to_str(out))
	f.close()
	get_tree().quit()


func _all(m: ShaderMaterial) -> Dictionary:
	var out := {}
	for p: Dictionary in m.shader.get_shader_uniform_list():
		var v: Variant = m.get_shader_parameter(p.name)
		if v is Resource:
			if v.resource_path == "":
				continue
			v = v.resource_path
		if v != null:
			out[String(p.name)] = v
	return out
