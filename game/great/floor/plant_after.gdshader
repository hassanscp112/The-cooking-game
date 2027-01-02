// Little trees: drawn after the ink, which puts a black line round every leaf and makes a stalk as thin as a finger nothing but black.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled, blend_mix, depth_draw_always;
#define AFTER_INK
#include "plant_body.gdshaderinc"
