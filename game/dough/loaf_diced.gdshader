// The same bread cut into many small pieces, see cutting/diced.gdshader
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx, cull_back;
#define LOAF
#define DICED
#include "res://cutting/food_look.gdshaderinc"
