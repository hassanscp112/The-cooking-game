// And near: drawn after the ink (priority over 100), which would put a black line round every one of them. So they throw no shade themselves.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled, blend_mix, depth_draw_always;
#define AFTER_INK
#include "tree_leaves_body.gdshaderinc"
