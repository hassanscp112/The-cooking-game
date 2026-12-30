// The small flames of the clay lamps: a few dots high, they always face the eye and are never still. Round it a faint glow in the air.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 land_at = vec3(0.0);
mat4 homely(mat4 m) {
	m[3].xyz -= land_at;
	return m;
}
uniform float level = -1e6;
varying float luck;
varying vec3 at;

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	at = foot + (right * VERTEX.x + up * VERTEX.y) * 1.5 + normalize((CAMERA_POSITION_WORLD - land_at) - foot) * 0.12;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	luck = INSTANCE_CUSTOM.x * 37.0;
}

void fragment() {
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < level && at.y < level) {
		discard;
	}
	vec2 p = (UV - 0.5) * vec2(1.5, -1.5);                     // metres round the wick
	float d = length(p - vec2(0.0, 0.06));
	float beat = 0.86 + 0.09 * sin(TIME * 7.0 + luck) + 0.05 * sin(TIME * 17.3 + luck * 3.0);
	float ring = pow(max(1.0 - d / 0.72, 0.0), 2.6) * beat;
	vec3 col = vec3(0.34, 0.185, 0.070) * floor(ring * 9.0 + 0.5) / 9.0;
	float t = clamp(p.y / 0.15, 0.0, 1.0);                      // the flame itself: a leaf that leans to and fro
	float lean = 0.018 * sin(TIME * 5.1 + luck) * t;
	float w = 0.034 * sqrt(max(sin(3.1416 * pow(t, 0.62)), 0.0));
	if (p.y > 0.0 && p.y < 0.15 * beat && abs(p.x - lean) < w) {
		col = mix(vec3(1.0, 0.86, 0.48), vec3(0.98, 0.52, 0.16), smoothstep(0.35, 1.0, t));
	}
	ALBEDO = col;
}
