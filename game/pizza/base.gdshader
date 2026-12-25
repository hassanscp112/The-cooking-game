// The dough of a pizza with its sauce and its molten cheese. It has two shapes, raw and risen, and goes from one to the other place by place.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx, cull_back;

#include "pizza.gdshaderinc"
uniform sampler2D hue : source_color, filter_linear, repeat_disable;  // the sauce
uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_enable;     // raw dough, as in dough/dough.gdshader
uniform float kneaded = 1.0;
uniform float flour = 0.35;
uniform float sag = 0.0;                                              // held by its edge it hangs down
uniform vec3 held_at = vec3(0.0);
varying vec2 wrap;                                                    // where a dot lies on the skin, also down its side
varying vec3 up;                                                      // its normal, in its own space
varying vec3 at;

void vertex() {
	vec4 s = baked_at(UV2);
	float rise = smoothstep(0.0, 1.0, s.b);
	VERTEX = mix(VERTEX, CUSTOM0.xyz, rise);
	up = normalize(mix(NORMAL, CUSTOM1.xyz, rise));
	VERTEX.y += stands(UV, s.g) * 0.001 * (1.0 - COLOR.b);
	wrap = UV + normalize(UV - 0.5 + 0.0001) * COLOR.b * max(0.0, 0.02 - VERTEX.y) * 2.4;
	float d = distance(VERTEX.xz, held_at.xz);
	VERTEX.y -= sag * d * d;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 s = baked_at(UV2);
	float melt = s.g;
	float brown = s.r * 1.25;
	vec4 c = texture(cover, UV);
	vec4 g = texture(grain, wrap * 2.6);
	vec4 p = texture(spots, wrap * 2.1);
	float fine = p.b;
	float rim = COLOR.r;
	float ball = COLOR.g;
	float side = COLOR.b;
	float cheese = cheese_on(UV, c, melt) * (1.0 - side);
	float sauce = c.r * MOST * (1.0 - side);

	// dough: pale and floury, then golden, darkest where it stands up highest and in its blisters
	vec4 lump = texture(paint, wrap * 1.75);
	vec3 raw = mix(lump.rgb, vec3(dot(lump.rgb, vec3(0.333))) * vec3(1.13, 1.0, 0.78), 0.35 * kneaded);
	raw = mix(raw, vec3(0.80, 0.755, 0.66), flour * smoothstep(0.50, 0.72, lump.a) * 0.70);
	vec3 bread = vec3(0.80, 0.59, 0.33) * (0.80 + 0.40 * g.g);
	vec3 col = mix(raw, bread, smoothstep(0.05, 0.8, s.b));
	float leopard = texture(spots, wrap * 3.3 + 0.37).g;
	float b = brown * (0.42 + 0.25 * rim + 0.35 * ball) + leopard * smoothstep(0.12, 0.55, brown) * (0.20 + 0.32 * rim) * (0.7 + 0.6 * ball);
	b = min(b * (1.0 - 0.35 * side), max(0.72, brown * 1.1 - 0.2));
	col = browned(col, b, g.g);
	float soaked = smoothstep(0.02, 0.14, c.r + c.a * 0.6) * (1.0 - side);                          // the sauce draws into it all around
	col = mix(col, col * vec3(0.86, 0.50, 0.30), soaked * 0.8);

	// sauce
	float red = smoothstep(0.16, 0.42, sauce + (fine - 0.5) * 0.34);
	vec3 juice = texture(hue, UV).rgb * (0.50 + 0.62 * g.b) * mix(vec3(1.0), vec3(0.70, 0.52, 0.42), melt);
	juice = browned(juice, max(0.0, brown - 0.35) * (0.6 + 0.8 * fine), g.b);
	col = mix(col, juice, red);

	// cheese: white where it is thick, golden and see-through where it is thin, brown freckles on its hills
	float white = smoothstep(0.02, 0.42, cheese);
	float thick = smoothstep(0.3, 2.2, cheese);
	vec3 milk = mix(vec3(0.86, 0.56, 0.20), vec3(0.88, 0.74, 0.47), thick) * (0.90 + 0.20 * g.a);
	milk = mix(milk, vec3(0.94, 0.86, 0.69) * (0.88 + 0.22 * g.a), smoothstep(0.1, 0.8, c.a) * smoothstep(0.2, 1.4, cheese));           // mozzarella stays white
	float freckle = smoothstep(0.50, 0.95, p.b * 0.55 + leopard * 0.75);
	milk = browned(milk, min(brown * (0.20 + 0.80 * freckle), max(0.60, brown - 0.25)), g.a);
	col = mix(col, mix(milk, milk * col * 1.6, 0.45 * (1.0 - thick)), white);
	col *= 1.0 - 0.42 * smoothstep(0.15, 0.95, c.b) * (1.0 - side);                                  // shade under what lies on it

	// the relief of sauce and cheese
	const float STEP = 1.0 / 96.0;
	float cell = 420.0 / 96.0;                                                                       // millimetres
	vec2 slope = vec2(stands(UV + vec2(STEP, 0.0), melt) - stands(UV - vec2(STEP, 0.0), melt), stands(UV + vec2(0.0, STEP), melt) - stands(UV - vec2(0.0, STEP), melt)) / (2.0 * cell);
	slope += (vec2(texture(spots, UV * 5.0 + vec2(0.02, 0.0)).b, texture(spots, UV * 5.0 + vec2(0.0, 0.02)).b) - texture(spots, UV * 5.0).b) * 0.30 * max(red * 0.7, white) * (1.0 - side);

	// it boils: blisters that swell and fall, eight pictures a second
	float beat = floor(TIME * 8.0) / 8.0;
	vec2 cellp = UV * 34.0;
	vec2 own = fract(sin(vec2(dot(floor(cellp), vec2(127.1, 311.7)), dot(floor(cellp), vec2(269.5, 183.3)))) * 43758.5453);
	float swell = max(0.0, sin(beat * (3.0 + 3.0 * own.x) + own.y * 40.0)) * step(0.5, own.x) * max(white, red * 0.6) * smoothstep(0.35, 0.8, melt) * step(0.01, burns);
	vec2 off = fract(cellp) - 0.3 - 0.4 * own;
	float bubble = clamp(1.0 - length(off) * 2.6, 0.0, 1.0) * swell;
	slope -= normalize(off + 0.0001) * step(0.01, bubble) * 0.5 * swell;
	col = mix(col, col * vec3(1.15, 1.06, 0.92), bubble);

	vec3 n = normalize(normalize(up) - vec3(slope.x, 0.0, slope.y) * 1.5 * (1.0 - side));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	vec3 face = normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz);
	float shine = max(white * (0.35 + 0.65 * smoothstep(0.2, 0.7, melt)), red * mix(0.8, 0.45, melt));
	EMISSION = col * oven_light(at, face, TIME) + vec3(1.0, 0.66, 0.34) * oven_glint(at, face, CAMERA_POSITION_WORLD) * shine * 0.7;
	ALBEDO = col * mix(1.0, 0.25, min(1.0, burns * 1.2));
	SPECULAR = max(0.25 * (1.0 - s.b), 0.35 * shine);
	ROUGHNESS = mix(0.55, 0.38, max(shine, s.b));
	IRRADIANCE = vec4(0.36, 0.24, 0.14, min(1.0, burns * 4.0));                          // in the oven its own light, outside the evening's
}
