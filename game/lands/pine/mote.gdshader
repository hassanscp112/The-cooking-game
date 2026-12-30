// What hangs in the air of the wood: pollen and tiny flies, seen only where the sun falls on them. They stay round the eye wherever it goes.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float much = 0.0;
uniform float level = -1e6;
const vec3 WIDE = vec3(26.0, 7.0, 26.0);
varying vec3 at;
varying flat float luck;
varying float up;

void vertex() {
	luck = UV2.x;
	float t = TIME;
	vec3 p = VERTEX * WIDE + vec3(t * 0.16, -t * 0.05, t * 0.09)
			+ vec3(sin(t * 0.9 + luck * 40.0), sin(t * 1.3 + luck * 71.0), cos(t * 0.7 + luck * 23.0)) * 0.35;
	vec3 mid = (CAMERA_POSITION_WORLD - land_at);
	p = mod(p - mid + WIDE * 0.5, WIDE) - WIDE * 0.5 + mid;
	float far = distance(p, mid);
	float s = (UV2.y < much ? 1.0 : 0.0) * max(0.007, far * 0.0016);
	at = p + (INV_VIEW_MATRIX[0].xyz * UV.x + INV_VIEW_MATRIX[1].xyz * UV.y) * s;
	up = 1.5;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	float free = sun_free(at, 1.2 + max(at.y - eye.y, -1.0));
	float to = pow(max(dot((at - eye) / far, sun_to), 0.0), 2.0);
	float a = free * (0.25 + 0.75 * to) * smoothstep(0.8, 2.5, far) * smoothstep(13.0, 8.0, far);
	if (a < 0.08 || eye.y < level) {
		discard;
	}
	ALBEDO = sun_light * vec3(0.95, 0.90, 0.72) * 0.9 + sky_up * 0.2;
	ALPHA = a * 0.75;
}
