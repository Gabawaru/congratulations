// Tokens and batteries (scripts/nuit/pickups.gd): they turn on themselves, and carry their own light so
// that they are seen from far in the dark. Colour: the vertices'; its alpha: how much it glints.
shader_type spatial;
render_mode unshaded, shadows_disabled;

void vertex() {
	float t = TIME * 1.8 + MODEL_MATRIX[3].x * 1.3 + MODEL_MATRIX[3].z;
	mat2 turn = mat2(vec2(cos(t), sin(t)), vec2(-sin(t), cos(t)));
	VERTEX.xz = turn * VERTEX.xz;
	NORMAL.xz = turn * NORMAL.xz;
	VERTEX.y += sin(t * 1.3) * 0.035;
}

void fragment() {
	float front = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float glint = pow(clamp(dot(NORMAL, normalize(VIEW + vec3(0.45, 0.7, 0.0))), 0.0, 1.0), 28.0);
	ALBEDO = COLOR.rgb * (0.4 + 0.75 * front) + vec3(0.75, 0.72, 0.65) * glint * COLOR.a;
}
