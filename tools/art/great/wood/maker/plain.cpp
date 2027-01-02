// The maker as plain functions: python's ctypes calls them for the checks (beside.py), gd.cpp for the game.
#include "maker.h"
#ifdef _WIN32
#define OUTSIDE extern "C" __declspec(dllexport)
#else
#define OUTSIDE extern "C" __attribute__((visibility("default")))
#endif

/// land.py saves only how each number differs from what its neighbours let one expect, all low bytes and then all high ones
static void untold(const u8 *b, int m, u16 *o, int wide) {
	const size_t all = (size_t)m * m; std::vector<u16> up(m, 0);
	for (int i = 0; i < m; i++) { u16 along = 0; for (int j = 0; j < m; j++) { size_t k = (size_t)i * m + j; u16 u = (u16)(b[k] | b[all + k] << 8), d = (u16)((u >> 1) ^ (u16)-(u & 1)); up[j] = (u16)(up[j] + d); along = (u16)(along + up[j]); o[(size_t)i * wide + j] = along; } }
}

/// which: see land.py. The bytes are copied
bool land_take(Land *l, int which, const u8 *b, size_t n) {
	auto into = [&](auto &v) { typedef typename std::decay<decltype(v[0])>::type A; v.resize(n / sizeof(A)); memcpy(v.data(), b, v.size() * sizeof(A)); };
	switch (which) {
		case 0: { double d[8]; memcpy(d, b, sizeof d); l->n = (int)d[0]; l->world_x = d[1]; l->world_z = d[2]; l->ox = d[3]; l->oz = d[4]; l->oy = d[5]; l->low = (float)d[6]; l->closed = (float)d[7]; break; }
		case 1: into(l->h); break;
		case 21: {                                                   // as it lies in the file: one square of 512 m after the other
			const int q = 512, r = l->n / q; if (l->h.empty()) { l->h.resize((size_t)l->n * l->n); l->got = 0; }
			if (l->got < r * r && n == (size_t)q * q * 2) untold(b, q, &l->h[(size_t)(l->got / r) * q * l->n + l->got % r * q], l->n);
			l->got++; break; }
		case 22: { int m = l->n / 4; l->w.resize((size_t)m * m); if (n == (size_t)m * m * 2) untold(b, m, l->w.data(), m); break; }
		case 2: into(l->w); break;
		case 3: into(l->damp); break;
		case 4: into(l->bog); break;
		case 5: into(l->bend); break;
		case 6: into(l->rush); break;
		case 7: into(l->run); break;
		case 8: into(l->watery); break;
		case 9: {                                                    // trees: how many in each tile, then x, z (1/16 m in the tile), kind, size, turn. The kinds (14) must be there already
			int t = l->tiles() * l->tiles(); std::vector<u16> many(t); memcpy(many.data(), b, t * 2); size_t at = t * 2, all = 0, k = 0; for (u16 m : many) all += m; if (n < at + all * 7) return false;
			l->tree_at.assign(1, 0); l->trees.clear(); l->trees.reserve(all); const u8 *X = b + at, *Z = X + all * 2, *K = Z + all * 2, *B = K + all, *R = B + all;
			for (int a = 0; a < t; a++) {
				for (int q = 0; q < many[a]; q++, k++) { u16 x, z; memcpy(&x, X + k * 2, 2); memcpy(&z, Z + k * 2, 2); if (K[k] >= l->kin.size()) continue; Tree e; e.x = (a % l->tiles()) * 32 + (x + .5f) / 16; e.z = (a / l->tiles()) * 32 + (z + .5f) / 16; e.kind = K[k]; e.turn = R[k]; e.big = .25f + B[k] * .01f; e.thick = l->kin[e.kind].thick * e.big; e.luck = (u32)mixed(91, a * 512 + x, z * 16 + K[k]); l->trees.push_back(e); }
				l->tree_at.push_back((u32)l->trees.size());
			}
			break; }
		case 10: {                                                   // ways: x0, z0, x1, z1, kind
			int t = l->tiles(); l->ways.clear(); l->way_at.assign((size_t)t * t, {}); const float *f = (const float *)b;
			for (size_t k = 0; k + 20 <= n; k += 20, f += 5) { Way w; float v[5]; memcpy(v, f, 20); w.x0 = v[0]; w.z0 = v[1]; w.x1 = v[2]; w.z1 = v[3]; w.kind = v[4] > .5f; int i = (int)(w.z0 / 32), j = (int)(w.x0 / 32); if (i >= 0 && j >= 0 && i < t && j < t) l->way_at[(size_t)i * t + j].push_back((u32)l->ways.size()); l->ways.push_back(w); }
			break; }
		case 11: { l->places.resize(n / 8); memcpy(l->places.data(), b, n / 8 * 8); break; }
		case 12: {                                                   // feet: for each kind how many points, then the points, centimetres
			size_t m = l->kin.size(); std::vector<i32> many(m); memcpy(many.data(), b, m * 4); const u8 *p = b + m * 4; l->feet.assign(m, {}); for (size_t k = 0; k < m; k++) for (int q = 0; q < many[k]; q++, p += 4) { i16 v[2]; memcpy(v, p, 4); l->feet[k].push_back({v[0] * .01f, v[1] * .01f}); }
			break; }
		case 14: { i32 m; memcpy(&m, b, 4); l->kin.resize(m); memcpy(l->kin.data(), b + 4, m * sizeof(Kin)); break; }
		case 15: {
			std::vector<float> v(n / 4); memcpy(v.data(), b, v.size() * 4); l->lies.clear(); size_t k = 0;
			while (k + 3 <= v.size()) {
				Lie e; int m = (int)v[k], lives = (int)v[k + 1]; e.half = v[k + 2]; k += 3; for (int q = 0; q < m; q++, k += 3) { e.s.push_back(v[k]); e.low.push_back(v[k + 1]); e.mid.push_back(v[k + 2]); }
				for (int q = 0; q < lives; q++, k += 17) { Alive a; a.kind = (int)v[k]; memcpy(a.m, &v[k + 1], 36); memcpy(a.o, &v[k + 10], 12); memcpy(a.own, &v[k + 13], 16); e.life.push_back(a); }
				l->lies.push_back(e);
			}
			break; }
		case 13: into(l->stone_low); break;
		case 20: { for (size_t k = 0; k + 4 <= n; k += 4) { u32 i; memcpy(&i, b + k, 4); if (i < l->trees.size()) l->trees[i].short_ = 1; } break; }      // trees without long roots
		case 23: l->rims.resize(n / sizeof(Foot)); memcpy(l->rims.data(), b, l->rims.size() * sizeof(Foot)); break;      // as many as there are kinds
		case 99: l->finish(); break;                                   // that was all
		default: return false;
	}
	return true;
}

OUTSIDE Land *wood_land() { return new Land(); }
OUTSIDE void wood_take(Land *l, int which, const u8 *b, size_t n) { land_take(l, which, b, n); }
OUTSIDE u8 *wood_make(const Land *l, int x, int z, int what, size_t *n) { Maker m(*l, x, z); std::vector<u8> v = m.make(what); *n = v.size(); u8 *o = (u8 *)malloc(v.size()); memcpy(o, v.data(), v.size()); return o; }
OUTSIDE void wood_done(u8 *p) { free(p); }
