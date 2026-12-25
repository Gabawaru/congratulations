// The torches on phones. The engine's own lights need a different program for every mix of lights on
// a thing, each one compiled the first time it shows, and a pass or more per light. Here they are
// four columns that scripts/nuit/torches.gd fills in: one program per material, whatever is lit.
// Everything here is in the space of the pictures (this renderer brings what a material gives to
// linear light afterwards): two lights add up as the root of the sum of their squares, near enough.

global uniform mat4 torch_at; // a torch per column: where it is, and how strong it is (0: out)
global uniform mat4 torch_to; // where it points

const vec3 TORCH_COLOR = vec3(1.0, 0.95, 0.85); // LAMP_COLOR in scripts/nuit/nuit.gd
const float TORCH_RANGE = 22.0;
const float TORCH_EDGE = 0.766; // cosine of half its cone (LAMP_ANGLE in scripts/nuit/nuit.gd)

// How much of torch k reaches a place (both in the world), and which way it comes from.
float torch_reach(int k, vec3 place, out vec3 from) {
	vec4 at = torch_at[k];
	from = at.xyz - place;
	float far = max(length(from), 0.05);
	from /= far;
	float cone = 1.0 - sqrt(clamp((1.0 - dot(-from, torch_to[k].xyz)) / (1.0 - TORCH_EDGE), 0.0, 1.0));
	float fade = far / TORCH_RANGE;
	fade = max(1.0 - fade * fade * fade * fade, 0.0);
	return at.w * cone * fade * fade / pow(far, 0.8);
}
