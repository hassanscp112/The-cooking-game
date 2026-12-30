// Pink birds that stand in the shallow water and feed. The neck goes slowly to and fro; the head stays under water.
// Corner colour: how open (r), how red (g), how much it goes with the neck (b), leg (a).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float level = -1e6;
uniform vec3 pale = vec3(0.86, 0.56, 0.50);
uniform vec3 red = vec3(0.78, 0.26, 0.24);
uniform vec3 leg = vec3(0.52, 0.24, 0.24);
varying vec3 at;
varying vec3 way;
varying flat vec2 mine;

void vertex() {
	mine = INSTANCE_CUSTOM.xy;
	float t = TIME * (0.55 + 0.35 * mine.x) + mine.y * 30.0;
	vec3 v = VERTEX;
	v.z += (sin(t) * 0.16 + sin(t * 2.7) * 0.04) * COLOR.b * COLOR.b;
	v.x += sin(t * 0.7 + 1.0) * 0.07 * COLOR.b;
	v.y += sin(t * 0.5) * 0.012 * (1.0 - COLOR.a) * (1.0 - COLOR.b);
	VERTEX = v;
	at = (homely(MODEL_MATRIX) * vec4(v, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	if (at.y < 0.004) {
		discard;
	}
	vec3 col = mix(mix(pale, red, smoothstep(0.3, 0.95, COLOR.g + (mine.x - 0.5) * 0.35)), leg, COLOR.a) * (0.86 + 0.24 * mine.y);
	float feather = 0.90 + 0.20 * step(0.5, fract(dot(at, vec3(5.0, 23.0, 5.0)) + textureLod(drifting, at.xz * 2.0, 0.0).r * 2.0)) * (1.0 - COLOR.a);
	vec3 face = normalize(way);
	float free = sun_free(at, at.y + 0.3);
	float through = pow(max(dot(normalize(at - eye), sun_to), 0.0), 3.0) * (1.0 - COLOR.a);
	col *= feather * (from_sky(face) * COLOR.r + from_sun(face, free) + sun_light * free * through * 0.4 + from_fire(at, face));
	ALBEDO = through_air(col, at, eye);
}
