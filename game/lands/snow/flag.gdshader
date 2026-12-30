// Snow that the wind tears off a peak: a flag that begins thin at the top and frays out behind it. It always turns towards the eye.
// Lucky numbers: which piece of the noise (x), how thick (y).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float level = -1e6;
varying vec3 at;
varying flat vec4 mine;
varying flat float turned;

void vertex() {
	vec3 mid = (MODEL_MATRIX[3].xyz - land_at);
	vec3 to = (CAMERA_POSITION_WORLD - land_at) - mid;
	vec3 right = normalize(vec3(to.z, 0.0, -to.x));
	at = mid + right * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	mine = INSTANCE_CUSTOM;
	turned = dot(right.xz, blows.xy);
}

void fragment() {
	float u = turned > 0.0 ? UV.x : 1.0 - UV.x;
	float v = 1.0 - UV.y;
	float mid = 0.42 + 0.20 * u + 0.05 * sin(u * 7.0 - TIME * 0.5 + mine.x * 30.0) * u;
	float half_ = mix(0.05, 0.36, pow(u, 0.75));
	float n = textureLod(drifting, vec2(u * 0.55 - TIME * 0.045, v * 0.70 + mine.x * 7.0), 0.0).r * 0.62 + textureLod(drifting, vec2(u * 1.3 - TIME * 0.10, v * 1.9 + mine.x * 3.0), 0.0).r * 0.38;
	float a = smoothstep(1.0, 0.15, abs(v - mid) / half_ + (0.5 - n) * 0.9) * smoothstep(0.0, 0.04, u) * pow(1.0 - u, 0.9) * smoothstep(0.22, 0.60, n);
	a = floor(clamp(a * mine.y * (0.4 + blows.z), 0.0, 1.0) * 7.0 + 0.5) / 7.0;
	if (a < 0.05 || ((CAMERA_POSITION_WORLD.y - land_at.y) < level && at.y < level)) {
		discard;
	}
	vec3 look = normalize(at - (CAMERA_POSITION_WORLD - land_at));
	vec3 col = sky_up * 0.85 + sun_light * (0.42 + 0.5 * pow(max(dot(look, sun_to), 0.0), 4.0));
	ALBEDO = through_air(min(col, vec3(0.96)), at, (CAMERA_POSITION_WORLD - land_at));
	ALPHA = a * 0.9;
}
