// Something wrapped in dough: dumplings, filled pastry, a bun with something in it, a roll, or a flat piece of dough. Raw it is matt and floury, boiled or
// steamed a little like wax, so thin that its filling shows through, fried or baked it gets golden. A cut shows what is in it.
// It takes the same numbers as cutting/food.gdshader, so that knife, pan, coals and oven treat it like any other food.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
#include "res://dough/turnover_look.gdshaderinc"
