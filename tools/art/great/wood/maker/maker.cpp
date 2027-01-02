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
		std::vector<u8> in((size_t)Q * Q), out_(in.size()); for (size_t k = 0; k < in.size(); k++) { in[k] = h[k] < w[k] - .3f; out_[k] = !in[k]; }      // whole centimetres can be equal, and then the last digit would decide, each time differently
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
	const float R = 3.8f;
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
	walked = any[0] || any[1]; driven = any[1]; const size_t A = (size_t)N * N; rut.assign(A, 0.f); carriage.assign(A, 0.f); crown.assign(A, 0.f); packed.assign(A, 0.f); if (!walked) return;
	if (any[0]) { F e = noised(.5, 9, .06f); EACH { trod[k] = smooth(.50f, .18f, far_[0][k] + e[k]) * smooth(-.4f, .1f, shore[k]) * smooth(6, 9, camp[k]); H[k] -= trod[k] * (.045f + .07f * smooth(1.5f, .2f, shore[k])); } }
	if (any[1]) {                                                    // the road: two ruts where wheels and hooves keep the earth bare, a crown between them, and no edge, only fewer and fewer leaves
		F along = noised(3.1, 14), a(A, 0.f), b = noised(.7, 10, .06f), c = noised(.6, 15, .10f), d = noised(1.1, 11, .10f); add_noise(a, 1.9, 12, .24f); add_noise(a, .5, 13, .13f); lateral = far_[1];
		EACH {
			const float r = lateral[k]; if (r > 3.7f) continue;
			const float g = carriage[k] = smooth(2.7f, .95f, r + a[k]) * smooth(-.4f, .1f, shore[k]), u = rut[k] = smooth(.44f, .10f, std::fabs(r - .80f - .07f * along[k]) + b[k]) * g, w = crown[k] = smooth(.55f, .15f, r + c[k]) * g, e = (r - 1.5f) / .30f;
			packed[k] = clip01(g * (.62f + d[k]) + .30f * u - .12f * w); H[k] += .035f * w - .03f * g - u * (.065f + .03f * along[k]) + .030f * fexp(-e * e) * g;
		}
	}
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

static double yaw_of(const Tree &t) { return t.turn ? (t.turn - 1) / 254. * 2 * PI : Luck(t.luck, 1).u(0, 2 * PI); }

/// something long lies with its middle here. It takes the slope as it is, and is sunk in a little
Maker::Pose Maker::pose(const Tree &t) const {
	const Kin &kin = L.kin[t.kind]; const Lie &e = L.lies[(int)kin.lies]; const double w = yaw_of(t), c = dcos(w), d = -dsin(w), s = t.big; const int n = (int)e.s.size(); std::vector<double> h(n); double su = 0, sh = 0, suu = 0, suh = 0;
	for (int k = 0; k < n; k++) { const double u = e.s[k] * s; h[k] = land_at(t.x + c * u, t.z + d * u); su += u; sh += h[k]; suu += u * u; suh += u * h[k]; }
	const double b = (n * suh - su * sh) / std::max(n * suu - su * su, 1e-9); double a = (sh - b * su) / n; std::vector<double> r(n); for (int k = 0; k < n; k++) r[k] = h[k] - a - b * e.s[k] * s;
	std::sort(r.begin(), r.end()); a += .6 * r[(int)(.75 * (n - 1))] - (kin.lies > 1.5f ? .05 : .10) * s;
	Pose p; p.x = unit({c, b, d}); p.y = unit(V3{0, 1, 0} - p.x * p.x.y); p.z = cross(p.x, p.y); p.at = {t.x, a, t.z}; p.big = s; return p;
}

/// how a standing tree stands: a little out of plumb, and sunk in until the widest of its foot is in the ground all round. So on a slope the earth has come down against its upper side, and nothing hangs in the air below
Maker::Stands Maker::stands(const Tree &t) const {
	Stands o; o.yaw = yaw_of(t); Luck r(t.luck, 3); const double lean = t.thick > .3f ? .012 : r.u() < .8 ? .03 : .10, a = r.bell() * lean, b = r.bell() * lean; const Foot &f = L.rims[t.kind];
	const double x = clampd((land_at(t.x + 1.5, t.z) - land_at(t.x - 1.5, t.z)) / 3, -.7, .7) * f.along, z = clampd((land_at(t.x, t.z + 1.5) - land_at(t.x, t.z - 1.5)) / 3, -.7, .7) * f.along, c = dcos(o.yaw), d = dsin(o.yaw), here = land_at(t.x, t.z); o.up = unit({a - x, 1, b - z});
	static const double C[4] = {1, 0.92387953251128674, 0.70710678118654752, 0.38268343236508977}; double deep = 0;
	for (int k = 0; k < 16; k++) {
		const int q = k & 3; double u = C[q], v = q ? C[4 - q] : 0; for (int n = k >> 2; n; n--) { const double w = u; u = -v; v = w; }
		const double R = f.out[k] * t.big, px = (c * u + d * v) * R, pz = (c * v - d * u) * R; deep = std::max(deep, here - land_at(t.x + px, t.z + pz) + f.high[k] * t.big - (o.up.x * px + o.up.z * pz) / o.up.y);
	}
	o.y = ground_at(t.x, t.z) - .04 + L.kin[t.kind].lift * smooth(.65f, .40f, sample(H, t.x, t.z) - sample(W, t.x, t.z)) - std::min(std::max(deep - .12 * std::min((double)t.thick, 1.), 0.), .5 + .8 * std::min((double)t.thick, 1.25));
	return o;
}

static void hole(Maker &m, double x, double z, V3 d, double much, double al, double ac) {      // a pit or a heap: al long towards d, ac across
	const double l = std::sqrt(d.x * d.x + d.z * d.z), dx = d.x / l, dz = d.z / l, r = 3 * std::max(al, ac); const int i0 = std::max(0, (int)((z - r - m.bz) * CM)), i1 = std::min(N - 1, (int)((z + r - m.bz) * CM)), j0 = std::max(0, (int)((x - r - m.bx) * CM)), j1 = std::min(N - 1, (int)((x + r - m.bx) * CM));
	for (int i = i0; i <= i1; i++) for (int j = j0; j <= j1; j++) { const double p = m.cx(j) - x, q = m.cz(i) - z, u = (p * dx + q * dz) / al, v = (-p * dz + q * dx) / ac; m.H[(size_t)i * N + j] += (float)(much * dexp(-u * u - v * v)); }
}

void Maker::lying() {
	for (const Tree &t : T) {
		const int which = (int)L.kin[t.kind].lies; if (which < 0) continue;
		const Lie &e = L.lies[which]; const Pose p = pose(t); const double s = p.big; const int n = (int)e.s.size(); const bool limb = which > 1;
		if (which == 0) { const double x = p.at.x - p.x.x * 7.5 * s, z = p.at.z - p.x.z * 7.5 * s; hole(*this, x - p.x.x * 1.15 * s, z - p.x.z * 1.15 * s, p.x, -.58 * s, .85 * s, 1.5 * s); hole(*this, x + p.x.x * .75 * s, z + p.x.z * .75 * s, p.x, .16 * s, .7 * s, 1.7 * s); }
		std::vector<V3> c(n); for (int k = 0; k < n; k++) c[k] = p.at + (p.x * e.s[k] + p.y * e.low[k] + p.z * e.mid[k]) * s;      // its underside: where a hollow is left under it, earth and leaves have gathered
		const double l = std::sqrt(p.x.x * p.x.x + p.x.z * p.x.z), r = e.half * s + 1; const int i0 = std::max(0, (int)((p.at.z - r - bz) * CM)), i1 = std::min(N - 1, (int)((p.at.z + r - bz) * CM)), j0 = std::max(0, (int)((p.at.x - r - bx) * CM)), j1 = std::min(N - 1, (int)((p.at.x + r - bx) * CM));
		for (int i = i0; i <= i1; i++) for (int j = j0; j <= j1; j++) {
			const double a = cx(j) - p.at.x, b = cz(i) - p.at.z, u = (a * p.x.x + b * p.x.z) / l / s, v = (-a * p.x.z + b * p.x.x) / l; if (v > 1.4 || v < -1.4 || u < -e.half - .8 || u > e.half + .8) continue;
			const int m = (int)((u + e.half) * 4 + .5); double least = 9; int at = 0; for (int k = std::max(m - 3, 0); k <= std::min(m + 3, n - 1); k++) { const double x = a + p.at.x - c[k].x, z = b + p.at.z - c[k].z, d = x * x + z * z; if (d < least) { least = d; at = k; } }
			if (least > .5625 || e.low[at] >= .22f) continue;
			float &h = H[(size_t)i * N + j]; h += clampf((float)(c[at].y + .05 * s) - h, 0, .24f) * smooth(.75f, .25f, (float)std::sqrt(least));
		}
		for (const V3 &q : c) stamp(q.x, q.z, limb ? .10 : .34 * s);
		for (const Alive &a : e.life) {
			const V3 o = p.at + (p.x * a.o[0] + p.y * a.o[1] + p.z * a.o[2]) * s; if (!mine(o.x, o.z)) continue;
			Thing g; g.kind = a.kind; float *m = g.r.m; const double at[3] = {o.x - L.ox, o.y, o.z - L.oz}; for (int k = 0; k < 3; k++) { const double x = k == 0 ? p.x.x : k == 1 ? p.x.y : p.x.z, y = k == 0 ? p.y.x : k == 1 ? p.y.y : p.y.z, z = k == 0 ? p.z.x : k == 1 ? p.z.y : p.z.z; for (int q = 0; q < 3; q++) m[k * 4 + q] = (float)(x * a.m[q] + y * a.m[3 + q] + z * a.m[6 + q]); m[k * 4 + 3] = (float)at[k]; }
			for (int k = 0; k < 4; k++) { g.r.c[k] = 1; g.r.own[k] = a.own[k]; } things.push_back(g);
		}
		if (!limb && mine(t.x, t.z)) put(LOG + which, yaw_of(t), s, p.y, t.x, p.at.y, t.z, 1);      // its coat of moss
	}
}

void Maker::stand() {
	const int G = 5, q = N / CM + 2 * G; F cover((size_t)q * q, 0.f); int gx = bx - G, gz = bz - G, tn = L.tiles();
	full.assign((size_t)N * N, 0.f); foot.assign((size_t)N * N, 0.f);
	for (int i = std::max(0, (gz - 22) / 32); i <= std::min(tn - 1, (gz + q + 22) / 32); i++) for (int j = std::max(0, (gx - 22) / 32); j <= std::min(tn - 1, (gx + q + 22) / 32); j++)
		for (u32 a = L.tree_at[(size_t)i * tn + j]; a < L.tree_at[(size_t)i * tn + j + 1]; a++) {
			const Tree &t = L.trees[a]; const Kin &kin = L.kin[t.kind]; float w = kin.wide * t.big; int e = kin.lies >= 0 ? 12 : (int)(w * 1.5f) + 1, ci = floori(t.z), cj = floori(t.x);
			if (ci + e < gz || cj + e < gx || ci - e >= gz + q || cj - e >= gx + q) continue;
			T.push_back(t);
			if (w <= 0) continue;
			float s = 1 / ((.60f * w) * (.60f * w)), much = kin.close; F ex(2 * e + 1), ez(2 * e + 1);
			for (int k = -e; k <= e; k++) { float x = cj + k + .5f - t.x, z = ci + k + .5f - t.z; ex[k + e] = fexp(-x * x * s); ez[k + e] = fexp(-z * z * s) * much; }
			for (int b = std::max(ci - e, gz); b <= std::min(ci + e, gz + q - 1); b++) { float v = ez[b - ci + e]; float *o = &cover[(size_t)(b - gz) * q - gx]; for (int c = std::max(cj - e, gx); c <= std::min(cj + e, gx + q - 1); c++) o[c] += v * ex[c - cj + e]; }
		}
	lying(); blur(cover, q, q, 1.2f);
	for (float &c : cover) c = clip01(.14f + 1.15f * fexp(-2.1f / L.closed * c));
	sky.resize((size_t)N * N);
	for (int i = 0; i < N; i++) for (int j = 0; j < N; j++) {
		float y = (i + .5f) * C + G - .5f, x = (j + .5f) * C + G - .5f; int a = (int)y, b = (int)x; float u = y - a, v = x - b; const float *p = &cover[(size_t)a * q + b];
		sky[(size_t)i * N + j] = (p[0] * (1 - v) + p[1] * v) * (1 - u) + (p[q] * (1 - v) + p[q + 1] * v) * u;
	}
	for (const Tree &t : T) {
		const Kin &kin = L.kin[t.kind]; if (kin.lies >= 0) continue;
		if (inside(t.x, t.z, -3)) {                                  // its wood on the ground
			double w = yaw_of(t), c = dcos(w) * t.big, d = dsin(w) * t.big;
			const float solid = kin.wide > 0 && kin.tall < 6 && kin.thick > .2f ? .3f : 1.f;      // between the many thin stems of a bush there is light and grass, no black hole
			for (const auto &p : L.feet[t.kind]) { int j = (int)std::floor((t.x + c * p.first + d * p.second - bx) * CM), i = (int)std::floor((t.z - d * p.first + c * p.second - bz) * CM); if (i >= 0 && j >= 0 && i < N && j < N) full[(size_t)i * N + j] = std::max(full[(size_t)i * N + j], solid); }
			if (kin.roots >= 0 && !t.short_ && mine(t.x, t.z)) put(ROOTS + (int)kin.roots, w, t.big, unit({land_at(t.x - 1, t.z) - land_at(t.x + 1, t.z), 2.4, land_at(t.x, t.z - 1) - land_at(t.x, t.z + 1)}), t.x, ground_at(t.x, t.z) - .01, t.z, Luck(t.luck, 2).u(.85, 1.1));
		}
		float a = t.thick * kin.cushion, r = a * 3.2f + .6f, y = t.z - a * .7f; if (!inside(t.x, y, -r)) continue;       // and the moss at its north foot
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
		EACH if (bog[k] > .02f) { const float s = clampf((a[k] - b[k]) * C, -4.5f, 4.5f); shore[k] = s + (clampf(shore[k], 4.5f, 12) - s) * smooth(3, 4.5f, s); }      // no further than the margin can see
	}
	F h = H; blur(h, N, N, 3); steep(h, slope);
	struct St { u64 order; double x, z, big; int f; u64 luck; }; std::vector<St> all;
	const int B = 2; static const double B1[4] = {.16, .26, .42, .62}, B2[4] = {.35, .6, 1.0, 1.5};
	for (int i = floori(bz / (double)B); i * B < bz + N / CM; i++) for (int j = floori(bx / (double)B); j * B < bx + N / CM; j++) for (int g = wet ? 0 : 1; g < 2; g++) {
		Luck r(501 + g, i, j); int n = r.poisson(g ? .18 * B * B : 5.0 * B * B);
		for (int k = 0; k < n; k++) {
			double x = (j + r.u()) * B, z = (i + r.u()) * B, p = r.u(), q = r.u(); u64 o = r.next(), l = r.next(); if (!inside(x, z, .2)) continue;
			double s = sample(shore, x, z), big; bool ok;
			if (!g) { big = B1[p < .5 ? 0 : p < .8 ? 1 : p < .95 ? 2 : 3]; ok = s > -6 && s < .25 && q < .05 + .8 * sample(rush, x, z) && bog[cell(x, z)] < .02f; }
			else { big = B2[p < .4 ? 0 : p < .72 ? 1 : p < .92 ? 2 : 3]; ok = s > .5 && q < .012 + .5 * smooth(.32f, .6f, sample(slope, x, z)); }
			if (ok && trod[cell(x, z)] < .3f && (!driven || lateral[cell(x, z)] > 2.4f + big * .5f)) all.push_back({(u64)g << 63 | o >> 1, x, z, big, (int)(l % 7), l});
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
	F n33 = noised(1.1, 33), n35 = noised(1.4, 35, .18f), n17, n34; if (driven) n17 = noised(.8, 17); if (wet) n34 = noised(.8, 34, .25f);
	turf.assign(A, 0.f); tall.assign(A, 0.f); add_noise(turf, 2.2, 68, .10f); add_noise(turf, 6, 69, .07f); add_noise(tall, 11, 70, 1); add_noise(tall, 3.5, 71, .5f);
	F way_; if (walked) { way_.resize(A); EACH way_[k] = std::max(carriage[k], trod[k]); blur(way_, N, N, .8f * CM); }
	dryleaf.resize(A); wetleaf.resize(A); moss.resize(A); bare.resize(A); bar.assign(A, 0.f); gravel.assign(A, 0.f); occ.resize(A);
	EACH {
		const float s = shore[k], b = bog[k], ca = walked ? carriage[k] : 0, ru = walked ? rut[k] : 0, cr = walked ? crown[k] : 0; const bool nob = b < .02f;
		float d = damp[k] + .35f * b; if (s < 20) d += .35f * fexp(-std::max(s, 0.f) / 2.2f); d = damp[k] = clip01(d);
		const float h = clampf((hollow[k] - H[k]) / .07f, -1, 2), be = beside[k] = clip01(beside[k] * 2.2f - full[k]), t = trod[k];
		float open = std::max(sky[k], .30f); if (nob && s < 14) { float e = std::max(s + 3.2f, 0.f) / 4.5f; open = std::max(open, .30f + .55f * fexp(-e * e)); }
		const float y = sky[k] = clip01(open + n50[k]);
		float l = .74f + .34f * h + .5f * be + pat[k] - .50f * smooth(.75f, 1.3f, slope[k]) - .62f * t - .20f * ca - .34f * ru + .10f * cr + (ca > 0 ? .20f * ca * n17[k] : 0) - .36f * smooth(.62f, .95f, y + n23[k]) * smooth(7, 13, camp[k]) + .12f * smooth(.35f, .2f, y);
		// a meadow: closed turf where the sky is open. Deer keep it short where they graze, people round the camp and along the road; under the rim of the wood and where it is damp it goes up to the knee
		const float tu = turf[k] = y < .1f ? 0 : smooth(.66f, .86f, y + std::max(turf[k], -.12f)) * smooth(.12f, .45f, s) * (1 - .9f * t) * (1 - clip01(ru + .35f * ca)) * (1 - smooth(.8f, 1.3f, slope[k])) * (b < .3f);
		tall[k] = smooth(-.55f, .75f, tall[k] + 1.2f * (d - .45f) + .7f * smooth(1, .8f, y)) * (.15f + .85f * smooth(8, 16, camp[k])) * (walked ? 1 - .85f * clip01(way_[k] * 1.6f) : 1);
		l *= smooth(.02f, .45f, s + n22[k]) * (1 - .92f * tu);
		const float crook = clip01(near3[k] * 1.8f) * smooth(.12f, .65f, foot[k]) * (1 - clip01(full[k]));      // between two roots, on the damp side
		float m = smooth(.55f, 1.15f, -h * .55f * .8f + hump[k] + .95f * foot[k] + .55f * clip01(near3[k] * 1.5f) + .35f * crook + .9f * (d - .6f) + .30f * smooth(1.6f, .3f, s));
		m *= smooth(.02f, .2f, s) * (1 - t) * (1 - .93f * ca) * (1 - .8f * smooth(.5f, 1.2f, h)) * (1 - .6f * smooth(.6f, .95f, y)) * (1 - .9f * tu);
		bare[k] = clip01(.5f * t + smooth(.65f, 1.2f, slope[k]) * smooth(0, .1f, s) + .25f * smooth(.9f, 1.6f, n33[k]) * (1 - .7f * tu) + .9f * b * smooth(.10f, -.02f, H[k] - W[k]));
		if (wet && nob) { bar[k] = std::fabs(s) < 9 ? smooth(.010f, .045f, bend[k]) * smooth(1.5f, .2f, s + n34[k]) : 0; gravel[k] = clip01(smooth(.14f, -.05f, s) + bar[k]); }
		const float old = smooth(.5f, .95f, d + n35[k] + .22f * h);
		l = clampf(l, 0, 1.3f) * (1 - .9f * gravel[k]) * (1 - .55f * m);
		dryleaf[k] = clip01(l * (1 - old)); wetleaf[k] = clip01(l * old); moss[k] = clip01(m); hollow[k] = h;
		if (walked) gravel[k] = std::max(gravel[k], packed[k] = std::max(packed[k], .55f * t));      // gravel by the water, a road's packed earth up in the wood
		H[k] += (.035f * be + .018f * m + .10f * crook * m * (1 + .45f * hump[k])) * dry[k];
		occ[k] = clampf(1 - .75f * o1[k] - .55f * o2[k] - .10f * std::max(h, 0.f), .38f, 1);
	}
}

struct Sown { int kind, kinds; float per, space, lo, hi, lie; int most; float wide, sink, tint0, tint1; };

/// how much of each plant may stand where
void Maker::greens() {
	const size_t A = (size_t)N * N;
	F &f = fern, &so = sorrel, &gr = grass, &yo = young, &se = sedge, &ro = roadside, &to = toads; for (F *q : {&f, &so, &gr, &yo, &se, &to}) q->assign(A, 0.f);
	add_noise(f, 3.2, 60, 1); add_noise(f, 17, 64, .6f); add_noise(so, 1.5, 61, .35f); add_noise(so, 14, 65, .3f); add_noise(gr, 1.3, 62, .18f); add_noise(gr, 6, 66, .10f); add_noise(yo, 4, 63, 1);
	if (driven) { ro = noised(1.3, 16); }
	EACH {
		const float s = shore[k], t = walked ? std::max(trod[k], std::max(rut[k], .8f * carriage[k])) : 0, y = sky[k], c = camp[k], nb = 1 - bar[k]; auto free = [&](float e) { return 1 - clip01(t * e); };
		const float at_camp = smooth(9, 15, c);
		f[k] = clip01(smooth(.35f, 1.1f, f[k] + 2.2f * (damp[k] - .58f) + .5f * (y - .4f)) * free(1.5f) * smooth(.25f, .7f, s) * nb * at_camp * (1 - .88f * turf[k]));
		so[k] = clip01(smooth(0, .8f, 1.1f * moss[k] + .6f * foot[k] + so[k] + .5f * (damp[k] - .5f) - .35f * y) * free(2) * smooth(.15f, .5f, s) * nb);
		gr[k] = clip01(smooth(.60f, .95f, y + gr[k]) * smooth(.08f, .3f, s) * free(1.5f) * (1 - .8f * bar[k]) * (.55f + .45f * at_camp)) * (.35f + .65f * smooth(.72f, 1, y)) * (1 - turf[k]);
		yo[k] = clip01(smooth(.3f, 1.2f, yo[k] + 1.1f * y) * smooth(.5f, 1, s) * free(2) * smooth(11, 17, c) * (1 - .6f * turf[k]));
		if (s < 2) se[k] = clip01(smooth(1.3f, .3f, s) * smooth(.10f, .2f, s) * (1 - bar[k] * .6f) + 1.2f * bog[k] * smooth(-.04f, .05f, H[k] - W[k]) * smooth(.30f, .10f, H[k] - W[k]));
		if (driven) ro[k] = carriage[k] * (1 - rut[k]) * (.25f + .75f * smooth(.35f, .8f, y)) * smooth(-.3f, .7f, ro[k] + .5f * crown[k]);
		to[k] = clip01(2.5f * beside[k] + .5f * foot[k]) * free(1) * smooth(.3f, .6f, s);
	}
}

void Maker::grow() {
	const size_t A = (size_t)N * N;
	busy.assign(A, 0);
	for (int i = 1; i < N - 1; i++) for (int j = 1; j < N - 1; j++) if (full[(size_t)i * N + j] > .5f) for (int a = -1; a < 2; a++) for (int b = -1; b < 2; b++) busy[(size_t)(i + a) * N + j + b] = 1;
	{ std::vector<u8> in(A); EACH in[k] = full[k] > .5f; distances(in, N, N, off); EACH off[k] *= C; }      // how far to the next wood or stone: nobody's leaves grow through a trunk
	float most = 0; EACH most = std::max(most, turf[k]);
	const bool open_ = most > .02f; F meadow, low, hair, reed, flower[4];
	if (open_) {
		F over = turf; blur(over, N, N, .45f * CM); F n76 = noised(.8, 76), n73 = noised(8, 73), n74 = noised(2.5, 74), n75 = noised(2.5, 75); meadow.resize(A); low.resize(A); hair.resize(A); reed.resize(A);
		static const int SEED[4] = {80, 83, 86, 89}; for (int q = 0; q < 4; q++) { flower[q].assign(A, 0.f); add_noise(flower[q], 4.5, SEED[q], 1); add_noise(flower[q], 1.4, SEED[q] + 1, .5f); }
		EACH {
			const float u = turf[k], h = tall[k], t = walked ? std::max(trod[k], std::max(rut[k], .8f * carriage[k])) : 0, o = shore[k] > .15f ? clip01(over[k] * 1.5f * (1 - clip01(t * 1.3f))) * (1 - u) : 0;      // its rim hangs over the leaf litter for a step or two
			const float sward = std::max(u, o > 0 ? o * smooth(-.5f, .6f, n76[k]) : 0), hairy = smooth(-.35f, .35f, n73[k] + .6f * (damp[k] - .5f));
			meadow[k] = sward * (.60f + .40f * h); low[k] = sward * (1 - .6f * h);
			hair[k] = u * smooth(.38f, .8f, h) * hairy * smooth(-.6f, .5f, n74[k]); reed[k] = u * smooth(.45f, .85f, h) * (1 - hairy) * smooth(-.5f, .5f, n75[k]);
			static const float LEAST[4] = {.25f, .35f, .2f, .45f}; for (int q = 0; q < 4; q++) flower[q][k] = u * smooth(LEAST[q], LEAST[q] + .7f, flower[q][k]) * (q == 2 ? 1 - .5f * h : 1);      // each kind in places of its own
		}
	}
	// by: whose luck it has. room: how far it keeps from trunks and stones, for each metre it is big
	struct Entry { Sown o; int by; const F *much; float room; bool high; };
	static const float LITTLE[7] = {.14f, .20f, .12f, .24f, .18f, .45f, .60f};
	const Entry ALL[] = {
		{{FERN, 4, .42f, .22f, .7f, 1.4f, .35f, 4, .55f, 0, .85f, 1.12f}, 0, &fern, .48f, false}, {{SAPLING, 7, .11f, .12f, .6f, 1.5f, 0, 4, .6f, 0, .85f, 1.12f}, 1, &young, 0, false}, {{SEDGE, 3, 1.6f, .12f, .8f, 1.25f, .3f, 4, .22f, 0, .85f, 1.12f}, 2, &sedge, .20f, false},
		{{SORREL, 4, .95f, .07f, .8f, 1.25f, .9f, 11, .26f, .004f, .85f, 1.12f}, 3, &sorrel, .05f, false},
		{{MEADOW, 3, 10, .10f, .62f, 1.28f, .35f, 1, 0, 0, .85f, 1.12f}, 10, &meadow, .10f, true}, {{TURF, 2, 8, .05f, .8f, 1.25f, .8f, 1, 0, 0, .85f, 1.12f}, 11, &low, .12f, false},
		{{HAIR, 2, 1.5f, .10f, .75f, 1.15f, .15f, 1, 0, 0, .85f, 1.12f}, 12, &hair, .12f, false}, {{REED, 2, 2.2f, .10f, .75f, 1.15f, .15f, 1, 0, 0, .85f, 1.12f}, 13, &reed, .12f, false},
		{{FLOWER, 1, 1.1f, .07f, .75f, 1.2f, .1f, 3, .3f, 0, .9f, 1.08f}, 14, &flower[0], .08f, false}, {{FLOWER + 1, 1, .8f, .07f, .75f, 1.2f, .1f, 3, .3f, 0, .9f, 1.08f}, 15, &flower[1], .08f, false},
		{{FLOWER + 2, 1, .9f, .07f, .75f, 1.2f, .1f, 3, .3f, 0, .9f, 1.08f}, 16, &flower[2], .08f, false}, {{FLOWER + 3, 1, .9f, .07f, .75f, 1.2f, .1f, 3, .3f, 0, .9f, 1.08f}, 17, &flower[3], .08f, false},
		{{GRASS, 4, 5.5f, .05f, .75f, 1.5f, .5f, 9, .25f, 0, .85f, 1.12f}, 4, &grass, .07f, false}, {{TOAD, 3, .05f, .07f, .7f, 1.1f, 0, 3, .22f, 0, .85f, 1.12f}, 5, &toads, .02f, false}, {{GRASS, 4, 9.f, .04f, .38f, .8f, .5f, 6, .16f, 0, .85f, 1.12f}, 6, &roadside, .04f, false}};
	const int B = 4;
	for (const Entry &en : ALL) {
		const int q = en.by; if ((q == 6 && !driven) || (q > 9 && !open_)) continue;
		const Sown &o = en.o; const F &much = *en.much; const int w = std::max(1, (int)(o.space / C + .5f)) - 1; const bool keeps = o.space >= .1f; const double rim = 1.6;
		for (int i = floori((z0 - rim) / B); i * B < z0 + 32 + rim; i++) for (int j = floori((x0 - rim) / B); j * B < x0 + 32 + rim; j++) {
			Luck r(600 + q, i, j); const int n = r.poisson(o.per * B * B);
			for (int e = 0; e < n; e++) {
				const double px = (j + r.u()) * B, pz = (i + r.u()) * B; const float luck = (float)r.u(); Luck own(r.next());
				if (px < bx + .5 || pz < bz + .5 || px > bx + N * C - .5 || pz > bz + N * C - .5 || luck >= sample(much, px, pz)) continue;
				const int many = 1 + own.n(o.most);
				for (int c = 0; c < many; c++) {
					double x = px, z = pz; if (c) { x += own.bell() * o.wide; z += own.bell() * o.wide; }
					const int kind = o.kind + own.n(o.kinds); const double yaw = own.u(0, 2 * PI); double big = own.u(o.lo, o.hi); const double tint = own.u(o.tint0, o.tint1), no = own.u();
					if (!inside(x, z, .4)) continue;
					const int p = cell(x, z); if (shore[p] < .04f || off[p] < big * (q == 1 ? LITTLE[kind - SAPLING] : en.room)) continue;
					bool there = false; for (int a = -w; a <= w; a++) for (int b = -w; b <= w; b++) there |= busy[p + a * N + b] != 0;
					if (there || (c && q != 6 && walked && std::max(trod[p], carriage[p]) > .45f)) continue;      // the first asked `much`; those round it must not stray into the road
					if (keeps) for (int a = -w; a <= w; a++) for (int b = -w; b <= w; b++) busy[p + a * N + b] = 1;
					if (!mine(x, z)) continue;
					V3 up{0, 1, 0}; if (o.lie > 0) up = unit(up * (1 - o.lie) + way_up(x, z) * o.lie);
					const float h = en.high ? .42f + .80f * tall[p] : 1;      // the paint hears it too
					put(kind, yaw, big * h, up, x, ground_at(x, z) - o.sink, z, tint, no, en.high ? std::min(h, 2.f) : 0);
				}
			}
		}
	}
}

void Maker::road_stones() {                                          // small ones pressed into the road, larger ones pushed to its sides by wheels
	if (!driven) return;
	const int B = 2;
	for (int i = z0 / B; i < (z0 + 32) / B; i++) for (int j = x0 / B; j < (x0 + 32) / B; j++) {
		if (lateral[cell(j * B + 1, i * B + 1)] > 3.6f) continue;
		Luck r(640, i, j); const int n = r.poisson(17. * B * B);
		for (int k = 0; k < n; k++) {
			const double x = (j + r.u()) * B, z = (i + r.u()) * B, luck = r.u(), two = r.u(); Luck own(r.next()); const float s = sample(lateral, x, z); if (s > 2.15f) continue;
			const double f = .435 * dexp(-.5 * s * s / .3025) + (s > 1 ? .18 * smooth(1, 1.15f, s) : 0); if (luck > f / .45 || two > .28 + .5 * smooth(-.2f, .9f, (float)dsin((x - L.ox) * .9 + 2 * dsin((z - L.oz) * .37)))) continue;
			if (sample(shore, x, z) < .1f || (sample(rut, x, z) > .75f && own.u() < .6)) continue;
			const double big = std::min(std::max(dexp((s < 1 ? -3.05 : -2.7) + .42 * own.bell()), .022), .17); const int kind = PEBBLE + own.n(4); const double yaw = own.u(0, 2 * PI); put(kind, yaw, big, {0, 1, 0}, x, ground_at(x, z) - big * .12, z, own.u(.8, 1.2));
		}
	}
}

void Maker::brook_bits() {
	if (!wet && !boggy) return;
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
			} else if (bog[cell(x, z)] < .05f && luck < .45 * b + .35 * q + .30 * sample(bar, x, z)) {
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
			if (sample(shore, x, z) < .2f || (walked && std::max(sample(trod, x, z), std::max(sample(rut, x, z), .8f * sample(carriage, x, z))) > .5f) || (sample(sky, x, z) > .8f && luck < .6)) continue;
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
		more[q] = byte(bare[k]); more[q + 1] = byte(damp[k]); more[q + 2] = byte(occ[k] * (1 - .28f * turf[k] * tall[k])); more[q + 3] = byte(sky[k]);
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
		const Thing &t = things[i]; const float x = t.r.m[3] - ex, z = t.r.m[11] - ez; const int fine = (t.kind >= SORREL && t.kind < TOAD) || (t.kind >= LEAF && t.kind < PEBBLE) || t.kind >= MEADOW ? 4 : t.kind >= IVY && t.kind < SHELF ? 16 : 8;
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
		const Crowd c = crowds[k]; if (c.kind < STONE || c.kind >= IVY) continue;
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
	auto key = [&](const Tree *t) { return ((int)((t->z - z0) / 16) * 2 + (int)((t->x - x0) / 16)) * 256 + t->kind; };
	std::stable_sort(mine_.begin(), mine_.end(), [&](const Tree *a, const Tree *b) { return key(a) < key(b); });
	size_t keep = things.size(); int was = -1;
	for (const Tree *t : mine_) {
		const double x = t->x - L.ox, z = t->z - L.oz; auto one = [](double v) { return v - std::floor(v); }; const double a = one(x * 7.13 + z * 3.7), b = one(x * 3.31 - z * 5.9), no = t->kind / 255.;
		if (L.kin[t->kind].lies >= 0) { const Pose p = pose(*t); put(0, yaw_of(*t), t->big, p.y, t->x, p.at.y, t->z, a, b, no, 0); }
		else { const Stands s = stands(*t); put(0, s.yaw, t->big, s.up, t->x, s.y, t->z, a, b, no, one(s.yaw / (2 * PI))); }
		if (!t->seen) things.back().r.own[3] += 1;                // under other crowns: its picture goes before the far view begins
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
	F green((size_t)N * N), over4((size_t)(b + 4) * (b + 4)); EACH green[k] = clip01(grass[k] + (driven ? .8f * roadside[k] : 0.f) + .45f * sorrel[k] + .7f * sedge[k] + .35f * fern[k]) * (1 - .5f * moss[k]);
	EACH green[k] = std::max(.5f * green[k] * (1 - turf[k]), turf[k]);      // up to .5 single plants over brown ground, from there to 1 a meadow's turf closes
	for (int i = 0; i < b + 4; i++) for (int j = 0; j < b + 4; j++) over4[(size_t)i * (b + 4) + j] = four(H, i - 2, j - 2) - four(W, i - 2, j - 2);
	for (int i = 0; i < b; i++) for (int j = 0; j < b; j++) {
		size_t q = ((size_t)i * b + j) * 4; lay[q] = byte(four(dryleaf, i, j)); lay[q + 1] = byte(four(wetleaf, i, j)); lay[q + 2] = byte(four(moss, i, j)); lay[q + 3] = byte(four(gravel, i, j));
		spot[q] = byte(four(sky, i, j)); spot[q + 1] = byte(four(occ, i, j)); spot[q + 2] = byte(walked ? std::max(four(bare, i, j), four(packed, i, j)) : four(bare, i, j));
		float dry_ = 9; for (int u = i; u < i + 5; u++) for (int v = j; v < j + 5; v++) dry_ = std::min(dry_, over4[(size_t)u * (b + 4) + v]);
		spot[q + 3] = dry_ > .1f ? byte(four(green, i, j)) : byte(four(rush, i, j));      // on dry land: how green all low plants make the ground from afar, where single blades are no longer drawn
		size_t k = (size_t)(M - 2 + i * 4) * N + M - 2 + j * 4; run[q / 2] = (u8)((wet ? rx[k] * .5f + .5f : .5f) * 255); run[q / 2 + 1] = (u8)((wet ? rz[k] * .5f + .5f : .5f) * 255);
	}
	const float info[4] = {lo, hi, over, 0}; o.give(O_INFO, info, 16); o.give(O_HIGH, high); o.give(O_LAYERS, lay); o.give(O_SPOT, spot); o.give(O_RUN, run);
}

std::vector<u8> Maker::make(int what) {
	Out o;
	if (what & WHOLE) whole_out(o);
	if (what & CARDS) cards_out(o, what >> 4);
	if (what & (NEAR_ | FAR_OFF)) { ground(); ways(); stand(); stones(); piles(); greens(); }
	if (what & NEAR_) {
		for (const Tree &t : T) { const int v = (int)L.kin[t.kind].ivy; if (v < 0 || !mine(t.x, t.z)) continue; Luck r(t.luck, 5); if (r.u() > .4) continue; const Stands s = stands(t); const double a = r.u(.9, 1.1), b = r.u(); put(IVY + v, s.yaw, t.big, s.up, t.x, s.y, t.z, a, b); }
		grow(); road_stones(); brook_bits(); twigs(); near_out(o);
	}
	if (what & FAR_OFF) { trees_out(o); far_out(o); }
	std::vector<u8> all; i32 n = (i32)(o.dir.size() / 3), head = 4 + n * 12; all.resize(head + o.b.size()); memcpy(&all[0], &n, 4);
	for (i32 k = 0; k < n; k++) o.dir[k * 3 + 1] += head;
	memcpy(&all[4], o.dir.data(), o.dir.size() * 4); if (!o.b.empty()) memcpy(&all[head], o.b.data(), o.b.size());
	return all;
}
