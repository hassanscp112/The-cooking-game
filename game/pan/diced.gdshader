// Chopped food while it is in a pan: the same food, only its chips lie spread over the iron. See chips.gdshaderinc
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
#define DICED
#define IN_PAN
#include "res://cutting/food_look.gdshaderinc"
