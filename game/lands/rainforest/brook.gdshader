// The brook above and below the pool: clear brown water that runs along its bed and breaks where it gets steep.
// UV: metres across from its middle, and metres along. Corner colour: how deep (r), how steep (g).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/stuff.gdshaderinc"
uniform float level = -1e6;
uniform vec3 top = vec3(0.3);
uniform vec3 deep = vec3(0.040, 0.016, 0.006);
uniform vec3 shoal = vec3(0.20, 0.09, 0.03);
uniform float bed = 4.0;
uniform vec3 bed_tint = vec3(0.86, 0.55, 0.30);
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	if (eye.y < level && at.y < level) {
		discard;
	}
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	float t = TIME * (0.55 + 1.6 * COLOR.g);
	float a = textureLod(drifting, vec2(UV.x * 0.21, UV.y * 0.062 - t * 0.12), 0.0).r;
	float b = textureLod(drifting, vec2(UV.x * 0.55 + 0.3, UV.y * 0.17 - t * 0.31), 0.0).r;
	float c = textureLod(drifting, vec2(UV.x * 1.30 + 0.7, UV.y * 0.45 - t * 0.62), 0.0).r;
	vec3 face = normalize(vec3((b - 0.5) * 0.35 + (c - 0.5) * 0.25, 1.0, (a - 0.5) * 0.35 + (c - 0.5) * 0.20));
	vec3 back = reflect(look, face);
	back.y = abs(back.y);
	float sky = leafy(at, 0.0);
	float free = sun_free(at, 0.0);
	vec3 shine = mix(air + air_glow * pow(max(dot(back, sun_to), 0.0), 4.0), top, smoothstep(0.0, 0.6, back.y)) * under_leaves(sky) * mix(0.55, 1.0, sky);
	float graze = 0.05 + 0.85 * pow(1.0 - clamp(-look.y, 0.0, 1.0), 4.0);
	vec3 light = from_sky(vec3(0.0, 1.0, 0.0)) * under_leaves(sky) + from_sun(vec3(0.0, 1.0, 0.0), free) + from_fire(at, vec3(0.0, 1.0, 0.0));
	vec3 ground_ = stuff(bed, at.xz + (vec2(b, c) - 0.5) * 0.10, far, max(-look.y, 0.1)) * bed_tint;
	vec3 body = mix(mix(ground_, shoal, smoothstep(0.0, 0.45, COLOR.r)), deep, smoothstep(0.30, 1.0, COLOR.r));
	vec3 col = mix(body * light, shine, graze) + sun_light * pow(max(dot(back, sun_to), 0.0), 60.0) * free * 0.9;
	float foam = smoothstep(0.62, 0.70, b * 0.5 + c * 0.35 + a * 0.15 + COLOR.g * 0.34 + (1.0 - smoothstep(0.0, 0.12, COLOR.r)) * 0.05);
	foam = floor(foam * 3.0 + 0.5) / 3.0;
	col = mix(col, vec3(0.86, 0.78, 0.64) * light * 0.85, foam * 0.85);
	ALBEDO = through_leaves(col, at, eye, sky);
}
