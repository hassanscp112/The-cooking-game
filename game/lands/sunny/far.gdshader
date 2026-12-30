// Trees a long way off, like lands/sprite.gdshader, but drawn after the ink lines (render_priority in sunny.gd): a cypress two dots wide would be nothing but its own black line.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_always;

#include "res://lands/light.gdshaderinc"
uniform sampler2D sheet : filter_nearest_mipmap, repeat_disable;
uniform vec2 cells = vec2(4.0, 2.0);
uniform vec3 first = vec3(0.1, 0.14, 0.1);
uniform vec3 second = vec3(0.8);
uniform vec3 third = vec3(0.2);
uniform float level = -1e6;
varying vec3 at;
varying flat vec3 right;
varying flat vec2 luck;
varying float up;

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	vec3 to = (CAMERA_POSITION_WORLD - land_at) - foot;
	right = normalize(vec3(to.z, 0.0, -to.x));
	float s = length(MODEL_MATRIX[1].xyz);
	at = foot + right * VERTEX.x * s + vec3(0.0, VERTEX.y * s, 0.0);
	up = VERTEX.y * s;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	UV = (UV + vec2(floor(INSTANCE_CUSTOM.z * 255.0 + 0.5), floor(INSTANCE_CUSTOM.w * 255.0 + 0.5))) / cells;
	luck = INSTANCE_CUSTOM.xy;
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
	vec3 col = mix(mix(first, third, luck.x), second, smoothstep(0.30, 0.70, c.r)) * (0.82 + 0.36 * luck.y);
	float free = sun_free(at + face * 0.5, up + 1.2);
	col *= from_sky(face) * mix(0.7, 1.0, clamp(up * 0.3, 0.0, 1.0)) + from_sun(face, free);
	ALBEDO = through_air(col, at, eye);
	ALPHA = 1.0;
}
