// Water in the canyon: the clear thread that runs behind the gate, and the red flood that fills the whole bed when it pours (red 1).
// There is no mirror: the striped walls it shows are worked out from the same stack of layers.
// UV: across (-1 to 1), metres along. Corner colour: how far from its edge (r), how much of it there is (g).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/stuff.gdshaderinc"
#include "layers.gdshaderinc"
uniform float level = -1e6;
uniform vec3 top = vec3(0.3);
uniform float red = 0.0;
uniform float bed = 1.0;                                     // the tile of its ground
uniform vec3 bed_tint = vec3(1.0);
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	at.y -= red * (1.0 - full) * 1.6;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	if (red > 0.5 && full < 0.02) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	float fast = mix(0.55, 2.6, red);
	vec2 q = vec2(UV.x * mix(1.0, 4.0, red), UV.y + TIME * fast);      // it runs towards the gate
	float a = textureLod(drifting, vec2(q.x * 0.11, q.y * 0.045), 0.0).r;
	float b = textureLod(drifting, vec2(q.x * 0.30 + 0.3, q.y * 0.13 + TIME * 0.02), 0.0).r;
	float c = textureLod(drifting, vec2(q.x * 0.19 + 0.6, q.y * 0.21), 0.0).r;
	vec2 push = vec2(a - b, b - c) * mix(0.10, 0.30, red) * smoothstep(90.0, 10.0, far);
	vec3 face = normalize(vec3(push.x, 1.0, push.y));
	vec3 back = reflect(look, face);
	back.y = abs(back.y) + 0.02;
	float wall = 24.0;                                        // about how far off the walls stand
	float high = at.y + back.y / max(length(back.xz), 0.02) * wall;
	vec3 there = at + back * (wall / max(length(back.xz), 0.02));
	vec3 shine = mix(air + air_glow * pow(max(dot(back, sun_to), 0.0), 4.0), top, smoothstep(0.0, 0.6, back.y));
	vec3 rock = layer(layer_at(vec3(there.x, high, there.z)), 1.0).rgb * (from_sky(vec3(0.0)) + sun_light * 0.75 * clamp(-dot(normalize(back.xz + 1e-4), normalize(sun_to.xz + 1e-4)) * 0.6 + 0.5, 0.0, 1.0) * smoothstep(8.0, 34.0, high));
	shine = mix(rock, shine, smoothstep(56.0, 64.0, high));
	float free = sun_free(at, 0.1);
	vec3 light = from_sky(vec3(0.0, 1.0, 0.0)) * 0.75 + from_sun(vec3(0.0, 1.0, 0.0), free) + from_fire(at, vec3(0.0, 1.0, 0.0));
	float deep = COLOR.r;
	vec3 ground_ = stuff(bed, at.xz + push * 0.6, far, max(-look.y, 0.1)) * bed_tint * mix(0.62, 0.30, deep);
	vec3 body = mix(ground_ * mix(vec3(1.0), vec3(0.62, 0.90, 0.82), deep), vec3(0.44, 0.225, 0.145) * (0.62 + 0.7 * a), red);
	float graze = pow(1.0 - clamp(-look.y, 0.0, 1.0), 2.4);
	vec3 col = mix(body * light, shine, mix(0.10, mix(0.95, 0.60, red), graze));
	float s = pow(max(dot(back, sun_to), 0.0), 160.0);
	col += sun_light * step(0.35, s) * free * 0.55;
	float foam = smoothstep(0.60, 0.70, b * 0.6 + c * 0.5 + red * (0.10 - 0.16 * deep)) * mix(0.35, 0.55, red);
	col = mix(col, light * mix(vec3(0.50), vec3(0.70, 0.50, 0.39), red), floor(foam * 4.0 + 0.5) / 4.0 * smoothstep(70.0, 20.0, far));
	ALBEDO = through_air(col, at, eye);
}
