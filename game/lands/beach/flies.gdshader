// Fireflies between the mangroves at night: single dots that swell up and go out again, hundreds of them in time with each other, as they do on such rivers.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_add, depth_draw_never;

#include "res://lands/light.gdshaderinc"
uniform float much = 0.0;
varying float glows;

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	float l = INSTANCE_CUSTOM.x;
	foot += vec3(sin(TIME * 0.31 + l * 40.0), 0.5 * sin(TIME * 0.43 + l * 70.0), cos(TIME * 0.27 + l * 55.0)) * 0.6;
	float d = distance(foot, (CAMERA_POSITION_WORLD - land_at));
	float beat = fract(TIME * 0.55 + INSTANCE_CUSTOM.y * 0.62);
	glows = smoothstep(0.0, 0.10, beat) * smoothstep(0.72, 0.30, beat) * much * smoothstep(90.0, 40.0, d);
	float size = max(0.055, d * 0.0100) * 3.4;                // never smaller than a dot of the picture; round it a faint glow
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 at = foot + (right * VERTEX.x + up * (VERTEX.y - 0.5)) * size * step(0.02, glows);
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.72, 0.86, 0.30) * glows * (smoothstep(0.34, 0.15, r) * 1.5 + 0.16 * pow(max(1.0 - r, 0.0), 1.6));
}
