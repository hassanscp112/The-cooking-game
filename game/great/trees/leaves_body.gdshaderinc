// Sprays of leaves, see leaves.gdshader and leaves_near.gdshader.
#include "air.gdshaderinc"
#include "haze.gdshaderinc"
#include "res://village/rim.gdshaderinc"
#include "level.gdshaderinc"
// Sprays of leaves. The season and how full the crown is are numbers here, the tree stays the same.
uniform sampler2D leaves : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);                 // summer: white
uniform vec3 turned : source_color = vec3(0.75, 0.42, 0.10);   // what a leaf turns into in autumn
uniform float turning = 0.0;                                  // 0 all green, 1 all turned; each spray in its own time
uniform float full = 1.0;                                     // so many of the leaves are there: 0 in winter
uniform vec3 shine : source_color = vec3(0.58, 0.69, 0.28);    // the light that comes through a leaf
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
	if (luck >= full) {
		VERTEX = vec3(0.0, -2.0, 0.0);
	}
	level_ = level_of(foot, INSTANCE_CUSTOM, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	VERTEX = on_planet(VERTEX, MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
}

void fragment() {
#ifndef SHADOW_PASS
	if (elsewhere(FRAGCOORD.xy, level_)) {
		discard;
	}
#endif
	vec4 c = texture(leaves, UV, -1.0);
	vec2 wide = fwidth(UV) * vec2(textureSize(leaves, 0));
	float small = max(log2(max(wide.x, wide.y)), 0.0);
	float a = c.a * (1.0 + small * 0.07);                     // far away a picture of leaves gets thinner than they are
#ifndef SHADOW_PASS
	a = there(a, FRAGCOORD.xy);
#endif
	if (a < 0.5) {
		discard;
	}
#ifdef AFTER_INK
	ALPHA = 1.0;
#endif
	float t = smoothstep(luck - 0.25, luck + 0.25, turning * 1.5 - 0.25);
	vec3 col = c.rgb * tint * vec3(0.62, 0.66, 0.78);
	col = mix(col, turned * (0.35 + 2.0 * dot(c.rgb, vec3(0.3, 0.6, 0.1))), t) * (0.84 + 0.32 * fract(luck * 7.3));
	vec3 n = normalize(face);
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// a beech leaf is thin: what light it doesn't throw back goes through, yellow-green
	vec3 glow = shine * (0.55 + 0.9 * fract(luck * 3.7)) * mix(vec3(1.0), turned * 2.2, t);
	BACKLIGHT = glow;
	float under = smoothstep(0.15, -0.25, dot(normalize(CAMERA_POSITION_WORLD - at), vec3(0.0, 1.0, 0.0)));      // one looks up at it: then the sky stands behind
	vec3 thrown = col * from_sky(n, COLOR.r);
	vec3 passed = (0.35 + 1.6 * c.g) * glow * (sky_up * 0.55 + sun_in * 0.16) * COLOR.r;
	EMISSION = mix(thrown + passed * 0.35, thrown * 0.45 + passed, under);
	ROUGHNESS = 1.0;
	FOG = hazy(at, CAMERA_POSITION_WORLD);
}

void light() {
	float way = dot(NORMAL, LIGHT);
	float side = smoothstep(0.10, -0.15, dot(NORMAL, VIEW) * sign(way));      // the sun stands on the other side of the leaf
	float towards = pow(max(dot(-LIGHT, VIEW), 0.0), 4.0);      // one looks right into it
	vec3 front = vec3(clamp(abs(way) * 0.70 + 0.16, 0.0, 1.0));
	vec3 back = BACKLIGHT * (0.55 + 0.45 * abs(way)) * (1.0 + 1.1 * towards) * 1.6;
	DIFFUSE_LIGHT += mix(front, back, side) * ATTENUATION * LIGHT_COLOR / PI;
}
