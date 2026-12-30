// The canyon's ground, near and far: red earth, the cart's way, river gravel, dried mud, grass; and where it is steep the layers of the rock.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/stuff.gdshaderinc"
#include "layers.gdshaderinc"
uniform float level = -1e6;
uniform sampler2D lies : filter_linear, repeat_disable;       // how much of the second to fifth stuff
uniform sampler2D faces : filter_linear, repeat_disable;      // which way it faces (r: x, g: z), sky (b)
uniform float wide = 512.0;
uniform float which[6];
uniform vec3 tint[6];
uniform vec2 steep = vec2(0.80, 0.70);
uniform vec2 usual = vec2(0.42, 0.10);
uniform float ragged = 1.6;
uniform vec4 lush = vec4(0.0, 0.0, 0.0, -1.0);               // behind the gate the grass is green: its tint, and its tile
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
	vec2 uv = wide < 600.0 ? in_near(at.xz) : in_far(at.xz);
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
	float n = textureLod(drifting, at.xz * 0.0173, 0.0).r * 0.6 + textureLod(drifting, at.zx * 0.071 + 0.3, 0.0).r * 0.4;      // broken stone lies about in patches
	float grit_ = smoothstep(0.46, 0.54, (n - 0.50) * 3.2 + 0.40 - bite * 1.5);
	col = mix(col, stuff(which[5], at.xz, far, along) * tint[5], grit_);
	col *= 0.90 + 0.22 * textureLod(drifting, at.xz * 0.0061 + 0.2, 0.0).r;
	for (int i = 0; i < 4; i++) {
		float w = m[i];
		if (w > 0.02) {
			bool green = i == 3 && lush.w >= 0.0 && at.y < 24.0 && at.z < -96.0 - 6.0 * sin(at.x * 0.31);
			vec3 b = green ? stuff(lush.w, at.xz, far, along) * lush.rgb : stuff(which[i + 1], at.xz, far, along) * tint[i + 1];
			col = mix(col, b, smoothstep(0.46, 0.54, w - bite * ragged * min(w * 6.0, 1.0)));
		}
	}
	if (stone > 0.02) {
		vec3 b = rock_colour(layer_at(at), side_of(at, face), far, face.y, 1.0);
		col = mix(col, b, smoothstep(0.46, 0.54, stone - bite * min(stone * 6.0, 1.0)));
	}
	col = wet(mix(col, vec3(0.42), plain), face, f.b);
	if (full > 0.02) {
		vec4 w = water_over(at, face);
		col = mix(col, w.rgb, w.a);
	}
	float open = mix(0.58, 1.0, f.b);                         // the walls throw light down here, too
	float free = sun_free(at, 0.0);
	col *= from_sky(face) * open + from_wall(at, vec3(0.0, 1.0, 0.0), open) * 1.5 * (1.0 - free) + from_sun(face, free) + from_fire(at, face);
	if (blows.z > 0.0 && far < 170.0) {
		col = mix(col, vec3(0.62, 0.38, 0.26) * (from_sky(vec3(0.0, 1.0, 0.0)) * f.b + sun_light * free * 0.62), blown(at, far) * 0.62 * (1.0 - stone) * f.b);
	}
	ALBEDO = through_air(col, at, eye);
}
