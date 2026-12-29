// The crust of plates and the water on it, for everything that wants to know where the salt stands dry
uniform sampler2D net : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;      // how high (r), how it slopes (g, b), a number for each plate (a)
uniform float wet = 0.5;                                     // 0: dry, 0.5: the low half stands under water, 1: all of it but the highest ridges, 1.25: one mirror
const float NET_WIDE = 40.0;                                 // WIDE in tools/art/lands/salt_net.py
const float HIGH = 0.075;                                    // HIGH there: metres
const float SPREADS = 0.16;                                  // metres between the lowest and the highest plates
const float HOLE_DEEP = 2.6;                                 // metres at 1 in holes.png

vec4 crust_at(vec2 p, float far, vec3 look) {
	return texture(net, p / NET_WIDE);
}
