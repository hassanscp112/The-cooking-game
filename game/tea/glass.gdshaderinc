// What one sees through a glass of tea. Everything in here is in the glass's own space, metres, zero under its saucer.
// Tea lets red through and swallows blue: a thin layer is golden, a finger of it amber, a whole glass deep red-brown.
const int LAYERS = 12;
const vec3 SWALLOWS = vec3(36.0, 61.0, 185.0);            // per metre, for tea as strong as it comes out of the small pot
uniform vec4 layers[12];            // from the bottom up: x tea, y stewed tea, z sugar that has melted in it, w how much it is being stirred up
uniform float bottom = 0.016;       // inside
uniform float level = 0.016;        // how high the tea stands, in the middle
uniform vec3 up = vec3(0.0, 1.0, 0.0);      // which way is up, when it is tipped
uniform float heap = 0.0;           // height of the sugar on the bottom, metres
uniform float foam = 0.0;           // 0..1
uniform float swirl = 0.0;          // how far the tea has turned round, radians
uniform float churn = 0.0;          // 0..1: a stream goes in right now
uniform float seed = 0.0;
uniform float plain = 0.0;           // 1: only water, one sees right through it
uniform sampler2D grit : filter_linear, repeat_enable;

const float SHAPE[10] = float[](0.0200, 0.0262, 0.0262, 0.0238, 0.0214, 0.0200, 0.0202, 0.0218, 0.0241, 0.0275);      // inner radius from bottom to rim
const float TALL = 0.0815;

float wall_at(float y) {
	float f = clamp((y - 0.016) / TALL, 0.0, 0.999) * 9.0;
	int i = int(f);
	return mix(SHAPE[i], SHAPE[i + 1], f - float(i));
}

// more and more of it is not there, dot by dot
bool open_dot(vec2 dot_, float much) {
	float t = fract(52.9829189 * fract(dot(floor(dot_), vec2(0.06711056, 0.00583715))));
	return t < much;
}

float full_to(vec3 p) {                                   // how far under the top this place is
	return level - dot(p, up) / max(up.y, 0.2) ;
}

float heap_at(vec2 q) {
	float r = length(q) / 0.024;
	return bottom + heap * (1.0 - 0.55 * r * r) + (textureLod(grit, q * 9.0 + seed, 0.0).g - 0.5) * 0.0024 * step(0.0004, heap);
}

vec4 layer_at(float y) {
	float f = clamp((y - bottom) / max(level - bottom, 0.004) * float(LAYERS) - 0.5, 0.0, float(LAYERS) - 1.001);
	int i = int(f);
	return mix(layers[i], layers[i + 1], smoothstep(0.0, 1.0, f - float(i)));
}

// from `p` in the tea along `d`: rgb what comes back, a 1
vec3 through(vec3 p, vec3 d, vec3 behind) {
	float a = max(dot(d.xz, d.xz), 1e-4);
	float b = dot(p.xz, d.xz);
	float r = wall_at(p.y);
	float way = (-b + sqrt(max(b * b - a * (dot(p.xz, p.xz) - r * r), 0.0))) / a;
	if (d.y < -0.02) {
		way = min(way, (bottom - p.y) / d.y);
	}
	if (d.y > 0.02) {
		way = min(way, max(full_to(p), 0.0) / d.y);
	}
	way = clamp(way, 0.0, 0.10);
	const int STEPS = 6;
	vec2 turned = vec2(cos(swirl), sin(swirl));
	float ds = way / float(STEPS);
	vec3 gone = vec3(0.0);
	vec3 seen = behind;
	float done = 0.0;
	float glints = 0.0;
	for (int i = 0; i < STEPS; i++) {
		vec3 q = p + d * ds * (float(i) + 0.5);
		if (done < 0.5 && q.y < heap_at(q.xz) && heap > 0.0004) {
			done = 1.0;
			vec2 cell = floor(vec2(q.x + q.z, q.y * 1.6 - q.z) * 620.0);
			float g = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5);
			seen = vec3(0.86, 0.80, 0.68) * (0.78 + 0.36 * g);
		}
		if (done < 0.5) {
			// threads: strong tea sinking into weak, sugar melting. They turn with the tea
			vec2 t = vec2(q.x * turned.x - q.z * turned.y, q.x * turned.y + q.z * turned.x);      // not by the angle: that made spokes when one looked in from above
			vec4 l = layer_at(q.y + (textureLod(grit, vec2(t.x * 15.0 + t.y * 4.0, t.y * 11.0 + q.y * 9.0 - TIME * 0.012 + seed), 0.0).g - 0.5) * (0.010 + 0.022 * churn));
			float thread = textureLod(grit, vec2(t.x * 22.0 + q.y * 5.0, t.y * 22.0 + q.y * 13.0 + seed * 3.0 - TIME * 0.02), 0.0).b - 0.5;
			float uneven = l.w;
			gone += (SWALLOWS * l.x + vec3(105.0, 160.0, 300.0) * l.y) * ds * max(1.0 + thread * 1.5 * uneven, 0.05);
			glints += thread * l.z * ds * 40.0;
		}
	}
	return seen * exp(-gone) * (1.0 + clamp(glints, -0.4, 0.6));
}
