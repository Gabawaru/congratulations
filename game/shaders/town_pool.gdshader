// The water of the swimming pool and of the pond: what is under it from above, the sky in it from the side.
// When it snows, it is frozen.
shader_type spatial;
render_mode cull_back, unshaded, fog_disabled, depth_draw_never;

uniform vec3 top : source_color = vec3(0.1, 0.3, 0.8);
uniform vec3 low : source_color = vec3(0.8, 0.6, 0.6);
uniform vec3 disc : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 sun_from = vec3(0.4, 0.5, 0.6);
global uniform vec4 town_haze;
global uniform vec4 town_night;
global uniform vec3 town_sky;
global uniform vec3 town_sun;

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 slope(vec2 p, float t) {
	vec2 s = vec2(0.0);
	s += vec2(0.8, 0.6) * cos(dot(p, vec2(0.8, 0.6)) * 2.3 + t * 1.1) * 0.35;
	s += vec2(-0.5, 0.86) * cos(dot(p, vec2(-0.5, 0.86)) * 4.1 + t * 1.6) * 0.3;
	s += vec2(0.97, -0.24) * cos(dot(p, vec2(0.97, -0.24)) * 6.7 + t * 2.1) * 0.25;
	return s;
}

void fragment() {
	vec3 to = CAMERA_POSITION_WORLD - place;
	float far = length(to);
	vec3 eye = to / far;
	float ice = town_night.w;
	vec2 s = slope(place.xz, TIME) * 0.16 * clamp(14.0 / far, 0.1, 1.0) * (1.0 - ice);
	vec3 n = normalize(vec3(-s.x, 1.0, -s.y));
	float edge = pow(1.0 - max(dot(n, eye), 0.0), 3.0);
	vec3 r = reflect(-eye, n);
	vec3 above = mix(low, top, pow(clamp(r.y * 1.6, 0.0, 1.0), 0.55));
	vec3 light = town_sun * 0.5 + town_sky * 0.8;
	vec3 c = mix(vec3(0.16, 0.66, 0.74) * light, above, 0.25 + 0.7 * edge);
	float lit = town_night.x * (1.0 - ice); // by the lamps that are under it
	c += vec3(0.01, 0.30, 0.36) * lit * (1.0 - 0.75 * edge);
	c = mix(c, mix(vec3(0.74, 0.88, 0.96) * light, above, 0.2 * edge), ice);
	float sun = max(dot(r, normalize(sun_from)), 0.0);
	float glint = (pow(sun, 260.0) * 1.5 + pow(sun, 40.0) * 0.12) * (1.0 - town_night.x * 0.55);
	c += disc * glint;
	ALBEDO = mix(c, town_haze.rgb, 1.0 - exp(-far * town_haze.a));
	ALPHA = clamp(mix(0.34 + 0.6 * edge, 0.88, ice) + 0.4 * lit + glint, 0.0, 1.0);
}
