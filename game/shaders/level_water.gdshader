// The pools: two layers of ripples that slide over each other. See level.gdshaderinc.
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, depth_draw_never;
#include "level.gdshaderinc"

varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float a = texture(picture, ground * 0.23 + vec2(TIME * 0.018, TIME * 0.011)).r;
	float b = texture(picture, ground * 0.31 - vec2(TIME * 0.014, TIME * 0.021)).r;
	float ripples = a * b * 2.2;
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 4.0);
	vec3 light = lamps(COLOR);
	ALBEDO = tint.rgb * 0.25;
	ROUGHNESS = 0.12;
	SPECULAR = 0.5;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((a - 0.4) * 0.22, 0.0, (b - 0.4) * 0.22, 0.0)).xyz);
	EMISSION = light * (tint.rgb * 0.35 + vec3(0.75, 0.95, 1.0) * (ripples * 0.55 + edge * 0.5));
	ALPHA = clamp(tint.a + ripples * 0.35 + edge * 0.45, 0.0, 0.92);
}
