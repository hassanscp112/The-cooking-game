// Is a piece the same on every machine? same LAND_RAW X Z MANY : makes MANY x MANY pieces and prints one number for each, which must be equal everywhere. same.py writes LAND_RAW and runs both builds.
#include "maker.h"
#include <cstdio>
#include <chrono>
bool land_take(Land *l, int which, const u8 *b, size_t n);
int main(int c, char **v) {
	Land l; FILE *f = fopen(v[1], "rb"); i32 h[2]; while (fread(h, 4, 2, f) == 2) { std::vector<u8> b(h[1] + 1); if (fread(b.data(), 1, h[1], f) != (size_t)h[1]) return 1; land_take(&l, h[0], b.data(), h[1]); } fclose(f);
	int x = atoi(v[2]), z = atoi(v[3]), m = atoi(v[4]); double ms = 0;
	for (int i = 0; i < m; i++) for (int j = 0; j < m; j++) { auto t = std::chrono::steady_clock::now(); Maker k(l, x + j * 32, z + i * 32); std::vector<u8> o = k.make(3); ms += std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t).count(); u64 s = 1469598103934665603ull; for (u8 b : o) s = (s ^ b) * 1099511628211ull; printf("%d %d %016llx %zu\n", j, i, (unsigned long long)s, o.size()); }
	fprintf(stderr, "%.1f ms a piece\n", ms / (m * m)); return 0;
}
