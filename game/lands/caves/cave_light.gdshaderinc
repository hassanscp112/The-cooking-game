// The light in the caves. Three ways it comes: from the sky and off the walls (worked out by the builder, for each corner of the rock and for the air every two metres),
// from the lamps (the same), and the sun itself, which finds its way through the holes in the roof and the two mouths by pictures of these openings.
// Include light.gdshaderinc first. lands/caves/caves.gd fills it in.
uniform sampler3D grid_a : filter_linear, repeat_disable;     // sky (r) and lamps (g), as roots
uniform sampler3D grid_b : filter_linear, repeat_disable;     // sun by way of the walls, at the first four hours
uniform sampler3D grid_c : filter_linear, repeat_disable;     // and at the last four
uniform vec3 grid_lo;
uniform vec3 grid_wide = vec3(1.0);                           // one over how wide it is
uniform sampler2D holes : filter_linear, repeat_disable;      // how far from the rim, at a lower height (r) and an upper one (g)
uniform vec4 holes_at;                                        // x and z of its corner, one over its size
uniform vec2 holes_high = vec2(23.5, 25.0);
uniform sampler2D gates : filter_linear, repeat_disable;      // the same for the mouths: east (r), west (g)
uniform vec4 gate_east;                                       // where, and which way is out
uniform vec4 gate_west;
uniform vec2 gate_wide = vec2(30.0, 18.0);
uniform vec3 lamp_light = vec3(1.12, 0.84, 0.54);
uniform vec3 much_of = vec3(2.10, 1.15, 1.50);                  // how much of each: sky, lamps, sun off the walls
uniform vec3 mine_glow = vec3(0.0);                           // what else shines here: caves.gd uses it for the glow-worms
uniform vec3 least = vec3(0.105, 0.100, 0.104);               // it never gets darker than this: nobody shall be afraid in here

vec3 in_grid(vec3 at) {
	vec3 q = (at - grid_lo) * grid_wide;
	return q.xzy;
}

/// sky, lamps and sun by way of the walls, as roots
vec3 air_light(vec3 at) {
	vec3 q = in_grid(at);
	vec2 a = textureLod(grid_a, q, 0.0).rg;
	return vec3(a, dot(textureLod(grid_b, q, 0.0), hours_a) + dot(textureLod(grid_c, q, 0.0), hours_b));
}

/// what that light looks like on something. An eye gets used to the dark: what one sees falls off much more slowly than the light itself
vec3 lit(vec3 got, vec3 face) {
	vec3 g = pow(max(got, vec3(0.0)), vec3(0.76, 0.86, 0.72)) * much_of;
	g /= vec3(1.0) + g * vec3(0.48, 0.25, 0.30);               // and in the open it does not get brighter than bright
	vec3 s = mix(sky_down, sky_up, face.y * 0.25 + 0.75) * g.x;
	return least + mine_glow + s + sun_light * vec3(1.04, 0.98, 0.86) * g.z * 0.62 + lamp_light * g.y;
}

/// daylight comes from one side, from the nearest opening: that shows the shape of the rock
float turned_to_day(vec3 at, vec3 face) {
	vec3 to = at.x > 52.0 ? vec3(gate_east.x, 5.0, gate_east.y) : at.x < -62.0 ? vec3(gate_west.x, 5.0, gate_west.y) : vec3(clamp(at.x, -14.0, 6.0), 25.0, -20.0);
	return 0.62 + 0.62 * max(dot(normalize(to - at), face), 0.0);
}

float gate(vec3 at, vec4 g, bool east) {
	float along = dot(at.xz - g.xy, g.zw);
	float ds = dot(sun_to.xz, g.zw);
	if (along > 0.0) {
		return 1.0;
	}
	if (ds < 0.03) {
		return 0.0;
	}
	vec3 q = at - sun_to * along / ds;
	vec2 uv = vec2(dot(q.xz - g.xy, vec2(-g.w, g.z)) / gate_wide.x + 0.5, q.y / gate_wide.y);
	if (abs(uv.x - 0.5) > 0.49 || uv.y > 0.99) {
		return 0.0;
	}
	vec3 m = textureLod(gates, vec2(uv.x, max(uv.y, 0.03)), 0.0).rgb;
	return smoothstep(-0.10, 0.14, ((east ? m.r : m.g) - 0.5) * 4.0);
}

/// how much of the sun reaches a place in the cave
float sun_in(vec3 at) {
	float s = 0.0;
	if (sun_to.y > 0.06 && at.y < holes_high.y + 1.0) {
		vec2 a = (at.xz + sun_to.xz * max(holes_high.x - at.y, 0.0) / sun_to.y - holes_at.xy) * holes_at.zw;
		vec2 b = (at.xz + sun_to.xz * max(holes_high.y - at.y, 0.0) / sun_to.y - holes_at.xy) * holes_at.zw;
		if (max(abs(a.x - 0.5), abs(a.y - 0.5)) < 0.499 && max(abs(b.x - 0.5), abs(b.y - 0.5)) < 0.499) {
			float w = 0.05 + max(holes_high.x - at.y, 0.0) * 0.010;
			s = smoothstep(-w, w, (textureLod(holes, a, 0.0).r - 0.5) * 4.0) * smoothstep(-w, w, (textureLod(holes, b, 0.0).g - 0.5) * 4.0);
		}
	}
	return s;
}

float sun_through_gates(vec3 at) {
	return at.x > 0.0 ? gate(at, gate_east, true) : gate(at, gate_west, false);
}

/// the air in the cave is as bright as the place it hangs in
vec3 cave_air(vec3 col, vec3 at, vec3 eye, float open) {
	vec3 to = at - eye;
	float d = length(to);
	float f = 1.0 - exp(-pow(d / haze.x, haze.y));
	vec3 c = air + air_glow * pow(max(dot(to / d, sun_to), 0.0), 4.0);
	return mix(col, c * mix(0.10, 1.0, open * open), f);
}
