// The prepared characters on phones. See night_character.gdshader.
shader_type spatial;
render_mode cull_back, unshaded;
#define PHONE
#include "night_character.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap;

void fragment() {
	vec4 c = texture(picture, UV);
	if (c.a < 0.5) {
		discard;
	}
	vec3 light = lamps(NORMAL, VIEW, INV_VIEW_MATRIX, shines(COLOR.a));
	ALBEDO = dyed(worn(c.rgb * COLOR.rgb, COLOR.a), SCREEN_UV) * sqrt(light * light + torches((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz)) + edges(NORMAL, VIEW);
}
