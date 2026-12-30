// The green hills: grass in three greens, by how damp a spot is, with the flowers that lie over it, the narrow steps that sheep have trodden along the steep sides,
// and by a second map the way's bare earth, stones, short grass and fallen petals.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "../light.gdshaderinc"
#include "../stuff.gdshaderinc"
#include "breeze.gdshaderinc"
#include "flowers.gdshaderinc"
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform sampler2D lies : filter_linear, repeat_disable;       // the way (r), stones and wet earth (g), short grass (b), fallen petals (a)
uniform sampler2D faces : filter_linear, repeat_disable;
uniform float wide = 512.0;
uniform float which[5];                                       // tall grass, short grass, the way, pebbles, bare earth
uniform vec3 tint[5];
uniform vec3 damp = vec3(0.80, 0.98, 0.86);                  // the grass down in the folds
uniform vec3 high = vec3(1.22, 1.08, 0.80);                  // and up where it is dry and in the sun
uniform vec3 petals = vec3(0.70, 0.60, 0.56);
uniform float plain = 0.0;
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (not_mine(at.xz)) {
		discard;
	}
	vec2 uv = wide < 1000.0 ? in_near(at.xz) : in_far(at.xz);
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 f = texture(faces, uv).rgb;
	vec3 face = vec3(f.r * 2.0 - 1.0, 0.0, f.g * 2.0 - 1.0);
	face.y = sqrt(max(1.0 - dot(face, face), 0.0025));
	face = normalize(face);
	float along = max(dot(-look, face), 0.05);
	vec4 m = with_way(texture(lies, lying(at.xz, uv)), at.xz);
	vec4 b = texture(bloom, lying(at.xz, uv));
	float patchy = textureLod(drifting, at.xz * 0.0043, 0.0).r * 0.55 + textureLod(drifting, at.xz * 0.027 + 0.3, 0.0).r * 0.45;
	float wet = clamp((0.90 - f.b) * 3.2, 0.0, 1.0);
	vec3 grass = stuff(which[0], at.xz, far, along) * tint[0];
	grass *= mix(mix(vec3(1.0), high, smoothstep(0.42, 0.66, patchy)), damp, wet);
	if (m.b > 0.02) {
		grass = mix(grass, stuff(which[1], at.xz, far, along) * tint[1], smoothstep(0.3, 0.7, m.b + (patchy - 0.5) * 0.8));
	}
	float slope = smoothstep(0.945, 0.86, face.y);
	if (slope > 0.01 && far < 420.0) {                       // sheep walk along a hill and never up it: a hundred years of that are small steps, one over the other
		float y = at.y / 0.92 + textureLod(drifting, at.xz * 0.017, 0.0).r * 5.0 + textureLod(drifting, at.xz * 0.09, 0.0).r * 0.9;
		float row = fract(y);
		float there = smoothstep(0.44, 0.56, textureLod(drifting, vec2(floor(y) * 0.37, 0.0) + at.xz * 0.011, 0.0).r + 0.06);
		float fine = smoothstep(420.0, 90.0, far) * slope * there;
		grass *= 1.0 + fine * (0.20 * smoothstep(0.30, 0.42, row) * smoothstep(0.62, 0.50, row) - 0.34 * smoothstep(0.02, 0.10, row) * smoothstep(0.30, 0.18, row));
	}
	vec3 col = with_flowers(grass, b * (1.0 - 0.85 * m.b), at.xz, far, along);
	if (far < 900.0) {
		float wave = gust(at.xz) * smoothstep(900.0, 260.0, far) * (1.0 - 0.7 * m.b);
		col *= 1.0 + 0.36 * breeze.z * (wave - 0.36);
	}
	float bite = clamp(textureLod(grit, at.xz * 0.36, max(log2(far * 0.18), 0.0)).g - 0.22, -0.16, 0.16) * 1.7;
	if (m.g > 0.02) {
		col = mix(col, stuff(which[3], at.xz, far, along) * tint[3], smoothstep(0.44, 0.56, m.g - bite));
	}
	if (m.r > 0.02) {
		col = mix(col, stuff(which[2], at.xz, far, along) * tint[2], smoothstep(0.42, 0.58, m.r - bite));
	}
	if (m.a > 0.02) {                                        // petals lie where the wind has dropped them
		vec2 cell = floor(at.xz * exp2(floor(log2(clamp(340.0 / far, 1.0, 90.0)))));
		col = mix(col, petals * (0.8 + 0.4 * speck(cell + 5.0)), step(1.0 - m.a * 0.46, speck(cell)) * 0.92);
	}
	col = mix(col, vec3(0.42), plain);
	float free = sun_free(at, 0.0);
	vec3 light = from_sky(face) * f.b + from_sun(face, free) + from_fire(at, face);
	float rim = pow(max(dot(look, sun_to), 0.0), 3.0) * (1.0 - along) * free;           // grass between the eye and the sun lets it through
	ALBEDO = through_air(col * (light + sun_light * vec3(0.55, 0.55, 0.22) * rim), at, eye);
}
