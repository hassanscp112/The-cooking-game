// Rain a long way off: a dark flat-bellied cloud over one side of the land, and under it the rain hangs down in grey curtains while the sun shines here.
// A bent wall far behind everything (savanna.gd). UV.x along it, UV.y up. No lightning bolts, only now and then a slow glow deep inside.
shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float much = 0.4;                                    // 0: none, 0.4: a shower far away, 1: half of the sky is dark
uniform vec3 top = vec3(0.3);
varying vec3 at;

float grain(vec2 p) {
	return (textureLod(drifting, p, 0.0).r - 0.5) * 2.6;
}

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float x = clamp((UV.x - 0.5) / mix(0.50, 1.0, much) + 0.5, 0.0, 1.0);
	float y = UV.y;
	float t = TIME * 0.0012;
	float rim = smoothstep(0.0, 0.30, x) * smoothstep(1.0, 0.66, x);
	float big = grain(vec2(x * 0.55 + t, 0.21));
	float belly = 0.165 + 0.018 * big + 0.010 * grain(vec2(x * 2.6 + t * 2.0, y * 0.6 + 0.5));
	float lumps = grain(vec2(x * 1.1 + t, y * 0.85 + 0.13)) * 0.6 + grain(vec2(x * 3.1 + t, y * 2.6 + 0.4)) * 0.3 + grain(vec2(x * 8.0 + t, y * 7.0)) * 0.16 + grain(vec2(x * 21.0 + t, y * 17.0)) * 0.10;
	float high = mix(0.20, 1.05, much) * (0.55 + 0.45 * rim) + 0.16 * lumps;
	float cloud = smoothstep(belly - 0.012, belly + 0.022, y) * smoothstep(high, high - 0.16, y) * smoothstep(0.04, 0.42, rim + 0.30 * lumps);
	cloud *= smoothstep(0.0, 0.35, much);
	// the curtains: fine threads that lean with the wind, thick in some places and torn open in others
	float lean = x + (belly - y) * 0.10;
	float thick = smoothstep(-0.25, 0.45, grain(vec2(lean * 1.30 + t * 1.5, 0.63)) + 0.35 * grain(vec2(lean * 4.3 + t * 2.0, 0.11)) + (much - 0.45) * 0.9);
	float thread = 0.80 + 0.20 * grain(vec2(lean * 26.0 + t * 4.0, y * 1.3 + TIME * 0.05)) + 0.14 * grain(vec2(lean * 70.0, y * 2.1 + TIME * 0.09));
	float rain = thick * thread * rim * smoothstep(belly + 0.03, belly - 0.02, y) * mix(0.62, 0.92, y / belly) * smoothstep(0.0, 0.2, much);
	vec3 way = normalize(at - (CAMERA_POSITION_WORLD - land_at));
	float across = max(dot(-way.xz, sun_to.xz), 0.0);          // the sun stands at the other side: the wall of rain is lit from here
	float day = dot(sky_up, vec3(0.3, 0.4, 0.3));
	vec3 slate = vec3(0.330, 0.370, 0.420) * day;            // blue grey, the one cold colour over all the gold
	vec3 dark = slate * 0.92 + sun_light * 0.022 * across;
	float lit = clamp(0.06 + 0.42 * lumps + 1.05 * pow(clamp((y - belly) / max(high - belly, 0.1), 0.0, 1.0), 2.0), 0.0, 1.0);
	vec3 c = mix(dark, mix(top, air, 0.60) * 0.86 + sun_light * 0.13 * across, floor(lit * 16.0 + 0.5) / 16.0);
	float glow = smoothstep(0.80, 1.0, sin(TIME * 0.41) * sin(TIME * 0.173 + 1.3)) * much;
	c += vec3(0.26, 0.27, 0.30) * glow * smoothstep(0.35, 0.0, abs(x - 0.55 + 0.1 * big)) * lit * 0.5;
	vec3 r = mix(slate * 1.05, mix(slate, air, 0.45), 1.0 - y / belly) + sun_light * vec3(0.050, 0.040, 0.030) * across * thread;
	float a = cloud + rain * (1.0 - cloud);
	a = floor(a * 24.0 + 0.5) / 24.0;
	vec3 col = mix(r, c, cloud / max(cloud + rain * (1.0 - cloud), 0.001));
	vec3 low = air + air_glow * pow(max(dot(way, sun_to), 0.0), 4.0);
	ALBEDO = mix(col, low, 0.26 * exp(-y * 22.0) + 0.05);
	ALPHA = a * 0.96;
	if (a < 0.02) {
		discard;
	}
}
