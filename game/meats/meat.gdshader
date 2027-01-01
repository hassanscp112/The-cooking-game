// A piece of meat from meats/: what is in it is known for every place, see meat.gdshaderinc.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
#define MEAT
#include "res://cutting/food_look.gdshaderinc"
