// The fish in the pond, seen from above: dark shapes just under the surface, never more than that. One batch for all of them.
// Each one brings (curl, beat, swim, alpha) along.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;

uniform vec3 dark : source_color = vec3(0.020, 0.036, 0.036);
varying flat vec4 own;
varying flat float long;

void vertex() {
	own = INSTANCE_CUSTOM;
	long = length(MODEL_MATRIX[2].xyz);
}

void fragment() {
	// metres, its nose at -z
	vec2 p = (UV - 0.5) * 1.6 * long;
	p = (floor(p * 70.0) + 0.5) / 70.0;                             // the same big dots as the water
	float t = p.y / long + 0.5;                                     // 0 nose, 1 end of the tail
	float side = own.x * p.y * p.y * 0.5 + own.z * t * t * sin(own.y - t * 4.2);
	float x = abs(p.x - side) / long;
	float body = 0.125 * pow(max(sin(3.1416 * clamp(t / 0.86, 0.0, 1.0)), 0.0), 0.62) * mix(1.0, 0.72, t);
	float fin = smoothstep(0.76, 1.0, t) * 0.17 * step(t, 1.0) - smoothstep(0.90, 1.0, t) * 0.10 * step(x, 0.05);
	float arms = 0.165 * step(0.0, t - 0.26 - x * 1.5) * step(t - 0.30 - x * 1.9, 0.0);      // two small fins, laid back along its sides: never straight out
	float in_it = step(x, max(max(body, fin), arms)) * step(0.0, t) * step(t, 1.0);
	float along = pow(1.0 - clamp((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).y, 0.0, 1.0), 1.4);
	ALBEDO = dark;
	ALPHA = in_it * own.w * (1.0 - 0.45 * along);
}
