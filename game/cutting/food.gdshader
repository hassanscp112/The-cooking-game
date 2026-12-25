// Food that can be cut anywhere. The skin is a painted picture as on everything else; a cut face is painted by place:
// where it sat in the whole vegetable decides what it shows, so every cut at every angle shows the right inside.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
#include "res://cutting/food_look.gdshaderinc"
