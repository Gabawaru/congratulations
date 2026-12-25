// The characters prepared by addons/nuit_bake: one picture each. Vertex colour: the tint, and in
// alpha what the piece is and how much it shines by itself. See night_character.gdshaderinc.
shader_type spatial;
render_mode cull_back, ambient_light_disabled, specular_disabled;
#include "night_character.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap;

void fragment() {
	vec4 c = texture(picture, UV);
	ALBEDO = dyed(worn(c.rgb * COLOR.rgb, COLOR.a), SCREEN_UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 1.0;
	EMISSION = ALBEDO * lamps(NORMAL, VIEW, INV_VIEW_MATRIX, shines(COLOR.a)) + edges(NORMAL, VIEW);
}
