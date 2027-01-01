// The sky, a sheet behind everything: what shows between the crowns. Clouds, stars and the moon are drawn in big dots like the rest.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec3 air = vec3(0.05, 0.09, 0.10);
uniform vec3 air_glow = vec3(0.0);
uniform vec3 sun_to = vec3(0.0, 1.0, 0.0);
uniform vec3 top : source_color = vec3(0.2, 0.3, 0.4);
uniform vec3 cloud : source_color = vec3(0.6);
uniform vec3 disc = vec3(0.0);                               // the light of the sun or the moon itself
uniform float moon = 0.0;                                    // 1: it is the moon
uniform float stars = 0.0;
uniform float turned = 0.0;                                  // how far the sky has gone round, in radians
uniform float drift = 0.0;                                   // and the clouds
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;       // a scan, its spots tear the clouds
uniform sampler2D horizon : filter_nearest, repeat_enable, hint_default_transparent;      // the far land all around, tools/art/village/horizon.py: how far (r), which way it faces (g), lights (b), there (a)
uniform float open = 0.0;                                    // 1: one stands in open land and sees it
uniform vec3 sun_light = vec3(0.0);
uniform float lamp_power = 0.0;
const vec2 BAND = vec2(-0.0698, 0.3142);                     // from where to where it reaches up, in radians: -4 and 18 degrees

const float DOT = 0.0042;                                    // one dot of the sky, in radians

void vertex() {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	POSITION = vec4(VERTEX.xy, -0.99999, 1.0);               // behind all else
#else
	POSITION = vec4(VERTEX.xy, 0.000001, 1.0);
#endif
}

float rnd(vec2 p) {
	return fract(52.9829189 * fract(dot(p + 11.0, vec2(0.06711056, 0.00583715))));
}

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
	vec3 way = normalize(mat3(INV_VIEW_MATRIX) * (v.xyz / v.w - EYE_OFFSET));       // both eyes of a headset see the same sky
	float to_sun = dot(way, sun_to);
	vec3 low = air + air_glow * pow(max(to_sun, 0.0), 5.0);
	float high = smoothstep(0.06, 0.72, way.y);
	vec3 col = mix(low, top, high);
	vec2 dome = way.xz / (max(way.y, 0.0) + 0.30);
	// clouds: two layers of torn spots, light on the side of the sun
	vec2 p = floor(dome * 150.0) / 150.0;
	float a = textureLod(grit, p * 0.10 + vec2(drift, drift * 0.4), 3.6).g;
	float b = textureLod(grit, p * 0.27 + vec2(drift * 1.7, -drift * 0.3), 2.2).g;
	float c = a * 0.72 + b * 0.28;
	float thick = smoothstep(0.205, 0.300, c) * smoothstep(0.02, 0.35, way.y);
	float cover = thick;
	thick = floor(thick * 4.0 + 0.5) * 0.25;
	vec3 lit = cloud * (0.80 + 0.35 * pow(max(to_sun, 0.0), 3.0)) + air_glow * 0.5 * pow(max(to_sun, 0.0), 3.0);
	// stars go round with the hours: one dot each, some in pairs, a few of them bright
	if (stars > 0.01) {
		float s = sin(turned);
		float k = cos(turned);
		vec3 w = vec3(way.x, way.y * 0.80 - way.z * 0.60, way.y * 0.60 + way.z * 0.80);      // round a pole that leans
		w = vec3(w.x * k - w.y * s, w.x * s + w.y * k, w.z);
		vec2 q = w.xy / (abs(w.z) + 0.6) * 46.0;
		vec2 cell = floor(q);
		float mine = rnd(cell);
		vec2 off = fract(q) - vec2(0.25 + 0.5 * rnd(cell + 37.0), 0.25 + 0.5 * rnd(cell + 71.0));
		float size = 0.075 + 0.045 * step(0.93, mine);
		float star = step(max(abs(off.x), abs(off.y)), size) * step(0.52, mine);
		float wink = 0.80 + 0.20 * sin(TIME * (0.7 + 2.0 * mine) + mine * 50.0);
		col += mix(vec3(0.42, 0.52, 0.62), vec3(0.95, 0.88, 0.74), step(0.90, mine)) * star * (0.25 + 0.75 * pow(mine, 6.0)) * wink * stars * smoothstep(0.10, 0.45, way.y) * (1.0 - cover);
	}
	// the sun, or the moon with its dark plains
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), sun_to));
	vec2 d = vec2(dot(way, side), dot(way, cross(sun_to, side)));
	d = (floor(d / DOT) + 0.5) * DOT;
	float r = length(d) / 0.052;
	if (to_sun > 0.0) {
		float round_ = step(r, 1.0);
		float plains = smoothstep(0.24, 0.17, textureLod(grit, d * 3.1 + vec2(0.31, 0.12), 2.0).g);
		vec3 face = disc * mix(1.0, 0.62 * mix(1.0, 0.66, floor(plains * 2.0 + 0.5) * 0.5) * (1.0 - 0.25 * r * r), moon);
		col += disc * (0.16 * exp(-r * 0.75) + 0.05 * exp(-r * 0.22)) * mix(1.0, 0.55, moon);
		col = mix(col, max(col, face), round_);                  // while it is still under the horizon it is no dark ball
	}
	col = mix(col, lit, thick * 0.88);
	// mountains, hills, the sea and the capital: too far away for shapes, so they are painted
	if (open > 0.0) {
		float up = (asin(clamp(way.y, -1.0, 1.0)) - BAND.x) / (BAND.y - BAND.x);
		if (up < 1.0) {
			vec4 land = textureLod(horizon, vec2(atan(way.z, way.x) / TAU, 1.0 - max(up, 0.003)), 0.0);
			vec3 mist = min(low, vec3(1.0));
			float side_ = dot(normalize(vec2(-way.z, way.x)), sun_to.xz) * (land.g * 2.0 - 1.0);      // slopes that look to the sun are lighter
			vec3 slope = mist * mix(0.40, 0.90, land.r) * (1.0 + 0.40 * side_ * (1.0 - 0.7 * land.r)) + sun_light * 0.022 * max(side_, 0.0);
			slope = mix(mist, slope, 0.25 + 0.75 * smoothstep(0.12, 0.30, up));      // its feet stand in the haze
			slope = mix(slope, vec3(1.0, 0.62, 0.30), step(0.5, land.b) * lamp_power * 0.85);
			col = mix(col, slope, step(0.5, land.a) * open);
		}
	}
	ALBEDO = col;
}
