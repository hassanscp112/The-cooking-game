// The old bridge: courses of cut stone, and a ring of wedge stones round its arch. UV: along the way and up, in metres, 0 at the river's middle.
// Corner colour as in lands/rock.gdshader: how open (r), moss (g), the way over it (b), height over the ground (a, of 120 m).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "../light.gdshaderinc"
#include "../stuff.gdshaderinc"
uniform float which[3];
uniform vec3 tint[3];
uniform vec2 usual = vec2(0.42, 0.10);
uniform float flat_ = 0.25;
uniform float radius = 8.6;                                   // the arch is a piece of a circle round (0, middle): see bridge() in tools/art/lands/green.py
uniform float middle = -4.6;
uniform float plain = 0.0;
varying vec3 at;
varying vec3 way;
varying float up;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	up = COLOR.a * 120.0;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 cut = mat3(INV_VIEW_MATRIX) * normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	cut *= sign(dot(cut, way) + 1e-5);
	vec3 face = normalize(mix(way, cut, flat_));
	vec2 q = UV + (vec2(textureLod(drifting, UV * 0.055, 0.0).r, textureLod(drifting, UV.yx * 0.048 + 0.4, 0.0).r) - 0.5) * vec2(0.30, 0.20);      // laid by hand, no line is quite straight
	float ring = length(q - vec2(0.0, middle)) - radius;
	vec2 stone;                                               // which stone it is
	vec2 rim;                                                 // how far to its edges, in metres
	if (ring < 0.74) {
		float w = atan(q.x, q.y - middle) * (radius + 0.3) / 0.46;
		stone = vec2(floor(w), 91.0);
		rim = vec2((0.5 - abs(fract(w) - 0.5)) * 0.46, way.y < -0.2 ? 1.0 : 0.74 - ring);
	} else {
		float course = floor(q.y / 0.38);
		float wide = 0.62 + 0.36 * rnd(vec2(course, 3.0));
		float u = q.x / wide + rnd(vec2(course, 8.0));
		stone = vec2(floor(u), course);
		rim = vec2((0.5 - abs(fract(u) - 0.5)) * wide, way.y > 0.75 ? 1.0 : (0.5 - abs(fract(q.y / 0.38) - 0.5)) * 0.38);
	}
	float own = rnd(stone + 17.0);
	float worn = textureLod(drifting, at.xz * 0.21 + at.y * 0.17, 0.0).r - 0.5;
	float joint = smoothstep(0.045 + far * 0.0012, 0.012, min(rim.x, rim.y) + worn * 0.03);
	vec3 a = stuff(which[0], side_of(at + own * 9.0, way), far, 0.8) * tint[0] * (0.74 + 0.50 * own) * mix(vec3(1.0), vec3(1.08, 0.98, 0.86), rnd(stone + 5.0));
	float bite = clamp((sqrt(dot(a, GREY)) - usual.x) / usual.y * 0.13, -0.4, 0.4);
	vec3 col = a * mix(1.0, 0.34, joint * smoothstep(60.0, 25.0, far));
	float moss = COLOR.g + joint * 0.22 * step(0.05, COLOR.g);
	col = mix(col, stuff(which[1], side_of(at, way), far, 0.8) * tint[1], smoothstep(0.46, 0.54, moss - bite * 1.4 * min(moss * 6.0, 1.0)));
	if (COLOR.b > 0.02) {
		col = mix(col, stuff(which[2], at.xz, far, 0.8) * tint[2], smoothstep(0.46, 0.54, COLOR.b - bite * 1.4 * min(COLOR.b * 6.0, 1.0)));
	}
	col = mix(col, vec3(0.46), plain);
	float free = sun_free(at + vec3(way.x, 0.0, way.z) * 1.2, up + 0.8);
	float open = COLOR.r;
	col *= from_sky(face) * open + from_sun(face, free * mix(0.45, 1.0, open)) + from_fire(at, face);
	ALBEDO = through_air(col, at, eye);
}
