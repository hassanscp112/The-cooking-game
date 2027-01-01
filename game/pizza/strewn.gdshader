// Olives, corn, basil and torn mozzarella as they were strewn. In the oven each stays its own piece: it goes up with the dough, the cheese runs
// around its foot and it browns where it stands. Only mozzarella runs flat, and a leaf curls.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx, cull_back;

#include "pizza.gdshaderinc"
uniform sampler2D paint : source_color, filter_nearest, repeat_disable;
uniform vec3 soft = vec3(0.0);          // curls up, runs flat, shrinks
uniform float round_ = 0.15;
uniform float sag = 0.0;
uniform vec3 held_at = vec3(0.0);
uniform bool loose = false;             // still in the air
varying vec3 at;
varying vec2 now;                       // brown, melt
varying float high;
varying float own;
varying float gone;                     // run into the cheese
varying vec3 nature;                    // curls up, runs flat, is a strand of cheese

// A leaf in the heat goes limp: it lies down on the cheese, its rim ruffles, and only a few tips stand up. The same sum is in piece.gd
float wilts(vec3 v, float own_) {
	float far = length(v.xz);
	return far * far * mix(-9.0, 15.0, own_) + 0.0011 * sin(v.x * 430.0 + own_ * 9.0) * sin(v.z * 380.0 + own_ * 5.0) * smoothstep(0.002, 0.010, far);
}

void vertex() {
	nature = vec3(soft.xy, 0.0);
	if (frozen) {                                                      // many kinds in one, see piece.gd
		own = COLOR.r;
		high = COLOR.g;
		now = vec2(COLOR.b * 1.25, COLOR.a);
		gone = UV2.x;
		nature = vec3(UV2.y > 3.5 && UV2.y < 4.5 ? 1.0 : 0.0, UV2.y < 0.5 || UV2.y > 4.5 ? 1.0 : 0.0, UV2.y < 0.5 ? 1.0 : 0.0);
		float d = distance(VERTEX.xz, held_at.xz);
		VERTEX.y -= sag * d * d;
	} else {
	own = fract(sin(dot(INSTANCE_CUSTOM.xy, vec2(127.1, 311.7))) * 43758.5453);
	now = vec2(0.0);
	gone = 0.0;
	high = clamp(VERTEX.y / 0.006, 0.0, 1.0);
	if (soft.y > 0.0) {                                                // no two torn alike
		VERTEX *= 1.0 + 0.30 * sin(dot(VERTEX, vec3(170.0, 120.0, 210.0)) + own * 40.0);
	}
	if (!loose) {
		vec2 spot = (INSTANCE_CUSTOM.xy - 0.5) * 0.42;
		vec4 s = baked_at(vec2(atan(spot.y, spot.x) / TAU, length(spot) / round_));
		now = COLOR.a > 0.5 ? vec2(s.r * 1.25, s.g) : vec2(max(0.0, s.r - COLOR.g * 1.15 - 0.04) * 1.25, COLOR.r);          // strewn on a baked one it cooks for itself
		float done = smoothstep(0.08, 0.75, now.y);
		float runs = soft.y * smoothstep(0.05 + 0.10 * own, 0.40 + 0.14 * own, now.y);
		gone = runs;
		float far = length(VERTEX.xz);
		VERTEX.xz *= (1.0 - soft.z * done) * (1.0 + 0.22 * sin(runs * 3.1416 * 0.7));
		VERTEX.y += soft.x * done * wilts(VERTEX, own);
		// how high it stands: with the risen dough, and at least a little out of what has melted around it. Mozzarella sinks into its own pool
		float foot = INSTANCE_CUSTOM.a * 60.0;                          // millimetres from the dough to its underside
		float molten = stands(INSTANCE_CUSTOM.xy, s.g);
		float lift = INSTANCE_CUSTOM.z * 40.0 * smoothstep(0.0, 1.0, s.b) + mix(clamp(molten - foot - 1.2, -foot * 0.6 * done, 12.0) * done, molten - foot - 1.6, runs);
		vec3 w = mat3(MODEL_MATRIX) * VERTEX;
		w.y *= 1.0 - 0.92 * runs;
		VERTEX = inverse(mat3(MODEL_MATRIX)) * (w + vec3(0.0, lift * 0.001, 0.0));
	}
	}
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (gone > 0.90) {                     // the last of a strand in its pool would be a hair-thin line
		discard;
	}
	vec3 c = texture(paint, UV).rgb * (0.86 + 0.28 * own);
	c = mix(c, mix(vec3(0.90, 0.72, 0.36), vec3(0.92, 0.79, 0.49), own), nature.z);
	float cooked = smoothstep(0.05, 0.7, now.y);
	float speck = texture(spots, UV * 5.0 + own).b;
	c = mix(c, c * mix(vec3(0.80, 0.74, 0.70), vec3(1.05, 0.72, 0.50) * (0.75 + 0.5 * speck), nature.x), cooked * (1.0 - nature.y));
	c = mix(c, mix(vec3(0.94, 0.86, 0.69), vec3(0.88, 0.72, 0.42), nature.z) * (0.88 + 0.22 * speck), smoothstep(0.0, 0.6, gone));
	float b = now.x * (0.30 + 0.40 * high + 0.35 * smoothstep(0.45, 0.95, speck) - 0.04 * nature.x);
	c = browned(c, min(b, max(0.62, now.x * 1.05 - 0.25)), speck);
	c = knifed(c, at);
	vec3 face = mat3(INV_VIEW_MATRIX) * NORMAL;
	float shine = 0.35 + 0.55 * cooked;
	c = mix(c, vec3(1.0, 0.92, 0.78), mirrors(at, normalize(face + (vec3(texture(spots, UV * 1.6 + own).b, 0.5, texture(spots, UV * 1.6 + own + 0.37).b) - 0.5) * 0.5), CAMERA_POSITION_WORLD, 40.0) * 0.34 * shine * (1.0 - 0.6 * nature.x) * (1.0 - smoothstep(0.45, 0.85, b)));
	EMISSION = c * (oven_light(at, face, TIME) + hot_clay(face) * 0.30) + vec3(1.0, 0.66, 0.34) * oven_glint(at, face, CAMERA_POSITION_WORLD) * shine * 0.6;
	ALBEDO = c * mix(1.0, 0.25, min(1.0, burns * 1.2)) * mix(0.70, 1.0, smoothstep(0.0, 0.4, high));
	NORMAL = normalize(NORMAL + (vec3(speck, texture(spots, UV * 5.0 + own + 0.13).b, 0.5) - 0.5) * 0.5);          // wet, but never one flat mirror
	SPECULAR = 0.26 * shine * (1.0 - 0.8 * nature.x) * (1.0 - 0.6 * nature.y * (1.0 - gone));
	ROUGHNESS = 0.46;
	IRRADIANCE = vec4(0.40, 0.25, 0.13, min(1.0, burns * 4.0));
}
