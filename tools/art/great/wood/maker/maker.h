// Makes one piece of the wood, 32 x 32 m: its ground to an eighth of a metre, what lies on it, what grows there. The laws are those of
// tools/art/great/floor/wood.py, line by line in the same order, but each asks only what is near, so a piece comes out the same whoever comes from where.
// Around the piece a margin of M cells is made too, and thrown away: it is there so that nothing ends at the edge.
#pragma once
#include "land.h"

static const int CM = 8;                                             // cells a metre
static const float C = 1.f / CM;
static const int S = 32 * CM, M = 40, N = S + 2 * M;                 // the piece, its margin, both
typedef std::vector<float> F;

// ---------------------------------------------------------------- tables

/// a soft round blur, reach 3 steps
static inline void blur(F &a, int nx, int nz, float sigma) {
	int r = std::max(1, (int)(3 * sigma + .5f));
	std::vector<float> k(r + 1); double s = 0;
	for (int i = 0; i <= r; i++) { k[i] = fexp(-.5f * i * i / (sigma * sigma)); s += i ? 2 * k[i] : k[i]; }
	for (float &x : k) x = (float)(x / s);
	F b(a.size()), row(nx + 2 * r);
	for (int z = 0; z < nz; z++) {
		const float *in = &a[(size_t)z * nx]; float *out = &b[(size_t)z * nx];
		for (int x = 0; x < r; x++) { row[x] = in[0]; row[nx + r + x] = in[nx - 1]; }
		memcpy(&row[r], in, nx * 4);
		const float *p = &row[r];
		for (int x = 0; x < nx; x++) out[x] = p[x] * k[0];
		for (int i = 1; i <= r; i++) { const float w = k[i], *l = p - i, *q = p + i; for (int x = 0; x < nx; x++) out[x] += (l[x] + q[x]) * w; }
	}
	for (int z = 0; z < nz; z++) {
		float *out = &a[(size_t)z * nx]; const float *p = &b[(size_t)z * nx];
		for (int x = 0; x < nx; x++) out[x] = p[x] * k[0];
		for (int i = 1; i <= r; i++) {
			const float w = k[i], *l = &b[(size_t)std::max(z - i, 0) * nx], *q = &b[(size_t)std::min(z + i, nz - 1) * nx];
			for (int x = 0; x < nx; x++) out[x] += (l[x] + q[x]) * w;
		}
	}
}

/// how many cells to the nearest one where `in` is set (1e9: none)
static inline void distances(const std::vector<u8> &in, int nx, int nz, F &out) {
	const int FAR_ = 30000;
	std::vector<int> g((size_t)nx * nz);
	for (int x = 0; x < nx; x++) g[x] = in[x] ? 0 : FAR_;
	for (int z = 1; z < nz; z++) for (int x = 0; x < nx; x++) g[z * nx + x] = in[z * nx + x] ? 0 : std::min(g[(z - 1) * nx + x] + 1, FAR_);
	for (int z = nz - 2; z >= 0; z--) for (int x = 0; x < nx; x++) g[z * nx + x] = std::min(g[z * nx + x], g[(z + 1) * nx + x] + 1);
	out.resize((size_t)nx * nz);
	std::vector<int> v(nx); std::vector<double> b(nx + 1);
	for (int z = 0; z < nz; z++) {
		const int *q = &g[(size_t)z * nx]; int k = -1;
		for (int x = 0; x < nx; x++) {
			if (q[x] >= FAR_) continue;
			double f = (double)q[x] * q[x] + (double)x * x, s = -1e18;
			while (k >= 0) { int y = v[k]; s = (f - ((double)q[y] * q[y] + (double)y * y)) / (2. * (x - y)); if (s <= b[k]) k--; else break; }
			if (k < 0) s = -1e18;
			v[++k] = x; b[k] = s; b[k + 1] = 1e18;
		}
		float *o = &out[(size_t)z * nx];
		if (k < 0) { for (int x = 0; x < nx; x++) o[x] = 1e9f; continue; }
		int j = 0;
		for (int x = 0; x < nx; x++) { while (b[j + 1] < x) j++; double d = x - v[j]; o[x] = (float)std::sqrt(d * d + (double)q[v[j]] * q[v[j]]); }
	}
}

static const double ROUND_WORLD = 300000;

/// noise that belongs to the place on the planet: a lucky number on each crossing of a net, each a soft hill. Mean 0, usual step 1, waves about `wide` metres
struct Net {
	double l; int all; u64 seed;
	Net(double wide, int s) : seed(1000003ull * s + 77) { l = wide * .577; all = (int)(ROUND_WORLD / l + .5); l = ROUND_WORLD / all; }
	float luck(int i, int j) const { i %= all; if (i < 0) i += all; j %= all; if (j < 0) j += all; return (float)(bell_of(mixed(seed, i, j)) * 2.087); }
};

/// out += much * noise, for nx x nz points that begin at (x, z) on the world, `step` metres apart
static void noise(F &out, int nx, int nz, double x, double z, double step, double wide, int seed, float much) {
	Net net(wide, seed);
	if (wide > step * 24) {                                          // wide waves need no small cells
		const int k = 8; int mx = nx / k + 3, mz = nz / k + 3; F t((size_t)mx * mz, 0.f);
		double gx = std::floor(x / (step * k)) * step * k, gz = std::floor(z / (step * k)) * step * k;      // the coarse points lie on the world too, or each piece would bend its noise its own way
		noise(t, mx, mz, gx, gz, step * k, wide, seed, much);
		std::vector<int> j(nx); std::vector<float> w(nx);
		for (int a = 0; a < nx; a++) { double q = (x + a * step - gx) / (step * k); j[a] = (int)q; w[a] = (float)(q - j[a]); }
		for (int b = 0; b < nz; b++) {
			double q = (z + b * step - gz) / (step * k); int i = (int)q; float v = (float)(q - i); const float *p = &t[(size_t)i * mx], *r = p + mx; float *o = &out[(size_t)b * nx];
			for (int a = 0; a < nx; a++) { int c = j[a]; o[a] += (p[c] * (1 - w[a]) + p[c + 1] * w[a]) * (1 - v) + (r[c] * (1 - w[a]) + r[c + 1] * w[a]) * v; }
		}
		return;
	}
	int j0 = floori(x / net.l) - 1, i0 = floori(z / net.l) - 1, mj = (int)(nx * step / net.l) + 6, mi = (int)(nz * step / net.l) + 6;
	F lat((size_t)mj * mi);
	for (int i = 0; i < mi; i++) for (int j = 0; j < mj; j++) lat[(size_t)i * mj + j] = net.luck(i0 + i, j0 + j) * much;
	std::vector<int> c(nx); F w((size_t)nx * 4), line(mj);
	for (int a = 0; a < nx; a++) { double q = (x + a * step) / net.l; int k = floori(q); c[a] = k - 1 - j0; spline(q - k, &w[a * 4]); }
	for (int b = 0; b < nz; b++) {
		double q = (z + b * step) / net.l; int k = floori(q); float v[4]; spline(q - k, v); const float *p = &lat[(size_t)(k - 1 - i0) * mj];
		for (int j = 0; j < mj; j++) line[j] = p[j] * v[0] + p[j + mj] * v[1] + p[j + 2 * mj] * v[2] + p[j + 3 * mj] * v[3];
		float *o = &out[(size_t)b * nx];
		for (int a = 0; a < nx; a++) { const float *e = &line[c[a]], *u = &w[a * 4]; o[a] += e[0] * u[0] + e[1] * u[1] + e[2] * u[2] + e[3] * u[3]; }
	}
}

// ---------------------------------------------------------------- what comes out

enum Kind { FERN, SAPLING = FERN + 4, SEDGE = SAPLING + 7, SORREL = SEDGE + 3, GRASS = SORREL + 4, TOAD = GRASS + 4, TWIG = TOAD + 3, LEAF = TWIG + 3, PEBBLE = LEAF + 4, STONE = PEBBLE + 4, ROOTS = STONE + 7, LOG = ROOTS + 12, IVY = LOG + 2, SHELF = IVY + 3,
	MEADOW = SHELF + 2, TURF = MEADOW + 3, HAIR = TURF + 2, REED = HAIR + 2, FLOWER = REED + 2, KINDS = FLOWER + 4 };      // from MEADOW on: what grows where the sky is open
struct Row { float m[12], c[4], own[4]; };
struct Thing { int kind; Row r; };

struct Out {                                                         // a file in memory: [how many parts, (name, from, bytes) ...], then the parts
	std::vector<u8> b; std::vector<i32> dir;
	void give(int name, const void *p, size_t bytes) { dir.push_back(name); dir.push_back((i32)b.size()); dir.push_back((i32)bytes); size_t a = b.size(); b.resize(a + ((bytes + 3) & ~(size_t)3)); if (bytes) memcpy(&b[a], p, bytes); }
	template <class A> void give(int name, const std::vector<A> &v) { give(name, v.data(), v.size() * sizeof(A)); }
};
enum Part { INFO = 1, LAYERS, MORE, HIGH, MOSS, MOSS_AT, CROWDS, SUBS, ROWS, TREES, TREE_ROWS, O_HIGH, O_LAYERS, O_SPOT, O_RUN, O_INFO, STEMS, W_HIGH, W_ROOF };

struct Maker {
	const Land &L; int x0, z0;                                       // the piece's corner on the land
	int bx, bz;                                                      // the corner with its margin
	double wx, wz;                                                   // and on the world, the middle of the first cell
	F H, W, shore, full, bog, rush, bend, trod, camp, sky, open1, litter, moss, bare, bar, gravel, old_, damp, occ, beside, foot, hollow, slope, dry, dryleaf, wetleaf, carriage, rut, crown, packed, off, lateral, fern, sorrel, grass, young, sedge, roadside, toads, turf, tall;      // turf: a meadow's closed green; tall: how high it stands
	std::vector<u8> busy; std::vector<Thing> things; bool wet = false, boggy = false, walked = false, driven = false;
	std::vector<Tree> T;                                             // all trees whose crowns reach here
	Maker(const Land &l, int x, int z) : L(l), x0(x), z0(z), bx(x - M / CM), bz(z - M / CM), wx(l.world_x + bx + C / 2), wz(l.world_z + bz + C / 2) {}

	void add_noise(F &a, double wide, int seed, float much) { noise(a, N, N, wx, wz, C, wide, seed, much); }
	F noised(double wide, int seed, float much = 1) { F a((size_t)N * N, 0.f); add_noise(a, wide, seed, much); return a; }
	float cx(int j) const { return bx + (j + .5f) * C; }
	float cz(int i) const { return bz + (i + .5f) * C; }

	float sample(const F &t, double x, double z) const {
		double i = std::min(std::max((z - bz) * CM - .5, 0.), N - 1.001), j = std::min(std::max((x - bx) * CM - .5, 0.), N - 1.001);
		int a = (int)i, b = (int)j; float u = (float)(i - a), v = (float)(j - b); const float *p = &t[(size_t)a * N + b];
		return (p[0] * (1 - v) + p[1] * v) * (1 - u) + (p[N] * (1 - v) + p[N + 1] * v) * u;
	}
	int cell(double x, double z) const { int i = (int)((z - bz) * CM), j = (int)((x - bx) * CM); return i * N + j; }
	bool inside(double x, double z, double e = 0) const { return x > bx + e && z > bz + e && x < bx + N * C - e && z < bz + N * C - e; }
	bool mine(double x, double z) const { return x >= x0 && z >= z0 && x < x0 + 32 && z < z0 + 32; }

	/// a coarse table of the land, soft between its points, for n x n cells that begin at the corner (x, z)
	template <class A> void coarse(const std::vector<A> &t, float metres, F &o, float scale, int n, int x, int z, int stride = 1, int part = 0) const {
		int m = (int)(L.n / metres); o.resize((size_t)n * n);
		std::vector<int> j(n); F v(n);
		for (int a = 0; a < n; a++) { float q = (x + (a + .5f) * C) / metres - .5f; int k = floori(q); v[a] = q - k; j[a] = k; }
		auto g = [&](int i, int k) { i = std::min(std::max(i, 0), m - 1); k = std::min(std::max(k, 0), m - 1); return t[((size_t)i * m + k) * stride + part] * scale; };
		int lo = j[0], hi = j[n - 1] + 2; F p(hi - lo), q(hi - lo); int was = -99999;
		for (int b = 0; b < n; b++) {
			float y = (z + (b + .5f) * C) / metres - .5f; int k = floori(y); float u = y - k;
			if (k != was) { for (int c = lo; c < hi; c++) { p[c - lo] = g(k, c); q[c - lo] = g(k + 1, c); } was = k; }
			float *out = &o[(size_t)b * n];
			for (int a = 0; a < n; a++) { int c = j[a] - lo; out[a] = (p[c] * (1 - v[a]) + p[c + 1] * v[a]) * (1 - u) + (q[c] * (1 - v[a]) + q[c + 1] * v[a]) * u; }
		}
	}
	/// the land's own ground, for nx x nz points. Centimetres above the number 0, so that no digit is lost
	void land_ground(F &o, int nx, int nz, double x, double z, double step) const {
		o.resize((size_t)nx * nz); std::vector<int> c(nx); F w((size_t)nx * 4);
		for (int a = 0; a < nx; a++) { double q = x + a * step - .5; int k = floori(q); c[a] = k - 1; spline(q - k, &w[a * 4]); }
		int lo = c[0], m = c[nx - 1] + 4 - lo; F line(m);
		for (int b = 0; b < nz; b++) {
			double q = z + b * step - .5; int k = floori(q); float v[4]; spline(q - k, v);
			for (int j = 0; j < m; j++) line[j] = L.at(L.h, L.n, k - 1, lo + j) * v[0] + L.at(L.h, L.n, k, lo + j) * v[1] + L.at(L.h, L.n, k + 1, lo + j) * v[2] + L.at(L.h, L.n, k + 2, lo + j) * v[3];
			for (int a = 0; a < nx; a++) { const float *e = &line[c[a] - lo], *u = &w[a * 4]; o[(size_t)b * nx + a] = e[0] * u[0] + e[1] * u[1] + e[2] * u[2] + e[3] * u[3]; }
		}
	}

	// ---- the order of wood.py
	void ground();
	void ways();
	void lying();                                                    // fallen trunks, their pits and what lives on them
	void stand();                                                    // trees, their feet and roots, the light their crowns leave
	void stones();
	void piles();                                                    // what the floor is made of
	void greens(); void grow();
	void road_stones();
	void brook_bits();
	void twigs();
	void trees_out(Out &o);
	void near_out(Out &o);
	void far_out(Out &o);

	double ground_at(double x, double z) const { return sample(H, x, z); }
	V3 way_up(double x, double z, double e = .15) const { return unit({ground_at(x - e, z) - ground_at(x + e, z), 2 * e, ground_at(x, z - e) - ground_at(x, z + e)}); }
	void put(int kind, double yaw, double big, V3 up, double x, double y, double z, double a, double b = 0, double c = 0, double d = 0);
	void stamp(double x, double z, double r);
	double land_at(double x, double z) const {                       // the land's own ground at one place, metres in the engine's height
		double a = x - .5, b = z - .5; int j = floori(a), i = floori(b); float u[4], v[4]; spline(a - j, u); spline(b - i, v); double s = 0;
		for (int p = 0; p < 4; p++) for (int q = 0; q < 4; q++) s += (double)v[p] * u[q] * L.at(L.h, L.n, i - 1 + p, j - 1 + q);
		return s * .01 + L.low - L.oy;
	}
	struct Pose { V3 x, y, z, at; double big; };                     // how something lies: along, up, across, its middle
	Pose pose(const Tree &t) const;
	struct Stands { double yaw, y; V3 up; };
	Stands stands(const Tree &t) const;
	std::vector<u8> make(int what);
	void whole_out(Out &o);                                          // distance.cpp
	void cards_out(Out &o, int level);
};

enum What { NEAR_ = 1, FAR_OFF = 2, WHOLE = 4, CARDS = 8 };      // CARDS + 16 * level: pictures of trees for a square of 128 m << level
