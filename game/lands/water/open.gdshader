// The sheet of the open sea. It lies round the eye, fine near it and coarser further out, and every corner of it rides on the waves. Drawn like land: its crests stand before each other and get ink.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

#include "sheet.gdshaderinc"
uniform float half_ = 48.0;                                    // so many cells from the middle of a ring to its edge
uniform float finest = 0.5;                                   // how wide the smallest are
varying vec3 at;
varying vec2 still;                                           // which bit of water this is

void vertex() {
	vec3 lies = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	still = lies.xz;
	vec2 to = abs(still - (CAMERA_POSITION_WORLD.xz - land_at.xz));
	float d = max(max(to.x, to.y), half_ * finest * 0.5);
	float least = 4.4 * d / half_;                              // a wave needs some four cells, or it is not drawn as a shape there but only as light
	vec3 c = carried(still + UV2, least);
	if (dot(UV2, UV2) > 0.0) {                                 // on the seam to a coarser ring a corner lies in the middle between its neighbours, or there would be a gap
		c = (c + carried(still - UV2, least)) * 0.5;
	}
	c.y += stirred(still).x;
	at = pushed(lies + c);
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	if (inside(at)) {
		discard;
	}
	vec3 eye = CAMERA_POSITION_WORLD - land_at;
	ALBEDO = through_air(open_water(still, at, eye).rgb, at, eye);
}
