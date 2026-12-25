// Leaves, hedges, wire fences: one picture (feuilles) cut out by its alpha. See town.gdshaderinc.
shader_type spatial;
render_mode cull_disabled, unshaded, fog_disabled;
#include "town.gdshaderinc"

uniform sampler2D leaves : source_color, filter_linear_mipmap, repeat_disable;

void vertex() {
	ivec2 code = unpack(COLOR.a);
	layer = code.x;
	mode = code.y;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_ = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	vec4 p = texture(leaves, UV);
	vec4 a = texture(lamp_map, UV2);
	float s = texture(sky_map, UV2).r;
	vec3 light = lamps(a.rgb) * (mode == IN ? 1.0 : town_night.x) + 4.0 * (a.a * a.a * town_sun + s * s * town_sky);
	vec3 n = normalize(out_);
	light = sqrt(light * light + torches(n) * 0.6);
	vec3 own = p.rgb * COLOR.rgb;
	if (UV.x < 0.5 || UV.y < 0.5) { // a leaf, not a fence nor a flower: darker underneath, some snow above
		if (!FRONT_FACING) {
			light *= 0.7;
		} else if (mode == OUT) {
			own = mix(own, snowed(own, n), 0.6);
		}
	}
	if (UV.x > 0.76 && UV.y > 0.5) { // flowers: in full sun their colours would burn out
		own *= 0.78;
	}
	// From afar the picture is blurred, its alpha too: without this the leaves would thin out. The wires of a fence may.
	bool fence = UV.x > 0.5 && UV.y > 0.5 && UV.y < 0.76;
	vec2 texel = UV * vec2(textureSize(leaves, 0));
	vec2 dx = dFdx(texel);
	vec2 dy = dFdy(texel);
	float blur = clamp(0.5 * log2(max(max(dot(dx, dx), dot(dy, dy)), 1.0)), 0.0, 6.0);
	ALBEDO = hazy(own * light, CAMERA_POSITION_WORLD);
	ALPHA = p.a * (fence ? 1.0 : 1.0 + 0.25 * blur);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
}
