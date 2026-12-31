// All firewood, the axe and the block: one picture. Split faces are flat splinters, bark is round.
// Colours: r shade, g 1 = every face flat, b how much of it has burnt.
// It stands in the same air as the trees round it: with the engine's own fog a log far off was a dark blue shape in the grey morning.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

#include "res://look/evening.gdshaderinc"
uniform sampler2D paint : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float lift = 0.0;                    // the light on what you aim at
uniform vec4 mark = vec4(0.0);               // the line the axe will follow: its side (x, z), how far out, half its width. 0 = none
varying vec3 own;
varying vec3 face;

void vertex() {
	own = VERTEX;
	face = NORMAL;
}

void fragment() {
	vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	flat_n = dot(flat_n, NORMAL) < 0.0 ? -flat_n : flat_n;
	NORMAL = COLOR.g > 0.5 ? flat_n : normalize(NORMAL);
	vec3 c = texture(paint, UV).rgb * COLOR.r * tint;
	float on = step(abs(dot(own.xz, mark.xy) - mark.z), mark.w) * step(0.0001, mark.w);
	float up = step(0.7, face.y);
	c = mix(c, vec3(0.05, 0.022, 0.010), on * up * 0.85);
	ALBEDO = c;
	EMISSION = c * lift;
	vec4 air_there = air_to((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
	air_there.a *= smoothstep(3.0, 15.0, length(VERTEX));      // close by it stays as clear as everything else one can take
	FOG = air_there;
}
