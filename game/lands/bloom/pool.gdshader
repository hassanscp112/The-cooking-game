// The pool of the spring: clear and still. One sees its stones where one looks down into it, and further off the sky, the clouds and the grass of its own bank.
// UV: metres from its middle. After lands/meadow/brook.gdshader.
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
uniform float bed = 5.0;
uniform vec3 bed_tint = vec3(1.0);
uniform vec3 deep = vec3(0.020, 0.052, 0.046);
uniform vec3 bank = vec3(0.085, 0.130, 0.045);
uniform float plain = 0.0;
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	float t = TIME;
	vec2 a = texture(grit, at.xz * 0.11 + breeze.xy * t * 0.030).rg;
	vec2 b = texture(grit, at.zx * 0.27 - breeze.yx * t * 0.045).gb;
	float ring = length(UV - vec2(-1.4, 0.5));                              // where the water comes up out of the ground, soft rings go out
	float swell = sin(ring * 7.0 + a.x * 9.0 - t * 3.2) * exp(-ring * 0.9) * (0.35 + 1.3 * b.x);
	vec2 push = ((a - vec2(a.y, a.x)) * 1.3 + (b - vec2(b.y, b.x))) * (0.35 + 1.1 * breeze.z * gust(at.xz)) + normalize(UV + 0.001) * swell * 0.40;
	vec3 face = normalize(vec3(push.x * 0.20, 1.0, push.y * 0.20));
	vec3 back = reflect(look, face);
	back.y = max(back.y, 0.01);
	back = normalize(back);
	vec3 shine = mix(air + air_glow * pow(max(dot(back, sun_to), 0.0), 4.0), top, pow(clamp(back.y / 0.72, 0.0, 1.0), 0.55));
	vec4 c = textureLod(puffs, vec2(atan(back.z, back.x) / 6.28318, 1.0 - clamp(asin(back.y) / 1.5708, 0.002, 0.998)), 1.0);
	shine = mix(shine, mix(under, cloud, clamp(c.g * 1.1 - 0.1, 0.0, 1.0) * (1.0 - 0.5 * c.b)), c.a * smoothstep(0.0, 0.10, back.y));
	// the bank: how far it still is to the pool's rim the way the look goes on, and how high it stands there
	vec2 way = back.xz / max(length(back.xz), 0.01);
	vec2 u = UV * vec2(1.0, 1.22);
	float along = dot(u, way);
	float to_bank = -along + sqrt(max(along * along + 36.0 - dot(u, u), 0.0));
	float high = back.y / max(length(back.xz), 0.01) * to_bank;
	vec2 foot = u + way * to_bank;
	float blade = textureLod(grit, vec2(atan(foot.y, foot.x) * 4.0, 0.1), 0.0).g;
	float is_bank = smoothstep(0.06, -0.06, high - (0.45 + blade * 1.5));
	float free = sun_free(at, 0.1);
	vec3 sky = from_sky(vec3(0.0, 1.0, 0.0));
	shine = mix(shine, bank * (0.55 + blade * 2.2) * (sky + sun_light * free * 0.5), is_bank);
	float much = mix(0.08, 0.94, pow(1.0 - clamp(-look.y, 0.0, 1.0), 2.8));
	float depth = smoothstep(6.0, 2.2, length(u));
	vec2 see = at.xz + look.xz / max(-look.y, 0.2) * 0.6 * depth + push * 0.08;
	vec3 ground_ = stuff(bed, see, far, max(-look.y, 0.1)) * bed_tint;
	ground_ *= 1.0 + pow(clamp(1.0 - abs(a.x - b.y) * 7.0, 0.0, 1.0), 3.0) * free * 0.8;         // the sun drawn on the stones by the ripples
	vec3 body = mix(ground_, deep, depth * 0.72) * (sky + sun_light * free * 0.75 + from_fire(at, vec3(0.0, 1.0, 0.0)));
	vec3 col = mix(body, shine, much);
	col += sun_light * step(0.35, pow(max(dot(back, sun_to), 0.0), 90.0)) * free * 0.7;
	ALBEDO = through_air(mix(col, vec3(0.42), plain), at, eye);
}
