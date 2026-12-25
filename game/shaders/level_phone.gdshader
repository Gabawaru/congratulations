// Walls, floors and props. See level_solid.gdshaderinc.
shader_type spatial;
render_mode cull_back, unshaded;
#define PHONE
#include "level.gdshaderinc"
#include "level_solid.gdshaderinc"
