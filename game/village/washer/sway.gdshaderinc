// How cloth on a line moves. Its NORMAL is not a normal: the angle from straight up says how far below the line a corner hangs (0.9 PI = 2.5 m), and its
// direction seen from above is the way this cloth swings. Wind moves it, and whoever walks through pushes it aside. Needs evening.gdshaderinc.
uniform float wind = 1.0;                    // 0.12 in the house, 1 in the yard

vec3 swing(vec3 at, vec3 how, mat3 turn) {
	float down = acos(clamp(how.y, -1.0, 1.0)) / (0.9 * PI) * 2.5;
	vec3 out_ = turn * vec3(how.x, 0.0, how.z);
	if (down < 0.004 || dot(out_, out_) < 1e-6) {
		return at;
	}
	out_ = normalize(out_);
	float gust = 0.45 + 0.35 * sin(TIME * 0.37 + at.x * 0.11) + 0.30 * sin(TIME * 0.83 + at.z * 0.19 + 1.7);
	float soft = down * down / (down + 0.55);
	float w = soft * wind * (0.16 * gust + 0.07 * sin(TIME * 2.3 + dot(at.xz, vec2(1.9, 1.3)) - down * 1.6) * (0.4 + gust) + 0.03 * sin(TIME * 4.1 + dot(at.xz, vec2(4.3, 5.1)) - down * 3.0));
	for (int i = 0; i < people_n; i++) {
		vec4 who = people[i];
		vec2 d = at.xz - who.xz;
		float far = length(d);
		if (far > 0.75 || at.y > who.y + who.w * 1.12 || at.y < who.y - 0.3) {
			continue;
		}
		float side = dot(d, out_.xz) >= 0.0 ? 1.0 : -1.0;
		w += side * (0.62 - abs(dot(d, out_.xz)) * 0.6) * smoothstep(0.75, 0.15, abs(dot(d, vec2(-out_.z, out_.x)))) * smoothstep(0.0, 0.55, down);
	}
	at += out_ * w;
	at.y += (down - sqrt(max(down * down - w * w * 0.6, 0.0))) * 0.8;       // what swings out also comes up
	return at;
}
