// Loose stalks on the straw roof. INSTANCE_CUSTOM: when they came, their turn, how dark, how free they lie
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
#include "part.gdshaderinc"
varying vec2 own;

void vertex() {
	own = INSTANCE_CUSTOM.zw;
	turn = INSTANCE_CUSTOM.y;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = wood_wet.w;
	at += vec3(sin(t * 2.1 + at.x * 3.0), 0.0, cos(t * 1.8 + at.z * 3.0)) * 0.006 * UV.y * wood_wet.z;
	side = normalize(mat3(MODEL_MATRIX) * NORMAL);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	VERTEX = on_planet(VERTEX, MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
}

void fragment() {
	if (turn > done) {
		discard;
	}
	vec3 col = mix(vec3(0.30, 0.22, 0.12), vec3(0.62, 0.50, 0.30), own.x) * (0.75 + 0.35 * UV.x);
	col = wetted(col, 0.9);
	vec3 v = normalize((VIEW_MATRIX * vec4(normalize(side), 0.0)).xyz);
	NORMAL = v;
	gate = under_crowns(at, CAMERA_POSITION_WORLD);
	ALBEDO = col;
	EMISSION = col * by_day(v, INV_VIEW_MATRIX, own.y);
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}

void light() {
	DIFFUSE_LIGHT += clamp(abs(dot(NORMAL, LIGHT)), 0.0, 1.0) * leaked(ATTENUATION, gate) * wood_sun;
}
