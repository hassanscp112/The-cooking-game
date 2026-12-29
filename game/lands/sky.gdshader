// The sky over open land: a sheet behind everything. Its clouds are a picture of real round shapes (tools/art/lands/clouds.py) that the hour lights from
// where the sun stands; behind the last mountains of the land there are three more rows of them, painted.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec3 air = vec3(0.6);
uniform vec3 air_glow = vec3(0.0);
uniform vec3 sun_to = vec3(0.0, 1.0, 0.0);
uniform vec3 top = vec3(0.3);
uniform vec3 cloud = vec3(0.8);                              // a cloud's lit side
uniform vec3 under = vec3(0.5);                              // and its belly
uniform vec3 disc = vec3(0.0);
uniform float moon = 0.0;
uniform float stars = 0.0;
uniform float turned = 0.0;
uniform float drift = 0.0;
uniform float hidden = 0.0;                                  // how much of it all falling snow or blown dust hides
uniform float climbs = 0.62;                                 // how fast the haze over the edge of the world thins out
uniform vec4 lights = vec4(0.0);                             // northern lights: how strong they are, and from which direction (x, z)
uniform sampler2D puffs : filter_nearest, repeat_enable, hint_default_transparent;      // which way a cloud faces (r: sideways, g: up), how deep one looks into it (b), how much of it there is (a)
uniform sampler2D puffs_next : filter_nearest, repeat_enable, hint_default_transparent;      // the clouds of the land one is coming to
uniform float next_much = 0.0;
uniform sampler2D horizon : filter_nearest, repeat_enable, hint_default_transparent;      // how far a mountain is (r), which way it faces (g), its snow (b), there (a)
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform vec3 far_rock = vec3(0.3);
uniform vec3 far_snow = vec3(0.8);
uniform vec3 sun_light = vec3(1.0);
const vec2 BAND = vec2(-0.03, 0.21);
const float DOT = 0.0042;

void vertex() {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	POSITION = vec4(VERTEX.xy, -0.99999, 1.0);
#else
	POSITION = vec4(VERTEX.xy, 0.000001, 1.0);
#endif
}

float rnd(vec2 p) {
	return fract(52.9829189 * fract(dot(p + 11.0, vec2(0.06711056, 0.00583715))));
}

/// what `rnd` gives runs in even slants from cell to cell: good for grain, but stars set by it stand in rows
float cast(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
	vec3 way = normalize(mat3(INV_VIEW_MATRIX) * (v.xyz / v.w - EYE_OFFSET));
	float to_sun = dot(way, sun_to);
	vec3 low = air + air_glow * pow(max(to_sun, 0.0), 4.0);
	float up = asin(clamp(way.y, -1.0, 1.0));
	vec3 col = mix(low, top, pow(clamp(way.y / climbs, 0.0, 1.0), 0.55) * smoothstep(-0.02, 0.10, way.y));
	float around = atan(way.z, way.x) / TAU;
	vec4 c = textureLod(puffs, vec2(around + drift, 1.0 - clamp(up / 1.5708, 0.002, 0.998)), 0.0);
	if (next_much > 0.0) {                                     // heap by heap and not see-through: a ragged edge wanders over the sky, thin clouds go first
		vec4 d = textureLod(puffs_next, vec2(around + drift, 1.0 - clamp(up / 1.5708, 0.002, 0.998)), 0.0);
		vec2 on = vec2((around + drift) * 7.0, up * 1.6);
		float rag = smoothstep(0.195, 0.255, textureLod(grit, on * 0.5, 5.0).g * 0.55 + textureLod(grit, on * 1.7, 4.0).g * 0.37 + textureLod(grit, on * 5.0, 3.0).g * 0.08);
		rag = mix(0.06, 0.94, rag);
		c.a *= step(next_much, rag * 0.75 + c.a * 0.25);
		d.a *= step(rag, next_much);
		c = d.a > c.a ? d : c;
	}
	c.a *= smoothstep(-0.01, 0.06, way.y);
	if (stars > 0.01) {
		float s = sin(turned);
		float k = cos(turned);
		vec3 w = vec3(way.x, way.y * 0.80 - way.z * 0.60, way.y * 0.60 + way.z * 0.80);
		w = vec3(w.x * k - w.y * s, w.x * s + w.y * k, w.z);
		float band = exp(-pow(dot(w, vec3(0.55, 0.62, 0.56)) * 3.6, 2.0));      // more of them along one wide belt
		vec3 glow = textureLod(grit, w.xy * 0.8 + w.z * 0.3, 4.0).rgb;
		col += vec3(0.10, 0.115, 0.15) * band * (0.35 + 1.6 * glow.g) * stars * smoothstep(0.02, 0.35, way.y);
		for (int i = 0; i < 2; i++) {
			vec2 q = w.xy / (abs(w.z) + 0.6) * (i == 0 ? 46.0 : 90.0);
			vec2 cell = floor(q);
			float mine = cast(cell + float(i) * 13.0 + 200.0);
			vec2 off = fract(q) - vec2(0.06 + 0.74 * cast(cell + 337.0), 0.06 + 0.74 * cast(cell + 571.0));
			vec2 jx = dFdx(q);                                      // measured in whole dots of the picture, so that a star is a small block and never five dots round a middle
			vec2 jy = dFdy(q);
			float det = jx.x * jy.y - jx.y * jy.x;
			vec2 dots = vec2(off.x * jy.y - off.y * jy.x, jx.x * off.y - jx.y * off.x) / (abs(det) < 1e-12 ? 1e-12 : det);
			float one = max(1.0, floor(0.0035 / max(length(dFdx(way)), 1e-6) + 0.5)) * (i == 0 ? 1.0 : 0.5);
			vec2 most = max(vec2(1.0), floor(one * vec2(1.0 + step(0.86, fract(mine * 57.0)), 1.0 + step(0.93, mine)))) - 0.5;
			float star = step(-0.5, dots.x) * step(-0.5, dots.y) * step(dots.x, most.x - 1e-4) * step(dots.y, most.y - 1e-4) * step(i == 0 ? 0.52 : 0.84 - 0.42 * band, mine);
			float wink = 0.80 + 0.20 * sin(TIME * (0.7 + 2.0 * mine) + mine * 50.0);
			col += mix(vec3(0.42, 0.52, 0.62), vec3(0.95, 0.88, 0.74), step(0.90, mine)) * star * (i == 0 ? 0.25 + 0.75 * pow(mine, 6.0) : 0.20) * wink * stars * smoothstep(0.03, 0.30, way.y) * (1.0 - c.a);
		}
	}
	if (lights.x > 0.0) {                                    // curtains that hang and slowly fold: cold air and nothing else
		vec2 d = lights.yz;
		float across = dot(way.xz, vec2(-d.y, d.x)) / (way.y + 0.25);
		float away = dot(way.xz, d) / (way.y + 0.25);
		for (int i = 0; i < 3; i++) {
			float n = float(i);
			float fold = 0.42 * sin(across * 1.3 + TIME * 0.05 + n * 2.1) + 0.16 * sin(across * 3.7 - TIME * 0.09 + n) + 0.05 * sin(across * 11.0 + TIME * 0.2);
			float from = 1.05 + n * 0.55 + fold;
			float h = from - away;                           // over the lower edge of the curtain
			float ray = 0.55 + 0.45 * textureLod(grit, vec2(across * 0.35 + n * 0.3 + TIME * 0.004, 0.2 + TIME * 0.002), 2.0).g * 2.0;
			float s = smoothstep(-0.03, 0.05, h) * exp(-max(h, 0.0) * 2.6) * step(0.0, dot(way.xz, d));
			col += (mix(vec3(0.10, 0.42, 0.27), vec3(0.20, 0.14, 0.36), smoothstep(0.1, 0.9, h)) * s * ray) * lights.x * (0.8 - 0.2 * n) * smoothstep(0.0, 0.12, way.y);
		}
	}
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), sun_to));
	vec2 d = vec2(dot(way, side), dot(way, cross(sun_to, side)));
	d = (floor(d / DOT) + 0.5) * DOT;
	float r = length(d) / 0.046;
	if (to_sun > 0.0) {
		float plains = smoothstep(0.24, 0.17, textureLod(grit, d * 3.1 + vec2(0.31, 0.12), 2.0).g);
		vec3 face = disc * mix(1.0, 0.62 * mix(1.0, 0.66, floor(plains * 2.0 + 0.5) * 0.5) * (1.0 - 0.25 * r * r), moon);
		col += disc * (0.16 * exp(-r * 0.75) + 0.05 * exp(-r * 0.22)) * mix(1.0, 0.55, moon);
		col = mix(col, max(col, face), step(r, 1.0));
	}
	// clouds: light on the side of the sun, dark where they are deep, and a bright seam before it
	if (c.a > 0.01) {
		vec3 right = normalize(vec3(-way.z, 0.0, way.x));
		vec3 over = normalize(cross(way, right));
		over *= sign(over.y + 1e-4);
		vec2 f = c.rg * 2.0 - 1.0;
		vec3 face = normalize(right * f.x + over * f.y - way * sqrt(max(1.0 - dot(f, f), 0.02)));
		float lit = clamp(dot(face, sun_to) * 0.62 + 0.42, 0.0, 1.0);
		float thin = 1.0 - c.b;
		vec3 puff = mix(under, cloud, floor(lit * mix(0.55, 1.0, thin) * 7.0 + 0.5) / 7.0);
		puff += air_glow * pow(max(to_sun, 0.0), 6.0) * thin * 1.6 + disc * pow(max(to_sun, 0.0), 24.0) * thin * 0.5;
		puff = mix(puff, low, exp(-max(way.y, 0.0) * 9.0) * 0.8);
		col = mix(col, puff, c.a);
	}
	float high = (up - BAND.x) / (BAND.y - BAND.x);
	if (high < 1.0) {
		vec4 land = textureLod(horizon, vec2(around, 1.0 - max(high, 0.004)), 0.0);
		if (land.a > 0.5) {
			float lean = land.g * 2.0 - 1.0;
			vec3 face = normalize(vec3(-way.z * lean - way.x * 0.6, 0.45, way.x * lean - way.z * 0.6));
			vec3 stone = mix(far_rock, far_snow, step(0.5, land.b)) * (sun_light * max(dot(face, sun_to), 0.0) * 0.8 + mix(top, air, 0.5) * 0.75);
			col = mix(stone, low, clamp(0.55 + 0.42 * land.r + 0.3 * exp(-max(high, 0.0) * 9.0), 0.0, 1.0));
		} else if (way.y < 0.0) {
			col = low;
		}
	}
	ALBEDO = mix(col, low, hidden);
}
