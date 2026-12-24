// Old iron over a fire: photo tiles like the rest of the place (look/scan.gdshader), but it shines a little, and the flames lick round it from below.
// The vertex colour says how dark a spot is (r), where rust (g) and the third tile lie (b), and what the fire sees (a).
// The fire is worked out here and not by its lamp: the lamp would sit inside the pot.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;

uniform sampler2D tile_a : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D tile_b : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D tile_c : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float ragged = 1.6;
uniform bool soot = true;                // the third tile is soot, with sparks crawling in it. If not it is wood, which has no shine
uniform vec3 fire_at = vec3(0.0, 0.3, 0.0);
uniform vec3 fire_light = vec3(0.0);
uniform vec3 sky : source_color = vec3(0.40, 0.38, 0.42);
varying vec3 at;
varying vec3 face;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	const vec3 GREY = vec3(0.3, 0.59, 0.11);
	vec3 a = texture(tile_a, UV).rgb;
	vec3 b = texture(tile_b, UV).rgb;
	vec3 c = texture(tile_c, UV).rgb * (soot ? vec3(1.0) : vec3(0.95, 0.60, 0.36));       // the dark wood of the ladle's handle
	float grit = dot(a, GREY);                                   // where the iron is rubbed bright
	float bite = sqrt(grit) - 0.12;
	float rusty = step(0.5, COLOR.g + bite * ragged * step(0.01, COLOR.g));
	float third = soot ? step(0.5, COLOR.b - bite * ragged * step(0.01, COLOR.b)) : COLOR.b;
	vec3 col = mix(a, b, rusty);
	col = mix(col, soot ? a * 0.35 : c, third);
	float worn = smoothstep(0.004, 0.030, grit) * (1.0 - third) * (1.0 - 0.6 * rusty);

	// the fire is wide: it reaches a little round the edge
	vec3 to = fire_at - at;
	float d2 = dot(to, to);
	float nl = clamp((dot(normalize(face), to) / sqrt(d2 + 0.01) + 0.60) / 1.60, 0.0, 1.0);
	float reach = clamp(1.0 - d2 / 140.0, 0.0, 1.0);
	vec3 glow = fire_light * (nl * nl * COLOR.a * reach * reach / (0.24 + d2 * 1.0));
	EMISSION = (col + vec3(0.010 + 0.10 * worn)) * glow;
	if (soot) {                                                  // sparks eat their way through the soot
		float n = texture(tile_c, UV * 1.7).g * 9.0 + TIME * 0.10;
		float hot = smoothstep(0.93, 1.0, fract(n)) * step(0.5, COLOR.b) * step(0.6, COLOR.a);
		EMISSION += vec3(1.0, 0.25, 0.04) * hot * 0.55;
	}
	// a dull shine of the evening sky along the edges
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION += sky * edge * clamp(face.y * 0.6 + 0.5, 0.0, 1.0) * (0.10 + 0.25 * worn) * COLOR.r * (soot ? 1.0 : 1.0 - third);
	ALBEDO = (col * 1.35 + vec3(0.014) * worn) * COLOR.r;
	METALLIC = 0.30 * (1.0 - third);
	ROUGHNESS = mix(0.52, 0.85, max(rusty, third));
	SPECULAR = 0.5 * (1.0 - third);
}
