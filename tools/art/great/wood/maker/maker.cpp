#include "maker.h"

#define EACH for (int k = 0; k < N * N; k++)

void Maker::ground() {
	const size_t A = (size_t)N * N;
	land_ground(H, N, N, bx + C / 2, bz + C / 2, C);
	const float low = L.low - (float)L.oy;
	EACH H[k] = H[k] * .01f + low;
	coarse(L.w, 4, W, .01f, N, bx, bz); EACH W[k] += low;
	coarse(L.bog, 4, bog, 1 / 255.f, N, bx, bz);
	boggy = false; EACH if (bog[k] > .004f) { boggy = true; break; }
	int ti = z0 / 32, tj = x0 / 32, tn = L.tiles(); wet = false;
	for (int i = ti; i <= (z0 + 31) / 32; i++) for (int j = tj; j <= (x0 + 31) / 32; j++) if (i >= 0 && j >= 0 && i < tn && j < tn && L.watery[(size_t)i * tn + j]) wet = true;
	shore.assign(A, 50.f); rush.assign(A, 0.f); bend.assign(A, 0.f);
	if (wet) {                                                       // how far to the water's edge, + on dry ground
		const int E = 12 * CM, Q = N + 2 * E; F h, w; land_ground(h, Q, Q, bx - 12 + C / 2, bz - 12 + C / 2, C); coarse(L.w, 4, w, 1, Q, bx - 12, bz - 12);
		std::vector<u8> in((size_t)Q * Q), out_(in.size()); for (size_t k = 0; k < in.size(); k++) { in[k] = h[k] < w[k]; out_[k] = !in[k]; }
		F a, b; distances(in, Q, Q, a); distances(out_, Q, Q, b);
		for (int i = 0; i < N; i++) for (int j = 0; j < N; j++) { size_t q = (size_t)(i + E) * Q + j + E; shore[(size_t)i * N + j] = clampf((a[q] - b[q]) * C, -50, 50); }
		coarse(L.rush, 2, rush, 1 / 255.f, N, bx, bz); coarse(L.bend, 2, bend, .001f, N, bx, bz);
	}
	dry.resize(A); EACH dry[k] = smooth(0, .5f, shore[k]);
	F a(A, 0.f); add_noise(a, 2.6, 1, .050f); add_noise(a, .9, 2, .022f); add_noise(a, .35, 3, .008f);
	EACH H[k] += dry[k] * a[k];
	if (boggy) {
		F c(A, 0.f); add_noise(c, 2.4, 5, .13f); add_noise(c, .8, 6, .05f);
		EACH H[k] += bog[k] * c[k];
	}
	if (wet) {
		F bed = noised(.5, 4, .035f), rim(A, 0.f); add_noise(rim, .7, 41, .055f); add_noise(rim, .28, 42, .040f);
		EACH {
			float s = shore[k]; if (s > 3) continue;
			float cut = smooth(.012f, .05f, -bend[k]) * smooth(1.6f, 0, std::fabs(s - .1f));
			if (cut > 0) H[k] += cut * (.34f * smooth(0, .32f, s) * fexp(-std::max(s - .35f, 0.f) / 1.1f) - .16f * smooth(0, -.5f, s));
			if (s < 0) {
				float deep = std::max(W[k] - H[k], 0.f), r = rush[k];
				H[k] = W[k] - std::min(deep, .55f * deep + .12f) * (1 - r) - r * (.05f + .10f * smooth(0, -2.5f, s)) + bed[k] * smooth(0, -.6f, s);
			}
			if (bog[k] < .01f && s > -2) H[k] += fexp(-(s / .55f) * (s / .55f)) * rim[k] * (1 - .4f * cut);
		}
	}
	if (boggy) {                                                     // water stands between the humps
		const int G = 12, q = N / CM + 2 * G + 2; F w; land_ground(w, q, q, bx - G - .5, bz - G - .5, 1); blur(w, q, q, 3.5f);
		for (int i = 0; i < N; i++) for (int j = 0; j < N; j++) {
			int k = i * N + j; if (bog[k] <= .02f) continue;
			float y = (i + .5f) * C + G + .5f, x = (j + .5f) * C + G + .5f; y -= 0; x -= 0; int a = (int)y, b = (int)x; float u = y - a, v = x - b; const float *p = &w[(size_t)a * q + b];
			float l = ((p[0] * (1 - v) + p[1] * v) * (1 - u) + (p[q] * (1 - v) + p[q + 1] * v) * u) * .01f + low - .07f;
			W[k] = std::max(W[k], l - (1 - clip01(bog[k] * 1.6f)) * .5f);
		}
	}
	camp.assign(A, 50.f);
	for (const Place &p : L.places) {
		if (p.x < bx - 30 || p.z < bz - 30 || p.x > bx + N * C + 30 || p.z > bz + N * C + 30) continue;
		for (int i = 0; i < N; i++) for (int j = 0; j < N; j++) { float x = cx(j) - p.x, z = cz(i) - p.z; camp[i * N + j] = std::min(camp[i * N + j], std::sqrt(x * x + z * z)); }
	}
}

void Maker::ways() {
	trod.assign((size_t)N * N, 0.f);
	F far_[2]; bool any[2] = {false, false}; std::vector<u32> near_;
	int tn = L.tiles();
	for (int i = std::max(0, bz / 32 - 1); i <= std::min(tn - 1, (bz + N / CM) / 32 + 1); i++) for (int j = std::max(0, bx / 32 - 1); j <= std::min(tn - 1, (bx + N / CM) / 32 + 1); j++) for (u32 k : L.way_at[(size_t)i * tn + j]) near_.push_back(k);
	std::sort(near_.begin(), near_.end()); near_.erase(std::unique(near_.begin(), near_.end()), near_.end());
	const float R = 2.6f;
	for (u32 q : near_) {
		const Way &w = L.ways[q]; F &f = far_[w.kind]; if (f.empty()) f.assign((size_t)N * N, 50.f);
		int j0 = std::max(0, (int)((std::min(w.x0, w.x1) - R - bx) * CM)), j1 = std::min(N - 1, (int)((std::max(w.x0, w.x1) + R - bx) * CM));
		int i0 = std::max(0, (int)((std::min(w.z0, w.z1) - R - bz) * CM)), i1 = std::min(N - 1, (int)((std::max(w.z0, w.z1) + R - bz) * CM));
		float dx = w.x1 - w.x0, dz = w.z1 - w.z0, l = std::max(dx * dx + dz * dz, 1e-6f);
		for (int i = i0; i <= i1; i++) for (int j = j0; j <= j1; j++) {
			float x = cx(j) - w.x0, z = cz(i) - w.z0, t = clip01((x * dx + z * dz) / l); x -= t * dx; z -= t * dz;
			float d = x * x + z * z; float &o = f[(size_t)i * N + j]; if (d < o * o) { o = std::sqrt(d); any[w.kind] = true; }
		}
	}
	walked = any[0] || any[1]; if (!walked) return;
	F rut((size_t)N * N, 0.f);
	if (any[0]) { F e = noised(.5, 9, .06f); EACH trod[k] = smooth(.50f, .18f, far_[0][k] + e[k]) * smooth(-.4f, .1f, shore[k]) * smooth(6, 9, camp[k]); }
	if (any[1]) {
		F e = noised(.7, 10, .05f), g = noised(1.1, 11, .12f);
		EACH { rut[k] = smooth(.42f, .12f, std::fabs(far_[1][k] - .80f) + e[k]); trod[k] = std::max(trod[k], std::max(rut[k], .45f * smooth(1.75f, 1.2f, far_[1][k] + g[k]))); }
	}
	EACH H[k] -= trod[k] * (.045f + .05f * rut[k] + .07f * smooth(1.5f, .2f, shore[k]));
}

void Maker::stamp(double x, double z, double r) {
	int i = (int)std::floor((z - bz) * CM), j = (int)std::floor((x - bx) * CM), k = (int)(r * CM) + 1; float e = (float)(r * r);
	for (int a = std::max(0, i - k); a <= std::min(N - 1, i + k); a++) for (int b = std::max(0, j - k); b <= std::min(N - 1, j + k); b++) { float p = cx(b) - (float)x, q = cz(a) - (float)z; if (p * p + q * q < e) full[(size_t)a * N + b] = 1; }
}

void Maker::put(int kind, double yaw, double big, V3 up, double x, double y, double z, double a, double b, double c, double d) {
	V3 t{dcos(yaw), 0, -dsin(yaw)}; t = unit(t - up * dot(t, up)); V3 s = cross(t, up); Thing o; o.kind = kind; float *m = o.r.m;
	m[0] = (float)(t.x * big); m[1] = (float)(up.x * big); m[2] = (float)(s.x * big); m[3] = (float)(x - L.ox);
	m[4] = (float)(t.y * big); m[5] = (float)(up.y * big); m[6] = (float)(s.y * big); m[7] = (float)y;
	m[8] = (float)(t.z * big); m[9] = (float)(up.z * big); m[10] = (float)(s.z * big); m[11] = (float)(z - L.oz);
	for (int k = 0; k < 4; k++) o.r.c[k] = 1;
	o.r.own[0] = (float)a; o.r.own[1] = (float)b; o.r.own[2] = (float)c; o.r.own[3] = (float)d; things.push_back(o);
}

static const float WIDE[9] = {7.4f, 8.2f, 8.2f, 8.6f, 3.9f, 0, 7.4f, 2.0f, 1.2f}, THICK_ROOF[9] = {1, 1, 1, .9f, .9f, 0, .8f, .6f, .25f};
static double yaw_of(const Tree &t) { return Luck(t.luck, 1).u(0, 2 * PI); }

void Maker::stand() {
	const int G = 5, q = N / CM + 2 * G; F cover((size_t)q * q, 0.f); int gx = bx - G, gz = bz - G, tn = L.tiles();
	full.assign((size_t)N * N, 0.f); foot.assign((size_t)N * N, 0.f);
	for (int i = std::max(0, (gz - 22) / 32); i <= std::min(tn - 1, (gz + q + 22) / 32); i++) for (int j = std::max(0, (gx - 22) / 32); j <= std::min(tn - 1, (gx + q + 22) / 32); j++)
		for (u32 a = L.tree_at[(size_t)i * tn + j]; a < L.tree_at[(size_t)i * tn + j + 1]; a++) {
			const Tree &t = L.trees[a]; float w = WIDE[t.kind] * t.big; int e = (int)(w * 1.5f) + 1, ci = floori(t.z), cj = floori(t.x);
			if (ci + e < gz || cj + e < gx || ci - e >= gz + q || cj - e >= gx + q) continue;
			T.push_back(t);
			if (w <= 0) continue;
			float s = 1 / ((.60f * w) * (.60f * w)), much = THICK_ROOF[t.kind]; F ex(2 * e + 1), ez(2 * e + 1);
			for (int k = -e; k <= e; k++) { float x = cj + k + .5f - t.x, z = ci + k + .5f - t.z; ex[k + e] = fexp(-x * x * s); ez[k + e] = fexp(-z * z * s) * much; }
			for (int b = std::max(ci - e, gz); b <= std::min(ci + e, gz + q - 1); b++) { float v = ez[b - ci + e]; float *o = &cover[(size_t)(b - gz) * q - gx]; for (int c = std::max(cj - e, gx); c <= std::min(cj + e, gx + q - 1); c++) o[c] += v * ex[c - cj + e]; }
		}
	blur(cover, q, q, 1.2f);
	for (float &c : cover) c = clip01(.14f + 1.15f * fexp(-2.1f / L.closed * c));
	sky.resize((size_t)N * N);
	for (int i = 0; i < N; i++) for (int j = 0; j < N; j++) {
		float y = (i + .5f) * C + G - .5f, x = (j + .5f) * C + G - .5f; int a = (int)y, b = (int)x; float u = y - a, v = x - b; const float *p = &cover[(size_t)a * q + b];
		sky[(size_t)i * N + j] = (p[0] * (1 - v) + p[1] * v) * (1 - u) + (p[q] * (1 - v) + p[q + 1] * v) * u;
	}
	for (const Tree &t : T) {
		if (inside(t.x, t.z, -3)) {                                  // its wood on the ground
			double w = yaw_of(t), c = dcos(w) * t.big, d = dsin(w) * t.big;
			for (const auto &p : L.feet[t.kind]) { int j = (int)std::floor((t.x + c * p.first + d * p.second - bx) * CM), i = (int)std::floor((t.z - d * p.first + c * p.second - bz) * CM); if (i >= 0 && j >= 0 && i < N && j < N) full[(size_t)i * N + j] = 1; }
			if ((t.kind < 4 || t.kind == 6) && mine(t.x, t.z)) put(ROOTS + t.kind, w, t.big, {0, 1, 0}, t.x, ground_at(t.x, t.z) - .01, t.z, Luck(t.luck, 2).u(.85, 1.1));
		}
		float a = t.thick, r = a * 3.2f + .6f, y = t.z - a * .7f; if (!inside(t.x, y, -r)) continue;       // and the moss at its north foot
		int i = (int)std::floor((y - bz) * CM), j = (int)std::floor((t.x - bx) * CM), k = (int)(r * CM);
		for (int p = std::max(0, i - k); p <= std::min(N - 1, i + k); p++) for (int o = std::max(0, j - k); o <= std::min(N - 1, j + k); o++) { float x = cx(o) - t.x, z = cz(p) - y; float &f = foot[(size_t)p * N + o]; f = std::max(f, smooth(a * 3.2f + .5f, a, std::sqrt(x * x + z * z))); }
	}
}

static void steep(const F &t, F &o) {                                // how steep a table is, metres a metre
	o.resize(t.size());
	for (int i = 0; i < N; i++) { int a = std::max(i - 1, 0), b = std::min(i + 1, N - 1); for (int j = 0; j < N; j++) { int c = std::max(j - 1, 0), d = std::min(j + 1, N - 1); float x = (t[(size_t)i * N + d] - t[(size_t)i * N + c]) / ((d - c) * C), z = (t[(size_t)b * N + j] - t[(size_t)a * N + j]) / ((b - a) * C); o[(size_t)i * N + j] = std::sqrt(x * x + z * z); } }
}

void Maker::stones() {
	if (boggy) {
		std::vector<u8> in((size_t)N * N), out_(in.size()); EACH { in[k] = H[k] < W[k]; out_[k] = !in[k]; }
		F a, b; distances(in, N, N, a); distances(out_, N, N, b);
		EACH if (bog[k] > .02f) { float s = std::max((a[k] - b[k]) * C, -4.5f); shore[k] = s + (std::max(shore[k], 4.5f) - s) * smooth(3, 4.5f, s); }      // no further than the margin can see
	}
	F h = H; blur(h, N, N, 3); steep(h, slope);
	struct St { u64 order; double x, z, big; int f; u64 luck; }; std::vector<St> all;
	const int B = 2; static const double B1[4] = {.16, .26, .42, .62}, B2[4] = {.35, .6, 1.0, 1.5};
	for (int i = floori(bz / (double)B); i * B < bz + N / CM; i++) for (int j = floori(bx / (double)B); j * B < bx + N / CM; j++) for (int g = wet ? 0 : 1; g < 2; g++) {
		Luck r(501 + g, i, j); int n = r.poisson(g ? .18 * B * B : 5.0 * B * B);
		for (int k = 0; k < n; k++) {
			double x = (j + r.u()) * B, z = (i + r.u()) * B, p = r.u(), q = r.u(); u64 o = r.next(), l = r.next(); if (!inside(x, z, .2)) continue;
			double s = sample(shore, x, z), big; bool ok;
			if (!g) { big = B1[p < .5 ? 0 : p < .8 ? 1 : p < .95 ? 2 : 3]; ok = s > -6 && s < .25 && q < .05 + .8 * sample(rush, x, z); }
			else { big = B2[p < .4 ? 0 : p < .72 ? 1 : p < .92 ? 2 : 3]; ok = s > .5 && q < .012 + .5 * smooth(.32f, .6f, sample(slope, x, z)); }
			if (ok && trod[cell(x, z)] < .3f) all.push_back({(u64)g << 63 | o >> 1, x, z, big, (int)(l % 7), l});
		}
	}
	std::sort(all.begin(), all.end(), [](const St &a, const St &b) { return a.order < b.order; });      // the lot decides who was first, not the corner one comes from
	std::vector<St> kept;
	for (const St &s : all) {
		bool free = true; for (const St &o : kept) { double x = s.x - o.x, z = s.z - o.z, d = (s.big + o.big) * .46; if (x * x + z * z < d * d) { free = false; break; } }
		if (!free) continue;
		kept.push_back(s); Luck r(s.luck); double y = ground_at(s.x, s.z) - L.stone_low[s.f] * s.big - s.big * .17, w = r.u(0, 2 * PI), t = r.u(.85, 1.1);
		if (mine(s.x, s.z)) put(STONE + s.f, w, s.big, {0, 1, 0}, s.x, y, s.z, t);
	}
	for (const St &s : kept) stamp(s.x, s.z, s.big * .42);
}

void Maker::piles() {
	const size_t A = (size_t)N * N;
	coarse(L.damp, 4, damp, 1 / 250.f, N, bx, bz);
	hollow = H; blur(hollow, N, N, .9f * CM); F g = H; blur(g, N, N, 1); steep(g, slope);
	beside = full; blur(beside, N, N, .16f * CM); F near3 = full; blur(near3, N, N, .3f * CM); F o1 = full, o2 = full; blur(o1, N, N, .10f * CM); blur(o2, N, N, .38f * CM);
	F n50 = noised(2.5, 50, .06f), pat(A, 0.f); add_noise(pat, 1.7, 20, .6f * .17f); add_noise(pat, .6, 21, .4f * .17f);
	F n23 = noised(1.6, 23, .12f), n22 = noised(.4, 22, .10f), hump(A, 0.f); add_noise(hump, 1.2, 30, .5f * .8f); add_noise(hump, .35, 31, .25f * .8f); add_noise(hump, 9, 32, .25f);
	F n33 = noised(1.1, 33), n35 = noised(1.4, 35, .18f), n34; if (wet) n34 = noised(.8, 34, .25f);
	dryleaf.resize(A); wetleaf.resize(A); moss.resize(A); bare.resize(A); bar.assign(A, 0.f); gravel.assign(A, 0.f); occ.resize(A);
	EACH {
		const float s = shore[k], b = bog[k]; const bool nob = b < .02f;
		float d = damp[k] + .35f * b; if (s < 20) d += .35f * fexp(-std::max(s, 0.f) / 2.2f); d = damp[k] = clip01(d);
		const float h = clampf((hollow[k] - H[k]) / .07f, -1, 2), be = beside[k] = clip01(beside[k] * 2.2f - full[k]), t = trod[k];
		float open = std::max(sky[k], .30f); if (nob && s < 14) { float e = std::max(s + 3.2f, 0.f) / 4.5f; open = std::max(open, .30f + .55f * fexp(-e * e)); }
		const float y = sky[k] = clip01(open + n50[k]);
		float l = .74f + .34f * h + .5f * be + pat[k] - .55f * smooth(.55f, 1.1f, slope[k]) - .62f * t - .52f * smooth(.62f, .95f, y + n23[k]) * smooth(7, 13, camp[k]) + .12f * smooth(.35f, .2f, y);
		l *= smooth(.02f, .45f, s + n22[k]);
		float m = smooth(.55f, 1.15f, -h * .55f * .8f + hump[k] + .95f * foot[k] + .55f * clip01(near3[k] * 1.5f) + .9f * (d - .6f) + .30f * smooth(1.6f, .3f, s));
		m *= smooth(.02f, .2f, s) * (1 - t) * (1 - .8f * smooth(.5f, 1.2f, h)) * (1 - .6f * smooth(.6f, .95f, y));
		bare[k] = clip01(.9f * t + smooth(.45f, .9f, slope[k]) * smooth(0, .1f, s) + .25f * smooth(.9f, 1.6f, n33[k]) + .9f * b * smooth(.10f, -.02f, H[k] - W[k]));
		if (wet && nob) { bar[k] = std::fabs(s) < 9 ? smooth(.010f, .045f, bend[k]) * smooth(1.5f, .2f, s + n34[k]) : 0; gravel[k] = clip01(smooth(.14f, -.05f, s) + bar[k]); }
		const float old = smooth(.5f, .95f, d + n35[k] + .22f * h);
		l = clampf(l, 0, 1.3f) * (1 - .9f * gravel[k]) * (1 - .55f * m);
		dryleaf[k] = clip01(l * (1 - old)); wetleaf[k] = clip01(l * old); moss[k] = clip01(m); hollow[k] = h;
		H[k] += (.035f * be + .018f * m) * dry[k];
		occ[k] = clampf(1 - .75f * o1[k] - .55f * o2[k] - .10f * std::max(h, 0.f), .25f, 1);
	}
}

struct Sown { int kind, kinds; float per, space, lo, hi, lie; int most; float wide, sink, tint0, tint1; };

void Maker::grow() {
	const size_t A = (size_t)N * N;
	busy.assign(A, 0);
	for (int i = 1; i < N - 1; i++) for (int j = 1; j < N - 1; j++) if (full[(size_t)i * N + j] > .5f) for (int a = -1; a < 2; a++) for (int b = -1; b < 2; b++) busy[(size_t)(i + a) * N + j + b] = 1;
	F f(A, 0.f), so(A, 0.f), gr(A, 0.f), yo(A, 0.f);
	add_noise(f, 3.2, 60, 1); add_noise(f, 17, 64, .6f); add_noise(so, 1.5, 61, .35f); add_noise(so, 14, 65, .3f); add_noise(gr, 1.3, 62, .18f); add_noise(gr, 6, 66, .10f); add_noise(yo, 4, 63, 1);
	F se(A, 0.f), to(A);
	EACH {
		const float s = shore[k], t = trod[k], y = sky[k], c = camp[k], nb = 1 - bar[k]; auto free = [&](float e) { return 1 - clip01(t * e); };
		const float at_camp = smooth(9, 15, c);
		f[k] = clip01(smooth(.35f, 1.1f, f[k] + 2.2f * (damp[k] - .58f) + .5f * (y - .4f)) * free(1.5f) * smooth(.25f, .7f, s) * nb * at_camp);
		so[k] = clip01(smooth(0, .8f, 1.1f * moss[k] + .6f * foot[k] + so[k] + .5f * (damp[k] - .5f) - .35f * y) * free(2) * smooth(.15f, .5f, s) * nb);
		gr[k] = clip01(smooth(.60f, .95f, y + gr[k]) * smooth(.08f, .3f, s) * free(1.5f) * (1 - .8f * bar[k]) * (.55f + .45f * at_camp)) * (.35f + .65f * smooth(.72f, 1, y));
		yo[k] = clip01(smooth(.3f, 1.2f, yo[k] + 1.1f * y) * smooth(.5f, 1, s) * free(2) * smooth(11, 17, c));
		if (s < 2) se[k] = clip01(smooth(1.3f, .3f, s) * smooth(.10f, .2f, s) * (1 - bar[k] * .6f) + 1.2f * bog[k] * smooth(-.04f, .05f, H[k] - W[k]) * smooth(.30f, .10f, H[k] - W[k]));
		to[k] = clip01(2.5f * beside[k] + .5f * foot[k]) * free(1) * smooth(.3f, .6f, s);
	}
	static const Sown ALL[6] = {
		{FERN, 4, .42f, .22f, .7f, 1.4f, .35f, 4, .55f, 0, .85f, 1.12f}, {SAPLING, 7, .11f, .12f, .6f, 1.5f, 0, 4, .6f, 0, .85f, 1.12f}, {SEDGE, 3, 1.6f, .12f, .8f, 1.25f, .3f, 4, .22f, 0, .85f, 1.12f},
		{SORREL, 4, .95f, .07f, .8f, 1.25f, .9f, 11, .26f, .004f, .85f, 1.12f}, {GRASS, 4, 5.5f, .05f, .75f, 1.5f, .5f, 9, .25f, 0, .85f, 1.12f}, {TOAD, 3, .05f, .07f, .7f, 1.1f, 0, 3, .22f, 0, .85f, 1.12f}};
	const F *MUCH[6] = {&f, &yo, &se, &so, &gr, &to};
	const int B = 4;
	for (int q = 0; q < 6; q++) {
		const Sown &o = ALL[q]; const F &much = *MUCH[q]; const int w = std::max(1, (int)(o.space / C + .5f)) - 1; const bool keeps = o.space >= .1f; const double rim = 1.6;
		for (int i = floori((z0 - rim) / B); i * B < z0 + 32 + rim; i++) for (int j = floori((x0 - rim) / B); j * B < x0 + 32 + rim; j++) {
			Luck r(600 + q, i, j); const int n = r.poisson(o.per * B * B);
			for (int e = 0; e < n; e++) {
				const double px = (j + r.u()) * B, pz = (i + r.u()) * B; const float luck = (float)r.u(); Luck own(r.next());
				if (px < bx + .5 || pz < bz + .5 || px > bx + N * C - .5 || pz > bz + N * C - .5 || luck >= sample(much, px, pz)) continue;
				const int many = 1 + own.n(o.most);
				for (int c = 0; c < many; c++) {
					double x = px, z = pz; if (c) { x += own.bell() * o.wide; z += own.bell() * o.wide; }
					const int kind = o.kind + own.n(o.kinds); const double yaw = own.u(0, 2 * PI), big = own.u(o.lo, o.hi), tint = own.u(o.tint0, o.tint1), no = own.u();
					if (!inside(x, z, .4)) continue;
					const int p = cell(x, z); if (shore[p] < .04f) continue;
					bool there = false; for (int a = -w; a <= w; a++) for (int b = -w; b <= w; b++) there |= busy[p + a * N + b] != 0;
					if (there) continue;
					if (keeps) for (int a = -w; a <= w; a++) for (int b = -w; b <= w; b++) busy[p + a * N + b] = 1;
					if (!mine(x, z)) continue;
					V3 up{0, 1, 0}; if (o.lie > 0) up = unit(up * (1 - o.lie) + way_up(x, z) * o.lie);
					put(kind, yaw, big, up, x, ground_at(x, z) - o.sink, z, tint, no);
				}
			}
		}
	}
}

void Maker::brook_bits() {
	if (!wet) return;
	const int B = 2;
	for (int i = z0 / B; i < (z0 + 32) / B; i++) for (int j = x0 / B; j < (x0 + 32) / B; j++) {
		float least = 50; for (int a = 0; a <= 4; a++) for (int b = 0; b <= 4; b++) least = std::min(least, std::fabs(shore[std::min(N * N - 1, cell(j * B + a * .5, i * B + b * .5))]));
		if (least > 3.5f) continue;
		Luck r(620, i, j); const int n = r.poisson(10.5 * B * B);
		for (int k = 0; k < n; k++) {
			const double x = (j + r.u()) * B, z = (i + r.u()) * B, luck = r.u(); Luck own(r.next());
			const float d = sample(shore, x, z); if (d < -2.6f || d > .5f) continue;
			const double X = x - 2494, Z = z - 4950, b = .5 + .5 * dsin(Z * 1.7 + 2.2 * dsin(Z * .61 + X)), q = sample(rush, x, z), y0 = ground_at(x, z), still = 1 - q;
			if (d < -.9f) {
				if (luck > .55 * still * still * still * smooth(.25f, .95f, (float)(dsin(X * 1.1 + 2.0 * dsin(Z * .53)) * dsin(Z * .93 + 1.7 * dsin(X * .47))))) continue;
			} else if (luck < .45 * b + .35 * q + .30 * sample(bar, x, z)) {
				const double big = std::min(std::max(dexp(-2.45 + .45 * own.bell()), .035), .24); const int kind = PEBBLE + own.n(4); const double yaw = own.u(0, 2 * PI);
				put(kind, yaw, big, {0, 1, 0}, x, y0 + big * .10, z, own.u(.75, 1.2)); continue;
			}
			if (d < -.9f || (d > -.45f && d < .03f && own.u() < .42 * (1 - b) * still + .02)) {
				const double y = sample(W, x, z) + .006; if (y <= y0 - .01) continue;
				const int kind = LEAF + own.n(2); const double yaw = own.u(0, 2 * PI), big = .072 * own.u(.75, 1.2), tint = own.u(.6, 1); const int which = own.u() < .7 ? own.n(8) : 8 + own.n(8);
				put(kind, yaw, big, {0, 1, 0}, x, y, z, tint, which, own.u());
			}
		}
	}
}

void Maker::twigs() {
	static const double LONG[3] = {.25, .5, .95}; const int B = 4; const double rim = 1.2;
	for (int i = floori((z0 - rim) / B); i * B < z0 + 32 + rim; i++) for (int j = floori((x0 - rim) / B); j * B < x0 + 32 + rim; j++) {
		Luck r(630, i, j); const int n = r.poisson(.837 * B * B);
		for (int e = 0; e < n; e++) {
			const double x = (j + r.u()) * B, z = (i + r.u()) * B, p = r.u(), luck = r.u(), yaw = 0.6435011087932844 + r.bell() * .38; if (!inside(x, z, .8)) continue;
			const int k = p < .45 ? 0 : p < .80 ? 1 : 2; const double l = LONG[k];
			if (sample(shore, x, z) < .2f || sample(trod, x, z) > .5f || (sample(sky, x, z) > .8f && luck < .6)) continue;
			const double c = dcos(yaw) * l, s = dsin(yaw) * l; int at[9]; bool there = false; double mean = 0, first = 0, last = 0;
			for (int a = 0; a < 9; a++) { const double t = a / 8. - .5; const double px = x + t * c, pz = z - t * s; at[a] = cell(px, pz); there |= busy[at[a]] != 0; const double y = ground_at(px, pz); mean += y / 9; if (!a) first = y; if (a == 8) last = y; }
			if (there) continue;
			for (int a : at) busy[a] = 1;
			if (!mine(x, z)) continue;
			const V3 d = unit({c, last - first, -s}); put(TWIG + k, yaw, 1, unit(cross(d, cross({0, 1, 0}, d))), x, mean + .009, z, 1);
		}
	}
}

// ---------------------------------------------------------------- handing over

static u8 byte(float x) { return (u8)(clip01(x) * 255 + .5f); }

void Maker::near_out(Out &o) {
	const int n = S + 2; std::vector<u8> lay((size_t)n * n * 4), more(lay.size()); std::vector<u16> high((size_t)n * n * 2); double sum = 0; float lo = 1e9f, hi = -1e9f;
	for (int i = 0; i < n; i++) for (int j = 0; j < n; j++) { float h = H[(size_t)(i + M - 1) * N + j + M - 1]; sum += h; lo = std::min(lo, h); hi = std::max(hi, h); }
	const float base = (float)(std::floor(sum / (n * n) * 100 + .5) / 100);
	for (int i = 0; i < n; i++) for (int j = 0; j < n; j++) {
		const size_t k = (size_t)(i + M - 1) * N + j + M - 1, q = ((size_t)i * n + j) * 4;
		lay[q] = byte(dryleaf[k]); lay[q + 1] = byte(wetleaf[k]); lay[q + 2] = byte(moss[k]); lay[q + 3] = byte(gravel[k]);
		more[q] = byte(bare[k]); more[q + 1] = byte(damp[k]); more[q + 2] = byte(occ[k]); more[q + 3] = byte(sky[k]);
		high[q / 2] = half(H[k] - base); high[q / 2 + 1] = half(H[k] - W[k]);
	}
	const int cells = S / 2, k8 = cells / 4; std::vector<u8> mossy((size_t)cells * cells, 0);      // moss is drawn in coats, and only where there is some
	auto much = [&](int i, int j) { i = std::min(std::max(i, 0), S - 1); j = std::min(std::max(j, 0), S - 1); size_t k = (size_t)(i + M) * N + j + M; return moss[k] * (1 - .6f * dryleaf[k]) > .30f; };
	for (int i = 0; i < S; i++) for (int j = 0; j < S; j++) if (much(i, j)) for (int a = -1; a < 2; a++) for (int b = -1; b < 2; b++) { int p = i + a, q = j + b; if (p >= 0 && q >= 0 && p < S && q < S) mossy[(size_t)(p / 2) * cells + q / 2] = 1; }
	std::vector<i32> index, from;
	for (int a = 0; a < 4; a++) for (int b = 0; b < 4; b++) {
		from.push_back((i32)index.size());
		for (int i = 0; i < k8; i++) for (int j = 0; j < k8; j++) if (mossy[(size_t)(a * k8 + i) * cells + b * k8 + j]) { i32 p = i * (k8 + 1) + j, s = k8; i32 t[6] = {p, p + 1, p + s + 2, p, p + s + 2, p + s + 1}; index.insert(index.end(), t, t + 6); }
	}
	from.push_back((i32)index.size());
	const float info[4] = {base, lo - base, hi - base, .25f}; o.give(INFO, info, 16); o.give(LAYERS, lay); o.give(MORE, more); o.give(HIGH, high); o.give(MOSS, index); o.give(MOSS_AT, from);

	// the crowds: each kind by quarters of the piece, in those sorted by small squares, so that the full shapes need only be drawn from those close by
	struct Key { int kind, quarter, sub, i; }; std::vector<Key> keys; keys.reserve(things.size()); const float ex = (float)(x0 - L.ox), ez = (float)(z0 - L.oz);
	for (size_t i = 0; i < things.size(); i++) {
		const Thing &t = things[i]; const float x = t.r.m[3] - ex, z = t.r.m[11] - ez; const int fine = (t.kind >= SORREL && t.kind < TOAD) || (t.kind >= LEAF && t.kind < PEBBLE) ? 4 : 8;
		const int qa = std::min(std::max((int)(z / 16), 0), 1), qb = std::min(std::max((int)(x / 16), 0), 1), a = std::min(std::max((int)(z / fine), 0), 32 / fine - 1), b = std::min(std::max((int)(x / fine), 0), 32 / fine - 1);
		keys.push_back({t.kind, qa * 2 + qb, a * 16 + b, (int)i});
	}
	std::sort(keys.begin(), keys.end(), [](const Key &a, const Key &b) { return a.kind != b.kind ? a.kind < b.kind : a.quarter != b.quarter ? a.quarter < b.quarter : a.sub != b.sub ? a.sub < b.sub : a.i < b.i; });
	struct Sub { i32 first, many; float box[6]; }; struct Crowd { i32 kind, coats, first, many, sub, subs; float box[6]; };
	std::vector<Crowd> crowds; std::vector<Sub> subs; std::vector<Row> rows; rows.reserve(things.size());
	auto grows = [](float *b, const float *m) { const float p[3] = {m[3], m[7], m[11]}; for (int k = 0; k < 3; k++) { b[k] = std::min(b[k], p[k]); b[k + 3] = std::max(b[k + 3], p[k]); } };
	auto fresh = [](float *b) { for (int k = 0; k < 3; k++) { b[k] = 1e9f; b[k + 3] = -1e9f; } };
	for (size_t k = 0; k < keys.size(); k++) {
		const Key &q = keys[k]; const bool first = !k || keys[k - 1].kind != q.kind || keys[k - 1].quarter != q.quarter;
		if (first) { Crowd c; c.kind = q.kind; c.coats = 0; c.first = (i32)rows.size(); c.many = 0; c.sub = (i32)subs.size(); c.subs = 0; fresh(c.box); crowds.push_back(c); }
		Crowd &c = crowds.back();
		if (first || keys[k - 1].sub != q.sub) { Sub s; s.first = (i32)rows.size() - c.first; s.many = 0; fresh(s.box); subs.push_back(s); c.subs++; }
		const Row &r = things[q.i].r; rows.push_back(r); c.many++; subs.back().many++; grows(c.box, r.m); grows(subs.back().box, r.m);
	}
	for (size_t k = 0, e = crowds.size(); k < e; k++) {                  // stones and roots carry moss: each of them so many times, one coat over the other
		const Crowd c = crowds[k]; if (c.kind < STONE || c.kind >= SHELF) continue;
		for (int coats = 5; coats > 2; coats -= 2) for (int s = 0; s < c.subs; s++) {
			const Sub u = subs[c.sub + s]; Crowd d; d.kind = c.kind; d.coats = coats; d.first = (i32)rows.size(); d.many = u.many * coats; d.sub = 0; d.subs = 0; memcpy(d.box, u.box, 24);
			for (int i = 0; i < u.many; i++) for (int q = 0; q < coats; q++) { Row r = rows[c.first + u.first + i]; rows.push_back(r); }
			crowds.push_back(d);
		}
	}
	o.give(CROWDS, crowds); o.give(SUBS, subs); o.give(ROWS, rows);
}

void Maker::trees_out(Out &o) {
	struct Head { i32 kind, sx, sz, first, many; }; std::vector<Head> heads; std::vector<Row> rows; std::vector<float> stems;
	std::vector<const Tree *> mine_; for (const Tree &t : T) if (mine(t.x, t.z)) mine_.push_back(&t);
	auto key = [&](const Tree *t) { return ((int)((t->z - z0) / 16) * 2 + (int)((t->x - x0) / 16)) * 16 + t->kind; };
	std::stable_sort(mine_.begin(), mine_.end(), [&](const Tree *a, const Tree *b) { return key(a) < key(b); });
	size_t keep = things.size(); int was = -1;
	for (const Tree *t : mine_) {
		const double w = yaw_of(*t); Luck r(t->luck, 3); double lean = t->thick > .3f ? .012 : r.u() < .8 ? .03 : .10; double a = r.bell() * lean, b = r.bell() * lean, x = t->x - L.ox, z = t->z - L.oz;
		auto one = [](double v) { return v - std::floor(v); };
		put(0, w, t->big, unit({a, 1, b}), t->x, ground_at(t->x, t->z) - .04, t->z, one(x * 7.13 + z * 3.7), one(x * 3.31 - z * 5.9), t->kind / 255., w / (2 * PI));
		int k = key(t); if (k != was) { Head h{t->kind, (i32)((t->x - x0) / 16), (i32)((t->z - z0) / 16), (i32)rows.size(), 0}; heads.push_back(h); was = k; }
		rows.push_back(things.back().r); heads.back().many++; stems.push_back((float)x); stems.push_back((float)z); stems.push_back(t->thick);
	}
	things.resize(keep);
	o.give(TREES, heads); o.give(TREE_ROWS, rows); o.give(STEMS, stems);
}

void Maker::far_out(Out &o) {                                        // the piece as one layer of the pictures of everything round the eye: ground to 1/4 m with 2 of its neighbours' dots all round, the rest to 1/2 m with 1
	const int a = S / 2 + 4, b = S / 4 + 2; std::vector<float> high((size_t)a * a * 2); std::vector<u8> lay((size_t)b * b * 4), spot(lay.size()), run((size_t)b * b * 2); float lo = 1e9f, hi = -1e9f, over = 1e9f;
	auto two = [&](const F &t, int i, int j) { const float *p = &t[(size_t)(M - 4 + i * 2) * N + M - 4 + j * 2]; return (p[0] + p[1] + p[N] + p[N + 1]) * .25f; };
	auto four = [&](const F &t, int i, int j) { float s = 0; for (int p = 0; p < 4; p++) for (int q = 0; q < 4; q++) s += t[(size_t)(M - 4 + i * 4 + p) * N + M - 4 + j * 4 + q]; return s / 16; };
	for (int i = 0; i < a; i++) for (int j = 0; j < a; j++) { float h = two(H, i, j), w = two(W, i, j); high[((size_t)i * a + j) * 2] = h; high[((size_t)i * a + j) * 2 + 1] = h - w; lo = std::min(lo, h); hi = std::max(hi, h); over = std::min(over, h - w); }
	F rx, rz; if (wet) { coarse(L.run, 2, rx, 1 / 127.f, N, bx, bz, 2, 0); coarse(L.run, 2, rz, 1 / 127.f, N, bx, bz, 2, 1); }
	for (int i = 0; i < b; i++) for (int j = 0; j < b; j++) {
		size_t q = ((size_t)i * b + j) * 4; lay[q] = byte(four(dryleaf, i, j)); lay[q + 1] = byte(four(wetleaf, i, j)); lay[q + 2] = byte(four(moss, i, j)); lay[q + 3] = byte(four(gravel, i, j));
		spot[q] = byte(four(sky, i, j)); spot[q + 1] = byte(four(occ, i, j)); spot[q + 2] = byte(four(bare, i, j)); spot[q + 3] = byte(four(rush, i, j));
		size_t k = (size_t)(M - 2 + i * 4) * N + M - 2 + j * 4; run[q / 2] = (u8)((wet ? rx[k] * .5f + .5f : .5f) * 255); run[q / 2 + 1] = (u8)((wet ? rz[k] * .5f + .5f : .5f) * 255);
	}
	const float info[4] = {lo, hi, over, 0}; o.give(O_INFO, info, 16); o.give(O_HIGH, high); o.give(O_LAYERS, lay); o.give(O_SPOT, spot); o.give(O_RUN, run);
}

std::vector<u8> Maker::make(int what) {
	ground(); ways(); stand(); stones(); piles();
	Out o;
	if (what & NEAR_) { grow(); brook_bits(); twigs(); near_out(o); }
	if (what & FAR_OFF) { trees_out(o); far_out(o); }
	std::vector<u8> all; i32 n = (i32)(o.dir.size() / 3), head = 4 + n * 12; all.resize(head + o.b.size()); memcpy(&all[0], &n, 4);
	for (i32 k = 0; k < n; k++) o.dir[k * 3 + 1] += head;
	memcpy(&all[4], o.dir.data(), o.dir.size() * 4); if (!o.b.empty()) memcpy(&all[head], o.b.data(), o.b.size());
	return all;
}
