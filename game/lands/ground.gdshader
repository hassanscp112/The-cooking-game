// The ground of a land, near (512 m) or far (4 km): up to five stuffs by a map, a sixth where it is steep. Its shape is only roughly in the triangles;
// which way every half metre faces, and how much sky it sees, stands in a picture.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "light.gdshaderinc"
uniform float level = -1e6;                                   // a mirror's eye looks from under the water: what lies down there is not in its picture
#include "stuff.gdshaderinc"
uniform sampler2D lies : filter_linear, repeat_disable;       // how much of the second to fifth stuff
uniform sampler2D faces : filter_linear, repeat_disable;      // which way it faces (r: x, g: z), sky (b)
uniform float wide = 512.0;
uniform float which[6];
uniform vec3 tint[6];
uniform vec2 steep = vec2(0.72, 0.60);                        // from which to which slope the sixth takes over (how much it faces up)
uniform vec2 usual = vec2(0.42, 0.10);                       // how light the first stuff is, and how much its dots differ (Land.mat works it out)
uniform float ragged = 1.6;
uniform vec4 ripple = vec4(0.0);                              // waves the wind has drawn: which way (x, z), how long (m), how high
uniform sampler2D drift_map : filter_linear, repeat_enable, hint_default_white;
uniform float sparkle = 0.0;
uniform vec3 blown_tint = vec3(0.92, 0.95, 1.0);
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
	float waves = 0.0;
	if (ripple.w > 0.0 && far < 90.0) {
		vec2 d = ripple.xy;
		float bend = texture(drift_map, at.xz * 0.011).r * 9.0 + texture(drift_map, at.xz * 0.043).r * 3.0;
		float k = 6.2831853 / ripple.z;
		float fine = smoothstep(90.0, 14.0, far * (ripple.z > 0.5 ? 0.5 : 1.0)) * (1.0 - stone) * (1.0 - m.r) * (1.0 - m.g);
		float q = dot(at.xz, d) * k + bend * 2.4;
		waves = (cos(q) + 0.35 * cos(q * 2.0 + 0.7)) * fine;
		face = normalize(face + vec3(d.x, 0.0, d.y) * waves * ripple.w);
	}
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
	float pale = smoothstep(0.30, 0.50, dot(col, GREY));       // only snow and light sand sparkle, not the gravel between
	float free = sun_free(at, 0.0);
	float sky = leafy(at, 0.0);
	vec3 light = from_sky(face) * under_leaves(sky) * f.b + from_sun(face, free) + from_fire(at, face);
	col *= light;
	if (blows.z > 0.0 && far < 170.0) {
		col = mix(col, blown_tint * (from_sky(vec3(0.0, 1.0, 0.0)) * f.b + sun_light * free * 0.62), blown(at, far) * 0.62 * (1.0 - stone) * f.b);
	}
	if (sparkle > 0.0 && far < 40.0) {                        // single grains of snow that throw the sun into the eye, never bigger than a dot of the picture
		vec2 cell = floor(at.xz * exp2(floor(log2(420.0 / far))));
		vec3 lean = normalize(face + vec3(rnd(cell) - 0.5, 0.3, rnd(cell + 41.0) - 0.5) * 1.7);
		float hit = pow(max(dot(reflect(look, lean), sun_to), 0.0), 90.0);
		col += sun_light * step(0.55, hit) * sparkle * free * smoothstep(40.0, 12.0, far) * step(0.80, rnd(cell + 7.0)) * pale;
	}
	ALBEDO = through_leaves(col, at, eye, sky);
}
