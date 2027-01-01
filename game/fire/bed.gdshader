// Ash under the embers, from a scanned fire pit. It glows in its dark cracks as far as there are embers on it. UV2.x: 0 in the fire, 1 in the raked patch
shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D tile_a : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec2 power = vec2(1.0);
uniform vec3 shine = vec3(1.0);              // the light on the ash that doesn't glow
uniform float spread = 1.0;                  // a new fire: 0 no ash yet, a third: all of it in the fire, 1: and in the raked patch. See journey/campfire.gd
varying float which;
varying float rim;

void vertex() {
	which = UV2.x;
	rim = UV2.y;
}

void fragment() {
	vec3 c = texture(tile_a, UV).rgb;
	float dark = 1.0 - smoothstep(0.15, 0.31, dot(c, vec3(0.3, 0.59, 0.11)));
	float much = mix(power.x, power.y, which);
	float beat = 0.86 + 0.14 * sin(TIME * 1.7 + c.r * 90.0);
	float hot = clamp(1.55 - rim * 1.35, 0.0, 1.0) * (0.12 + 0.88 * dark) * beat * (0.25 + 0.80 * much);
	vec3 glow = mix(vec3(0.42, 0.05, 0.02), vec3(0.88, 0.26, 0.04), step(0.44, hot));
	glow = mix(glow, vec3(1.0, 0.62, 0.16), step(0.66, hot));
	vec3 ash = c * mix(vec3(1.0, 0.80, 0.62), vec3(1.25, 1.15, 1.05), which) * (1.05 - 0.45 * rim) * shine * (0.45 + 0.55 * much);
	ALBEDO = mix(ash, glow, step(0.27, hot));
	ALPHA = step(rim + (dark - 0.5) * 0.25, mix(-0.2, 0.94, clamp(spread * 3.0 - which * 2.0, 0.0, 1.0)));
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
