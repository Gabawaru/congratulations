// The sky of Baie-Néon: a ball around the camera. The hour gives its colours (scripts/histoire/sky.gd).
shader_type spatial;
render_mode cull_front, unshaded, fog_disabled, depth_draw_never, shadows_disabled;

uniform vec3 top : source_color = vec3(0.1, 0.3, 0.8);
uniform vec3 low : source_color = vec3(0.8, 0.6, 0.6);
uniform vec3 glow : source_color = vec3(1.0, 0.5, 0.3); // round the sun
uniform vec3 disc : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 sun_from = vec3(0.4, 0.5, 0.6); // the sun or the moon
uniform float size = 0.9995; // cosine of the disc's half width
uniform float stars = 0.0;
uniform vec3 cloud : source_color = vec3(1.0);
uniform float cloudy = 0.5;

varying vec3 way;

void vertex() {
	way = VERTEX;
	POSITION = PROJECTION_MATRIX * vec4(mat3(MODELVIEW_MATRIX) * VERTEX, 1.0);
	POSITION.z = -POSITION.w * 0.99999;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec3 d = normalize(way);
	float up = max(d.y, 0.0);
	vec3 c = mix(low, top, pow(clamp(up * 1.6, 0.0, 1.0), 0.55));
	float near = max(dot(d, normalize(sun_from)), 0.0);
	c += glow * (pow(near, 6.0) * 0.35 * (1.0 - up * 0.6) + pow(near, 90.0) * 0.35);
	if (stars > 0.0 && d.y > 0.02) {
		vec2 s = d.xz / (0.6 + d.y) * 70.0;
		vec2 cell = floor(s);
		float who = hash(cell);
		vec2 off = fract(s) - 0.5 - (vec2(hash(cell + 7.1), hash(cell + 3.7)) - 0.5) * 0.7;
		c += stars * step(0.86, who) * smoothstep(0.09, 0.0, length(off)) * (0.4 + 0.6 * sin(TIME * (1.0 + who * 3.0) + who * 40.0) * 0.5 + 0.3) * smoothstep(0.02, 0.2, d.y);
	}
	c = mix(c, disc, smoothstep(size, size + (1.0 - size) * 0.25, dot(d, normalize(sun_from))));
	if (d.y > 0.015) {
		vec2 q = d.xz / (d.y + 0.12) * 1.1 + TIME * vec2(0.004, 0.0015);
		float n = noise(q) * 0.55 + noise(q * 2.3 + 4.0) * 0.28 + noise(q * 5.1 + 9.0) * 0.17;
		float thick = smoothstep(1.0 - cloudy * 0.62, 1.05 - cloudy * 0.25, n) * smoothstep(0.015, 0.22, d.y);
		c = mix(c, cloud * (0.82 + 0.3 * n) + glow * pow(near, 4.0) * 0.3, thick * 0.85);
	}
	ALBEDO = c;
}
