// The sleeves of a cook one sees from outside: as look/world.gdshader, but near the shoulder (vertex colour, see Hand._covered) they count
// as a little further away than they are. So the cape always lies over the arm, however it is raised, and no sleeve comes through the cloth.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

uniform sampler2D paint : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform vec3 band : source_color = vec3(1.0);
uniform vec3 tint : source_color = vec3(1.0);

const float UNDER = 0.20;        // metres

void vertex() {
	vec4 at = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 far = PROJECTION_MATRIX * vec4(at.xy, at.z - UNDER * COLOR.r, 1.0);
	POSITION = PROJECTION_MATRIX * at;
	POSITION.z = far.z / far.w * POSITION.w;
}

void fragment() {
	vec4 c = texture(paint, UV);
	ALBEDO = mix(c.rgb * band, c.rgb, c.a) * tint;
}
