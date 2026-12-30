// Icicles and falls that froze: dark blue-green inside, white where they are thick with air, and alight when the sun or a fire stands behind them.
// Corner colour: how open it lies (r), how far from its tip (g), luck (b), how high over the ground (a, 1 is `tall`).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/stuff.gdshaderinc"
uniform float level = -1e6;
uniform float tall = 24.0;
uniform vec3 deep = vec3(0.17, 0.35, 0.40);
uniform vec3 pale = vec3(0.80, 0.88, 0.92);
uniform float sheets = 0.0;                                   // 1: broken plates of lake ice: white seams inside, snow on what lies flat
varying vec3 at;
varying vec3 way;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < level && at.y < level) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 face = normalize(way);
	float side = 1.0 - max(dot(-look, face), 0.0);
	float along = dot(at.xz, vec2(1.0, 0.8)) + COLOR.b * 9.0;
	float grain = 0.72;
	if (sheets > 0.5) {
		grain = sqrt(dot(stuff(2.0, vec2(along * 1.8, -at.y * 0.42), far, 0.8), GREY));
	} else {                                                    // ribs and streaks that run straight down
		grain += (textureLod(drifting, vec2(along * 0.21, at.y * 0.010), 0.0).r - 0.5) * 0.34;
		float ribs = textureLod(drifting, vec2(along * 1.30 + 0.3, at.y * 0.030), 0.0).r - 0.5 + (textureLod(drifting, vec2(along * 3.90, at.y * 0.055 + 0.6), 0.0).r - 0.5) * 0.7;
		grain += (floor(ribs * 9.0 + 0.5) / 9.0) * 0.55 * smoothstep(40.0, 10.0, far);
	}
	float white = smoothstep(0.30, 0.95, side * 0.55 + COLOR.g * 0.30 + (grain - 0.72) * 1.5 + 0.34);
	if (sheets > 0.5) {
		vec2 q = side_of(at, face) * 0.11 + COLOR.b * 5.0;
		vec2 h = side_of(at - look * 0.25, face) * 0.23 + COLOR.b * 3.0;       // deeper inside
		float seam = smoothstep(0.022, 0.004, abs(textureLod(drifting, q, 0.0).r - 0.5)) + 0.6 * smoothstep(0.05, 0.01, abs(textureLod(drifting, h, 0.0).r - 0.45));
		float cloudy = smoothstep(0.45, 0.70, textureLod(drifting, q * 0.7 + 0.3, 0.0).r);
		white = clamp(0.10 + 0.40 * side * side + 0.55 * seam + 0.30 * cloudy + (grain - 0.72) * 1.4 + COLOR.g * 0.45, 0.0, 1.0);
	}
	vec3 body = mix(deep, pale, sheets > 0.5 ? floor(white * 5.0 + 0.5) / 5.0 : white);
	float free = sun_free(at + face * 0.3, COLOR.a * tall + 0.3);
	vec3 col = body * (from_sky(face) * COLOR.r + from_sun(face, free) * 0.75);
	float behind = pow(max(dot(look, sun_to), 0.0), 3.0);
	col += sun_light * vec3(0.42, 0.62, 0.60) * behind * free * (0.35 + 0.65 * white);
	vec3 to = fire_at - at;
	float d2 = dot(to, to);
	float through = 0.45 + 0.55 * max(dot(look, to) / sqrt(d2 + 0.01), 0.0);
	col += fire_light * vec3(0.80, 0.78, 0.66) * through * (0.35 + 0.65 * white) / (1.3 + d2 * 0.07);
	float s = pow(max(dot(reflect(look, face), sun_to), 0.0), 40.0);
	col += sun_light * step(0.5, s) * free * 0.5;
	if (sheets > 0.5 && face.y > 0.55) {
		vec3 snow = stuff(0.0, at.xz, far, max(-look.y, 0.1));
		float bite = textureLod(drifting, at.xz * 0.21, 0.0).r - 0.5 + (sqrt(dot(snow, GREY)) - 0.85) * 1.5;
		col = mix(col, snow * vec3(0.92, 0.95, 1.0) * (from_sky(face) * COLOR.r + from_sun(face, free)), smoothstep(0.0, 0.05, (face.y - 0.80) * 1.4 + bite * 0.5));
	}
	ALBEDO = through_air(col, at, eye);
}
