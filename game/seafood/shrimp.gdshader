// A shrimp, whole or cut. Raw it is grey and glassy, done it is milky with orange stripes, and the more it is done the more it curls:
// a loose C is juicy, a tight O is rubber. Its two pictures lie beside each other: raw, then done. See shrimp.gd
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
#include "res://cooking/browning.gdshaderinc"

uniform sampler2D paint : source_color, filter_nearest, repeat_disable;
uniform vec3 middle = vec3(0.0);        // this piece's own zero point in the whole shrimp
uniform float cooked = 0.0;             // 0 raw .. 1 done
uniform float over = 0.0;               // .. 1 cooked far too long
uniform float big = 1.0;                // so many times larger than a shrimp
uniform float curl = 0.0;               // radians a metre it is bent, belly in
uniform bool seared = false;
uniform mat3 sides = mat3(1.0);
uniform vec3 brown_to = vec3(0.0);
uniform vec3 brown_from = vec3(0.0);
uniform float wet = 0.0;
uniform vec3 warmth = vec3(0.40, 0.205, 0.085);
uniform vec4 blade = vec4(0.0);
uniform vec4 edge = vec4(0.0);
uniform float gape = 0.0;
uniform float gape_most = 0.004;
uniform float lit = 0.0;
uniform vec4 mark = vec4(0.0);

varying vec3 place;                     // in the straight shrimp
varying vec3 way;

// the spine runs along Z, the belly is below: it closes round a middle that lies under it
void bend(inout vec3 p, inout vec3 n) {
	if (curl < 0.4) {
		return;
	}
	float a = p.z * curl;
	float r = 1.0 / curl;
	float inner = max(r + p.y, r * 0.18);
	p = vec3(p.x, inner * cos(a) - r, inner * sin(a));
	n = vec3(n.x, n.y * cos(a) - n.z * sin(a), n.y * sin(a) + n.z * cos(a));
}

void vertex() {
	place = VERTEX + middle;
	way = NORMAL;
	vec3 p = place;
	p.x *= 1.0 + 0.10 * cooked;
	p.z *= 1.0 - 0.10 * cooked - 0.10 * over;
	vec3 m = middle;
	vec3 none = NORMAL;
	bend(p, NORMAL);
	bend(m, none);
	VERTEX = p - m;
	if (gape != 0.0) {
		VERTEX += blade.xyz * min(max(dot(place, edge.xyz) - edge.w, 0.0) * gape, gape_most);
	}
}

void fragment() {
	vec3 raw;
	vec3 done;
	float shine = 0.9 * (1.0 - cooked) + 0.45 * cooked * (1.0 - over);
	float t = smoothstep(0.05, 0.85, cooked);
	if (UV.x < -0.5) {                                          // the meat inside
		float d = length(place.xy) / (0.011 * big);
		raw = mix(vec3(0.30, 0.31, 0.29), vec3(0.42, 0.42, 0.38), smoothstep(0.2, 1.0, d));
		done = mix(vec3(0.86, 0.78, 0.70), vec3(0.84, 0.50, 0.32), smoothstep(0.72, 1.0, d));
	} else {
		raw = texture(paint, UV).rgb;
		done = texture(paint, UV + vec2(0.5, 0.0)).rgb;
	}
	vec3 milky = mix(raw, vec3(0.70, 0.62, 0.55), 0.6);             // on the way it turns milky from outside in
	vec3 c = mix(mix(raw, milky, smoothstep(0.0, 0.5, t)), done, smoothstep(0.35, 1.0, t));
	c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))) * vec3(0.95, 0.80, 0.66), over * 0.45);
	if (seared) {
		vec3 q = normalize(way) * sides;
		vec3 much = q * q;
		float b = dot(much, mix(brown_from, brown_to, step(vec3(0.0), q)));
		vec3 spot = floor(place * 330.0);
		float grain = fract(sin(dot(spot, vec3(12.99, 78.23, 37.72))) * 43758.55) * 0.6 + dot(c, vec3(0.3, 0.5, 0.2)) * 0.4;
		c = browned(c, b * 0.92, grain);
		shine = max(shine * (1.0 - smoothstep(0.1, 0.6, b)), glaze(b, wet) * 0.7);
	}
	if (dot(mark.xyz, mark.xyz) > 0.1) {
		float off = dot(place, mark.xyz) - mark.w;
		c = mix(c, vec3(1.0, 0.90, 0.68), (1.0 - smoothstep(0.75, 1.35, abs(off) / max(fwidth(off), 0.0002))) * 0.8);
	}
	EMISSION = (c * vec3(1.0, 0.88, 0.70) + 0.03) * 0.34 * lit + c * vec3(0.24, 0.27, 0.29) * (1.0 - t);      // raw it is glassy: light goes through it, and it stays pale in brown light
	ALBEDO = c * (1.0 - 0.18 * wet);
	SPECULAR = 0.5 * shine;
	ROUGHNESS = 0.36;
	IRRADIANCE = vec4(warmth, 1.0);
}
