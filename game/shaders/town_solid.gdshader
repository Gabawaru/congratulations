// Walls, grounds, furniture. See town.gdshaderinc.
shader_type spatial;
render_mode cull_back, unshaded, fog_disabled;
#include "town.gdshaderinc"

void vertex() {
	ivec2 code = unpack(COLOR.a);
	layer = code.x;
	mode = code.y;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_ = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	vec4 p = texture(pictures, vec3(UV, float(layer)));
	vec4 a = texture(lamp_map, UV2);
	float s = texture(sky_map, UV2).r;
	vec3 light = lamps(a.rgb) * (mode == IN ? 1.0 : town_night.x) + 4.0 * (a.a * a.a * town_sun + s * s * town_sky);
	vec3 n = normalize(out_);
	vec3 torch = torches(n);
	light = sqrt(light * light + torch);
	vec3 own = p.rgb * COLOR.rgb;
	if (mode == OUT) {
		own = snowed(own, n);
	}
	vec3 c = own * light;
	// Signs and shop windows: at night, and a little by day.
	float shine = mode == SELF ? p.a : mode == NEON ? p.a * max(town_night.x, 0.35 * smoothstep(0.3, 0.9, town_sun.g)) : 0.0;
	if (mode == OUT && p.a > 0.02) { // windows: some are lit, the others show the sky
		vec2 cell = floor(UV * 2.0);
		float who = chance(cell);
		float on = step(who, town_night.y) * town_night.x;
		vec3 lamp = mix(vec3(1.0, 0.78, 0.45), vec3(0.75, 0.9, 1.0), step(0.86, fract(who * 7.0)));
		c = mix(c, lamp * (0.55 + 0.6 * fract(who * 31.0)) * (0.5 + p.rgb), on * p.a);
		vec3 eye = normalize(CAMERA_POSITION_WORLD - place);
		float edge = 1.0 - abs(dot(n, eye));
		c = mix(c, town_sky * (0.7 + 0.6 * n.y + 0.5 * edge), p.a * (1.0 - on) * (0.18 + 0.5 * edge * edge) * (1.0 - town_night.x * 0.7));
	}
	if (mode == OUT) {
		c = wetted(c, lamps(a.rgb) * town_night.x, n, CAMERA_POSITION_WORLD);
	}
	c = mix(c, own * 1.25 + 0.06, shine);
	ALBEDO = hazy(c, CAMERA_POSITION_WORLD);
}
