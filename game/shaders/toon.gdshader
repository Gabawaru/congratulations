// Toon shading for imported characters: two light bands, hard shadow edge, original texture.
shader_type spatial;
render_mode cull_back;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float alpha_scissor = 0.5;
uniform float shade_threshold : hint_range(-1.0, 1.0) = 0.3;
uniform float shade_strength : hint_range(0.0, 1.0) = 0.45;

void fragment() {
	vec4 c = texture(albedo_texture, UV) * albedo_color;
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float lit = step(shade_threshold, dot(NORMAL, LIGHT)) * step(0.5, ATTENUATION);
	DIFFUSE_LIGHT += mix(1.0 - shade_strength, 1.0, lit) * LIGHT_COLOR / PI;
}
