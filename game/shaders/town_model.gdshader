// Cars and what moves in Baie-Néon: the town's pictures, the light of the place where they are
// (scripts/histoire/town.gd light_at), paint of any colour, and lamps that go on and off. Each thing has a material of
// its own (car.gd): the renderer has room for few instance parameters, and the characters need them.
shader_type spatial;
render_mode cull_back, unshaded, fog_disabled;
#include "town.gdshaderinc"

uniform vec3 around = vec3(0.6); // light coming from everywhere
uniform vec3 key = vec3(0.4); // light coming from the brightest side
uniform vec3 key_from = vec3(0.3, 0.9, 0.3);
uniform vec4 paint = vec4(1.0, 1.0, 1.0, 0.0); // the colour of what is painted; alpha: how metallic
uniform float shining = 0.0; // its lamps: 1 the headlights, 2 the brakes too, and so on (see car.gd)

void vertex() { // mode here: 0 plain, 1 painted, 2 headlights and windows at night, 3 brake lights
	ivec2 code = unpack(COLOR.a);
	layer = code.x;
	mode = code.y;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_ = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	vec4 p = texture(pictures, vec3(UV, float(layer)));
	vec3 n = normalize(out_);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - place);
	vec3 light = around + key * max(dot(n, normalize(key_from)), 0.0);
	light = sqrt(light * light + torches(n));
	vec3 own = p.rgb * COLOR.rgb;
	float gloss = 0.0;
	if (mode == 1) {
		own = p.rgb * paint.rgb;
		gloss = 0.55 + paint.a * 0.4;
	} else if (mode >= 2) {
		gloss = 0.8;
	}
	vec3 c = own * light;
	if (gloss > 0.0) { // the sky and the lamps going by in the paint
		float edge = pow(1.0 - max(dot(n, eye), 0.0), 3.0);
		vec3 r = reflect(-eye, n);
		vec3 above = mix(town_haze.rgb, town_sky * 1.3, clamp(r.y * 1.5, 0.0, 1.0)) * step(-0.05, r.y);
		c = mix(c, above, gloss * (0.06 + 0.6 * edge));
		vec2 lamp = abs(fract((place.xz + r.xz * 6.0 / max(r.y, 0.08)) / vec2(7.0, 9.0)) - 0.5);
		c += vec3(1.0, 0.8, 0.55) * smoothstep(0.1, 0.0, length(lamp)) * smoothstep(0.1, 0.5, r.y) * gloss * 0.7 * town_night.x;
		c += key * pow(max(dot(r, normalize(key_from)), 0.0), 60.0) * gloss * 1.2;
	}
	if (mode == 2) {
		c = mix(c, COLOR.rgb * (0.45 + p.rgb), step(0.5, shining) * p.a);
	} else if (mode == 3) {
		c = mix(c, COLOR.rgb * (0.45 + p.rgb), (step(0.5, shining) * 0.4 + step(1.5, shining) * 0.6) * p.a);
	}
	ALBEDO = hazy(c, CAMERA_POSITION_WORLD);
}
