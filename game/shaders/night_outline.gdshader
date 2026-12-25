// Dark contour of the characters: back faces pushed out along the normal (see toon_outline.gdshader).
shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;

uniform float width = 0.0035;

void vertex() {
	VERTEX += normalize(NORMAL) * width / length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	ALBEDO = vec3(0.012, 0.008, 0.015);
}
