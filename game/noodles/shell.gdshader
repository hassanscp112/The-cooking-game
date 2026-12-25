// The shell of a boiled egg while it is being peeled: it comes off in flakes
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
uniform sampler2D paint : source_color, filter_nearest;
uniform float gone = 0.0;               // 0 all of it is there .. 1 peeled
uniform float lit = 0.0;
varying vec3 at;

void vertex() {
	at = VERTEX;
}

// flakes: the nearest of many points decides when this place comes off
float when(vec3 p, out float edge) {
	vec3 q = p * 115.0;
	vec3 i = floor(q);
	float a = 9.0;
	float b = 9.0;
	float w = 0.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 c = i + vec3(float(x), float(y), float(z));
				vec3 h = fract(sin(vec3(dot(c, vec3(12.9, 78.2, 37.7)), dot(c, vec3(39.3, 11.1, 83.2)), dot(c, vec3(73.1, 52.2, 9.8)))) * 43758.5);
				float d = length(c + h - q);
				if (d < a) {
					b = a;
					a = d;
					w = h.x;
				} else if (d < b) {
					b = d;
				}
			}
		}
	}
	edge = b - a;
	return w;
}

void fragment() {
	vec3 c = texture(paint, UV).rgb;
	if (gone > 0.0) {
		float edge;
		float w = when(at, edge);
		if (w * 0.96 < gone - 0.03) {
			discard;
		}
		c *= mix(0.35, 1.0, smoothstep(0.02, 0.10, edge));      // cracks between the flakes
	}
	if (!FRONT_FACING) {
		c = vec3(0.72, 0.66, 0.56);
	}
	ALBEDO = c;
	EMISSION = c * 0.34 * lit;
	IRRADIANCE = vec4(0.40, 0.205, 0.085, 1.0);
}
