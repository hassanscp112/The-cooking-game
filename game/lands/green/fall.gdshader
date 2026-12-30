// A waterfall hundreds of metres high: it leaves the rim as one body, is torn into rockets of water with tails, and arrives as a drifting veil.
// The mesh is only a line down the wall; each corner steps aside here so that the ribbon always faces the eye.
// UV: which side (-1, 1), metres under the rim. Corner colour: luck (r), width (g, of 40 m), layer (b, of 4), height over the ground (a, of 400 m).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "../light.gdshaderinc"
varying vec3 at;
varying vec3 out_;
varying vec4 c0;
varying float half_;

void vertex() {
	c0 = COLOR;
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	out_ = NORMAL;
	float d = UV.y;
	float layer = floor(COLOR.b * 4.0 + 0.5);
	half_ = COLOR.g * 40.0 * (0.26 + 0.16 * layer) + d * (0.018 + 0.030 * layer);
	vec3 to = (CAMERA_POSITION_WORLD - land_at) - at;
	vec3 aside = normalize(vec3(-to.z, 0.0, to.x));
	aside = normalize(mix(aside, vec3(-NORMAL.z, 0.0, NORMAL.x) * sign(dot(aside, vec3(-NORMAL.z, 0.0, NORMAL.x))), 0.35));
	at += aside * UV.x * half_;
	float s = d * 0.010;
	vec2 blow = vec2(sin(TIME * 0.31 + d * 0.013 + COLOR.r * 9.0), cos(TIME * 0.23 + d * 0.017 + COLOR.r * 5.0));
	at.xz += (vec2(-NORMAL.z, NORMAL.x) * blow.x * (1.0 + layer * 0.7) + NORMAL.xz * (blow.y + 0.6) * 0.8) * s * s * 1.5;      // the wind plays with its lower end
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float d = max(UV.y, 0.0);
	float layer = floor(c0.b * 4.0 + 0.5);
	float x = UV.x * half_;                                   // metres
	float time_ = sqrt(d + 5.0) * 0.56;                       // the further down, the faster: every piece is drawn long
	float fell = time_ - TIME * (0.92 - 0.10 * layer);
	float w = x / (1.0 + d * 0.006);
	float n = textureLod(drifting, vec2(w * 0.031 + c0.r * 7.0 + layer * 0.37, fell * 0.16), 0.0).r * 0.50
			+ textureLod(drifting, vec2(w * 0.092 + c0.r * 3.0, fell * 0.37 + layer * 0.2), 0.0).r * 0.32
			+ textureLod(drifting, vec2(w * 0.24, fell * 0.80), 0.0).r * 0.18;
	// rockets: a dense head with a long thin tail over it, each strand with its own beat
	float strand = w * 0.55 + textureLod(drifting, vec2(w * 0.02, fell * 0.05), 0.0).r * 2.0;
	float k = floor(strand);
	float own = rnd(vec2(k, 3.0 + layer));
	float beat = fract(fell * (0.55 + 0.35 * own) + own * 7.0);
	float rocket = (1.0 - smoothstep(0.86, 1.0, beat)) * beat * beat * (1.0 - pow(abs(fract(strand) * 2.0 - 1.0), 2.0));
	float across = 1.0 - pow(abs(UV.x), 1.7);
	float whole = smoothstep(95.0, 0.0, d) * (1.0 - 0.45 * layer);
	float a = across * mix(0.52, 1.12, whole) + (n - 0.5) * mix(1.75, 0.6, whole) + rocket * mix(0.50, 0.12, whole) - 0.16 * layer - 0.10;
	a = smoothstep(0.24, 0.92, a) * (layer < 0.5 ? 1.0 : 0.72);
	a *= mix(1.0, 0.55, smoothstep(0.0, 26.0, 26.0 - c0.a * 400.0));      // it goes under in its own spray
	a = floor(a * 6.0 + 0.5) / 6.0;
	if (a < 0.05) {
		discard;
	}
	float free = sun_free(at + out_ * 5.0, c0.a * 400.0);
	vec3 look = normalize(at - eye);
	float body = clamp(n * 1.1 + rocket * 0.5, 0.0, 1.0);
	vec3 col = sky_up * mix(0.66, 1.0, body) + sun_light * free * (0.20 + 0.34 * body + 0.5 * pow(max(dot(look, sun_to), 0.0), 4.0));
	ALBEDO = through_air(min(col, vec3(0.94)), at, eye);
	ALPHA = a * 0.94;
}
