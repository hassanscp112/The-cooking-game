// All the wood that lies in one fire, drawn at once. UV2.x says which piece a corner belongs to.
// It burns from the end that lies in the middle: black and cracked, glowing in the cracks, thinner and thinner, grey on top.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

uniform sampler2D paint : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform vec4 foot[12];                       // xyz: the outer end, w: how thick
uniform vec4 head[12];                       // xyz: the end in the middle
uniform vec4 state[12];                      // x how much has burnt, y how well it burns, z 1 = fallen apart
varying vec3 face;
varying float along;
varying float gone;
varying float lit;
varying vec2 skin;

void vertex() {
	int i = int(UV2.x + 0.5);
	vec3 a = foot[i].xyz;
	vec3 d = head[i].xyz - a;
	float t = dot(VERTEX - a, d) / max(dot(d, d), 0.0001);
	vec3 on = a + d * t;
	float burnt = state[i].x;
	gone = clamp(burnt * 1.9 - (1.0 - t) * 1.05, 0.0, 1.0);          // the inner end first
	float thin = 1.0 - 0.58 * smoothstep(0.15, 1.0, gone) * smoothstep(0.05, 0.9, burnt);
	vec3 p = on + (VERTEX - on) * thin;
	p.y -= 0.05 * smoothstep(0.3, 1.0, burnt) * t;                   // and it sinks into the embers
	VERTEX = mix(p, vec3(mix(a, head[i].xyz, 0.7).x, -0.05, mix(a, head[i].xyz, 0.7).z), state[i].z);
	along = t;
	lit = state[i].y;
	face = NORMAL;
	skin = vec2(UV2.y, t * length(d));
}

void fragment() {
	vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	flat_n = dot(flat_n, NORMAL) < 0.0 ? -flat_n : flat_n;
	NORMAL = COLOR.g > 0.5 ? flat_n : normalize(NORMAL);
	vec3 wood = texture(paint, UV).rgb * COLOR.r;
	float r = texture(grit, skin * vec2(3.1, 5.3)).g;
	float black = smoothstep(0.02, 0.22, gone + (r - 0.4) * 0.35);
	// charred wood breaks into little blocks
	vec2 q = skin * vec2(46.0, 34.0);
	q.x += 0.5 * mod(floor(q.y), 2.0) + (r - 0.4) * 1.3;
	q.y += (r - 0.4) * 1.1;
	vec2 e = abs(fract(q) - 0.5);
	float crack = smoothstep(0.36, 0.47, max(e.x, e.y));
	float beat = 0.75 + 0.25 * sin(TIME * 2.3 + floor(q.x) * 1.7 + floor(q.y) * 2.9);
	float up = clamp(normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y, 0.0, 1.0);
	float ash = smoothstep(0.45, 1.0, gone) * up * smoothstep(0.30, 0.62, r + 0.12);
	vec3 coal = mix(vec3(0.030, 0.026, 0.024), vec3(0.34, 0.32, 0.30), ash * 0.8);
	coal *= 1.0 - 0.6 * crack;
	float edge = smoothstep(0.02, 0.16, gone) * (1.0 - smoothstep(0.20, 0.55, gone));      // where it is just catching
	float hot = lit * beat * black * (crack * (0.35 + 0.65 * smoothstep(0.1, 0.7, gone)) + edge * 0.35 + (1.0 - up) * 0.30 * smoothstep(0.3, 0.8, gone)) * (1.0 - 0.7 * ash);
	ALBEDO = mix(wood * mix(1.0, 0.42, smoothstep(0.0, 0.10, gone)), coal, black);
	vec3 glow = mix(vec3(0.46, 0.05, 0.012), vec3(0.95, 0.27, 0.03), step(0.42, hot));
	glow = mix(glow, vec3(1.0, 0.62, 0.16), step(0.74, hot));
	EMISSION = glow * step(0.20, hot);
}
