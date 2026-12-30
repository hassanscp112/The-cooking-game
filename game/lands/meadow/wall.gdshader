// A wall of flat stones laid dry. Every stone has its own place in one picture (tools/art/lands/meadow_things.py, wall_sheet), near as far.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "../light.gdshaderinc"
uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform vec3 tint = vec3(1.0);
uniform vec3 moss = vec3(0.150, 0.165, 0.070);
uniform float plain = 0.0;
varying vec3 at;
varying vec3 way;
varying float up;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	up = max(at.y - (MODEL_MATRIX[3].y - land_at.y), 0.0);
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 face = normalize(way);
	float far = distance(at, eye);
	vec3 col = texture(sheet, UV, -1.0).rgb * tint;
	// from afar the joints run together: there it is long pale and dark patches of a few stones each
	float few = texture(grit, vec2((at.x + at.z) * 0.11, up * 0.9), -1.5).g;
	col *= mix(1.0, 0.45 + 2.6 * few, smoothstep(12.0, 30.0, far) * 0.75);
	vec3 g = texture(grit, vec2(at.x + at.z, at.y) * 0.23).rgb;
	float some = textureLod(drifting, at.xz * 0.021, 0.0).r;
	float m = smoothstep(0.02, 0.16, g.g + 0.34 * smoothstep(0.55, 0.0, up) + 0.30 * max(face.y, 0.0) + 0.5 * (some - 0.62) - 0.36);
	col = mix(col, moss * (0.7 + 1.6 * g.r), m * 0.7);
	col = mix(col, vec3(0.42), plain);
	float free = sun_free(at + vec3(face.x, 0.0, face.z) * 0.55, up + 0.10);
	col *= from_sky(face) * COLOR.r + from_sun(face, free * COLOR.r) + from_fire(at, face);
	ALBEDO = through_air(col, at, eye);
}
