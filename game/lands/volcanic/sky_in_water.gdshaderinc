// What still water shows: the sky of the hour with its clouds, the sun, the mountains all round, and the rims and rocks right behind the water. From the rice terraces
// (lands/terraces): the pools lie at many heights, so no second picture can be taken for them. Every dot looks along its own way back into the land instead:
// a short walk over the table of heights (what is near), then a picture of the mountains all round, then the sky. Needs light.gdshaderinc before it.
uniform vec3 top = vec3(0.3);
uniform vec3 cloud = vec3(0.8);
uniform vec3 under = vec3(0.5);
uniform vec3 disc = vec3(0.0);
uniform float moon = 0.0;
uniform float stars = 0.0;
uniform float climbs = 0.62;
const vec3 SLOPES[4] = {vec3(0.085, 0.085, 0.09), vec3(0.17, 0.22, 0.09), vec3(0.62, 0.68, 0.74), vec3(0.36, 0.30, 0.23)};      // black, moss, ice, bare coloured hills
uniform sampler2D puffs : filter_linear, repeat_enable, hint_default_transparent;
uniform sampler2D all_round : filter_nearest, repeat_enable, hint_default_transparent;      // the mountains seen from the middle of the land: how far (r), which way they face (g: across), what lies on them (b: quarters), there (a)
uniform sampler2D heights : filter_linear, repeat_disable;   // the near ground with everything on it, in metres
uniform sampler2D from_above : filter_linear, repeat_disable;      // and what colour it has
const vec2 ROUND = vec2(-0.06, 0.60);                         // from which to which height over the horizon that picture goes (radians)

vec3 sky_look(vec3 way) {
	float to_sun = dot(way, sun_to);
	vec3 low = air + air_glow * pow(max(to_sun, 0.0), 4.0);
	float up = asin(clamp(way.y, -1.0, 1.0));
	vec3 col = mix(low, top, pow(clamp(way.y / climbs, 0.0, 1.0), 0.55) * smoothstep(-0.02, 0.10, way.y));
	float around = atan(way.z, way.x) / 6.2831853;
	if (to_sun > 0.0) {
		float r = acos(min(to_sun, 1.0)) / 0.046;
		col += disc * (0.16 * exp(-r * 0.75) + 0.05 * exp(-r * 0.22)) * mix(1.0, 0.55, moon);
	}
	vec4 c = textureLod(puffs, vec2(around, 1.0 - clamp(up / 1.5708, 0.002, 0.998)), 0.0);
	c.a *= smoothstep(-0.01, 0.06, way.y);
	if (c.a > 0.01) {
		vec3 right = normalize(vec3(-way.z, 0.0, way.x));
		vec3 over = normalize(cross(way, right));
		over *= sign(over.y + 1e-4);
		vec2 f = c.rg * 2.0 - 1.0;
		vec3 face = normalize(right * f.x + over * f.y - way * sqrt(max(1.0 - dot(f, f), 0.02)));
		float thin = 1.0 - c.b;
		vec3 puff = mix(under, cloud, clamp(dot(face, sun_to) * 0.62 + 0.42, 0.0, 1.0) * mix(0.55, 1.0, thin));
		puff += air_glow * pow(max(to_sun, 0.0), 6.0) * thin * 1.6;
		col = mix(col, mix(puff, low, exp(-max(way.y, 0.0) * 9.0) * 0.8), c.a);
	}
	float high = (up - ROUND.x) / (ROUND.y - ROUND.x);
	if (high < 1.0) {
		vec4 m = textureLod(all_round, vec2(around, 1.0 - clamp(high, 0.004, 0.996)), 0.0);
		if (m.a > 0.5) {
			float far = m.r * m.r * 3000.0;
			float lean = m.g * 2.0 - 1.0;
			vec3 face = normalize(vec3(-way.z * lean - way.x * 0.6, 0.6, way.x * lean - way.z * 0.6));
			vec3 slope = SLOPES[int(min(m.b * 4.0, 3.0))] * (from_sky(face) + from_sun(face, 1.0));
			float f = 1.0 - exp(-pow(far / haze.x, haze.y));
			col = mix(slope, low, f);
		} else if (way.y < 0.0) {
			col = low;
		}
	}
	return col;
}

/// the rim, the rock or the hut that stands behind the water: colour and whether there is anything
vec4 near_look(vec3 at, vec3 way) {
	float t = 0.35;
	float before = 0.0;
	for (int i = 0; i < 13; i++) {
		vec3 p = at + way * t;
		vec2 uv = p.xz / NEAR_WIDE + 0.5;
		if (max(abs(uv.x - 0.5), abs(uv.y - 0.5)) > 0.497) {
			break;
		}
		float over = p.y - textureLod(heights, uv, 0.0).r;
		if (over < 0.0) {
			for (int k = 0; k < 3; k++) {
				float mid = 0.5 * (before + t);
				p = at + way * mid;
				uv = p.xz / NEAR_WIDE + 0.5;
				if (p.y < textureLod(heights, uv, 0.0).r) {
					t = mid;
				} else {
					before = mid;
				}
			}
			p = at + way * t;
			vec3 col = textureLod(from_above, p.xz / NEAR_WIDE + 0.5, 0.0).rgb;
			vec3 face = normalize(vec3(-way.x, 0.45, -way.z));
			col *= from_sky(face) * 0.75 + from_sun(face, 0.6);
			return vec4(through_air(col, p, at), 1.0);
		}
		if (over > 45.0) {
			break;
		}
		before = t;
		t *= 1.52;
	}
	return vec4(0.0);
}
