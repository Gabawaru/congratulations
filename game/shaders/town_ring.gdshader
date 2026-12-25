// The other shore, all round: four strips of dark buildings whose windows light up at night.
shader_type spatial;
render_mode cull_disabled, unshaded, fog_disabled, depth_draw_never;

uniform sampler2D strips : source_color, filter_linear_mipmap, repeat_enable;
global uniform vec4 town_haze;
global uniform vec4 town_night;
global uniform vec3 town_sky;

void fragment() {
	vec4 p = texture(strips, UV);
	float mask = step(0.02, max(p.r, max(p.g, p.b)) + p.a * 0.02);
	vec3 wall = mix(town_haze.rgb * 0.78 + town_sky * 0.04, p.rgb * 0.5 + town_haze.rgb * 0.3, 0.25);
	ALBEDO = mix(wall, p.rgb * 1.3, p.a * town_night.x);
	ALPHA = clamp(COLOR.a, 0.0, 1.0) * mask;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
}
