shader_type spatial;
// Houses, bridges, stones: plain grey, lowered with the round world
render_mode world_vertex_coords, ambient_light_disabled, specular_disabled, fog_disabled, cull_back;
#include "res://grey.gdshaderinc"
varying highp vec3 at;

void vertex() {
	VERTEX.y -= drop(VERTEX.xz - g_eye.xz);
	at = VERTEX;
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec4 f = haze(at);
	EMISSION = mix(COLOR.rgb * from_sky(n) * 0.9, f.rgb, f.a);
	ALBEDO = COLOR.rgb * (1.0 - f.a);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += g_sun_col * max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION;
	else DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0);
}
