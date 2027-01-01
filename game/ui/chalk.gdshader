// Chalk on slate: a little thinner where the stone is rough. One such place is one dot of the small picture.
// Never holes one can see through: these are words, and they are read from far away.
shader_type canvas_item;
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 c = floor(at * 0.5);
	float n = fract(52.9829189 * fract(dot(c, vec2(0.06711056, 0.00583715))));
	float m = fract(sin(dot(floor(c / 3.0), vec2(12.9898, 78.233))) * 43758.5453);
	COLOR.a *= mix(1.0, 0.86, step(0.84, n)) * mix(0.96, 1.0, m);
}
