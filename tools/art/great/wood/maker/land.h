// What is saved of a land (land.py), unpacked: everything the maker may ask. Metres from the land's north-west corner, x east, z south.
#pragma once
#include "sums.h"

struct Tree { float x, z, big; u8 kind, turn, seen = 1, short_ = 0; u32 luck; float thick; };      // turn 0: as luck has it, else 1 to 255 for once round. seen: its crown sees the sky, so it is there from far away too. short_: its long roots would lie across the road, so it has none
/// what a kind of tree is like: how high, how thick, how wide its crown, how close; which roots and which ivy the floor lays round it (-1: none); how much cushion of moss; how far
/// it is lifted where it stands at the water; which of the lying ones it is; whether it has a picture for far away (1)
struct Kin { float tall, thick, wide, close, roots, ivy, cushion, lift, lies, picture; };
struct Alive { int kind; float m[9], o[3], own[4]; };                 // something that lives on a fallen trunk, in the trunk's own measures
struct Lie { float half; std::vector<float> s, low, mid; std::vector<Alive> life; };      // how deep its underside hangs along its length
struct Foot { float out[16], high[16], along; };                      // where its foot is widest, in 16 directions (0: its own x, 4: its own z), and how much it leans with the slope (bushes do, 0 to 1)
struct Way { float x0, z0, x1, z1; u8 kind; };                       // kind 0: a path of feet, 1: a road with two ruts
struct Place { float x, z; };

struct Land {
	static const int T = 32;
	int n = 0;                                                       // metres a side
	int got = 0;                                                     // squares of ground taken so far
	double world_x = 0, world_z = 0;                                 // its corner on the whole world, for noise that knows no lands
	double ox = 0, oz = 0, oy = 0;                                   // the engine's zero, on the land
	float low = 0;                                                   // height of the number 0
	float closed = 1;                                                // the crowns' cover in the middle of the wood
	std::vector<u16> h, w;                                           // ground every metre, centimetres; level of the water every 4 m
	std::vector<u8> damp, bog;                                       // every 4 m
	std::vector<i8> bend; std::vector<u8> rush; std::vector<i8> run; // every 2 m: inside (+) or outside of a bend, how much it rushes, which way it runs
	std::vector<Kin> kin; std::vector<Lie> lies; std::vector<Foot> rims;
	std::vector<Tree> trees; std::vector<u32> tree_at;               // by tiles of 32 m
	std::vector<Way> ways; std::vector<std::vector<u32>> way_at;
	std::vector<Place> places;                                       // kept free: camps
	std::vector<std::vector<std::pair<float, float>>> feet;          // per kind of tree: where its wood stands on the ground
	std::vector<float> stone_low;                                    // how deep the lowest point of each stone lies under its middle
	std::vector<float> far_h; std::vector<u8> far_roof;              // for the far view, every 4 m (distance.cpp): ground or water, and r how high the crowns stand (1/6 m), g how much they cover, b over 128 water, under it road, a dark kinds of trees
	std::vector<u8> watery;                                          // by tiles: is there any water within reach

	void finish();                                                   // all parts are there
	int tiles() const { return n / T; }
	float at(const std::vector<u16> &a, int m, int i, int j) const { i = std::min(std::max(i, 0), m - 1); j = std::min(std::max(j, 0), m - 1); return a[(size_t)i * m + j]; }
};

static inline void spline(double t, float *w) {                      // a soft hill round each number: the ground has no kink anywhere
	double u = 1 - t;
	w[0] = (float)(u * u * u / 6); w[1] = (float)((3 * t * t * t - 6 * t * t + 4) / 6); w[2] = (float)((3 * u * u * u - 6 * u * u + 4) / 6); w[3] = (float)(t * t * t / 6);
}
