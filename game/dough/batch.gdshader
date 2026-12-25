// Flour, water and crumbs in the trough. `state`: how thick it lies there, water in a gram of flour, water that stands on top, how much it was worked.
// `slid`: how far its picture has been pushed along. The mesh is a flat round net as wide as 1; everything is lifted here
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
#include "res://dough/dough.gdshaderinc"

uniform sampler2D state : filter_linear, repeat_disable;
uniform sampler2D slid : filter_linear, repeat_disable;
uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_enable;
uniform float bed[17];
uniform float reach = 0.16;
uniform float cells = 27.0;
const float TILE = 0.24;

varying vec2 on;            // where it is, metres
varying vec2 at;            // and in the picture
varying vec4 st;
varying vec3 out_x;         // the vessel's own axes, as the eye sees them
varying vec3 out_z;

float floor_at(vec2 p) {
	float t = min(length(p) / reach, 1.0) * 16.0;
	int i = int(min(t, 15.0));
	return mix(bed[i], bed[i + 1], t - float(i));
}

vec2 spot(vec2 p) {
	return (p / reach * 0.5 * (cells - 1.0) + 0.5 * cells) / cells;
}

float top(vec2 p) {
	vec4 s = textureLod(state, spot(p), 0.0);
	return floor_at(p) + s.r + s.b;
}

float lumpy(float wet, float k) {
	return smoothstep(0.06, 0.30, wet) * (1.0 - 0.9 * smoothstep(0.35, 1.0, k)) * (1.0 - 0.8 * smoothstep(0.75, 1.1, wet));
}

void vertex() {
	vec2 p = VERTEX.xz * reach;
	st = textureLod(state, spot(p), 0.0);
	on = p;
	at = p / TILE + textureLod(slid, spot(p), 0.0).rg / TILE + 0.5;
	float l = textureLod(paint, at, 1.0).a - 0.42;
	float y = top(p) + 0.016 * l * lumpy(st.g, st.a) * smoothstep(0.0, 0.012, st.r) * (1.0 - smoothstep(0.0, 0.002, st.b));
	float e = reach * 2.0 / cells;
	NORMAL = normalize(vec3(top(p - vec2(e, 0.0)) - top(p + vec2(e, 0.0)), 2.0 * e, top(p - vec2(0.0, e)) - top(p + vec2(0.0, e))));
	VERTEX = vec3(p.x, y, p.y);
	out_x = (VIEW_MATRIX * MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz;
	out_z = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz;
}

void fragment() {
	vec4 p = texture(paint, at);
	const float w = 3.0 / 256.0;
	float lx = texture(paint, at + vec2(w, 0.0)).a - texture(paint, at - vec2(w, 0.0)).a;
	float ly = texture(paint, at + vec2(0.0, w)).a - texture(paint, at - vec2(0.0, w)).a;
	if (st.r + st.b * 3.0 < 0.0006 + 0.0026 * (1.0 - p.a)) {                 // a thin rest is only a scattering
		discard;
	}
	float worked = st.a;
	float wet = st.g + (p.a - 0.45) * 0.55 * (1.0 - worked) * smoothstep(0.0, 0.15, st.g);      // it never drinks evenly
	float doughy = smoothstep(0.10, 0.26, wet);
	float fine = dot(p.rgb, vec3(0.333));
	vec3 dry = FLOUR * (0.86 + 0.42 * (fine - 0.55)) * (0.94 + 0.12 * p.a);
	vec3 c = dough_skin(p, 0.0, 0.35 * smoothstep(0.75, 0.45, wet), 0.8);
	c *= 1.0 - 0.45 * (1.0 - smoothstep(0.22, 0.52, p.a)) * lumpy(st.g, worked);      // between the crumbs it is dark
	c *= mix(1.0, 0.80, smoothstep(0.55, 1.1, wet));                          // the wetter the darker
	c = mix(dry, c, doughy);
	float pool = smoothstep(0.0002, 0.0014, st.b);
	c = mix(c, mix(c * vec3(0.66, 0.62, 0.55), vec3(0.50, 0.46, 0.38), smoothstep(0.0, 0.02, st.b) * 0.6), pool);
	ALBEDO = c;
	ROUGHNESS = mix(mix(0.9, 0.55, doughy), 0.08, pool);
	SPECULAR = mix(mix(0.05, 0.14, doughy) + 0.25 * smoothstep(0.7, 1.1, wet), 0.55, pool);
	float bump = mix(mix(0.15, 1.75, doughy * (1.0 - 0.0 * worked)), 0.0, pool);
	NORMAL = normalize(NORMAL - (out_x * lx + out_z * ly) * bump);
}
