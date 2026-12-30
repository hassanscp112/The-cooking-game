// Willow strands: drawn after the ink, because a black line round each of a hundred strands makes a black tree.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_always;

#define AFTER_INK
#include "leaf.gdshaderinc"
