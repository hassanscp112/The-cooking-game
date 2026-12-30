// The clay oven. Outside it stands in the evening like the rest of the place. Inside, its own fire lights it,
// and its ceiling tells how hot it is: cold it is black with soot, hot the soot burns off and the clay goes pale, from the top down.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

#include "res://look/evening.gdshaderinc"
#include "res://look/carved.gdshaderinc"
uniform sampler2D paint : source_color, filter_nearest_mipmap, repeat_disable;
uniform float hot = 0.0;                          // 0 cold .. 1 as hot as it gets
uniform float burns = 0.0;                        // how much fire is in it
uniform float ashes = 0.0;                        // how much glows in the ash hole under the mouth
uniform vec3 blaze = vec3(-0.24, 0.11, -0.02);    // where that fire is, inside
varying vec3 p;
varying vec3 at;
varying vec3 n_;

void vertex() {
	p = VERTEX;
	n_ = NORMAL;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	carved_p = carved_at(VERTEX);
	carved_n = carved_side(NORMAL);
}

void fragment() {
	vec3 c = carve(texture(paint, UV).rgb, carved_p, carved_n);
	float inside = smoothstep(1.17, 1.04, length(p / vec3(0.46, 0.39, 0.48)));
	vec3 face = mat3(INV_VIEW_MATRIX) * NORMAL;
	float grey = dot(c, vec3(0.3, 0.59, 0.11));
	float clean = hot * 1.25 - 0.10;                                       // the soot goes where the dome is higher than this
	float sooty = 1.0 - smoothstep(-0.05, 0.05, (p.y / 0.38 - (1.0 - clean)) + (sqrt(grey) - 0.55) * 0.55);
	sooty *= step(0.012, p.y) * (1.0 - smoothstep(0.40, 0.50, p.z) * 0.4);
	vec3 room = mix(c, c * 0.045 + vec3(0.004, 0.003, 0.003), sooty);
	vec3 to = blaze - p;
	float d2 = dot(to, to);
	float nl = clamp(dot(normalize(n_), to) / sqrt(d2 + 0.004) * 0.75 + 0.25, 0.0, 1.0);
	float flick = 0.88 + 0.08 * sin(TIME * 7.0) + 0.06 * sin(TIME * 17.0 + 2.0 * sin(TIME * 3.0));
	vec3 light = vec3(1.0, 0.40, 0.13) * burns * flick * nl * 0.38 / (0.045 + d2);
	light = light / (1.0 + 0.30 * light.r);                                 // near the flames it gets no yellower than this
	light += vec3(1.0, 0.36, 0.10) * (0.10 * burns + 0.26 * hot);          // and what the walls throw at each other
	float out_ = smoothstep(0.62, 0.40, p.z);
	vec3 in_light = room * light * out_ * COLOR.g;
	// the mouth's own rim and shelf catch some of it
	vec3 q = vec3(0.0, 0.10, 0.36) - p;
	float lip = burns * smoothstep(0.42, 0.75, p.z + 0.06) * clamp(dot(normalize(n_), normalize(q)) * 0.8 + 0.2, 0.0, 1.0) * 0.028 / (0.05 + dot(q, q)) * step(-0.12, p.y);
	lip *= 1.0 + 7.0 * step(abs(p.x), 0.225) * step(p.y, 0.275) * smoothstep(0.66, 0.50, p.z);      // most of it the walls of the mouth
	vec3 evening_ = c * COLOR.g * (from_sky(face) + from_fire(at, face, 0.85, 0.0));
	vec3 pit = vec3(0.0, -0.285, 0.51) - p;
	float under = ashes * step(p.y, -0.055) * step(abs(p.x), 0.235) * step(0.24, p.z) * clamp(dot(normalize(n_), normalize(pit)) * 0.8 + 0.2, 0.0, 1.0) * 0.020 / (0.016 + dot(pit, pit));
	evening_ += sqrt(max(c, vec3(0.0))) * vec3(1.0, 0.34, 0.09) * under * (0.8 + 0.2 * flick);
	EMISSION = mix(evening_ + c * vec3(1.0, 0.42, 0.12) * lip * flick, in_light, inside);
	ALBEDO = mix(c * COLOR.g, room * 0.02, inside);
}
