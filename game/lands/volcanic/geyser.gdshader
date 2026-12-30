// The geyser's jet: lumps of water thrown up one after the other that slow down, tear into spray and fall, and the steam they leave in the air. All of it follows
// from `since`, the seconds since it broke out (volcanic.gd). VERTEX: which corner. UV2: when this lump leaves (0 to 1), luck. Corner colour: luck (rgb), 1: steam (a).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "../light.gdshaderinc"
uniform float since = 1000.0;
uniform float power = 18.5;                                   // metres a second at the mouth
uniform vec2 wind = vec2(0.9, -0.42);
uniform float windy = 0.5;
varying vec3 at;
varying vec4 luck;
varying float thick;
varying float age_;
varying float over;

void vertex() {
	vec3 mouth = (MODEL_MATRIX[3].xyz - land_at);
	luck = COLOR;
	float leaves = UV2.x * 3.6;
	float beat = 0.60 + 0.40 * pow(abs(cos(leaves * 1.75)), 0.7);               // three thrusts. The first water is the fastest: what overtook it would gather above into a ball on a neck
	beat *= mix(1.0, 0.45, smoothstep(2.2, 3.6, leaves));
	float age = since - leaves;
	age_ = age;
	vec3 mid = mouth;
	vec2 half_ = vec2(0.0);
	vec3 along = vec3(0.0, 1.0, 0.0);
	thick = 0.0;
	if (luck.a < 0.5) {
		float v = power * beat * (0.30 + 0.70 * pow(UV2.y, 0.75));          // few go all the way up, so it ends in a torn point
		vec2 aside = (luck.rg - 0.5) * (0.6 + 1.9 * (1.0 - UV2.y));
		float y = v * age - 4.9 * age * age;
		if (age > 0.0 && y > -0.3) {
			mid += vec3(aside.x * age, y, aside.y * age);
			mid.xz += wind * windy * 0.9 * age * age;
			along = normalize(vec3(aside.x, (v - 9.8 * age) * 0.6 + 0.01, aside.y));
			float fast = abs(v - 9.8 * age);
			float s = (0.42 + 0.62 * age + 0.30 * luck.b) * mix(1.0, 0.62, UV2.y * UV2.y);
			half_ = vec2(s, s * (1.0 + fast * 0.085));
			thick = mix(1.0, 0.50, smoothstep(0.2, 2.6, age)) * smoothstep(-0.3, 0.6, y);
			thick *= 1.0 - 0.95 * UV2.y * smoothstep(0.55, 1.35, age);          // the highest falls apart into spray
		}
	} else {
		float high = mix(UV2.y * UV2.y, UV2.y, 0.35);
		float t = (age - 0.30 - 1.1 * high) / 9.0;             // steam hangs only where the water has been
		if (t > 0.0 && t < 1.0) {
			float y = 1.5 + 11.0 * high * beat;
			mid.y += y * smoothstep(0.0, 0.08, t) + 6.5 * t;
			mid.xz += (luck.rg - 0.5) * (1.5 + 3.0 * t) + wind * windy * (3.5 * t + 11.0 * t * t);
			float s = 0.8 + 4.5 * pow(t, 0.6) * (0.7 + 0.6 * luck.b);
			half_ = vec2(s);
			thick = smoothstep(0.0, 0.08, t) * pow(1.0 - t, 1.3) * 0.72;
		}
	}
	vec3 look = normalize((CAMERA_POSITION_WORLD - land_at) - mid);
	vec3 right = normalize(cross(along, look) + vec3(1e-4, 0.0, 0.0));
	vec3 up_ = luck.a < 0.5 ? along : normalize(cross(look, right));
	at = mid + right * VERTEX.x * half_.x + up_ * VERTEX.y * half_.y;
	over = at.y - mouth.y;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	if (thick <= 0.0 || over < -0.1) {
		discard;
	}
	vec2 q = UV * 2.0 - 1.0;
	float r = dot(q, q);
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	bool steam = luck.a > 0.5;
	vec2 s = UV * (steam ? 0.36 : 0.30) + luck.rg * 7.0 + (steam ? vec2(0.0, -age_ * 0.02) : vec2(0.0, age_ * 0.10));
	float n = textureLod(drifting, s, 0.0).r * 0.5 + textureLod(drifting, s * 3.1 + 0.3, 0.0).r * 0.30 + textureLod(drifting, s * 8.3, 0.0).r * 0.20;
	float a = smoothstep(steam ? 0.02 : 0.10, steam ? 0.46 : 0.34, (1.0 - r) * 0.62 + (n - 0.5) * (steam ? 1.7 : 2.3) - 0.14) * thick;
	a = floor(a * 7.0 + rnd(floor(FRAGCOORD.xy)) * 0.7) / 7.0;
	if (a < 0.04) {
		discard;
	}
	vec3 look = normalize(at - eye);
	float free = mix(0.5, 1.0, sun_free(at, max(over, 1.0)));      // foam hands the light on
	float lit = clamp(0.5 + (n - 0.5) * 2.4 - q.y * 0.18, 0.0, 1.0);
	float to_sun = pow(max(dot(look, sun_to), 0.0), 5.0);
	vec3 col = sky_up * mix(0.50, 0.92, lit) + sun_light * free * (0.12 + 0.34 * lit + 0.5 * to_sun);
	ALBEDO = through_air(min(col, vec3(0.84)), at, eye);
	ALPHA = min(a, 0.92);
}
