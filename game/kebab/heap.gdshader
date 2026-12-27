// A heap of minced meat, or of any filling: see mound.gd. What it is made of may differ from place to place, and how fine it is chopped too.
// The hands that press into it, and the edge that is laid over, are done in here; so it gives way at every frame and costs nothing.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled;

#include "mince.gdshaderinc"
uniform sampler2D relief : filter_linear, repeat_enable;       // how high its strands lie, for the light
uniform vec3 warmth = vec3(0.40, 0.205, 0.085);
uniform float wet = 0.0;
uniform vec2 ball = vec2(0.0);           // the ground is the inside of a ball: how high its middle is, how big it is
uniform float grow = 1.0;                // 0 as it was .. 1 as it is
uniform float swap = 1.0;                // 0 its picture is the stretched one .. 1 the new one
uniform vec4 touch[4];                   // the underside of a hand: its place, how wide it is
uniform float deep[4];                   // how far that is in the meat. Less than nothing: the meat hangs on it
uniform vec4 bend = vec4(0.0);           // an edge is being laid over: which way it lies, where the fold is, 1
uniform float bend_high = 0.03;

varying vec4 what_;
varying vec2 more_;                      // how fine it is chopped, the seam of a fold

float ground(vec2 p) {
	return ball.y > 0.0 ? ball.x - sqrt(max(0.0, ball.y * ball.y - dot(p, p))) : 0.0;
}

vec3 give(vec3 p) {
	if (bend.w > 0.0) {
		float s = dot(p.xz, bend.xy);
		float a = s - bend.z;
		if (a > 0.0) {
			float y = p.y - ground(p.xz);
			float turn = 1.5708 * bend_high;
			float to;
			float up;
			if (a < turn) {
				float t = 3.14159 * a / turn;
				float r = max(bend_high + 0.003 - y, 0.002);
				to = sin(t) * r;
				up = bend_high + 0.003 - cos(t) * r;
			} else {
				to = turn - a;
				up = 2.0 * bend_high + 0.006 - y;
			}
			p.xz += bend.xy * (to - a);
			p.y = ground(p.xz) + up;
		}
	}
	float own = clamp((p.y - ground(p.xz)) * 80.0, 0.0, 1.0);    // what lies on the wood stays there
	float low = 1.0;
	for (int i = 0; i < 4; i++) {
		if (deep[i] == 0.0) continue;
		vec2 d = p.xz - touch[i].xz;
		float l = length(d);
		float x = l / touch[i].w;
		if (deep[i] > 0.0) {
			float k = min(deep[i], 0.045);
			float b = (x - 1.30) / 0.42;
			p.y += own * k * 0.72 * exp(-b * b);
			float o = (x - 1.0) / 0.55;
			p.xz += d / max(l, 0.001) * k * 0.38 * exp(-o * o) * (0.35 + 0.65 * own);
		} else {
			p.y += own * -deep[i] * exp(-x * x * 5.0);
		}
	}
	for (int i = 0; i < 4; i++) {
		if (deep[i] > 0.0) {
			vec2 d = p.xz - touch[i].xz;
			float x = length(d) / touch[i].w;
			if (x < 1.15) p.y = min(p.y, touch[i].y + 0.012 * x * x * x * x);
		}
	}
	return p;
}

void vertex() {
	what_ = COLOR;
	more_ = CUSTOM1.xy;
	vec3 p = mix(CUSTOM0.xyz, VERTEX, grow);
	vec3 n = NORMAL;
	vec3 t = normalize(cross(n, abs(n.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec3 b = cross(n, t);
	VERTEX = give(p);
	vec3 m = cross(give(p + t * 0.004) - VERTEX, give(p + b * 0.004) - VERTEX);
	NORMAL = dot(m, m) > 1e-14 ? normalize(m) : n;
}

void fragment() {
	vec3 raw;
	vec3 done;
	float high;
	vec2 at = UV2;
	if (swap < 1.0 && textureLod(grains, UV2 * 0.5 + 0.2, 0.0).g > swap) at = UV;      // strand by strand
	mince_of(what_, at, 0.0, raw, done, high);
	float seam = more_.y * (1.0 - swap);
	seam = seam * (1.0 - more_.y) * 4.0;
	ALBEDO = raw * mix(1.0, 0.45, clamp(seam, 0.0, 1.0));
	const float e = 1.0 / 128.0;
	float hx = textureLod(relief, at + vec2(e, 0.0), 0.0).r - textureLod(relief, at - vec2(e, 0.0), 0.0).r;
	float hy = textureLod(relief, at + vec2(0.0, e), 0.0).r - textureLod(relief, at - vec2(0.0, e), 0.0).r;
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(n - (VIEW_MATRIX * MODEL_MATRIX * vec4(hx, 0.0, hy, 0.0)).xyz * mix(0.75, 0.40, worked));
	float shine = max(mix(0.18, 0.42, worked), wet);              // kneaded meat is sticky: it glistens strand by strand, it is no jelly
	SPECULAR = 0.60 * shine * smoothstep(0.40, 0.90, high);
	ROUGHNESS = mix(0.52, 0.40, shine);
	IRRADIANCE = vec4(warmth, 1.0);
}
