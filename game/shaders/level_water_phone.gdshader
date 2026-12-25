// The pools on phones. See level_water.gdshader.
shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never;
#define PHONE
#include "level.gdshaderinc"

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float a = texture(picture, place.xz * 0.23 + vec2(TIME * 0.018, TIME * 0.011)).r;
	float b = texture(picture, place.xz * 0.31 - vec2(TIME * 0.014, TIME * 0.021)).r;
	float ripples = a * b * 2.2;
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 4.0);
	vec3 normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz + vec3((a - 0.4) * 0.22, 0.0, (b - 0.4) * 0.22));
	vec3 glint = vec3(0.0);
	for (int k = 0; k < 4; k++) {
		if (torch_at[k].w > 0.0) {
			vec3 from;
			float reach = torch_reach(k, place, from);
			vec3 back = reflect(-from, normal);
			glint += TORCH_COLOR * reach * (max(dot(normal, from), 0.0) * 0.25 * tint.rgb + pow(max(dot(back, normalize(CAMERA_POSITION_WORLD - place)), 0.0), 40.0) * 0.5);
		}
	}
	ALBEDO = lamps(COLOR) * (tint.rgb * 0.35 + vec3(0.75, 0.95, 1.0) * (ripples * 0.55 + edge * 0.5)) + glint;
	ALPHA = clamp(tint.a + ripples * 0.35 + edge * 0.45, 0.0, 0.92);
}
