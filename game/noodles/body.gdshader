// The inside of a heap of noodles: what one sees between the ones that lie on top. Darker, and wound round like them
shader_type spatial;
render_mode cull_back, specular_disabled, shadows_disabled;

uniform vec3 colour : source_color = vec3(0.84, 0.76, 0.58);
uniform vec3 dome = vec3(0.012, 0.05, 0.08);      // lowest, highest, how wide
uniform float fine = 0.003;                       // metres: how thick one is
uniform float turn = 0.0;
uniform float pale = 0.0;                         // white ones throw light at each other: no black between them
uniform int walls = 0;                            // what bears it: the same wall as in strand.gdshaderinc
uniform vec2 wall[8];
varying vec2 at;

void vertex() {
	float r = length(VERTEX.xz);
	at = VERTEX.xz * dome.z;
	float y = mix(dome.x, dome.y, 0.98 * (1.0 - r * r * 0.45)) - 0.0050 - 0.016 * smoothstep(0.72, 1.0, r);
	float far = r * dome.z;
	if (walls > 1) {                                  // its edge must not come out under the bowl
		float up = wall[0].y;
		for (int i = 1; i < walls; i++) {
			if (far > wall[i - 1].x) {
				up = mix(wall[i - 1].y, wall[i].y, clamp((far - wall[i - 1].x) / max(wall[i].x - wall[i - 1].x, 0.0005), 0.0, 1.0));
			}
		}
		y = max(y, up + 0.001);
	}
	VERTEX = vec3(at.x, y, at.y);
	NORMAL = normalize(vec3(at.x * 5.0, 1.0, at.y * 5.0));
}

// loose circles round five middles, one over the other
float rings(vec2 q, out float k) {
	float best = 0.0;
	k = 0.0;
	for (int i = 0; i < 5; i++) {
		float a = float(i) * 2.399 + turn * 0.6;
		vec2 c = vec2(cos(a), sin(a)) * dome.z * 0.26;
		float l = length(q - c) / (fine * 1.9) + float(i) * 0.37;
		float n = floor(l);
		float seen = step(0.52, fract(sin(n * 12.9 + float(i) * 78.2) * 437.5));      // not every one of them is up here
		float s = (1.0 - abs(fract(l) - 0.5) * 2.0) * seen * (0.6 + 0.1 * float(i));
		if (s > best) {
			best = s;
			k = fract(sin(n * 3.7 + float(i) * 9.1) * 91.7);
		}
	}
	return best;
}

void fragment() {
	float k;
	float s = rings(at, k);
	ALBEDO = colour * mix(mix(0.16, 0.50 + 0.12 * k, smoothstep(0.10, 0.55, s)), mix(0.72, 0.84 + 0.05 * k, smoothstep(0.0, 0.90, s)), pale) * mix(vec3(1.0), vec3(1.02, 0.99, 0.94), pale);
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * clamp(dot(NORMAL, LIGHT) * 0.55 + 0.45, 0.0, 1.0) / PI;
}
