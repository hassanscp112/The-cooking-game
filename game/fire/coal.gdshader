// One ember of many. INSTANCE_CUSTOM: x how hot, y its own number
shader_type spatial;
render_mode unshaded, cull_back;
varying float heat;
varying float own;
varying vec3 face;
varying vec3 place;

void vertex() {
	heat = INSTANCE_CUSTOM.x;
	own = INSTANCE_CUSTOM.y;
	face = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	place = VERTEX;
}

void fragment() {
	float beat = 0.84 + 0.16 * sin(TIME * (1.1 + own * 1.3) + own * 40.0);
	float side = fract(sin(dot(floor(face * 3.0 + own * 7.0), vec3(12.99, 78.23, 37.7))) * 43758.5);
	float ash = smoothstep(0.15, 0.9, face.y) * (0.45 + 0.55 * side);              // grey on top, red in the gaps below
	float hot = heat * beat * (1.12 - 0.80 * ash + 0.35 * (side - 0.5));
	vec3 cold = mix(vec3(0.045, 0.036, 0.034), vec3(0.27, 0.24, 0.22), ash) * (0.55 + 0.45 * heat);
	vec3 glow = mix(vec3(0.42, 0.05, 0.015), vec3(0.88, 0.24, 0.03), step(0.42, hot));
	glow = mix(glow, vec3(1.0, 0.58, 0.14), step(0.68, hot));
	ALBEDO = mix(cold, glow, step(0.24, hot));
}
