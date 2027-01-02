// Stems as thin as a finger: drawn after the ink, which would leave nothing of them but two black lines. They throw no shade themselves.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, blend_mix, depth_draw_always;
#define AFTER_INK
#include "tree_wood_body.gdshaderinc"
