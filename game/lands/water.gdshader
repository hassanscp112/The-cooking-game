// Still or running water of open land, or the ice on it. What stands behind it is in the mirror (lands/glass.gd); where nobody takes a mirror, the sky's colours.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "light.gdshaderinc"
#include "stuff.gdshaderinc"
uniform sampler2D mirror : filter_linear, repeat_disable, hint_default_black;
uniform mat4 into;
uniform float mirrored = 0.0;
uniform vec3 top = vec3(0.3);
uniform vec3 deep = vec3(0.02, 0.07, 0.08);                  // looking straight down where it is deep
uniform vec3 shoal = vec3(0.16, 0.24, 0.20);                 // and where it is shallow
uniform float ice = 0.0;
uniform float waves = 0.02;
uniform vec2 runs = vec2(0.0);                               // metres a second
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform float bed = 12.0;                                    // the tile of its ground
uniform vec3 bed_tint = vec3(1.0);
uniform sampler2D faces : filter_linear, repeat_disable, hint_default_white;      // how much sky each spot sees (b), over the near ground
varying vec3 at;
varying vec4 c0;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	c0 = COLOR;                                              // how deep it is (r), foam (g), snow on the ice (b)
}

vec2 seed(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy) * 0.86 + 0.07;
}

vec3 net(vec2 p) {                                           // a torn sheet: how far to where two pieces meet (x), and which piece this is (y, z)
	vec2 i = floor(p);
	vec2 f = fract(p);
	float a = 9.0;
	float b = 9.0;
	vec2 qa;
	vec2 qb;
	vec2 mine;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 q = o + seed(i + o) - f;
			float d = dot(q, q);
			if (d < a) {
				b = a;
				qb = qa;
				a = d;
				qa = q;
				mine = i + o;
			} else if (d < b) {
				b = d;
				qb = q;
			}
		}
	}
	return vec3(2.0 * dot(0.5 * (qa + qb), normalize(qb - qa)), seed(mine + 17.0) * 60.0);
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 face = vec3(0.0, 1.0, 0.0);
	vec2 q = at.xz - runs * TIME;
	vec3 a = texture(grit, q * 0.11 + TIME * 0.004).rgb;
	vec3 b = texture(grit, q * 0.043 - TIME * 0.003).rgb;
	vec2 push = (vec2(a.r, b.g) - vec2(a.g, b.r)) * 1.0 + (vec2(a.b, b.b) - 0.25) * 0.6;
	float rough = mix(1.0, 0.12, ice);
	face = normalize(vec3(push.x * waves * 8.0 * rough, 1.0, push.y * waves * 8.0 * rough));
	vec3 back = reflect(look, face);
	back.y = abs(back.y);
	vec3 shine = mix(air + air_glow * pow(max(dot(back, sun_to), 0.0), 4.0), top, smoothstep(0.0, 0.6, back.y));
	shine *= under_leaves(leafy(at, 0.0));
	if (mirrored > 0.0) {
		vec4 m = into * vec4(at, 1.0);
		vec2 uv = vec2(m.x, -m.y) / m.w * 0.5 + 0.5;
		uv += push * waves * rough * vec2(1.0, 2.2) / (1.0 + far * 0.01);
		shine = mix(shine, texture(mirror, clamp(uv, 0.002, 0.998)).rgb, mirrored);
	}
	float free = sun_free(at, 0.0);
	float graze = pow(1.0 - clamp(-look.y, 0.0, 1.0), 5.0);
	float much = mix(mix(0.05, 0.02, ice), 1.0, graze) * mix(0.92, 0.80, ice);
	vec2 here = in_near(at.xz);
	float open = max(abs(here.x - 0.5), abs(here.y - 0.5)) < 0.495 ? texture(faces, here).b : 1.0;
	float sky = leafy(at, 0.0);
	vec3 light = from_sky(vec3(0.0, 1.0, 0.0)) * under_leaves(sky) * mix(0.25, 1.0, open) + from_sun(vec3(0.0, 1.0, 0.0), free) * open + from_fire(at, vec3(0.0, 1.0, 0.0));
	vec3 ground_ = stuff(bed, at.xz, far, max(-look.y, 0.1)) * bed_tint;
	vec3 body = mix(mix(ground_, shoal, smoothstep(0.0, 0.35, c0.r)), deep, smoothstep(0.15, 1.0, c0.r));
	if (ice > 0.0) {
		vec2 p = at.xz + (vec2(textureLod(drifting, at.xz * 0.012, 0.0).r, textureLod(drifting, at.zx * 0.012 + 0.4, 0.0).r) - 0.5) * 9.0 + (vec2(textureLod(grit, at.xz * 0.30, 0.0).r, textureLod(grit, at.zx * 0.30, 0.0).g) - 0.25) * 0.16;
		float near = smoothstep(140.0, 30.0, far);
		float mid = smoothstep(230.0, 80.0, far);
		float some = smoothstep(0.40, 0.58, textureLod(drifting, at.xz * 0.0065 + 0.2, 0.0).r);      // not every seam opened as wide
		float w = 0.012 + far * 0.0011;
		// every piece of a wide net has a finer net of its own: a small crack ends at a big one and never runs across it
		vec3 big = net(p * 0.0155);
		float lines = (0.25 + 0.55 * some) * smoothstep(w * 0.30, 0.0, big.x);     // each finer net ends where its lines would be thinner than a dot
		if (mid > 0.0) {
			vec3 less = net(p * 0.060 + big.yz);
			lines = max(lines, (1.0 - 0.55 * some) * smoothstep(w * 0.7, 0.0, less.x) * mid);
			if (near > 0.0) {
				vec3 small = net(p * 0.19 + less.yz);
				lines = max(lines, 0.75 * smoothstep(w * 1.7, 0.0, small.x) * near);
				vec2 under = p - look.xz / max(-look.y, 0.12) * 0.5;   // the same crack goes down into the ice as a pale wall
				lines += (0.42 * smoothstep(0.05 + w, 0.0, net(under * 0.060 + big.yz).x) + 0.25 * smoothstep(0.10 + w * 2.0, 0.0, net(under * 0.19 + less.yz).x)) * near;
				if (far < 40.0) {
					lines += 0.40 * smoothstep(w * 4.0, 0.0, net(p * 0.61 + small.yz).x) * smoothstep(40.0, 10.0, far);
				}
			}
		}
		float bubbles = step(0.80, rnd(floor(p * 14.0))) * step(0.55, textureLod(grit, p * 0.05, 1.0).r * 2.2) * smoothstep(16.0, 5.0, far);
		body = mix(body, vec3(0.62, 0.80, 0.82), clamp(lines, 0.0, 0.85));
		body = mix(body, vec3(0.45, 0.62, 0.64), bubbles * 0.5);
		much *= 1.0 - 0.5 * clamp(lines, 0.0, 1.0);
	}
	vec3 col = mix(body * light, shine, much);
	float s = pow(max(dot(back, sun_to), 0.0), mix(180.0, 500.0, ice));
	col += sun_light * s * free * 1.2;
	if (c0.g > 0.01) {
		vec3 f = texture(grit, q * 0.35).rgb;
		float foam = step(1.0 - c0.g, f.g * 1.5 + 0.25 * f.r);
		col = mix(col, light * 0.62, foam * 0.85);
	}
	if (c0.b > 0.01 && ice > 0.0) {                                       // snow the wind has left on the ice
		vec2 blown = vec2(dot(at.xz, vec2(0.86, -0.5)) * 0.32, dot(at.xz, vec2(0.5, 0.86)));      // long tongues along the wind
		float n = texture(drifting, blown * 0.0042 + 0.6).r * 0.36 + texture(drifting, blown * 0.0125).r * 0.36 + mix(0.5, texture(drifting, blown * 0.057 + 0.3).r, smoothstep(330.0, 90.0, far)) * 0.28;
		vec3 snow = stuff(1.0, at.xz, far, max(-look.y, 0.1));
		col = mix(col, snow * light, smoothstep(-0.015, 0.015, c0.b + 0.08 - n + (texture(grit, at.xz * 0.45).g - 0.22) * 0.16 * smoothstep(120.0, 30.0, far)));
	}
	if (ice > 0.0 && blows.z > 0.0 && far < 170.0) {
		col = mix(col, vec3(0.92, 0.95, 1.0) * light, blown(at, far) * 0.75 * open);
	}
	ALBEDO = through_leaves(col, at, eye, sky);
}
