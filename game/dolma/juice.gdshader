// What runs out from under the dolma when the pot comes off: sauce and fat, brown-red and shining, thicker near the heap
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx, cull_back, shadows_disabled;

uniform float reach = 0.1;           // how far it has run, metres from the middle
uniform float edge = 0.2;            // and where the tray ends
uniform float mine = 0.0;
uniform vec3 colour : source_color = vec3(0.52, 0.235, 0.075);

varying vec2 at;

void vertex() {
	at = VERTEX.xz;
}

void fragment() {
	vec2 p = floor(at * 700.0) / 700.0;
	float a = atan(p.y, p.x);
	float d = length(p);
	float far = reach * (1.0 + 0.055 * sin(a * 3.0 + mine) + 0.030 * sin(a * 5.0 + mine * 2.3) + 0.012 * sin(a * 11.0 - mine * 4.0));
	far = min(far, edge);
	if (d > far) {
		discard;
	}
	float deep = smoothstep(0.0, 0.035, far - d);
	vec3 c = mix(colour * vec3(1.45, 1.9, 2.2), colour * vec3(0.80, 0.55, 0.5), deep);      // thin at its edge it is only fat
	// drops of fat swim in it
	vec2 cell = floor(p / 0.016);
	vec2 h = fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3))) + mine) * 43758.5);
	float drop = length(p / 0.016 - cell - 0.25 - 0.5 * h) - 0.10 - 0.16 * h.x;
	c = mix(c, colour * vec3(1.5, 1.7, 1.2), step(drop, 0.0) * step(0.60, h.y) * 0.5 * deep);
	ALBEDO = c;
	ROUGHNESS = 0.12;
	SPECULAR = 0.65;
}
