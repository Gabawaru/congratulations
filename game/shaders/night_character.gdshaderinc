// Characters of Nuit Blanche: two bands of light, as in toon.gdshader, but they are lit by the lamps
// around them (actor.gd asks the decor a few times a second) and by the torches.

instance uniform vec3 around = vec3(0.35); // light coming from everywhere
instance uniform vec3 key = vec3(0.45); // light coming from the brightest side
instance uniform vec3 key_from = vec3(0.3, 0.9, 0.3); // where that side is, in the world
instance uniform vec4 dye = vec4(0.0); // a colour won at the wheel (wardrobe.gd); alpha: how much of their own it hides
instance uniform vec4 gleam = vec4(0.0); // and the light along their edges; alpha: how strong

instance uniform vec4 cloth = vec4(0.0); // another colour for the clothes; alpha: 1 / how light they are, 0: their own
instance uniform vec4 hairs = vec4(0.0); // the hair, the same
instance uniform vec4 skin = vec4(0.0); // over the skin's own; alpha: 0 for none

// Vertex colour, alpha: what a piece is (1 clothes, 2 skin, 3 hair) and how much it shines by itself.
float shines(float code) {
	return float(int(code * 255.0 + 0.5) & 63) / 63.0;
}

vec3 worn(vec3 own, float code) {
	int kind = int(code * 255.0 + 0.5) >> 6;
	float light = dot(own, vec3(0.3, 0.59, 0.11));
	if (kind == 1 && cloth.a > 0.0) {
		return cloth.rgb * min(light * cloth.a, 1.7);
	}
	if (kind == 3 && hairs.a > 0.0) {
		return hairs.rgb * min(light * hairs.a, 2.2);
	}
	return kind == 2 && skin.a > 0.0 ? own * skin.rgb : own;
}

// What is dark stays dark, what is light goes to white.
vec3 dyed(vec3 own, vec2 screen) {
	if (dye.a <= 0.0) {
		return own;
	}
	vec3 hue = dye.a > 1.0 ? 0.42 + 0.42 * cos(TAU * (TIME * 0.13 + screen.y * 1.1 + vec3(0.0, 0.33, 0.67))) : dye.rgb;
	float light = sqrt(dot(own, vec3(0.3, 0.59, 0.11)));
	if (dye.a > 1.0) {
		return hue * (0.12 + 1.1 * light);
	}
	vec3 ramp = light < 0.62 ? hue * light * light / 0.3844 : mix(hue, vec3(1.0), (light - 0.62) * 1.7);
	return mix(own, ramp, dye.a);
}

vec3 edges(vec3 normal, vec3 view) {
	return gleam.rgb * gleam.a * pow(1.0 - max(dot(normal, view), 0.0), 2.5);
}

vec3 lamps(vec3 normal, vec3 view, mat4 to_world, float own) {
	vec3 n = normalize((to_world * vec4(normal, 0.0)).xyz);
	float lit = smoothstep(0.02, 0.12, dot(n, normalize(key_from)));
	float rim = pow(1.0 - max(dot(normal, view), 0.0), 3.0);
	return around + key * (lit + rim * 0.35) + own * 3.0;
}

float torch(vec3 normal, vec3 from) {
	return mix(0.6, 1.0, smoothstep(0.15, 0.25, dot(normal, from)));
}

#ifdef PHONE
#include "torch.gdshaderinc"

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 torches(vec3 normal) { // in the world; squared, see torch.gdshaderinc
	float sum = 0.0;
	for (int k = 0; k < 4; k++) {
		if (torch_at[k].w > 0.0) {
			vec3 from;
			float reach = torch_reach(k, place, from);
			float lit = reach * torch(normal, from);
			sum += lit * lit;
		}
	}
	return TORCH_COLOR * TORCH_COLOR * sum;
}
#else
void light() { // the engine's torches, fading as on phones
	float lit = torch(NORMAL, LIGHT) * ATTENUATION * LIGHT_COLOR.r / PI;
	DIFFUSE_LIGHT += pow(lit, 2.2) * LIGHT_COLOR / max(LIGHT_COLOR.r, 0.0001);
}
#endif
