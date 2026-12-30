// Autumn trees a long way off: two triangles that face the eye. r: how light a leaf is there (under 0.05: bark), g and b: which way it faces across and up, a: there.
// Their tone is in their luck (x), the same row as in leaves.gdshader.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform sampler2D sheet : filter_nearest_mipmap, repeat_disable;
uniform vec2 cells = vec2(4.0, 4.0);
uniform vec3 tint[8];
uniform vec3 bark = vec3(0.20, 0.17, 0.15);
uniform vec3 white = vec3(0.60, 0.57, 0.52);
uniform vec2 pale = vec2(5.0, 7.0);                          // the first and last picture of trees with white bark
uniform float gain = 0.95;
uniform float level = -1e6;
varying vec3 at;
varying flat vec3 right;
varying flat vec2 luck;
varying flat float is_white;
varying float up;

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	vec3 to = (CAMERA_POSITION_WORLD - land_at) - foot;
	right = normalize(vec3(to.z, 0.0, -to.x));
	float s = length(MODEL_MATRIX[1].xyz);
	at = foot + right * VERTEX.x * s + vec3(0.0, VERTEX.y * s, 0.0);
	up = VERTEX.y * s;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	vec2 cell = vec2(floor(INSTANCE_CUSTOM.z * 255.0 + 0.5), floor(INSTANCE_CUSTOM.w * 255.0 + 0.5));
	UV = (UV + cell) / cells;
	float n = cell.x + cell.y * cells.x;
	is_white = step(pale.x - 0.5, n) * step(n, pale.y + 0.5);
	luck = INSTANCE_CUSTOM.xy;
}

void fragment() {
	vec4 c = texture(sheet, UV);
	if (c.a < 0.45 || ((CAMERA_POSITION_WORLD.y - land_at.y) < level && at.y < level)) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec2 f = c.gb * 2.0 - 1.0;
	vec3 out_ = normalize(vec3(eye.x - at.x, 0.0, eye.z - at.z));
	vec3 face = normalize(right * f.x + vec3(0.0, f.y, 0.0) + out_ * sqrt(max(1.0 - dot(f, f), 0.02)));
	float q = clamp(luck.x + ((0.30 - f.y) * 0.14 + (0.62 - c.r) * 0.16) * step(luck.x, 0.95), 0.0, 0.985) * 7.0;      // the top has turned a little further
	int i = int(q);
	vec3 own = mix(tint[i], tint[min(i + 1, 7)], fract(q));
	float leaf = smoothstep(0.05, 0.12, c.r);
	vec3 col = mix(mix(bark, white, is_white), own * (0.26 + 1.10 * pow(c.r, 1.7)) * gain, leaf) * (0.82 + 0.36 * luck.y);
	float free = sun_free(at + face * 0.5, up + 1.2);
	vec3 look = normalize(at - eye);
	float through = pow(max(dot(look, sun_to), 0.0), 2.0) * leaf;
	vec3 lit = col * (from_sky(face) * mix(0.62, 1.0, clamp(up * 0.12, 0.0, 1.0)) + from_sun(face, free));
	lit += own * own * vec3(1.35, 1.45, 1.0) * c.r * 0.7 * sun_light * through * free;
	ALBEDO = through_air(lit, at, eye);
}
