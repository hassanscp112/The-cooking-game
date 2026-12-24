// The face in the hood: dots of light in the dark, each one a small coal of its own. It is not lit, it is the light.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform sampler2D faces : source_color, filter_nearest, repeat_disable;
uniform vec2 cells = vec2(14.0, 13.0);       // one picture with its dark rim
uniform vec2 sheet = vec2(2.0, 6.0);         // moments side by side, faces below each other
uniform vec2 which = vec2(0.0);
uniform float lit : hint_range(0.0, 1.0) = 0.0;   // how many of the dots have caught fire
uniform float power = 0.85;

float rnd(vec2 p) {
	return fract(52.9829189 * fract(dot(p + 7.0, vec2(0.06711056, 0.00583715))));
}

void fragment() {
	vec2 q = UV * cells;
	vec2 cell = floor(q);
	vec3 c = textureLod(faces, (which * cells + cell + 0.5) / (sheet * cells), 0.0).rgb;
	float mine = rnd(cell);
	float alive = 0.82 + 0.18 * sin(TIME * (2.0 + 3.0 * mine) + mine * 40.0);
	if (max(c.r, max(c.g, c.b)) < 0.01 || mine * 0.98 >= lit) {
		discard;
	}
	ALBEDO = c * power * alive;
}
