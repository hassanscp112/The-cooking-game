// The brook: clear and a little brown, so the stones show until it gets deep. It mirrors what stands over it (asked from the picture itself),
// breaks what lies under it, and over the rush it runs in folds with white behind the stones. No fixed pattern: it flows.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "light.gdshaderinc"
uniform sampler2D picture : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D depths : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D waves : filter_linear_mipmap, repeat_enable, hint_default_black;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float far_at(vec2 uv, mat4 back) {
	float d = textureLod(depths, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	d = d * 2.0 - 1.0;
#endif
	vec4 v = back * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

void fragment() {
	vec4 s = textureLod(spot, clamp(in_spot(at.xz), 0.001, 0.999), 0.0);
	bool near = max(abs(at.x), abs(at.z)) < 31.0;
	float rush = near ? s.a : 0.0;
	float t = TIME;
	vec2 run = normalize(vec2(0.32, 1.0));                     // it runs to the south-south-east
	vec2 p = at.xz;
	vec2 q = vec2(dot(p, vec2(run.y, -run.x)), dot(p, run));
	vec3 a = textureLod(waves, vec2(q.x * 0.55, q.y * 0.30 - t * 0.10), 0.0).rgb - 0.5;
	vec3 b = textureLod(waves, vec2(q.x * 0.9 + 0.3, q.y * 0.5 - t * 0.17), 0.0).rgb - 0.5;
	vec3 c = textureLod(waves, vec2(q.x * 1.7 + 0.6, q.y * 0.8 - t * 0.42), 0.0).rgb - 0.5;
	vec2 tilt = (a.xy + b.xy) * mix(0.10, 0.30, rush) + c.xy * rush * 0.55;
	float drop = max(wood_wet.y, 0.07 * smoothstep(0.3, 0.7, wood_wet.x));      // after the rain the leaves still drip
	if (drop > 0.01) {                                         // rings of the rain
		vec2 cell = floor(p * 3.0);
		vec2 r = fract(sin(vec2(dot(cell, vec2(12.9, 78.2)), dot(cell, vec2(39.3, 11.1)))) * 43758.5453);
		float age = fract(t * 0.9 + r.x);
		vec2 o = fract(p * 3.0) - 0.25 - 0.5 * r;
		float ring = length(o) - age * 0.42;
		tilt += normalize(o + 0.001) * sin(ring * 42.0) * exp(-abs(ring) * 22.0) * (1.0 - age) * 0.5 * step(r.y, drop);
	}
	vec3 face = normalize(vec3(-tilt.x, 1.0, -tilt.y));
	vec3 see = normalize(CAMERA_POSITION_WORLD - at);
	float mine = -VERTEX.z;
	// through it
	vec2 off = (VIEW_MATRIX * vec4(face.x, 0.0, face.z, 0.0)).xy * 0.10 / max(mine, 0.6);
	vec2 uv = SCREEN_UV + off;
	float under = far_at(uv, INV_PROJECTION_MATRIX);
	if (under < mine) {
		uv = SCREEN_UV;
		under = far_at(uv, INV_PROJECTION_MATRIX);
	}
	float thick = max(under - mine, 0.0) * length(VERTEX) / mine;
	vec3 bed = textureLod(picture, uv, 0.0).rgb;
	float open = near ? s.r : 0.6;
	vec3 murk = shown(vec3(0.030, 0.038, 0.023) * (wood_up * 0.8 * open + wood_sun * 0.12));
	bed = mix(murk, bed * exp(-thick * vec3(0.42, 0.40, 0.75)), exp(-thick * 0.62));
	// what it mirrors
	vec3 way = reflect(-see, face);
	way.y = abs(way.y) + 0.02;
	vec3 mirrored = shown(mix(wood_air, wood_up * vec3(0.26, 0.36, 0.18), smoothstep(0.05, 0.6, way.y)) * mix(0.7, 1.15, open));
	vec3 v = (VIEW_MATRIX * vec4(way, 0.0)).xyz;
	float step_ = 0.16;
	vec3 at_ = VERTEX;
	float jitter = noise_dot(FRAGCOORD.xy);
	at_ += v * step_ * jitter;
	for (int i = 0; i < 26; i++) {
		at_ += v * step_;
		step_ *= 1.17;
		vec4 clip = PROJECTION_MATRIX * vec4(at_, 1.0);
		vec2 on = clip.xy / clip.w * 0.5 + 0.5;
		if (clip.w < 0.05 || on.x < 0.0 || on.x > 1.0 || on.y < 0.0 || on.y > 1.0) {
			break;
		}
		float z = far_at(on, INV_PROJECTION_MATRIX);
		if (z < -at_.z && -at_.z - z < step_ * 1.6 + 0.25 && z > mine * 0.8) {
			vec2 rim = smoothstep(vec2(0.0), vec2(0.10), on) * smoothstep(vec2(1.0), vec2(0.90), on);
			mirrored = mix(mirrored, textureLod(picture, on, 0.0).rgb, rim.x * rim.y);
			break;
		}
	}
	float f = 0.03 + 0.97 * pow(1.0 - max(dot(see, face), 0.0), 5.0);
	vec3 col = mix(bed, mirrored, clamp(f * 1.3 + 0.05, 0.0, 1.0));
	// sun on the folds, and white water
	float gate = sun_through(at);
	float glint = pow(max(dot(reflect(-see, face), wood_sun_to), 0.0), 180.0);
	col += wood_sun * gate * glint * 0.6;
	float white = smoothstep(0.17, 0.30, c.z + b.z * 0.8) * rush * smoothstep(0.0, 0.07, thick);
	white += smoothstep(0.045, 0.0, thick) * (0.25 + 0.45 * rush) * step(0.0, c.z + 0.12);
	vec3 foam = shown(vec3(0.40, 0.42, 0.37) * (wood_up * 0.55 * (0.5 + 0.5 * open) + wood_sun * 0.35 * gate));
	col = mix(col, foam, clamp(white, 0.0, 1.0) * 0.62);
	vec4 air = air_to(at, CAMERA_POSITION_WORLD);
	ALBEDO = mix(col, shown(air.rgb), air.a);
	ALPHA = smoothstep(0.0, 0.015, thick);
}
