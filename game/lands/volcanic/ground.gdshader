// The ground of the black land: sand that lies everywhere, and up to eight other stuffs by two maps, the last of them water that runs a finger deep over it.
// The rest works like lands/ground.gdshader: which way every spot faces, and how much sky it sees, stands in a picture.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "../light.gdshaderinc"
#include "../stuff.gdshaderinc"
uniform sampler2D lies : filter_linear, repeat_disable;       // near: grey moss, bright moss, bare lava, trodden way. far: moss, ice, dark rock, cold gravel
uniform sampler2D more : filter_linear, repeat_disable, hint_default_transparent;      // near: white stone of the springs, algae, cold gravel, wet. far: bare coloured hills, their second colour, snow, wet
uniform sampler2D faces : filter_linear, repeat_disable;      // which way it faces (r: x, g: z), sky (b)
uniform float wide = 512.0;
uniform vec2 mid = vec2(0.0);
uniform float which[9];                                       // sand, the four of `lies`, the first three of `more`, and what is steep
uniform vec3 tint[9];
uniform vec2 steep = vec2(0.70, 0.58);
uniform vec2 usual = vec2(0.42, 0.10);                       // how light the sand is, and how much its dots differ (Land.mat works it out)
uniform float ragged = 1.6;
uniform vec4 ripple = vec4(0.0);                              // waves the wind has drawn into the sand: which way (x, z), how long (m), how high
uniform vec3 top = vec3(0.3);
uniform float glints = 0.0;                                  // black glass in the lava
uniform vec3 bands = vec3(0.0);                               // coloured hills: how strongly their layers differ
uniform float plain = 0.0;
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

float lay(float share, float bite) {
	return smoothstep(0.45, 0.55, share - bite * min(share * 6.0, 1.0));
}

void fragment() {
	if (not_mine(at.xz)) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec2 uv = on_faces(at.xz - mid, wide);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 f = texture(faces, uv).rgb;
	vec3 face = vec3(f.r * 2.0 - 1.0, 0.0, f.g * 2.0 - 1.0);
	face.y = sqrt(max(1.0 - dot(face, face), 0.0025));
	face = normalize(face);
	vec4 m = with_way(texture(lies, lying(at.xz, uv)), at.xz);
	vec4 n = texture(more, lying(at.xz, uv));
	float stone = smoothstep(steep.x, steep.y, face.y);
	float bare = (1.0 - max(max(m.r, m.g), max(m.b, m.a))) * (1.0 - max(max(n.r, n.g), n.a)) * (1.0 - stone);
	if (ripple.w > 0.0 && far < 80.0) {
		vec2 d = ripple.xy;
		float bend = textureLod(drifting, at.xz * 0.011, 0.0).r * 9.0 + textureLod(drifting, at.xz * 0.043, 0.0).r * 3.0;
		float here = smoothstep(0.51, 0.64, textureLod(drifting, at.xz * 0.008 + 0.3, 0.0).r);      // only where the wind sweeps
		float q = dot(at.xz, d) * 6.2831853 / ripple.z + bend * 2.4;
		float waves = (cos(q) + 0.35 * cos(q * 2.0 + 0.7)) * smoothstep(80.0, 14.0, far * (ripple.z > 0.5 ? 0.5 : 1.0)) * bare * bare * here;
		face = normalize(face + vec3(d.x, 0.0, d.y) * waves * ripple.w);
	}
	float along = max(dot(-look, face), 0.05);
	vec3 a = stuff(which[0], at.xz, far, along) * tint[0];
	float bite = clamp((sqrt(dot(a, GREY)) - usual.x) / usual.y * 0.13, -0.4, 0.4) * ragged;
	float blot = textureLod(drifting, at.xz * 0.013, 0.0).r * 0.6 + textureLod(drifting, at.xz * 0.057, 0.0).r * 0.4;
	vec3 col = a * mix(0.80, 1.24, smoothstep(0.35, 0.65, blot));
	vec3 b;
	if (n.b > 0.02) {
		b = stuff(which[7], at.xz, far, along) * tint[7];
		col = mix(col, b, lay(n.b, bite));
	}
	if (m.b > 0.02) {
		b = stuff(which[3], at.xz, far, along) * tint[3];
		col = mix(col, b, lay(m.b, bite));
	}
	if (n.r > 0.02) {
		b = stuff(which[5], at.xz, far, along) * tint[5];
		if (bands.x > 0.0) {                                  // one layer pale, one rust, one grey: never two of the same height
			float y = at.y + textureLod(drifting, at.xz * 0.0011, 0.0).r * 190.0;
			float k = textureLod(drifting, vec2(y * 0.0032, 0.31), 0.0).r + 0.5 * textureLod(drifting, vec2(y * 0.0127, 0.77), 0.0).r - 0.75;
			b *= mix(vec3(1.0), k > 0.0 ? vec3(1.20, 1.16, 1.06) : vec3(0.98, 0.74, 0.66), clamp(floor(abs(k) * 16.0) / 4.0, 0.0, 1.0) * bands.x);
		} else {                                              // where water has stood longest it is whitest, elsewhere grey and a little rusty
			float k = textureLod(drifting, at.xz * 0.083, 0.0).r * 0.6 + textureLod(drifting, at.xz * 0.31 + 0.3, 0.0).r * 0.4;
			b *= mix(vec3(0.62, 0.60, 0.57), vec3(1.06), smoothstep(0.30, 0.56, k + (n.r - 0.8) * 0.5));
		}
		col = mix(col, b, lay(n.r, bite * 0.6));
	}
	if (n.g > 0.02) {
		b = stuff(which[6], at.xz, far, along) * tint[6];
		col = mix(col, b, smoothstep(0.25, 0.75, n.g - bite * 1.3 * min(n.g * 6.0, 1.0)));
	}
	if (m.r > 0.02) {
		b = stuff(which[1], at.xz, far, along) * tint[1] * mix(vec3(0.90, 0.92, 0.86), vec3(1.10, 1.06, 0.98), smoothstep(0.35, 0.65, blot));
		col = mix(col, b, lay(m.r, bite));
	}
	if (stone > 0.02) {
		b = stuff(which[8], side_of(at, face), far, 0.8) * tint[8];
		col = mix(col, b, lay(stone, bite) * (1.0 - n.r * (1.0 - step(0.001, bands.x)) * 0.9));
	}
	if (m.g > 0.02) {
		b = stuff(which[2], at.xz, far, along) * tint[2];
		col = mix(col, b, lay(m.g, bite));
	}
	if (m.a > 0.02) {
		b = stuff(which[4], at.xz, far, along) * tint[4];
		col = mix(col, b, lay(m.a, bite));
	}
	col = mix(col, vec3(0.42), plain);
	float free = sun_free(at, 0.0);
	vec3 light = from_sky(face) * f.b + from_sun(face, free) + from_fire(at, face);
	// wet sand and shallow water show the sky
	float w = n.a;
	if (w > 0.03) {
		float runs = smoothstep(0.62, 0.72, w + bite * 0.12);
		vec2 q = at.xz * vec2(0.55, 0.30);
		vec2 push = vec2(textureLod(drifting, q + TIME * vec2(0.021, 0.090), 0.0).r - textureLod(drifting, q * 1.7 - TIME * vec2(0.040, -0.120), 0.0).r, textureLod(drifting, q.yx * 1.3 + TIME * vec2(0.075, 0.018), 0.0).r - 0.5);
		vec3 skin = normalize(mix(face, vec3(push.x * 0.16, 1.0, push.y * 0.16), runs));
		vec3 back = reflect(look, skin);
		back.y = abs(back.y) + 0.01;
		vec3 shine = mix(air + air_glow * pow(max(dot(back, sun_to), 0.0), 4.0), top, smoothstep(0.0, 0.62, back.y));
		float graze = pow(1.0 - clamp(dot(-look, skin), 0.0, 1.0), 4.0);
		float much = mix(0.05, 0.86, graze) * mix(0.42 * smoothstep(0.03, 0.5, w), 1.0, runs);
		vec3 bed = col * mix(1.0, 0.62, smoothstep(0.03, 0.45, w)) * mix(vec3(1.0), vec3(0.72, 0.92, 0.92), runs);
		col = mix(bed * light, shine * (0.35 + 0.65 * f.b), much);
		float glint = pow(max(dot(back, sun_to), 0.0), 160.0);
		col += sun_light * free * 0.5 * step(0.5, glint) * runs;
	} else {
		col *= light;
	}
	if (glints > 0.0 && far < 34.0 && m.b > 0.3) {            // single splinters of black glass that throw the sun into the eye
		vec2 cell = floor(at.xz * exp2(floor(log2(420.0 / far))));
		vec3 lean = normalize(face + vec3(rnd(cell) - 0.5, 0.3, rnd(cell + 41.0) - 0.5) * 1.7);
		col += sun_light * step(0.55, pow(max(dot(reflect(look, lean), sun_to), 0.0), 90.0)) * glints * free * smoothstep(34.0, 10.0, far) * step(0.86, rnd(cell + 7.0));
	}
	ALBEDO = through_air(col, at, eye);
}
