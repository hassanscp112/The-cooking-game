// Torn cheese as it was strewn, before it runs: each shred sinks into the molten cheese at its place.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

#include "pizza.gdshaderinc"
uniform float round_ = 0.15;
uniform float sag = 0.0;
uniform vec3 held_at = vec3(0.0);
uniform bool loose = false;             // still in the hand, in the bowl or in the air
varying vec3 at;
varying float own;
varying float gone;

void vertex() {
	own = INSTANCE_CUSTOM.a;
	gone = 0.0;
	if (!loose) {
		vec2 spot = (INSTANCE_CUSTOM.xy - 0.5) * 0.42;
		vec4 s = baked_at(vec2(atan(spot.y, spot.x) / TAU, length(spot) / round_));
		float soft = smoothstep(0.05 + 0.15 * own, 0.45 + 0.15 * own, s.g);
		gone = soft;
		// down to the dough and flat; the way down in its own space
		vec3 down = inverse(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0);
		VERTEX *= mix(1.0, 0.86, soft);
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		VERTEX += down * (INSTANCE_CUSTOM.z * 0.0 + stands(INSTANCE_CUSTOM.xy, s.g) * 0.001 * 0.6 - 0.004 * soft);
	}
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (gone > 0.985) {
		discard;
	}
	vec3 c = mix(vec3(0.84, 0.74, 0.55), vec3(0.87, 0.80, 0.64), own) * (0.92 + 0.16 * texture(grain, UV + own).a);
	c = mix(c, vec3(0.88, 0.68, 0.38), gone);
	vec3 face = mat3(INV_VIEW_MATRIX) * NORMAL;
	EMISSION = c * oven_light(at, face, TIME);
	ALBEDO = c * mix(1.0, 0.25, min(1.0, burns * 1.2));
	IRRADIANCE = vec4(0.42, 0.31, 0.20, 1.0);
}
