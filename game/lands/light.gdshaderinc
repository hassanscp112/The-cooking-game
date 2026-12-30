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
uniform vec3 land_at = vec3(0.0);                             // where this land's own (0, 0, 0) lies on a big map. Everything a shader calls `at`, `foot` or `eye` counts from there
uniform sampler2D owners : filter_nearest, repeat_disable, hint_default_black;      // where lands meet: whose ground this is (r: the land's number / 255)
uniform vec4 owners_at = vec4(0.0, 0.0, 512.0, 1.0);          // like near_at
uniform float owner = -1.0;                                   // this land's number. Below 0: all of it is its own
uniform float folds = 0.0;                                     // 1: this is ground of a border, see own_xz
uniform sampler2D ways : filter_linear, repeat_disable, hint_default_black;      // the same picture, soft: how much of a spot is trodden way (g)
uniform vec4 way_is = vec4(0.0);                              // which of the four of `lies` such a way is
uniform vec4 lies_at = vec4(0.0);                             // like near_at, when `lies` is another table than `faces`. 0: it is the same
const float NEAR_WIDE = 512.0;                                 // only for lands that stand alone; ask in_near and in_far instead
// A roof of leaves over the near ground, for woods (lands/README.md, "A roof of leaves"). r: how open it is where the sun comes through, g: how much sky the ground under it sees
uniform sampler2D roof : filter_linear, repeat_disable, hint_default_white;
uniform vec4 roof_is = vec4(0.0);                             // 1: there is one, how many metres over the ground it hangs, how much of the sky's light is left under it, after how many metres most is haze there
uniform vec3 roof_tint = vec3(0.86, 1.0, 0.72);              // what leaves make of the light that comes through them
uniform float eye_sky = 1.0;                                  // how much sky the eye itself stands under
const float FAR_WIDE = 4096.0;
const float SHADE_MOST = 400.0;

/// where a place lies on the near pictures and on the far ones
vec2 in_near(vec2 xz) {
	return (xz - near_at.xy) * (near_at.w / near_at.z) + 0.5;
}

vec2 in_far(vec2 xz) {
	return (xz - far_at.xy) * (far_at.w / far_at.z) + 0.5;
}

/// a thing's place as its own land counts
mat4 homely(mat4 m) {
	m[3].xyz -= land_at;
	return m;
}

/// a place beyond the land's edge looks like the one just as far within it, so that a border needs no pictures of its own for what lies where
vec2 own_xz(vec2 xz) {
	return folds < 0.5 ? xz : 256.0 - abs(mod(xz + 256.0, 1024.0) - 512.0);
}

/// where a place lies on the pictures of how the ground faces
vec2 on_faces(vec2 xz, float wide_) {
	if (wide_ < 1000.0) {
		return folds > 0.5 ? in_near(xz) : xz / wide_ + 0.5;
	}
	return far_at.z > 4097.0 ? in_far(xz) : xz / wide_ + 0.5;
}

/// where a place lies on the picture of what lies where. uv: where it is on the others
vec2 lying(vec2 xz, vec2 uv) {
	if (folds > 0.5) {
		return own_xz(xz) * (1024.0 / 1025.0 / 512.0) + 0.5;
	}
	return lies_at.w > 0.0 ? (xz - lies_at.xy) * (lies_at.w / lies_at.z) + 0.5 : uv;
}

/// on a border this spot is the neighbour's. Its edge is ragged like that between two stuffs, in whole dots of a tile
bool not_mine(vec2 xz) {
	if (owner < 0.0) {
		return false;
	}
	vec2 p = (floor((xz - owners_at.xy) * 28.0) + 0.5) / 28.0;       // counted from the picture's middle: every neighbour must come to the same answer, or there are holes
	vec2 stir = vec2(textureLod(drifting, p * 0.083, 0.0).r + 0.5 * textureLod(drifting, p * 0.61, 0.0).r, textureLod(drifting, p * 0.083 + 0.37, 0.0).r + 0.5 * textureLod(drifting, p * 0.61 + 0.37, 0.0).r) - 0.75;
	stir += (vec2(fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453), fract(sin(dot(p, vec2(39.346, 11.135))) * 24634.6345)) - 0.5) * 0.35;
	vec2 q = (p + stir * 2.6 * owners_at.z / 512.0) * (owners_at.w / owners_at.z) + 0.5;
	ivec2 size = textureSize(owners, 0);                         // dot by dot, not `textureLod`: this renderer gives a picture one filter, and `ways` asks for the soft one
	return abs(texelFetch(owners, clamp(ivec2(floor(q * vec2(size))), ivec2(0), size - 1), 0).r * 255.0 - owner) > 0.5;
}

/// what lies here, with the big map's roads in it
vec4 with_way(vec4 m, vec2 xz) {
	if (dot(way_is, vec4(1.0)) < 0.5) {
		return m;
	}
	float r = texture(ways, (xz - owners_at.xy) * (owners_at.w / owners_at.z) + 0.5).g;
	return mix(m, way_is, r);
}

vec3 from_sky(vec3 face) {
	return mix(sky_down, sky_up, face.y * 0.5 + 0.5);
}

/// how much of the sky a place `up` metres over the ground sees through the leaves over it; 1 where there is no roof
float leafy(vec3 at, float up) {
	vec2 p = in_near(at.xz);
	if (roof_is.x < 0.5 || max(abs(p.x - 0.5), abs(p.y - 0.5)) > 0.4996) {
		return 1.0;
	}
	return mix(textureLod(roof, p, 0.0).g, 1.0, smoothstep(roof_is.y * 0.8, roof_is.y * 1.25, up));
}

/// what is left of the sky's light there
vec3 under_leaves(float sky) {
	return mix(roof_tint * roof_is.z, vec3(1.0), sky);
}

/// how much sun comes through a hole in the leaves: the same picture of holes, seen from the place along the way to the sun
float hole(vec3 at, float up) {
	vec2 p = at.xz + sun_to.xz / max(sun_to.y, 0.24) * max(roof_is.y - up, 0.0);
	vec2 q = in_near(p);
	if (max(abs(q.x - 0.5), abs(q.y - 0.5)) > 0.4996) {
		return 1.0;
	}
	vec2 stir = vec2(sin(TIME * 0.9 + p.y * 0.21), cos(TIME * 0.7 + p.x * 0.17)) * 0.10;
	float leaf = textureLod(drifting, (p + stir) * 0.031, 0.0).r * 0.28 + textureLod(drifting, (p + stir * 1.8) * 0.117 + 0.3, 0.0).r * 0.34 + textureLod(drifting, (p + stir * 2.5) * 0.41 + 0.7, 0.0).r * 0.38;
	float open = textureLod(roof, q, 0.0).r;
	return mix(smoothstep(-0.05, 0.05, open - 0.18 - (leaf - 0.5) * 3.0 * (1.0 - open * 0.8) - 0.32 * (1.0 - open)), 1.0, smoothstep(roof_is.y * 0.8, roof_is.y * 1.2, up));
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
	if (roof_is.x > 0.5 && free > 0.0) {
		free *= hole(at, up);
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

/// the colour something has after all the air between it and the eye. sky: how much of it the place sees (leafy); air under leaves is darker and thicker
vec3 through_leaves(vec3 col, vec3 at, vec3 eye, float sky) {
	vec3 to = at - eye;
	float d = length(to);
	vec3 way = to / d;
	vec3 c = air + air_glow * pow(max(dot(way, sun_to), 0.0), 4.0);
	float thick = haze.x;
	if (roof_is.x > 0.5) {
		c *= under_leaves(mix(eye_sky, sky, 0.6));
		thick = mix(roof_is.w, haze.x, smoothstep(0.25, 0.95, eye_sky));
	}
	float f = 1.0 - exp(-pow(d / thick, haze.y));
	float low = haze.z * (1.0 - exp(-d * 0.006)) * smoothstep(haze.w, haze.w * 0.25 - 4.0, at.y);
	return mix(col, c, 1.0 - (1.0 - f) * (1.0 - low));
}

vec3 through_air(vec3 col, vec3 at, vec3 eye) {
	return through_leaves(col, at, eye, 1.0);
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
