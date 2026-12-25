// A loaf, a bun, a samoon, see loaf.gd: food for the knife, but its skin and its crumb are worked out from what happened to it in the oven
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx, cull_back;
#define LOAF
#include "res://cutting/food_look.gdshaderinc"
