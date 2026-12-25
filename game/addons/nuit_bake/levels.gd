extends RefCounted
# The levels of Nuit Blanche and what each one needs before it can be played: which materials an
# imported map got wrong, what must go, which doors are real, and the panels that close its holes.
# The levels without a map are built by make_levels.gd.
#   materials: name -> changes to the material (mode, tint, emit, two_sided), or "drop" (nothing left of
#     it, not even a collision: triggers, dirt, notes without a picture) or "unseen" (collides only)
#   drop: names of nodes to remove (regular expression)
#   loose: names of nodes that stop nobody (what is cut out of a picture is solid all over otherwise)
#   gone: [corner, corner] of boxes: everything wholly inside goes (things left hanging in the air)
#   doors: {at: centre of the closed leaf} for a leaf of the map (fit: the edges of the hole it must
#     fill), plus {leaf: size, picture} for a new one, slide (a shutter: where it goes when it closes)
#     or shut (nothing behind: it never opens). The signs and handles that the map hung where a new leaf
#     comes are laid on it and move with it
#   patches: {box: [corner, corner], material, metres (per picture)}: what the map forgot. Without metres,
#     the material is laid the way the walls of the map lay it; like (instead of a material): a place on
#     the wall whose picture goes on over the box
#   niches: walls that stop above a niche: heights of its bottom and top and of the ceiling, material of
#     the board that closes it at the back

const GLASS := {"mode": "glass", "tint": Color(0.75, 0.9, 0.95, 0.16)}
const NEON := {"emit": Color(1, 1, 1) * 1.1}

const LEVELS := {
	"salon": {
		"map": "map_fnop_salon", "bright": true, "omni_power": 230.0, "ambient": [0.26, 0.22, 0.25],
		"dim": [{"at": Vector3(-51.15, 3.3, 39.3), "reach": 2.0, "by": 0.14}, {"at": Vector3(-50.6, 3.3, 31.0), "reach": 2.0, "by": 0.24}],
		"doors": [
			{"at": Vector3(-54.2, 2.273, 36.2775), "leaf": Vector3(0.07, 2.426, 1.385), "picture": "porte_bois"},
			{"at": Vector3(-54.3, 2.273, 29.2275), "leaf": Vector3(0.07, 2.426, 1.385), "picture": "porte_bois"},
		],
		"patches": [
			# Through the slit of the curtain, a stage without walls.
			{"box": [Vector3(-65.0, 1.0, 15.2), Vector3(-64.95, 4.6, 29.25)], "material": "color:#160405", "metres": 2.0},
		],
		"niches": {"bottom": 1.0, "top": 2.25, "ceiling": 4.42, "material": "color:#3a1a12"},
	},
	"pizzeria": {
		"map": "map_ufn_pizzeria",
		"auto_lamps": {"every": 6.0, "power": 130.0, "color": Color(1.0, 0.82, 0.62), "broken": 0.15, "flicker": 0.15},
		"doors": [
			{"at": Vector3(4.97, 2.4, 1.86), "slide": Vector3(0, -2.11, 0)},
			{"at": Vector3(4.97, 2.4, -3.97), "slide": Vector3(0, -2.11, 0)},
			# Doorways that never had a leaf.
			{"at": Vector3(8.53, 0.23, -6.96), "leaf": Vector3(1.11, 2.1, 0.06), "picture": "porte_bois"},
			{"at": Vector3(12.08, 0.2375, 6.06), "leaf": Vector3(0.06, 2.115, 1.13), "picture": "porte_metal"},
			{"at": Vector3(16.7635, 0.2325, -0.8), "leaf": Vector3(1.115, 2.105, 0.05), "picture": "porte_metal"},
			{"at": Vector3(25.0885, 0.236, -11.08), "leaf": Vector3(1.125, 2.1, 0.06), "picture": "porte_bois"},
		],
		"drop": "^(func_brush_342487|func_brush_346579|omc[1-4]|theend|FREDSCARE|mr_mike|Static|s_.*_on)$",
		"gone": [[Vector3(9.33, 0.83, 5.0), Vector3(9.97, 0.95, 5.65)]],  # a pizza box nobody holds
		"materials": {
			"CN_BLACK": {"tint": Color(0.05, 0.05, 0.06)},
			"CN_BLACK_F": {"tint": Color(0.10, 0.07, 0.06)},
			"CN_COVE_LIGHT_PURPLE": {"tint": Color(0.7, 0.5, 1.0), "emit": Color(0.9, 0.5, 1.6)},
			"CN_COVE_LIGHT_YELLOW": {"tint": Color(1.0, 0.85, 0.5), "emit": Color(1.6, 1.2, 0.5)},
			"LIGHTS_WHITE001": {"tint": Color.WHITE, "emit": Color(1.5, 1.45, 1.3)},
			"CN_EXIT1": {"tint": Color(1, 0.1, 0.05), "emit": Color(1.4, 0.12, 0.05)},
			"FFPV_EXIT": {"tint": Color(1, 0.05, 0.05), "emit": Color(1.4, 0.05, 0.05)},
			"CN_MS_SCREEN": {"tint": Color(0.10, 0.13, 0.16), "emit": Color(0.05, 0.09, 0.12)},
			"CN_MS_OFF": {"tint": Color(0.05, 0.05, 0.06)},
			"CN_STATIC": {"tint": Color(0.2, 0.22, 0.25), "emit": Color(0.1, 0.12, 0.15)},
			"CN_DESK_TOP": {"tint": Color(0.16, 0.12, 0.09)},
			"CN_DESK_TOP_L": {"tint": Color(0.16, 0.12, 0.09)},
			"CN_FNWMH_HALL": {"tint": Color(0.10, 0.09, 0.09)},
			"CN_COVE_CURTAIN": {"tint": Color(0.27, 0.06, 0.32), "two_sided": true},
			"Chrome": {"tint": Color(0.5, 0.5, 0.52)},
			"CN_WIRES": "drop", "OMC_OUTLINE": "drop", "CN_EE_CEREAL": "drop", "CN_LETSPARTY": "drop",
			"CN_FTFOXY_POSTER": "drop", "CN_FREDBEAR_POSTER": "drop", "CN_FTFREDDY_POSTER": "drop", "CN_PUPPET_POSTER": "drop",
			"CN_DRAWING_BONNIE": "drop", "CN_DRAWING_FOXY": "drop", "CN_DRAWING_BB": "drop", "CN_DRAWING_FREDDY": "drop",
			"CN_DRAWING1": "drop", "CN_DRAWING2": "drop", "CN_DRAWING3": "drop", "CN_DRAWING4": "drop", "CN_DRAWING5": "drop", "CN_DRAWING6": "drop",
		},
	},
	"backroom": {
		"map": "map_fapnaf_backroom", "samples": 28, "ambient": [0.19, 0.2, 0.23], "loose": "^lucecitas",
		"lamps": [{"node": "^LUZ visible", "power": 140.0, "color": Color(1.0, 0.9, 0.74), "flicker": 0.12}],
		"auto_lamps": {"every": 8.0, "power": 95.0, "color": Color(0.85, 0.95, 1.0), "broken": 0.3, "flicker": 0.2},
		"doors": [
			{"at": Vector3(43.23, -1.98, 27.2), "fit": Vector2(26.374, 28.089)}, {"at": Vector3(49.78, -1.98, 27.2), "fit": Vector2(26.374, 28.089)},
			{"at": Vector3(53.44, -1.98, 27.2), "fit": Vector2(26.289, 28.109)},
			{"at": Vector3(29.33, -2.08, 57.79)}, {"at": Vector3(29.43, -2.07, 64.64)}, {"at": Vector3(25.22, -2.06, 71.4)},
			{"at": Vector3(51.6, -2.06, 73.13), "shut": true},
			{"at": Vector3(81.78, -1.89, 41.54), "shut": true}, {"at": Vector3(75.22, -1.59, 61.97), "shut": true},
			# Frames that never had a leaf: the first one opened on the void.
			{"at": Vector3(43.21, -2.033, 37.4), "leaf": Vector3(0.08, 2.63, 1.625), "picture": "porte_metal", "shut": true},
			{"at": Vector3(60.21, -2.033, 51.004), "leaf": Vector3(0.08, 2.63, 1.625), "picture": "porte_metal"},
			{"at": Vector3(25.88, -2.033, 37.299), "leaf": Vector3(0.08, 2.63, 1.625), "picture": "porte_metal"},
			{"at": Vector3(65.19, -2.04, 59.4), "leaf": Vector3(1.68, 2.62, 0.08), "picture": "porte_bois"},
			{"at": Vector3(27.8, -2.05, 73.21), "leaf": Vector3(1.625, 2.63, 0.08), "picture": "porte_metal"},
			{"at": Vector3(39.64, -2.033, 44.2), "leaf": Vector3(0.08, 2.63, 1.625), "picture": "porte_bois"},
			# Holes with nothing but a handle and a sign in the air: a leaf, in the frames built below.
			{"at": Vector3(41.4, -2.07, 49.12), "leaf": Vector3(1.64, 2.6, 0.08), "picture": "porte_metal"},
			{"at": Vector3(56.785, -2.07, 44.2), "leaf": Vector3(0.08, 2.6, 1.64), "picture": "porte_bois"},
		],
		"patches": [
			# The frames of two doorways.
			{"box": [Vector3(40.47, -3.4, 48.8), Vector3(40.57, -0.66, 49.34)], "material": "color:#2f3236", "metres": 1.0},
			{"box": [Vector3(42.23, -3.4, 48.8), Vector3(42.33, -0.66, 49.34)], "material": "color:#2f3236", "metres": 1.0},
			{"box": [Vector3(40.47, -0.76, 48.8), Vector3(42.33, -0.66, 49.34)], "material": "color:#2f3236", "metres": 1.0},
			{"box": [Vector3(56.66, -3.4, 43.27), Vector3(56.9, -0.66, 43.37)], "material": "color:#2f3236", "metres": 1.0},
			{"box": [Vector3(56.66, -3.4, 45.03), Vector3(56.9, -0.66, 45.13)], "material": "color:#2f3236", "metres": 1.0},
			{"box": [Vector3(56.66, -0.76, 43.27), Vector3(56.9, -0.66, 45.13)], "material": "color:#2f3236", "metres": 1.0},
			# The two rooms that were open on the void: their missing walls.
			{"box": [Vector3(22.62, -3.4, 38.7), Vector3(22.72, 0, 42.45)], "material": "Plaster_Trims_WALL"},
			{"box": [Vector3(60.1, -3.4, 49.24), Vector3(63.5, 0, 49.34)], "material": "Plaster_Trims_WALL"},
			{"box": [Vector3(63.36, -3.4, 49.0), Vector3(63.46, 0, 52.6)], "material": "Plaster_Trims_WALL"},
			{"box": [Vector3(60.1, -3.4, 52.42), Vector3(63.5, 0, 52.52)], "material": "Plaster_Trims_WALL"},
			{"box": [Vector3(19.27, -3.4, 69.6), Vector3(19.37, 0, 73.0)], "material": "Plaster_Trims_WALL"},
			{"box": [Vector3(56.6, -3.4, 70.3), Vector3(56.7, 0, 73.1)], "material": "Plaster_Trims_WALL"},
			# The stage was a carpet in the air, open on the void under it and above it: a beam in front, both ends
			# closed, a step on each side, and something under the two loudspeakers.
			{"box": [Vector3(38.0, -3.4, 68.86), Vector3(50.4, -2.9, 69.74)], "material": "tex:bois", "metres": 1.5},
			{"box": [Vector3(39.66, -3.4, 69.7), Vector3(39.72, -2.9, 73.1)], "material": "tex:bois", "metres": 1.5},
			{"box": [Vector3(49.88, -3.4, 69.7), Vector3(49.94, -2.9, 73.1)], "material": "tex:bois", "metres": 1.5},
			{"box": [Vector3(38.9, -3.4, 69.74), Vector3(39.66, -3.15, 73.1)], "material": "tex:bois", "metres": 1.5},
			{"box": [Vector3(49.94, -3.4, 69.74), Vector3(50.6, -3.15, 73.1)], "material": "tex:bois", "metres": 1.5},
			{"box": [Vector3(39.66, -2.98, 73.02), Vector3(49.94, -2.605, 73.4)], "material": "tex:bois", "metres": 1.5},
			{"box": [Vector3(38.6, 1.7, 68.6), Vector3(52.4, 1.8, 73.5)], "material": "Plaster_Trims_WALL"},
			{"box": [Vector3(38.14, -2.9, 68.88), Vector3(38.73, -2.54, 69.32)], "material": "color:#1b1c1f", "metres": 1.0},
			{"box": [Vector3(49.64, -2.9, 68.88), Vector3(50.24, -2.57, 69.42)], "material": "color:#1b1c1f", "metres": 1.0},
			# What goes on around the air ducts, in walls that had a hole as large as a door, and the dark end of each.
			{"box": [Vector3(74.4, -3.46, 35.55), Vector3(74.66, -1.9, 35.69)], "like": Vector3(74.2, -2.5, 35.7)},
			{"box": [Vector3(76.05, -3.46, 35.55), Vector3(76.45, -1.9, 35.69)], "like": Vector3(76.7, -2.5, 35.7)},
			{"box": [Vector3(74.4, -1.985, 35.55), Vector3(76.45, -0.6, 35.69)], "like": Vector3(74.2, -1.0, 35.7)},
			{"box": [Vector3(26.2, -3.46, 76.51), Vector3(26.39, -1.8, 76.9)], "like": Vector3(26.2, -2.5, 76.5)},
			{"box": [Vector3(27.99, -3.46, 76.51), Vector3(28.3, -1.8, 76.9)], "like": Vector3(28.5, -2.5, 76.5)},
			{"box": [Vector3(26.2, -1.92, 76.51), Vector3(28.3, -1.8, 76.6)], "like": Vector3(27.2, -1.5, 76.5)},
			{"box": [Vector3(25.8, -3.46, 32.9), Vector3(26.09, -1.4, 33.225)], "like": Vector3(26.1, -2.5, 32.6)},
			{"box": [Vector3(25.8, -1.82, 32.2), Vector3(26.09, 0, 35.65)], "like": Vector3(26.1, -1.7, 32.5)},
			{"box": [Vector3(45.5, -3.46, 25.2), Vector3(45.65, -1.4, 25.49)], "like": Vector3(45.2, -2.5, 25.5)},
			{"box": [Vector3(47.355, -3.46, 25.2), Vector3(47.5, -1.4, 25.49)], "like": Vector3(47.8, -2.5, 25.5)},
			{"box": [Vector3(44.75, -1.81, 25.2), Vector3(48.25, 0, 25.465)], "like": Vector3(45.2, -1.7, 25.5)},
			{"box": [Vector3(12.2, -3.46, 54.5), Vector3(12.6, -1.7, 54.775)], "like": Vector3(12.61, -2.5, 54.3)},
			{"box": [Vector3(12.2, -3.46, 56.375), Vector3(12.6, -1.7, 56.6)], "like": Vector3(12.61, -2.5, 56.9)},
			{"box": [Vector3(12.42, -1.75, 54.5), Vector3(12.6, -1.6, 56.6)], "like": Vector3(12.61, -1.5, 55.6)},
			{"box": [Vector3(24.65, -3.45, 33.2), Vector3(24.7, -1.9, 34.85)], "material": "color:#060606", "metres": 1.0},
			{"box": [Vector3(74.5, -3.45, 34.26), Vector3(76.2, -1.9, 34.31)], "material": "color:#060606", "metres": 1.0},
			{"box": [Vector3(45.7, -3.45, 24.0), Vector3(47.3, -1.9, 24.05)], "material": "color:#060606", "metres": 1.0},
			# Under a door that never opens: its step, and the dark behind it.
			{"box": [Vector3(43.1, -3.46, 36.55), Vector3(43.42, -3.36, 38.25)], "material": "color:#2a2b2e", "metres": 1.0},
			{"box": [Vector3(43.4, -3.46, 36.5), Vector3(43.42, -0.7, 38.3)], "material": "color:#060606", "metres": 1.0},
			# A hollow wall without its end, and a crack in the ceiling.
			{"box": [Vector3(32.57, -3.4, 56.0), Vector3(32.91, 0, 56.09)], "material": "Plaster_Trims_WALL"},
			{"box": [Vector3(46.5, 0.3, 32.2), Vector3(47.6, 0.35, 34.6)], "material": "color:#060606", "metres": 1.0},
			# Slits of a few pixels: round two more ducts, in a hollow wall, at the foot of a pillar, behind a sign.
			{"box": [Vector3(8.2, -3.45, 53.9), Vector3(8.35, -3.4, 54.84)], "material": "color:#060606", "metres": 1.0},
			{"box": [Vector3(26.4, -3.5, 76.7), Vector3(26.45, -1.8, 78.1)], "material": "color:#060606", "metres": 1.0},
			{"box": [Vector3(28.03, -3.5, 76.7), Vector3(28.08, -1.8, 78.1)], "material": "color:#060606", "metres": 1.0},
			{"box": [Vector3(26.4, -3.5, 78.04), Vector3(28.08, -1.8, 78.1)], "material": "color:#060606", "metres": 1.0},
			{"box": [Vector3(26.4, -3.52, 76.6), Vector3(28.08, -3.47, 78.1)], "material": "color:#060606", "metres": 1.0},
			{"box": [Vector3(26.4, -1.81, 76.7), Vector3(28.08, -1.76, 78.1)], "material": "color:#060606", "metres": 1.0},
			{"box": [Vector3(43.12, -3.45, 25.55), Vector3(43.36, 0.1, 25.65)], "material": "color:#060606", "metres": 1.0},
			{"box": [Vector3(55.9, -3.45, 69.7), Vector3(56.55, -3.405, 73.2)], "material": "color:#060606", "metres": 1.0},
			{"box": [Vector3(58.3, -0.3, 49.2), Vector3(59.3, 0.7, 49.25)], "material": "color:#060606", "metres": 1.0},
		],
		"materials": {
			"Magenta": "unseen",
			"Dec_Puddle_A": "drop", "Dec_Puddle_B": "drop", "Dec_Puddle_FULL": "drop",
			"SUPERNULO": "drop", "SUPERNULO 2": "drop", "SOMBRA": "drop",
			"SANGRE BLOOD 9": "drop", "PRUEBA CHELE DESHACE 1": "drop", "VELLO PUBICO": "drop",
			"Front Counter": {"tint": Color(0.30, 0.20, 0.14)},
			"Metal": {"tint": Color(0.42, 0.43, 0.45)},
			"VIDRIO SUCIO": GLASS, "glass": GLASS, "transparan": GLASS, "Glass1": GLASS, "Beer Glass": GLASS,
			"LUZ": {"emit": Color(1.6, 1.45, 1.2)}, "LUZ 1": {"emit": Color(1.6, 1.45, 1.2)}, "LUZ 2": {"emit": Color(1.6, 1.45, 1.2)}, "LUZ VIDRIO": {"emit": Color(1.4, 1.3, 1.1)},
			"Roof_Gold 2": {"tint": Color(1.0, 0.25, 0.6), "emit": Color(0.5, 0.05, 0.25)},
			"Plaster_Red_Damaged": {"mode": "opaque", "tint": Color(0.68, 0.34, 0.16)},
			"atlas": NEON, "atlas 1": NEON, "atlas 2": NEON, "atlas LOGO": NEON, "atlas BAR": NEON, "atlas BAR 1": NEON,
			"atlas PERSONAJES": NEON, "atlas PERSONAJES 1": NEON, "atlas PERSONAJES 2": NEON,
			"LUCES_VALE": NEON, "LUCES_ROSAS": NEON, "ESTRELLITAS": NEON, "ESTRELLITAS 1": NEON, "ESTRELLITAS 2": NEON,
			"LUZ 7": NEON, "FLUORECENTE": NEON, "FLUORECENTE2": NEON, "FLUORECENTE XD 1": NEON, "SignsExit0003_2_S (1)": NEON,
			"PANTALLA ARCADE2": NEON, "FRENNI CARTEL": NEON, "FRENNI CARTEL 1": NEON,
		},
	},
	"niveau0": {"ambient": [0.14, 0.13, 0.085], "samples": 32},
	"jeux": {"ambient": [0.16, 0.145, 0.18], "samples": 32},
	"piscines": {"ambient": [0.12, 0.17, 0.19], "samples": 32},
	"ecole": {"ambient": [0.14, 0.155, 0.165], "samples": 32},
	"parking": {"ambient": [0.14, 0.14, 0.145], "samples": 32},
}


static func ids() -> Array:
	return LEVELS.keys()


# The change for a material (names carry the source game's folder in front: ..._TEXTURES_CN_FLOOR).
static func change(def: Dictionary, name: String) -> Variant:
	var table: Dictionary = def.get("materials", {})
	if table.has(name):
		return table[name]
	for key: String in table:
		if name.ends_with("TEXTURES_" + key):
			return table[key]
	return null
