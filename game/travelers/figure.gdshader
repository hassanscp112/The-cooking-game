// The travelers' skin and cloth. The same plain light as everything else, but whatever rises above the lamps is swallowed by the dark.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

uniform sampler2D paint : source_color, filter_nearest, repeat_disable;
uniform float dark_from = 100.0;      // from this height on it gets darker
uniform float dark_to = 101.0;        // and here it is gone
uniform vec3 glow_at = vec3(0.0);     // the lit counter throws warm light back up at whoever leans over it: where from (world),
uniform vec3 glow : source_color = vec3(1.0, 0.62, 0.32);
uniform float glow_power = 0.0;       // how much,
uniform float glow_reach = 0.9;       // and how far
varying float high;
varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	high = place.y;
}

void fragment() {
	float g = smoothstep(dark_from, dark_to, high);
	vec2 q = floor(FRAGCOORD.xy);
	float cell = fract((q.x + 2.0 * mod(q.y, 2.0)) * 0.25 + mod(floor(q.y * 0.5) + floor(q.x * 0.5), 2.0) * 0.125);
	if (g * 1.02 > cell + 0.5 * (1.0 - g)) {
		discard;
	}
	ALBEDO = texture(paint, UV).rgb * (1.0 - g) * (1.0 - g);
	if (glow_power > 0.0) {
		vec3 d = glow_at - place;
		float far = length(d) / glow_reach;
		float lit = max(0.0, dot(normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), normalize(d)) * 0.7 + 0.3);
		EMISSION = ALBEDO * glow * glow_power * lit / (1.0 + far * far * far * far);
	}
}
