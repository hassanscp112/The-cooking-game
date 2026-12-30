// Birds far off, all of them one mesh. kind 0: starlings that sweep over the reeds in one cloud before they sleep; 1: geese high up, going somewhere in a wedge.
// UV2: luck and number of the bird (0 to 1), UV: which corner of it.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float level = -1e6;
uniform float kind = 0.0;
uniform float much = 1.0;
uniform vec3 home = vec3(-120.0, 34.0, 10.0);
varying vec3 at;

vec3 cloud_at(float t) {
	return home + vec3(78.0 * sin(t * 0.13), 11.0 * sin(t * 0.31) + 5.0 * sin(t * 0.53), 58.0 * sin(t * 0.19 + 1.0));
}

void vertex() {
	float luck = UV2.x;
	float n = UV2.y;
	vec3 p;
	vec3 ahead;
	float span;
	float beat;
	if (kind < 0.5) {
		float late = n * 2.6;
		float t = TIME - late;
		ahead = normalize(cloud_at(t + 0.2) - cloud_at(t));
		float a = luck * 40.0 + TIME * (0.5 + 0.3 * n);
		float r = sqrt(fract(luck * 17.31)) * (9.0 + 7.0 * sin(TIME * 0.7 + late * 1.6));
		p = cloud_at(t) + vec3(cos(a) * r, sin(a * 1.3 + n * 9.0) * r * 0.42, sin(a) * r) + (fract(luck * vec3(91.7, 57.3, 33.1)) - 0.5) * 5.0;
		span = 0.19;
		beat = sin(TIME * 26.0 + luck * 60.0);
	} else {
		float row = floor(n * 15.0 + 0.5);
		float left = mod(row, 2.0) * 2.0 - 1.0;
		float back = floor((row + 1.0) * 0.5);
		ahead = normalize(vec3(0.93, 0.0, -0.37));
		vec3 side = vec3(-ahead.z, 0.0, ahead.x);
		p = home + ahead * (mod(TIME * 13.0 + 420.0, 1500.0) - 750.0 - back * 2.7) + side * left * back * 2.1 + vec3(0.0, sin(TIME * 0.5 + row) * 0.5, 0.0);
		span = 0.95;
		beat = sin(TIME * 7.5 + row * 0.8);
	}
	float d = distance(p, (CAMERA_POSITION_WORLD - land_at));
	span = max(span, d * 0.0020) * step(n, much * 1.01);
	vec3 side_ = normalize(cross(ahead, vec3(0.0, 1.0, 0.0)));
	at = p + ahead * UV.y * span * 0.62 + side_ * UV.x * span + vec3(0.0, abs(UV.x) * beat * span * 0.55, 0.0);
	VERTEX = at;
}

void fragment() {
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < level && at.y < level) {
		discard;
	}
	ALBEDO = through_air(vec3(0.05, 0.045, 0.045) + sky_down * 0.10, at, (CAMERA_POSITION_WORLD - land_at));
}
