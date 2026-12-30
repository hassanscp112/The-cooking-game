// Steam: every vent breathes out a row of puffs that rise, swell, lean with the wind and thin out. Each puff is a sheet that faces the eye; everything it does follows
// from the time alone. Its place: the vent (origin), how wide it begins (x), how high it goes (y), how wide it ends (z).
// Lucky numbers: which breath (x), luck (y), how thick (z), how much it lies on the water instead of rising (w).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "../light.gdshaderinc"
uniform float much = 1.0;                                     // cold air shows more of it
uniform vec2 wind = vec2(0.9, -0.42);
uniform float windy = 0.5;
varying vec3 at;
varying flat vec4 mine;
varying flat vec2 life;
varying flat float size;
varying float over;

void vertex() {
	vec3 vent = (MODEL_MATRIX[3].xyz - land_at);
	float from = length(MODEL_MATRIX[0].xyz);
	float high = length(MODEL_MATRIX[1].xyz);
	float to = length(MODEL_MATRIX[2].xyz);
	mine = INSTANCE_CUSTOM;
	float slow = mix(1.0, 0.45, mine.w) / (3.4 + 0.42 * high);
	float t = TIME * slow + mine.x;
	float n = floor(t);
	t = fract(t);
	float luck = rnd(vec2(n * 7.0 + mine.y * 91.0, mine.x * 53.0));
	float luck2 = rnd(vec2(n * 3.0 + mine.x * 37.0, mine.y * 71.0));
	size = mix(from, to, pow(t, 0.7)) * (0.75 + 0.5 * luck);
	float gust = 0.6 + 0.4 * sin(TIME * 0.21 + vent.x * 0.02);
	vec3 mid = vent + vec3((luck - 0.5) * from * (1.2 + 2.0 * mine.w), 0.0, (luck2 - 0.5) * from * (1.2 + 2.0 * mine.w));
	mid.y += high * pow(t, 0.80) + size * mix(0.30, 0.16, mine.w);
	mid.xz += wind * windy * gust * high * (0.25 * t + 0.95 * t * t) * mix(1.0, 1.6, mine.w);
	mid.xz += vec2(sin(t * 5.0 + luck * 6.0), cos(t * 4.0 + luck2 * 6.0)) * size * 0.10;
	vec3 look = normalize((CAMERA_POSITION_WORLD - land_at) - mid);
	vec3 right = normalize(vec3(look.z, 0.0, -look.x));
	vec3 up_ = normalize(cross(look, right));
	up_ *= sign(up_.y + 1e-4);
	float turn = (luck - 0.5) * 1.2 + t * (luck2 - 0.5);
	vec2 c = VERTEX.xy * mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	at = mid + (right * c.x * mix(1.0, 1.7, mine.w) + up_ * c.y * mix(1.0, 0.42, mine.w)) * size;
	over = at.y - vent.y;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	life = vec2(t, luck);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = dot(q, q);
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	float t = life.x;
	vec2 s = UV * 0.34 + vec2(life.y * 7.0, mine.x * 5.0) - vec2(0.0, t * 0.22);
	float n = textureLod(drifting, s, 0.0).r * 0.58 + textureLod(drifting, s * 2.7 + 0.3, 0.0).r * 0.29 + textureLod(drifting, s * 6.1 + t * 0.2, 0.0).r * 0.13;
	float a = smoothstep(0.02, 0.46, (1.0 - r) * 0.62 + (n - 0.5) * 1.75 - 0.16);
	a *= smoothstep(0.0, 0.10, t) * pow(1.0 - t, 1.25) * mine.z * much;
	a *= smoothstep(0.8, 4.5, far) * smoothstep(0.0, 0.35, over);
	a = floor(a * 9.0 + rnd(floor(FRAGCOORD.xy)) * 0.8) / 9.0;
	if (a < 0.03) {
		discard;
	}
	vec3 look = (at - eye) / far;
	float to_sun = max(dot(look, sun_to), 0.0);
	float free = sun_free(at, max(over, 1.0));
	float lit = 0.5 + 0.5 * (n - 0.5) * 3.0 * clamp(q.y * -0.6 + 0.7, 0.0, 1.0) + 0.16 * (-q.y);
	vec3 col = sky_up * (0.74 + 0.22 * lit) + sun_light * free * (0.24 + 0.36 * lit + 0.75 * pow(to_sun, 5.0));
	col += from_fire(at, normalize(fire_at - at)) * 0.7;
	col = min(col, vec3(0.93));
	ALBEDO = through_air(col, at, eye);
	ALPHA = min(a, 0.86);
}
