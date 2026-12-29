// A tree or a small wood from far away: one picture that turns to the eye. As lands/sprite.gdshader, but leafy trees and spruces have their own greens.
// The picture says how light it is (r) and which way it faces, across and up (g, b). Lucky numbers of each: how yellow, how light, and which cell of the picture.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "../light.gdshaderinc"
uniform sampler2D sheet : filter_nearest_mipmap, repeat_disable;
uniform vec2 cells = vec2(4.0, 3.0);
uniform vec3 leaf_dark = vec3(0.05);
uniform vec3 leaf_light = vec3(0.3);
uniform vec3 needle_dark = vec3(0.04);
uniform vec3 needle_light = vec3(0.2);
varying vec3 at;
varying flat vec3 right;
varying flat vec3 luck;
varying float up;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - foot;
	right = normalize(vec3(to.z, 0.0, -to.x));
	float s = length(MODEL_MATRIX[1].xyz);
	float cell = floor(INSTANCE_CUSTOM.z * 255.0 + 0.5) + 4.0 * floor(INSTANCE_CUSTOM.w * 255.0 + 0.5);
	float wide = 0.90 + 0.24 * fract(INSTANCE_CUSTOM.y * 7.3);
	float turned = cell < 7.5 && fract(INSTANCE_CUSTOM.y * 31.0) < 0.5 ? -1.0 : 1.0;      // half of them are mirrored
	at = foot + right * VERTEX.x * s * wide + vec3(0.0, VERTEX.y * s, 0.0);
	up = VERTEX.y * s;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	UV.x = turned < 0.0 ? 1.0 - UV.x : UV.x;
	right *= turned;
	UV = (UV + vec2(mod(cell, 4.0), floor(cell / 4.0))) / cells;
	luck = vec3(INSTANCE_CUSTOM.xy, cell == 3.0 || cell == 4.0 || cell == 10.0 ? 1.0 : (cell == 9.0 ? 0.45 : 0.0));
}

void fragment() {
	vec4 c = texture(sheet, UV);
	if (c.a < 0.45) {
		discard;
	}
	vec3 eye = CAMERA_POSITION_WORLD;
	vec2 f = c.gb * 2.0 - 1.0;
	vec3 out_ = normalize(vec3(eye.x - at.x, 0.0, eye.z - at.z));
	vec3 face = normalize(right * f.x + vec3(0.0, f.y, 0.0) + out_ * sqrt(max(1.0 - dot(f, f), 0.02)));
	float n = floor(smoothstep(0.10, 0.85, c.r) * 4.0 + 0.5) / 4.0;
	vec3 leaf = mix(leaf_dark, leaf_light * mix(vec3(0.86, 0.98, 0.95), vec3(1.16, 1.04, 0.82), luck.x), n);
	vec3 needle = mix(needle_dark, needle_light * mix(vec3(0.82, 0.96, 1.10), vec3(1.12, 1.04, 0.86), luck.x), n);
	vec3 col = mix(leaf, needle, luck.z) * (0.80 + 0.40 * luck.y);
	float free = sun_free(at + face * 0.5, up + 1.2);
	float open = mix(0.55, 1.0, clamp(UV.y * -cells.y + floor(UV.y * cells.y) + 1.15, 0.0, 1.0));      // darker towards its foot
	col *= from_sky(face) * open + sun_light * free * clamp(dot(face, sun_to) * 0.75 + 0.25, 0.0, 1.0) * mix(0.6, 1.0, open);
	ALBEDO = through_air(col, at, eye);
}
