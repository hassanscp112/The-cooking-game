// Everything wet in the washer's house, one drawing. UV2.x: the tile its colour comes from, UV2.y: what it does. 0 the tub: grey water under slow foam,
// 1 still: dye in a vat, water in a pail, 2 boiling, 3 running along UV.x, 4 falling along UV.y. Its light comes with it, like the room's.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "../../look/evening.gdshaderinc"
#include "../../shops/rest.gdshaderinc"
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform vec3 lamp_light = vec3(15.5, 11.0, 6.6);
uniform float lamps = 1.0;
uniform float open = 1.0;
uniform vec3 lanterns[3];                  // where they hang, in the room: they break into glints on the waves
varying vec3 at;
varying vec3 here;
varying vec3 light;
varying flat float kind;
varying flat vec3 colour;

void vertex() {
	here = VERTEX;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	kind = UV2.y;
	float tile = mod(floor(UV2.x + 0.5), 64.0);
	colour = textureLod(tiles, vec3(0.3, 0.3, tile), 6.0).rgb;
	vec2 l = COLOR.rg * COLOR.rg * 4.0;
	light = lamp_light * (l.x * lamps) + day_in(sky_up, sky_down, sun_light) * (l.y * open) + vec3(0.15, 0.135, 0.12);
	light *= rest(light);
}

vec2 hash(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5);
}

/// bubbles that swell and burst: x how near the rim of one, y inside of one
vec2 bubbles(vec2 p, float size, float speed, float full) {
	vec2 c = floor(p / size), o = vec2(0.0);
	for (int i = -1; i < 2; i++) {
		for (int j = -1; j < 2; j++) {
			vec2 k = c + vec2(float(i), float(j));
			vec2 h = hash(k);
			float t = TIME * speed * (0.6 + 0.8 * h.x) + h.y * 7.0;
			vec2 g = hash(k + floor(t) * 7.13);
			if (g.x > full) {
				continue;
			}
			float life = fract(t);
			float r = size * (0.16 + 0.42 * g.y) * sqrt(life) * step(life, 0.93);
			float d = length(p - (k + 0.2 + 0.6 * g) * size);
			o.x = max(o.x, smoothstep(0.013, 0.004, abs(d - r)) * step(0.012, r));
			o.y = max(o.y, step(d, r));
		}
	}
	return o;
}

void fragment() {
	vec2 f = (floor(here.xz * 90.0) + 0.5) / 90.0;
	vec3 look = normalize(at - CAMERA_POSITION_WORLD);
	float grazing = pow(1.0 - clamp(-look.y, 0.0, 1.0), 3.0);
	float n1 = texture(grit, f * 0.45 + vec2(TIME * 0.011, -TIME * 0.017)).g;
	float n2 = texture(grit, f * 0.93 + vec2(-TIME * 0.023, TIME * 0.013) + n1 * 0.15).g;
	vec3 col = colour * 0.55;
	float shine = 0.0;
	if (kind < 0.5) {                                       // the tub
		vec2 s = f + 0.05 * vec2(sin(f.y * 7.0 + TIME * 0.5), cos(f.x * 6.0 - TIME * 0.4));
		float foam = texture(grit, s * 0.62 + vec2(0.0, TIME * 0.02)).g + 0.5 * texture(grit, s * 2.1 - vec2(TIME * 0.03, 0.0)).g;
		vec2 b = bubbles(s, 0.085, 0.45, 0.8);
		col = vec3(0.13, 0.17, 0.16);
		col = mix(col, vec3(0.40, 0.43, 0.41), step(0.37, foam));
		col = mix(col, vec3(0.56, 0.58, 0.55), step(0.45, foam));
		col += b.x * 0.16 - b.y * 0.04;
	} else if (kind < 1.5) {                                // still
		float r = n1 + n2;
		col *= 0.80 + 0.5 * step(0.52, r) + 0.35 * step(0.60, r);
		col += vec3(0.10, 0.11, 0.11) * grazing;
		shine = smoothstep(0.50, 0.58, r);
	} else if (kind < 2.5) {                                // it boils
		vec2 b = bubbles(f, 0.13, 1.15, 0.85), c = bubbles(f + 3.7, 0.060, 1.9, 0.75);
		col = vec3(0.17, 0.19, 0.17) * (0.8 + 0.6 * n1);
		col += vec3(0.30, 0.32, 0.30) * max(b.x, c.x * 0.7) + 0.07 * max(b.y, c.y);
		col = mix(col, vec3(0.44, 0.46, 0.43), step(0.50, n1 * 0.6 + n2 * 0.75));
		shine = 0.5 * b.y;
	} else if (kind < 3.5) {                                // it runs
		vec2 p = floor(UV * 2.0 * 90.0) / 90.0;
		float a = texture(grit, vec2(p.x * 0.30 - TIME * 0.16, p.y * 1.9)).g, b = texture(grit, vec2(p.x * 0.5 - TIME * 0.27, p.y * 2.7 + 0.4)).g;
		col = mix(vec3(0.15, 0.20, 0.19), vec3(0.34, 0.41, 0.39), smoothstep(0.18, 0.34, b));
		float side = texture(grit, vec2(p.x * 0.09 - TIME * 0.05, 0.37)).g * 2.4 - 0.4;                 // what was dyed today goes with it, in threads
		vec3 dye = mix(vec3(0.40, 0.10, 0.07), mix(vec3(0.10, 0.15, 0.36), vec3(0.42, 0.26, 0.07), step(0.55, fract(p.x * 0.11 - TIME * 0.03))), step(0.4, fract(p.x * 0.07 - TIME * 0.021)));
		col = mix(col, dye, 0.65 * step(0.34, a) * smoothstep(0.30, 0.10, abs(p.y * 4.0 - side)) * step(here.y, 0.5));
		col += 0.20 * step(0.42, a + b * 0.5);
		shine = smoothstep(0.40, 0.48, b);
	} else {                                                // it falls
		vec2 p = floor(UV * 2.0 * 90.0) / 90.0;
		float a = texture(grit, vec2(p.x * 2.6 + 0.2, p.y * 0.22 + TIME * 0.62)).g;
		col = mix(vec3(0.20, 0.27, 0.27), vec3(0.52, 0.57, 0.56), step(0.36, a));
		if (a < 0.24) {
			discard;
		}
	}
	col *= light;
	vec3 up = normalize(vec3((n1 - 0.25) * 0.5, 1.0, (n2 - 0.25) * 0.5));
	vec3 back = reflect(look, up);
	for (int i = 0; i < 3; i++) {
		vec3 to = normalize((MODEL_MATRIX * vec4(lanterns[i], 1.0)).xyz - at);
		col += vec3(1.0, 0.70, 0.38) * lamps * 0.6 * step(0.93, dot(to, back)) * shine;
	}
	ALBEDO = keep(col);
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
