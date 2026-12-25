// The sea around the island: the sky in it, the sun or the moon on its waves, foam along the beach.
shader_type spatial;
render_mode cull_back, unshaded, fog_disabled;

uniform vec3 deep : source_color = vec3(0.02, 0.22, 0.32);
uniform vec3 shallow : source_color = vec3(0.15, 0.65, 0.66);
uniform vec3 top : source_color = vec3(0.1, 0.3, 0.8);
uniform vec3 low : source_color = vec3(0.8, 0.6, 0.6);
uniform vec3 disc : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 sun_from = vec3(0.4, 0.5, 0.6);
uniform vec4 beach = vec4(14.0, 322.0, 219.0, 0.0); // from x to x, z of the edge of the water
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
	s += vec2(0.8, 0.6) * cos(dot(p, vec2(0.8, 0.6)) * 0.9 + t * 1.1) * 0.35;
	s += vec2(-0.5, 0.86) * cos(dot(p, vec2(-0.5, 0.86)) * 1.7 + t * 1.5) * 0.3;
	s += vec2(0.97, -0.24) * cos(dot(p, vec2(0.97, -0.24)) * 3.1 + t * 2.0) * 0.22;
	s += vec2(-0.7, -0.7) * cos(dot(p, vec2(-0.7, -0.7)) * 5.3 + t * 2.7) * 0.16;
	return s;
}

void fragment() {
	vec3 to = CAMERA_POSITION_WORLD - place;
	float far = length(to);
	vec3 eye = to / far;
	float calm = clamp(28.0 / far, 0.04, 1.0);
	vec2 s = slope(place.xz, TIME) * 0.20 * calm;
	vec3 n = normalize(vec3(-s.x, 1.0, -s.y));
	float edge = pow(1.0 - max(dot(n, eye), 0.0), 4.0);
	vec3 r = reflect(-eye, n);
	vec3 above = mix(low, top, pow(clamp(r.y * 1.6, 0.0, 1.0), 0.55));
	float in_x = smoothstep(beach.x - 6.0, beach.x + 6.0, place.x) * smoothstep(beach.y + 6.0, beach.y - 6.0, place.x);
	float shore = clamp(1.0 - (place.z - beach.z) / 34.0, 0.0, 1.0) * in_x * step(beach.z - 14.0, place.z);
	vec3 light = town_sun * 0.55 + town_sky * 0.75;
	vec3 c = mix(deep, shallow, shore * shore) * light * 1.25;
	c = mix(c, above, 0.12 + 0.78 * edge);
	float sun = max(dot(r, normalize(sun_from)), 0.0);
	c += disc * (pow(sun, 240.0) * 1.4 + pow(sun, 26.0) * 0.12) * (1.0 - town_night.x * 0.55);
	float wave = beach.z + sin(TIME * 0.55 + place.x * 0.05) * 1.1 + sin(place.x * 0.31 + TIME * 0.2) * 0.5;
	float foam = smoothstep(1.5, 0.1, abs(place.z - wave - 0.6)) * in_x;
	foam += smoothstep(0.7, 0.0, abs(place.z - wave - 6.0 - sin(place.x * 0.17) * 1.4)) * 0.5 * in_x;
	foam *= 0.55 + 0.45 * sin(place.x * 2.1 + s.x * 30.0) * sin(place.z * 3.3 + s.y * 30.0);
	c = mix(c, vec3(0.95) * light, clamp(foam, 0.0, 0.85));
	ALBEDO = mix(c, town_haze.rgb, 1.0 - exp(-far * town_haze.a));
}
