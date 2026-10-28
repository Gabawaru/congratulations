// Light outline: back faces pushed out along the normal, drawn flat (next_pass of toon.gdshader).
shader_type spatial;
render_mode cull_front, unshaded;

uniform vec4 outline_color : source_color = vec4(0.08, 0.05, 0.1, 1.0);
uniform float outline_width = 0.004;

// Skinning leaves NORMAL scaled by the bones (x100 on some imported rigs): normalised, and the
// node's own scale divided out, the outline is outline_width metres on every model.
void vertex() {
	VERTEX += normalize(NORMAL) * outline_width / length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
