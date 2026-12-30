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
uniform vec3 lamp_light = vec3(1.08, 0.86, 0.62);
uniform vec3 much_of = vec3(3.10, 1.90, 2.20);                  // how much of each: sky, lamps, sun off the walls
uniform vec3 worm_glow = vec3(0.028, 0.150, 0.142);           // the glow-worms' own light in the still hall
uniform vec3 worm_at = vec3(-70.0, 22.0, 19.0);               // x, z of its middle, how far it goes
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

/// the sun after it has been on pale stone: calmer than itself
vec3 off_walls() {
	return mix(sun_light, vec3(dot(sun_light, vec3(0.30, 0.59, 0.11))) * vec3(1.03, 1.0, 0.94), 0.50);
}

/// what that light looks like on something. An eye gets used to the dark: what one sees falls off much more slowly than the light itself
vec3 lit(vec3 got, vec3 face) {
	vec3 g = pow(max(got, vec3(0.0)), vec3(0.76, 0.86, 0.72)) * much_of;
	g /= vec3(1.0) + g * vec3(0.48, 0.25, 0.30);               // and in the open it does not get brighter than bright
	vec3 s = mix(sky_down, sky_up, face.y * 0.25 + 0.75) * g.x;
	return least + s + off_walls() * g.z * 0.66 + lamp_light * g.y;
}

/// pale stone in the full sun must not glare: what is bright gets closer together, dark things stay as they are
vec3 calm(vec3 col) {
	float l = dot(col, vec3(0.30, 0.55, 0.15));
	return col / (1.0 + 0.62 * l * smoothstep(0.25, 0.75, l));
}

vec3 worm_light(vec3 at) {
	vec2 d = (at.xz - worm_at.xy) / worm_at.z;
	return worm_glow * exp(-dot(d, d));
}

/// daylight comes from one side, from the nearest opening: that shows the shape of the rock
float turned_to_day(vec3 at, vec3 face) {
	vec3 to = at.x > 52.0 ? vec3(gate_east.x, 5.0, gate_east.y) : at.x < -62.0 ? vec3(gate_west.x, 5.0, gate_west.y) : vec3(clamp(at.x, -14.0, 6.0), 25.0, -20.0);
	return 0.62 + 0.62 * max(dot(normalize(to - at), face), 0.0);
}

float gate(vec3 at, vec4 g, bool east) {
	float along = dot(at.xz - g.xy, g.zw);
	float ds = dot(sun_to.xz, g.zw);
	if (ds < 0.03) {                                           // the sun stands behind the hill
		return 0.0;
	}
	if (along > 0.0) {
		return smoothstep(0.03, 0.15, ds);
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
	if (sun_to.y > 0.06 && at.y < holes_high.y + 6.0) {
		vec2 a = (at.xz + sun_to.xz * max(holes_high.x - at.y, 0.0) / sun_to.y - holes_at.xy) * holes_at.zw;
		vec2 b = (at.xz + sun_to.xz * max(holes_high.y - at.y, 0.0) / sun_to.y - holes_at.xy) * holes_at.zw;
		if (max(abs(a.x - 0.5), abs(a.y - 0.5)) < 0.499 && max(abs(b.x - 0.5), abs(b.y - 0.5)) < 0.499) {
			float w = 0.05 + max(holes_high.x - at.y, 0.0) * 0.010;
			s = smoothstep(-w, w, (textureLod(holes, a, 0.0).r - 0.5) * 4.0) * smoothstep(-w, w, (textureLod(holes, b, 0.0).g - 0.5) * 4.0);
		}
	}
	return mix(s, 1.0, smoothstep(24.4, 25.8, at.y) * step(0.06, sun_to.y));      // the rim of a hole lies out in the sun
}

float sun_through_gates(vec3 at) {
	return at.x > 0.0 ? gate(at, gate_east, true) : gate(at, gate_west, false);
}

/// 0 deep in the cave, 1 where the open land's own light has taken over
float at_gates(vec3 at) {
	return smoothstep(13.0, 1.0, min(dot(gate_east.xy - at.xz, gate_east.zw), dot(gate_west.xy - at.xz, gate_west.zw)));
}

/// the air in the cave is as bright as the place it hangs in
vec3 cave_air(vec3 col, vec3 at, vec3 eye, float open) {
	vec3 to = at - eye;
	float d = length(to);
	float f = 1.0 - exp(-pow(d / haze.x, haze.y));
	vec3 c = air + air_glow * pow(max(dot(to / d, sun_to), 0.0), 4.0);
	return mix(col, c * mix(0.10, 1.0, open * open), f);
}
