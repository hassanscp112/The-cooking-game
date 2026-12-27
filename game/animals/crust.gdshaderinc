// What the fire did to a part of an animal, place by place: see crust.gd. Comes in through cutting/food_look.gdshaderinc, after its spine and ends.
uniform sampler2D crust : filter_linear, repeat_enable;      // round it and along it. r: brown / 1.25, g: wet, b: how deep it is done / 0.12 m, a: what was brushed on. The ninth row is the colour of that
uniform float cuts[32];                                      // how brown each cut face got since the knife went through, by the number in its uv.y
uniform float fire = 0.0;                                    // it hangs over embers right now, or beside a fire: 0 to 1
uniform vec3 fire_way = vec3(0.0, -1.0, 0.0);                // where that is, in the world
uniform float fire_round = 0.0;                              // flames are large, they light more than half of it

// b in metres; a: how deep this place lies under the skin, metres. `on`: how much was brushed on there
vec4 crust_at(vec3 p, bool skin, out float on) {
	float t = clamp(((lies ? p.z : p.y) - ends.x) / (ends.y - ends.x), 0.0, 1.0);
	float f = t * 15.0;
	int i = int(min(f, 14.0));
	vec3 s = mix(spine[i], spine[i + 1], f - float(i));
	vec2 r = ((lies ? p.xy : p.xz) - s.xy) / (s.z * wide);
	vec4 c = textureLod(crust, vec2(atan(r.y, r.x) / 6.2831853, clamp(t, 0.0626, 0.9374) * 8.0 / 9.0), 0.0);
	on = c.a;
	return vec4(c.r * 1.25, c.g, c.b * 0.12, skin ? 0.0 : max(0.0, 1.0 - length(r)) * s.z * min(wide.x, wide.y));
}
