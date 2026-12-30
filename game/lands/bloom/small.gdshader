// What flutters: butterflies round the eye by day, pale moths round the night's flowers, and the petals the wind takes off the trees in blossom.
// INSTANCE_CUSTOM.w: 0 butterfly, 0.5 moth, 1 petal. A petal's tree stands in its place in the crowd: middle of the crown, half its width in the first column.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_always;

#include "../light.gdshaderinc"
#include "breeze.gdshaderinc"
uniform sampler2D ground : filter_linear, repeat_disable;
uniform sampler2D bloom : filter_linear, repeat_disable;
uniform float awake = 1.0;
uniform float night = 0.0;
varying vec3 at;
varying flat vec3 mine;
varying vec2 wings;                                          // on a butterfly: across and along, 9: a petal

float ground_at(vec2 p) {
	return textureLod(ground, in_near(p), 0.0).r;
}

void vertex() {
	vec4 l = INSTANCE_CUSTOM;
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float t = TIME;
	bool here = true;
	wings = vec2(9.0);
	if (l.w < 0.75) {
		bool moth = l.w > 0.25;
		float reach = moth ? 22.0 : 28.0;
		vec2 home = l.xy * reach;
		vec2 p = home + reach * floor((eye.xz - home) / reach + 0.5);
		float a = t * (0.5 + 0.4 * l.z) + l.x * 50.0;
		p += vec2(sin(a) + 0.6 * sin(a * 2.7 + 1.0), cos(a * 0.8) + 0.5 * sin(a * 3.1)) * 1.6;
		vec2 next = vec2(cos(a) + 1.62 * cos(a * 2.7 + 1.0), -0.8 * sin(a * 0.8) + 1.55 * cos(a * 3.1));
		vec4 b = textureLod(bloom, in_near(p), 0.0);
		here = moth ? night > 0.5 && b.g > 0.25 : awake > 0.4 && b.r + b.g + b.b + b.a > 0.12;     // where flowers are
		float beat = moth ? 21.0 : 13.0;
		float wing = 0.25 + 1.05 * abs(sin(t * beat + l.y * 40.0));
		vec2 f = normalize(next + 0.001);
		vec3 s = vec3(-f.y, 0.0, f.x);
		float far = distance(eye.xz, p);
		float big = (moth ? 0.024 : 0.034) * (1.0 + 0.06 * far);
		here = here && far > 1.3;
		wings = VERTEX.xy;
		at = vec3(p.x, ground_at(p) + 0.78 + 0.25 * sin(a * 3.3) + 0.12 * sin(t * beat + l.y * 40.0), p.y);
		at += (s * VERTEX.x * cos(wing) + vec3(0.0, abs(VERTEX.x) * sin(wing), 0.0) + vec3(f.x, 0.0, f.y) * VERTEX.y) * big;
		mine = moth ? vec3(0.60, 0.60, 0.50) : (l.z < 0.36 ? vec3(0.28, 0.33, 0.50) : (l.z < 0.70 ? vec3(0.46, 0.25, 0.09) : vec3(0.60, 0.57, 0.44)));
	} else {
		vec3 tree = (MODEL_MATRIX[3].xyz - land_at);
		float r = length(MODEL_MATRIX[0].xyz);
		float long_ = 7.0 + 6.0 * l.z;                                      // seconds from the bough to the grass
		float run = t / long_ + l.x * 7.0;
		float f = fract(run);
		float turn = floor(run);
		float a = (l.y + fract(turn * 0.618)) * 6.28318;
		vec2 from = vec2(cos(a), sin(a)) * r * sqrt(fract(l.z * 7.3 + turn * 0.37)) * 0.9;
		vec2 blown = breeze.xy * (f * (5.0 + 16.0 * breeze.z * (0.6 + 0.8 * l.z)) + 1.3 * sin(f * 9.0 + l.x * 30.0));
		vec2 p = tree.xz + from + blown + vec2(sin(t * 1.9 + l.y * 40.0), cos(t * 1.6 + l.x * 40.0)) * 0.35;
		float low = ground_at(p);
		float high = tree.y + (l.x - 0.5) * r * 0.7;
		at = vec3(p.x, mix(high, low - 0.05, f * f * 0.35 + f * 0.65) + 0.25 * sin(t * 2.3 + l.z * 50.0) * (1.0 - f), p.y);
		at.y = max(at.y, low + 0.02);
		float far = distance(eye, at);
		here = far > 0.8 && far < 190.0;
		float b1 = t * (1.6 + 2.0 * l.x) + l.y * 20.0;                       // it tumbles
		vec3 e1 = vec3(cos(b1), 0.35 * sin(b1 * 1.3), sin(b1));
		vec3 e2 = normalize(cross(e1, vec3(0.3 * sin(b1), 1.0, 0.4)));
		at += (e1 * VERTEX.x + e2 * VERTEX.y * 0.8) * max(0.020, 0.00125 * far);
		mine = mix(vec3(0.66, 0.56, 0.55), vec3(0.72, 0.66, 0.62), l.y);
	}
	if (!here || max(abs(in_near(at.xz).x - 0.5), abs(in_near(at.xz).y - 0.5)) > 0.496) {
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
	float free = sun_free(at, 1.5);
	float through = pow(max(dot(look, sun_to), 0.0), 6.0);
	ALBEDO = through_air(mine * (sky_up * 0.85 + sun_light * free * (0.50 + 0.9 * through)), at, eye);
	ALPHA = 1.0;
}
