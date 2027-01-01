// One step of water that something has touched: rings and bow waves run on from where a boat, a whale or an oar has pushed it. A picture of the water from above that is worked out of the last one.
// r: how high it stands over the big waves (m), g: how high it stood a step ago, b: how much air is in it (foam). It lies in still water's own places, as everything about the waves does.
shader_type canvas_item;
render_mode blend_disabled, unshaded;

uniform sampler2D last : filter_nearest, repeat_disable;
uniform vec2 gone = vec2(0.0);                               // how far the picture has moved on since the last step, in shares of it
uniform vec2 from = vec2(0.0);                               // where its corner lies (x, z)
uniform float wide = 64.0;                                   // metres
uniform float runs = 0.12;                                   // how far a ring gets in one step: (speed * time / dot) squared, under 0.5
uniform float dt = 0.0083;
uniform vec4 now[6];                                         // what touches the water: x, z, and the way it looks (x, z)
uniform vec4 was[6];                                         // the same one step ago
uniform vec4 body[6];                                        // half as long, half as wide, how deep it lies now, and a step ago
uniform int many = 0;

float deep(vec2 p, vec4 w, vec2 size, float d) {
	vec2 q = p - w.xy;
	q = vec2(dot(q, w.zw), dot(q, vec2(-w.w, w.z))) / size;
	float r = dot(q, q);
	return r < 1.0 ? d * sqrt(1.0 - r) : 0.0;
}

void fragment() {
	vec2 e = TEXTURE_PIXEL_SIZE;
	e = vec2(1.0) / vec2(textureSize(last, 0));
	vec2 uv = UV + gone;
	vec4 c = texture(last, uv);
	vec2 edge = min(uv, 1.0 - uv);
	if (min(edge.x, edge.y) < 0.0) {
		c = vec4(0.0);
	}
	vec3 l = texture(last, uv - vec2(e.x, 0.0)).rgb;
	vec3 r = texture(last, uv + vec2(e.x, 0.0)).rgb;
	vec3 u = texture(last, uv - vec2(0.0, e.y)).rgb;
	vec3 d = texture(last, uv + vec2(0.0, e.y)).rgb;
	float round_ = (l.r + r.r + u.r + d.r) * 0.25;
	float go = (c.r - c.g) * exp(-dt * 0.35);
	float h = c.r + go + (round_ - c.r) * 4.0 * runs;
	h = mix(h, round_, 0.012);                                // the very shortest die first, or it looks like a net
	vec2 p = from + UV * wide;
	float pushed = 0.0;
	float in_it = 0.0;
	for (int i = 0; i < many; i++) {
		float a = deep(p, now[i], body[i].xy, body[i].z);
		pushed += a - deep(p, was[i], body[i].xy, body[i].w);
		in_it = max(in_it, a);
	}
	h += pushed * 0.30;
	h *= exp(-dt * 0.10);
	float rim = smoothstep(0.0, 0.10, min(edge.x, edge.y));
	h *= mix(0.90, 1.0, rim);
	float slope = length(vec2(r.r - l.r, d.r - u.r)) / (2.0 * wide * e.x);
	float foam = mix(c.b, (l.b + r.b + u.b + d.b) * 0.25, 0.05) * exp(-dt * (0.42 + 0.5 * (1.0 - c.b)));
	foam = max(foam, smoothstep(0.30, 0.62, slope) * 0.62 * step(0.5, rim));
	foam = max(foam, clamp(abs(pushed) / dt * 1.1 - 0.62, 0.0, 0.50) * step(0.02, in_it));
	COLOR = vec4(clamp(h, -1.5, 1.5), c.r, clamp(foam, 0.0, 1.0) * rim, 1.0);
	if (isnan(h)) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	}
}
