// The white of an egg once it has set, from both sides. What is still like glass is left out here, see egg_film.gdshader
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
#include "res://pan/egg.gdshaderinc"
#include "res://cooking/browning.gdshaderinc"
#include "res://liquid/wet.gdshaderinc"
uniform float under_brown = 0.0;
uniform float top_brown = 0.0;
uniform float hot = 0.0;                 // it fries: its bubbles breathe, and small ones come and go along its edge
uniform float wet = 0.0;
uniform float gone = 0.0;                // how much of it has been eaten, from one side
uniform vec3 below : source_color = vec3(0.20, 0.14, 0.09);        // what one sees through its thin parts: iron, or the sauce it lies in
uniform vec3 tone : source_color = vec3(0.93, 0.82, 0.60);        // flour and whatever else is in it, see batter.gd
uniform float plain = 0.0;
uniform vec3 warmth = vec3(0.56, 0.43, 0.30);
varying vec2 p;
varying float set_;
varying float is_top;
varying vec3 at;

void vertex() {
	is_top = UV2.x;
	vec4 r = egg_ray(UV.y);
	VERTEX = UV2.x > 0.5 ? egg_top(UV.x, UV.y) : egg_under(UV.x, UV.y);
	NORMAL = vec3(0.0, UV2.x > 0.5 ? 1.0 : -1.0, 0.0);
	p = VERTEX.xz;
	set_ = r.y;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 r = egg_ray(atan(p.y, p.x) / TAU + 1.0);
	float q = length(p) / max(r.x, 0.001);
	float done = egg_set(q, r, p) + beaten * 0.35;
	if (done < 0.5) {
		discard;
	}
	if (gone > 0.0 && p.x + 0.006 * sin(p.y * 260.0) + 0.004 * sin(p.y * 610.0) > mix(0.075, -0.075, gone)) {
		discard;
	}
	float body = egg_body(q, p);
	float fine = egg_noise(p * 620.0 + own * 5.0);
	float patch_ = egg_noise(p * 64.0 + own * 29.0) * 0.6 + egg_noise(p * 150.0 + 9.0) * 0.4;
	// lace: outside the thick part it is a net of burst bubbles
	float net = egg_noise(p * 360.0 + own * 3.0) * 0.6 + fine * 0.4;
	float lace = (1.0 - body) * smoothstep(0.10, 0.45, r.w) * (1.0 - calm) * (1.0 - beaten);
	if (lace * smoothstep(0.55, 0.80, net) > 0.55 && q < 0.975) {
		discard;
	}
	float h = is_top > 0.5 ? egg_high(p, q, r, 0.0, 1.0) : 0.004;
	vec4 w = egg_white_at(p, q, h, done, below);
	vec3 gold = mix(vec3(0.78, 0.55, 0.19), vec3(0.90, 0.71, 0.35), patch_) * (0.90 + 0.14 * egg_noise(p * 300.0));
	gold = mix(gold, tone * (0.80 + 0.12 * patch_ + 0.05 * fine), plain);
	vec3 c = mix(w.rgb, gold, egg_mixed(p));
	float b;
	if (is_top > 0.5) {
		float out_ = smoothstep(0.80, 1.02, q + (patch_ - 0.5) * 0.26 + (net - 0.5) * 0.12);           // gold where it gets thin, brown at the very edge
		b = max(r.w * (0.62 * out_ + 0.26 * (1.0 - body) + 0.24 * (1.0 - body) * smoothstep(0.35, 0.7, net)), top_brown * (0.30 + 1.0 * patch_));
		b *= 1.0 - 0.75 * calm;
	} else {                                                 // below it is brown where it touched the iron, and pale where bubbles held it up
		float held = smoothstep(0.50, 0.72, egg_noise(p * 118.0 + own * 13.0)) * 0.7 + smoothstep(0.62, 0.78, net) * 0.3;
		b = under_brown * (0.55 + 0.75 * patch_ - 0.55 * held) * (0.80 + 0.35 * q);
		b = max(b, r.w * smoothstep(0.80, 1.0, q + (patch_ - 0.5) * 0.3) * 1.05 * (1.0 - 0.75 * calm));
	}
	c = browned(c, max(b, 0.0), 0.35 + 0.30 * fine);
	// an omelette sets in folds and has small holes where steam came through
	float fold = egg_noise(p * vec2(120.0, 74.0) + egg_noise(p * 55.0) * 4.0);
	c *= 1.0 - beaten * is_top * (0.20 * (1.0 - plain) * smoothstep(0.55, 0.30, fold) + 0.24 * step(0.88 - 0.05 * plain, egg_noise(p * mix(240.0, 300.0, plain) + 17.0)));
	// sauce has come over its edge, and lies in the hollows there
	float over_ = q + (patch_ - 0.5) * 0.50 - (egg_lumps(p) - 0.5) * 0.34 + (net - 0.5) * 0.10;
	float stain = calm * is_top * smoothstep(0.90, 0.95, over_);
	c = mix(c, c * mix(vec3(1.0), below, 0.55), calm * is_top * smoothstep(0.74, 0.95, over_) * 0.7);
	c = mix(c, below * mix(vec3(0.62, 0.40, 0.20), vec3(0.98, 0.78, 0.42), net), stain);
	// small bubbles along the edge
	float t = floor(TIME * 9.0);
	vec2 cell = floor(p * 330.0);
	float pop = step(0.93, fract(sin(dot(cell, vec2(41.3, 17.7)) + t * 3.1) * 9173.3)) * hot * smoothstep(0.72, 0.95, q) * is_top * (1.0 - calm);
	c += vec3(0.16, 0.13, 0.08) * pop;
	vec3 n = egg_slope(p, is_top, hot);
	vec3 up = normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz);
	vec4 m = mirror(up, normalize(CAMERA_POSITION_WORLD - at), 1.0);
	float shine = (1.0 - 0.7 * smoothstep(0.1, 0.5, b)) * (1.0 - 0.5 * beaten);
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	c *= mix(vec3(0.72), vec3(0.94, 0.84, 0.76), calm) + mix(vec3(0.30), vec3(0.08, 0.18, 0.26), calm) * smoothstep(0.30, 0.96, up.y);           // the flanks of its lumps and bubbles lie in their own shade
	ALBEDO = c;
	EMISSION = vec3(1.0, 0.90, 0.74) * (m.x * 0.12 + pow(m.y, 6.0) * 0.20 + m.y * m.y * 0.03) * shine;
	SPECULAR = 0.45 * shine + 0.2 * wet;
	ROUGHNESS = mix(0.34, 0.26, wet);
	IRRADIANCE = vec4(warmth * (0.72 + 0.28 * clamp(up.y, 0.0, 1.0)), 1.0);
}
