// A tree or a small wood from far away: one picture that turns to the eye. As lands/sprite.gdshader, but leafy trees and spruces have their own greens.
// The picture says how light it is (r) and which way it faces, across and up (g, b). Lucky numbers of each: how yellow, how light, and which cell of the picture.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "../light.gdshaderinc"
uniform sampler2D sheet : filter_nearest_mipmap, repeat_disable;
uniform vec2 cells = vec2(4.0, 3.0);
uniform float tall[8];
uniform vec3 leaf_dark = vec3(0.05);
uniform vec3 leaf_light = vec3(0.3);
uniform vec3 needle_dark = vec3(0.04);
uniform vec3 needle_light = vec3(0.2);
varying vec3 at;
varying flat vec3 right;
varying flat vec3 luck;
varying float up;
varying flat float close;                                     // 1 where it takes over from the whole tree: there it must have the same light

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	vec3 to = (CAMERA_POSITION_WORLD - land_at) - foot;
	right = normalize(vec3(to.z, 0.0, -to.x));
	float s = length(MODEL_MATRIX[1].xyz);
	float column = floor(INSTANCE_CUSTOM.z * 255.0 + 0.5);
	bool own = column > 7.5;                                  // a tree that also stands there whole: its size counts from the grown one
	column -= own ? 8.0 : 0.0;
	float cell = column + 4.0 * floor(INSTANCE_CUSTOM.w * 255.0 + 0.5);
	s *= own ? tall[int(cell > 4.5 ? cell - 5.0 : cell)] : 1.0;
	float wide = 0.90 + 0.24 * fract(INSTANCE_CUSTOM.y * 7.3);
	float turned = cell < 7.5 && fract(INSTANCE_CUSTOM.y * 31.0) < 0.5 ? -1.0 : 1.0;      // half of them are mirrored
	at = foot + right * VERTEX.x * s * wide + vec3(0.0, VERTEX.y * s, 0.0);
	up = VERTEX.y * s;
	close = own ? smoothstep(230.0, 80.0, length(to)) : 0.0;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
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
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec2 f = c.gb * 2.0 - 1.0;
	vec3 out_ = normalize(vec3(eye.x - at.x, 0.0, eye.z - at.z));
	vec3 face = normalize(right * f.x + vec3(0.0, f.y, 0.0) + out_ * sqrt(max(1.0 - dot(f, f), 0.02)));
	float n = floor(smoothstep(0.10, 0.85, c.r) * 4.0 + 0.5) / 4.0;
	vec3 leaf = mix(leaf_dark, leaf_light * mix(vec3(0.86, 0.98, 0.95), vec3(1.16, 1.04, 0.82), luck.x), n);
	vec3 needle = mix(needle_dark, needle_light * mix(vec3(0.82, 0.96, 1.10), vec3(1.12, 1.04, 0.86), luck.x), n);
	vec3 col = mix(leaf, needle, luck.z) * (0.80 + 0.40 * luck.y);
	float free = sun_free(at + face * 0.5, up + 1.2);
	float open = mix(0.55, 1.0, clamp(UV.y * -cells.y + floor(UV.y * cells.y) + 1.15, 0.0, 1.0));      // darker towards its foot
	float side = dot(face, sun_to);
	float through = pow(max(dot(normalize(at - eye), sun_to), 0.0), 2.0) * (1.0 - 0.7 * luck.z) * 0.8 * close;
	vec3 sunny = mix(vec3(clamp(mix(side * 0.75 + 0.25, side * 0.55 + 0.45, close), 0.0, 1.0)), vec3(1.25, 1.15, 0.55), through);
	col *= (from_sky(face) * open + sun_light * free * sunny * mix(0.6, 1.0, open)) * (1.0 + close * mix(0.32, 0.25, luck.z));
	ALBEDO = through_air(col, at, eye);
}
