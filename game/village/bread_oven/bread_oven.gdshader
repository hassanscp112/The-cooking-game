// The village's bread oven and all that lies about it, one drawing. Two pictures: the colour, and how the skin looks in the frame of each thing
// (TANGENT its x, NORMAL its y). COLOR: r light of the day, g nothing yet, b how bright this one is among its kind,
// a: 0 the oven, 1 a thing, 0.5 the embers, 0.75 the wheat that hangs in the wind.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

#include "res://village/bread_oven/warmth.gdshaderinc"
uniform sampler2D paint : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform sampler2D skin : filter_linear_mipmap, repeat_disable;
uniform vec3 blaze = vec3(-0.30, 1.30, -0.34);         // the fire in there, at the back on the left: the bread bakes beside it
varying vec3 at;
varying vec3 p;
varying vec3 own_x;
varying vec3 own_y;

void vertex() {
	if (abs(COLOR.a - 0.75) < 0.1) {
		float low = max(2.75 - VERTEX.y, 0.0);
		VERTEX.xz += vec2(sin(TIME * 0.9) + 0.4 * sin(TIME * 2.3), cos(TIME * 0.7)) * 0.035 * low;
	}
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	p = VERTEX;
	own_x = TANGENT;
	own_y = NORMAL;
}

void fragment() {
	vec3 c = texture(paint, UV).rgb * COLOR.b;
	vec3 s = texture(skin, UV).rgb * 2.0 - 1.0;
	vec3 y = normalize(own_y);
	vec3 x = normalize(own_x - y * dot(own_x, y));
	vec3 n = normalize(x * s.x + y * s.y + cross(x, y) * s.z);       // in the oven's frame
	vec3 face = normalize(mat3(MODEL_MATRIX) * n);
	NORMAL = normalize(mat3(VIEW_MATRIX) * face);
	vec3 left = past_people(at);
	vec3 day = COLOR.r * left.x * from_sky(face) + left.y * soft_sun(at, face);
	vec3 out_ = c * (day + from_mouth(p, n));
	// inside, the fire lights it, and the hot walls each other
	vec3 to = blaze - p;
	float d2 = dot(to, to);
	float nl = clamp(dot(n, to) / sqrt(d2 + 0.01) * 0.75 + 0.25, 0.0, 1.0);
	float f = flicker();
	vec3 in_ = c * (vec3(1.0, 0.56, 0.23) * (1.75 * f * nl / (0.22 + d2 * 1.25)) + vec3(1.0, 0.50, 0.22) * 0.34);
	in_ = in_ / (1.0 + 0.30 * in_.r) * mix(0.85, 1.0, lamp_power);
	vec3 e = (p - vec3(0.0, 0.98, -0.08)) / vec3(1.22, 0.88, 1.20);
	float inside = max(smoothstep(1.10, 1.03, length(e)), smoothstep(0.52, 0.49, length(vec2(p.x, max(p.y - 1.12, 0.0)))) * smoothstep(1.88, 1.35, p.z) * step(0.7, p.z)) * step(0.955, p.y);
	vec3 shine = mix(out_, in_ + out_ * 0.12, inside);
	if (abs(COLOR.a - 0.5) < 0.1) {                                  // glow in the gaps, ash on top, and it wanders
		float dark = dot(c, vec3(0.4));
		vec2 q = floor(p.xz * 60.0) / 60.0;
		float beat = 0.5 + 0.5 * sin(q.x * 37.0 + q.y * 23.0 + TIME * 0.9 + 2.0 * sin(q.y * 41.0 + TIME * 0.37));
		float hot = clamp(1.05 - dark * 5.0 - 0.35 * max(n.y, 0.0) + 0.50 * beat + 0.2 * awake, 0.0, 1.0);
		shine = mix(c * 0.9, mix(vec3(0.55, 0.07, 0.015), vec3(1.0, 0.52, 0.12), smoothstep(0.5, 1.0, hot)), smoothstep(0.35, 0.6, hot));
	}
	EMISSION = shine;
	ALBEDO = c * COLOR.r * (1.0 - inside);
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
