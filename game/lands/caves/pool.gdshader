// Still, clear water in a cave: one looks through it to the ground (the ground itself knows how deep it lies, see cave.gdshader), and the roof stands in it upside down.
// Drops fall from the roof now and then and draw rings.
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, shadows_disabled, depth_draw_never;

#include "../light.gdshaderinc"
#include "cave_light.gdshaderinc"
uniform sampler2D mirror : filter_linear, repeat_disable, hint_default_black;
uniform mat4 into;
uniform float mirrored = 0.0;
uniform float takes = 1.0;                                    // 0: a small basin, it has no picture of its own of what stands round it
uniform vec4 drops[10];                                       // x, z, after how many seconds, how strong
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
varying vec3 at;
varying vec3 got;
varying float deep;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	got = air_light(at + vec3(0.0, 1.5, 0.0));
	deep = COLOR.g;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec2 push = vec2(0.0);
	float crest = 0.0;
	if (takes > 0.5) {
		for (int i = 0; i < 10; i++) {
			vec2 to = at.xz - drops[i].xy;
			float d = length(to);
			float t = fract(TIME / drops[i].z + float(i) * 0.37) * drops[i].z;
			float r = t * 0.62;
			float fades = exp(-t * 0.75) * drops[i].w;
			float w = d - r;
			float ring = exp(-w * w * 30.0) * fades + exp(-(w + 0.34) * (w + 0.34) * 40.0) * fades * 0.55;
			push += to / max(d, 0.05) * ring * sin(w * 14.0);
			crest += ring;
		}
	}
	vec3 a = texture(grit, at.xz * 0.06 + TIME * 0.003).rgb;
	push += (vec2(a.r, a.b) - vec2(a.g, a.r)) * 0.10;
	vec3 face = normalize(vec3(push.x * 0.35, 1.0, push.y * 0.35));
	float graze = pow(1.0 - clamp(dot(-look, face), 0.0, 1.0), 3.0);
	vec3 shine = lit(got, vec3(0.0, -1.0, 0.0)) * vec3(0.34, 0.32, 0.29);
	if (mirrored > 0.0 && takes > 0.5) {
		vec4 m = into * vec4(at, 1.0);
		vec2 uv = vec2(m.x, -m.y) / m.w * 0.5 + 0.5;
		uv += push * vec2(0.020, 0.045) / (1.0 + far * 0.03);
		shine = texture(mirror, clamp(uv, 0.002, 0.998)).rgb;
	}
	float much = mix(0.07, 0.96, graze);
	float s = pow(max(dot(reflect(look, face), sun_to), 0.0), 240.0) * sun_in(at);
	shine += sun_light * s * 2.0;
	float ring = clamp(crest * 0.5, 0.0, 1.0) * smoothstep(40.0, 8.0, far);
	ALBEDO = mix(shine, lit(got, vec3(0.0, 1.0, 0.0)) * vec3(0.62, 0.80, 0.80), ring * 0.4);
	ALPHA = clamp(much + ring * 0.35 + s, 0.0, 1.0);
	if (takes < 0.5) {                                         // the ground below a basin does not know that it lies under water, so the sheet brings the blue along
		vec3 blue = (lit(got, vec3(0.0, 1.0, 0.0)) + sun_light * sun_in(at) * 0.5) * mix(vec3(0.50, 0.66, 0.60), vec3(0.17, 0.42, 0.40), smoothstep(0.15, 0.9, deep));
		float thick = smoothstep(0.0, 0.10, deep) * mix(0.30, 0.66, deep);
		ALBEDO = mix(blue, ALBEDO, clamp(much * 0.75 + s, 0.0, 1.0));
		ALPHA = max(thick, ALPHA * 0.8 * smoothstep(0.0, 0.05, deep));
	}
}
