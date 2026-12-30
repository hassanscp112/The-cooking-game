// The brook where it goes over the edge. In a storm the wind catches it a few metres under the rim and throws it back over the land, as it does on the islands off Scotland.
// UV: across (0 to 1), metres under the rim.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform sampler2D foam_map : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform vec4 gale = vec4(0.97, -0.24, 0.45, 0.0);
varying vec3 at;
varying float turns;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	turns = smoothstep(0.55, 0.85, gale.z);
	float d = UV.y;
	float sway = sin(TIME * 0.9 + d * 0.13) * 0.5 + sin(TIME * 2.3 - d * 0.31) * 0.2;
	float s = d / 40.0;
	at.xz += gale.xy * gale.z * s * s * 2.6 + vec2(0.0, sway * s * (0.6 + gale.z));
	float f = d / 9.0;
	at = mix(at, vec3(at.x + 1.3 * f * f, at.y + d * 0.35 * f + sway * f * 0.4, at.z + sway * f * 0.5), turns * step(d, 13.0));
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float x = UV.x * 2.0 - 1.0;
	float d = UV.y;
	float fell = sqrt(d + 1.5) * 2.4 - TIME * 4.4;
	float n = textureLod(foam_map, vec2(fell * 0.055 + 0.2, UV.x * 0.16), 0.0).b * 0.50 + textureLod(foam_map, vec2(fell * 0.100 + 0.6, UV.x * 0.33 + 0.4), 0.0).b * 0.32
			+ textureLod(drifting, vec2(UV.x * 0.5 + 0.7, fell * 0.09), 0.0).r * 0.18;
	float whole = smoothstep(16.0, 0.0, d);
	float core = 1.0 - pow(abs(x), 2.2);
	float a = smoothstep(0.34, 0.62, core * mix(0.60, 1.02, whole) + (n - 0.5) * mix(2.0, 0.9, whole));
	a *= mix(1.0, smoothstep(11.0, 5.0, d), turns);
	a = floor(a * 5.0 + 0.5) / 5.0;
	if (a < 0.05) {
		discard;
	}
	float free = sun_free(at, max(at.y, 0.0) + 1.0);
	vec3 look = normalize(at - eye);
	vec3 col = vec3(0.86, 0.92, 0.92) * (sky_up * mix(0.36, 0.92, n) + sun_light * free * (0.10 + 0.42 * n + 0.4 * pow(max(dot(look, sun_to), 0.0), 4.0)));
	ALBEDO = through_air(min(col, vec3(0.92)), at, eye);
	ALPHA = a * 0.92;
}
