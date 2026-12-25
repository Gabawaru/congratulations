// What falls from the sky, snow or rain: squares scattered in a box that follows the camera. VERTEX holds where each
// begins (0 to 1), UV its corner, UV2 two draws. See scripts/histoire/noel.gd.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

global uniform vec3 town_sky;
global uniform vec4 town_night;
uniform vec3 box = vec3(24.0, 13.0, 24.0);
uniform vec2 size = vec2(0.045, 0.045);
uniform float speed = 1.5;
uniform float sway = 0.5;
uniform vec2 wind = vec2(0.4, 0.15);
uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform vec3 color : source_color = vec3(1.0);
uniform float strength = 0.9;
uniform bool streak = false;

varying float seen;

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 p = VERTEX * box;
	float fall = speed * (0.8 + 0.4 * UV2.x);
	p.y -= TIME * fall;
	p.xz += wind * TIME + sway * vec2(sin(TIME * 1.1 + UV2.x * 40.0), cos(TIME * 0.9 + UV2.y * 40.0));
	p = mod(p - eye, box) - box * 0.5 + eye;
	vec3 to = eye - p;
	float far = length(to);
	to /= max(far, 0.001);
	vec3 up = streak ? normalize(vec3(-wind.x, fall, -wind.y)) : normalize(cross(to, vec3(1.0, 0.0, 0.0)));
	vec3 side = normalize(cross(up, to));
	vec2 c = (UV - 0.5) * size * (streak ? 1.0 : 0.6 + 0.8 * UV2.y);
	VERTEX = UV2.y < amount ? p + side * c.x + up * c.y : eye - vec3(0.0, 90.0, 0.0);
	seen = smoothstep(0.35, 1.4, far) * smoothstep(box.x * 0.5, box.x * 0.34, far);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float soft = streak ? (1.0 - q.x * q.x) * (1.0 - q.y * q.y) : smoothstep(1.0, 0.25, length(q));
	ALBEDO = color * clamp(town_sky * 1.5 + 0.22 * town_night.x + 0.12, 0.0, 1.0);
	ALPHA = soft * seen * strength;
}
