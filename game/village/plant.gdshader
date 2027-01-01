// What grows in beds and on walls, and bushes: cards with assets/village/plants.png. It is drawn after the ink lines and takes none: with a line round every hole a flower is a black
// lump. The corner colour says how dark a spot is (r) and how much it sways (g); a: the light of lanterns.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled, shadows_disabled, depth_draw_always;

#include "res://look/evening.gdshaderinc"
uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform float soft = 0.7;                                     // so much blurrier than it could be: sharper leaves twinkle in the wind
uniform float lamp_power = 0.0;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at.xz += vec2(sin(TIME * 1.1 + at.x * 0.7 + at.z * 0.4), 0.6 * sin(TIME * 0.8 + at.x * 0.3 - at.z * 0.9)) * 0.030 * COLOR.g;
	at.y += sin(TIME * 0.9 + at.x * 1.3 + at.z * 0.7) * 0.02 * COLOR.g;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec4 c = texture(sheet, UV, soft);
	if (c.a < 0.16) {
		discard;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = c.rgb * COLOR.r;
	vec3 left = past_people(at);
	float through = pow(max(dot(normalize(at - CAMERA_POSITION_WORLD), sun_to), 0.0), 2.0);
	vec3 sunny = sun_light * mix(vec3(0.62), vec3(1.25, 1.15, 0.55), through) * (mix(0.35, 1.0, COLOR.r) * sun_sees(at)) * left.y;
	EMISSION = c.rgb * (COLOR.r * left.x * from_sky(vec3(0.0, 0.4, 0.0)) + sunny + vec3(1.0, 0.60, 0.28) * (2.6 * COLOR.a * lamp_power));
	FOG = air_to(at, CAMERA_POSITION_WORLD);
	ALPHA = smoothstep(0.16, 0.62, c.a);                     // a leaf thinner than a dot is a breath of green there, not a dot that comes and goes
}
