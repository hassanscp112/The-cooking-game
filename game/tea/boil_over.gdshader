// Foam that comes out under the lid of a pot that boils over, and runs down its sides in tongues.
shader_type spatial;
render_mode cull_back, specular_disabled, shadows_disabled;
uniform sampler2D grit : filter_nearest, repeat_enable;
uniform float much = 0.0;                                // 0 to 1
uniform vec3 foam : source_color = vec3(0.98, 0.76, 0.50);
uniform vec3 tea : source_color = vec3(0.45, 0.22, 0.08);
varying float reach;

float hash(float n) {
	return fract(sin(n * 91.7) * 4375.85);
}

// how far down the foam has come at this side of the pot: a few long tongues, short ones between them
float tongue(float a) {
	float far = 0.0;
	for (int i = 0; i < 9; i++) {
		float own = hash(float(i) + 3.0);
		float at = (float(i) + 0.8 * hash(float(i) + 40.0)) / 9.0;
		float d = abs(fract(a - at + 0.5) - 0.5);
		float wide = 0.011 + 0.013 * hash(float(i) + 17.0);
		float slow = 0.80 + 0.20 * sin(TIME * (0.4 + own) + own * 40.0);
		float x = d / wide;
		if (x < 1.0) {                                   // even sides, a round end
			far = max(far, (0.34 + 0.66 * own) * slow - 0.09 * x * x * x);
		}
	}
	float wavy = 0.17 + 0.05 * sin(a * 50.3) + 0.04 * sin(a * 113.1 + 1.0);
	return max(wavy, far);
}

void vertex() {
	reach = tongue(UV.x) * smoothstep(0.0, 1.0, much);
	float lump = 0.5 + 0.28 * sin(UV.x * 81.7 + sin(TIME * 0.7) * 1.5) + 0.22 * sin(UV.x * 144.5 - TIME * 1.1);
	float thick = smoothstep(0.0, 0.10, reach - UV.y);
	VERTEX += NORMAL * thick * (0.0006 + (0.0040 * lump + 0.0022) * smoothstep(0.30, 0.10, UV.y)) * much;
}

void fragment() {
	float left = tongue(UV.x) * smoothstep(0.0, 1.0, much) - UV.y;
	if (left < 0.0) {
		discard;
	}
	vec2 p = vec2(UV.x * 5.0, UV.y * 1.3 - TIME * 0.09);
	float cell = texture(grit, p).r;
	float fine = texture(grit, p * 2.3 + 0.37).b;
	float top = smoothstep(0.30, 0.17, UV.y + 0.10 * (cell - 0.5));      // foam above, below it is only tea that runs
	vec3 froth = foam * (0.78 + 0.30 * cell + 0.30 * step(0.60, fine));
	vec3 runs = tea * (0.55 + 0.35 * fine) + vec3(0.30, 0.20, 0.12) * step(0.80, fine) * step(0.5, cell);
	ALBEDO = mix(runs, froth, top) * mix(0.55, 1.0, smoothstep(0.0, 0.035, left));
	EMISSION = froth * top * 0.07;
}
