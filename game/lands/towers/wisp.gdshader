// Torn mist between the towers and on their shoulders: long rags lying over each other, thin at their ends and never with a clean rim. Like veil.gdshader, but the noise
// is laid over the whole land in metres, so that no two pieces look alike, and it is stretched as mist is that a breath of wind pulls along a slope.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float thick = 0.8;
varying vec3 at;
varying float sideways;
varying flat vec4 mine;
varying flat float fine;                                    // the smaller a piece, the finer it is torn, or it would be a smooth white egg

void vertex() {
	vec3 mid = (MODEL_MATRIX[3].xyz - land_at);
	vec3 to = (CAMERA_POSITION_WORLD - land_at) - mid;
	vec3 right = normalize(vec3(to.z, 0.0, -to.x));
	sideways = VERTEX.x * length(MODEL_MATRIX[0].xyz);
	at = mid + right * sideways + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	mine = INSTANCE_CUSTOM;
	fine = clamp(520.0 / length(MODEL_MATRIX[0].xyz), 1.0, 7.0);
}

float rags(vec2 p, float t) {
	p *= fine;
	return textureLod(drifting, p * vec2(0.00055, 0.0021) + mine.x * 7.0 + vec2(t, 0.0), 0.0).r * 0.50
			+ textureLod(drifting, p * vec2(0.0016, 0.0062) + mine.x * 13.0 + vec2(t * 2.1, t * 0.5), 0.0).r * 0.32
			+ textureLod(drifting, p * vec2(0.0052, 0.0170) + mine.x * 5.0 + vec2(-t * 2.6, t), 0.0).r * 0.18;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	float t = TIME * 0.0011;
	vec2 p = vec2(sideways, at.y + sideways * (mine.x - 0.5) * 0.24);
	float n = rags(p, t);
	float rim = max(0.0, 1.0 - abs(q.x)) * max(0.0, 1.0 - q.y * q.y);
	float a = smoothstep(0.52, 0.90, n * 1.25 - 0.14 + 0.34 * pow(rim, 0.6) - 0.10) * smoothstep(0.0, 0.35, rim) * mine.y * thick;
	a *= smoothstep(20.0, 160.0, far);
	a = floor(a * 10.0 + rnd(floor(FRAGCOORD.xy))) / 10.0;
	if (a < 0.03) {
		discard;
	}
	vec3 look = (at - eye) / far;
	float to_sun = max(dot(look, sun_to), 0.0);
	vec2 u = in_far(at.xz);
	float s = dot(textureLod(shade_far_a, u, 0.0), hours_a) + dot(textureLod(shade_far_b, u, 0.0), hours_b);
	float free = 1.0 - smoothstep(20.0, 90.0, s * s * SHADE_MOST - 30.0);
	float lit = clamp(0.5 + (n - rags(p + vec2(0.0, 26.0 / fine), t)) * 2.6, 0.0, 1.0);        // its upper rims catch the light
	vec3 col = mix(air, sky_up, 0.5) * (0.80 + 0.14 * lit) + sun_light * free * (0.04 + 0.22 * lit + 0.45 * pow(to_sun, 6.0));
	col = min(col, vec3(0.86, 0.85, 0.83));
	ALBEDO = through_air(col, at, eye);
	ALPHA = a;
}
