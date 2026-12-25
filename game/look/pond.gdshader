// The pond. Looking along it one sees the forest and the sky upside down (world/mirror.gd), broken by small waves that come and go with the wind;
// looking down one sees through it: earth, stones and weeds in the shallows, getting dark green towards the middle.
// The sun and the moon lie on it as a path of glittering dots.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "evening.gdshaderinc"
uniform sampler2D mirror : filter_nearest, repeat_disable, hint_default_black;
uniform mat4 into;                                           // from the world into that picture
uniform float clear = 0.0;                                   // 0: there is no such picture now, one stands too far off
uniform sampler2D map : filter_linear, repeat_disable;       // depth (r, 1 is 1.4 m), weeds (g), stones on the ground and how light they are (b)
uniform vec4 map_at;                                         // where it begins, x and z, and how wide and long it is
uniform sampler2D earth : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D mud : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D weed : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D stone : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform vec4 rings[8];                                       // where something touched it: x, z, age, strength
uniform float plain = 0.0;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float rnd(vec2 p) {
	return fract(52.9829189 * fract(dot(p + 11.0, vec2(0.06711056, 0.00583715))));
}

// one row of waves behind the other. Too fine for this distance: it fades instead of flickering
vec2 row(vec2 p, vec2 to, float long, float warp, float dot_) {
	float k = 6.2831853 / long;
	return to * (cos(dot(p, to) * k - TIME * sqrt(k) * 1.7 + warp) * smoothstep(0.45, 0.12, dot_ / long));
}

// rings that run from a place
vec2 ring(vec2 off, float age, float strong, float lasts, inout float crest) {
	float d = length(off) + 1e-3;
	float run = age * 0.42;
	float w = sin((d - run) * 40.0) * exp(-abs(d - run + 0.07) * 7.0) * strong * max(1.0 - age / lasts, 0.0);
	crest += max(w, 0.0);
	return off / d * w;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec2 p = at.xz;
	float dist = distance(at, eye);
	vec3 look = (at - eye) / dist;
	float dot_ = dist * dist * 0.0030 / max(eye.y - at.y, 0.3);          // how much water one dot of the picture covers, lengthwise
	// the wind comes in patches: glass here, a shiver there
	float gust = textureLod(grit, p * 0.023 + vec2(TIME * 0.0050, TIME * 0.0021), 2.6).g * 0.6 + textureLod(grit, p * 0.009 - vec2(TIME * 0.0013, 0.0), 2.0).g * 0.4;
	gust = smoothstep(0.215, 0.285, gust);
	vec2 n = (textureLod(grit, p * 0.13 + vec2(TIME * 0.006, 0.0), 2.4).rg - 0.23) * 26.0;
	vec2 slope = row(p, vec2(0.95, 0.31), 4.1, n.x * 0.5, dot_) * 0.006;
	slope += row(p, vec2(0.70, -0.71), 2.3, n.y * 0.7, dot_) * 0.008;
	slope += row(p, vec2(0.99, 0.10), 1.15, n.x, dot_) * mix(0.007, 0.018, gust);
	slope += row(p, vec2(0.52, 0.85), 0.62, n.y * 1.3, dot_) * mix(0.004, 0.024, gust);
	slope += row(p, vec2(0.86, -0.51), 0.34, n.x * 1.6, dot_) * mix(0.001, 0.026, gust);
	float crest = 0.0;
	for (int i = 0; i < 8; i++) {
		if (rings[i].w > 0.0) {
			slope += ring(p - rings[i].xy, rings[i].z, rings[i].w, 2.6, crest) * 0.22;
		}
	}
	// and now and then something small touches it from below
	vec2 cell = floor(p / 3.2);
	float beat = TIME / 7.0 + rnd(cell) * 9.0;
	vec2 luck = vec2(rnd(cell + floor(beat) * 3.1), rnd(cell + floor(beat) * 7.7 + 40.0));
	if (rnd(cell + floor(beat) * 5.3 + 90.0) > 0.80) {
		slope += ring(p - (cell + 0.35 + 0.3 * luck) * 3.2, fract(beat) * 7.0, 0.55, 2.3, crest) * 0.16 * smoothstep(0.35, 0.10, dot_ * 0.5);
	}
	vec3 up = normalize(vec3(-slope.x, 1.0, -slope.y));

	// under it
	vec2 m = (p - map_at.xy) / map_at.zw;
	float deep = texture(map, m).r * 1.4;
	vec3 down = refract(look, up, 0.75);
	vec2 bed = p + down.xz / max(-down.y, 0.3) * deep;
	vec2 b = (bed - map_at.xy) / map_at.zw;
	vec3 g = texture(map, b).rgb;
	vec3 ground = texture(earth, bed * 0.5).rgb;
	const vec3 GREY = vec3(0.3, 0.59, 0.11);
	ground = mix(ground, texture(mud, bed * 0.5).rgb * vec3(0.95, 1.0, 0.80), step(0.5, smoothstep(0.15, 0.60, g.r * 1.4) + (dot(ground, GREY) - 0.2) * 1.2));
	ground = mix(ground, mix(vec3(0.30, 0.27, 0.21), texture(stone, bed * 0.5).rgb, 0.70) * (0.30 + 0.70 * g.b), step(0.24, g.b));
	vec2 sway = vec2(sin(TIME * 0.7 + bed.y * 1.7), cos(TIME * 0.6 + bed.x * 1.4)) * 0.05;
	vec3 green = texture(weed, bed * vec2(0.9, 0.35) + sway).rgb;
	ground = mix(ground, green * vec3(0.52, 0.60, 0.40), step(0.5, g.g + (dot(green, GREY) - 0.16) * 1.6) * step(0.05, g.g));
	ground = mix(ground, vec3(0.30), plain);
	float sun = sun_sees(vec3(bed.x, at.y, bed.y));
	vec3 light = from_sky(vec3(0.0, 1.0, 0.0)) * 0.85 + sun_light * sun_to.y * sun * 0.8;
	// the sun through the waves draws a net on the ground
	if (deep < 0.9 && dist < 16.0) {
		vec2 c = mod(bed / 1.5 * 6.2831853, 6.2831853) - 250.0;
		vec2 j = c;
		float net = 1.0;
		for (int i = 0; i < 4; i++) {
			float t = TIME * 0.42 * (1.0 - 3.5 / float(i + 1));
			j = c + vec2(cos(t - j.x) + sin(t + j.y), sin(t - j.y) + cos(t + j.x));
			net += 1.0 / length(vec2(c.x / (sin(j.x + t) / 0.005), c.y / (cos(j.y + t) / 0.005)));
		}
		net = pow(abs(1.17 - pow(net / 4.0, 1.4)), 8.0);
		light += sun_light * sun * min(net, 1.0) * 0.85 * smoothstep(0.02, 0.18, deep) * smoothstep(0.9, 0.35, deep) * smoothstep(16.0, 9.0, dist);
	}
	float way = deep * (1.0 + 1.0 / max(-down.y, 0.3));
	vec3 left = exp(-way * vec3(1.15, 0.46, 0.56));
	vec3 below = ground * light * left * mix(0.80, 1.0, smoothstep(0.0, 0.05, deep));
	below += vec3(0.036, 0.088, 0.093) * (sky_up * 0.80 + sun_light * sun * 0.22) * (1.0 - exp(-way * 0.60));

	// over it
	vec3 back = reflect(look, up);
	back.y = max(back.y, 0.012);
	vec4 q = into * vec4(at + normalize(back) * 13.0, 1.0);
	vec3 open = air + air_glow * pow(max(dot(back, sun_to) / length(back), 0.0), 5.0);
	vec3 shine = mix(open, texture(mirror, vec2(q.x, -q.y) / q.w * 0.5 + 0.5).rgb, clear);

	// sun and moon on it: every little wave that leans the right way flashes
	float size = exp2(floor(log2(max(dist * 0.0065, 0.022))));
	vec2 spot = floor((p + n * 0.02) / vec2(size) + 0.5);
	float when = TIME * 2.6 + rnd(spot) * 17.0;
	vec3 half_ = normalize(sun_to - look);                               // how a wave has to lean to throw the light into the eye
	vec2 need = -half_.xz / max(half_.y, 0.05) - slope * 0.7;
	float spread = mix(0.055, 0.115, gust);
	float flash = step(1.03 - 0.46 * exp(-dot(need, need) / (2.0 * spread * spread)), rnd(spot + floor(when) * 1.7)) * sin(fract(when) * 3.1416);

	float along = pow(1.0 - clamp(dot(-look, up), 0.0, 1.0), 2.3);
	float much = mix(0.06, 0.97, along) * smoothstep(-0.01, 0.05, deep);
	vec4 fog = air_to(at, eye);
	vec3 mist = pow(fog.rgb, vec3(1.0 / 2.4)) * 1.055 - 0.055;
	vec3 col = mix(mix(below, mist, fog.a), shine, much);
	float free = smoothstep(0.45, 0.85, dot(shine, GREY) / max(dot(open, GREY), 0.02));      // no tree between here and the light
	col += sun_light * flash * 0.75 * free * smoothstep(0.0, 0.10, deep);
	ALBEDO = col;
	FOG = vec4(0.0);
}
