// What is far away: the same trees as near by, as pictures, fewer and fewer of them; and tables of the whole land for the ground under them.
#include "maker.h"

static const float EDGE[5] = {190, 560, 1200, 2400, 4800};           // metres: a level of squares draws from one to the next. The pieces near the eye (trees_out) draw to the first. Also in far.gd

static float tops(const Land &l, const Tree &t) { return l.kin[t.kind].tall * t.big; }

void Land::finish() {
	const int m = n / 4; const size_t A = (size_t)m * m; std::vector<float> top(A, 0.f), cover(A, 0.f), dark(A, 0.f), all(A, 1e-6f);
	for (const Tree &t : trees) {
		const Kin &k = kin[t.kind]; const float h = tops(*this, t), w = k.wide * t.big; if (w <= 0 || h < 3) continue;
		const float s = 1 / ((.60f * w) * (.60f * w)); const int e = (int)(w * 1.5f / 4) + 1, ci = (int)(t.z / 4), cj = (int)(t.x / 4);
		for (int i = std::max(ci - e, 0); i <= std::min(ci + e, m - 1); i++) for (int j = std::max(cj - e, 0); j <= std::min(cj + e, m - 1); j++) {
			const float x = j * 4 + 2 - t.x, z = i * 4 + 2 - t.z, d = (x * x + z * z) / (w * w); const size_t q = (size_t)i * m + j; const float v = k.close * fexp(-(x * x + z * z) * s);
			cover[q] += v; dark[q] += v * h * (t.kind >= 13 && t.kind <= 17 ? 1.f : t.kind >= 6 && t.kind <= 12 ? .6f : 0.f); all[q] += v * h;
			if (d < 1.2f) top[q] = std::max(top[q], h * (1 - .3f * d));
		}
	}
	std::vector<float> road(A, 0.f);
	for (const Way &v : ways) if (v.kind == 1) {
		const float dx = v.x1 - v.x0, dz = v.z1 - v.z0, l = std::max(dx * dx + dz * dz, 1e-6f); const int i0 = (int)(std::min(v.z0, v.z1) / 4) - 1, i1 = (int)(std::max(v.z0, v.z1) / 4) + 1, j0 = (int)(std::min(v.x0, v.x1) / 4) - 1, j1 = (int)(std::max(v.x0, v.x1) / 4) + 1;
		for (int i = std::max(i0, 0); i <= std::min(i1, m - 1); i++) for (int j = std::max(j0, 0); j <= std::min(j1, m - 1); j++) { float x = j * 4 + 2 - v.x0, z = i * 4 + 2 - v.z0; const float t = clip01((x * dx + z * dz) / l); x -= t * dx; z -= t * dz; float &o = road[(size_t)i * m + j]; o = std::max(o, clip01((4 - std::sqrt(x * x + z * z)) / 4)); }
	}
	far_h.resize(A); far_roof.resize(A * 4);
	for (int i = 0; i < m; i++) for (int j = 0; j < m; j++) {
		const size_t q = (size_t)i * m + j; float g = 0; int wet = 0; const float level = w[q];
		for (int a = 0; a < 4; a++) for (int b = 0; b < 4; b++) { const float v = h[(size_t)(i * 4 + a) * n + j * 4 + b]; g += v; wet += v < level; }
		g /= 16; if (wet > 6) g = level;
		far_h[q] = (float)(g * .01 + low - oy); const float sky = clip01(.14f + 1.15f * fexp(-2.1f / closed * cover[q])); u8 *o = &far_roof[q * 4];
		o[0] = (u8)std::min(top[q] * 6, 255.f); o[1] = (u8)((1 - sky) * 255); o[2] = (u8)(wet > 2 ? 128 + wet * 127 / 16 : 128 - 127 * road[q]); o[3] = (u8)(clip01(dark[q] / all[q]) * 255);
	}
	for (size_t k = 0; k < trees.size(); k++) {
		Tree &t = trees[k]; if (kin[t.kind].picture < .5f) { t.seen = 0; continue; }
		const int i = std::min((int)(t.z / 4), m - 1), j = std::min((int)(t.x / 4), m - 1); const float h_ = tops(*this, t); float least = 99;
		for (int a = std::max(i - 1, 0); a <= std::min(i + 1, m - 1); a++) for (int b = std::max(j - 1, 0); b <= std::min(j + 1, m - 1); b++) least = std::min(least, top[(size_t)a * m + b]);
		t.seen = h_ > top[(size_t)i * m + j] * .80f || least < 5;
	}
}

/// how far away a tree's picture is drawn: in the open the tallest are there longest. Ever fewer, so that no picture has more than some ten thousand
static float ends(const Land &l, const Tree &t) {
	const float u = (float)Luck(t.luck, 7).u(); const double rank = std::max(tops(l, t) > 20 ? u : .35f + .65f * u, .01f), two = std::sqrt(rank), eight = std::sqrt(std::sqrt(two));
	return std::min((float)(900 / (two * eight / std::sqrt(std::sqrt(eight)))), 4700.f);      // to the power of .594, out of roots, which every machine draws alike
}

void Maker::whole_out(Out &o) { o.give(W_HIGH, L.far_h); o.give(W_ROOF, L.far_roof); }

void Maker::cards_out(Out &o, int level) {
	const int many = 4 << level, tn = L.tiles(), ti = z0 / 32, tj = x0 / 32; std::vector<Row> rows; float lo = 1e9f, hi = -1e9f; auto one = [](double v) { return v - std::floor(v); };
	for (int i = std::max(ti, 0); i < std::min(ti + many, tn); i++) for (int j = std::max(tj, 0); j < std::min(tj + many, tn); j++) for (u32 k = L.tree_at[(size_t)i * tn + j]; k < L.tree_at[(size_t)i * tn + j + 1]; k++) {
		const Tree &t = L.trees[k]; if (!t.seen) continue;
		const float e = ends(L, t); if (e <= EDGE[level]) continue;
		const double x = t.x - L.ox, z = t.z - L.oz, yaw = t.turn ? (t.turn - 1) / 254. * 2 * PI : Luck(t.luck, 1).u(0, 2 * PI); const float y = (float)(land_at(t.x, t.z) - .06);
		Row r; memset(&r, 0, sizeof r); r.m[0] = r.m[5] = r.m[10] = t.big; r.m[3] = (float)x; r.m[7] = y; r.m[11] = (float)z; r.c[0] = e * .001f; r.c[1] = r.c[2] = r.c[3] = 1;
		r.own[0] = (float)one(x * 7.13 + z * 3.7); r.own[1] = (float)one(x * 3.31 - z * 5.9); r.own[2] = (float)(t.kind / 255.); r.own[3] = (float)one(yaw / (2 * PI));
		rows.push_back(r); lo = std::min(lo, y); hi = std::max(hi, y + tops(L, t));
	}
	const float info[4] = {lo, hi, (float)rows.size(), 0}; o.give(O_INFO, info, 16); o.give(TREE_ROWS, rows);
}
