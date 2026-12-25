// Charcoal in the manqal: photographed coal, black at first, then glowing from below, then grey with ash that the fan blows off again.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D ash : source_color, filter_nearest, repeat_enable;
uniform sampler2D state : filter_linear, repeat_disable;         // r glow, g ash, b how much coal, a flames; 16 by 4 patches
varying float high;
varying float who;
varying vec4 now;

void vertex() {
	high = COLOR.r;
	who = COLOR.g;
	now = textureLod(state, UV2, 0.0);
	float here = smoothstep(COLOR.b - 0.06, COLOR.b, now.b);
	VERTEX.y = mix(0.044, VERTEX.y, here);
}

void fragment() {
	vec3 c = texture(ash, UV).rgb;
	float light = dot(c, vec3(0.3, 0.59, 0.11));
	float dark = 1.0 - clamp(light * 3.0, 0.0, 1.0);
	float beat = 0.90 + 0.10 * sin(TIME * (1.2 + who) + who * 40.0);
	float h = now.r * (0.86 + 0.28 * who) * beat;
	// it glows deep down between the lumps first, and on top only when it is really hot
	float hot = clamp(h * 1.75 - high * 0.62 + dark * 0.34 - 0.30, 0.0, 1.0) * smoothstep(0.02, 0.30, now.r);
	float grey = clamp(now.g * 1.35 * smoothstep(0.15, 0.75, high + (0.5 - dark) * 0.5) - 0.15 + 0.2 * who * now.g, 0.0, 1.0);
	vec3 coal = c * vec3(0.30, 0.285, 0.29) * (0.6 + 0.8 * who) + 0.007;
	vec3 body = mix(coal, vec3(0.27, 0.255, 0.24) * (0.55 + light * 1.6), grey * 0.85);
	hot *= 1.0 - 0.72 * grey;
	vec3 fire = vec3(0.30, 0.018, 0.004) * smoothstep(0.08, 0.30, hot);
	fire = mix(fire, vec3(0.78, 0.10, 0.012), smoothstep(0.28, 0.48, hot));
	fire = mix(fire, vec3(1.0, 0.33, 0.035), smoothstep(0.50, 0.70, hot));
	fire = mix(fire, vec3(1.0, 0.68, 0.20), smoothstep(0.76, 0.95, hot));
	ALBEDO = body * (1.0 - 0.7 * smoothstep(0.2, 0.6, hot));
	EMISSION = fire + body * vec3(0.55, 0.16, 0.05) * now.r * 0.55;
}
