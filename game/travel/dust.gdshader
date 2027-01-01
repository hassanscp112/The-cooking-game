// Dust from under hooves and wheels: a small cloud that spreads, sinks a little into the wind and is gone. See dust.gd
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "res://look/evening.gdshaderinc"
uniform sampler2D grit : filter_linear, repeat_enable;
uniform vec3 colour : source_color = vec3(0.62, 0.50, 0.36);
varying float life;
varying float much;
varying float own;
varying vec3 light;
varying vec4 far;

void vertex() {
	life = INSTANCE_CUSTOM.x;
	much = INSTANCE_CUSTOM.y;
	own = INSTANCE_CUSTOM.z;
	float wide = MODEL_MATRIX[0].x;
	vec3 w = MODEL_MATRIX[3].xyz;
	float a = own * 6.2832 * 3.0;
	float out_ = 1.0 - pow(1.0 - life, 2.5);
	w += vec3(cos(a), 0.0, sin(a)) * out_ * wide * 0.7;
	w.y += wide * 0.35 + out_ * wide * 0.9;
	light = from_sky(vec3(0.0, 1.0, 0.0)) * 0.55 + sun_light * (0.22 * sun_sees(w)) + from_fire(w, vec3(0.0, 1.0, 0.0), 1.0, 1.0) * 0.5;
	light = mix(vec3(dot(light, vec3(0.3, 0.5, 0.2))), light, 0.45);      // dust has the colour of the earth, not of the sky
	far = air_to(w, CAMERA_POSITION_WORLD);
	vec4 v = VIEW_MATRIX * vec4(w, 1.0);
	v.xy += VERTEX.xy * wide * (0.35 + 0.65 * out_);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 q = (floor(UV * 18.0) + 0.5) / 18.0;
	float r = 1.0 - length(q - 0.5) * 2.0;
	float torn = texture(grit, q * 0.30 + vec2(own * 5.0, own * 3.0 + life * 0.05)).g;
	float a = clamp(r * 1.6 - (0.25 - torn * 0.6) * 1.8 - life * 0.45, 0.0, 1.0) * smoothstep(0.0, 0.10, life) * smoothstep(1.0, 0.35, life);
	ALBEDO = mix(colour * light * (0.85 + 0.35 * torn), far.rgb, far.a);
	ALPHA = floor(a * 5.0 + 0.5) / 5.0 * much;
}
