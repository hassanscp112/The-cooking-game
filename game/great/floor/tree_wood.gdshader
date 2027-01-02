// The grown beech of tools/art/great/trees in this wood's light. Bark and moss as in great/trees/wood.gdshader, sun and sky as for everything here.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
#include "light.gdshaderinc"
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skin_way : filter_linear_mipmap, repeat_enable;
uniform sampler2D coat : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 here;
varying vec3 at;
varying vec3 face;
varying float gate;

void vertex() {
	here = VERTEX;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = NORMAL;
}

void fragment() {
	vec4 c = texture(skin, UV);
	vec3 n = normalize(face);
	vec3 round_ = normalize(cross(n, abs(n.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec2 k = texture(skin_way, UV).xy * 2.0 - 1.0;
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec4 m = texture(coat, here.zy / 1.5) * w.x + texture(coat, here.xz / 1.5 + 0.3) * w.y + texture(coat, here.xy / 1.5 + 0.6) * w.z;
	float grows = smoothstep(0.42, 0.62, c.a + (m.a - 0.5) * 0.7 + 0.15 * n.y);
	n = normalize(n + (cross(round_, n) * k.y - round_ * k.x) * (1.0 - grows) * 0.6);
	vec3 col = mix(wetted(c.rgb, 0.8), m.rgb * mix(vec3(1.0, 0.98, 0.88), vec3(1.0, 1.15, 0.72), wood_wet.x), grows);
	float h = at.y - MODEL_MATRIX[3].y;
	float free = mix(0.68, 1.0, smoothstep(-0.05, 0.45, h));
	ALBEDO = col;
	NORMAL = normalize(mat3(VIEW_MATRIX) * n);
	gate = sun_through(at) * mix(0.7, 1.0, free);
	EMISSION = col * from_sky(n, sky_at(at)) * free;
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}

void light() {
	DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * gate * wood_sun;
}
