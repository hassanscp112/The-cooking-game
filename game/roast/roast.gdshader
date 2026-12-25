// Meat over a fire. The picture shows it raw (and in `a` where fat lies); what the fire did to every place comes from `state`.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;

#include "res://cooking/browning.gdshaderinc"
uniform sampler2D paint : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D grain : filter_nearest_mipmap, repeat_enable;       // r: what stands out and browns first, g: bone, b: pressed in by the string
uniform sampler2D state : filter_linear, repeat_enable;               // r: brown / 1.25, g: wet, b: done, 0 raw .. 1 cooked
uniform vec3 fire_at = vec3(0.0);
uniform vec3 warmth = vec3(0.34, 0.20, 0.11);                          // light in the shade, as on the other food
varying vec3 at;

float some(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 raw = texture(paint, UV);
	vec3 g = texture(grain, UV).rgb;
	vec3 s = texture(state, UV).rgb;
	float brown = s.r * 1.25 * (1.0 - 0.55 * g.g);
	float fat = raw.a;
	float light = dot(raw.rgb, vec3(0.3, 0.59, 0.11));
	float done = smoothstep(0.0, 1.0, s.b * 1.5 - 0.5 * (1.0 - g.r));
	vec3 meat = mix(vec3(0.105, 0.046, 0.026), vec3(0.36, 0.20, 0.125), smoothstep(0.01, 0.11, light));      // cooked meat has lost its red
	vec3 lard = raw.rgb * vec3(1.0, 0.80, 0.47);                                                             // and fat has gone clear and golden
	vec3 c = mix(raw.rgb, mix(meat, lard, max(fat, g.g)), done);
	c = browned(c, brown * mix(1.0, 0.84, fat), g.r) * mix(0.45, 1.0, g.b);
	float coal = smoothstep(0.98, 1.15, brown + (g.r - 0.5) * 0.2);
	c = mix(c, vec3(0.10, 0.092, 0.085), coal * smoothstep(0.46, 0.66, g.r) * 0.75);                       // burnt: ash on what stands out
	float shine = max(glaze(brown, s.g * 0.45), done * (1.0 - smoothstep(0.8, 1.0, brown)) * 0.75);

	// fat that boils on the side towards the fire: small bright dots that come and go, eight pictures a second
	vec3 n = mat3(INV_VIEW_MATRIX) * NORMAL;
	vec3 to = fire_at - at;
	float hot0 = smoothstep(0.15, 0.8, dot(n, normalize(to)));
	float hot = hot0 * done * (1.0 - smoothstep(0.75, 1.0, brown)) * (1.0 - g.g);
	vec2 cell = floor(UV * vec2(150.0, 120.0));
	float beat = floor(TIME * 8.0);
	float pop = step(0.955, some(cell + floor((beat + some(cell) * 40.0) / 4.0) * 7.31)) * hot * step(0.35, fat + g.r * 0.6);
	NORMAL = normalize(NORMAL + vec3(-dFdx(g.r), dFdy(g.r), 0.0) * (0.35 + 0.5 * done));
	ALBEDO = c;
	EMISSION = vec3(1.0, 0.62, 0.26) * pop * 0.55;
	EMISSION += vec3(0.9, 0.16, 0.02) * coal * hot0 * (1.0 - smoothstep(0.30, 0.42, g.r)) * (0.5 + 0.5 * sin(TIME * 2.3 + UV.y * 40.0));      // and sparks in its cracks
	SPECULAR = 0.62 * shine;
	ROUGHNESS = mix(0.55, 0.34, shine);
	IRRADIANCE = vec4(warmth, 1.0);
}
