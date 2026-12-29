// Cloth that hangs in the open: thin, so what falls on its other side shines through a little, and in the rain it gets wet and dark.
// UV: u in strips from its end (each as wide as the loom, a seam between two of them), v just as long. UV2.x: metres to the hem, UV2.y: how weathered.
// The corner colour says how dark a spot is (r), how freely it moves in the wind (g), what it is (b: 0 thin cloth, 0.3 many layers of it, 1 rope), and what the fire sees (a). See journey/linen.gd
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

#include "evening.gdshaderinc"
uniform sampler2D cloth : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D edge : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;       // above the hem, below the rope
uniform vec3 tint = vec3(0.66);
uniform float strip = 0.757;             // metres
uniform float ends = 6.0;                // so many strips: there, and at 0, it has a hem too
uniform float wet = 0.0;
const float HEM = 0.045;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float blows = sin(TIME * 1.7 + at.x * 1.9 + at.y * 2.0) + 0.6 * sin(TIME * 2.9 + at.x * 4.3 - at.z * 2.0);
	at += (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz * blows * 0.007 * COLOR.g * (1.0 - 0.6 * wet);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec3 face = mat3(INV_VIEW_MATRIX) * normalize(NORMAL);
	vec3 col;
	float thin = 1.0 - step(0.2, COLOR.b);                   // how much shines through
	if (COLOR.b > 0.5) {
		col = textureGrad(edge, vec2(UV.x, 0.5 + 0.48 * fract(UV.y)), dFdx(UV), dFdy(UV) * 0.5).rgb;
		thin = 0.0;
	} else {
		float side = min(UV.x, ends - UV.x) * strip;
		float off = min(side, UV2.x);
		if (off < HEM) {
			vec2 q = vec2(side < UV2.x ? UV.y : UV.x, 0.5 * clamp(off / HEM, 0.03, 0.97));
			col = textureGrad(edge, q, dFdx(UV), dFdy(UV)).rgb;
			thin *= 0.45;
		} else {
			col = texture(cloth, UV).rgb;
		}
		col *= mix(vec3(1.0), vec3(0.66, 0.58, 0.48), UV2.y);
	}
	col *= tint * mix(1.0, 0.56, wet);
	ALBEDO = col * COLOR.r;
	vec3 left = past_people(at);
	vec3 through = col * vec3(1.0, 0.84, 0.60) * thin * mix(0.34, 0.45, wet);
	vec3 lit = col * (COLOR.r * left.x * from_sky(face) + mix(0.35, 1.0, COLOR.r) * left.y * from_sun(at, face) + mix(0.45, 1.0, COLOR.r) * left.z * from_fire(at, face, COLOR.a, 0.0));
	lit += through * (0.55 * from_sky(-face) + left.y * from_sun(at, -face) + 0.8 * from_fire(at, -face, COLOR.a, 0.0));
	EMISSION = lit / (1.0 + 0.9 * max(dot(lit, vec3(0.3, 0.59, 0.11)) - 0.22, 0.0));      // pale cloth right by the fire would outshine everything
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
