// The water in the geyser's bowl. It breathes; before it breaks out it swells into a smooth blue dome, and afterwards it is gone for a while and comes back.
// VERTEX: on a flat round sheet, 1 wide. `high`: how far it stands over (or under) its rest, `dome`: how much of that is a dome (volcanic.gd)
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "../light.gdshaderinc"
uniform vec3 top = vec3(0.3);
uniform float dome = 0.0;
uniform float stirred = 0.0;
varying vec3 at;
varying vec3 way;
varying float rim_;

void vertex() {
	float r = length(VERTEX.xz);
	vec2 to = r > 0.001 ? VERTEX.xz / r : vec2(0.0);
	float k = clamp(1.0 - r * r / 0.52, 0.0, 1.0);
	float y = dome * (1.0 - pow(1.0 - k, 1.6)) * 0.95;
	y += stirred * 0.10 * sin(r * 9.0 - TIME * 7.0) * (1.0 - r);
	float s = dome * 2.2 * r * step(r, 0.72);
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz + vec3(0.0, y, 0.0);
	way = normalize(vec3(to.x * s * 0.6, 1.0, to.y * s * 0.6));
	rim_ = r;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 look = normalize(at - eye);
	vec2 q = at.xz * 0.5;
	vec2 push = vec2(textureLod(drifting, q + TIME * 0.05, 0.0).r, textureLod(drifting, q.yx - TIME * 0.04, 0.0).r) - 0.5;
	vec3 face = normalize(way + vec3(push.x, 0.0, push.y) * (0.12 + 0.5 * stirred));
	vec3 back = reflect(look, face);
	vec3 shine = mix(air + air_glow * pow(max(dot(back, sun_to), 0.0), 4.0), top, smoothstep(0.0, 0.6, abs(back.y)));
	float free = sun_free(at, 0.5);
	vec3 light = from_sky(face) + from_sun(face, free) + from_fire(at, face);
	float inside = smoothstep(0.95, 0.15, rim_);
	vec3 body = mix(vec3(0.44, 0.62, 0.62), vec3(0.10, 0.40, 0.50), inside);
	body = mix(body, vec3(0.32, 0.70, 0.78), clamp(dome, 0.0, 1.0) * inside);
	float white = smoothstep(0.50, 0.66, textureLod(drifting, at.xz * 0.9 + TIME * 0.2, 0.0).r + stirred * 0.35 - 0.1) * stirred;
	vec3 col = mix(body, vec3(0.86, 0.93, 0.94), white) * light;
	float graze = pow(1.0 - clamp(dot(-look, face), 0.0, 1.0), 3.0);
	col = mix(col, shine, mix(0.05, 0.75, graze));
	col += sun_light * free * 0.6 * step(0.5, pow(max(dot(back, sun_to), 0.0), 90.0));
	ALBEDO = through_air(col, at, eye);
}
