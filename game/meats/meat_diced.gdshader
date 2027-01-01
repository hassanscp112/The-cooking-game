// The same chopped into many small chips, see Dice.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
#define MEAT
#define DICED
#include "res://cutting/food_look.gdshaderinc"
