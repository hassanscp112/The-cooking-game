// Everything green and every loose leaf. Light comes through leaves from behind, wind moves them by COLOR.b, and they give way to feet.
// INSTANCE_CUSTOM.x how bright, .y its own number (loose leaves: which of the sixteen), .z another one.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
#include "plant_body.gdshaderinc"
