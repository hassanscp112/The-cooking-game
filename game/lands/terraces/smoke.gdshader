// Thin blue smoke that seeps through a roof of thatch and is pulled aside higher up. A card that turns to the eye; UV: across, and up.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "../light.gdshaderinc"
uniform float much = 1.0;                                     // 0: nobody cooks (terraces.gd)
varying vec3 at;
varying flat vec2 luck;

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	vec3 to = (CAMERA_POSITION_WORLD - land_at) - foot;
	vec3 right = normalize(vec3(to.z, 0.0, -to.x));
	at = foot + right * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	at.xz += vec2(0.9, 0.45) * UV.y * UV.y * 5.0;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	luck = INSTANCE_CUSTOM.xy;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float y = UV.y;
	float bend = (textureLod(drifting, vec2(luck.x, y * 0.55 - TIME * 0.045), 0.0).r - 0.5) * 2.0 * smoothstep(0.03, 0.5, y);
	float x = (UV.x * 2.0 - 1.0 + bend) / mix(0.10, 0.60, sqrt(y));
	float n = textureLod(drifting, vec2(UV.x * 0.22 + luck.y, y * 0.5 - TIME * 0.055), 0.0).r * 0.6 + textureLod(drifting, vec2(UV.x * 0.7 + luck.x, y * 1.5 - TIME * 0.11), 0.0).r * 0.4;
	float a = smoothstep(1.0, 0.1, abs(x)) * smoothstep(0.30, 0.62, n + 0.22 * (1.0 - y)) * smoothstep(0.0, 0.06, y) * smoothstep(0.95, 0.15, y) * 0.36 * much;
	a = floor(a * 12.0 + 0.5) / 12.0;
	if (a < 0.04) {
		discard;
	}
	vec3 col = sky_up * vec3(0.66, 0.70, 0.76) + sun_light * sun_free(at, 9.0) * 0.16;
	ALBEDO = through_air(min(col, vec3(0.8)), at, eye);
	ALPHA = a;
}
