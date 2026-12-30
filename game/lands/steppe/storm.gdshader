// One storm far away over the plain: its cloud is a picture (storm.png, tools/art/lands/steppe_sky.py), the rain that hangs under it, the bow in the rain and the glow of lightning are made here.
// The sheet goes along with the eye and stands behind all land. It is drawn right after the sky.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

#include "res://lands/light.gdshaderinc"
uniform sampler2D sheet : filter_linear_mipmap, repeat_disable;
uniform float storm = 0.0;                                    // how much of it is there
uniform vec2 middle = vec2(0.906, -0.423);                    // where it stands
uniform vec3 cloud = vec3(0.9);
uniform vec3 under = vec3(0.4);
uniform float day = 1.0;
uniform float flash = 0.0;                                    // sheet lightning, deep in the cloud
uniform vec2 flash_at = vec2(0.0, 0.3);
const vec2 WIDE = vec2(0.9817, 0.7854);                       // 56 degrees to both sides, 45 up
const float FOOT = 0.142;                                     // how high the cloud's belly hangs, in radians
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 way = normalize(at - (CAMERA_POSITION_WORLD - land_at));
	float side = atan(dot(way.xz, vec2(-middle.y, middle.x)), dot(way.xz, middle));
	float up = asin(clamp(way.y, -1.0, 1.0));
	vec3 low = air + air_glow * pow(max(dot(normalize(vec3(way.x, 0.0, way.z)), sun_to), 0.0), 4.0);
	vec4 c = texture(sheet, vec2(side / WIDE.x * 0.5 + 0.5, 1.0 - up / WIDE.y));
	c.a = floor(c.a * 5.0 + 0.5) / 5.0 * step(0.0, up);
	vec3 right = normalize(vec3(-way.z, 0.0, way.x));
	vec3 over = normalize(cross(right, way));
	over *= sign(over.y + 1e-4);
	vec2 f = c.rg * 2.0 - 1.0;
	vec3 face = normalize(right * f.x + over * f.y - way * sqrt(max(1.0 - dot(f, f), 0.02)));
	float lit = clamp(dot(face, sun_to) * 0.62 + 0.42, 0.0, 1.0);
	float thin = 1.0 - c.b;
	float high = clamp((up - FOOT) / 0.45, 0.0, 1.0);
	vec3 dark = under * mix(vec3(0.24, 0.29, 0.36) * (1.5 - 0.5 * day), vec3(0.80), smoothstep(0.02, 0.85, high));
	vec3 col = mix(dark, cloud * mix(0.30, 1.0, high), floor(lit * mix(0.16, 1.0, thin) * 8.0 + 0.5) / 8.0);
	col = mix(col, low, 0.05 + 0.16 * exp(-max(up, 0.0) * 9.0));
	float a = c.a;
	// rain: curtains that hang out of the belly, slant with the wind and wander slowly. Some end before they reach the land
	float s = side + (FOOT - up) * 0.55;
	float veil = textureLod(drifting, vec2(s * 0.62 + TIME * 0.0011, 0.21), 0.0).r * 0.65 + textureLod(drifting, vec2(s * 2.3 + TIME * 0.0024, 0.63), 0.0).r * 0.35;
	float hair = textureLod(drifting, vec2(s * 11.0 + TIME * 0.006, 0.37 + up * 0.35), 0.0).r;
	float reach = smoothstep(0.86, 0.50, abs(side - 0.05) + (veil - 0.5) * 0.3);
	float rain = (0.94 + 0.06 * smoothstep(0.36, 0.62, veil + (hair - 0.5) * 0.20)) * reach;
	float down = clamp((FOOT + 0.014 - up) / FOOT, 0.0, 1.0);
	rain *= smoothstep(0.0, 0.08, down) * (1.0 - 0.22 * smoothstep(0.56, 0.36, veil) * down);
	rain = floor(rain * 8.0 + 0.5) / 8.0;
	vec3 wet = mix(under * vec3(0.24, 0.29, 0.37), low * 0.72, 0.05 + 0.34 * down * down + 0.24 * smoothstep(0.70, 0.30, veil + (hair - 0.5) * 0.35));
	// the bow stands 42 degrees round the point across from the sun, and only where rain hangs in sunlight
	float off = degrees(acos(clamp(dot(way, -sun_to), -1.0, 1.0)));
	float hue = (off - 40.4) / 1.9;
	float band = smoothstep(0.0, 0.25, hue) * smoothstep(1.0, 0.75, hue);
	float h = floor(clamp(hue, 0.0, 0.999) * 6.0) / 5.0;      // from violet inside to red outside
	vec3 bow = clamp(vec3(abs(h * 1.55 - 0.42) * 1.35, 1.15 - abs(h - 0.55) * 2.1, 1.25 - h * 1.9), 0.0, 1.0);
	float shine = day * smoothstep(0.02, 0.20, sun_to.y) * storm;
	float wall = max(rain, c.a * smoothstep(0.55, 0.0, high) * 0.7);
	col = mix(wet, col, a);
	a = max(a, rain);
	col += bow * sun_light * band * shine * wall * 0.12;
	col += sun_light * smoothstep(41.0, 24.0, off) * shine * wall * 0.022;
	vec2 to = (vec2(side, up) - flash_at) / vec2(0.30, 0.16);
	float near_it = clamp(0.45 - 0.95 * dot(f, to / (length(to) + 0.15)), 0.0, 1.0);      // the billows that look towards it catch it, the others stay dark
	col += vec3(0.40, 0.48, 0.60) * flash * mix(1.0, 0.4, day) * floor(exp(-dot(to, to)) * mix(near_it, 0.7, exp(-dot(to, to) * 5.0)) * mix(0.35, 1.0, thin) * 9.0 + 0.5) / 9.0 * c.a;
	ALBEDO = col;
	ALPHA = a * storm;
}
