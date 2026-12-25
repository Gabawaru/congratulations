// Windows, bottles, glasses. See level.gdshaderinc.
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, depth_draw_never;
#include "level.gdshaderinc"

void fragment() {
	vec4 c = texture(picture, UV) * tint;
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	ALBEDO = c.rgb * 0.3;
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
	EMISSION = c.rgb * (lamps(COLOR) * (0.35 + edge) + shine);
	ALPHA = clamp(c.a + edge * 0.35, 0.0, 1.0);
}
