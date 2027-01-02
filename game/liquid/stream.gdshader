// Falling soup. The net is one long sleeve; every ring of it hangs on a drop that really falls (stream.gd), so the stream bends,
// thins out and breaks off by itself. Drawn after the ink: something this thin would be all outline.
shader_type spatial;
render_mode cull_back, specular_disabled, depth_draw_always, shadows_disabled;
const int KNOTS = 36;
uniform vec4 knots[36];              // xyz, half width
uniform vec4 shape[36];              // half depth, when it left the lip, how full, how long ago that is
uniform vec3 across = vec3(1.0, 0.0, 0.0);
uniform vec3 colour = vec3(0.6, 0.3, 0.1);
uniform sampler2D grit : filter_linear, repeat_enable;
uniform vec3 lamp : source_color = vec3(1.0, 0.72, 0.42);
uniform float cloud = 0.6;
uniform float murk = 200.0;          // how soon one can't see into it any more, 1 / metres
uniform float chalk = 0.0;           // milky with starch: white all through
uniform vec4 grain = vec4(0.0);      // rgb and how many of them: rice or lentils that come down with it
#include "res://liquid/wet.gdshaderinc"
varying vec3 at;
varying vec3 n_;
varying vec2 run;
varying vec2 half_;
varying float age;
varying vec3 broad;

void vertex() {
	int i = int(UV.y + 0.5);
	int a = max(i - 1, 0);
	int b = min(i + 1, KNOTS - 1);
	vec3 along = knots[b].xyz - knots[a].xyz;
	along = length(along) > 1e-5 ? normalize(along) : vec3(0.0, -1.0, 0.0);
	vec3 w = normalize(across - along * dot(across, along));
	vec3 d = cross(along, w);
	float s = sin(UV.x);
	float c = cos(UV.x);
	// from high up a stream gets as thin as a thread: it never gets thinner than two pixels of the picture, or one wouldn't see it
	float pixel = 2.0 * distance(CAMERA_POSITION_WORLD, knots[i].xyz) / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float least = min(pixel * 1.15, 0.007) * smoothstep(0.0002, 0.0012, knots[i].w);
	age = shape[i].w;
	// on its way down it pulls itself together into beads, and they fall with it
	float beads = (sin(shape[i].y * 97.0) * 0.6 + sin(shape[i].y * 151.0 + 1.3) * 0.4) * 0.30 * smoothstep(0.06, 0.32, age);
	float half_w = max(knots[i].w * (1.0 + beads), least);
	float half_d = max(shape[i].x * (1.0 + beads), least);
	half_ = vec2(half_w, half_d);
	broad = w;
	vec3 q = knots[i].xyz + w * c * half_w + d * s * half_d;
	n_ = normalize(w * c / max(half_w, 1e-4) + d * s / max(half_d, 1e-4));
	at = q;
	run = vec2(UV.x / 6.28318, shape[i].y);
	VERTEX = q;                       // the node stands at the world's zero point
	NORMAL = n_;
}

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	vec3 n = normalize(n_);
	float g = texture(grit, vec2(run.x * 0.5, run.y * 1.6)).g;
	float g2 = texture(grit, vec2(run.x * 0.5 + 0.02, run.y * 1.6 + 0.015)).g;
	n = normalize(n + (g2 - g) * 1.1 * normalize(cross(n, vec3(0.0, 1.0, 0.0)) + vec3(1e-4)));
	float face = clamp(dot(n, v), 0.0, 1.0);
	vec3 col = colour * colour * (0.6 + 0.4 * colour) * vec3(1.0, 0.95, 0.88);      // the same as its top in the pot has. Brighter, and a brown broth fell down as orange as a lamp
	col *= mix(1.30, 1.0, cloud) + (g - 0.5) * 0.45;        // lit through from behind where it is clear
	col = mix(col, vec3(0.80, 0.79, 0.74) * (0.90 + (g - 0.5) * 0.3), chalk);      // what washing took off the rice comes down as white as it is in the bowl
	// a sheet is thick at both edges and a thin skin between them
	col = calm_colour(col, 1.0 - smoothstep(0.12, 0.42, cloud));
	float sheet = smoothstep(1.4, 3.0, half_.x / max(half_.y, 1e-4));
	float rim = abs(cos(run.x * 6.28318));
	float chord = 2.0 * mix(half_.y, half_.x, abs(dot(v, broad))) * face * mix(1.0, 0.45 + 1.3 * rim * rim * rim, sheet);
	float full = 1.0 - exp(-max(chord, 0.0) * murk * 1.8);
	float bent = 1.0 - smoothstep(0.15, 0.60, face);         // at its edges it bends what is behind it: they are dark
	col *= mix(1.0, 0.50, bent);
	vec2 g_at = vec2(run.x * 9.0, run.y * 120.0);
	vec2 which = floor(g_at + vec2(0.0, 0.5 * mod(floor(g_at.x), 2.0)));
	float luck = fract(sin(dot(mod(which, vec2(9.0, 997.0)), vec2(12.9898, 78.233))) * 43758.5453);
	float here = step(luck, grain.a) * (1.0 - smoothstep(0.30, 0.46, length(fract(g_at + vec2(0.0, 0.5 * mod(floor(g_at.x), 2.0))) - 0.5)));
	col = mix(col, grain.rgb * (0.45 + 0.55 * smoothstep(0.1, 0.6, face)), here);
	vec4 m = mirror(n, v, 1.0);
	float ropes = texture(grit, vec2(run.x * 1.5 + 0.3, run.y * 0.55)).b;      // it falls in strands, light runs down along them
	n = normalize(n + broad * (ropes - 0.5) * 1.5);
	float streak = smoothstep(0.80, 0.97, dot(n, normalize(v + vec3(0.0, 0.9, 0.0) + cross(v, vec3(0.0, 0.5, 0.0)))));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = min(col, vec3(1.0));
	streak *= 1.0 - here;
	EMISSION = lamp * (streak * 0.34 * smoothstep(0.30, 0.70, g) + smoothstep(0.60, 0.78, ropes) * 0.10 * face + m.x * 0.40) + col * 0.07;
	float clear = 1.0 - smoothstep(0.12, 0.42, cloud);           // water: only its edges, its ripples and what glints on it can be seen
	float edge = 1.0 - smoothstep(0.20, 0.75, face);
	ALBEDO *= mix(1.0, 0.55 + 0.5 * edge, clear);
	EMISSION = mix(EMISSION, lamp * (streak * 0.75 * smoothstep(0.35, 0.75, g) + m.x * 0.8) + vec3(0.10, 0.12, 0.13) * smoothstep(0.55, 0.8, g), clear);
	ALPHA = mix(clamp(max(full, max(here, bent * 0.55)) + streak * g * 0.5 + m.x * 0.5, 0.0, 1.0), here + clamp(0.26 + 0.40 * edge + 0.7 * streak * g + 0.35 * smoothstep(0.52, 0.75, g), 0.0, 0.92), clear);
	float out_ = smoothstep(-0.017, -0.001, age);               // inside the vessel it comes out of the soup there, without an edge
	ALPHA *= out_ * out_;
	EMISSION *= smoothstep(-0.006, 0.016, age);
}

void light() {
	vec3 lamp_is = mix(LIGHT_COLOR, vec3(dot(LIGHT_COLOR, vec3(0.42, 0.50, 0.08))), 0.42 * smoothstep(0.12, 0.30, cloud));      // as in the pot: by lamplight alone every broth was red
	DIFFUSE_LIGHT += lamp_is * ATTENUATION * clamp(dot(NORMAL, LIGHT) * 0.6 + 0.4, 0.0, 1.0) / PI;
}
