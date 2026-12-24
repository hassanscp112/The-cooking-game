// The traveler's clothes: a painted picture with big dots. Vertex colour: how dark (r, the inside of cloth and the void of the hood),
// which of the two cloths it is (g: 0 neither, 0.5 hood and cloak, 1 tunic), how much of the face's light falls on it (b).
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

uniform sampler2D paint : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec3 cloak : source_color = vec3(1.0);
uniform vec3 tunic : source_color = vec3(1.0);
instance uniform vec3 face_light = vec3(0.0);

void fragment() {
	vec3 c = texture(paint, UV).rgb;
	c *= COLOR.g < 0.25 ? vec3(1.0) : (COLOR.g < 0.75 ? cloak : tunic);
	ALBEDO = c * COLOR.r;
	EMISSION = c * COLOR.b * face_light;
}
