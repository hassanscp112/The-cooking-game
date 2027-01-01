// How high the top of a soup stands at each place, in radii: soup.gdshader lifts its net by it, swarm.gdshader what swims on it.
uniform float lip = 0.3;                // how much wall is left above it, in those: nothing may stand higher than that at the edge
uniform vec2 deep = vec2(9.0);          // how much is under it, in those: in the middle, and near the wall. No hollow and no wave goes deeper than that, or the top came out through the bottom of a bowl
uniform float turn = 0.0;
uniform vec3 crest = vec3(1.0, 0.0, 0.0);  // a wave at the wall: where, and how high. 1 is the rim, more goes over
uniform float whirls = 1.0;             // in a wide pot the same turning makes a deeper hollow, see Surface.whirl_in
uniform vec4 spoon = vec4(9.0, 9.0, 0.0, 0.0);
uniform vec4 spoon_b = vec4(9.0, 9.0, 0.0, 0.0);
uniform vec4 eddies[8];
uniform vec4 wells[5];                  // x, y, strength, size
uniform vec4 rings[6];                  // x, y, age, strength
uniform float alive = 0.0;              // small waves

float wave(vec2 q) {
	float l = length(q);
	return crest.z * smoothstep(0.1, 1.0, dot(q, crest.xy) / max(l, 0.001)) * smoothstep(0.35, 0.95, l);
}

float bow(vec2 q, vec4 a) {
	vec2 s = q - a.xy;
	return exp(-dot(s, s) / 0.045) * (dot(s, a.zw) * 0.55 - 0.045 * min(length(a.zw), 2.0));
}

float high(vec2 q) {
	float r2 = dot(q, q);
	float whirl = clamp(turn * turn * 0.0085 * whirls, 0.0, 0.32);
	float h = whirl * (r2 - 0.45) - max(whirl * 0.55 - lip * 0.7, 0.0);      // in a full pot the edge stays under the rim and only the middle goes down
	h += bow(q, spoon) + bow(q, spoon_b);
	for (int i = 0; i < 8; i++) {
		vec2 d = q - eddies[i].xy;
		h -= min(abs(eddies[i].z), 6.0) * 0.016 * exp(-dot(d, d) / (eddies[i].w * eddies[i].w * 0.35 + 0.001));
	}
	vec2 in_ = q - wells[4].xy;                                 // a stream goes in here: a dent
	h -= min(wells[4].z, 3.0) * 0.022 * exp(-dot(in_, in_) / (wells[4].w * wells[4].w * 0.5 + 0.001));
	for (int i = 0; i < 4; i++) {
		vec2 d = q - wells[i].xy;
		h += wells[i].z * 0.045 * exp(-dot(d, d) / (wells[i].w * wells[i].w + 0.001)) * (0.75 + 0.45 * sin(TIME * (7.0 + float(i)) + float(i) * 2.1));
	}
	for (int i = 0; i < 6; i++) {
		if (rings[i].w > 0.0) {
			float d = length(q - rings[i].xy) - rings[i].z * 1.5;
			h += rings[i].w * exp(-rings[i].z * 2.6) * sin(d * 21.0) * exp(-d * d * 26.0);
		}
	}
	h += min(wave(q), 1.0) * min(lip, 0.16);
	h += alive * 0.012 * (sin(q.x * 11.0 + TIME * 3.1) * sin(q.y * 9.0 - TIME * 2.6) + 0.5 * sin(q.x * 19.0 - q.y * 7.0 + TIME * 5.3));
	return max(h, -0.85 * mix(deep.x, deep.y, smoothstep(0.1, 0.9, sqrt(r2))));
}
