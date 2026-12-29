// A waterfall: water that falls apart into veils on its way down. UV: across (0 to 1), and metres from the rim.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "light.gdshaderinc"
uniform float level = -1e6;
varying vec3 at;
varying float up;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = UV.y * 0.012;
	at.xz += vec2(sin(TIME * 0.35 + UV.y * 0.021), cos(TIME * 0.27 + UV.y * 0.017)) * s * s * 2.2;      // the wind plays with its lower end
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	up = COLOR.a * 400.0;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	if (eye.y < level && at.y < level) {
		discard;
	}
	float x = UV.x * 2.0 - 1.0;
	float d = UV.y;
	float fell = sqrt(d + 6.0) * 2.1 - TIME * 5.2;             // the further down, the faster: the pattern is drawn long
	float n = textureLod(drifting, vec2(UV.x * 0.23 + 0.13 * COLOR.r * 7.0, fell * 0.050), 0.0).r * 0.55
			+ textureLod(drifting, vec2(UV.x * 0.71 + COLOR.r * 3.0, fell * 0.115), 0.0).r * 0.30
			+ textureLod(drifting, vec2(UV.x * 1.9, fell * 0.31), 0.0).r * 0.15;
	float core = 1.0 - pow(abs(x), 1.6);
	float whole = smoothstep(120.0, 0.0, d);                  // at the rim it is still one body
	float a = smoothstep(0.30, 0.62, core * mix(0.62, 1.0, whole) + (n - 0.5) * mix(1.7, 0.7, whole)) * COLOR.g;
	a = floor(a * 5.0 + 0.5) / 5.0;
	if (a < 0.05) {
		discard;
	}
	float free = sun_free(at, up);
	vec3 look = normalize(at - eye);
	vec3 col = sky_up * mix(0.70, 1.0, n) + sun_light * free * (0.26 + 0.30 * n + 0.5 * pow(max(dot(look, sun_to), 0.0), 4.0));
	ALBEDO = through_air(min(col, vec3(0.95)), at, eye);
	ALPHA = a * 0.92;
}
