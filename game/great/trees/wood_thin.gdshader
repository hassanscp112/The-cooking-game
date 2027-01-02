shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, blend_mix, depth_draw_always;
// Stems as thin as a finger. The ink would draw a black line on both their sides and nothing of them would be left, so they are drawn after it, like leaves_near.gdshader (priority over 100). They throw no shade themselves.
#define AFTER_INK
#include "wood_body.gdshaderinc"
