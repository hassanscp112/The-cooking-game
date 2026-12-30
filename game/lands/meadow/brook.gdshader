// A small brook in a meadow: one looks through it at its stones where it is shallow, and further off it shows the sky, the clouds and its own green banks.
// Corner colour: how deep (r), broken water (g), 0 far away, a half where one can walk, 1 at the ford (b); NORMAL: which way is across; UV: metres across and along.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "../light.gdshaderinc"
#include "../stuff.gdshaderinc"
#include "breeze.gdshaderinc"
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform sampler2D puffs : filter_linear, repeat_enable, hint_default_transparent;
uniform vec3 top = vec3(0.3);
uniform vec3 cloud = vec3(0.8);
uniform vec3 under = vec3(0.5);
uniform float bed = 6.0;
uniform vec3 bed_tint = vec3(1.0);
uniform vec3 deep = vec3(0.030, 0.040, 0.022);
uniform vec3 bank = vec3(0.095, 0.130, 0.050);
uniform float plain = 0.0;
varying vec3 at;
varying vec3 across;
varying vec3 c0;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	across = NORMAL;
	c0 = COLOR.rgb;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 o = normalize(across);
	float t = TIME;
	vec2 q = vec2(UV.x * 0.42, (UV.y - t * 0.55) * 0.13);                    // long ripples that the water draws along
	vec2 q2 = vec2(UV.x * 1.1 + 0.3, (UV.y - t * 0.85) * 0.36);
	vec2 a = texture(grit, q).rg;
	vec2 b = texture(grit, q2).gb;
	vec2 push = (a - vec2(a.y, a.x)) * 2.2 + (b - vec2(b.y, b.x)) * 1.6;
	float calm = 1.0 - 0.75 * smoothstep(12.0, 120.0, far);
	vec3 face = normalize(vec3(0.0, 1.0, 0.0) + (o * push.x + vec3(-o.z, 0.0, o.x) * push.y) * 0.34 * calm);
	vec3 back = reflect(look, face);
	back.y = max(back.y, 0.01);
	back = normalize(back);
	// what the water shows: the sky with its clouds, and low over it the grass of the bank
	vec3 shine = mix(air + air_glow * pow(max(dot(back, sun_to), 0.0), 4.0), top, pow(clamp(back.y / 0.72, 0.0, 1.0), 0.55));
	vec4 c = textureLod(puffs, vec2(atan(back.z, back.x) / 6.28318, 1.0 - clamp(asin(back.y) / 1.5708, 0.002, 0.998)), 1.0);
	shine = mix(shine, mix(under, cloud, clamp(c.g * 1.1 - 0.1, 0.0, 1.0) * (1.0 - 0.5 * c.b)), c.a * smoothstep(0.0, 0.10, back.y));
	float side = dot(back.xz, o.xz);
	float flat_ = max(length(back.xz), 0.01);
	float half_ = c0.b > 0.1 ? 2.3 : 5.0;
	float to_bank = (half_ - UV.x * sign(side)) / max(abs(side) / flat_, 0.08);
	float high = back.y / flat_ * max(to_bank, 0.0);
	float blade = textureLod(grit, vec2(UV.y + to_bank * 0.7, 0.1) * 0.9, 0.0).g;
	float is_bank = smoothstep(0.05, -0.05, high - (0.18 + blade * 0.85) * mix(1.0, 0.16, smoothstep(0.55, 0.9, c0.b)));
	float free = sun_free(at, 0.0);
	vec3 sky = from_sky(vec3(0.0, 1.0, 0.0));
	shine = mix(shine, bank * (0.6 + blade * 2.0) * (sky + sun_light * free * 0.5), is_bank);
	float graze = pow(1.0 - clamp(-look.y, 0.0, 1.0), 2.8);
	float much = mix(0.10, 0.94, graze);
	vec2 see = at.xz + look.xz / max(-look.y, 0.2) * 0.25 * c0.r + push * 0.10;
	vec3 ground_ = stuff(bed, see, far, max(-look.y, 0.1)) * bed_tint;
	float net = pow(clamp(1.0 - abs(a.x - b.y) * 7.0, 0.0, 1.0), 3.0);                 // the sun drawn on the stones by the ripples
	ground_ *= 1.0 + net * free * 0.9;
	vec3 body = mix(ground_, deep, smoothstep(0.0, 0.85, c0.r) * 0.85) * (sky + sun_light * free * 0.75 + from_fire(at, vec3(0.0, 1.0, 0.0)));
	vec3 col = mix(body, shine, much);
	float s = pow(max(dot(back, sun_to), 0.0), 90.0);
	col += sun_light * step(0.35, s) * free * 0.9;
	float foam = step(1.0 - c0.g * 0.55, textureLod(grit, vec2(UV.x * 0.5, (UV.y - t * 0.7) * 0.22), 0.5).g * 1.9) * smoothstep(90.0, 20.0, far);
	col = mix(col, (sky + sun_light * free * 0.6) * 0.42, foam * 0.75);
	col = mix(col, vec3(0.42), plain);
	ALBEDO = through_air(col, at, eye);
}
