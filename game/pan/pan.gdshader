// The iron of the pan and of the bowl of coals. Inside it is worked out here and not painted, calm and dark like a pan that has been used for years, so
// that it is the food one looks at. Where the fat lies it shines a little.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
#include "res://pan/iron.gdshaderinc"
#include "res://liquid/wet.gdshaderinc"

uniform sampler2D paint : source_color, filter_nearest_mipmap, repeat_disable;
uniform float fat = 0.7;                 // how much of it lies in there, 0 dry
uniform float shine = 1.0;               // how much of a mirror that fat is: on a wide flat plate a lamp would lie in it like a moon
uniform vec2 edge = vec2(0.105, 0.128);   // the fat ends here, metres from the middle
uniform vec3 iron : source_color = vec3(0.325, 0.300, 0.285);
uniform vec3 warmth = vec3(0.24, 0.20, 0.175);
uniform vec4 crusts[8];                  // what stuck to it: x, z, how wide, how black
varying float r;
varying vec2 p;
varying vec3 at;

void vertex() {
	r = length(VERTEX.xz);
	p = VERTEX.xz;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float inside = step(0.5, COLOR.g);
	float wood = step(0.5, COLOR.b);
	vec3 c = texture(paint, UV).rgb * COLOR.r;
	float film = fat * inside * (1.0 - smoothstep(edge.x, edge.y, r));
	float stuck = 0.0;
	float glow = 0.0;
	if (inside > 0.5) {
		float cloud = iron_noise(p * 31.0) * 0.6 + iron_noise(p * 74.0 + 5.0) * 0.4;
		vec4 d = dents(p);
		c = iron * (0.86 + 0.24 * cloud) * (0.97 + 0.06 * speck(floor(p * 700.0)));
		c = mix(c, c * vec3(1.16, 0.96, 0.80), smoothstep(0.45, 0.75, iron_noise(p * 22.0 + 9.0)) * 0.7);      // old oil has burnt in, here more and there less
		c *= 1.0 - 0.10 * d.z;
		c *= mix(vec3(1.0), vec3(0.60, 0.68, 0.76), smoothstep(edge.x - 0.008, edge.x + 0.030, r));      // its wall looks at every fire in the camp, and iron is no clay
		c *= 1.0 - 0.16 * smoothstep(edge.x - 0.012, edge.x + 0.004, r) * smoothstep(edge.y + 0.012, edge.y - 0.006, r);      // a ring where the fat ends every day
		vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL + mat3(MODEL_MATRIX) * (vec3(d.x, 0.0, d.y) * 0.16 + vec3(0.0, 0.5, 0.0)));      // the coals under it must not light its inside
		NORMAL = normalize(mat3(VIEW_MATRIX) * n);
		vec4 m = mirror(n, normalize(CAMERA_POSITION_WORLD - at), 1.0);
		glow = m.y * m.y * (0.02 + 0.05 * film * shine) + m.z * 0.02;
		float black = 0.0;
		for (int i = 0; i < 8; i++) {
			float off = length(p - crusts[i].xy) / max(crusts[i].z, 0.0001);
			float torn = iron_noise(p * 190.0 + float(i) * 3.0) * 0.6 + iron_noise(p * 460.0) * 0.4;
			float here = (1.0 - smoothstep(0.0, 0.16, off - 0.45 - 0.65 * (torn - 0.2))) * step(0.001, crusts[i].z);
			stuck = max(stuck, here * (0.55 + 0.45 * torn));
			black = max(black, here * crusts[i].w);
		}
		c = mix(c, mix(vec3(0.23, 0.088, 0.024), vec3(0.018, 0.013, 0.010), smoothstep(0.35, 0.95, black)), stuck);
	}
	film *= 1.0 - stuck * 0.5;
	ALBEDO = mix(c, c * 0.80 + vec3(0.016, 0.009, 0.002), film);
	EMISSION = vec3(1.0, 0.78, 0.50) * glow;
	ROUGHNESS = mix(mix(0.62, 0.85, wood), mix(0.50, 0.34, shine), film);
	METALLIC = 0.0;
	SPECULAR = mix(mix(0.22, 0.1, wood), mix(0.26, 0.34, shine), film);
	IRRADIANCE = vec4(mix(vec3(0.16, 0.135, 0.125), warmth, inside), 1.0);
}
