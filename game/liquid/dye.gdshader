// One step of the soup's own movement, drawn into a small picture that holds its colours (rgb) and its grain (a).
// Each corner of a coarse net looks back to where its bit of soup came from. That is all a phone has to work out:
// the net's corners do the thinking, the dots only copy.
shader_type canvas_item;
render_mode blend_disabled, unshaded;

uniform sampler2D before : filter_linear, repeat_disable;
uniform sampler2D grit : filter_linear, repeat_enable;
uniform float cell = 0.0078125;          // one dot of the picture
uniform float dt = 0.0333;
uniform float turn = 0.0;                // the whole pot going round, radians a second
uniform vec4 eddies[8];                  // x, y, turn, size
uniform vec4 spoon = vec4(9.0, 9.0, 0.0, 0.0);     // x, y, and how fast it moves
uniform vec4 spoon_b = vec4(9.0, 9.0, 0.0, 0.0);   // a second one
uniform vec4 wells[5];                   // x, y, push, size: hot soup comes up here and spreads
uniform vec4 drops[6];                   // x, y, size, strength
uniform vec4 drop_colours[6];
uniform int drop_count = 0;
uniform vec3 goal = vec3(0.5);           // the colour when all is mixed
uniform float blend = 0.0;               // how fast it gets there
uniform float fresh = 0.03;              // new grain, so that even one-coloured soup shows how it moves
uniform vec2 shift = vec2(0.0);
uniform float fill = 0.0;                // 1: start again with one colour

varying vec2 here;

vec2 round_it(vec2 p, vec4 a) {
	vec2 s = p - a.xy;
	float e = exp(-dot(s, s) / 0.055);
	float c = (a.z * s.y - a.w * s.x) * e;
	return vec2(a.z * e - 2.0 * s.y / 0.055 * c, a.w * e + 2.0 * s.x / 0.055 * c);
}

vec2 flow(vec2 p) {
	float r2 = min(dot(p, p), 1.0);
	float w = 1.0 - r2 * r2;
	vec2 v = vec2(p.y, -p.x) * turn * (1.0 - 0.75 * r2 * r2);
	for (int i = 0; i < 8; i++) {
		vec2 d = p - eddies[i].xy;
		v += vec2(d.y, -d.x) * eddies[i].z * exp(-dot(d, d) / max(eddies[i].w * eddies[i].w, 1e-4)) * w;
	}
	v += round_it(p, spoon) + round_it(p, spoon_b);
	for (int i = 0; i < 5; i++) {
		vec2 d = p - wells[i].xy;
		v += d * wells[i].z * exp(-dot(d, d) / max(wells[i].w * wells[i].w, 1e-4)) * w;
	}
	return v - p * max(dot(v, p), 0.0) * r2;             // nothing goes through the wall
}

void vertex() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 half_way = p - flow(p) * dt * 0.5;
	here = p - flow(half_way) * dt;
}

vec4 sharp(vec2 uv) {                                      // a copy that keeps thin streaks thin
	vec2 q = uv / cell - 0.5;
	vec2 f = fract(q);
	vec2 c = (floor(q) + 0.5) * cell;
	vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f));
	vec2 w1 = 1.0 + f * f * (-2.5 + 1.5 * f);
	vec2 w2 = f * (0.5 + f * (2.0 - 1.5 * f));
	vec2 w3 = f * f * (-0.5 + 0.5 * f);
	vec2 w12 = w1 + w2;
	vec2 u12 = c + cell * w2 / w12;
	vec2 u0 = c - cell;
	vec2 u3 = c + cell * 2.0;
	vec4 s = textureLod(before, vec2(u12.x, u0.y), 0.0) * (w12.x * w0.y)
		+ textureLod(before, vec2(u0.x, u12.y), 0.0) * (w0.x * w12.y)
		+ textureLod(before, u12, 0.0) * (w12.x * w12.y)
		+ textureLod(before, vec2(u3.x, u12.y), 0.0) * (w3.x * w12.y)
		+ textureLod(before, vec2(u12.x, u3.y), 0.0) * (w12.x * w3.y);
	return s / (w12.x * w0.y + w0.x * w12.y + w12.x * w12.y + w3.x * w12.y + w12.x * w3.y);
}

void fragment() {
	vec2 p = here / max(1.0, length(here));                 // beyond the wall: the colour at the wall
	vec4 c = sharp(p * 0.5 + 0.5);
	float g = textureLod(grit, UV * 1.7 + shift, 0.0).g;
	c = mix(c, vec4(goal, 0.5), fill);
	c.rgb += (goal - c.rgb) * blend;
	c.a += (0.5 - c.a) * 0.02 + (g - 0.5) * fresh;
	vec2 me = UV * 2.0 - 1.0;
	for (int i = 0; i < drop_count; i++) {
		float d = length(me - drops[i].xy);
		float in_it = smoothstep(drops[i].z, drops[i].z * 0.55, d + (g - 0.5) * drops[i].z * 0.9) * drops[i].w;
		c.rgb = mix(c.rgb, drop_colours[i].rgb, in_it);
	}
	c.rgb += (fract(52.9829189 * fract(dot(FRAGCOORD.xy + shift * 977.0, vec2(0.06711056, 0.00583715)))) - 0.5) / 255.0;       // or small differences would never fade
	COLOR = clamp(c, 0.0, 1.0);
}
