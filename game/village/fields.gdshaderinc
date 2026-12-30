// What grows where round the village, read out of two pictures from tools/art/village/fields.py, and the wind that goes over it.
// Near: each dot 25 cm. r: which kind (16 *) and how thick it stands (0 to 15), g: how much sky it sees, b and a: which way the ground faces. Far: the same for the land behind,
// g there: how dark (a hedge).
uniform sampler2D near_map : filter_nearest, repeat_disable;
uniform sampler2D near_soft : filter_linear, repeat_disable;           // the same picture, read softly
uniform sampler2D far_map : filter_nearest, repeat_disable;
uniform sampler2D far_soft : filter_linear, repeat_disable;
uniform sampler2D glow : filter_linear, repeat_disable;                // the light of the lanterns on the ground
uniform vec3 near_at = vec3(12.0, -6.0, 4.0);                          // where it begins (x, z), dots in a metre
uniform vec3 far_at = vec3(-80.0, -170.0, 1.0);
uniform vec3 afar[16];                                                 // the colour of each kind from far away
uniform sampler2D gusts : filter_linear, repeat_enable;                // cloudy, without an edge
const float DIM = 0.60;                                                // the plants' own pictures are brighter than everything else here
const vec4 BREEZE = vec4(0.86, 0.50, 0.55, 3.4);                       // which way the wind goes (x, z), how strong, how fast

/// how hard it blows here just now, 0 to 1: gusts run over the land in waves
float gust(vec2 p) {
	vec2 q = vec2(dot(p, BREEZE.xy) - TIME * BREEZE.w, dot(p, vec2(-BREEZE.y, BREEZE.x)) * 0.55);
	return smoothstep(0.36, 0.66, textureLod(gusts, q * 0.0052, 0.0).r * 0.62 + textureLod(gusts, q * 0.021 + 0.3, 0.0).r * 0.38);
}


/// colour and cover of one dot
vec4 _dot(sampler2D map, ivec2 i) {
	int v = int(texelFetch(map, clamp(i, ivec2(0), textureSize(map, 0) - 1), 0).r * 255.0 + 0.5);
	float c = float(v & 15) / 15.0;
	return vec4(afar[v >> 4] * (DIM * c), c);
}

/// the four dots round a place, one running into the next
vec4 field(sampler2D map, vec2 g) {
	ivec2 i = ivec2(floor(g));
	vec2 f = fract(g);
	vec4 c = mix(mix(_dot(map, i), _dot(map, i + ivec2(1, 0)), f.x), mix(_dot(map, i + ivec2(0, 1)), _dot(map, i + ivec2(1, 1)), f.x), f.y);
	return vec4(c.rgb / max(c.a, 0.02), c.a);
}
