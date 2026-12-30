// The pine forest's trees a long way off: like lands/sprite.gdshader, but one still sees their trunks, and that a pine's is orange higher up.
// Picture: r: 1 the trunk, below that how light its needles are; g and b: which way it faces across and up; a: there.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform sampler2D sheet : filter_nearest_mipmap, repeat_disable;
uniform vec2 cells = vec2(4.0, 2.0);
uniform vec3 dark = vec3(0.066, 0.092, 0.080);
uniform vec3 light = vec3(0.180, 0.226, 0.156);
uniform vec3 leaf = vec3(0.270, 0.310, 0.135);               // birches
uniform vec3 bark = vec3(0.150, 0.128, 0.112);
uniform vec3 orange = vec3(0.340, 0.200, 0.115);
uniform vec3 white = vec3(0.560, 0.545, 0.510);
uniform float level = -1e6;
varying vec3 at;
varying flat vec3 right;
varying flat vec2 luck;
varying flat float kind;
varying float high;
varying float up;

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	vec3 to = (CAMERA_POSITION_WORLD - land_at) - foot;
	right = normalize(vec3(to.z, 0.0, -to.x));
	float s = length(MODEL_MATRIX[1].xyz);
	at = foot + right * VERTEX.x * s + vec3(0.0, VERTEX.y * s, 0.0);
	up = VERTEX.y * s;
	high = VERTEX.y;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	vec2 cell = floor(INSTANCE_CUSTOM.zw * 255.0 + 0.5);
	UV = (UV + cell) / cells;
	kind = cell.x + cell.y * cells.x;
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
	bool pine = kind < 2.5 || kind > 5.5;
	bool birch = kind > 4.5 && kind < 5.5;
	vec3 needles = mix(dark, birch ? leaf : light, floor(clamp(c.r * 1.25, 0.0, 1.0) * 5.0 + 0.5) / 5.0) * mix(vec3(0.94, 1.0, 1.04), vec3(1.10, 1.02, 0.86), luck.x);
	vec3 trunk = pine ? mix(bark, orange, smoothstep(0.30, 0.44, high)) : (birch ? white : bark);
	vec3 col = (c.r > 0.92 ? trunk : needles) * (0.82 + 0.36 * luck.y);
	float free = sun_free(at + face * 0.5, up + 1.2);
	col *= from_sky(face) * mix(0.55, 1.0, clamp(high * 1.6, 0.0, 1.0)) + from_sun(face, free);
	ALBEDO = through_air(col, at, eye);
}
