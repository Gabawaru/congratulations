extends RefCounted
# What moves in Baie-Néon: cars (their wheels apart), the big wheel and its cabins, cones, the little
# robot, the plane of the journeys. Same pictures as the town (town_bake.gd), one draw each.
# Cars have their nose towards -z, their wheels on the ground at y = 0. In the colours of the
# vertices, alpha holds the picture and a mode: 0 plain, 1 painted, 2 lamps, 3 brake lights.

const Faces := preload("res://addons/nuit_bake/town_faces.gd")
const Maker := preload("res://addons/nuit_bake/make_town.gd")
const Geo := preload("res://addons/nuit_bake/geo.gd")

const NOSE := Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3.ZERO)  # +x to -z

# What fits in a hand or on a shelf. Each part: [shape, middle, dimensions, picture, colour, shines?]; shapes: "b" a box,
# "t" a tube (radius, height, radius of its top), "o" a ball (radius).
const SMALL := {
	"tele": [["b", Vector3(0, 0.04, 0), Vector3(0.4, 0.04, 0.22), "blanc", Color(0.1, 0.1, 0.12)], ["b", Vector3(0, 0.38, 0), Vector3(1.04, 0.62, 0.06), "blanc", Color(0.08, 0.08, 0.1)], ["b", Vector3(0, 0.38, 0.034), Vector3(0.96, 0.54, 0.004), "blanc", Color(0.2, 0.3, 0.42)]],
	"console": [["b", Vector3(0, 0.05, 0), Vector3(0.34, 0.09, 0.26), "blanc", Color(0.93, 0.94, 0.97)], ["b", Vector3(0, 0.06, 0.132), Vector3(0.3, 0.02, 0.004), "tube", Color(0.3, 0.7, 1.0), true], ["b", Vector3(0.26, 0.03, 0.05), Vector3(0.14, 0.05, 0.1), "blanc", Color(0.15, 0.15, 0.18)]],
	"ordi": [["b", Vector3(0, 0.012, 0.05), Vector3(0.36, 0.02, 0.25), "metal", Color(0.9, 0.92, 0.96)], ["b", Vector3(0, 0.14, -0.1), Vector3(0.36, 0.25, 0.014), "metal", Color(0.9, 0.92, 0.96)], ["b", Vector3(0, 0.14, -0.091), Vector3(0.33, 0.22, 0.004), "tube", Color(0.45, 0.7, 1.0), true]],
	"tablette": [["b", Vector3(0, 0.1, 0), Vector3(0.26, 0.18, 0.012), "blanc", Color(0.12, 0.12, 0.14)], ["b", Vector3(0, 0.1, 0.007), Vector3(0.23, 0.15, 0.003), "tube", Color(0.5, 0.9, 0.8), true]],
	"drone": [["b", Vector3(0, 0.07, 0), Vector3(0.16, 0.06, 0.2), "blanc", Color(0.25, 0.27, 0.32)], ["b", Vector3(0, 0.1, 0), Vector3(0.46, 0.012, 0.03), "metal", Color(0.8, 0.8, 0.84)], ["b", Vector3(0, 0.1, 0), Vector3(0.03, 0.012, 0.46), "metal", Color(0.8, 0.8, 0.84)], ["t", Vector3(0.22, 0.11, 0), Vector3(0.09, 0.008, 0.09), "blanc", Color(0.9, 0.3, 0.3)], ["t", Vector3(-0.22, 0.11, 0), Vector3(0.09, 0.008, 0.09), "blanc", Color(0.9, 0.3, 0.3)], ["t", Vector3(0, 0.11, 0.22), Vector3(0.09, 0.008, 0.09), "blanc", Color(0.9, 0.3, 0.3)], ["t", Vector3(0, 0.11, -0.22), Vector3(0.09, 0.008, 0.09), "blanc", Color(0.9, 0.3, 0.3)]],
	"bague": [["b", Vector3(0, 0.03, 0), Vector3(0.11, 0.06, 0.11), "blanc", Color(0.2, 0.1, 0.3)], ["t", Vector3(0, 0.06, 0), Vector3(0.034, 0.012, 0.034), "metal", Color(1.6, 1.3, 0.6)], ["o", Vector3(0, 0.09, 0), Vector3(0.018, 0, 0), "tube", Color(0.8, 0.95, 1.0), true]],
	"montre": [["t", Vector3(0, 0.0, 0), Vector3(0.04, 0.09, 0.04), "blanc", Color(0.25, 0.2, 0.2)], ["t", Vector3(0, 0.03, 0), Vector3(0.05, 0.03, 0.05), "metal", Color(1.6, 1.3, 0.6)]],
	"collier": [["t", Vector3(0, 0, 0), Vector3(0.09, 0.2, 0.045), "blanc", Color(0.15, 0.17, 0.25)], ["t", Vector3(0, 0.1, 0), Vector3(0.082, 0.015, 0.075), "metal", Color(1.5, 1.25, 0.6)], ["o", Vector3(0, 0.09, 0.08), Vector3(0.02, 0, 0), "tube", Color(1.0, 0.35, 0.45), true]],
	"lingot": [["b", Vector3(-0.07, 0.03, 0), Vector3(0.12, 0.06, 0.26), "metal", Color(1.7, 1.35, 0.5)], ["b", Vector3(0.07, 0.03, 0), Vector3(0.12, 0.06, 0.26), "metal", Color(1.6, 1.25, 0.45)], ["b", Vector3(0, 0.09, 0), Vector3(0.12, 0.06, 0.26), "metal", Color(1.75, 1.4, 0.55)]],
	"liasse": [["b", Vector3(-0.09, 0.03, 0), Vector3(0.16, 0.06, 0.08), "blanc", Color(0.5, 0.72, 0.52)], ["b", Vector3(0.09, 0.03, 0.02), Vector3(0.16, 0.06, 0.08), "blanc", Color(0.46, 0.68, 0.5)], ["b", Vector3(0, 0.09, 0), Vector3(0.16, 0.06, 0.08), "blanc", Color(0.55, 0.76, 0.56)], ["b", Vector3(0, 0.09, 0), Vector3(0.03, 0.064, 0.084), "blanc", Color(0.95, 0.9, 0.7)]],
	"tableau": [["b", Vector3(0, 0.3, 0), Vector3(0.7, 0.54, 0.04), "metal", Color(1.4, 1.1, 0.6)], ["b", Vector3(0, 0.3, 0.021), Vector3(0.6, 0.44, 0.004), "tapis", Color.WHITE]],
	"vase": [["t", Vector3(0, 0, 0), Vector3(0.07, 0.16, 0.12), "blanc", Color(0.3, 0.5, 0.75)], ["t", Vector3(0, 0.16, 0), Vector3(0.12, 0.12, 0.05), "blanc", Color(0.9, 0.93, 0.97)], ["t", Vector3(0, 0.28, 0), Vector3(0.05, 0.04, 0.07), "blanc", Color(0.3, 0.5, 0.75)]],
	"peluche": [["o", Vector3(0, 0.13, 0), Vector3(0.12, 0, 0), "blanc", Color(0.6, 0.4, 0.26)], ["o", Vector3(0, 0.3, 0), Vector3(0.09, 0, 0), "blanc", Color(0.62, 0.42, 0.28)], ["o", Vector3(0.07, 0.38, 0), Vector3(0.035, 0, 0), "blanc", Color(0.6, 0.4, 0.26)], ["o", Vector3(-0.07, 0.38, 0), Vector3(0.035, 0, 0), "blanc", Color(0.6, 0.4, 0.26)], ["o", Vector3(0, 0.28, 0.075), Vector3(0.04, 0, 0), "blanc", Color(0.92, 0.8, 0.62)]],
	"cartes": [["b", Vector3(0, 0.01, 0), Vector3(0.18, 0.012, 0.11), "blanc", Color(0.95, 0.35, 0.4)], ["b", Vector3(0.03, 0.022, 0.02), Vector3(0.18, 0.012, 0.11), "blanc", Color(0.35, 0.7, 0.95)], ["b", Vector3(-0.02, 0.034, 0), Vector3(0.18, 0.012, 0.11), "blanc", Color(0.98, 0.8, 0.3)]],
	"cadeau": [["b", Vector3(0, 0.15, 0), Vector3(0.4, 0.3, 0.4), "blanc", Color(0.85, 0.14, 0.18)], ["b", Vector3(0, 0.152, 0), Vector3(0.07, 0.305, 0.405), "blanc", Color(1.0, 0.85, 0.4)], ["b", Vector3(0, 0.152, 0), Vector3(0.405, 0.305, 0.07), "blanc", Color(1.0, 0.85, 0.4)], ["o", Vector3(0.05, 0.33, 0), Vector3(0.05, 0, 0), "blanc", Color(1.0, 0.85, 0.4)], ["o", Vector3(-0.05, 0.33, 0), Vector3(0.05, 0, 0), "blanc", Color(1.0, 0.85, 0.4)]],
	"cadeau_b": [["b", Vector3(0, 0.11, 0), Vector3(0.52, 0.22, 0.34), "blanc", Color(0.16, 0.55, 0.32)], ["b", Vector3(0, 0.112, 0), Vector3(0.06, 0.225, 0.345), "blanc", Color(0.96, 0.95, 0.92)], ["b", Vector3(0, 0.112, 0), Vector3(0.525, 0.225, 0.06), "blanc", Color(0.96, 0.95, 0.92)], ["o", Vector3(0, 0.25, 0), Vector3(0.05, 0, 0), "blanc", Color(0.96, 0.95, 0.92)]],
	"bougies": [["t", Vector3(0, 0, 0), Vector3(0.07, 0.015, 0.055), "metal", Color(1.5, 1.2, 0.6)], ["t", Vector3(0, 0.015, 0), Vector3(0.012, 0.19, 0.012), "metal", Color(1.5, 1.2, 0.6)], ["b", Vector3(0, 0.198, 0), Vector3(0.25, 0.014, 0.014), "metal", Color(1.5, 1.2, 0.6)],
		["t", Vector3(-0.12, 0.2, 0), Vector3(0.014, 0.11, 0.014), "blanc", Color(0.98, 0.95, 0.86)], ["t", Vector3(0, 0.2, 0), Vector3(0.014, 0.15, 0.014), "blanc", Color(0.98, 0.95, 0.86)], ["t", Vector3(0.12, 0.2, 0), Vector3(0.014, 0.11, 0.014), "blanc", Color(0.98, 0.95, 0.86)],
		["t", Vector3(-0.12, 0.315, 0), Vector3(0.014, 0.05, 0.001), "tube", Color(1.0, 0.72, 0.28), true], ["t", Vector3(0, 0.355, 0), Vector3(0.014, 0.05, 0.001), "tube", Color(1.0, 0.72, 0.28), true], ["t", Vector3(0.12, 0.315, 0), Vector3(0.014, 0.05, 0.001), "tube", Color(1.0, 0.72, 0.28), true]],
	"burger": [["t", Vector3(0, 0, 0), Vector3(0.09, 0.03, 0.095), "blanc", Color(0.9, 0.62, 0.3)], ["t", Vector3(0, 0.03, 0), Vector3(0.1, 0.022, 0.1), "blanc", Color(0.34, 0.16, 0.1)], ["t", Vector3(0, 0.052, 0), Vector3(0.105, 0.012, 0.105), "blanc", Color(1.0, 0.78, 0.2)], ["t", Vector3(0, 0.064, 0), Vector3(0.108, 0.012, 0.108), "blanc", Color(0.4, 0.72, 0.3)], ["t", Vector3(0, 0.076, 0), Vector3(0.095, 0.05, 0.04), "blanc", Color(0.92, 0.64, 0.3)]],
	"boisson": [["t", Vector3(0, 0, 0), Vector3(0.035, 0.13, 0.048), "blanc", Color(0.9, 0.2, 0.22)], ["t", Vector3(0, 0.13, 0), Vector3(0.05, 0.01, 0.05), "blanc", Color(0.97, 0.97, 0.97)], ["t", Vector3(0.012, 0.14, 0), Vector3(0.005, 0.07, 0.005), "blanc", Color(1.0, 0.85, 0.4)]],
	"plateau": [["b", Vector3(0, 0.01, 0), Vector3(0.44, 0.02, 0.32), "blanc", Color(0.75, 0.3, 0.25)], ["t", Vector3(-0.09, 0.02, 0), Vector3(0.09, 0.05, 0.1), "blanc", Color(0.9, 0.62, 0.3)], ["t", Vector3(-0.09, 0.07, 0), Vector3(0.095, 0.045, 0.04), "blanc", Color(0.92, 0.64, 0.3)], ["t", Vector3(0.12, 0.02, -0.06), Vector3(0.035, 0.13, 0.048), "blanc", Color(0.9, 0.2, 0.22)], ["b", Vector3(0.12, 0.05, 0.08), Vector3(0.1, 0.07, 0.06), "blanc", Color(1.0, 0.82, 0.35)]],
	"verre": [["t", Vector3(0, 0, 0), Vector3(0.032, 0.1, 0.045), "tube", Color(0.35, 0.95, 0.75), true], ["b", Vector3(0.02, 0.12, 0), Vector3(0.006, 0.09, 0.006), "blanc", Color(1.0, 0.4, 0.6)]],
	"lettre": [["b", Vector3(0, 0.09, 0), Vector3(0.26, 0.17, 0.012), "blanc", Color(0.97, 0.95, 0.88)], ["b", Vector3(0.09, 0.14, 0.007), Vector3(0.05, 0.05, 0.003), "blanc", Color(0.85, 0.2, 0.25)], ["b", Vector3(-0.03, 0.07, 0.007), Vector3(0.12, 0.012, 0.003), "blanc", Color(0.3, 0.3, 0.4)]],
	"colis": [["b", Vector3(0, 0.17, 0), Vector3(0.46, 0.34, 0.36), "carton", Color.WHITE], ["b", Vector3(0, 0.342, 0), Vector3(0.07, 0.004, 0.364), "blanc", Color(0.85, 0.75, 0.55)]],
	"outils": [["b", Vector3(0, 0.11, 0), Vector3(0.46, 0.2, 0.2), "metal", Color(1.1, 0.25, 0.22)], ["b", Vector3(0, 0.25, 0), Vector3(0.3, 0.03, 0.03), "blanc", Color(0.15, 0.15, 0.17)], ["b", Vector3(0.14, 0.23, 0), Vector3(0.03, 0.06, 0.03), "blanc", Color(0.15, 0.15, 0.17)], ["b", Vector3(-0.14, 0.23, 0), Vector3(0.03, 0.06, 0.03), "blanc", Color(0.15, 0.15, 0.17)]],
	"extincteur": [["t", Vector3(0, 0, 0), Vector3(0.09, 0.42, 0.09), "blanc", Color(0.9, 0.12, 0.12)], ["t", Vector3(0, 0.42, 0), Vector3(0.07, 0.06, 0.03), "blanc", Color(0.9, 0.12, 0.12)], ["b", Vector3(0, 0.5, -0.05), Vector3(0.04, 0.03, 0.18), "blanc", Color(0.12, 0.12, 0.14)]],
	"canne": [["t", Vector3(0, 0, 0), Vector3(0.016, 2.1, 0.005), "blanc", Color(0.5, 0.3, 0.2)], ["t", Vector3(0, 0, 0), Vector3(0.022, 0.34, 0.022), "blanc", Color(0.12, 0.12, 0.14)], ["o", Vector3(0.03, 0.38, 0), Vector3(0.035, 0, 0), "metal", Color(0.9, 0.92, 0.95)]],
	"poisson": [["o", Vector3(0, 0.1, 0), Vector3(0.09, 0, 0), "metal", Color(0.75, 0.88, 1.0)], ["b", Vector3(-0.14, 0.1, 0), Vector3(0.12, 0.1, 0.05), "metal", Color(0.75, 0.88, 1.0)], ["b", Vector3(-0.24, 0.1, 0), Vector3(0.07, 0.17, 0.02), "metal", Color(0.6, 0.75, 0.9)], ["o", Vector3(0.05, 0.13, 0.06), Vector3(0.015, 0, 0), "blanc", Color(0.05, 0.05, 0.05)]],
	"sac": [["o", Vector3(0, 0.18, 0), Vector3(0.18, 0, 0), "blanc", Color(0.5, 0.42, 0.3)], ["t", Vector3(0, 0.3, 0), Vector3(0.09, 0.1, 0.12), "blanc", Color(0.5, 0.42, 0.3)], ["b", Vector3(0, 0.2, 0.17), Vector3(0.12, 0.12, 0.02), "blanc", Color(0.95, 0.85, 0.4)]],
	"valise": [["b", Vector3(0, 0.3, 0), Vector3(0.44, 0.58, 0.22), "blanc", Color(0.25, 0.42, 0.62)], ["b", Vector3(0, 0.62, 0), Vector3(0.18, 0.06, 0.03), "metal", Color(0.7, 0.7, 0.74)], ["b", Vector3(0, 0.3, 0), Vector3(0.45, 0.04, 0.23), "blanc", Color(0.18, 0.3, 0.46)]],
	"nain": [["t", Vector3(0, 0, 0), Vector3(0.09, 0.2, 0.07), "blanc", Color(0.25, 0.45, 0.8)], ["o", Vector3(0, 0.25, 0), Vector3(0.07, 0, 0), "blanc", Color(0.95, 0.76, 0.62)], ["t", Vector3(0, 0.16, 0.03), Vector3(0.05, 0.09, 0.06), "blanc", Color(0.97, 0.97, 0.95)], ["t", Vector3(0, 0.28, 0), Vector3(0.075, 0.2, 0.005), "blanc", Color(0.9, 0.15, 0.15)]],
	"jeton": [["t", Vector3(0, 0.1, 0), Vector3(0.12, 0.03, 0.12), "metal", Color(1.6, 1.25, 0.5)], ["t", Vector3(0, 0.131, 0), Vector3(0.08, 0.004, 0.08), "tube", Color(1.0, 0.5, 0.7), true]],
	"pile": [["t", Vector3(0, 0, 0), Vector3(0.1, 0.34, 0.1), "blanc", Color(0.14, 0.14, 0.16)], ["t", Vector3(0, 0.24, 0), Vector3(0.102, 0.1, 0.102), "metal", Color(1.5, 1.1, 0.5)], ["t", Vector3(0, 0.34, 0), Vector3(0.035, 0.035, 0.035), "metal", Color(0.9, 0.9, 0.94)]],
	"photo": [["b", Vector3(0, 0.12, 0), Vector3(0.2, 0.24, 0.01), "blanc", Color(0.98, 0.97, 0.94)], ["b", Vector3(0, 0.14, 0.006), Vector3(0.17, 0.16, 0.003), "ecrans", Color.WHITE]],
	"telephone": [["b", Vector3(0, 0.075, 0), Vector3(0.075, 0.15, 0.01), "blanc", Color(0.1, 0.1, 0.12)], ["b", Vector3(0, 0.077, 0.006), Vector3(0.066, 0.13, 0.003), "tube", Color(0.55, 0.85, 1.0), true]],
	"ballon": [["o", Vector3(0, 0, 0), Vector3(0.12, 0, 0), "blanc", Color(0.92, 0.45, 0.16)]],
	"impulsion": [["b", Vector3(0, 0.02, -0.12), Vector3(0.05, 0.075, 0.28), "blanc", Color(0.9, 0.92, 0.97)], ["b", Vector3(0, -0.06, 0.01), Vector3(0.04, 0.12, 0.05), "blanc", Color(0.15, 0.16, 0.2)], ["t", Vector3(0, 0.055, -0.1), Vector3(0.02, 0.03, 0.02), "tube", Color(0.3, 0.9, 1.0), true], ["b", Vector3(0, 0.02, -0.27), Vector3(0.03, 0.03, 0.04), "tube", Color(0.3, 0.9, 1.0), true]],
	"peinture": [["b", Vector3(0, 0.02, -0.16), Vector3(0.05, 0.06, 0.4), "blanc", Color(0.98, 0.55, 0.15)], ["b", Vector3(0, -0.06, 0.01), Vector3(0.04, 0.12, 0.05), "blanc", Color(0.15, 0.16, 0.2)], ["o", Vector3(0, 0.12, -0.08), Vector3(0.07, 0, 0), "blanc", Color(0.95, 0.25, 0.6)]],
	"confettis": [["t", Vector3(0, 0, 0), Vector3(0.05, 0.01, 0.05), "blanc", Color(0.9, 0.75, 0.2)], ["b", Vector3(0, 0.03, -0.18), Vector3(0.11, 0.11, 0.42), "blanc", Color(0.55, 0.25, 0.75)], ["b", Vector3(0, 0.03, -0.4), Vector3(0.14, 0.14, 0.05), "blanc", Color(1.0, 0.8, 0.3)], ["b", Vector3(0, -0.07, 0.0), Vector3(0.04, 0.12, 0.05), "blanc", Color(0.15, 0.16, 0.2)]],
}

var said := ""
var town: Maker
var g: Faces


# The arcade's builder without its wheels: here they turn.
class Kit extends "res://addons/nuit_bake/make_levels.gd":
	var with_wheels := false

	func _wheel(xf: Transform3D, x: float, z: float, r: float) -> void:
		if with_wheels:
			super(xf, x, z, r)


func pack() -> PackedScene:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/town_model.gdshader")
	var glass := ShaderMaterial.new()
	glass.shader = load("res://shaders/town_glass.gdshader")
	var root := Node3D.new()
	root.name = "Objets"
	root.set_meta("look", material)
	var list := {"berline": _car.bind(false), "break": _car.bind(true), "taxi": _taxi, "camionnette": _van, "bar": _patrol, "cabriolet": _convertible,
		"roue": _tyre, "cone": _cone, "poubelle": _can, "grande_roue": _big_wheel, "cabine": _cabin, "boulon": _robot, "caisse": _crate, "caisse0": _crate_open,
		"avion": _plane, "bouquet": _flowers, "pizza": _pizza}
	for name: String in SMALL:
		list[name] = _small.bind(name)
	list.merge({"sapin": _fir.bind(5.6), "sapin_petit": _fir.bind(1.9), "bonhomme": _snowman, "sucre": _candy, "guirlande": _garland, "traineau": _sleigh, "renne": _reindeer, "neocafe": _stand})
	for name: String in list:
		town = Maker.new()
		g = town.g
		g.solid = Faces.NONE
		var mesh := ArrayMesh.new()
		var arrays: Array = list[name].call()
		_append(arrays, _from_quads(Faces.SOLID))
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _mesh(arrays))
		mesh.surface_set_material(0, material)
		var panes := _from_quads(Faces.GLASS)
		if not panes[0].is_empty():
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _mesh(panes))
			mesh.surface_set_material(1, glass)
		var mi := MeshInstance3D.new()
		mi.name = name
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		mi.owner = root
		said += "%s %d, " % [name, arrays[5].size() / 3]
	var out := PackedScene.new()
	out.pack(root)
	root.free()
	return out


# --- arrays: [v, n, uv, uv2 (none), colour, idx] ---

static func _none() -> Array:
	return [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), null, PackedColorArray(), PackedInt32Array()]


static func _append(to: Array, more: Array) -> void:
	var base: int = to[0].size()
	for k: int in [0, 1, 2, 4]:
		to[k].append_array(more[k])
	for i: int in more[5]:
		to[5].append(base + i)


static func _mesh(a: Array) -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = a[0]
	arrays[Mesh.ARRAY_NORMAL] = a[1]
	arrays[Mesh.ARRAY_TEX_UV] = a[2]
	arrays[Mesh.ARRAY_COLOR] = a[4]
	arrays[Mesh.ARRAY_INDEX] = a[5]
	return arrays


func _from_quads(kind: int) -> Array:
	var out := _none()
	for q in g.kind.size():
		if g.kind[q] != kind:
			continue
		var c := g.tint[q]
		if (c.a8 >> 6) >= Faces.SELF:
			c.a8 = (c.a8 & 63) + 2 * 64
		else:
			c.a8 = (c.a8 & 63) + (64 if g.fine == -1.0 else 0)
		var base: int = out[0].size()
		for k in 4:
			out[0].append(g.pos[q * 4 + k])
			out[1].append(g.nor[q * 4 + k])
			out[2].append(g.uvs[q * 4 + k])
			out[4].append(c)
		out[5].append_array([base, base + 3, base + 2, base, base + 2, base + 1])
	return out


# The parts of a builder of the arcade. keep: which ones; plain: painted over in one colour.
func _from_kit(kit: Kit, keep := Callable(), over := {}) -> Array:
	var out := _none()
	var geo: Geo = kit.geo
	for p: Dictionary in geo.parts:
		if not p.shown or (keep.is_valid() and not keep.call(p)):
			continue
		var m: Dictionary = geo.materials[p.material]
		var name := String(m.name)
		var layer := "blanc"
		var mode := 0
		var color: Color = m.tint
		if name.begins_with("carrosserie"):
			layer = "carrosserie"
			mode = 1
			color = Color.WHITE
		elif name.begins_with("camionnette"):
			layer = over.get("camionnette", "camionnette")
			mode = 1 if over.has("camionnette") else 0
		elif name.begins_with("voiture"):
			layer = "voiture"
			if m.emit.r > 2.0:
				mode = 2
				color = Color(1.0, 0.95, 0.8)
			elif m.emit.r > 1.0:
				mode = 3
				color = Color(1.0, 0.25, 0.2)
		color.a8 = Maker.PICTURES.find(layer) + mode * 64
		var base: int = out[0].size()
		out[0].append_array(p.v)
		out[1].append_array(p.n)
		out[2].append_array(p.uv)
		var colors := PackedColorArray()
		colors.resize(p.v.size())
		colors.fill(color)
		out[4].append_array(colors)
		for i: int in p.idx:
			out[5].append(base + i)
	return out


# --- cars ---

func _car(boot: bool) -> Array:
	var kit := Kit.new(Geo.new())
	kit.car(NOSE, "#ffffff", 1.0, boot)
	return _from_kit(kit)


func _taxi() -> Array:
	var out := _car(true)
	g.box(Transform3D(), Vector3(0, 1.53, 0.4), Vector3(0.62, 0.2, 0.24), "blanc", Color(0.95, 0.85, 0.3))
	g.mode = Faces.NEON
	for s: float in [-1.0, 1.0]:
		g.box(Transform3D(), Vector3(0, 1.53, 0.4 + s * 0.121), Vector3(0.5, 0.12, 0.005), "tube", Color(1.0, 0.9, 0.5), 1.0, "zZ")
	g.mode = Faces.OUT
	for s: float in [-1.0, 1.0]:  # a row of squares along its sides
		for k in 14:
			g.box(Transform3D(), Vector3(s * 0.874, 0.70 + 0.05 * (k % 2), -1.05 + k * 0.16), Vector3(0.01, 0.05, 0.16), "blanc", Color(0.08, 0.08, 0.09), 1.0, "xX")
	return out


func _van() -> Array:
	var kit := Kit.new(Geo.new())
	kit._van(NOSE)
	return _from_kit(kit)


# The Brigade's: a white van with a blue belt, its name on the sides and lamps on the roof.
func _patrol() -> Array:
	var kit := Kit.new(Geo.new())
	kit._van(NOSE)
	var out := _from_kit(kit, func(p: Dictionary) -> bool:
		var box := Geo.box_of(p)
		return not (box.size.x < 0.5 and box.size.z < 0.6 and box.position.y > 1.3 and absf(box.get_center().z) < 1.0 and absf(box.get_center().x) < 0.95 and box.end.y > 1.55), {"camionnette": "blanc"})
	for s: float in [-1.0, 1.0]:
		g.box(Transform3D(), Vector3(s * 0.955, 0.98, 0.1), Vector3(0.012, 0.22, 4.1), "blanc", Color(0.12, 0.3, 0.75), 1.0, "xX")
		var right := Vector3(0, 0, -s * 2.0)
		var v := 0.25  # the Brigade's board, on its sheet
		g.quad(Vector3(s * 0.972, 1.22, s * 1.35), right, Vector3(0, 0.5, 0), "panneaux2", Vector2(0, v + 0.25), Vector2(1, v))
	g.box(Transform3D(), Vector3(0, 2.2, -0.35), Vector3(1.3, 0.12, 0.3), "blanc", Color(0.12, 0.12, 0.14))
	g.mode = Faces.NEON
	for s: float in [-1.0, 1.0]:
		g.box(Transform3D(), Vector3(s * 0.42, 2.27, -0.35), Vector3(0.42, 0.16, 0.26), "tube", Color(0.25, 0.45, 1.0), 1.0, "xXYzZ")
	g.mode = Faces.OUT
	return out


# The player's: the same car whose roof was not taken off, it fell.
func _convertible() -> Array:
	var kit := Kit.new(Geo.new())
	kit.car(NOSE, "#ffffff", 1.0, true)
	var out := _from_kit(kit, func(p: Dictionary) -> bool:
		var box := Geo.box_of(p)
		if box.position.y > 0.86 and absf(box.get_center().x) < 0.72 or box.position.y > 0.86 and box.size.x > 1.0:
			return false  # the cabin
		return not (box.size.x < 1.2 and box.size.x > 1.1 and box.size.z > 3.5))  # the dark block under it
	var seat := Color(0.93, 0.86, 0.74)
	var dark := Color(0.13, 0.13, 0.15)
	g.box(Transform3D(), Vector3(0, 0.24, 0.24), Vector3(1.5, 0.08, 2.5), "blanc", dark, 1.0, "Yy")
	g.box(Transform3D(), Vector3(0, 0.45, -1.45), Vector3(1.16, 0.5, 0.9), "blanc", dark, 1.0, "xXyzZ")
	g.box(Transform3D(), Vector3(0, 0.45, 1.72), Vector3(1.16, 0.5, 0.42), "blanc", dark, 1.0, "xXyzZ")
	for s: float in [-1.0, 1.0]:  # inside the doors
		g.box(Transform3D(), Vector3(s * 0.70, 0.57, 0.24), Vector3(0.05, 0.62, 2.5), "blanc", seat * 0.8, 1.0, "xX")
		g.box(Transform3D(), Vector3(s * 0.735, 0.885, 0.24), Vector3(0.13, 0.03, 2.5), "blanc", dark, 1.0, "xXYzZ")
	g.box(Transform3D(), Vector3(0, 0.62, -0.92), Vector3(1.4, 0.6, 0.2), "blanc", dark, 1.0, "xXYZ")  # the dashboard
	g.box(Transform3D(), Vector3(0.2, 0.84, -0.81), Vector3(0.36, 0.1, 0.02), "blanc", Color(0.3, 0.75, 0.8), 1.0, "Z")
	for s: float in [-1.0, 1.0]:
		var xf := g.put(Vector3(s * 0.36, 0, 0.16))
		g.box(xf, Vector3(0, 0.42, 0), Vector3(0.5, 0.2, 0.56), "blanc", seat)
		g.box(xf * Transform3D(Basis(Vector3.RIGHT, 0.22), Vector3(0, 0.48, 0.28)), Vector3(0, 0.27, 0), Vector3(0.5, 0.58, 0.12), "blanc", seat)
	g.box(Transform3D(), Vector3(0, 0.42, 1.08), Vector3(1.34, 0.2, 0.5), "blanc", seat)
	g.box(Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 0.48, 1.32)), Vector3(0, 0.23, 0), Vector3(1.34, 0.5, 0.12), "blanc", seat)
	# the steering wheel, on the left
	var hub := Transform3D(Basis(Vector3.RIGHT, 1.15), Vector3(-0.36, 0.86, -0.62))
	for k in 12:
		var a := hub * (Vector3(cos(TAU * k / 12.0), 0, sin(TAU * k / 12.0)) * 0.17)
		var b := hub * (Vector3(cos(TAU * (k + 1) / 12.0), 0, sin(TAU * (k + 1) / 12.0)) * 0.17)
		g.bar(a, b, 0.028, "blanc", dark)
	g.bar(hub * Vector3(-0.17, 0, 0), hub * Vector3(0.17, 0, 0), 0.03, "blanc", dark)
	g.bar(hub * Vector3.ZERO, Vector3(-0.36, 0.72, -0.86), 0.05, "blanc", dark)
	# the windscreen
	var foot := [Vector3(-0.70, 0.88, -1.02), Vector3(0.70, 0.88, -1.02)]
	var top := [Vector3(-0.60, 1.27, -0.66), Vector3(0.60, 1.27, -0.66)]
	g.bar(foot[0], top[0], 0.045, "metal", Color(0.85, 0.87, 0.9))
	g.bar(foot[1], top[1], 0.045, "metal", Color(0.85, 0.87, 0.9))
	g.bar(top[0], top[1], 0.045, "metal", Color(0.85, 0.87, 0.9), true)
	g.stuff = Faces.GLASS
	g.face([foot[1], foot[0], top[0], top[1]], [Vector3(0, 0.5, -0.86), Vector3(0, 0.5, -0.86), Vector3(0, 0.5, -0.86), Vector3(0, 0.5, -0.86)], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], "blanc", Color(0.7, 0.85, 0.9))
	g.stuff = Faces.SOLID
	# what is left of the roof, held by tape
	g.box(Transform3D(), Vector3(0, 0.94, 1.5), Vector3(1.3, 0.1, 0.2), "blanc", Color(0.25, 0.22, 0.24))
	return out


func _tyre() -> Array:  # its axle along x, its outer side towards +x
	var kit := Kit.new(Geo.new())
	kit.with_wheels = true
	kit._wheel(NOSE * Transform3D(Basis(), Vector3(0, -0.32, 0)), 0.0, 0.105, 0.32)
	return _from_kit(kit)


# --- the rest ---

func _cone() -> Array:
	var kit := Kit.new(Geo.new())
	kit._cone(Transform3D())
	return _from_kit(kit)


func _can() -> Array:
	g.tube(Transform3D(), 0.95, 0.27, 0.3, 10, "metal", Color(0.55, 0.62, 0.6), 1, false)
	g.tube(Transform3D(Basis(), Vector3(0, 0.95, 0)), 0.1, 0.33, 0.2, 10, "metal", Color(0.45, 0.52, 0.5))
	g.box(Transform3D(), Vector3(0, 1.08, 0), Vector3(0.18, 0.05, 0.05), "metal", Color(0.4, 0.4, 0.42))
	return _none()


func _big_wheel() -> Array:  # its axle along z, its middle at the origin
	var colors := [Color(1.0, 0.25, 0.66), Color(0.2, 0.9, 1.0), Color(1.0, 0.75, 0.25)]
	for s: float in [-1.0, 1.0]:
		for k in 24:
			var a := TAU * k / 24.0
			var b := TAU * (k + 1) / 24.0
			for r: float in [10.4, 8.6]:
				g.mode = Faces.OUT
				g.bar(Vector3(cos(a) * r, sin(a) * r, s * 0.95), Vector3(cos(b) * r, sin(b) * r, s * 0.95), 0.14, "metal", Color(0.95, 0.96, 1.0))
				g.mode = Faces.NEON
				g.bar(Vector3(cos(a) * r, sin(a) * r, s * 1.05), Vector3(cos(b) * r, sin(b) * r, s * 1.05), 0.07, "tube", colors[k % 3])
			g.mode = Faces.OUT
			g.bar(Vector3(cos(a) * 8.6, sin(a) * 8.6, s * 0.95), Vector3(cos(b) * 10.4, sin(b) * 10.4, s * 0.95), 0.07, "metal", Color(0.9, 0.92, 0.96))
			if k % 2 == 0:
				g.bar(Vector3(cos(a) * 0.5, sin(a) * 0.5, s * 0.95), Vector3(cos(a) * 10.4, sin(a) * 10.4, s * 0.95), 0.1, "metal", Color(0.92, 0.94, 0.98))
				g.mode = Faces.NEON
				g.bar(Vector3(cos(a) * 1.4, sin(a) * 1.4, s * 1.04), Vector3(cos(a) * 8.4, sin(a) * 8.4, s * 1.04), 0.05, "tube", colors[(k / 2) % 3])
	g.mode = Faces.OUT
	for k in 12:
		var a := TAU * k / 12.0
		g.bar(Vector3(cos(a) * 10.4, sin(a) * 10.4, -0.95), Vector3(cos(a) * 10.4, sin(a) * 10.4, 0.95), 0.09, "metal", Color(0.9, 0.92, 0.96))
	g.tube(Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, -1.5)), 3.0, 0.45, 0.45, 12, "metal", Color(1.0, 0.45, 0.6))
	return _none()


func _cabin() -> Array:  # hangs from the origin
	g.box(Transform3D(), Vector3(0, -2.0, 0), Vector3(1.7, 0.1, 1.5), "planches", Color.WHITE)
	for s: float in [-1.0, 1.0]:
		g.box(Transform3D(), Vector3(s * 0.82, -1.6, 0), Vector3(0.06, 0.8, 1.5), "blanc", Color(1.0, 0.45, 0.6))
		g.box(Transform3D(), Vector3(0, -1.6, s * 0.72), Vector3(1.7, 0.8, 0.06), "blanc", Color(1.0, 0.45, 0.6))
		g.box(Transform3D(), Vector3(s * 0.55, -1.62, 0), Vector3(0.45, 0.1, 1.3), "blanc", Color(0.98, 0.95, 0.88))
		for z: float in [-0.7, 0.7]:
			g.box(Transform3D(), Vector3(s * 0.82, -0.7, z), Vector3(0.05, 1.2, 0.05), "metal", Color(0.9, 0.92, 0.95), 1.0, "xXzZ")
	g.box(Transform3D(), Vector3(0, -0.12, 0), Vector3(1.9, 0.12, 1.7), "blanc", Color(1.0, 0.98, 0.94))
	g.bar(Vector3(0, 0, 0), Vector3(0, -0.12, 0), 0.12, "metal", Color(0.8, 0.8, 0.84))
	return _none()


func _robot() -> Array:  # Boulon: a toaster on four paws, its nose towards -z
	var body := Color(0.95, 0.82, 0.35)
	g.box(Transform3D(), Vector3(0, 0.3, 0.04), Vector3(0.24, 0.2, 0.36), "metal", body, 0.6)
	g.box(Transform3D(), Vector3(0, 0.5, -0.2), Vector3(0.26, 0.22, 0.22), "metal", body, 0.6)
	g.box(Transform3D(), Vector3(0, 0.46, -0.34), Vector3(0.12, 0.08, 0.08), "metal", Color(0.4, 0.42, 0.46), 0.6)
	g.mode = Faces.SELF
	for s: float in [-1.0, 1.0]:
		g.box(Transform3D(), Vector3(s * 0.065, 0.545, -0.315), Vector3(0.05, 0.06, 0.012), "tube", Color(0.35, 0.95, 1.0), 1.0, "z")
	g.mode = Faces.OUT
	for s: float in [-1.0, 1.0]:
		g.box(Transform3D(Basis(Vector3.BACK, -s * 0.35), Vector3(s * 0.11, 0.6, -0.18)), Vector3(0, 0.07, 0), Vector3(0.05, 0.16, 0.09), "metal", Color(0.4, 0.42, 0.46), 0.6)
		for z: float in [-0.08, 0.16]:
			g.box(Transform3D(), Vector3(s * 0.085, 0.1, z), Vector3(0.06, 0.2, 0.07), "metal", Color(0.4, 0.42, 0.46), 0.6)
	g.bar(Vector3(0, 0.38, 0.22), Vector3(0, 0.56, 0.32), 0.03, "metal", Color(0.4, 0.42, 0.46))
	g.ball(g.put(Vector3(0, 0.58, 0.33)), 0.04, "blanc", Color(1.0, 0.35, 0.4), 6, 4)
	return _none()


func _crate() -> Array:
	g.box(Transform3D(), Vector3(0, 1.1, 0), Vector3(1.3, 2.2, 1.0), "bois", Color(1.0, 0.92, 0.82), 1.3)
	for y: float in [0.12, 1.1, 2.08]:
		g.box(Transform3D(), Vector3(0, y, 0), Vector3(1.38, 0.14, 1.08), "bois", Color(0.75, 0.65, 0.55), 1.3)
	for x: float in [-0.62, 0.62]:
		for z: float in [-0.48, 0.48]:
			g.box(Transform3D(), Vector3(x, 1.1, z), Vector3(0.14, 2.2, 0.14), "bois", Color(0.75, 0.65, 0.55), 1.3, "xXzZ")
	return _none()


# The one Type 0 travelled in, as the thieves left it: open, its front leaning on its side, polystyrene
# everywhere. What is written on it is put there by quest.gd.
func _crate_open() -> Array:
	var wood := Color(1.0, 0.92, 0.82)
	var beam := Color(0.75, 0.65, 0.55)
	var dark := Color(0.52, 0.44, 0.38)
	g.box(Transform3D(), Vector3(0, 1.25, -0.68), Vector3(1.72, 2.5, 0.06), "bois", wood, 1.3, "xXYyz")
	g.box(Transform3D(), Vector3(0, 1.25, -0.68), Vector3(1.6, 2.5, 0.06), "bois", dark, 1.3, "Z")
	for s: float in [-1.0, 1.0]:
		g.box(Transform3D(), Vector3(s * 0.83, 1.25, 0), Vector3(0.06, 2.5, 1.3), "bois", wood, 1.3, "xYyZ" if s < 0.0 else "XYyZ")
		g.box(Transform3D(), Vector3(s * 0.83, 1.25, 0), Vector3(0.06, 2.5, 1.3), "bois", dark, 1.3, "X" if s < 0.0 else "x")
		for y: float in [0.12, 1.2, 2.38]:
			g.box(Transform3D(), Vector3(s * 0.885, y, 0), Vector3(0.05, 0.14, 1.42), "bois", beam, 1.3, "xXYyzZ")
		g.box(Transform3D(), Vector3(s * 0.83, 1.2, 0.68), Vector3(0.14, 2.4, 0.05), "bois", beam, 1.3, "xXYyzZ")
	for y: float in [0.12, 1.2, 2.38]:
		g.box(Transform3D(), Vector3(0, y, -0.735), Vector3(1.82, 0.14, 0.05), "bois", beam, 1.3, "xXYyzZ")
	g.box(Transform3D(), Vector3(0, 0.03, 0), Vector3(1.6, 0.05, 1.3), "bois", dark, 1.3, "YZ")
	g.box(Transform3D(), Vector3(0, 2.53, 0), Vector3(1.78, 0.06, 1.42), "bois", wood, 1.3, "xXYzZ")
	g.box(Transform3D(), Vector3(0, 2.53, 0), Vector3(1.6, 0.06, 1.3), "bois", dark, 1.3, "y")
	g.box(Transform3D(), Vector3(0, 2.62, 0.74), Vector3(1.94, 0.5, 0.05), "blanc", Color(0.93, 0.86, 0.7), 1.0, "xXYyzZ")
	var lean := Transform3D(Basis(Vector3.BACK, 0.19), Vector3(1.4, 0, 0.05))
	g.box(lean, Vector3(0, 1.2, 0), Vector3(0.05, 2.4, 1.5), "bois", wood, 1.3, "xXYyzZ")
	for y: float in [0.3, 2.1]:
		g.box(lean, Vector3(0.045, y, 0), Vector3(0.04, 0.14, 1.5), "bois", beam, 1.3, "xXYyzZ")
	for k in 16:  # around the feet of whoever comes out
		var a := k * 2.4
		var r := 0.3 + 0.07 * k
		g.box(g.put(Vector3(cos(a) * r * 0.75, 0.02, 0.6 + absf(sin(a)) * r), k * 37.0), Vector3.ZERO, Vector3(0.08, 0.04, 0.05), "blanc", Color(0.97, 0.98, 1.0), 1.0, "xXYzZ")
	return _none()


func _plane() -> Array:
	town._plane_parked(g.put(Vector3.ZERO, 180))
	return _none()


func _flowers() -> Array:
	g.tube(Transform3D(), 0.32, 0.03, 0.11, 8, "blanc", Color(0.95, 0.93, 0.98), 1, false)
	for k in 9:
		var d := Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * (0.1 * sqrt(k / 9.0))
		g.ball(g.put(d + Vector3.UP * (0.37 - d.length() * 0.3)), 0.045, "blanc", [Color(1.0, 0.35, 0.5), Color(1.0, 0.75, 0.35), Color(0.98, 0.95, 0.98)][k % 3], 6, 4)
		if k % 3 == 0:
			g.ball(g.put(d * 1.5 + Vector3.UP * 0.32), 0.05, "herbe", Color(0.8, 1.0, 0.8), 5, 3)
	return _none()


func _pizza() -> Array:
	g.box(Transform3D(), Vector3(0, 0.025, 0), Vector3(0.42, 0.05, 0.42), "blanc", Color(0.95, 0.9, 0.82))
	g.box(Transform3D(), Vector3(0, 0.0505, 0), Vector3(0.3, 0.002, 0.3), "blanc", Color(0.85, 0.2, 0.2), 1.0, "Y")
	return _none()


func _small(name: String) -> Array:
	for part: Array in SMALL[name]:
		var c: Color = part[4]
		g.mode = Faces.SELF if part.size() > 5 else Faces.OUT
		var d: Vector3 = part[2]
		match part[0]:
			"b": g.box(Transform3D(), part[1], d, part[3], c, 0.0 if part[3] in ["tapis", "ecrans", "carton"] else 0.6, "xXYyzZ")
			"t": g.tube(g.put(part[1]), d.y, d.x, d.z, 10, part[3], c, 1, true, 0.5)
			"o": g.ball(g.put(part[1]), d.x, part[3], c, 8, 5)
	g.mode = Faces.OUT
	return _none()


# --- Christmas ---

func _fir(high: float) -> Array:
	var tiers := 6 if high > 3.0 else 4
	g.tube(Transform3D(), high * 0.14, high * 0.035, high * 0.03, 7, "bois", Color(0.6, 0.48, 0.4), 1, false)
	var k := 0
	for i in tiers:
		var low := high * (0.1 + 0.8 * i / tiers)
		var tall := high * 0.34 * (1.0 - 0.45 * i / tiers)
		var r := high * 0.27 * (1.0 - 0.8 * i / tiers)
		g.tube(g.put(Vector3(0, low, 0), i * 17.0), tall, r, r * 0.12, 12, "herbe", Color(0.34, 0.62, 0.42) * (1.0 - 0.06 * (i % 2)), 1, false, 0.8)
		g.mode = Faces.SELF
		for j in 9 - i:
			var a := TAU * (j + 0.5 * (i % 2)) / (9 - i)
			g.ball(g.put(Vector3(cos(a) * r * 0.97, low + 0.04 * high * 0.3, sin(a) * r * 0.97)), 0.012 * high + 0.018, "tube", [Color(1.0, 0.35, 0.35), Color(1.0, 0.85, 0.4), Color(0.4, 0.75, 1.0), Color(0.5, 1.0, 0.55)][k % 4], 6, 4)
			k += 1
		g.mode = Faces.OUT
	g.mode = Faces.SELF
	g.ball(g.put(Vector3(0, high * 1.0, 0)), 0.02 * high + 0.03, "tube", Color(1.0, 0.92, 0.5), 5, 3)
	for j in 5:
		g.bar(Vector3(0, high, 0), Vector3(cos(TAU * j / 5.0 + PI / 2.0), sin(TAU * j / 5.0 + PI / 2.0), 0) * (0.05 * high) + Vector3(0, high, 0), 0.012 * high, "tube", Color(1.0, 0.92, 0.5))
	g.mode = Faces.OUT
	return _none()


func _snowman() -> Array:
	var snow := Color(0.97, 0.98, 1.0)
	g.ball(g.put(Vector3(0, 0.42, 0)), 0.46, "blanc", snow, 12, 7)
	g.ball(g.put(Vector3(0, 1.02, 0)), 0.33, "blanc", snow, 12, 7)
	g.ball(g.put(Vector3(0, 1.48, 0)), 0.23, "blanc", snow, 10, 6)
	g.tube(Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 1.48, 0.2)), 0.26, 0.035, 0.004, 6, "blanc", Color(1.0, 0.5, 0.15), 1, false)
	for s: float in [-1.0, 1.0]:
		g.ball(g.put(Vector3(s * 0.08, 1.56, 0.2)), 0.025, "blanc", Color(0.06, 0.06, 0.07), 5, 3)
		g.bar(Vector3(s * 0.28, 1.12, 0), Vector3(s * 0.78, 1.42, 0.08), 0.03, "bois", Color(0.6, 0.46, 0.36))
		g.bar(Vector3(s * 0.62, 1.32, 0.05), Vector3(s * 0.8, 1.28, 0.12), 0.02, "bois", Color(0.6, 0.46, 0.36))
	for k in 3:
		g.ball(g.put(Vector3(0, 0.88 + k * 0.13, 0.31 - 0.02 * absf(k - 1.0))), 0.025, "blanc", Color(0.06, 0.06, 0.07), 5, 3)
	g.tube(g.put(Vector3(0, 1.26, 0)), 0.09, 0.26, 0.24, 12, "blanc", Color(0.85, 0.15, 0.2))
	g.tube(g.put(Vector3(0, 1.66, 0)), 0.03, 0.3, 0.3, 12, "blanc", Color(0.1, 0.1, 0.12))
	g.tube(g.put(Vector3(0, 1.69, 0)), 0.28, 0.18, 0.19, 12, "blanc", Color(0.12, 0.12, 0.14))
	return _none()


func _candy() -> Array:
	var at := func(t: float) -> Vector3:
		return Vector3(0, t * 1.5, 0) if t < 0.8 else Vector3(0.18 - cos((t - 0.8) / 0.2 * PI) * 0.18, 1.2 + sin((t - 0.8) / 0.2 * PI) * 0.18, 0)
	for k in 16:
		g.bar(at.call(k / 16.0), at.call((k + 1) / 16.0), 0.085, "blanc", [Color(0.92, 0.12, 0.16), Color(0.98, 0.98, 0.98)][k % 2], true)
	return _none()


# Eight metres of lamps between two poles, along x, hung at the origin's height.
func _garland() -> Array:
	var at := func(t: float) -> Vector3: return Vector3(lerpf(-4.0, 4.0, t), -sin(t * PI) * 0.7, 0)
	for k in 12:
		g.bar(at.call(k / 12.0), at.call((k + 1) / 12.0), 0.02, "blanc", Color(0.08, 0.1, 0.09))
	g.mode = Faces.SELF
	for k in 16:
		g.ball(g.put(at.call((k + 0.5) / 16.0) + Vector3.DOWN * 0.07), 0.06, "tube", [Color(1.0, 0.3, 0.3), Color(1.0, 0.85, 0.4), Color(0.4, 1.0, 0.5), Color(0.4, 0.7, 1.0)][k % 4], 6, 4)
	g.mode = Faces.OUT
	return _none()


# The stand of Néo-Café: a white counter lit from below, a machine, a roof. One is served on its +z side; its name is
# written by the game above the roof.
func _stand() -> Array:
	var white := Color(0.94, 0.96, 1.0)
	var blue := Color(0.35, 0.85, 1.0)
	g.box(Transform3D(), Vector3(0, 0.5, 0), Vector3(2.4, 1.0, 0.6), "blanc", white, 0.0, "xXYyzZ")
	g.box(Transform3D(), Vector3(0, 1.02, 0), Vector3(2.5, 0.05, 0.72), "metal", Color(0.55, 0.6, 0.68), 0.8, "xXYyzZ")
	g.box(Transform3D(), Vector3(-0.72, 1.33, -0.04), Vector3(0.56, 0.56, 0.44), "metal", Color(0.3, 0.33, 0.4), 0.8, "xXYyzZ")
	g.box(Transform3D(), Vector3(-0.72, 1.12, 0.2), Vector3(0.4, 0.03, 0.12), "metal", Color(0.8, 0.84, 0.9), 0.8, "xXYyzZ")
	for k in 4:
		g.tube(g.put(Vector3(0.1 + 0.2 * k, 1.045, 0.1 - 0.06 * (k % 2))), 0.12, 0.035, 0.048, 8, "blanc", white)
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.5, 0.42]:
			g.box(Transform3D(), Vector3(s * 1.26, 1.24, z), Vector3(0.06, 2.48, 0.06), "metal", Color(0.7, 0.74, 0.8), 0.8, "xXYyzZ")
	g.box(Transform3D(), Vector3(0, 2.52, -0.02), Vector3(2.8, 0.1, 1.24), "blanc", white, 0.0, "xXYyzZ")
	g.box(Transform3D(), Vector3(0, 2.84, 0.36), Vector3(2.5, 0.5, 0.07), "blanc", Color(0.07, 0.1, 0.16), 0.0, "xXYyzZ")
	g.mode = Faces.SELF
	g.box(Transform3D(), Vector3(0, 0.9, 0.306), Vector3(2.4, 0.05, 0.012), "tube", blue, 1.0, "Z")
	g.box(Transform3D(), Vector3(0, 2.52, 0.606), Vector3(2.8, 0.06, 0.012), "tube", blue, 1.0, "Z")
	g.box(Transform3D(), Vector3(-0.72, 1.44, 0.186), Vector3(0.36, 0.18, 0.012), "tube", blue, 1.0, "Z")
	g.box(Transform3D(), Vector3(0, 2.46, -0.02), Vector3(2.2, 0.02, 0.5), "tube", Color(0.85, 0.95, 1.0), 1.0, "y")
	g.mode = Faces.OUT
	return _none()


# A shop window's reindeer that learned to run: riveted, a red lamp for a nose, its nose towards -z.
func _reindeer() -> Array:
	var coat := Color(0.62, 0.42, 0.28)
	var bolts := Color(0.42, 0.44, 0.48)
	g.box(Transform3D(), Vector3(0, 1.0, 0), Vector3(0.44, 0.46, 1.1), "metal", coat, 0.8, "xXYyzZ")
	g.box(Transform3D(), Vector3(0, 1.0, 0.0), Vector3(0.47, 0.49, 0.12), "blanc", Color(0.8, 0.1, 0.14), 1.0, "xXYyzZ")  # its strap
	g.box(Transform3D(Basis(Vector3.RIGHT, 0.6), Vector3(0, 1.32, -0.58)), Vector3.ZERO, Vector3(0.26, 0.62, 0.28), "metal", coat, 0.8, "xXYyzZ")
	g.box(Transform3D(), Vector3(0, 1.66, -0.82), Vector3(0.3, 0.3, 0.42), "metal", coat, 0.8, "xXYyzZ")
	g.box(Transform3D(), Vector3(0, 1.6, -1.08), Vector3(0.22, 0.2, 0.2), "metal", Color(0.8, 0.66, 0.5), 0.8, "xXYyzZ")
	g.mode = Faces.SELF
	g.ball(g.put(Vector3(0, 1.67, -1.2)), 0.075, "tube", Color(1.0, 0.18, 0.12), 8, 6)
	for s: float in [-1.0, 1.0]:
		g.box(Transform3D(), Vector3(s * 0.09, 1.72, -1.035), Vector3(0.06, 0.07, 0.012), "tube", Color(1.0, 0.85, 0.45), 1.0, "z")
	g.mode = Faces.OUT
	for s: float in [-1.0, 1.0]:
		g.box(Transform3D(Basis(Vector3.BACK, -s * 0.9), Vector3(s * 0.19, 1.76, -0.72)), Vector3(0, 0.08, 0), Vector3(0.08, 0.18, 0.05), "metal", coat, 0.8, "xXYyzZ")
		var foot := Vector3(s * 0.09, 1.8, -0.74)
		g.bar(foot, foot + Vector3(s * 0.2, 0.34, 0.1), 0.045, "bois", Color(0.85, 0.72, 0.55))
		g.bar(foot + Vector3(s * 0.2, 0.34, 0.1), foot + Vector3(s * 0.16, 0.66, 0.02), 0.04, "bois", Color(0.85, 0.72, 0.55), true)
		g.bar(foot + Vector3(s * 0.12, 0.2, 0.06), foot + Vector3(s * 0.12, 0.4, -0.14), 0.035, "bois", Color(0.85, 0.72, 0.55), true)
		g.bar(foot + Vector3(s * 0.2, 0.34, 0.1), foot + Vector3(s * 0.4, 0.52, 0.1), 0.035, "bois", Color(0.85, 0.72, 0.55), true)
		for z: float in [-0.4, 0.42]:
			var swing := -0.3 if z * s > 0.0 else 0.3
			g.bar(Vector3(s * 0.15, 0.84, z), Vector3(s * 0.15, 0.44, z + swing * 0.5), 0.12, "metal", coat)
			g.bar(Vector3(s * 0.15, 0.46, z + swing * 0.5), Vector3(s * 0.15, 0.1, z + swing), 0.08, "metal", bolts)
			g.box(Transform3D(), Vector3(s * 0.15, 0.06, z + swing - 0.02), Vector3(0.12, 0.12, 0.16), "blanc", Color(0.12, 0.12, 0.14), 1.0, "xXYyzZ")
			g.ball(g.put(Vector3(s * 0.225, 0.84, z)), 0.045, "metal", bolts, 6, 4)
		g.bar(Vector3(s * 0.25, 0.98, 0.2), Vector3(s * 0.4, 0.62, 1.9), 0.035, "bois", Color(0.55, 0.12, 0.12))  # the shafts of its sleigh
	g.ball(g.put(Vector3(0, 1.2, 0.58)), 0.08, "blanc", Color(0.97, 0.97, 0.95), 6, 4)
	return _none()


func _sleigh() -> Array:
	var red := Color(0.8, 0.1, 0.14)
	g.box(Transform3D(), Vector3(0, 0.55, 0), Vector3(1.1, 0.5, 1.9), "blanc", red, 2.0, "xXYyzZ")
	g.box(Transform3D(), Vector3(0, 0.95, 0.85), Vector3(1.1, 0.6, 0.12), "blanc", red, 2.0, "xXYyzZ")
	g.box(Transform3D(), Vector3(0, 0.82, 0.3), Vector3(0.98, 0.1, 0.6), "blanc", Color(0.95, 0.85, 0.6))
	for s: float in [-1.0, 1.0]:
		g.bar(Vector3(s * 0.5, 0.1, -1.2), Vector3(s * 0.5, 0.1, 1.1), 0.06, "metal", Color(1.5, 1.2, 0.5), true)
		g.bar(Vector3(s * 0.5, 0.1, -1.2), Vector3(s * 0.5, 0.45, -1.5), 0.06, "metal", Color(1.5, 1.2, 0.5), true)
		for z: float in [-0.6, 0.6]:
			g.bar(Vector3(s * 0.5, 0.1, z), Vector3(s * 0.5, 0.35, z), 0.05, "metal", Color(1.5, 1.2, 0.5))
	for k in 5:
		g.box(g.put(Vector3(-0.3 + 0.3 * (k % 3), 0.98 + 0.2 * (k / 3), 0.55 - 0.1 * (k % 2)), k * 23.0), Vector3.ZERO, Vector3(0.32, 0.28, 0.3), "blanc", [Color(0.2, 0.6, 0.35), Color(1.0, 0.8, 0.35), Color(0.3, 0.5, 0.9), Color(0.95, 0.95, 0.95), Color(0.85, 0.3, 0.5)][k], 1.0, "xXYyzZ")
	return _none()
