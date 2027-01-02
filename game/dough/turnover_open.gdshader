// A sheet of dough while hands close it over its filling, see dough/turnovers.gd
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled;
#define OPEN
#include "res://dough/turnover_look.gdshaderinc"
