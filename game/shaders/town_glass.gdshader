// The windows of the rooms one can walk into: hardly there from the front, the sky on their edge.
shader_type spatial;
render_mode cull_disabled, unshaded, fog_disabled, depth_draw_never;
#include "town.gdshaderinc"

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_ = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	vec3 eye = normalize(CAMERA_POSITION_WORLD - place);
	float edge = 1.0 - abs(dot(normalize(out_), eye));
	vec3 to = place + reflect(-eye, normalize(out_)) * 6.0;
	float streak = smoothstep(0.42, 0.5, abs(fract((to.x + to.y * 0.6 + to.z) * 0.13) - 0.5));
	ALBEDO = COLOR.rgb * (town_sky * 1.4 + 0.05);
	ALPHA = 0.07 + 0.45 * edge * edge * edge + 0.07 * streak * (1.0 - town_night.x);
}
