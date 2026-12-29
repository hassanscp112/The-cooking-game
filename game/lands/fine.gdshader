// The same as plant.gdshader for thin things full of holes (dry grass, twigs): no ink line round every blade, because it is drawn after the picture of the depth
// that the ink reads is taken. It still hides what is behind it.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_disabled, shadows_disabled;

#define FINE
#include "plant.gdshaderinc"
