// The ground of the sunny hills: like lands/ground.gdshader, and on top of it the fields. Each place knows which field it lies in and which way its rows run
// (fields picture: r the kind, g the direction), so the furrows, the rows of lavender and the lines of young wheat are drawn here, sharp from near and calm from afar.
// The wind goes over the ripe wheat in long light waves, the same ones that bend the stalks (plant.gdshader).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/stuff.gdshaderinc"
uniform float level = -1e6;
uniform sampler2D lies : filter_linear, repeat_disable;       // how much of the second to fifth stuff
uniform sampler2D faces : filter_linear, repeat_disable;      // which way it faces (r: x, g: z), sky (b)
uniform sampler2D fields : filter_nearest, repeat_disable;    // which field (r, times 255), which way its rows run (g, times pi)
uniform float wide = 512.0;
uniform float which[6];
uniform vec3 tint[6];
uniform vec2 steep = vec2(0.72, 0.60);
uniform vec2 usual = vec2(0.42, 0.10);
uniform float ragged = 1.6;
uniform float frayed = 1.2;                                   // metres by which a field's edge wanders
uniform vec4 kind_row[7];                                     // of each kind of field: its tile, metres from row to row, how wide a row is (0 to 1), how much it stands up
uniform vec3 kind_tint[7];
uniform vec3 row_tint[7];
uniform vec4 kind_more[7];                                    // the tile of the row itself, how much the wind shows in it, metres up to which real plants stand there, (free)
uniform float planted = 0.0;                                  // 1: real plants stand in the rows as far as kind_more says, and the ground under them is bare
uniform float plain = 0.0;
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (not_mine(at.xz)) {
		discard;
	}
	vec2 uv = on_faces(at.xz, wide);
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
	// the field
	vec2 fray = (textureLod(drifting, at.xz * 0.05, 0.0).rg - 0.5) * vec2(1.0, -1.0) * 5.0 + (textureLod(drifting, at.zx * 0.31, 0.0).rg - 0.5) * 2.0;
	vec4 here = textureLod(fields, own_xz(at.xz + fray * frayed) / wide + 0.5, 0.0);
	int k = clamp(int(here.r * 255.0 + 0.5), 0, 6);
	if (k > 0) {
		float turn = here.g * 3.14159265;
		vec2 across = vec2(-sin(turn), cos(turn));
		vec4 r = kind_row[k];
		vec3 b = stuff(r.x, at.xz, far, along) * kind_tint[k];
		float p = dot(at.xz, across) / r.y;
		float slip = fwidth(p);
		float q = abs(fract(p) - 0.5) * 2.0;                   // 1 between two rows, 0 in the middle of one
		float line = 1.0 - smoothstep(r.z - 0.10 - slip, r.z + 0.10 + slip, q);
		float calm = smoothstep(0.35, 0.95, slip);
		line = mix(line, r.z, calm);
		line *= mix(1.0, smoothstep(kind_more[k].z * 0.82, kind_more[k].z + 0.01, far), planted);
		float third = abs(fract(p / 4.0) - 0.5) * 2.0;         // and from further away every fourth, where feet and hooves have gone
		float slip4 = slip / 4.0;
		float path = (1.0 - smoothstep(0.16, 0.30 + slip4, third)) * smoothstep(0.25, 0.7, slip) * (1.0 - smoothstep(0.45, 1.1, slip4));
		line = clamp(line * (1.0 - 0.75 * path), 0.0, 1.0);
		vec3 c = stuff(kind_more[k].x, at.xz + 3.0, far, along) * row_tint[k];
		float gust = 0.5 + 0.5 * sin(TIME * 0.7 - dot(at.xz, vec2(0.050, 0.031)));
		float fine = textureLod(drifting, at.xz * 0.028 - vec2(0.9, 0.45) * TIME * 0.05, 0.0).r;
		c *= 1.0 + kind_more[k].y * (smoothstep(0.35, 1.0, gust) * smoothstep(0.35, 0.65, fine) - 0.25);
		b = mix(b, c, clamp(line + bite * 0.5 * (1.0 - calm), 0.0, 1.0));
		float side = (fract(p) - 0.5) * 2.0;
		face = normalize(face + vec3(across.x, 0.0, across.y) * side * (1.0 - q) * 1.6 * r.w * (1.0 - calm));
		col = b;
	}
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
	float free = sun_free(at, 0.0);
	col *= from_sky(face) * f.b + from_sun(face, free) + from_fire(at, face);
	ALBEDO = through_air(col, at, eye);
}
