// A mound of minced meat, or of any filling: see mound.gd. What it is made of may differ from place to place, and how fine it is chopped too.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;

#include "mince.gdshaderinc"
uniform vec3 warmth = vec3(0.40, 0.205, 0.085);
uniform float wet = 0.0;

varying vec4 what_;

void vertex() {
	what_ = COLOR;
}

void fragment() {
	vec3 raw;
	vec3 done;
	float high;
	// the finer it is chopped the smaller its crumbs: two sizes of them, one taking the place of the other crumb by crumb
	float fine = UV2.x;
	vec2 big = UV * 0.80;
	vec2 at = UV * 1.45 + 0.31;
	float to = step(textureLod(grains, big * 0.7 + 0.13, 0.0).g, fine * 1.25 - 0.10);
	at = mix(big, at, to);
	float size = mix(0.80, 1.45, to);
	mince_of(what_, at, 0.0, raw, done, high);
	ALBEDO = raw * mix(1.0, 0.86, wet);
	SPECULAR = mix(0.22 * smoothstep(0.45, 0.85, high), 0.55 * smoothstep(0.30, 0.70, high), wet);
	ROUGHNESS = mix(0.42, 0.24, wet);
	float e = 1.0 / 128.0;
	float hx = textureLod(grains, at + vec2(e, 0.0), 0.0).r - high;
	float hy = textureLod(grains, at + vec2(0.0, e), 0.0).r - high;
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(hx, 0.0, hy, 0.0)).xyz * mix(0.8, 0.45, worked));
	IRRADIANCE = vec4(warmth, 1.0);
}
