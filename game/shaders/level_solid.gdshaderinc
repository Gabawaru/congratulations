// What walls, floors and props are drawn with. See level.gdshaderinc.
//   CUT: the picture's alpha is a stencil. PHONE: the torches are worked out here.

#ifdef PHONE
varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
#endif

void fragment() {
	vec4 c = texture(picture, UV) * tint;
	if (painted) {
		c.rgb *= vec3(floor(UV2.x) / 255.0, (fract(UV2.x) - 0.25) * 2.0, UV2.y);
	}
#ifdef CUT
	if (c.a < 0.5) {
		discard;
	}
#endif
	vec3 normal = NORMAL;
	if (level_relief > 0.0 && gloss < 0.2) { // paint and glass are smooth
		normal = relief(NORMAL, VERTEX, UV, level_relief);
	}
	vec3 light = lamps(mapped ? texture(light_map, UV2) : COLOR) + shine;
	vec3 facing = (INV_VIEW_MATRIX * vec4(normal, 0.0)).xyz;
	vec3 eye = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
#ifdef PHONE
	vec3 shown = c.rgb * sqrt(light * light + torches(place, facing));
	if (gloss > 0.2) {
		shown += sheen(place, facing, eye, light);
		shown = sqrt(shown * shown + glints(place, facing, eye));
	}
	ALBEDO = shown;
#else
	NORMAL = normal;
	ALBEDO = c.rgb;
	EMISSION = c.rgb * light;
	if (gloss > 0.2) {
		EMISSION += sheen((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, facing, eye, light);
	}
#endif
}

#ifndef PHONE
// The engine's torches, fading as on phones: softly, with no ring where the beam ends.
void light() {
	float lit = ATTENUATION * LIGHT_COLOR.r / PI;
	vec3 color = LIGHT_COLOR / max(LIGHT_COLOR.r, 0.0001);
	DIFFUSE_LIGHT += pow(lit * max(dot(NORMAL, LIGHT), 0.0), 2.2) * color;
	SPECULAR_LIGHT += glint(NORMAL, VIEW, LIGHT) * lit * color;
}
#endif
