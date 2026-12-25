// The decors of Nuit Blanche (scenes made by addons/nuit_bake): the lamps' light was computed once
// and is stored in a lightmap (large surfaces) or in the vertices (props) as the square root of
// light / 4, alpha being the lamps that flicker. Only the torches are lit live: by the engine, or by
// torch.gdshaderinc on phones (PHONE).

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec3 shine = vec3(0.0); // light the surface gives by itself, times the picture
uniform sampler2D light_map : filter_linear, repeat_disable, hint_default_black;
uniform bool mapped = false;
uniform bool painted = false; // the tint is in UV2: red * 255 + 0.25 + green / 2, blue
uniform float gloss : hint_range(0.0, 1.0) = 0.15;

global uniform float level_light; // brightness of the lamps
global uniform vec3 level_flicker; // colour and state, right now, of those that flicker
global uniform float level_relief;

vec3 lamps(vec4 stored) {
	stored *= stored;
	return (stored.rgb + stored.a * level_flicker) * 4.0 * level_light;
}

vec3 relief(vec3 normal, vec3 vertex, vec2 uv, float strength) {
	const vec3 grey = vec3(0.3, 0.59, 0.11);
	float h = dot(texture(picture, uv).rgb, grey);
	vec2 dx = dFdx(uv), dy = dFdy(uv);
	// Never less than two texels away: right against a wall, the steps between texels would show.
	vec2 size = vec2(textureSize(picture, 0));
	float wx = max(2.0 / max(length(dx * size), 0.001), 1.0);
	float wy = max(2.0 / max(length(dy * size), 0.001), 1.0);
	strength *= clamp(3.0 / max(wx, wy), 0.15, 1.0); // and little of it there: magnified, grain looks like leather
	float hx = (dot(texture(picture, uv + dx * wx).rgb, grey) - h) / wx;
	float hy = (dot(texture(picture, uv + dy * wy).rgb, grey) - h) / wy;
	vec3 px = dFdx(vertex), py = dFdy(vertex);
	vec3 rx = cross(py, normal), ry = cross(normal, px);
	float det = dot(px, rx);
	vec3 slope = strength * sign(det) * (hx * rx + hy * ry) / max(abs(det), 1e-9);
	// Steep ones are eased, down to 27 degrees at most: grain in a picture is not made of cliffs.
	return normalize(normal - slope / (1.0 + 2.0 * length(slope)));
}

// Paint and glass (gloss above 0.2): the light of the place along their edges, and lamps going by in
// them, as if there was one every few metres on the ceiling. Everything here is in the world.
vec3 sheen(vec3 place, vec3 normal, vec3 eye, vec3 light) {
	float edge = pow(1.0 - clamp(dot(normal, eye), 0.0, 1.0), 4.0);
	vec3 to = reflect(-eye, normal);
	vec2 ceiling = place.xz + to.xz * (3.0 - place.y) / max(to.y, 0.05);
	vec2 off = abs(fract(ceiling / vec2(2.4, 3.6)) - 0.5) * vec2(2.4, 3.6);
	float lamp = smoothstep(0.34, 0.1, off.x) * smoothstep(1.0, 0.7, off.y) * smoothstep(0.1, 0.5, to.y);
	return light * gloss * (edge * 0.6 + lamp * (0.16 + edge));
}

// How much of a torch comes straight back: from paint and glass, a small bright spot in a faint one.
float glint(vec3 normal, vec3 eye, vec3 from) {
	float near = max(dot(normal, normalize(eye + from)), 0.0);
	return gloss * gloss * (gloss > 0.2 ? pow(near, 30.0) * 0.2 + pow(near, 500.0) : pow(near, 50.0));
}

#ifdef PHONE
#include "torch.gdshaderinc"

vec3 torches(vec3 place, vec3 normal) { // squared, see torch.gdshaderinc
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

vec3 glints(vec3 place, vec3 normal, vec3 eye) { // the torches seen in paint, squared
	float sum = 0.0;
	for (int k = 0; k < 4; k++) {
		if (torch_at[k].w > 0.0) {
			vec3 from;
			float reach = torch_reach(k, place, from);
			sum += reach * glint(normal, eye, from);
		}
	}
	return TORCH_COLOR * sum;
}
#endif
