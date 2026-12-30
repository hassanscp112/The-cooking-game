// Light that falls between the trunks and shows in the mist: thin sheets that stand along the sun's way. Each one asks the shade itself which part of it is lit,
// so it begins and ends where the crowns let the sun through.
// Lucky numbers: which piece of the noise (x), how wide (y).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float much = 0.0;
uniform float level = -1e6;
varying vec3 at;
varying flat vec3 foot;
varying flat vec4 mine;

void vertex() {
	foot = (MODEL_MATRIX[3].xyz - land_at);
	vec3 way = normalize(vec3(sun_to.x, max(sun_to.y, 0.20), sun_to.z));
	vec3 to = normalize((CAMERA_POSITION_WORLD - land_at) - foot);
	vec3 side = normalize(cross(way, to) + vec3(1e-4, 0.0, 0.0));
	mine = INSTANCE_CUSTOM;
	float long = min(13.0 / way.y, 34.0);
	at = foot + way * (VERTEX.y + 0.5) * long + side * VERTEX.x * mix(1.6, 4.0, mine.y);
	if (much < 0.01 || sun_free(foot, 1.5) < 0.3) {
		at = foot;
	}
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	float x = UV.x * 2.0 - 1.0;
	float up = at.y - foot.y;
	float n = textureLod(drifting, vec2(UV.x * 0.10 + mine.x * 9.0, mine.x * 3.0 + TIME * 0.0015), 0.0).r;
	float a = pow(max(1.0 - x * x, 0.0), 2.0) * smoothstep(0.36, 0.60, n);
	a *= sun_free(at, max(up, 0.6)) * smoothstep(13.0, 3.0, up) * smoothstep(-0.1, 1.2, up);
	a *= (0.02 + 0.98 * pow(max(dot(look, sun_to), 0.0), 3.0)) * smoothstep(1.5, 9.0, far) * smoothstep(70.0, 35.0, far) * much;
	a = floor(a * 24.0 + 0.5) / 24.0;
	if (a < 0.01 || eye.y < level) {
		discard;
	}
	ALBEDO = mix(sun_light, vec3(dot(sun_light, vec3(0.333))), 0.55) * a * 0.24;       // pale as the mist it stands in
}
