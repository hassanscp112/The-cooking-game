// The light and the air of open land, for everything in it that never moves. lands/land.gd fills it in, hour by hour.
// The shade is no drawn shadow: for every spot two small pictures say how many metres high the shade stands there, for eight hours of the day
// (shade_pictures in tools/art/lands/landkit.py). Whatever is higher than that is in the sun, whether it is grass, a rock or somebody's head.
uniform vec3 sky_up = vec3(0.7);
uniform vec3 sky_down = vec3(0.3);
uniform vec3 sun_to = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_light = vec3(1.0);
uniform vec3 air = vec3(0.6);
uniform vec3 air_glow = vec3(0.0);
uniform vec4 haze = vec4(900.0, 1.0, 0.0, 0.0);              // after how many metres most is haze, how it grows, how much mist lies low, and up to which height
uniform sampler2D shade_near_a : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D shade_near_b : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D shade_far_a : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D shade_far_b : filter_linear, repeat_disable, hint_default_black;
uniform vec4 hours_a;                                        // how much of each of the eight hours it is now
uniform vec4 hours_b;
uniform sampler2D drifting : filter_linear, repeat_enable, hint_default_white;      // clouds before the sun
uniform vec4 clouds = vec4(0.0);                             // how dark their shade is, how wide they are (1 / m), and how far they have gone
uniform vec3 fire_at = vec3(0.0, -90.0, 0.0);
uniform vec3 fire_light = vec3(0.0);
uniform vec3 blows = vec3(1.0, 0.0, 0.0);                     // loose snow or sand the wind drives over the ground: which way (x, z), how much
uniform vec4 near_at = vec4(0.0, 0.0, 512.0, 0.99902439);     // where the middle of the near pictures lies (x, z), how wide they are, and 1024 / 1025: their outermost dots lie on the edge itself
uniform vec4 far_at = vec4(0.0, 0.0, 4096.0, 0.99902439);
const float NEAR_WIDE = 512.0;                                 // only for lands that stand alone; ask in_near and in_far instead
const float FAR_WIDE = 4096.0;
const float SHADE_MOST = 400.0;

/// where a place lies on the near pictures and on the far ones
vec2 in_near(vec2 xz) {
	return (xz - near_at.xy) * (near_at.w / near_at.z) + 0.5;
}

vec2 in_far(vec2 xz) {
	return (xz - far_at.xy) * (far_at.w / far_at.z) + 0.5;
}

vec3 from_sky(vec3 face) {
	return mix(sky_down, sky_up, face.y * 0.5 + 0.5);
}

/// how much of the sun or the moon reaches a place that lies `up` metres over the ground
float sun_free(vec3 at, float up) {
	vec2 near = in_near(at.xz);
	float s;
	vec2 off = abs(near - 0.5);
	if (max(off.x, off.y) < 0.4996) {
		s = dot(textureLod(shade_near_a, near, 0.0), hours_a) + dot(textureLod(shade_near_b, near, 0.0), hours_b);
	} else {
		vec2 far = in_far(at.xz);
		s = dot(textureLod(shade_far_a, far, 0.0), hours_a) + dot(textureLod(shade_far_b, far, 0.0), hours_b);
	}
	s = s * s * SHADE_MOST;
	float free = 1.0 - smoothstep(0.0, 0.18 + 0.10 * s, s - up);
	if (clouds.x > 0.0) {
		vec2 c = (at.xz - sun_to.xz / max(sun_to.y, 0.2) * at.y) * clouds.y + clouds.zw;
		free *= 1.0 - clouds.x * smoothstep(0.42, 0.62, textureLod(drifting, c, 0.0).r);
	}
	return free;
}

vec3 from_sun(vec3 face, float free) {
	return sun_light * (clamp(dot(face, sun_to) * 0.92 + 0.08, 0.0, 1.0) * free);
}

vec3 from_fire(vec3 at, vec3 face) {
	vec3 to = fire_at - at;
	float d2 = dot(to, to);
	return fire_light * (clamp(dot(face, to) / sqrt(d2 + 0.01) * 0.72 + 0.28, 0.0, 1.0) / (1.15 + d2 * 0.05)) * pow(clamp(1.0 - d2 / 420.0, 0.0, 1.0), 2.0);
}

/// the colour something has after all the air between it and the eye
vec3 through_air(vec3 col, vec3 at, vec3 eye) {
	vec3 to = at - eye;
	float d = length(to);
	vec3 way = to / d;
	vec3 c = air + air_glow * pow(max(dot(way, sun_to), 0.0), 4.0);
	float f = 1.0 - exp(-pow(d / haze.x, haze.y));
	float low = haze.z * (1.0 - exp(-d * 0.006)) * smoothstep(haze.w, haze.w * 0.25 - 4.0, at.y);
	return mix(col, c, 1.0 - (1.0 - f) * (1.0 - low));
}

float rnd(vec2 p) {
	return fract(52.9829189 * fract(dot(p + 11.0, vec2(0.06711056, 0.00583715))));
}

/// how thick the loose snow or sand streams over this spot, 0 to 1
float blown(vec3 at, float far) {
	float s = dot(at.xz, blows.xy);
	float c = dot(at.xz, vec2(-blows.y, blows.x));
	float bent = textureLod(drifting, at.xz * 0.007, 0.0).r * 0.22;
	float a = textureLod(drifting, vec2(s * 0.013 - TIME * 0.115, c * 0.080 + bent), 0.0).r * 0.48 + textureLod(drifting, vec2(s * 0.034 - TIME * 0.260, c * 0.210 + bent * 2.0 + 0.4), 0.0).r * 0.30
			+ mix(0.5, textureLod(drifting, vec2(s * 0.13 - TIME * 0.80, c * 1.30 + bent * 6.0 + 0.7), 0.0).r, smoothstep(60.0, 15.0, far)) * 0.22;
	float gust = smoothstep(0.38, 0.56, textureLod(drifting, at.xz * 0.0045 - blows.xy * TIME * 0.022, 0.0).r);
	float b = smoothstep(0.46, 0.70, a) * (0.30 + 0.70 * gust) * blows.z * smoothstep(170.0, 60.0, far);
	return floor(b * 12.0 + 0.5) / 12.0;
}
