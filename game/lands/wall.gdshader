// A cliff of limestone hundreds of metres high, seen from hundreds of metres away. Its triangles only know the big ribs and ledges. For every metre two pictures say
// which way the rock faces along the wall and up (r, g) and how much sky it sees (b); and, `more` layers further on, where water runs down black (r), where a slab broke
// away not long ago and the stone is still warm (g), where grass has found a ledge (b), and how light this slab is (a).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "light.gdshaderinc"
#include "stuff.gdshaderinc"
uniform float level = -1e6;
uniform sampler2DArray reliefs : filter_linear, repeat_disable;
uniform float more = 8.0;
uniform float which[3];
uniform vec3 tint[3];
uniform vec2 usual = vec2(0.42, 0.10);
uniform vec3 warm = vec3(1.06, 0.93, 0.80);
uniform vec3 wet = vec3(0.34, 0.36, 0.38);
uniform float plain = 0.0;
varying vec3 at;
varying vec3 out_;
varying flat float piece;
varying float up;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	out_ = NORMAL;
	piece = floor(COLOR.r * 255.0 + 0.5);
	up = COLOR.a * 400.0;
}

/// the mountains' shade creeps up a wall with a soft edge: looked up a few metres before the wall, at four places along it
float wall_free(vec3 p, vec3 o, vec3 along_, float over) {
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 q = p.xz + o.xz * (16.0 + 5.0 * float(i % 2)) + along_.xz * (float(i) - 1.5) * 13.0;
		vec2 near = q / NEAR_WIDE + 0.5;
		vec2 off = abs(near - 0.5);
		float r;
		if (max(off.x, off.y) < 0.495) {
			r = dot(textureLod(shade_near_a, near, 0.0), hours_a) + dot(textureLod(shade_near_b, near, 0.0), hours_b);
		} else {
			vec2 far = in_far(q);
			r = dot(textureLod(shade_far_a, far, 0.0), hours_a) + dot(textureLod(shade_far_b, far, 0.0), hours_b);
		}
		s += r * r * SHADE_MOST * 0.25;
	}
	float free = 1.0 - smoothstep(-14.0, 14.0, s - over + (textureLod(drifting, p.xz * 0.006 + p.y * 0.004, 0.0).r - 0.5) * 24.0);
	if (clouds.x > 0.0) {
		vec2 c = (p.xz - sun_to.xz / max(sun_to.y, 0.2) * p.y) * clouds.y + clouds.zw;
		free *= 1.0 - clouds.x * smoothstep(0.42, 0.62, textureLod(drifting, c, 0.0).r);
	}
	return free;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	if (eye.y < level && at.y < level) {
		discard;
	}
	float far = distance(at, eye);
	vec4 r = texture(reliefs, vec3(UV, piece));
	vec4 m = texture(reliefs, vec3(UV, piece + more));
	vec3 o = normalize(vec3(out_.x, 0.0, out_.z) + 1e-5);
	vec3 along_ = normalize(cross(vec3(0.0, 1.0, 0.0), o));
	vec2 f = r.rg * 2.0 - 1.0;
	vec3 face = normalize(along_ * f.x + vec3(0.0, 1.0, 0.0) * f.y + o * sqrt(max(1.0 - dot(f, f), 0.02)));
	vec2 p = vec2(dot(at, along_), -at.y);
	vec3 a = stuff(which[0], p, far, 0.8) * tint[0];
	float bite = clamp((sqrt(dot(a, GREY)) - usual.x) / usual.y * 0.13, -0.4, 0.4);
	vec3 col = a * (0.78 + 0.44 * m.a);
	float big = textureLod(drifting, p * 0.0031, 0.0).r;
	float beds = textureLod(drifting, vec2(p.x * 0.0016, p.y * 0.021), 0.0).r * 0.6 + textureLod(drifting, vec2(p.x * 0.004, p.y * 0.074), 0.0).r * 0.4;      // thin layers, one lighter, one darker
	col *= 0.80 + 0.24 * big + 0.26 * beds;
	col = mix(col, col * warm, clamp(m.g * 0.85 - bite * 0.5, 0.0, 1.0));
	float dark = m.r + (textureLod(drifting, vec2(p.x * 0.090, p.y * 0.0045), 0.0).r - 0.5) * 0.5 * step(0.05, m.r) - bite * 0.5;
	dark = floor(clamp((dark - 0.22) * 1.9, 0.0, 1.0) * 4.0 + 0.5) / 4.0;
	col = mix(col, stuff(which[1], p.yx, far, 0.8) * tint[1] * wet * 1.8, dark * 0.86);
	vec3 g = stuff(which[2], at.xz + at.y, far, 0.8) * tint[2];
	float green = step(0.5, m.b - bite * 0.9);
	col = mix(col, g, green);
	face = normalize(mix(face, vec3(0.0, 1.0, 0.0) + o * 0.5, green * 0.6));
	col = mix(col, vec3(0.42), plain);
	float free = wall_free(at, o, along_, up);
	float open = mix(1.0, r.b, 0.62);
	ALBEDO = through_air(col * (from_sky(face) * open + from_sun(face, free * smoothstep(0.05, 0.45, r.b))), at, eye);
}
