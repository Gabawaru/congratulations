// The outfits that were not prepared, on phones. See night_model.gdshader.
shader_type spatial;
render_mode cull_back, unshaded;
#define PHONE
#include "night_character.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float hole = 0.5; // alpha below this is a hole

void fragment() {
	vec4 c = texture(picture, UV) * tint;
	if (c.a < hole) {
		discard;
	}
	vec3 light = lamps(NORMAL, VIEW, INV_VIEW_MATRIX, 0.0);
	ALBEDO = dyed(c.rgb, SCREEN_UV) * sqrt(light * light + torches((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz)) + edges(NORMAL, VIEW);
}
