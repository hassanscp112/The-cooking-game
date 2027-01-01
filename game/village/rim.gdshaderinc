// The rim of a leaf or a blade of grass. Cut off hard, what is thinner than a dot comes and goes: it twinkles. Only half there, it lets the sky through and a pale line runs round every
// leaf, because the leaves behind it are not drawn any more. So where four fine dots make one of the picture (look/pixel_view.gd) the rim is shared out among them: one dot after the
// other is there, only one of them in part, and the picture shows their middle.
uniform float soft = 0.2;                                     // so much blurrier than it could be: sharper ones twinkle in the wind
uniform vec2 rim = vec2(0.35, 0.49);                          // nothing is there below, all of it above
uniform float parts = 1.0;                                    // so many dots share it: 1 or 4

const float TURN[4] = float[](0.0, 2.0, 3.0, 1.0);

/// how much of it is there at this dot; nothing under 0.08
float there(float a, vec2 at_dot) {
	ivec2 p = ivec2(at_dot) % 2;
	return clamp(smoothstep(rim.x, rim.y, a) * parts - (parts > 1.5 ? TURN[p.x + 2 * p.y] : 0.0), 0.0, 1.0);
}
