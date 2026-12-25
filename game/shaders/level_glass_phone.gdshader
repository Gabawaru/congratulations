// Windows, bottles, glasses, on phones. See level.gdshaderinc.
shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never;
#define PHONE
#include "level.gdshaderinc"

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 c = texture(picture, UV) * tint;
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	vec3 light = lamps(COLOR) * (0.35 + edge) + shine;
	ALBEDO = c.rgb * sqrt(light * light + torches(place, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz) * 0.12);
	ALPHA = clamp(c.a + edge * 0.35, 0.0, 1.0);
}
