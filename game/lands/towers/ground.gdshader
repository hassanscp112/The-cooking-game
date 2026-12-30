// The ground by the river: lands/ground.gdshader with a wet rim along the water, the light of the lanterns, and rain.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/towers/lamps.gdshaderinc"
uniform float level = -1e6;                                   // a mirror's eye looks from under the water: what lies down there is not in its picture
#include "res://lands/stuff.gdshaderinc"
uniform sampler2D lies : filter_linear, repeat_disable;       // how much of the second to fifth stuff
uniform sampler2D faces : filter_linear, repeat_disable;      // which way it faces (r: x, g: z), sky (b)
uniform float wide = 512.0;
uniform float which[6];
uniform vec3 tint[6];
uniform vec2 steep = vec2(0.72, 0.60);                        // from which to which slope the sixth takes over (how much it faces up)
uniform vec2 usual = vec2(0.42, 0.10);                       // how light the first stuff is, and how much its dots differ (Land.mat works it out)
uniform float ragged = 1.6;
uniform float wet = 0.0;                                      // rain makes it dark and gives it a shine
uniform float plain = 0.0;
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (not_mine(at.xz)) {
		discard;
	}
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < level && at.y < level) {
		discard;
	}
	vec2 uv = abs(wide - near_at.z) < 1.0 ? in_near(at.xz) : in_far(at.xz);
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 f = texture(faces, uv).rgb;
	vec3 face = vec3(f.r * 2.0 - 1.0, 0.0, f.g * 2.0 - 1.0);
	face.y = sqrt(max(1.0 - dot(face, face), 0.0025));
	face = normalize(face);
	vec4 m = with_way(texture(lies, lying(at.xz, uv)), at.xz);
	float stone = smoothstep(steep.x, steep.y, face.y);
	float along = max(dot(-look, face), 0.05);
	vec3 a = stuff(which[0], at.xz, far, along) * tint[0];
	float bite = clamp((sqrt(dot(a, GREY)) - usual.x) / usual.y * 0.13, -0.4, 0.4);
	vec3 col = a;
	for (int i = 0; i < 4; i++) {
		float w = m[i];
		if (w > 0.02) {
			vec3 b = stuff(which[i + 1], at.xz, far, along) * tint[i + 1];
			float on = w - bite * ragged * min(w * 6.0, 1.0);
			col = mix(col, b, smoothstep(0.46, 0.54, on));
		}
	}
	if (stone > 0.02) {
		vec3 b = stuff(which[5], side_of(at, face), far, 0.8) * tint[5];
		col = mix(col, b, smoothstep(0.46, 0.54, stone - bite * ragged * min(stone * 6.0, 1.0)));
	}
	col = mix(col, vec3(0.42), plain);
	// beside the river everything is wet, and under its skin it is green and dim
	float damp = smoothstep(0.62, 0.10, at.y + bite * 0.35);
	col *= mix(1.0, 0.50, max(damp, 0.42 * wet));
	float free = sun_free(at, 0.0);
	vec3 light = from_sky(face) * f.b + from_sun(face, free) + from_fire(at, face) + from_lamps(at, face);
	col *= light;
	if (wet > 0.0) {
		col += air * wet * 0.22 * pow(1.0 - along, 3.0) * smoothstep(0.45, 0.7, m.g + m.a - bite * 0.5) * f.b;
	}
	ALBEDO = through_air(col, at, eye);
}
