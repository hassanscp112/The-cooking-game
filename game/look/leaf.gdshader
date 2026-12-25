// Boughs, ferns, low bushes and fallen leaves: cards with holes, lit from both sides, moving a little in the night air.
// The corner colour says how dark a spot is (r), how much it sways (g) and what the camp fire sees (a); what floats on the pond has its own turn (b).
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled, shadows_disabled;

#include "evening.gdshaderinc"
uniform sampler2D tile_a : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float sway = 0.03;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at.y += sin(TIME * 0.9 + at.x * 1.3 + at.z * 0.7) * sway * COLOR.g;
	if (COLOR.b > 0.01) {                                    // slowly to and fro on the water
		float mine = COLOR.b * 19.0;
		at.xz += vec2(sin(TIME * 0.23 + mine) + 0.5 * sin(TIME * 0.41 + mine * 2.3), cos(TIME * 0.19 + mine * 1.7)) * 0.055;
		at.y += sin(TIME * 0.9 + at.x * 1.1 + at.z * 0.8) * 0.004;
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec4 c = texture(tile_a, UV);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 col = c.rgb * tint;
	ALBEDO = col * COLOR.r;
	// the sun shines through a leaf: against the light it glows in its own colour
	float through = pow(max(dot(normalize(at - CAMERA_POSITION_WORLD), sun_to), 0.0), 2.0);
	vec3 sunny = sun_light * mix(vec3(0.62), vec3(1.25, 1.15, 0.55), through) * (mix(0.35, 1.0, COLOR.r) * sun_sees(at));
	EMISSION = col * (COLOR.r * from_sky(vec3(0.0, 0.4, 0.0)) + sunny + mix(0.3, 1.0, COLOR.r) * from_fire(at, vec3(0.0), COLOR.a, 1.0));
	FOG = air_to(at, CAMERA_POSITION_WORLD);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
}
