shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, blend_mix, depth_draw_never;
// Rain: streaks that fall round the eye and stay where they are when the eye moves. INSTANCE_CUSTOM: where each one is in its box, and how fast.
uniform float much = 0.0;
uniform float clock = 0.0;
uniform vec3 eye = vec3(0.0);
uniform vec4 dry_a = vec4(0.0);   // two places under a roof: x, z, half of it along x and z
uniform vec4 dry_b = vec4(0.0);
uniform float dry_top = 2.5;
const vec3 BOX = vec3(9.0, 6.0, 9.0);
void vertex() {
	vec3 p = INSTANCE_CUSTOM.xyz * BOX;
	p.y -= clock * (7.5 + 3.0 * INSTANCE_CUSTOM.w);
	p.x += clock * 0.5;
	p = mod(p - eye, BOX) - BOX * 0.5 + eye;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), p - eye) + vec3(0.0001));
	vec3 at = p + side * VERTEX.x * 0.009 + vec3(-0.02, 0.34, 0.0) * VERTEX.y;
	vec2 a = abs(p.xz - dry_a.xy) - dry_a.zw;
	vec2 b = abs(p.xz - dry_b.xy) - dry_b.zw;
	float dry = max(step(max(a.x, a.y), 0.0), step(max(b.x, b.y), 0.0)) * step(p.y, dry_top);
	if (INSTANCE_CUSTOM.w > much || dry > 0.5 || p.y < 0.0 || distance(p, eye) < 1.4) at = vec3(0.0, -90.0, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}
void fragment() {
	ALBEDO = vec3(0.62, 0.68, 0.74);
	ALPHA = 0.5;
}
