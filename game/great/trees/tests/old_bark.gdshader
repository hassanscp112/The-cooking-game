shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
#include "../air.gdshaderinc"
#include "../haze.gdshaderinc"
// Today's beech of the test map in the light of this stage, to compare with
uniform sampler2D tiles : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 at;
varying vec3 face;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 c = texture(tiles, UV).rgb;
	ALBEDO = c;
	EMISSION = c * from_sky(normalize(face), COLOR.r);
	FOG = hazy(at, CAMERA_POSITION_WORLD);
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * LIGHT_COLOR / PI;
}
