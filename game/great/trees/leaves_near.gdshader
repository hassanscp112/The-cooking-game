shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, cull_disabled, blend_mix, depth_draw_always;
// Sprays near the eye. The ink (look/ink.gdshader, priority 100) would draw a black line round every single leaf, so these are drawn after it: give the material a priority over 100.
// Things drawn so late throw no shade: that is done by a plainer shape (grove.gd).
#define AFTER_INK
#include "leaves_body.gdshaderinc"
