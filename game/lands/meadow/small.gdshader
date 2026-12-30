// The small life round the eye. INSTANCE_CUSTOM.w: 0 butterflies, 0.5 seeds that sail on the wind, 1 glow-worms that sit in the grass at night.
// They stand in squares that wrap round the eye as one walks, like the plants of carpet.gdshader.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_always;

#include "../light.gdshaderinc"
#include "breeze.gdshaderinc"
uniform sampler2D high : filter_linear, repeat_disable;
uniform sampler2D fields : filter_nearest, repeat_disable;
uniform float day = 1.0;
uniform float night = 0.0;
varying vec3 at;
varying flat vec3 mine;
varying flat float shines;
varying vec2 wings;                                          // on a butterfly: across and along, 9: not one

float ground_at(vec2 p) {
	return textureLod(high, (p / NEAR_WIDE * 1024.0 + 512.5) / 1025.0, 0.0).r;
}

void vertex() {
	vec4 l = INSTANCE_CUSTOM;
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 over = INV_VIEW_MATRIX[1].xyz;
	float t = TIME;
	bool here = true;
	shines = 0.0;
	wings = vec2(9.0);
	if (l.w < 0.25) {
		vec2 home = l.xy * 26.0;
		vec2 p = home + 26.0 * floor((eye.xz - home) / 26.0 + 0.5);
		float a = t * (0.5 + 0.4 * l.z) + l.x * 50.0;
		vec2 off = vec2(sin(a) + 0.6 * sin(a * 2.7 + 1.0), cos(a * 0.8) + 0.5 * sin(a * 3.1)) * 1.6;
		vec2 next = vec2(cos(a) + 1.62 * cos(a * 2.7 + 1.0), -0.8 * sin(a * 0.8) + 1.55 * cos(a * 3.1));
		p += off;
		int id = int(textureLod(fields, p / NEAR_WIDE + 0.5, 0.0).r * 255.0 + 0.5) & 15;
		here = day > 0.4 && (id == 3 || id == 8 || id == 11 || id == 12 || id == 13);
		float wing = 0.25 + 1.05 * abs(sin(t * 13.0 + l.y * 40.0));
		vec2 f = normalize(next + 0.001);
		vec3 s = vec3(-f.y, 0.0, f.x);
		float far = distance(eye.xz, p);
		float big = 0.034 * (1.0 + 0.06 * far);
		here = here && far > 1.3;
		wings = VERTEX.xy;
		at = vec3(p.x, ground_at(p) + 0.75 + 0.25 * sin(a * 3.3) + 0.12 * sin(t * 13.0 + l.y * 40.0), p.y);
		at += (s * VERTEX.x * cos(wing) + vec3(0.0, abs(VERTEX.x) * sin(wing), 0.0) + vec3(f.x, 0.0, f.y) * VERTEX.y) * big;
		mine = l.z < 0.36 ? vec3(0.30, 0.36, 0.52) : (l.z < 0.70 ? vec3(0.42, 0.22, 0.08) : vec3(0.60, 0.57, 0.44));
	} else if (l.w < 0.75) {
		vec3 q = vec3(l.x * 22.0, l.y * 5.0, l.z * 22.0);
		q.xz += breeze.xy * breeze.w * 0.16;
		q += vec3(sin(t * 0.5 + l.y * 30.0), 0.7 * sin(t * 0.37 + l.x * 30.0), cos(t * 0.43 + l.z * 30.0)) * 0.6;
		q.xz = q.xz + 22.0 * floor((eye.xz - q.xz) / 22.0 + 0.5);
		float g = ground_at(q.xz);
		at = vec3(q.x, g + 0.5 + q.y, q.z);
		float far = distance(eye, at);
		here = day > 0.3 && far > 1.6;
		at += (right * VERTEX.x + over * VERTEX.y) * 0.0021 * max(far, 3.0);
		mine = vec3(0.62, 0.58, 0.46);
	} else {
		vec2 home = l.xy * 34.0;
		vec2 p = home + 34.0 * floor((eye.xz - home) / 34.0 + 0.5);
		int id = int(textureLod(fields, p / NEAR_WIDE + 0.5, 0.0).r * 255.0 + 0.5) & 15;
		here = night > 0.05 && (id == 13 || id == 12 || id == 11 || id == 3);
		at = vec3(p.x, ground_at(p) + 0.16 + 0.22 * l.z, p.y);
		float far = distance(eye, at);
		at += (right * VERTEX.x + over * VERTEX.y) * 0.0030 * max(far, 2.0);
		shines = night * (0.70 + 0.30 * sin(t * (0.35 + 0.25 * l.z) + l.x * 60.0));
		mine = vec3(0.80, 1.05, 0.38);
	}
	if (!here || max(abs(at.x), abs(at.z)) > 254.0) {
		at = vec3(0.0, -900.0, 0.0);
	}
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	if (wings.x < 5.0) {                                      // two wings in front, two smaller round ones behind
		float x = abs(wings.x);
		float front = length((vec2(x, wings.y) - vec2(0.52, 0.30)) * mat2(vec2(0.86, 0.50), vec2(-0.50, 0.86)) / vec2(0.58, 0.40));
		float behind = length((vec2(x, wings.y) - vec2(0.36, -0.42)) / vec2(0.36, 0.42));
		if (min(front, behind) > 1.0 && x > 0.10) {
			discard;
		}
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 look = normalize(at - eye);
	float free = sun_free(at, 0.6);
	float through = pow(max(dot(look, sun_to), 0.0), 6.0);
	vec3 col = mine * (sky_up * 0.85 + sun_light * free * (0.55 + 1.2 * through));
	ALBEDO = through_air(mix(col, mine, shines), at, eye);
	ALPHA = 1.0;
}
