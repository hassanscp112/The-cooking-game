// What everything on a warm coast knows about its water: how deep it is where, what water does to the colour of things under it, the light that dances on its
// ground, and the thin sheet of water that every wave pushes up the sand and lets run back. Put it after light.gdshaderinc. lands/beach/beach.gd hands the pictures over.
uniform sampler2D coast_map : filter_linear, repeat_disable;     // near: how high the ground is (r), metres to the shoreline, land positive (g), 1 in the still creek, below 0 beside a stone and on it (b), metres inside the reef (a)
uniform sampler2D coast_far : filter_linear, repeat_disable; // the same for the far land
uniform sampler2D foam_map : filter_linear_mipmap, repeat_enable, hint_default_black;      // lands/sea/foam.png: r a torn net, g a wider one
uniform float period = 7.5;                                  // seconds from one wave to the next
uniform float run = 0.44;                                    // how high up the sand a big one climbs, metres
uniform float apart = 11.0;                                  // metres between two waves in the lagoon
uniform vec3 drinks = vec3(0.340, 0.056, 0.031);             // how much of the red, green and blue every metre of clear water takes away
uniform vec3 gives = vec3(0.0050, 0.0058, 0.0055);           // and how much light it throws back itself
uniform vec3 creek_drinks = vec3(0.85, 0.62, 1.05);          // the same in the creek, which is brown and green
uniform vec3 creek_gives = vec3(0.070, 0.080, 0.046);

vec4 coast_raw(vec2 xz) {
	vec2 n = (xz - near_at.xy) / near_at.z;
	if (max(abs(n.x), abs(n.y)) < 0.4985) {
		return textureLod(coast_map, n * (512.0 / 513.0) + 0.5, 0.0);
	}
	return textureLod(coast_far, (xz - far_at.xy) / far_at.z * (512.0 / 513.0) + 0.5, 0.0);
}

vec4 coast_at(vec2 xz) {
	vec4 c = coast_raw(xz);
	return vec4(c.rg, max(c.b, 0.0), c.a);
}

/// something that lies `deep` metres under the water, as one sees it from above. lit: its colour in the light, light: what falls on the water here
vec3 in_water(vec3 lit, float deep, vec3 look, float still, vec3 light) {
	float down = 1.0 / sqrt(1.0 - (1.0 - look.y * look.y) * 0.565);      // water bends the look downwards: it never gets longer than one and a half times the depth
	vec3 k = mix(drinks, creek_drinks, still);
	vec3 t = exp(-k * deep * (down + 1.1));
	return lit * t + mix(gives, creek_gives, still) / k * light * (1.0 - t);
}

/// the net of light on the ground of clear water
float dance(vec2 xz, float deep) {
	vec2 p = xz * 0.30 + (vec2(textureLod(drifting, xz * 0.05, 0.0).r, textureLod(drifting, xz.yx * 0.05 + 0.4, 0.0).r) - 0.5) * 0.30;
	float a = textureLod(drifting, p + vec2(TIME * 0.0190, TIME * 0.0100), 0.0).r;
	float b = textureLod(drifting, p.yx * 1.27 + vec2(0.37 - TIME * 0.0130, TIME * 0.0160), 0.0).r;
	float l = max(1.0 - abs(a - b) * 5.5, 0.0);
	return l * l * smoothstep(0.02, 0.30, deep) * exp(-deep * 0.45);
}

/// when a wave comes here: the whole part is which one, the rest how long ago it reached the shoreline (0 to 1)
float wave_at(vec2 xz) {
	return TIME / period + textureLod(drifting, xz * 0.0045, 0.0).r * 2.2 + textureLod(drifting, xz * 0.027 + 0.3, 0.0).r * 0.30;
}

float reach_of(vec2 xz, float n) {
	return run * (0.45 + 0.55 * rnd(vec2(n, 3.0))) * (0.55 + 0.90 * textureLod(drifting, xz * 0.036 + n * vec2(0.37, 0.61), 0.0).r);
}

float climbs(float f) {
	return f < 0.30 ? sin(f / 0.30 * 1.5708) : 1.0 - smoothstep(0.30, 1.05, f);
}

/// how much foam lies behind a wave's front (share of the water, 0 to 1), so long after it
float behind(float f) {
	return 0.44 * (1.0 - smoothstep(0.10, 0.75, f));
}

/// foam as a net with holes: much is how big a share of the water it covers
float foam_on(vec2 xz, float much, float far) {
	if (much < 0.02) {
		return 0.0;
	}
	vec2 p = xz + (vec2(textureLod(drifting, xz * 0.09, 0.0).r, textureLod(drifting, xz.yx * 0.09 + 0.3, 0.0).r) - 0.5) * 1.6;
	float lod = max(log2(far * 0.0034 * 256.0 * 0.22), 0.0);
	float net = mix(textureLod(foam_map, p * 0.22, lod).r, 0.5, smoothstep(40.0, 110.0, far) * 0.8);
	return step(1.0 - much, net);
}

/// the wash on the sand at a spot `h` metres over the sea. x: how deep the sheet of water is there now (negative: none), y: how wet the sand is, z: foam, w: how much it shines like a mirror
vec4 wash(vec2 xz, float h, float far) {
	float ph = wave_at(xz);
	float n = floor(ph);
	float f = ph - n;
	float r0 = reach_of(xz, n);
	float r1 = reach_of(xz, n - 1.0);
	float r2 = reach_of(xz, n - 2.0);
	float tail = r1 * climbs(f + 1.0);
	float up_to = max(r0 * climbs(f), tail);
	float film = up_to - h;
	float came = step(climbs(min(f, 0.30)) * r0, h) * step(f, 0.30);      // this one has not been here yet
	float a0 = smoothstep(-0.012, 0.012, r0 - h) * (1.0 - came);
	float a1 = smoothstep(-0.012, 0.012, r1 - h);
	float a2 = smoothstep(-0.012, 0.012, r2 - h);
	float wet = max(max(a0 * (1.0 - 0.22 * f), a1 * (0.80 - 0.24 * f)), max(a2 * (0.56 - 0.24 * f), smoothstep(0.42, 0.10, h)));
	float grain = textureLod(drifting, xz * 0.31 + n * 0.17, 0.0).r;
	float broad = 0.014 + 0.050 * grain;
	float much = f < 0.36 ? smoothstep(broad * 1.6, broad * 0.5, film) * 0.74 : 0.0;                  // its front edge is all foam
	much = max(much, behind(f)) * step(0.0, film) * smoothstep(-0.13, 0.03, h);                        // further out the sheet carries it: here it thins out, there it begins thinly
	float left = (1.0 - smoothstep(0.004, 0.016, abs(h - r0 + 0.012))) * step(0.30, f) * (1.0 - smoothstep(0.45, 0.85, f)) * 0.62;      // the line it leaves behind
	float foam = foam_on(xz - vec2(0.0, n * 3.7), max(much, left), far);
	return vec4(film, wet, foam, max(wet - 0.45, 0.0) * 1.8);
}
