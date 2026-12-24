// Boughs, ferns and grass: cards with holes, lit from both sides, moving a little in the night air.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled, shadows_disabled;

uniform sampler2D tile_a : source_color, filter_nearest, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float sway = 0.03;
uniform vec3 fire_at = vec3(0.0, 0.5, 0.0);
uniform vec3 fire_light = vec3(0.0);
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at.y += sin(TIME * 0.9 + at.x * 1.3 + at.z * 0.7) * sway * COLOR.r;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec4 c = texture(tile_a, UV);
	vec3 to = fire_at - at;
	float d2 = dot(to, to);
	float reach = clamp(1.0 - d2 / 140.0, 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = c.rgb * COLOR.r * tint;
	EMISSION = c.rgb * tint * mix(0.3, 1.0, COLOR.r) * fire_light * (0.62 * reach * reach / (0.8 + d2 * 0.17));
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
