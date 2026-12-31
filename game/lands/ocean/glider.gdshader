// Birds of the open sea: they sail on stiff wings in long bows, down into the hollow, over the crest, and hardly ever beat. Two wings and nothing between them (a body would make a cross).
// VERTEX the wing, UV.x how far out on it, UV2 which bird and luck.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

#include "../light.gdshaderinc"
#include "../water/waves.gdshaderinc"
uniform float awake = 1.0;
uniform float field = 95.0;
varying vec3 at;
varying float out_;

vec2 way(float t) {
	return vec2(sin(t) + 0.45 * sin(t * 2.3 + 1.0), cos(t * 0.83 + 0.4) + 0.40 * sin(t * 1.9));
}

vec3 flown(float s, float luck, vec3 eye) {
	float t = s * 0.105 * (0.85 + 0.3 * luck) + luck * 40.0;
	vec2 p = way(t) * 60.0 + vec2(luck * 317.0, luck * 731.0) - wind_to * s * 0.8;
	p = floor((eye.xz - p) / field / 2.0 + 0.5) * field * 2.0 + p;
	float up = pow(0.5 + 0.5 * sin(t * 6.1 + luck * 9.0), 2.0) * (1.5 + 0.28 * wind);
	return vec3(p.x, carried(p, 24.0).y + 0.55 + up, p.y);
}

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD - land_at;
	vec3 c = flown(clock, UV2.x, eye);
	vec3 b = flown(clock + 0.25, UV2.x, eye);
	vec3 a = flown(clock - 0.25, UV2.x, eye);
	vec3 go = b - a;
	vec3 bow = (b - c) - (c - a);
	go = dot(go, go) < 900.0 ? normalize(go) : vec3(1.0, 0.0, 0.0);
	vec3 side = normalize(cross(go, vec3(0.0, 1.0, 0.0)));
	float lean = clamp(dot(bow, side) * 9.0 + 0.5 * sin(clock * 0.6 + UV2.y * 30.0), -1.25, 1.25);
	vec3 up_ = normalize(vec3(0.0, 1.0, 0.0) + side * lean);
	side = normalize(cross(go, up_));
	float beats = smoothstep(0.80, 1.0, sin(clock * 0.45 + UV2.y * 60.0)) * sin(clock * 15.0 + UV2.y * 20.0) * 0.38;
	at = c + (side * VERTEX.x + up_ * (VERTEX.y + UV.x * UV.x * beats) + go * VERTEX.z) * step(0.02, awake) * 1.5;
	out_ = UV.x;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD - land_at;
	bool below = FRONT_FACING == (dot(NORMAL, NORMAL) > 0.0);
	vec3 col = mix(vec3(0.13, 0.115, 0.105), vec3(0.09, 0.08, 0.075), out_);
	if (eye.y < at.y) {
		col = mix(vec3(0.52, 0.51, 0.49), col, step(0.72, out_));      // pale under the wing with a dark tip
	}
	ALBEDO = through_air(col * (from_sky(vec3(0.0, eye.y < at.y ? -0.3 : 1.0, 0.0)) + sun_light * (eye.y < at.y ? 0.15 : 0.6)), at, eye);
}
