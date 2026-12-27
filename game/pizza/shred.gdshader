// Torn cheese as it was strewn, before it runs: each shred sinks into the molten cheese at its place.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_back, depth_draw_always;          // ALPHA: drawn after the ink lines, or there would be nothing but lines

#include "pizza.gdshaderinc"
uniform float round_ = 0.15;
uniform float sag = 0.0;
uniform vec3 held_at = vec3(0.0);
uniform bool loose = false;             // still in the hand, in the bowl or in the air
varying vec3 at;
varying float own;
varying float gone;
varying float face_up;

void vertex() {
	own = INSTANCE_CUSTOM.a;
	gone = 0.0;
	if (!loose) {
		vec2 spot = (INSTANCE_CUSTOM.xy - 0.5) * 0.42;
		vec4 s = baked_at(vec2(atan(spot.y, spot.x) / TAU, length(spot) / round_));
		float melt = COLOR.a > 0.5 ? s.g : COLOR.r;                    // strewn on a baked one it melts for itself
		float soft = smoothstep(0.05 + 0.15 * own, 0.45 + 0.15 * own, melt);
		gone = soft;
		// down to the dough and flat; the way down in its own space
		vec3 down = inverse(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0);
		VERTEX *= mix(1.0, 0.86, soft);
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		VERTEX += down * (INSTANCE_CUSTOM.z * 0.0 + stands(INSTANCE_CUSTOM.xy, s.g) * 0.001 * 0.6 - 0.004 * soft);
	}
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face_up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

void fragment() {
	if (gone > 0.985) {
		discard;
	}
	vec3 c = mix(vec3(0.90, 0.72, 0.36), vec3(0.92, 0.79, 0.49), own) * (0.92 + 0.16 * texture(grain, UV + own).a);
	c = mix(c, vec3(0.88, 0.68, 0.38), gone);
	vec3 face = mat3(INV_VIEW_MATRIX) * NORMAL;
	EMISSION = c * (oven_light(at, face, TIME) + hot_clay(face) * 0.30);
	c *= mix(0.55, 1.0, smoothstep(-0.2, 0.8, face_up));
	ALPHA = 1.0;
	ALBEDO = c * mix(1.0, 0.25, min(1.0, burns * 1.2));
	IRRADIANCE = vec4(0.42, 0.31, 0.20, min(1.0, burns * 4.0));                          // in the oven its own light, outside the evening's
}
