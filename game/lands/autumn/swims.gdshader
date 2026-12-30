// Fallen leaves on the pond: small rafts of them that lie flat on the water, turn slowly and drift a little to and fro.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float level = -1e6;
uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec2 cells = vec2(8.0, 4.0);
varying vec3 at;
varying flat float bright;

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	vec3 p = mat3(MODEL_MATRIX) * VERTEX;
	float a = TIME * 0.05 * (INSTANCE_CUSTOM.x - 0.5) + INSTANCE_CUSTOM.y * 6.0;
	p.xz = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p.xz;
	at = foot + p + vec3(sin(TIME * 0.11 + foot.z) * 0.22, 0.0, cos(TIME * 0.09 + foot.x) * 0.22);
	at.y += 0.004 * INSTANCE_CUSTOM.x + min(distance(at, (CAMERA_POSITION_WORLD - land_at)), 60.0) * 0.0006;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	UV = (UV + vec2(floor(INSTANCE_CUSTOM.z * 255.0 + 0.5), floor(INSTANCE_CUSTOM.w * 255.0 + 0.5))) / cells;
	bright = 0.80 + 0.35 * INSTANCE_CUSTOM.y;
}

void fragment() {
	vec4 c = texture(sheet, UV);
	if (c.a < 0.45 || (CAMERA_POSITION_WORLD.y - land_at.y) < level) {
		discard;
	}
	vec3 face = vec3(0.0, 1.0, 0.0);
	vec3 col = c.rgb * bright * (from_sky(face) * 0.85 + from_sun(face, sun_free(at, 0.05)) + from_fire(at, face));
	ALBEDO = through_air(col, at, (CAMERA_POSITION_WORLD - land_at));
}
