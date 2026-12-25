// Herbs and bushes that grow in the forest: thin leaves seen from both sides. They sway a little, and give way to a hand that goes through them.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform sampler2D paint : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform float sway = 0.05;                 // for every metre of height
uniform vec4 hand = vec4(0.0, -9.0, 0.0, 0.0);      // where it is, and how much it stirs, 0 to 1

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float up = max(VERTEX.y, 0.0);
	vec2 push = vec2(sin(TIME * 1.1 + at.x * 2.3 + at.z), cos(TIME * 0.8 + at.z * 1.9)) * sway;
	vec2 off = at.xz - hand.xz;
	float near = hand.w * (1.0 - smoothstep(0.03, 0.22, length(off)));
	push += normalize(off + vec2(0.0001)) * near * 0.55 + vec2(sin(TIME * 21.0 + at.x * 40.0), cos(TIME * 18.0)) * near * 0.10;
	at.xz += push * up;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec4 q = texture(paint, UV);
	if (q.a < 0.5) {
		discard;
	}
	vec3 c = q.rgb;
	ALBEDO = FRONT_FACING ? c : c * vec3(0.86, 0.92, 0.80);
}
