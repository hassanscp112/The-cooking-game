// The light on everything that never moves, worked out here and not by lamps: the sky between the trees, the sun or the moon with the shade
// of every leaf and trunk (look/sun.gd), and the camp fire with the shade painted into the corners. And the air in front of it all.
// look/night.gd fills these in, hour by hour.
uniform vec3 fire_at = vec3(0.0, 0.5, 0.0);
uniform vec4 camp_at = vec4(0.0, -50.0, 0.0, 0.0);           // the travelers' own fire before the cart, and how strong it is beside the cooks'
uniform vec3 fire_light = vec3(0.0);
uniform vec3 sky_up = vec3(0.53, 0.70, 0.67);                // what a face gets that looks up
uniform vec3 sky_down = vec3(0.30, 0.23, 0.18);              // and one that looks down, from the lit ground
uniform vec3 sun_to = vec3(0.0, 1.0, 0.0);                   // towards the sun or the moon
uniform vec3 sun_light = vec3(0.0);
uniform sampler2D sun_map : filter_nearest, repeat_disable, hint_default_black;
uniform mat4 sun_a;                                          // the picture taken a little earlier on its way, and a little later
uniform mat4 sun_b;
uniform vec4 sun_cells = vec4(0.0);
uniform float sun_mix = 0.0;
uniform vec4 sun_middle = vec4(0.0, 0.0, 17.0, 17.0);         // what those pictures cover: the middle (x and z) and how far from there, Sun.MIDDLE and Sun.REACH
uniform sampler2D crowns : filter_linear, repeat_disable, hint_default_white;      // the trees from above, for the land beyond those pictures
uniform vec4 crowns_at = vec4(-62.0, -46.0, 104.0, 104.0);   // where that begins (x and z) and how wide it is
uniform vec3 air = vec3(0.05, 0.09, 0.10);                   // far things turn into this
uniform vec3 air_glow = vec3(0.0);                           // and into this towards the sun
uniform vec4 people[12];                                     // whoever stands or sits about: the place on the ground, and how tall
uniform int people_n = 0;
uniform vec4 haze = vec4(6.0, 34.0, 0.8, 0.0);               // where it begins, where it is all there, how it grows, and the mist on the ground
uniform vec4 open_land = vec4(0.0, 0.0, 0.0, 1.0);           // out of the wood one sees further: how much later the haze begins and is all there, and over which x the wood ends

const vec3 WARM = vec3(1.0, 1.14, 1.42);                     // further off the light is less red than the flames themselves

/// what a face gets from above (cool) and from the lit ground (warm)
vec3 from_sky(vec3 face) {
	return mix(sky_down, sky_up, face.y * 0.5 + 0.5);
}

/// how much a spot gets from one fire. How far it reaches stands in tools/art/place/layout.py too, seen()
float _one_fire(vec3 to, vec3 face, float soft) {
	float d2 = dot(to, to);
	float nl = clamp(dot(face, to) / sqrt(d2 + 0.01) * 0.72 + 0.28, 0.0, 1.0);      // a fire is a big soft light, not a point
	float reach = clamp(1.0 - d2 / 260.0, 0.0, 1.0);
	return mix(nl, 0.55, soft) * reach * reach / (1.15 + d2 * 0.048);
}

/// what a spot gets from both fires; `soft` 1: it takes light from all sides, like leaves
vec3 from_fire(vec3 at, vec3 face, float seen, float soft) {
	return fire_light * WARM * (seen * (_one_fire(fire_at - at, face, soft) + camp_at.w * _one_fire(camp_at.xyz - at, face, soft)));
}

float _sun_sees(mat4 into, vec2 cell, vec3 at) {
	vec3 q = (into * vec4(at, 1.0)).xyz;
	vec2 off = abs(q.xy - 0.5);
	// the four dots around it, each asked, and then a round edge drawn between them
	vec2 dots = vec2(textureSize(sun_map, 0)) * 0.25;
	vec2 p = clamp(vec2(q.x, 1.0 - q.y), 0.003, 0.997) * dots - 0.5;
	vec2 i = floor(p);
	vec2 f = p - i;
	i = (i + 0.5 + cell * dots) / (dots * 4.0);
	vec2 e = 0.25 / dots;
	vec4 lit = step(vec4(textureLod(sun_map, i, 0.0).r, textureLod(sun_map, i + vec2(e.x, 0.0), 0.0).r, textureLod(sun_map, i + vec2(0.0, e.y), 0.0).r, textureLod(sun_map, i + e, 0.0).r), vec4(q.z));
	float much = mix(mix(lit.x, lit.y, f.x), mix(lit.z, lit.w, f.x), f.y);
	return mix(smoothstep(0.22, 0.78, much), 0.30, step(0.5, max(off.x, off.y)));       // nobody took a picture out there: half shade
}

/// how much of the sun or the moon reaches this place, 0 to 1. The leaves up there move a little
float sun_sees(vec3 at) {
	at += vec3(sin(TIME * 0.8 + at.x * 0.6), 0.0, sin(TIME * 0.63 + at.z * 0.7 + 1.0)) * 0.035;
	vec2 out_ = abs(at.xz - sun_middle.xy) / sun_middle.zw;
	float off = smoothstep(0.853, 0.988, max(out_.x, out_.y));                  // out there nobody took pictures
	float much = 0.0;
	if (off < 1.0) {
		much = mix(_sun_sees(sun_a, sun_cells.xy, at), _sun_sees(sun_b, sun_cells.zw, at), sun_mix);
	}
	if (off > 0.0) {                                         // is there a crown between here and the light?
		vec2 up = at.xz + sun_to.xz / max(sun_to.y, 0.20) * max(6.5 - at.y, 0.0);
		float open = smoothstep(0.44, 0.56, textureLod(crowns, (up - crowns_at.xy) / crowns_at.zw, 0.0).r);
		much = mix(much, mix(open, 1.0, smoothstep(5.0, 9.0, at.y)), off);
	}
	return much;
}

vec3 from_sun(vec3 at, vec3 face) {
	return sun_light * (clamp(dot(face, sun_to) * 0.85 + 0.15, 0.0, 1.0) * sun_sees(at));
}

/// how much of a light comes past somebody: `to` leads to it, and it is `most` of that away
float _past(vec3 at, vec3 to, float most, vec4 who) {
	vec2 p = at.xz - who.xz;
	float t = clamp(-dot(p, to.xz) / max(dot(to.xz, to.xz), 1e-4), 0.0, most);
	float up = (at.y + to.y * t - who.y) / who.w;            // how high up on the body the light goes by
	float wide = who.w * mix(0.17, 0.10, smoothstep(0.62, 0.92, up));      // a cloak below, a hood on top
	float d = length(p + to.xz * t);
	float soft = 0.03 + 0.05 * min(t * length(to), 3.0);
	return 1.0 - (1.0 - smoothstep(wide - soft, wide + soft, d)) * smoothstep(1.04, 0.98, up);
}

/// what the people about leave of the light at this place: of the sky (x), the sun (y) and the camp fire (z)
vec3 past_people(vec3 at) {
	vec3 left = vec3(1.0);
	vec3 flames = distance(at, camp_at.xyz) < distance(at, fire_at) ? camp_at.xyz : fire_at;      // the nearer fire throws the shade
	for (int i = 0; i < people_n; i++) {
		vec4 who = people[i];
		vec3 off = at - who.xyz;
		float near = smoothstep(49.0, 25.0, dot(off, off));
		if (near <= 0.0) {
			continue;
		}
		left.x *= 1.0 - 0.55 * smoothstep(0.62, 0.10, length(off.xz)) * smoothstep(0.9, 0.0, abs(off.y));
		left.y *= mix(1.0, _past(at, sun_to, 9.0, who), near);
		left.z *= mix(1.0, _past(at, flames - at, 0.98, who), 0.75 * near);        // it is a wide fire, some of it always gets round
	}
	return left;
}

/// the air between the eye and a place: its colour, and how much of it there is. For FOG, the only colour this renderer still puts through the screen's curve
vec4 air_to(vec3 at, vec3 eye) {
	vec3 to = at - eye;
	float d = length(to);
	float open = smoothstep(open_land.z, open_land.w, at.x);
	float far = pow(smoothstep(haze.x * (1.0 + open_land.x * open), haze.y * (1.0 + open_land.y * open), d), haze.z);
	float low = haze.w * (1.0 - exp(-d * 0.11)) * smoothstep(2.4, -0.4, at.y + 0.35 * sin(at.x * 0.45 + TIME * 0.10) + 0.25 * sin(at.z * 0.6 - TIME * 0.13));
	vec3 c = min(air + air_glow * pow(max(dot(to / d, sun_to), 0.0), 5.0), vec3(1.0));
	return vec4(pow((c + 0.055) / 1.055, vec3(2.4)), 1.0 - (1.0 - far) * (1.0 - low));
}
