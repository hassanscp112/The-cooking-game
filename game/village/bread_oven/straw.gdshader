// The straw over the bread oven. COLOR: r light of the day, g how grey and green with age, b 1 on its inside, a how bright this bit is.
// The lowest eighth of its picture are loose stalks with nothing between them.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

#include "res://village/bread_oven/warmth.gdshaderinc"
uniform sampler2D paint : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
varying vec3 at;
varying vec3 p;
varying vec3 n;

void vertex() {
	float loose = smoothstep(0.90, 0.99, UV.y);
	VERTEX += vec3(sin(TIME * 1.3 + VERTEX.x * 2.0 + VERTEX.z), 0.0, sin(TIME * 1.1 + VERTEX.z * 2.0)) * 0.018 * loose;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	p = VERTEX;
	n = NORMAL;
}

void fragment() {
	vec4 t = texture(paint, UV);
	if (UV.y > 0.878 && t.a < 0.5) {
		discard;
	}
	vec3 c = t.rgb * COLOR.a;
	float gray = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, gray * vec3(0.92, 0.95, 0.72), COLOR.g * 0.45);
	vec3 own = normalize(n);
	vec3 face = normalize(mat3(MODEL_MATRIX) * own);
	NORMAL = normalize(mat3(VIEW_MATRIX) * face);
	vec3 left = past_people(at);
	float sun = (1.0 - COLOR.b) * smoothstep(0.35, 0.75, COLOR.r);
	EMISSION = c * (COLOR.r * left.x * from_sky(face) + (sun > 0.0 ? left.y * sun * soft_sun(at, face) : vec3(0.0)) + from_mouth(p, own) * mix(0.5, 1.0, COLOR.b));
	ALBEDO = c * COLOR.r;
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
