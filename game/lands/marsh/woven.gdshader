// Everything people have made in the marsh: bundles, mats, ropes, planks, tarred boats. One paint for all, so that a house is one call to draw.
// Corner colour: how open it lies (r), which tile (g, whole number; 240: a flame shines through, 241: embers), tint and how light (b, 16 steps each), how high over the ground (a, 12 m).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/stuff.gdshaderinc"
#include "res://lands/marsh/lamps.gdshaderinc"
#include "res://lands/marsh/hall.gdshaderinc"
uniform float level = -1e6;
uniform sampler2D mere : filter_linear, repeat_disable;       // where water is, for the light it throws up
uniform float flame = 0.0;
varying vec3 at;
varying vec3 way;
varying float up;
varying float open;
varying flat float tile;
varying flat vec3 mine;

const vec3 TINTS[11] = vec3[11](vec3(1.02, 0.97, 0.94), vec3(1.10, 1.05, 1.02), vec3(0.72, 0.69, 0.70), vec3(0.70, 0.27, 0.20), vec3(0.24, 0.33, 0.40),
		vec3(0.98, 0.70, 0.40), vec3(0.62, 0.66, 0.48), vec3(0.22, 0.19, 0.19), vec3(1.30, 1.28, 1.24), vec3(0.95, 1.00, 1.10), vec3(0.66, 0.50, 0.42));

void vertex() {
	vec3 p = VERTEX;
	if (INSTANCE_CUSTOM.z > 0.002) {                          // it floats
		vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
		float t = TIME * 0.7 + foot.x;
		p.y += 0.018 * sin(t) + p.x * 0.006 * sin(t * 0.73 + 1.0) + p.z * 0.035 * sin(t * 0.91);
		VERTEX = p;
	}
	at = (homely(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	up = COLOR.a * 12.0;
	open = COLOR.r;
	tile = floor(COLOR.g * 255.0 + 0.5);
	int b = int(COLOR.b * 255.0 + 0.5);
	mine = TINTS[min(b / 16, 10)] * (0.62 + 0.76 * float(b % 16) / 15.0) * (0.92 + 0.16 * INSTANCE_CUSTOM.y);
}

void fragment() {
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < level && at.y < level) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 face = normalize(way);
	if (tile > 240.5) {                                        // embers: dark crust, hot in its cracks and where two lie together
		float n = textureLod(drifting, at.xz * 1.9 + at.y * 1.3, 0.0).r;
		float heat = smoothstep(0.30, 0.66, n + 0.10 * sin(TIME * 0.9 + at.x * 9.0) + 0.16 * (1.0 - max(face.y, 0.0))) * mix(0.35, 1.0, flame);
		ALBEDO = through_air(vec3(0.07, 0.06, 0.055) * (from_sky(face) + 0.35) + vec3(1.15, 0.36, 0.07) * heat, at, eye);
	} else if (tile > 200.0) {                                        // woven of thin strips, a flame behind it
		vec3 c = stuff(12.0, UV * 2.0, far, 0.8);
		float gap = smoothstep(0.20, 0.05, dot(c, GREY));
		vec3 day = c * mine * (from_sky(face) + from_sun(face, sun_free(at, up + 0.4)));
		float beat = 0.90 + 0.10 * sin(TIME * 7.0 + at.x * 3.0) * sin(TIME * 4.3 + at.z);
		ALBEDO = through_air(mix(day, vec3(1.15, 0.66, 0.27) * (0.45 + 0.95 * gap) * beat, flame), at, eye);
	} else {
		float along = max(dot(-look, face), 0.05);
		vec3 col = stuff(tile, UV * 2.0, far, along) * mine;
		float free = sun_free(at + vec3(face.x, 0.0, face.z) * 0.7, up + 0.45);
		vec3 light = from_sky(face) * open * 1.45 + from_sun(face, free * mix(0.35, 1.0, open)) + from_fire(at, face) + from_lamps(at, face);
		vec2 ax = hall.zw;
		vec2 rel = at.xz - hall.xy;
		float u = dot(rel, ax);
		float w = dot(rel, vec2(-ax.y, ax.x));
		float y = at.y - hall_is.w;
		if (abs(u) < hall_is.x && arched(w, y) < 1.12) {         // inside the hall: a low sun comes through its woven ends
			float su = dot(sun_to.xz, ax);
			if (abs(su) > 0.05 && sun_to.y > 0.0) {
				float t = (sign(su) * hall_is.x - u) / su;
				vec2 there = vec2(w + dot(sun_to.xz, vec2(-ax.y, ax.x)) * t, y + sun_to.y * t);
				light += sun_light * (clamp(dot(face, sun_to), 0.0, 1.0) * 1.5 + 0.12) * woven_end(there.x, there.y, smoothstep(9.0, 34.0, t)) * step(there.y, hall_is.z);
			}
		}
		// the water throws the sun back up: slow bright nets under bridges, on boats and walls
		vec3 back = vec3(sun_to.x, -sun_to.y, sun_to.z);
		float catches = max(dot(face, back) + 0.12, 0.0);
		if (catches > 0.0 && at.y < 6.0 && sun_to.y > 0.03 && far < 90.0) {
			vec2 p = at.xz - back.xz / back.y * at.y;
			vec2 here = p / NEAR_WIDE + 0.5;
			float wet = smoothstep(0.0, 0.03, textureLod(mere, here, 0.0).r);
			if (wet > 0.0) {
				float a = textureLod(drifting, p * vec2(0.115, 0.090) + TIME * vec2(0.012, 0.007), 0.0).r;
				float b = textureLod(drifting, p.yx * vec2(0.083, 0.121) - TIME * vec2(0.009, 0.013), 0.0).r;
				float net = pow(clamp(1.0 - abs(a - b) * 11.0, 0.0, 1.0), 2.0);
				light += sun_light * catches * wet * (0.10 + 0.95 * net) * sun_free(vec3(p.x, 0.0, p.y), 0.2) * smoothstep(6.0, 2.5, at.y) * 0.75;
			}
		}
		ALBEDO = through_air(col * light, at, eye);
	}
}
