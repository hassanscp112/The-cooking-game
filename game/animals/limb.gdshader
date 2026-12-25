// A part of an animal: it looks like all food (cutting/food_look.gdshaderinc), and it remembers what the fire did to every place of it.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
#define CRUST
#include "res://cutting/food_look.gdshaderinc"
