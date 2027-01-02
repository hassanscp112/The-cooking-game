// How deep under its dough a place lies, for what is wrapped in dough: the same sums as dough/turnover_form.gd
uniform int as_ = 0;                    // 0 folded over, 1 gathered up, 2 rolled, 3 flat, 4 a handful of something without any dough
uniform vec3 size = vec3(0.04, 0.02, 0.04);
uniform float wall = 0.002;
uniform float seam = 0.007;
uniform float folds = 13.0;
uniform float turns = 1.0;

float quarter(float x) {
	float q = 1.0 - clamp(x, 0.0, 1.0);
	return sqrt(1.0 - q * q);
}

// metres from the skin. layer: 1 where a rolled sheet of dough comes through the filling
float deep_in(vec3 p, out float layer) {
	layer = 0.0;
	if (as_ == 4) {
		return 1.0;
	}
	if (as_ == 0) {
		vec2 q = vec2(p.x / size.x, p.z / size.z + 0.45);
		float e = 1.0 - length(q);
		float g = quarter(q.y / 0.30);
		float w = seam / size.z;
		float full = pow(smoothstep(w * 0.8, w + 0.50, e), 0.75);
		float low = size.y * 0.10 * (1.0 - full);
		float half_ = size.y * 0.34;
		float top = mix(half_, low + wall * 2.1 + size.y * full * 0.96, g);
		float under = mix(half_, low, g);
		return min(min(top - p.y, p.y - under), min(e * size.z * 0.9 - seam * 0.9, q.y * size.z * 1.2));
	}
	if (as_ == 1) {
		float y = clamp(p.y / (size.y * 0.93), 0.0, 1.0);
		float phi = acos(clamp(1.0 - 2.0 * (y * 0.95 + 0.05), -1.0, 1.0));
		float r = pow(max(sin(phi), 0.0), 0.80);
		float a = atan(p.z, p.x);
		r *= 1.0 - 0.20 * smoothstep(0.34, 0.90, y) * (0.5 + 0.5 * cos(folds * a + y * 2.0));
		vec3 d = vec3(r * size.x - length(p.xz), p.y, (0.82 - y) * size.y * 0.9);
		vec3 w = exp(-d / (size.x * 0.10));                         // rounded where two of them meet
		return -size.x * 0.10 * log(w.x + w.y + w.z);
	}
	if (as_ == 2) {
		vec2 q = vec2(p.z / size.z, (p.y - size.y * 0.5) / (size.y * 0.5));
		float r = length(q);
		if (turns > 1.3) {
			float pitch = size.z / turns;
			float s = fract(r * turns - atan(q.y, q.x) / 6.2831853);
			layer = 1.0 - smoothstep(wall * 0.95, wall * 1.15, s * pitch);
		}
		return min((1.0 - r) * size.z, turns > 1.3 ? 1.0 : size.x - abs(p.x));
	}
	return 0.0;
}
