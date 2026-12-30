// A small waterfall over black columns: it leaves the edge as one sheet, tears into threads and ends in its own spray. After green/fall.gdshader.
// The mesh is only a line; each corner steps aside here so that the ribbon faces the eye. UV: which side (-1, 1), metres under the edge.
// Corner colour: luck (r), half its width (g, of 10 m), layer (b, of 4), height over the ground (a, of 40 m).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "../light.gdshaderinc"
varying vec3 at;
varying vec4 c0;
varying float half_;

void vertex() {
	c0 = COLOR;
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	float layer = floor(COLOR.b * 4.0 + 0.5);
	half_ = COLOR.g * 10.0 * (0.70 + 0.20 * layer) + UV.y * (0.012 + 0.030 * layer);
	vec3 to = (CAMERA_POSITION_WORLD - land_at) - at;
	vec3 aside = normalize(vec3(-to.z, 0.0, to.x));
	vec3 flat_ = vec3(-NORMAL.z, 0.0, NORMAL.x);
	aside = normalize(mix(aside, flat_ * sign(dot(aside, flat_)), 0.45));
	at += aside * UV.x * half_;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float d = max(UV.y, 0.0);
	float layer = floor(c0.b * 4.0 + 0.5);
	float x = UV.x * half_;
	float fell = sqrt(d + 0.6) * 0.45 - TIME * (1.02 - 0.12 * layer);      // the further down, the faster: every piece is drawn long
	float n = textureLod(drifting, vec2(x * 0.13 + c0.r * 7.0 + layer * 0.37, fell * 0.22), 0.0).r * 0.44
			+ textureLod(drifting, vec2(x * 0.41 + c0.r * 3.0, fell * 0.52 + layer * 0.2), 0.0).r * 0.34
			+ textureLod(drifting, vec2(x * 1.10, fell * 1.05), 0.0).r * 0.22;
	float across = 1.0 - pow(abs(UV.x), 2.2);
	float whole = smoothstep(9.0, 0.0, d) * (1.0 - 0.4 * layer);
	float a = across * mix(0.62, 1.10, whole) + (n - 0.5) * mix(2.3, 1.1, whole) - 0.14 * layer - 0.08;
	a = smoothstep(0.24, 0.80, a) * (layer < 0.5 ? 1.0 : 0.6);
	a *= mix(1.0, 0.6, smoothstep(2.5, 0.0, c0.a * 40.0));
	a = floor(a * 6.0 + 0.5) / 6.0;
	if (a < 0.05) {
		discard;
	}
	float free = sun_free(at + NORMAL * 1.0, c0.a * 40.0);
	vec3 look = normalize(at - eye);
	float body = clamp(n * 1.5 - 0.25, 0.0, 1.0);
	vec3 col = sky_up * mix(0.42, 1.02, body) + sun_light * free * (0.08 + 0.50 * body + 0.4 * pow(max(dot(look, sun_to), 0.0), 4.0));
	ALBEDO = through_air(min(col, vec3(0.94)), at, eye);
	ALPHA = a * 0.94;
}
