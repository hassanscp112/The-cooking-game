shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, cull_disabled;
#include "air.gdshaderinc"
#include "haze.gdshaderinc"
#include "res://village/rim.gdshaderinc"
// Sprays of leaves. The season and how full the crown is are numbers here, the tree stays the same.
uniform sampler2D leaves : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);                 // summer: white
uniform vec3 turned : source_color = vec3(0.75, 0.42, 0.10);   // what a leaf turns into in autumn
uniform float turning = 0.0;                                  // 0 all green, 1 all turned; each spray in its own time
uniform float full = 1.0;                                     // so many of the leaves are there: 0 in winter
uniform vec3 shine : source_color = vec3(0.56, 0.66, 0.16);    // the sun through a leaf
uniform float dots = 768.0;                                   // how wide the picture is
varying vec3 at;
varying vec3 face;
varying flat float luck;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 v = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz;
	face = MODEL_NORMAL_MATRIX * NORMAL;
	luck = COLOR.b;
	vec3 o = blown(foot, v, COLOR.a, COLOR.g);
	at = foot + v + o;
	VERTEX += (vec4(o, 0.0) * MODEL_MATRIX).xyz / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
	if (luck > full) {
		VERTEX = vec3(0.0, -2.0, 0.0);
	}
}

void fragment() {
	vec4 c = texture(leaves, UV, -1.0);
	vec2 wide = fwidth(UV) * dots;
	float small = max(log2(max(wide.x, wide.y)), 0.0);
	float a = c.a * (1.0 + small * 0.07);                     // far away a picture of leaves gets thinner than they are
#ifndef SHADOW_PASS
	a = there(a, FRAGCOORD.xy);
#endif
	if (a < 0.5) {
		discard;
	}
	float t = smoothstep(luck - 0.25, luck + 0.25, turning * 1.5 - 0.25);
	vec3 col = c.rgb * tint * vec3(0.76, 0.74, 0.86);
	col = mix(col, turned * (0.35 + 2.0 * dot(c.rgb, vec3(0.3, 0.6, 0.1))), t) * (0.84 + 0.32 * fract(luck * 7.3));
	vec3 n = normalize(face);
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	BACKLIGHT = shine;
	EMISSION = col * from_sky(n, COLOR.r) * 1.15 + c.rgb * shine * sun_in * (0.05 + 0.30 * COLOR.r);
	ROUGHNESS = 1.0;
	FOG = hazy(at, CAMERA_POSITION_WORLD);
}

void light() {
	float way = dot(NORMAL, LIGHT);
	float through = pow(max(dot(-LIGHT, VIEW), 0.0), 3.0);      // one looks towards the sun through them
	vec3 o = vec3(clamp(way * 0.66 + 0.24, 0.0, 1.0));
	o += BACKLIGHT * (0.55 * through + 0.25 * max(-way, 0.0)) * 1.7;
	DIFFUSE_LIGHT += o * ATTENUATION * LIGHT_COLOR / PI;
}
