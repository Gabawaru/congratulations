// Baie-Néon, the town of the story mode (made by addons/nuit_bake/town_bake.gd). Every picture is a
// layer of one array, so that a whole piece of town is one draw. The light was computed once, in three
// parts that the hour of the day puts together: the lamps, the sun (the moon, at night) and the sky.
// Nothing here is lit by the engine; colours are in the space of the pictures, as in torch.gdshaderinc.

uniform sampler2DArray pictures : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lamp_map : filter_linear, repeat_disable; // lamps, and the sun in alpha: square root of light / 4
uniform sampler2D sky_map : filter_linear, repeat_disable; // the sky, the same

global uniform vec3 town_sun; // light of the sun or of the moon
global uniform vec3 town_sky; // light of the sky
global uniform vec4 town_haze; // what is far takes this colour; alpha: how fast
global uniform vec4 town_night; // 0 by day to 1 at night: lamps, signs; how many windows are lit; wet ground; snow

#include "torch.gdshaderinc"

const int OUT = 0; // lit by the lamps at night only
const int IN = 1; // by lamps that are always on
const int SELF = 2; // shines always, where its picture says so
const int NEON = 3; // shines at night

varying flat int layer;
varying flat int mode;
varying vec3 place;
varying vec3 out_;

ivec2 unpack(float alpha) { // the picture, the mode
	int code = int(alpha * 255.0 + 0.5);
	return ivec2(code & 63, code >> 6);
}

// One number for each cell, the same from whichever of its neighbours it is asked. With the usual sine of a large
// number, a graphics card does not count alike for c and for c + 1: the snow was cut along the cells.
float chance(vec2 cell) {
	uvec2 q = uvec2(ivec2(cell) + 4096) * uvec2(1597334677u, 3812015801u);
	uint h = (q.x ^ q.y) * 1597334677u;
	return float(h >> 8u) / 16777215.0;
}

// What the snow leaves to be seen, outdoors: the roads are swept, the rest is not.
vec3 snowed(vec3 own, vec3 n) {
	if (town_night.w <= 0.0) {
		return own;
	}
	vec2 p = place.xz * 0.35;
	vec2 c = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float heap = mix(mix(chance(c), chance(c + vec2(1, 0)), f.x), mix(chance(c + vec2(0, 1)), chance(c + vec2(1, 1)), f.x), f.y);
	float cover = place.y < 0.1 ? 0.55 * smoothstep(0.45, 0.8, heap) : 0.55 + 0.45 * smoothstep(0.15, 0.6, heap);
	return mix(own, vec3(0.93, 0.95, 1.0), town_night.w * cover * smoothstep(0.35, 0.8, n.y));
}

// Rain on the ground, outdoors: darker, and what is above shows in it, most of all from the side and in the puddles.
vec3 wetted(vec3 c, vec3 glow, vec3 n, vec3 eye) {
	if (town_night.z <= 0.01) {
		return c;
	}
	vec2 p = place.xz * 0.42;
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float deep = mix(mix(chance(cell), chance(cell + vec2(1, 0)), f.x), mix(chance(cell + vec2(0, 1)), chance(cell + vec2(1, 1)), f.x), f.y);
	float pool = smoothstep(0.5, 0.66, deep);
	float up = town_night.z * smoothstep(0.75, 0.97, n.y);
	float edge = 1.0 - max(dot(n, normalize(eye - place)), 0.0);
	vec3 above = mix(town_haze.rgb, town_haze.rgb * 0.5, town_night.x) + glow * 1.1;
	return mix(c * (1.0 - up * (0.32 + 0.16 * pool)), above, up * (0.06 + 0.8 * edge * edge * edge) * (0.4 + 0.6 * pool));
}

// Lamps as an eye used to the dark sees them: what they light little is not lost.
vec3 lamps(vec3 a) { // square root of light / 4
	vec3 light = a * a * 4.0;
	return light * (1.0 + 0.9 / (0.45 + max(light.r, max(light.g, light.b))));
}

// The torches and the headlights.
vec3 torches(vec3 normal) {
	float sum = 0.0;
	for (int k = 0; k < 4; k++) {
		if (torch_at[k].w > 0.0) {
			vec3 from;
			float reach = torch_reach(k, place, from);
			float lit = reach * max(dot(normal, from), 0.0);
			sum += lit * lit;
		}
	}
	return TORCH_COLOR * TORCH_COLOR * sum;
}

vec3 hazy(vec3 c, vec3 eye) {
	return mix(c, town_haze.rgb, 1.0 - exp(-length(place - eye) * town_haze.a));
}
