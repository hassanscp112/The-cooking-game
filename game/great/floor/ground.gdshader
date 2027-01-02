// The forest floor: six piles of real things (earth, dry leaves, wet leaves, moss, gravel, mud), each with its height, so that whatever
// lies higher at a spot wins and edges are leaf by leaf. No tile is seen to repeat: every patch takes its piece of it from somewhere else.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;
#include "ground_body.gdshaderinc"
