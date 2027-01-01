// What dried on the wall of a pot and what burned on its bottom, see Crust.
shader_type spatial;
render_mode cull_back, depth_draw_never, shadows_disabled, specular_disabled;
uniform sampler2D grit : filter_linear, repeat_enable;
uniform float level = 0.0;               // the soup now, metres
uniform float mark = 0.0;                // and where it stood
uniform float film = 0.0;
uniform float stuck = 0.0;
uniform float low = 0.0;                 // where the bottom is
uniform float heap = 0.0;                // so deep rice or lentils lie on it: what is under them is not seen
uniform vec3 tint = vec3(0.6, 0.4, 0.1);
uniform vec3 lamp : source_color = vec3(1.0, 0.72, 0.42);
varying vec3 q;

void vertex() {
	q = VERTEX;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - 0.012 / max(length(v.xyz), 0.1);             // the pot has corners, this skin is round: a little nearer to the eye, at the same spot
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float a = UV.x;
	float runs = texture(grit, vec2(a * 9.0, q.y * 0.9)).b * 0.6 + texture(grit, vec2(a * 21.0, q.y * 1.6)).b * 0.4;                   // streaks that ran down
	float lumps = texture(grit, vec2(a * 3.0, q.y * 9.0) + 0.37).b;
	float edge = mark + (texture(grit, vec2(a * 2.0, 0.21)).b - 0.5) * 0.006;
	float above = 1.0 - smoothstep(edge - 0.0008, edge + 0.0008, q.y);
	float rim = above * smoothstep(edge - 0.011, edge - 0.002, q.y);         // thickest where it stood longest
	float old = mix(0.16, 0.58, smoothstep(0.34, 0.66, runs)) * mix(1.0, 0.65, 1.0 - smoothstep(level, max(mark, level + 0.001), q.y));
	float dried = smoothstep(0.0, 0.6, film) * max(above * old, rim * (0.72 + 0.28 * lumps));
	vec3 dull = mix(vec3(dot(tint, vec3(0.45, 0.45, 0.10))), tint, 0.62);      // dried on tin it is brown: as orange as the soup it looked painted
	vec3 col = dull * (0.25 + 0.75 * dull) * mix(vec3(0.62, 0.55, 0.48), vec3(0.24, 0.24, 0.17), rim * (0.4 + 0.6 * film));
	// the bottom: brown first, then black, growing out of the middle in patches
	float r = length(q.xz);
	float up = max(q.y - low, 0.0);
	vec2 w = q.xz * (1.0 + up * 9.0 / max(r, 0.02) * 0.12);          // goes on up the wall
	float patch = texture(grit, w * 5.3 + 0.13).b * 0.55 + texture(grit, w * 13.0).b * 0.45;
	float reach = stuck * 1.35 - smoothstep(0.02, 0.14, r) * 0.55 - smoothstep(0.004, 0.022, up) * 1.4;
	float burnt = smoothstep(-0.05, 0.10, reach - (1.0 - patch) * 0.75) * smoothstep(0.0, 0.12, stuck);
	vec3 crust = mix(vec3(0.17, 0.075, 0.022), vec3(0.034, 0.024, 0.019), smoothstep(0.35, 0.85, stuck + patch * 0.35 - 0.1));
	crust *= 0.55 + 1.5 * smoothstep(0.3, 0.8, texture(grit, w * 21.0 + 0.4).b);
	float free = heap > 0.0 ? smoothstep(heap, heap + 0.004, up) : 1.0;
	dried *= free * (level > low + 0.004 ? smoothstep(0.004, 0.020, up) : 1.0);      // nothing dries under the soup, on the bottom it was a grey star
	burnt *= free;
	float all = max(dried, burnt);
	ALBEDO = mix(col, crust, burnt / max(all, 0.001) * step(0.001, burnt));
	EMISSION = mix(col * lamp * 0.08, vec3(0.030, 0.019, 0.012) * smoothstep(0.62, 0.80, texture(grit, w * 17.0 + 0.7).b), burnt);
	ALPHA = all * 0.94;
}
