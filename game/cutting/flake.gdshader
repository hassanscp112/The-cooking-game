// a scrap of dry paper off a bulb of garlic, see flakes.gd
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D paint : source_color, filter_nearest, repeat_disable;
uniform vec3 warmth = vec3(0.40, 0.205, 0.085);

varying flat vec2 bit;

void vertex() {
	bit = INSTANCE_CUSTOM.xy;
}

void fragment() {
	ALBEDO = texture(paint, bit + UV * 0.10).rgb * 1.12;
	SPECULAR = 0.1;
	ROUGHNESS = 0.8;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	IRRADIANCE = vec4(warmth, 1.0);
}
