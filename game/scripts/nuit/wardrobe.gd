extends RefCounted
# What is won for the girls at the wheel of the Salon (nuit_model.gd, spin): clothes, and colours that
# go over whatever they wear (shaders/night_character.gdshaderinc: dye and gleam).

# key -> outfits of the catalog, all of them real clothes. The other outfits are no prize: they are
# chosen in the Salon as they always were.
const CLOTHES := {
	"bonfie": ["McRonalds", "Jessica Rabbit"],
	"chiku": ["Habillée"],
	"marie": ["Noël", "Grenouillère"],
	"goldie": ["Nonne"],
}

# dye: the colour they take; alpha: how much of their own it hides, above 1: every colour in turn.
# gleam: the light along their edges; alpha: how strong it is.
const COLOURS := {
	"Dorée": {"dye": Color(1.0, 0.56, 0.1, 0.88), "gleam": Color(1.0, 0.8, 0.35, 0.55)},
	"Argentée": {"dye": Color(0.62, 0.68, 0.76, 0.92), "gleam": Color(0.85, 0.93, 1.0, 0.5)},
	"Chocolat": {"dye": Color(0.3, 0.13, 0.05, 0.85), "gleam": Color(1.0, 0.7, 0.45, 0.22)},
	"Rose bonbon": {"dye": Color(1.0, 0.3, 0.55, 0.7), "gleam": Color(1.0, 0.75, 0.9, 0.4)},
	"Givre": {"dye": Color(0.42, 0.75, 1.0, 0.8), "gleam": Color(0.8, 0.95, 1.0, 0.8)},
	"Toxique": {"dye": Color(0.25, 0.75, 0.08, 0.8), "gleam": Color(0.45, 1.0, 0.1, 1.0)},
	"Braise": {"dye": Color(0.12, 0.04, 0.03, 0.88), "gleam": Color(1.0, 0.28, 0.03, 1.5)},
	"Ombre": {"dye": Color(0.07, 0.04, 0.16, 0.9), "gleam": Color(0.55, 0.15, 1.0, 1.4)},
	"Arc-en-ciel": {"dye": Color(1.0, 1.0, 1.0, 1.8), "gleam": Color(1.0, 1.0, 1.0, 0.35)},
}


static func count(key: String) -> int:
	return CLOTHES.get(key, []).size() + COLOURS.size()


# A colour of the list, or none (""), on a character made by cast.gd.
static func dye(actor: Node3D, colour: String) -> void:
	var how: Dictionary = COLOURS.get(colour, {})
	actor.set_meta("colour", colour)
	for body: GeometryInstance3D in actor.bodies:
		body.set_instance_shader_parameter("dye", how.get("dye", Color(0, 0, 0, 0)))
		body.set_instance_shader_parameter("gleam", how.get("gleam", Color(0, 0, 0, 0)))
