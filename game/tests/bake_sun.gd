extends Node3D
## Takes the pictures of the forest as the sun sees it (look/sun.gd) and writes assets/place/sun.png, once whenever the place or the cart has changed:
##   godot res://tests/bake_sun.tscn
##   godot res://tests/bake_sun.tscn -- village      the village behind the east gate, assets/village/sun.png
## tests/day.tscn complains when that was forgotten.

const SHADE := "
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform mat4 into;
uniform sampler2D leaf : filter_nearest;
uniform bool holes = false;
uniform mat4 back;                       // out of the squeezed world into the real one
varying float near;
varying vec3 at;
varying flat float flat_down;             // the paving and fallen leaves: they throw no shade on themselves
const float THIN = 0.47;
void vertex() { at = (back * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; near = (into * MODEL_MATRIX * vec4(VERTEX, 1.0)).z; flat_down = UV2.y; }
float rnd(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float spots(vec3 p) {
	vec3 i = floor(p);
	vec3 f = smoothstep(vec3(0.0), vec3(1.0), fract(p));
	vec4 low = vec4(rnd(i), rnd(i + vec3(1, 0, 0)), rnd(i + vec3(0, 0, 1)), rnd(i + vec3(1, 0, 1)));
	vec4 high = vec4(rnd(i + vec3(0, 1, 0)), rnd(i + vec3(1, 1, 0)), rnd(i + vec3(0, 1, 1)), rnd(i + vec3(1, 1, 1)));
	vec4 m = mix(low, high, f.y);
	return mix(mix(m.x, m.y, f.x), mix(m.z, m.w, f.x), f.z);
}
void fragment() {
	if (flat_down > 1.5 || holes && (textureLod(leaf, UV, 0.0).a < 0.42 || spots(at * 1.5) < THIN)) { discard; }      // a crown is thinner than its cards: light falls through in spots
	ALBEDO = vec3(clamp(near, 1.0 / 255.0, 1.0));                          // this renderer writes colours down as they are
}"


func _ready() -> void:
	var spot := Village.SPOT if "village" in OS.get_cmdline_user_args() else {}
	var view := SubViewport.new()
	var dots: Vector2i = spot.get("dots", Sun.DOTS)
	view.size = dots
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	Clearing.all_near = true
	var place := Clearing.new()
	view.add_child(place)
	for n in place.find_children("*", "WorldEnvironment", true, false):
		n.environment.background_color = Color.BLACK
		n.environment.background_mode = Environment.BG_COLOR
		n.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	place.night.set_process(false)
	for b in place.find_children("*", "StaticBody3D", true, false):
		b.queue_free()
	var sh := Shader.new()
	sh.code = SHADE
	var hard := ShaderMaterial.new()
	hard.shader = sh
	var leafy := ShaderMaterial.new()
	leafy.shader = sh
	leafy.set_shader_parameter("holes", true)
	leafy.set_shader_parameter("leaf", load("res://assets/place/leaves.png"))
	var crowns := ShaderMaterial.new()
	crowns.shader = sh
	crowns.set_shader_parameter("holes", true)
	crowns.set_shader_parameter("leaf", load("res://assets/village/crown.png"))
	for n: GeometryInstance3D in place.find_children("*", "GeometryInstance3D", true, false):
		var was := n.material_override as ShaderMaterial
		var kind: String = was.shader.resource_path.get_file() if was else ""
		if kind in ["land.gdshader", "world.gdshader", "village.gdshader", "outdoor.gdshader"] and not String(n.name).get_slice("_", 0) in ["Ground", "Hills"] and n.name != "Lantern_Glow":
			n.material_override = hard
		elif String(n.name).begins_with("Crowns"):
			n.material_override = crowns
		elif kind == "leaf.gdshader":
			n.material_override = leafy
		else:
			n.visible = false                                # the ground, water and flames throw no shade
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(cam)
	cam.make_current()
	var all := Image.create(dots.x * Sun.SIDE, dots.y * Sun.SIDE, false, Image.FORMAT_L8)
	for i in Sun.STEPS:
		var b := Sun.side_of(Sun.to(Sun.way_of(i)))
		var k := Sun.box_of(i, spot)
		cam.set_frustum_offset(Vector2.ZERO)
		cam.size = 1.0
		cam.keep_aspect = Camera3D.KEEP_HEIGHT
		# the picture is square, what it covers is not: the shapes are squeezed instead of the camera
		var size := Vector2(k[1] - k[0], k[3] - k[2])
		var mid := Vector3((k[0] + k[1]) * 0.5, (k[2] + k[3]) * 0.5, 0.0)
		view.get_child(0).transform = Transform3D(Basis.from_scale(Vector3(float(dots.x) / dots.y / size.x, 1.0 / size.y, 0.01)), Vector3.ZERO) \
			* Transform3D(b.transposed(), b.transposed() * -(spot.get("middle", Sun.MIDDLE) as Vector3) - mid)
		cam.transform = Transform3D(Basis(), Vector3(0, 0, 5))
		cam.near = 0.01
		cam.far = 10.0
		var into := Sun.into(i, spot)
		into.origin.z -= Sun.GAP / (k[5] - k[4])                # the gap belongs to what is lit, not to what shades
		for m: ShaderMaterial in [hard, leafy, crowns]:                   # the squeezed world back to the real one first
			m.set_shader_parameter("back", (view.get_child(0) as Node3D).transform.affine_inverse())
			m.set_shader_parameter("into", into * (view.get_child(0) as Node3D).transform.affine_inverse())
		for f in 3:
			await RenderingServer.frame_post_draw
		var im := view.get_texture().get_image()
		im.convert(Image.FORMAT_L8)
		all.blit_rect(im, Rect2i(Vector2i.ZERO, dots), Vector2i(Sun.cell(i)) * dots)
		var h := im.get_data()
		var free := 0
		for v in h:
			free += int(v == 0)
		print("%2d  %4.1f degrees up, %2d %% open sky" % [i, rad_to_deg(asin(Sun.to(Sun.way_of(i)).y)), 100 * free / h.size()])
	if spot:
		all.save_png(spot.map)
		get_tree().quit()
		return
	all.save_png("res://assets/place/sun.png")
	var f := FileAccess.open("res://assets/place/sun.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(made_of(), "\t") + "\n")
	get_tree().quit()


## what the pictures were taken of
static func made_of() -> Dictionary:
	return {place = FileAccess.get_md5("res://assets/place/place.glb"), leaves = FileAccess.get_md5("res://assets/place/leaves.png"),
		cart = FileAccess.get_md5("res://assets/cart/thin.glb"), middle = Sun.MIDDLE.z, way = [Sun.STEPS, Sun.HIGHEST, Sun.DOWN.x, Sun.REACH.x, Sun.REACH.y]}
