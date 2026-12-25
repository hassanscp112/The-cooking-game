// The same food chopped into many small chips that are still one thing, see Dice.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
#define DICED
#include "res://cutting/food_look.gdshaderinc"
