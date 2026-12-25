// Light caught in the damp air around a flame.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;
uniform vec3 colour : source_color = vec3(1.0, 0.45, 0.12);
uniform float power = 0.10;
uniform vec2 far = vec2(0.0, 0.001);      // from how far off it begins to show, and where it is all there
uniform float gone = 1000.0;              // and from where on the mist has swallowed it
varying float seen;

void vertex() {
	vec4 v = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	seen = smoothstep(far.x, far.y, length(v.xyz)) * smoothstep(gone, gone * 0.4, length(v.xyz));
	v.xy += VERTEX.xy * length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float r = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
	ALBEDO = colour * r * r * r * power * seen;
}
