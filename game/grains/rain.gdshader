// Grains in the air, a few in a bunch. The whole flight is worked out here: each bunch only knows where, when and how fast it started.
// The columns of its place hold: x how fast it goes, y (when it started, seconds until it lands, a number of its own), z (how long it stays lying, size, 1: powder, a soft veil)
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_back, skip_vertex_transform, blend_mix, depth_draw_never;      // not in the depth picture: single grains would be nothing but ink

uniform float now = 0.0;
varying flat vec3 colour;
varying flat float soft;

void vertex() {
	vec3 from = MODEL_MATRIX[3].xyz;
	vec3 v = MODEL_MATRIX[0].xyz;
	vec3 k = MODEL_MATRIX[1].xyz;
	vec3 z = MODEL_MATRIX[2].xyz;
	float t = now - k.x;
	float fly = min(t, k.y);
	vec3 p = from + v * fly + vec3(0.0, -4.9 * fly * fly, 0.0);
	float s = z.y * step(0.0, t);
	float after = t - k.y;
	float lie = 0.0;
	if (after > 0.0) {
		float hop = 0.16 + 0.10 * k.z;                           // some jump once more
		float jump = step(fract(k.z * 7.7), 0.45);
		float h = min(after, hop);
		vec2 way = vec2(cos(k.z * 40.0), sin(k.z * 40.0)) * 0.16;
		p.xz += way * h * jump;
		p.y += jump * max(0.0, 4.9 * h * (hop - h));
		lie = step(hop * jump, after);
		s *= 1.0 - smoothstep(max(z.x, hop * jump), max(z.x, hop * jump) + 0.12, after);
	}
	float a = k.z * 90.0 + fly * mix(-14.0, 14.0, fract(k.z * 3.7));
	float b = k.z * 50.0 + fly * 9.0;
	mat3 m = mat3(vec3(cos(a), 0.0, sin(a)), vec3(0.0, 1.0, 0.0), vec3(-sin(a), 0.0, cos(a))) * mat3(vec3(cos(b), sin(b), 0.0), vec3(-sin(b), cos(b), 0.0), vec3(0.0, 0.0, 1.0));
	soft = z.z;
	vec3 q = m * VERTEX * s * mix(1.0, 0.6 + 2.2 * t, soft) * mix(vec3(1.0), vec3(1.6, 1.0, 1.6), lie);
	q.y = mix(q.y, max(q.y * 0.15, 0.0), lie);                  // on the table they lie flat
	VERTEX = (VIEW_MATRIX * vec4(p + q, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(m * NORMAL, 0.0)).xyz);
	colour = COLOR.rgb * (1.08 + 0.30 * fract(k.z * 13.0));
}

void fragment() {
	ALBEDO = colour;
	ALPHA = mix(1.0, 0.20, soft);
}
