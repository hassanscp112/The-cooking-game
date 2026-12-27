// A slice of cheese that gets hot: it goes soft, its corners sink over the edge of what it lies on, hang down, grow into drops and at last
// run out over the iron. The same flat net for every slice: the picture card bends it. Zero is under its middle, y up.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
#include "res://cooking/browning.gdshaderinc"
#include "bite.gdshaderinc"
uniform sampler2D paint : source_color, filter_nearest, repeat_enable;
uniform vec2 half_ = vec2(0.045);        // half its size
uniform float thick = 0.006;
uniform float melt = 0.0;                // 0 cold .. 1 it hangs down in drops
uniform float reach = 0.055;             // so far what it lies on carries it
uniform vec2 off = vec2(0.0);            // and where the middle of that is
uniform float drop = 0.012;              // so far under it there is the bun, the iron or the table
uniform float wraps = 0.0;                // so thick another slice is that lies in between
uniform float rag = 0.0;                 // the patty under it: its edge goes in and out as in patty.gdshaderinc, without the smallest waves
uniform float rag_seed = 0.0;
uniform vec4 rag_way = vec4(1.0, 0.0, 0.0, 1.0);
uniform float seed = 0.0;
uniform float brown = 0.0;               // where it touches the iron
uniform vec3 warmth = vec3(0.50, 0.30, 0.14);
const float FLAT = 0.3;                  // as in melt.gd
const float EDGE = 0.0015;
varying float hang;                      // metres past the edge
varying vec2 q_;
varying vec3 place_;                     // on the flat slice, and whether it is its top

float wild(float a) {
	return 0.5 + 0.5 * (0.45 * sin(a * 5.0 + seed) + 0.35 * sin(a * 9.0 - seed * 2.1) + 0.20 * sin(a * 14.0 + seed * 0.7));
}

float speck(vec2 q) {
	return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453);
}

float cloud(vec2 q) {
	vec2 i = floor(q);
	vec2 u = fract(q);
	u = u * u * (3.0 - 2.0 * u);
	return mix(mix(speck(i), speck(i + vec2(1.0, 0.0)), u.x), mix(speck(i + vec2(0.0, 1.0)), speck(i + vec2(1.0, 1.0)), u.x), u.y);
}

// How far what it lies on reaches that way
float edge_at(vec2 way) {
	vec2 w = way.x * rag_way.xy + way.y * rag_way.zw;
	float a = atan(w.y, w.x);
	return reach * (1.0 + rag * 0.085 * (0.34 * sin(a * 2.0 + rag_seed) + 0.40 * sin(a * 3.0 + rag_seed * 1.7) + 0.36 * sin(a * 5.0 - rag_seed * 2.3))) - EDGE;
}

// Little hills on top of it, once it is soft
float hills(vec2 p) {
	p = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * p + 0.009 * vec2(sin(p.y * 71.0 + seed), sin(p.x * 59.0 - seed * 1.7));
	return 0.00042 * (sin(p.x * 121.0 + seed) + 0.75 * sin(p.x * 74.0 - p.y * 139.0 + seed * 2.0) + 0.40 * sin(p.x * 97.0 + p.y * 223.0));
}

// How thick it is so far past the edge, in metres
float fat(float s, float soft) {
	return thick * mix(1.0, 0.62, soft) * (1.0 + 0.45 * soft * smoothstep(0.004, 0.020, s));
}

// q: a place on the edge of a square from -1 to 1. Gives back where that is on the slice, metres; its corners get round
vec2 end_at(vec2 q, float soft) {
	float n = mix(40.0, 5.5, soft);
	vec2 a = abs(q);
	return q / pow(max(pow(a.x, n) + pow(a.y, n), 1.0), 1.0 / n) * (half_ * (1.0 + 0.33 * soft) - 0.5 * fat(0.0, soft));
}

// p: a place on the flat slice. Gives back where that is on its underside now, w: how far past the edge. up: straight out of it.
// Past the edge it goes round the edge, straight down, and round again on to what is under it, each on a curve wider than the slice is thick:
// a tighter one, and its outside would fold over itself
vec4 sheet(vec2 p, float soft, out vec3 up) {
	vec2 d = p - off;
	float r = max(length(d), 0.0001);
	vec2 way = d / r;
	float edge = edge_at(way);
	float s = max(r - edge, 0.0);
	float w = wild(atan(way.y, way.x));
	float more = smoothstep(0.45, 1.0, melt) * (0.6 + 1.9 * w * w) * s * s / (s + 0.009);
	s += 0.014 * (1.0 - exp(-more / 0.014));                                     // drops grow longer, most of all at their ends
	float over = mix(0.030, 0.0095, smoothstep(0.0, 0.5, melt)) + wraps;         // how wide the first curve is
	float in_ = max(1.45 * fat(1.0, soft) + 0.001 - wraps, fat(1.0, soft) + 0.0005);                                   // and the second
	float steep = 0.10 + 1.42 * smoothstep(0.0, 0.42, melt);
	steep = min(steep, acos(clamp(1.0 - drop / (over + in_), -0.05, 1.0)));      // there is not always room to go straight down
	float fall = max(0.0, drop - (over + in_) * (1.0 - cos(steep))) / max(sin(steep), 0.05);
	float s1 = min(s, over * steep);
	float s2 = clamp(s - over * steep, 0.0, fall);
	float s3 = clamp(s - over * steep - fall, 0.0, in_ * steep);
	float s4 = max(0.0, s - over * steep - fall - in_ * steep);
	float t1 = s1 / over;
	float t3 = steep - s3 / in_;
	float out_ = over * sin(t1) + s2 * cos(steep) + in_ * (sin(steep) - sin(t3)) + s4;
	float down = over * (1.0 - cos(t1)) + s2 * sin(steep) + in_ * (cos(t3) - cos(steep));
	float t = s3 > 0.0 ? t3 : t1;
	up = vec3(way.x * sin(t), cos(t), way.y * sin(t));
	vec2 at = off + way * (min(r, edge) + out_);
	float flat_ = soft * (1.0 - smoothstep(0.0, 0.004, s));
	if (flat_ > 0.0) {
		down -= flat_ * hills(p);
	}
	return vec4(at.x, -down, at.y, s);
}

void vertex() {
	vec2 q = UV * 2.0 - 1.0;
	float soft = smoothstep(0.05, 0.8, melt);
	// along its ray: first to where the slice leaves what it lies on, then to its edge
	vec2 to = end_at(q, soft);
	vec2 from = clamp(off, -half_ * 0.88, half_ * 0.88);
	vec2 ray = to - from;
	vec2 c0 = from - off;
	float edge = edge_at(normalize(to - off + vec2(0.00001)));
	float cc = dot(c0, c0) - edge * edge;
	float rr = max(dot(ray, ray), 1e-8);
	float rb = dot(c0, ray);
	float leaves = cc >= 0.0 ? 0.0 : min(1.0, (sqrt(max(rb * rb - rr * cc, 0.0)) - rb) / rr);
	float k = UV2.x < FLAT ? leaves * UV2.x / FLAT : mix(leaves, 1.0, (UV2.x - FLAT) / (1.0 - FLAT));
	vec2 place = from + ray * k;
	vec3 up;
	vec4 p = sheet(place, soft, up);
	hang = p.w;
	float h = 0.5 * fat(p.w, soft);
	// round its edge: square while it is cold, a half circle when it is soft
	float turn = UV2.y * 3.14159265;
	float e = mix(0.22, 1.0, soft);
	float c = cos(turn);
	float s = max(sin(turn), 0.0);
	vec3 at = p.xyz + up * (h * (1.0 + sign(c) * pow(abs(c), e)) + 0.0004);
	vec3 n = up * sign(c);
	if (UV2.y > 0.01 && UV2.y < 0.99) {
		vec2 lead = normalize(sign(q) * step(vec2(0.999), abs(q)));
		vec2 along = vec2(-lead.y, lead.x) * 0.04;
		vec3 no;
		vec3 rim = sheet(end_at(clamp(q + along, -1.0, 1.0), soft), soft, no).xyz - sheet(end_at(clamp(q - along, -1.0, 1.0), soft), soft, no).xyz;
		vec3 outw = normalize(cross(rim, up));
		outw *= sign(dot(outw, p.xyz - sheet(to - ray * 0.05, soft, no).xyz));
		at += outw * h * pow(s, e);
		n = normalize(up * sign(c) * pow(abs(c), 2.0 - e) + outw * pow(s, 2.0 - e));
	}
	bite(at, n);
	VERTEX = at;
	NORMAL = n;
	place_ = vec3(place, 1.0 - UV2.y);
	q_ = place / max(half_.x, half_.y) * 0.8;
}

void fragment() {
	vec3 raw = textureLod(paint, q_ * 0.20 + vec2(0.25 + seed * 0.08, 0.25), 0.0).rgb;
	float soft = smoothstep(0.05, 0.6, melt);
	vec2 m = place_.xy * 95.0 + seed * 3.0;
	float cloudy = cloud(m) * 0.6 + cloud(m * 2.7) * 0.4;                                // it runs thick in one place and thin in the next
	float over = smoothstep(-0.004, 0.003, hang) * (1.0 - smoothstep(0.003, 0.016, hang));      // thinnest where it bends over the edge: the meat looks through
	float thin = clamp(1.25 * (0.52 - cloudy) + 0.55 * over, 0.0, 1.0) * soft * soft;
	float rim = 1.0 - smoothstep(0.72, 1.0, place_.z);                                   // its own edge has dried
	vec3 c = mix(raw, vec3(0.690, 0.485, 0.155) * (0.80 + 0.36 * cloudy + 0.12 * raw.g), soft * 0.85);
	c = mix(c, vec3(0.500, 0.275, 0.060), thin * 0.62);
	c = mix(c, vec3(0.700, 0.510, 0.205), soft * 0.55 * smoothstep(0.010, 0.022, hang));      // the drops are fat and pale again
	c *= mix(vec3(1.0), vec3(0.80, 0.70, 0.56), rim * mix(0.35, 0.80, soft));
	float blister = smoothstep(0.80, 1.0, cloud(m * 2.2 + 17.0)) * smoothstep(0.55, 1.0, melt) * (1.0 - smoothstep(0.0, 0.008, hang));
	float b = brown * smoothstep(drop * 0.8, drop + 0.004, hang);
	c = mix(c, vec3(0.400, 0.210, 0.055), blister * 0.50);
	c = browned(c, b, raw.r);
	ALBEDO = c;
	float oil = smoothstep(0.62, 0.78, cloud(m * 3.3 - 9.0)) * soft;                       // fat stands on it in small pools, only those shine
	SPECULAR = mix(0.15, 0.24, soft) + 0.42 * oil;
	ROUGHNESS = mix(mix(0.72, 0.46, soft), 0.24, oil);
	NORMAL = normalize(NORMAL);
	float lies = smoothstep(0.02, 0.7, melt) * (1.0 - smoothstep(0.0, 0.006, hang)) * smoothstep(0.75, 1.0, place_.z);
	if (lies > 0.0) {                                                           // the little hills, for every pixel: its corners are far apart
		float h = hills(place_.xy);
		vec2 up = vec2(hills(place_.xy + vec2(0.001, 0.0)) - h, hills(place_.xy + vec2(0.0, 0.001)) - h) * 1000.0 * lies;
		mat3 on = mat3(VIEW_MATRIX * MODEL_MATRIX);
		NORMAL = normalize(NORMAL - normalize(on[0]) * up.x - normalize(on[2]) * up.y);
	}
	IRRADIANCE = vec4(warmth, 1.0);
}
