// Mist that lies on the still water before the sun is up: long torn sheets that always face the eye, thick below, thin above, and without a hard edge anywhere.
// Lucky numbers: which piece of the noise (x), how thick (y).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float thick = 0.8;
uniform float moves = 0.004;
uniform float level = -1e6;
varying vec3 at;
varying flat vec4 mine;

void vertex() {
	vec3 mid = (MODEL_MATRIX[3].xyz - land_at);
	vec3 to = (CAMERA_POSITION_WORLD - land_at) - mid;
	vec3 right = normalize(vec3(to.z, 0.0, -to.x));
	at = mid + right * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	mine = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	float t = TIME * moves;
	float n = textureLod(drifting, UV * vec2(0.50, 0.10) + mine.x * 7.0 + vec2(t, 0.0), 0.0).r * 0.60
			+ textureLod(drifting, UV * vec2(1.30, 0.34) + mine.x * 13.0 + vec2(t * 1.7, t * 0.5), 0.0).r * 0.28
			+ textureLod(drifting, UV * vec2(3.40, 1.10) + mine.x * 5.0 + vec2(-t * 2.0, t), 0.0).r * 0.12;
	float edge = (1.0 - q.x * q.x) * (1.0 - q.x * q.x) * smoothstep(0.0, 0.75, UV.y) * smoothstep(1.0, 0.86, UV.y);
	float a = smoothstep(0.40, 0.95, edge * 0.62 + n * 0.72) * edge * mine.y * thick * smoothstep(6.0, 40.0, far) * smoothstep(-0.2, 1.6, at.y);
	float dots = fract(dot(floor(FRAGCOORD.xy), vec2(0.5, 0.25)) + 0.125) - 0.5;
	a = clamp(floor(a * 16.0 + 0.5 + dots) / 16.0, 0.0, 0.92);
	if (a < 0.02 || (eye.y < level && at.y < level)) {
		discard;
	}
	vec3 look = (at - eye) / far;
	float to_sun = max(dot(look, sun_to), 0.0);
	vec3 col = sky_up * 0.86 + sun_light * (0.16 + 0.22 * (n - 0.4) + 0.45 * pow(to_sun, 5.0)) * smoothstep(0.02, 0.25, sun_to.y);
	ALBEDO = through_air(min(col, vec3(0.90)), at, eye);
	ALPHA = a;
}
