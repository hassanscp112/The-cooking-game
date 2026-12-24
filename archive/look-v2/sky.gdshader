// The painted distance: a big round picture around the clearing.
shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;
uniform sampler2D paint : source_color, filter_nearest, repeat_enable;
uniform vec3 night : source_color = vec3(0.10, 0.13, 0.12);

void fragment() {
	float g = dot(texture(paint, vec2(UV.x, UV.y * 2.0)).rgb, vec3(0.3, 0.59, 0.11));
	float up = 1.0 - UV.y * 2.0;                              // near the ground the fog swallows everything
	ALBEDO = night * mix(1.0, mix(0.55, 1.15, smoothstep(0.05, 0.5, g)), smoothstep(0.12, 0.45, up));
}
