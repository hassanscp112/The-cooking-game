// Water in the air: waves thrown up by the rocks, the hole in the headland that spouts, the waterfall's foot, and what the storm blows back over the edge.
// One card each. Which of the four it is and how strong stands in its lucky numbers (x luck, y kind / 4, z strength); its place is the foot of the rock, its first column which way the sea lies.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://lands/light.gdshaderinc"
#include "res://lands/sea/sea.gdshaderinc"
uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
uniform vec4 gale = vec4(0.97, -0.24, 0.45, 0.0);
uniform vec2 mouth = vec2(-72.0, 30.0);                       // where the sea goes in under the headland
varying vec3 at;
varying float old;                                           // 0 just thrown up, 1 gone
varying float strong;

float h1(float a) {
	return fract(sin(a * 78.233 + 3.1) * 4375.85);
}

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	vec3 out_ = MODEL_MATRIX[0].xyz;
	float luck = INSTANCE_CUSTOM.x;
	int kind = int(INSTANCE_CUSTOM.y * 4.0 + 0.5);
	float l2 = h1(luck);
	float l3 = h1(luck + 0.37);
	float size = 0.0;
	float tall = 1.0;
	float hh = 0.0;
	vec2 wind = vec2(0.0);                                   // how far the top of a fan is blown over
	at = foot;
	old = 1.0;
	strong = 1.0;
	float period = TAU / sqrt(9.81 * TAU / long_);
	if (kind < 2) {
		vec2 from = kind == 0 ? foot.xz + out_.xz * 3.0 : mouth;
		vec4 s = shore_at(from);
		float big = sets(dot(from, comes) + s.z) * s.w * high;
		float t = since_crest(from, s) * period - luck * 1.30 - (kind == 1 ? 0.7 : 0.0);
		float h = kind == 0 ? big * big * INSTANCE_CUSTOM.z * (0.9 + 3.6 * l2 * l2) : max(big - 0.85, 0.0) * (5.0 + 8.0 * l2);
		h = min(h, 9.0 + 6.0 * smoothstep(9.0, 40.0, h));
		float v = sqrt(2.0 * 7.5 * h);
		float whole = 2.0 * v / 7.5 + 0.25;
		if (t > 0.0 && t < whole && h > 0.5 && (kind == 1 || h1(luck + 0.71) < 0.42 + 0.6 * gale.z)) {
			old = t / whole;
			float y = v * t - 0.5 * 7.5 * t * t;
			float near = kind == 0 ? 1.0 : 0.28;
			hh = 0.5 * (y + 0.9 + 0.12 * h);                       // the fan stands on the rock's foot; it rises and falls back with its highest drops
			at.y += hh - 0.9;
			at.xz += out_.xz * (0.3 + (0.4 + 1.5 * l3) * t * near) + vec2(-out_.z, out_.x) * (l3 - 0.5) * 2.2 * t * near + gale.xy * gale.z * t * t * 1.1;
			size = (0.7 + 0.30 * h * near + 1.0 * t * (kind == 1 ? 0.4 : 1.0)) * (0.65 + 0.8 * l3 * l3);
			tall = hh / size;
			wind = gale.xy * gale.z * (0.5 + 1.6 * t);
		}
	} else if (kind == 2) {
		float much = smoothstep(0.55, 0.85, gale.z);
		float t = fract(clock * 0.42 + luck);
		old = 0.25 + 0.75 * t;
		if (l2 < much) {
			float f = t * 2.4;
			at.xz += gale.xy * (1.0 + 11.0 * f * (0.7 + 0.6 * l3)) + vec2(0.0, (l3 - 0.5) * 5.0 * f);
			at.y += 5.0 + (8.0 + 7.0 * l2) * f * exp(-f * 0.75) - 1.1 * f * f;
			size = 1.5 + 3.4 * f;
			strong = 0.85;
		}
	} else {
		float t = fract(clock * 0.30 + luck);
		old = 0.30 + 0.70 * t;
		at.y += 0.4 + 3.4 * t * (0.6 + l2);
		at.xz += gale.xy * t * 2.0 + out_.xz * t * 1.6;
		size = (1.6 + 2.4 * t) * (1.0 - smoothstep(0.55, 0.85, gale.z));
		strong = 0.7;
	}
	vec3 to = (CAMERA_POSITION_WORLD - land_at) - at;
	vec3 right = normalize(vec3(to.z, 0.0, -to.x) + 1e-5);
	vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), normalize(cross(to, right)), kind < 2 ? 0.0 : 0.6));
	at += (right * VERTEX.x * (l2 > 0.5 ? 1.0 : -1.0) + up * VERTEX.y * tall) * size;
	at.xz += wind * (VERTEX.y * 0.5 + 0.5);
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	if (size <= 0.0) {
		VERTEX = vec3(0.0, -900.0, 0.0);
	}
	UV = (UV + vec2(floor(l3 * 3.99) + (kind < 2 ? 0.0 : 4.0), 0.0)) * vec2(0.125, 1.0);
}

void fragment() {
	vec4 c = texture(sheet, UV);
	float stays = mix(0.22, 0.97, old * old * 0.4 + old * 0.6);
	float a = smoothstep(stays - 0.05, stays + 0.20, c.a) * strong;
	a = floor(a * 4.0 + 0.5) / 4.0;
	if (a < 0.1 || distance(at, (CAMERA_POSITION_WORLD - land_at)) < 2.2) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 look = normalize(at - eye);
	float free = sun_free(at, max(at.y, 0.0) + 1.0);
	vec3 col = c.rgb * (sky_up * 0.78 + sun_light * free * (0.34 + 0.7 * pow(max(dot(look, sun_to), 0.0), 5.0)));
	ALBEDO = through_air(min(col, vec3(0.90)), at, eye);
	ALPHA = a * 0.88 * smoothstep(2.0, 9.0, distance(at, eye));
}
