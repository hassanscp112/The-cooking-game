// The sea of mist in the valley: a few soft sheets over each other that heave slowly. Where the land comes up through them they thin out along it, because every dot
// knows from the table of heights how deep the ground lies under it. Nothing is asked of the depth picture, so it costs little on a phone.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "../light.gdshaderinc"
uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D heights_far : filter_linear, repeat_disable;
uniform float level_ = 24.0;                                 // how high its top lies
uniform float thick = 1.0;
uniform float heave = 9.0;
varying vec3 at;
varying flat float mine;

float top_of(vec2 p) {
	float a = textureLod(drifting, p * 0.00075 + vec2(0.9, 0.3) * TIME * 0.00042 + mine * 0.31, 0.0).r;
	float b = textureLod(drifting, p * 0.0031 - vec2(0.4, 0.7) * TIME * 0.0009 + mine * 0.17, 0.0).r;
	return (a - 0.5) * 2.0 * heave * 1.5 + (b - 0.5) * heave * 0.9;
}

float ground_at(vec2 p) {
	vec2 near = p / NEAR_WIDE + 0.5;
	if (max(abs(near.x - 0.5), abs(near.y - 0.5)) < 0.495) {
		return textureLod(heights, near, 0.0).r;
	}
	return textureLod(heights_far, p / FAR_WIDE + 0.5, 0.0).r;
}

/// The two tables of shade do not meet exactly, which drew a straight line over the whole sea: here only the far one counts, and softly.
float sun_on(vec2 p) {
	vec2 q = in_far(p);
	float s = dot(textureLod(shade_far_a, q, 0.0), hours_a) + dot(textureLod(shade_far_b, q, 0.0), hours_b);
	s = s * s * SHADE_MOST;
	return 1.0 - smoothstep(8.0, 60.0, s);
}

void vertex() {
	mine = INSTANCE_CUSTOM.x;
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	at.y = level_ - mine * 5.5 + top_of(at.xz);
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	float deep = at.y - ground_at(at.xz);
	vec2 p = at.xz + vec2(0.9, 0.45) * TIME * 0.6;
	float n = textureLod(drifting, p * 0.0019 + mine * 0.4, 0.0).r * 0.5 + textureLod(drifting, p * 0.0067 + mine * 0.7, 0.0).r * 0.32;
	n += mix(0.5, textureLod(drifting, p * 0.021, 0.0).r, smoothstep(420.0, 90.0, far)) * 0.18;          // far away small flecks would look like snow
	float a = smoothstep(0.0, 9.0, deep + (n - 0.5) * 16.0) * smoothstep(0.30, 0.62, n + 0.16 * thick) * clamp(thick, 0.0, 1.0);
	a *= smoothstep(2.0, 40.0, far) * smoothstep(1900.0, 1100.0, length(at.xz));
	a = floor(a * 9.0 + rnd(floor(FRAGCOORD.xy))) / 9.0 * 0.80;
	if (a < 0.02) {
		discard;
	}
	float e = 14.0;
	float h = textureLod(drifting, p * 0.0067 + mine * 0.7, 0.0).r;
	vec2 g = vec2(textureLod(drifting, (p + vec2(e, 0.0)) * 0.0067 + mine * 0.7, 0.0).r - h, textureLod(drifting, (p + vec2(0.0, e)) * 0.0067 + mine * 0.7, 0.0).r - h);
	vec3 face = normalize(vec3(-g.x * 7.0, 1.0, -g.y * 7.0));
	vec3 look = (at - eye) / far;
	float to_sun = pow(max(dot(look, sun_to), 0.0), 5.0);
	float free = sun_on(at.xz);
	vec3 col = mix(air, sky_up, 0.45) * (0.70 + 0.34 * n) + sun_light * free * (0.05 + 0.26 * max(dot(face, sun_to), 0.0) + 0.40 * to_sun);
	col = min(col, vec3(0.84, 0.83, 0.81));
	ALBEDO = through_air(col, at, eye);
	ALPHA = clamp(a, 0.0, 1.0);
}
