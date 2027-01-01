// Steam: soft puffs in big dots, all from the clock. In the house it rises from where it is made, bends to the hole in the ridge and thins out; over the roof the
// wind takes it. Custom data of a puff: when it was born (r), how thick it is (g), how wide (b), and how strongly the day (rather than a lamp) lights it (a).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;

#include "../../look/evening.gdshaderinc"
#include "../../shops/rest.gdshaderinc"
uniform sampler2D grit : filter_linear, repeat_enable;
uniform vec3 way_out = vec3(0.0);            // where it all goes (in the world); y 0: nowhere, it is outside
uniform float lamps = 1.0;
uniform float open = 1.0;
varying float life;
varying float seen;
varying float own;
varying vec3 light;
varying vec3 at;

void vertex() {
	own = INSTANCE_CUSTOM.r;
	vec3 w = MODEL_MATRIX[3].xyz;
	float s = INSTANCE_CUSTOM.b;
	if (way_out.y > 0.5) {
		life = fract(TIME * 0.105 + own);
		float up = life * (way_out.y - w.y) * 0.94;
		w.xz = mix(w.xz, way_out.xz, smoothstep(0.25, 1.0, life) * 0.85) + vec2(sin(life * 7.0 + own * 11.0), cos(life * 6.0 + own * 17.0)) * 0.20 * life;
		w.y += up;
		s *= 0.45 + life * 1.25;
		vec3 day = day_in(sky_up, sky_down, sun_light) * open;
		light = day * (0.10 + 0.55 * INSTANCE_CUSTOM.a * (0.5 + life)) + vec3(0.62, 0.45, 0.28) * lamps * (0.9 - 0.4 * life) + 0.03;
		light *= rest(light) * 0.72;
	} else {
		life = fract(TIME * 0.12 + own);
		float gust = 0.8 + 0.35 * sin(TIME * 0.21 + w.x * 0.07);
		w.y += life * 2.6;
		w.x += life * life * 2.0 * gust + sin(life * 8.0 + own * 9.0) * 0.12 * life;
		w.z += life * life * 0.7 + cos(life * 6.0 + own * 5.0) * 0.12 * life;
		s *= 0.5 + life * 1.8;
		light = from_sky(vec3(0.0, 1.0, 0.0)) * 1.15 + sun_light * 0.35;
	}
	at = w;
	vec4 v = VIEW_MATRIX * vec4(w, 1.0);
	seen = INSTANCE_CUSTOM.g * smoothstep(0.5, 1.7, length(v.xyz));
	v.xy += VERTEX.xy * s;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 q = (floor(UV * 22.0) + 0.5) / 22.0;
	float r = 1.0 - length(q - 0.5) * 2.0;
	float torn = texture(grit, q * 0.30 + vec2(own * 7.0, own * 3.0 + TIME * 0.025)).g;
	float a = clamp(r * 1.7 - (0.42 - torn) * 1.3, 0.0, 1.0) * smoothstep(0.0, 0.14, life) * smoothstep(1.0, 0.5, life);
	ALBEDO = keep(vec3(0.86, 0.87, 0.85) * light * (0.80 + 0.45 * torn));
	ALPHA = floor(a * 6.0 + 0.5) / 6.0 * seen;
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
