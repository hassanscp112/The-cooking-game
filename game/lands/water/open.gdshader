// The sheet of the open sea. It lies round the eye, fine near it and coarser further out, and every corner of it rides on the waves. Drawn like land: its crests stand before each other and get ink.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
stencil_mode write, 1;                                         // what lies under it is drawn on top of it later, and only there (below.gdshader)

#include "sheet.gdshaderinc"
uniform float half_ = 48.0;                                    // so many cells from the middle of a ring to its edge
uniform float finest = 0.5;                                   // how wide the smallest are
uniform float curls = 0.60;                                   // how far a crest runs ahead before it falls
varying vec3 at;
varying vec2 still;                                           // which bit of water this is

/// the wave, and where its crest is squeezed too much it runs ahead of its foot and falls over
vec3 falling(vec2 p, float least, float d) {
	vec3 c = carried(p, least);
	float near = smoothstep(150.0, 60.0, d);
	if (near > 0.0 && c.y > 0.0) {
		float over = smoothstep(0.50, 1.50, squeezed(p, 0.0, max(least, 11.0)) / breaks_at * (1.0 + 0.24 * smoothstep(11.0, 23.0, wind))) * near;
		c.xz += wind_to * over * min(c.y, 5.0) * curls;
		c.y -= over * over * min(c.y, 5.0) * curls * 0.25;
	}
	return c;
}

void vertex() {
	vec3 lies = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	still = lies.xz;
	vec2 to = abs(still - (CAMERA_POSITION_WORLD.xz - land_at.xz));
	float d = max(max(to.x, to.y), half_ * finest * 0.5);
	float least = 4.4 * d / half_;                              // a wave needs some four cells, or it is not drawn as a shape there but only as light
	vec3 c = falling(still + UV2, least, d);
	if (dot(UV2, UV2) > 0.0) {                                 // on the seam to a coarser ring a corner lies in the middle between its neighbours, or there would be a gap
		c = (c + falling(still - UV2, least, d)) * 0.5;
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
