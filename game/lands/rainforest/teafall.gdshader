// A low waterfall that feels its way down over beds of rock. Its water is brown like tea: the forest's fallen leaves have been steeping in it.
// UV: across (0 to 1) and metres from the rim. Corner colour: which fall (r), how hard it hits a bed there (g), across (b), height over the ground (a, 0 to 1 is 30 m).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float level = -1e6;
uniform vec3 tea = vec3(0.50, 0.29, 0.12);
uniform vec3 froth = vec3(0.74, 0.67, 0.53);
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	if (eye.y < level && at.y < level) {
		discard;
	}
	float d = UV.y;
	float x = UV.x * (11.0 - 8.0 * COLOR.r);
	float fell = sqrt(d + 1.2) * 3.4 - TIME * 3.1;
	float strands = textureLod(drifting, vec2(x * 0.105 + COLOR.r * 3.7, d * 0.012), 0.0).r;                            // where the rim lets more through
	float n = textureLod(drifting, vec2(x * 0.16 + COLOR.r * 5.0, fell * 0.075), 0.0).r * 0.45
			+ textureLod(drifting, vec2(x * 0.52 + COLOR.r * 3.0, fell * 0.150), 0.0).r * 0.35
			+ textureLod(drifting, vec2(x * 1.40, fell * 0.330), 0.0).r * 0.20;
	float ragged = (textureLod(drifting, vec2(d * 0.05 + COLOR.r, 0.3), 0.0).r - 0.3) * 0.30;
	float rim = smoothstep(ragged, ragged + 0.10, UV.x) * smoothstep(1.0 - ragged * 0.7, 0.90 - ragged * 0.7, UV.x);
	float whole = smoothstep(2.6, 0.6, d);
	float a = smoothstep(0.40, 0.62, (strands - 0.5) * 1.7 + (n - 0.5) * 1.5 + 0.70 + whole * 0.55 + COLOR.g * 0.20) * rim;
	a = floor(a * 6.0 + 0.5) / 6.0;
	if (a < 0.08) {
		discard;
	}
	float white = clamp(smoothstep(0.33, 0.62, n + COLOR.g * 0.26 + smoothstep(0.6, 6.0, d) * 0.12) * smoothstep(0.3, 2.6, d + COLOR.g * 2.0), 0.0, 1.0);
	white = floor(white * 5.0 + 0.5) / 5.0;
	float free = sun_free(at, COLOR.a * 30.0 + 0.5);
	float sky = leafy(at, COLOR.a * 30.0);
	vec3 look = normalize(at - eye);
	vec3 light = sky_up * under_leaves(sky) * 0.66 + sun_light * free * (0.42 + 0.40 * pow(max(dot(look, sun_to), 0.0), 3.0));
	vec3 col = mix(tea * 1.15, froth, white) * light;
	ALBEDO = through_leaves(min(col, vec3(0.95)), at, eye, sky);
	ALPHA = a * mix(0.86, 0.97, white);
}
