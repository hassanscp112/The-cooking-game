// Dough that hands have rolled: a ball, a boat, a rope, and the same rope wound round a stick and baked over a fire. Always the same net:
// VERTEX.x how far along (0..1), VERTEX.y how far round (0..1). Where a point goes is worked out here, so nothing has to be made anew while hands
// work on it. shaped_dough.gd knows the same sums.
// Lying it runs along X, its underside at 0. On a stick (the stick's tip looks to its -Z) it is a spiral. Lying in an oven it bakes, see crust_look.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx, cull_disabled;
#include "res://dough/dough.gdshaderinc"
#include "res://cooking/browning.gdshaderinc"
uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_enable;
#define DOUGH_PAINT paint
#include "res://dough/crust_look.gdshaderinc"

uniform vec3 crook = vec3(0.0);          // nobody rolls it quite straight: how much, and two numbers of its own

uniform vec2 held = vec2(0.0);           // where along it a hand has it, and how far it hangs down on both sides, 0..1
uniform vec3 down = vec3(0.0, -1.0, 0.0);

uniform mat4 stick = mat4(1.0);          // the stick, seen from this dough
uniform mat4 back = mat4(1.0);           // and this dough, seen from the stick
uniform float wound = 0.0;               // so many metres of it are on the stick
uniform vec4 coil = vec4(-0.5, 0.024, 0.0076, 1.0);      // where it begins on the stick, how far on it is after one turn, how thick the stick is (half), which way round
uniform vec2 begins = vec2(0.0, 1.0);    // how far round the stick it begins, and at which of its ends: 1 that at +X
uniform float swell = 1.0;               // baked it is thicker

uniform vec2 span = vec2(-0.55, -0.45);  // from where to where on the stick `crusts` go: 8 places round it, 5 along it
uniform float done = 0.0;                // 0 dough .. 1 bread
uniform float gone = -9.0;               // eaten from the tip on, up to here on the stick

uniform float wet = 0.0;
uniform float aimed = 0.0;

varying float brown;
varying float on_stick;                  // where it is along the stick
varying float outside;                   // on the stick: 1 its outer side .. 0 between two turns
varying vec3 own;                        // where it is in the dough as it lies there straight
varying vec3 own_way;

// its middle, and which way its upper side looks
void lying(float s, float f, out vec3 c, out vec3 up) {
	float bend = crook.x * (sin(s * 19.0 + crook.y) + 0.6 * sin(s * 41.0 + crook.z)) * smoothstep(0.10, 0.25, long_);
	c = vec3(s, half_.y * swell * (f + 2.0 * low * (1.0 - f)), bend);
	up = vec3(0.0, 1.0, 0.0);
	if (held.y > 0.0) {
		float d = s - held.x;
		const float r = 0.030;
		float most = 1.50 * held.y;
		float a = min(abs(d) / r, most);
		float rest = max(abs(d) - a * r, 0.0);
		vec2 p = vec2(r * sin(a) + rest * cos(a), -r * (1.0 - cos(a)) - rest * sin(a));
		vec3 x = normalize(vec3(1.0, 0.0, 0.0) - down * down.x + vec3(0.0, 0.0, 1e-5));
		c = mix(c, vec3(held.x, half_.y, 0.0) + x * sign(d) * p.x - down * p.y, min(held.y * 4.0, 1.0));
		up = x * sign(d) * sin(a) - down * cos(a);
	}
}

void round_it(float q, float f, out vec3 c, out vec3 up) {
	float r = coil.z + half_.y * swell * f * 0.94;
	float full = coil.z + half_.y;
	float k = sqrt(full * full + coil.y * coil.y / 39.478);
	float a = begins.x + coil.w * q / k;
	vec3 out_ = vec3(cos(a), sin(a), 0.0);
	float z = coil.x + coil.y * q / (k * 6.28319) * mix(1.0, swell, 0.25);
	c = (stick * vec4(out_ * r + vec3(0.0, 0.0, z), 1.0)).xyz;
	up = (stick * vec4(-out_, 0.0)).xyz;
}

void middle(float s, out vec3 c, out vec3 up) {
	float f = shape(s);
	lying(s, f, c, up);
	if (wound > 0.0) {
		float q = begins.y > 0.0 ? long_ * 0.5 - s : s + long_ * 0.5;
		float w = 1.0 - smoothstep(wound - 0.010, wound + 0.012, q);
		if (w > 0.0) {
			vec3 c2;
			vec3 up2;
			round_it(q, f, c2, up2);
			c = mix(c, c2, w);
			up = normalize(mix(up, up2, w) + vec3(0.0, 0.0, 1e-5));
		}
	}
}

void vertex() {
	float s = (VERTEX.x - 0.5) * long_;
	float t = abs(VERTEX.x * 2.0 - 1.0);
	{                                                        // more rings where it gets thin at its ends
		const float mid = 0.70;
		float c0 = min(cap / (long_ * 0.5), 0.88);
		float u = t < mid ? t / mid * (1.0 - c0) : 1.0 - c0 + c0 * sin((t - mid) / (1.0 - mid) * 1.5708);
		s = sign(VERTEX.x - 0.5) * u * long_ * 0.5;
	}
	float a = VERTEX.y * 6.28319;
	vec3 c;
	vec3 up;
	middle(s, c, up);
	vec3 a_;
	vec3 b_;
	vec3 u_;
	middle(s - 0.002, a_, u_);
	middle(s + 0.002, b_, u_);
	vec3 along = normalize(b_ - a_ + vec3(1e-7, 0.0, 0.0));
	vec3 side = normalize(cross(along, up));
	up = cross(side, along);
	float f = shape(s);
	float w = half_.x * swell * f;
	float h = 2.0 * half_.y * swell * f;
	float low_ = wound > 0.0 ? 0.5 : low;
	float sn = sin(a);
	float cs = cos(a);
	float y = up_at(sn, cs, low_);
	vec3 p = c + side * cs * w + up * (y - 0.5) * h;
	vec2 out_ = way_at(sn, cs, low_);
	float slope = (shape(s - 0.002) - shape(s + 0.002)) / 0.004 * dot(vec2(cs * half_.x, (y - low_) * 2.0 * half_.y), out_);
	slope = f < 0.02 ? 1e4 * sign(s) : clamp(slope, -3.0, 3.0);
	vec3 n = normalize(side * out_.x + up * out_.y + along * slope);
	own = vec3(s, 2.0 * half_.y * (f * y + low * (1.0 - f)), cs * half_.x * f);
	own_way = normalize(vec3(slope, out_.y, out_.x));
	VERTEX = p;
	NORMAL = n;
	float around = abs(fract((a + rolled) / 6.28319) * 2.0 - 1.0);       // there and back again, so that it has no seam
	UV = vec2(s, around * 3.14159 * (half_.x + half_.y) * 0.5) / 0.24 + vec2(0.31, 0.17);
	brown = 0.0;
	outside = 1.0;
	on_stick = -9.0;
	if (wound > 0.0 && span.y > span.x) {
		vec3 q = (back * vec4(p, 1.0)).xyz;
		on_stick = q.z;
		vec2 o = normalize(q.xy + 1e-6);
		outside = clamp(dot((back * vec4(n, 0.0)).xyz, vec3(o, 0.0)), -1.0, 1.0);
		float i = fract(atan(o.y, o.x) / 6.28319 + 1.0) * 8.0;
		float j = clamp((q.z - span.x) / (span.y - span.x), 0.0, 1.0) * 4.0;
		int i0 = int(i) % 8;
		int i1 = (i0 + 1) % 8;
		int j0 = min(int(j), 3);
		float l0 = mix(crusts[j0 * 8 + i0], crusts[j0 * 8 + i1], fract(i));
		float l1 = mix(crusts[j0 * 8 + 8 + i0], crusts[j0 * 8 + 8 + i1], fract(i));
		brown = mix(l0, l1, j - float(j0));
	}
}

void fragment() {
	if (on_stick > -8.0 && on_stick < gone + 0.003 * sin(UV.y * 90.0) + 0.002 * sin(UV.x * 160.0)) {
		discard;
	}
	if (wound <= 0.0) {
		vec3 n = normalize(own_way);
		float shine;
		ALBEDO = bread_skin(own, n, shine, wet);
		EMISSION = ALBEDO * vec3(1.0, 0.88, 0.70) * 0.11 * aimed;
		SPECULAR = shine;
		ROUGHNESS = mix(mix(0.55, 0.20, wet), 0.50, baked);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(n - normalize(own_way), 0.0)).xyz);
		ALBEDO *= rounded((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	} else {
		vec4 p = texture(paint, UV);
		vec4 p2 = texture(paint, UV.yx * 2.3 + 0.2);
		const float w = 3.0 / 256.0;
		float lx = texture(paint, UV + vec2(w, 0.0)).a - texture(paint, UV - vec2(w, 0.0)).a;
		float ly = texture(paint, UV + vec2(0.0, w)).a - texture(paint, UV - vec2(0.0, w)).a;
		float grain = clamp(0.5 + (p.a - 0.5) * 0.9 + (p2.a - 0.5) * 0.9, 0.0, 1.0);
		vec3 raw = dough_skin(p, kneaded, flour, 0.7);
		vec3 crust = vec3(0.70, 0.555, 0.345) * (0.80 + 0.36 * grain);
		vec3 c = mix(raw, crust, smoothstep(0.05, 0.9, done));
		if (speck_0.a > 0.0) {
			c = mix(c, speck_0.rgb * 0.85, bits(UV, speck_0.a, 0.0, coarse_0) * 0.9);
		}
		if (speck_1.a > 0.0) {
			c = mix(c, speck_1.rgb * 0.85, bits(UV, speck_1.a, 17.3, coarse_1) * 0.9);
		}
		float b = brown * mix(0.30, 1.06, smoothstep(-0.1, 0.75, outside));           // where two turns touch it stays pale
		c = browned(c, b * (0.82 + 0.36 * p2.a), grain);
		c = mix(c, vec3(dot(c, vec3(0.36, 0.52, 0.12))) * vec3(1.14, 0.97, 0.70), 0.30 * smoothstep(0.03, 0.20, b) * (1.0 - smoothstep(0.40, 0.75, b)));
		c *= mix(1.0, mix(0.62, 1.0, smoothstep(-0.35, 0.45, outside)), step(-8.0, on_stick));      // and dark in between
		c *= 1.0 - 0.16 * wet;
		if (!FRONT_FACING) {                                     // only where it is bitten off one sees its inside
			c = mix(vec3(0.62, 0.50, 0.33), vec3(0.74, 0.63, 0.44), done) * (0.72 + 0.45 * p2.a);
		}
		ALBEDO = c;
		EMISSION = c * vec3(1.0, 0.88, 0.70) * 0.11 * aimed;
		ROUGHNESS = mix(mix(0.55, 0.20, wet), 0.50, done);
		SPECULAR = mix(0.12 + 0.18 * kneaded + 0.35 * wet, 0.16 + 0.22 * glaze(b, 0.0), done);
		vec3 bump = (VIEW_MATRIX * MODEL_MATRIX * vec4(lx, 0.0, ly, 0.0)).xyz;
		NORMAL = normalize(NORMAL - bump * (0.20 + 1.2 * (1.0 - kneaded) + 0.5 * done));
		ALBEDO *= rounded((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	}
	if (burns > 0.0) {
		vec3 at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 face = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		EMISSION += ALBEDO * oven_glow(at, face, TIME) + vec3(1.0, 0.66, 0.34) * oven_glint(at, face, CAMERA_POSITION_WORLD) * SPECULAR * 0.6;
		ALBEDO = by_the_fire(ALBEDO);
	}
}
