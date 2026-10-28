// Light outline: back faces pushed out along the normal, drawn flat (next_pass of toon.gdshader).
shader_type spatial;
render_mode cull_front, unshaded;

uniform vec4 outline_color : source_color = vec4(0.08, 0.05, 0.1, 1.0);
uniform float outline_width = 0.004;

void vertex() {
	VERTEX += NORMAL * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
