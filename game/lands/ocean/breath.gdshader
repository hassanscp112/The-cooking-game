// A whale's breath: a low bushy cloud, up in less than a second, then it hangs and the wind takes it. VERTEX and UV2: luck, UV the corner.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "../light.gdshaderinc"
#include "../water/waves.gdshaderinc"
uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
uniform vec3 blows_at = vec3(0.0, -900.0, 0.0);
uniform float born = -100.0;
varying vec3 at;
varying float old;

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD - land_at;
	float t = clock - born - 0.45 * UV2.y;
	old = t / (2.4 + 2.2 * VERTEX.x);
	float size = 0.0;
	at = blows_at;
	if (t > 0.0 && old < 1.0) {
		float up = (1.0 - exp(-t * 3.2)) * (0.9 + 3.4 * VERTEX.y);
		at += vec3((VERTEX.x - 0.5) * 0.65 * up, up - 0.25 * t * t, (VERTEX.z - 0.5) * 0.65 * up);
		at.xz += wind_to * (0.3 * wind * t * min(t, 1.0) + 0.2 * t);
		size = 0.30 + 0.22 * up + 0.35 * t;
	}
	vec3 to = eye - at;
	vec3 right = normalize(vec3(to.z, 0.0, -to.x) + 1e-5);
	at += (right * UV.x + vec3(0.0, UV.y, 0.0)) * size;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	UV = vec2((UV.x * 0.5 + 0.5 + 4.0 + floor(UV2.x * 3.99)) * 0.125, 0.5 - UV.y * 0.5);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD - land_at;
	vec4 c = texture(sheet, UV);
	float a = floor(smoothstep(old * 0.85 + 0.05, old * 0.85 + 0.35, c.a) * 4.0 + 0.5) / 4.0;
	if (a < 0.1) {
		discard;
	}
	vec3 look = normalize(at - eye);
	ALBEDO = through_air(c.rgb * (sky_up * 0.75 + sun_light * (0.16 + 0.8 * pow(max(dot(look, sun_to), 0.0), 4.0))), at, eye);
	ALPHA = a * 0.30;
}
