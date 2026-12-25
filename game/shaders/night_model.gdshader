// The outfits that were not prepared, read from the original files: same light as the others (see
// night_character.gdshaderinc), one picture and one tint per material.
shader_type spatial;
render_mode cull_back, ambient_light_disabled, specular_disabled;
#include "night_character.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float hole = 0.5; // alpha below this is a hole

void fragment() {
	vec4 c = texture(picture, UV) * tint;
	ALBEDO = dyed(c.rgb, SCREEN_UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = hole;
	ROUGHNESS = 1.0;
	EMISSION = ALBEDO * lamps(NORMAL, VIEW, INV_VIEW_MATRIX, 0.0) + edges(NORMAL, VIEW);
}
