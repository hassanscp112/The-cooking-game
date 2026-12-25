// A boiled egg, see boiled_egg.gd. Like all food that can be cut, but with a yolk in it
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
#define YOLK
#include "res://cutting/food_look.gdshaderinc"
