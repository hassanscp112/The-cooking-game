// Grains in the air, ten in a bunch and each flies its own way. The whole flight is worked out here: a bunch only knows where, when and how fast it started.
// The columns of its place hold: x how fast it goes, y (when it started, seconds until it lands, a number of its own),
// z (how long it stays lying, less than 0: it falls into something wet and sinks so many metres; size; 1: powder, a soft veil, less than 0: so sticky)
shader_type spatial;
render_mode specular_disabled, cull_back, skip_vertex_transform, blend_mix, depth_draw_never, shadows_disabled;      // not in the depth picture: single grains would be nothing but ink

uniform float now = 0.0;
varying flat vec3 colour;
varying flat float soft;
varying vec3 at;
varying vec3 n_;

void vertex() {
	vec3 from = MODEL_MATRIX[3].xyz;
	vec3 v = MODEL_MATRIX[0].xyz;
	vec3 k = MODEL_MATRIX[1].xyz;
	vec3 z = MODEL_MATRIX[2].xyz;
	soft = max(z.z, 0.0);
	float alone = (1.0 - soft) * (1.0 + 0.85 * min(z.z, 0.0));      // cooked ones stick together
	vec4 own = fract(vec4(7.13, 13.7, 29.3, 41.9) * (UV.x + k.z * 1.7) + vec4(0.0, 0.31, 0.57, 0.83));
	float t = now - k.x - 0.045 * own.w * alone;                   // one after the other: a stream, no clumps
	float fly = clamp(t, 0.0, k.y);
	vec3 p = from + v * fly + vec3(0.0, -4.9 * fly * fly, 0.0);
	float grows = mix(1.0, 0.6 + 2.2 * max(t, 0.0), soft);
	p += (own.xyz - 0.5) * (0.011 * mix(1.0, z.y * grows, soft) + vec3(0.17, 0.10, 0.17) * fly * alone);
	float s = z.y * step(0.0, t) * grows;
	float after = t - k.y;
	float lie = 0.0;
	float turned = fly;
	if (after > 0.0) {
		vec2 way = vec2(cos(own.x * 40.0), sin(own.x * 40.0));
		if (z.x < 0.0) {                                         // it sinks, swaying
			float goes = after * (0.07 + 0.05 * own.y);
			p.y -= min(goes, -z.x);
			p.xz += way * (0.012 * (1.0 - exp(-after * 4.0)) + 0.003 * sin(after * 9.0 + own.z * 6.0) * step(goes, -z.x));
			turned += 0.3 * (1.0 - exp(-after * 2.0));
			s *= 1.0 - smoothstep(0.25, 0.55, after + z.x / (0.07 + 0.05 * own.y));
		} else {
			float hop = 0.10 + 0.14 * own.y;                     // some jump once more
			float jump = step(own.z, 0.45) * alone;
			float h = min(after, hop);
			p.xz += way * (mix(0.05, 0.16, step(0.001, z.x)) * h * jump + 0.020 * alone * (1.0 - exp(-after * 9.0)));
			p.y += jump * max(0.0, 4.9 * h * (hop - h)) + 0.0012;
			lie = step(hop * jump, after);
			float stays = max(z.x, hop * jump + 0.03);
			s *= 1.0 - smoothstep(stays, stays + 0.12, after);
		}
	}
	float a = own.x * 90.0 + turned * mix(-14.0, 14.0, own.y);
	float b = mix(own.z * 50.0 + turned * 9.0, 0.0, lie);        // on the table they lie flat
	mat3 m = mat3(vec3(cos(a), 0.0, sin(a)), vec3(0.0, 1.0, 0.0), vec3(-sin(a), 0.0, cos(a))) * mat3(vec3(cos(b), sin(b), 0.0), vec3(-sin(b), cos(b), 0.0), vec3(0.0, 0.0, 1.0));
	at = p + m * VERTEX * s;
	n_ = m * NORMAL;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(n_, 0.0)).xyz);
	colour = COLOR.rgb * (0.80 + 0.28 * own.w);
}

void fragment() {
	float face = clamp(dot(normalize(n_), normalize(CAMERA_POSITION_WORLD - at)), 0.0, 1.0);
	ALBEDO = colour * mix(0.45 + 0.55 * smoothstep(0.10, 0.60, face), 1.0, soft);
	ALPHA = mix(1.0, 0.20, soft);
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * clamp(dot(NORMAL, LIGHT) * 0.65 + 0.35, 0.0, 1.0) / PI;
}
