// Sums that come out the same to the last bit on every machine: no sin, exp or random of the system's own, no reordering by the compiler
// (built with -ffp-contract=off and without -ffast-math). Two friends, one on Windows and one on Linux, must stand in the same wood.
#pragma once
#include <cmath>
#include <cstdint>
#include <cstring>
#include <vector>
#include <algorithm>

typedef uint8_t u8; typedef uint16_t u16; typedef uint32_t u32; typedef uint64_t u64; typedef int16_t i16; typedef int32_t i32; typedef int8_t i8;

static const double PI = 3.14159265358979323846;

static inline float clampf(float x, float a, float b) { return x < a ? a : x > b ? b : x; }
static inline double clampd(double x, double a, double b) { return x < a ? a : x > b ? b : x; }
static inline float clip01(float x) { return x < 0 ? 0 : x > 1 ? 1 : x; }
static inline float smooth(float a, float b, float x) { float t = clip01((x - a) / (b - a)); return t * t * (3 - 2 * t); }
static inline double lerp(double a, double b, double t) { return a + (b - a) * t; }
static inline int floori(double x) { int i = (int)x; return i > x ? i - 1 : i; }

static inline double dexp(double x) {
	if (x < -40) return 0;
	double k = std::floor(x * 1.4426950408889634 + 0.5), r = x - k * 0.6931471805599453;
	double p = 1 + r * (1 + r * (1 / 2. + r * (1 / 6. + r * (1 / 24. + r * (1 / 120. + r * (1 / 720. + r * (1 / 5040.)))))));
	u64 b = (u64)((i32)k + 1023) << 52; double two; memcpy(&two, &b, 8);
	return p * two;
}
static inline float fexp(float x) { return (float)dexp(x); }

static inline double dsin(double x) {                                // within 1e-9
	double k = std::floor(x / (2 * PI) + 0.5); x -= k * 2 * PI;
	if (x > PI / 2) x = PI - x; else if (x < -PI / 2) x = -PI - x;
	double s = x * x;
	return x * (1 + s * (-1 / 6. + s * (1 / 120. + s * (-1 / 5040. + s * (1 / 362880. + s * (-1 / 39916800. + s / 6227020800.))))));
}
static inline double dcos(double x) { return dsin(x + PI / 2); }

static inline u64 mix(u64 z) { z += 0x9E3779B97F4A7C15ull; z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ull; z = (z ^ (z >> 27)) * 0x94D049BB133111EBull; return z ^ (z >> 31); }
static inline u64 mixed(u64 a, i32 b, i32 c) { return mix(mix(a * 0x9FB21C651E98DF25ull + (u32)b) ^ ((u64)(u32)c << 21) * 0xD6E8FEB86659FD93ull); }

/// luck that belongs to a place: ask it with the place's own numbers, never with the time or the order of things
struct Luck {
	u64 s;
	explicit Luck(u64 seed, i32 a = 0, i32 b = 0) : s(mixed(seed, a, b)) {}
	u64 next() { s += 0x9E3779B97F4A7C15ull; u64 z = s; z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ull; z = (z ^ (z >> 27)) * 0x94D049BB133111EBull; return z ^ (z >> 31); }
	double u() { return (next() >> 11) * (1.0 / 9007199254740992.0); }
	double u(double a, double b) { return a + (b - a) * u(); }
	int n(int many) { return (int)((next() >> 32) * (u64)many >> 32); }
	double bell();                                                   // mean 0, spread 1
	int poisson(double l) {
		if (l > 30) return std::max(0, (int)(l + std::sqrt(l) * bell() + .5));
		double p = u(), q = dexp(-l); int k = 0;
		while (p > q && k < 200) { p -= q; k++; q *= l / k; }
		return k;
	}
};
static inline double bell_of(u64 z) { return ((double)((z & 65535) + (z >> 16 & 65535) + (z >> 32 & 65535) + (z >> 48)) * (1 / 65536.) + 2 / 65536. - 2) * 1.7320508075688772; }
inline double Luck::bell() { return bell_of(next()); }

static inline u16 half(float f) {
	u32 b; memcpy(&b, &f, 4);
	u32 s = b >> 16 & 0x8000; i32 e = (i32)(b >> 23 & 255) - 112; u32 m = b & 0x7fffff;
	if (e <= 0) { if (e < -10) return s; m |= 0x800000; u32 t = 14 - e; u32 r = m >> t; if (m >> (t - 1) & 1) r++; return s | r; }
	if (e > 30) return s | 0x7bff;
	u32 r = (u32)e << 10 | m >> 13; if (m & 0x1000) r++;
	return s | r;
}

struct V3 { double x, y, z; };
static inline V3 operator+(V3 a, V3 b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
static inline V3 operator-(V3 a, V3 b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
static inline V3 operator*(V3 a, double k) { return {a.x * k, a.y * k, a.z * k}; }
static inline double dot(V3 a, V3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static inline V3 cross(V3 a, V3 b) { return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; }
static inline V3 unit(V3 a) { double l = std::sqrt(dot(a, a)); return a * (1 / std::max(l, 1e-9)); }
