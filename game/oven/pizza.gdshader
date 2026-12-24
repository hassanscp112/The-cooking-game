// A pizza in the oven: the rim swells and gets its spots, the torn cheese runs together, boils and blisters.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;

#include "res://cooking/browning.gdshaderinc"
uniform sampler2D paint : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D melt : filter_linear_mipmap, repeat_disable;       // r: how much melting a place needs until the cheese is there, g: where blisters come first, b: leaf
uniform sampler2D state : filter_linear, repeat_enable;              // round the pizza (x) and outwards (y): r brown / 1.25, g molten
uniform float puff = 0.0;
uniform float burns = 0.0;                                           // the fire beside it, 0 when it is out of the oven
uniform vec3 blaze = vec3(0.0);                                      // in the world
varying float rim;
varying vec3 at;

float some(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	rim = COLOR.r;
	VERTEX.y *= 1.0 + puff * rim * 0.75;
	VERTEX.xz *= 1.0 + 0.02 * puff * rim;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	vec2 polar = vec2(fract(atan(q.y, q.x) / TAU + 1.0), clamp(length(q), 0.02, 0.98));
	vec2 s = textureLod(state, polar, 0.0).rg;
	vec3 m = texture(melt, UV).rgb;
	vec3 c = texture(paint, UV).rgb;
	float brown = s.r * 1.25;
	float need = m.r * 1.5;
	float run = s.g * 1.02;                                                       // how far the cheese has run
	float cheese = smoothstep(0.04, -0.03, need - run * 0.98) * (1.0 - m.b) * step(need, 1.2);
	float thick = clamp((run * 0.98 - need) * 1.6 + 0.25, 0.0, 1.0) * cheese;
	float spots = smoothstep(0.60, 0.80, m.g);

	vec3 dough = browned(c * mix(vec3(1.0), vec3(1.03, 0.93, 0.78), s.g), brown * (0.72 + 0.62 * spots), 0.5);
	vec3 sauce = c * mix(vec3(1.0), vec3(0.72, 0.62, 0.55), s.g);
	sauce = browned(sauce, max(0.0, brown - 0.45), m.g);
	vec3 white = mix(vec3(0.78, 0.70, 0.55), vec3(0.86, 0.62, 0.26), s.g * (1.0 - 0.45 * thick));
	white = browned(white, brown * (0.35 + 0.75 * smoothstep(0.50, 0.85, m.g)) * s.g, 0.5);
	float red = step(c.g * 2.2, c.r);
	vec3 leaf = c * mix(vec3(1.0), vec3(0.42, 0.36, 0.22), s.g);
	vec3 col = mix(mix(dough, sauce, red), leaf, m.b);
	col = mix(col, white, cheese);

	// the cheese boils: blisters that swell and fall, eight pictures a second
	float beat = floor(TIME * 8.0) / 8.0;
	vec2 cell = floor(UV * 30.0);
	float own = some(cell);
	vec2 mid = (cell + 0.3 + 0.4 * vec2(some(cell + 3.1), some(cell + 7.7))) / 30.0;
	float swell = max(0.0, sin(beat * (3.0 + 3.0 * own) + own * 40.0)) * step(0.45, own) * cheese * smoothstep(0.55, 0.9, s.g) * step(0.01, burns);
	float ball = clamp(1.0 - length(UV - mid) * 30.0 * 2.4, 0.0, 1.0) * swell;
	float h = thick * 0.8 + ball * 1.6 + m.g * 0.25 * (1.0 - red * 0.6);
	NORMAL = normalize(NORMAL + vec3(-dFdx(h), dFdy(h), 0.0) * 0.9);
	col = mix(col, col * vec3(1.12, 1.05, 0.92), ball);

	vec3 to = blaze - at;
	float d2 = dot(to, to);
	vec3 face = mat3(INV_VIEW_MATRIX) * NORMAL;
	float nl = clamp(dot(face, normalize(to + vec3(0.0, 0.06, 0.0))) * 0.7 + 0.3, 0.0, 1.0);
	float flick = 0.90 + 0.07 * sin(TIME * 7.0) + 0.05 * sin(TIME * 17.0);
	vec3 light = vec3(1.0, 0.60, 0.30) * burns * flick * (nl * 0.15 / (0.045 + d2) + 0.40);
	float shine = max(cheese * s.g, red * (1.0 - cheese) * 0.55);
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	float glint = pow(clamp(dot(face, normalize(normalize(to + vec3(0.0, 0.05, 0.0)) + v)), 0.0, 1.0), 40.0);
	EMISSION = col * light + vec3(1.0, 0.66, 0.34) * glint * shine * burns * 0.9;
	ALBEDO = col * mix(1.0, 0.25, min(1.0, burns * 1.2));
	SPECULAR = 0.22 * shine;
	ROUGHNESS = 0.45;
	IRRADIANCE = vec4(0.34, 0.20, 0.11, 1.0);
}
