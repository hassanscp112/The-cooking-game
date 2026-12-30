// What grows where: one small picture for the whole land. Red: which crop (0 to 15) and the luck of its field (times 16), alpha: which way it was ploughed.
uniform sampler2D fields : filter_nearest, repeat_disable;
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform float crop_tile[16];
uniform vec3 crop_tint[16];
uniform vec3 crop_other[16];                                  // the same crop where the ground is poorer or drier
uniform vec4 crop_rows[16];                                  // how far apart its rows are (m), how clearly one sees them, flowers in it (0 to 1), how much the wind's waves show
uniform vec3 crop_fleck[16];

int crop_of(float red) {
	return int(red * 255.0 + 0.5) & 15;
}

/// which field a place belongs to. Of the four dots round it the kind with the most weight wins, so its edge is a clean slant and no stair
vec2 field_at(vec2 p, float wide) {
	vec2 size = vec2(textureSize(fields, 0));
	vec2 q = (p / wide + 0.5) * size - 0.5;
	ivec2 b = clamp(ivec2(floor(q)), ivec2(0), ivec2(size) - 2);
	vec2 f = clamp(q - vec2(b), 0.0, 1.0);
	vec2 t[4];
	t[0] = texelFetch(fields, b, 0).ra;
	t[1] = texelFetch(fields, b + ivec2(1, 0), 0).ra;
	t[2] = texelFetch(fields, b + ivec2(0, 1), 0).ra;
	t[3] = texelFetch(fields, b + ivec2(1, 1), 0).ra;
	float w[4];
	w[0] = (1.0 - f.x) * (1.0 - f.y);
	w[1] = f.x * (1.0 - f.y);
	w[2] = (1.0 - f.x) * f.y;
	w[3] = f.x * f.y;
	vec2 best = t[0];
	float most = -1.0;
	for (int i = 0; i < 4; i++) {
		float s = 0.0;
		for (int j = 0; j < 4; j++) {
			s += abs(t[i].x - t[j].x) < 0.002 ? w[j] : 0.0;
		}
		if (s > most) {
			most = s;
			best = t[i];
		}
	}
	return best;
}

/// the colour of a crop seen from above
vec3 crop_colour(vec2 field, vec2 p, float far, float along) {
	int id = crop_of(field.x);
	float luck = floor(field.x * 255.0 / 16.0 + 0.02) / 7.0;
	vec4 row = crop_rows[id];
	float poor = textureLod(drifting, p * 0.0047 + luck * 0.37, 0.0).r * 0.6 + textureLod(drifting, p * 0.023 + luck, 0.0).r * 0.4;
	vec3 tint = mix(crop_tint[id], crop_other[id], clamp(smoothstep(0.36, 0.66, poor) * 0.75 + luck * 0.35, 0.0, 1.0));
	vec3 col = stuff(crop_tile[id], p, far, along) * tint * (0.93 + 0.14 * fract(luck * 3.7));
	if (row.y > 0.0) {
		float a = field.y * 255.0 / 250.0 * 3.14159;
		float u = dot(p, vec2(-sin(a), cos(a))) + (textureLod(drifting, p * 0.013, 0.0).r - 0.5) * 2.4;
		float seen = smoothstep(2.2, 5.0, row.x / (far * 0.0033 / max(along, 0.06) * 0.6 + 0.01));
		col *= 1.0 + row.y * seen * (smoothstep(-0.35, 0.35, cos(u / row.x * 6.28318)) - 0.5);
	}
	if (row.z > 0.0) {                                           // flowers too small and too many to be things: dots of the picture, thick in some places
		float s = exp2(floor(log2(max(200.0 / far, 0.12))));
		vec2 cell = floor(p * s * vec2(1.0));
		float thick = smoothstep(0.42, 0.62, textureLod(drifting, p * 0.019 + 0.2, 0.0).r) * 0.75 + 0.25;
		float k = step(1.0 - row.z * thick, rnd(cell));
		col = mix(col, crop_fleck[id] * (0.8 + 0.4 * rnd(cell + 9.0)), k * smoothstep(3.0, 14.0, far));
	}
	return col;
}
