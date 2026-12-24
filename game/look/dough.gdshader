// Dough: soft skin, light that sinks in a little, and finger marks that move with it.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;

uniform sampler2D paint : source_color, filter_nearest;
uniform sampler2D marks : filter_linear, repeat_disable;
uniform vec3 held_at = vec3(0.0);
uniform float sag = 0.0;
uniform float hang = 1.3;

void vertex() {
	float d = distance(VERTEX.xz, held_at.xz);
	VERTEX.y -= sag * d * d * hang;           // lifted by its edge, the rest hangs down
}

void fragment() {
	float m = texture(marks, UV).r;
	float e = 1.0 / 72.0;
	float mx = texture(marks, UV + vec2(e, 0.0)).r - texture(marks, UV - vec2(e, 0.0)).r;
	float my = texture(marks, UV + vec2(0.0, e)).r - texture(marks, UV - vec2(0.0, e)).r;
	vec3 c = texture(paint, UV).rgb;
	c = mix(c, c * vec3(0.72, 0.60, 0.48), smoothstep(0.05, 0.9, m) * 0.75);
	ALBEDO = c;
	ROUGHNESS = 0.6;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(mx, 0.0, my, 0.0)).xyz * 2.2);
}
