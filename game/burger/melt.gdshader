// A slice of cheese that gets hot: it goes soft, its corners sink over the edge of what it lies on, hang down, grow into drops and at last
// run out over the iron. The same flat net for every slice: the picture card bends it. Zero is under its middle, y up.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled;
#include "res://cooking/browning.gdshaderinc"
uniform sampler2D paint : source_color, filter_nearest, repeat_enable;
uniform vec2 half_ = vec2(0.045);        // half its size
uniform float thick = 0.006;
uniform float melt = 0.0;                // 0 cold .. 1 it hangs down in drops
uniform float reach = 0.055;             // so far what it lies on carries it
uniform vec2 off = vec2(0.0);            // and where the middle of that is
uniform float drop = 0.012;              // so far under it there is the bun, the iron or the table
uniform float seed = 0.0;
uniform float brown = 0.0;               // where it touches the iron
uniform vec3 warmth = vec3(0.50, 0.30, 0.14);
varying float hang;                      // metres past the edge
varying vec2 q_;
varying float side;

float wild(float a) {
	return 0.5 + 0.5 * (0.45 * sin(a * 5.0 + seed) + 0.35 * sin(a * 9.0 - seed * 2.1) + 0.20 * sin(a * 14.0 + seed * 0.7));
}

// q: -1..1 over the slice. Gives back the place on its underside, w: how far past the edge
vec4 sheet(vec2 q, out vec3 up) {
	// soft corners once it is warm
	float soft = smoothstep(0.05, 0.8, melt);
	vec2 u = q;
	float big = max(abs(q.x), abs(q.y));
	float len = max(length(q), 0.0001);
	u = mix(q, q / len * big * (1.0 + 0.24 * pow(min(abs(q.x), abs(q.y)) / max(big, 0.0001), 2.0)), soft * 0.55);
	vec2 p = u * half_ * (1.0 + 0.10 * soft);
	vec2 d = p - off;
	float r = max(length(d), 0.0001);
	vec2 way = d / r;
	float a = atan(way.y, way.x);
	float edge = reach - 0.0015;
	float s = max(r - edge, 0.0);
	float w = wild(a);
	s *= 1.0 + smoothstep(0.45, 1.0, melt) * (0.25 + 1.5 * w * w);              // drops grow longer
	float bend = 1.5708 * smoothstep(0.0, 0.42, melt + 0.25 * min(s / 0.03, 1.0) * step(0.02, melt)) + 0.10;
	float rc = mix(0.030, 0.0048, smoothstep(0.0, 0.5, melt));
	float arc = min(s / rc, bend);
	float rest = max(0.0, s - rc * arc);
	float out_ = rc * sin(arc) + rest * cos(arc);
	float down = rc * (1.0 - cos(arc)) + rest * sin(arc);
	float over = max(0.0, down - drop);                                         // it has come down: from here it runs out flat
	down -= over;
	out_ += over * 0.9;
	float lies = smoothstep(0.0, 0.004, over);
	up = normalize(mix(vec3(way.x * sin(arc), cos(arc), way.y * sin(arc)), vec3(0.0, 1.0, 0.0), lies));
	vec2 at = off + way * (min(r, edge) + out_);
	float y = -down;
	y += soft * (1.0 - smoothstep(0.0, 0.004, s)) * 0.0011 * (sin(p.x * 170.0 + 2.1 * sin(p.y * 83.0 + seed) + seed) + 0.7 * sin(p.y * 131.0 + 1.9 * sin(p.x * 97.0 - seed)) + 0.35 * sin(p.x * 290.0 + p.y * 213.0)) * 0.55;
	return vec4(at.x, y, at.y, s);
}

void vertex() {
	vec2 q = UV * 2.0 - 1.0;
	vec3 up;
	vec4 p = sheet(q, up);
	float rim = max(abs(q.x), abs(q.y));
	hang = p.w;
	float soft = smoothstep(0.05, 0.9, melt);
	float t = thick * mix(1.0, 0.62, soft);
	t *= 1.0 + soft * 0.75 * smoothstep(0.004, 0.022, p.w);                     // a drop is thick at its end
	float round_ = mix(1.0, sqrt(max(0.0, 1.0 - pow(smoothstep(0.80, 1.0, rim), 2.0))), soft);
	VERTEX = p.xyz + up * (t * mix(0.5 - 0.5 * round_, 0.5 + 0.5 * round_, UV2.x) + 0.0004);
	vec3 a;
	vec3 b;
	vec3 e1 = sheet(q + vec2(0.03, 0.0), a).xyz - sheet(q - vec2(0.03, 0.0), a).xyz;
	vec3 e2 = sheet(q + vec2(0.0, 0.03), b).xyz - sheet(q - vec2(0.0, 0.03), b).xyz;
	vec3 n = normalize(cross(e2, e1));
	n *= sign(dot(n, up) + 0.0001);
	vec2 lead = q * step(vec2(rim - 0.001), abs(q));
	vec3 outw = normalize(e1 * lead.x + e2 * lead.y + up * 0.001);
	n = normalize(mix(n * (UV2.x * 2.0 - 1.0), outw, smoothstep(0.82, 1.0, rim) * mix(0.45, 0.75, soft)));
	NORMAL = n;
	q_ = q;
	side = UV2.x;
}

void fragment() {
	vec3 raw = textureLod(paint, q_ * 0.20 + vec2(0.3, 0.3) + seed * 0.01, 0.0).rgb;
	vec3 plain = vec3(0.82, 0.46, 0.085);
	float soft = smoothstep(0.05, 0.6, melt);
	vec3 c = mix(raw, plain * (0.90 + 0.20 * raw.g), soft * 0.8);
	c = mix(c, vec3(0.90, 0.56, 0.13), soft * 0.35 * smoothstep(0.0, 0.016, hang));      // thin where it hangs: light comes through
	float b = brown * smoothstep(drop * 0.8, drop + 0.004, hang);
	c = browned(c, b, raw.r);
	ALBEDO = c;
	SPECULAR = mix(0.18, 0.62, soft);
	ROUGHNESS = mix(0.72, 0.26, soft);
	NORMAL = normalize(NORMAL);
	IRRADIANCE = vec4(warmth, 1.0);
}
