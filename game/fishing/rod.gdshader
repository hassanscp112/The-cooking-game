// The rod bends: far out more than near the hand. `pull` is how far its tip is off, in the rod's own space, metres.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

uniform sampler2D paint : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform vec3 pull = vec3(0.0);
const float LONG = 2.05;                                      // the same in tools/art/fishing.py and rod.gd

void vertex() {
	float t = clamp(-VERTEX.z / LONG, 0.0, 1.0);
	float s = pow(t, 2.2);
	VERTEX.xy += pull.xy * s;
	VERTEX.z += dot(pull.xy, pull.xy) * 0.30 * s;               // it doesn't get longer
}

void fragment() {
	ALBEDO = texture(paint, UV).rgb;
}
