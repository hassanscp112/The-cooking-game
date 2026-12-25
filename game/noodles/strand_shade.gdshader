// The shadow of noodles on the table right under them: soft, and fainter the higher they are
shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
#include "res://noodles/strand.gdshaderinc"
uniform float floor_ = 0.0;
uniform float much = 1.0;
varying float dark;
varying float across;

void vertex() {
	float t = place_of(UV.y);
	float n = floor(UV2.y + 0.5);
	vec3 d;
	vec4 q = strand(n, COLOR.rgb * 2.0 - 1.0, COLOR.a, t, d);
	vec3 p = (MODEL_MATRIX * vec4(q.xyz, 1.0)).xyz;
	d = mat3(MODEL_MATRIX) * d;
	float up = max(p.y - floor_ - thick * 0.5, 0.0);
	vec2 w = vec2(-d.z, d.x);
	float lies = length(w) / max(length(d), 1e-5);              // what hangs straight down falls on one spot, all of it: there it must not add up to a black hole
	w = length(w) > 1e-5 ? normalize(w) : vec2(1.0, 0.0);
	float half_ = (thick * 0.5 * body(t, COLOR.a) + 0.004 + up * 0.10) * step(n + 0.5, drawn) * step(-5.0, q.w);
	across = UV.x;
	dark = 0.55 * much * exp(-up * 9.0) / (1.0 + 0.10 * drawn) * mix(0.05, 1.0, lies * lies);
	VERTEX = vec3(p.x + w.x * UV.x * half_ - up * 0.10, floor_ + 0.0014, p.z + w.y * UV.x * half_);
}

void fragment() {
	ALBEDO = vec3(0.012, 0.007, 0.004);
	ALPHA = dark * (1.0 - smoothstep(0.55, 1.0, abs(across)));
}
