extends RefCounted
# Clothes of the story: other colours for the clothes of a prepared character (actor.recolor) and
# things made here to put on a head: caps, berets, glasses, scarves, crowns. Everything follows the head bone.

# name, price in euros (0: it is not for sale), colour of the clothes, what goes on the head [thing, colour].
const OUTFITS := {
	"discrete": {"name": "Discrète", "price": 60, "cloth": "#8a7f70", "things": [["lunettes", "#1c1c22"], ["foulard", "#c9b48a"]], "hides": true, "text": "Imperméable, foulard, lunettes noires : personne ne la reconnaît. Enfin, personne n'ose."},
	"maud": {"name": "Chez Maud", "price": 0, "cloth": "#d8453a", "things": [["toque", "#f4f1ea"]], "text": "La tenue de la maison. L'odeur aussi."},
	"soiree": {"name": "Soirée", "price": 140, "cloth": "#3a2a6a", "things": [["noeud", "#ffd257"]], "text": "Pour descendre l'escalier de la ruelle comme on monte les marches."},
	"plage": {"name": "Plage", "price": 80, "cloth": "#ffb84a", "things": [["paille", "#e8cf90"], ["lunettes", "#d94f7a"]], "text": "À porter à une distance réglementaire de l'eau."},
	"fac": {"name": "Fac", "price": 70, "cloth": "#4f6f9a", "things": [["rondes", "#c9a14a"], ["echarpe", "#b8434a"]], "text": "Elle a l'air d'avoir lu le livre. Elle a lu tous les livres."},
	"moto": {"name": "Moto", "price": 120, "cloth": "#2a2a30", "things": [["casquette", "#d8352c"], ["lunettes", "#101014"]], "text": "Pour aller vite, même à l'arrêt."},
	"hiver": {"name": "Hiver", "price": 90, "cloth": "#6fa8c9", "things": [["bonnet", "#f0f0f0"], ["echarpe", "#e8e2d0"]], "text": "Elle n'a jamais froid. Mais elle trouve ça joli."},
	"studio": {"name": "Studio", "price": 110, "cloth": "#d95fa0", "things": [["casque", "#202028"]], "text": "Un casque audio sur des oreilles qui n'en ont pas besoin."},
	"artiste": {"name": "Artiste", "price": 95, "cloth": "#f0e9dc", "things": [["beret", "#7a2230"], ["moustache", "#2a1c14"]], "text": "Avec moustache. La moustache est en option. Non : elle est obligatoire."},
	"reine": {"name": "Reine de la nuit", "price": 260, "cloth": "#8a1f3f", "things": [["couronne", "#ffd84a"]], "text": "On s'écarte. On s'incline. On cherche où ça se branche."},
}
const HATS := ["toque", "paille", "casquette", "bonnet", "beret", "couronne", "noeud", "casque", "foulard", "noel", "bois", "haut"]
const HATTED := ["frenni", "goldie", "type0"]  # they already wear a top hat
const COVERED := ["avatar-4", "avatar-7"]  # players' looks with a hat or a helmet of their own
# What the players can put on: [thing, colour, name, price]
const FOR_PLAYERS := {
	"": ["", "", "Rien", 0], "casquette": ["casquette", "#d8352c", "Casquette rouge", 15], "bonnet": ["bonnet", "#4f7fd9", "Bonnet bleu", 12], "beret": ["beret", "#2a2a30", "Béret noir", 18],
	"paille": ["paille", "#e8cf90", "Chapeau de paille", 20], "lunettes": ["lunettes", "#101014", "Lunettes noires", 22], "rondes": ["rondes", "#c9a14a", "Lunettes rondes", 22], "moustache": ["moustache", "#2a1c14", "Fausse moustache", 9],
	"casque": ["casque", "#d95fa0", "Casque audio", 35], "couronne": ["couronne", "#ffd84a", "Couronne", 300], "toque": ["toque", "#f4f1ea", "Toque de chef", 25],
	"noel": ["noel", "#d8202c", "Bonnet de Noël", 10], "bois": ["bois", "#8a5a38", "Bois de renne", 14], "haut": ["haut", "#1c1c22", "Haut-de-forme", 60],
}
const LIFT := {"fexa": 0.13, "marie": 0.12, "bonfie": 0.05}  # metres of hair under a hat
# What the seven keep from before when they have become human: [thing, colour].
const PAST := {
	"bonfie": [["lapin", "#a98ae8"]], "chiku": [["cupcake", "#ff9ac4"]], "fexa": [["renard", "#d8502c"], ["bandeau", "#1c1c22"]], "frenni": [["ours", "#8a5a38"], ["petit_haut", "#1c1c22"]],
	"marie": [["masque", "#f4f4f6"]], "goldie": [["petit_haut", "#e8b83a"], ["etoile", "#ffd84a"]], "type0": [["antenne", "#8fd4ff"]],
}

static var _looks := {}  # colour -> material


# Dresses a character, "" : as she was made. Only what was prepared (cast.gd) can be. human: she has become one;
# more: something else for her head (Christmas).
static func put(actor: Node3D, girl: String, outfit: String, human := false, more := "") -> void:
	bare(actor)
	var hat: bool = OUTFITS.has(outfit) and OUTFITS[outfit].things.any(func(t: Array) -> bool: return t[0] in HATS)
	if human:
		for thing: Array in PAST.get(girl, []):
			if not ((hat or more != "") and thing[0] in ["petit_haut", "antenne"]):
				add(actor, thing[0], Color(thing[1]))
	if more != "" and not hat and (human or not girl in HATTED):
		add(actor, more, Color(FOR_PLAYERS[more][1]), 0.0 if human else LIFT.get(girl, 0.0))
	if not OUTFITS.has(outfit):
		actor.recolor(null, null, null)
		return
	var o: Dictionary = OUTFITS[outfit]
	actor.recolor(Color(o.cloth))
	for thing: Array in o.things:
		if thing[0] in HATS and girl in HATTED and not human:
			continue
		add(actor, thing[0], Color(thing[1]), LIFT.get(girl, 0.0) if thing[0] in HATS and not human else 0.0)


static func bare(actor: Node3D) -> void:
	for worn: Node in actor.find_children("Worn*", "BoneAttachment3D", true, false):
		worn.get_parent().remove_child(worn)
		worn.free()


# One thing on the head of a prepared character.
static func add(actor: Node3D, thing: String, color: Color, lift := 0.0) -> void:
	if actor.get_child_count() == 0 or thing == "":
		return
	var body: Node = actor.get_child(0)
	var head: Dictionary = body.get_meta("head", {})
	var bones: Skeleton3D = body.get_node_or_null("Skeleton")
	if head.is_empty() or bones == null:
		return
	var holder := BoneAttachment3D.new()
	holder.name = "Worn_" + thing
	holder.bone_name = head.bone
	bones.add_child(holder)
	var root := Node3D.new()
	holder.add_child(root)
	# in the head's own frame at rest: y up from the bone, z towards the face
	root.transform = (head.at as Transform3D).affine_inverse() * Transform3D(Basis(), (head.at as Transform3D).origin + Vector3(0, lift, 0))
	if thing in HATS and lift == 0.0:  # people's hair goes further back than their face goes forward
		root.transform = root.transform * Transform3D(Basis.from_scale(Vector3(1.05, 1.0, 1.2)), Vector3(0, 0.006, -0.02))
	var m := measures(head)
	for part: Array in _parts(thing, m):  # [mesh, place, colour or null]
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.transform = part[1]
		mi.material_override = _look(part[2] if part.size() > 2 else color)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = 1
		root.add_child(mi)


# The same thing, on its own: twice as big, for whoever looks for it in the street.
static func loose(thing: String, color: Color) -> Node3D:
	var out := Node3D.new()
	for part: Array in _parts(thing, {"eyes": 0.12, "face": 0.1, "half": 0.09, "brow": 0.18, "brow_front": 0.1, "brow_half": 0.1, "crown": 0.29, "lip": 0.06, "lip_front": 0.1, "neck": -0.05}):
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.transform = part[1]
		mi.material_override = _look(part[2] if part.size() > 2 else color)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.add_child(mi)
	out.scale = Vector3.ONE * 2.0
	return out


# From the outline of a head (2 cm rows above its bone): {eyes, face, half, brow, crown, deep, chin}, metres.
static func measures(head: Dictionary) -> Dictionary:
	var front: Dictionary = head.front
	var wide: Dictionary = head.wide
	var tall: float = head.top - (head.at as Transform3D).origin.y
	var skull := minf(tall, 0.30 if tall < 0.4 else 0.36)  # ears and hats are not the skull
	var row := func(from: Dictionary, y: float, other: float) -> float:
		var r := roundi(y / 0.02)
		for d in [0, 1, -1, 2, -2, 3, -3]:
			if from.has(r + d):
				return from[r + d]
		return other
	var eyes := skull * 0.42
	var brow := skull * 0.62
	return {"eyes": eyes, "face": row.call(front, eyes, 0.1), "half": clampf(row.call(wide, eyes, 0.1), 0.08, 0.17), "brow": brow, "brow_front": row.call(front, brow, 0.09),
		"brow_half": clampf(row.call(wide, brow, 0.1), 0.085, 0.19), "crown": skull, "lip": skull * 0.2, "lip_front": row.call(front, skull * 0.2, 0.1), "neck": -0.05}


static func _look(color: Color) -> StandardMaterial3D:
	if not _looks.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = false
		_looks[color] = m
	return _looks[color]


# The light around falls on what is worn too: `strength` from actor's own light (a few times a second).
static func shade(actor: Node3D, light: Color) -> void:
	for worn: Node in actor.find_children("Worn*", "BoneAttachment3D", true, false):
		for mi: MeshInstance3D in worn.find_children("*", "MeshInstance3D", true, false):
			if not mi.has_meta("own"):
				mi.set_meta("own", (mi.material_override as StandardMaterial3D).albedo_color)
				mi.material_override = mi.material_override.duplicate()
			var own: Color = mi.get_meta("own")
			(mi.material_override as StandardMaterial3D).albedo_color = Color(own.r * light.r, own.g * light.g, own.b * light.b)


# The light of the place where they stand (the town, the Underground), and the lamp of a scene that films them.
static func shade_at(actor: Node3D, place: Node3D) -> void:
	var six: PackedColorArray = place.light_at(actor.global_position + Vector3.UP * 1.6)
	var sum := (six[0] + six[1] + six[2] + six[4] + six[5]) / 5.0 * 1.1
	var least := 0.45 if actor.filmed() else 0.065
	shade(actor, Color(clampf(sum.r, least, 1.1), clampf(sum.g, least, 1.1), clampf(sum.b, least, 1.1)))


static func _at(x: float, y: float, z: float, turn := Vector3.ZERO, size := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(turn) * Basis.from_scale(size), Vector3(x, y, z))


static func _dome(r: float, h: float, share := true) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = h
	s.is_hemisphere = share
	s.radial_segments = 16
	s.rings = 6
	return s


static func _tube(top: float, bottom: float, h: float, sides := 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	return c


static func _ring(inside: float, outside: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inside
	t.outer_radius = outside
	t.rings = 18
	t.ring_segments = 8
	return t


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func _parts(thing: String, m: Dictionary) -> Array:
	var r: float = maxf(m.brow_half, m.brow_front) + 0.012
	var mid: float = (m.brow_front - m.brow_half) * 0.35
	var up: float = m.crown - m.brow
	match thing:
		"casquette":
			return [[_dome(r, up + 0.03), _at(0, m.brow, mid)], [_box(r * 1.5, 0.012, r * 0.95), _at(0, m.brow + 0.012, mid + r * 1.15, Vector3(0.16, 0, 0))],
				[_dome(0.014, 0.02), _at(0, m.brow + up + 0.025, mid)]]
		"bonnet":
			return [[_dome(r + 0.004, up + 0.05), _at(0, m.brow - 0.01, mid)], [_ring(r - 0.012, r + 0.022), _at(0, m.brow, mid, Vector3.ZERO, Vector3(1, 1.5, 1))], [_dome(0.032, 0.064, false), _at(0, m.brow + up + 0.06, mid)]]
		"beret":
			return [[_dome(r * 1.22, 0.13), _at(0.02, m.brow + up * 0.45, mid, Vector3(0, 0, -0.2))], [_ring(r - 0.01, r + 0.012), _at(0, m.brow + up * 0.4, mid, Vector3(0, 0, -0.12))], [_tube(0.004, 0.006, 0.03), _at(0.05, m.brow + up * 0.45 + 0.14, mid)]]
		"paille":
			return [[_tube(r * 0.82, r * 1.02, up + 0.04), _at(0, m.brow + up * 0.5 + 0.02, mid)], [_tube(r * 2.0, r * 2.05, 0.014, 20), _at(0, m.brow + 0.01, mid)], [_tube(r * 1.0, r * 1.04, 0.03), _at(0, m.brow + 0.035, mid), Color("#b8434a")]]
		"toque":
			return [[_tube(r * 0.98, r, 0.09), _at(0, m.brow + 0.045, mid)], [_dome(r * 1.3, 0.2, false), _at(0, m.brow + 0.16, mid)]]
		"couronne":
			var out := [[_tube(r * 1.04, r * 0.98, 0.05), _at(0, m.brow + 0.03, mid)]]
			for k in 8:
				var a := TAU * k / 8.0
				out.append([_tube(0.002, 0.022, 0.06, 6), _at(sin(a) * r, m.brow + 0.08, mid + cos(a) * r)])
				out.append([_dome(0.011, 0.022, false), _at(sin(a) * r, m.brow + 0.115, mid + cos(a) * r), Color("#e8406a") if k % 2 == 0 else Color("#5ac8e8")])
			return out
		"noeud":
			return [[_tube(0.004, 0.055, 0.075, 8), _at(0.045, m.brow + up * 0.75, mid + 0.03, Vector3(0, 0, PI / 2))], [_tube(0.004, 0.055, 0.075, 8), _at(-0.045, m.brow + up * 0.75, mid + 0.03, Vector3(0, 0, -PI / 2))], [_dome(0.022, 0.044, false), _at(0, m.brow + up * 0.75, mid + 0.03)]]
		"casque":
			return [[_ring(m.brow_half + 0.012, m.brow_half + 0.04), _at(0, m.eyes + 0.02, 0.0, Vector3(PI / 2, 0, 0))], [_tube(0.045, 0.045, 0.05), _at(m.half + 0.02, m.eyes, 0.0, Vector3(0, 0, PI / 2))], [_tube(0.045, 0.045, 0.05), _at(-m.half - 0.02, m.eyes, 0.0, Vector3(0, 0, PI / 2))]]
		"foulard":
			return [[_dome(r + 0.016, up + 0.05), _at(0, m.brow - 0.02, mid - 0.012)], [_ring(m.half - 0.03, m.half + 0.012), _at(0, m.eyes * 0.55, mid * 0.5 - 0.02, Vector3(0.95, 0, 0))]]
		"echarpe":
			return [[_ring(0.055, 0.115), _at(0, m.neck, 0.0, Vector3(0.18, 0, 0), Vector3(1.12, 1.5, 1.1))], [_box(0.07, 0.26, 0.025), _at(0.05, m.neck - 0.16, 0.13, Vector3(-0.12, 0, 0.06))]]
		"noel":
			var out := [[_ring(r - 0.016, r + 0.028), _at(0, m.brow, mid, Vector3.ZERO, Vector3(1, 1.7, 1)), Color("#f7f7f7")]]
			var at := Vector3(0, m.brow, mid)
			var wide := [1.0, 0.95, 0.77, 0.55, 0.36, 0.2, 0.09]
			var long := [up * 0.6, up * 0.5 + 0.015, 0.05, 0.05, 0.05, 0.045]
			var lean := [0.0, 0.1, 0.42, 0.85, 1.35, 1.85]  # it folds and hangs on one side
			for k in 6:
				var way := Vector3(sin(lean[k]) * 0.92, cos(lean[k]), -sin(lean[k]) * 0.38).normalized()
				out.append([_tube(r * wide[k + 1], r * wide[k], long[k] * 1.15), Transform3D(Basis(Quaternion(Vector3.UP, way)), at + way * long[k] * 0.5)])
				at += way * long[k]
			out.append([_dome(0.034, 0.068, false), Transform3D(Basis(), at), Color("#f7f7f7")])
			return out
		"bois":
			var out := [[_ring(m.brow_half + 0.004, m.brow_half + 0.018), _at(0, m.eyes + 0.03, 0.0, Vector3(PI / 2, 0, 0)), Color("#3a2a20")]]
			for side: float in [-1.0, 1.0]:
				out.append([_tube(0.008, 0.013, 0.2, 7), _at(side * 0.1, m.crown + 0.09, 0.0, Vector3(0, 0, -side * 0.45))])
				out.append([_tube(0.006, 0.01, 0.09, 7), _at(side * 0.085, m.crown + 0.1, 0.0, Vector3(0, 0, side * 0.5))])
				out.append([_tube(0.006, 0.01, 0.08, 7), _at(side * 0.165, m.crown + 0.12, 0.0, Vector3(0, 0, -side * 1.15))])
			return out
		"haut":
			return [[_tube(r * 1.75, r * 1.75, 0.014, 20), _at(0, m.brow + up * 0.45, mid)], [_tube(r * 1.06, r * 0.98, 0.2), _at(0, m.brow + up * 0.45 + 0.1, mid)], [_tube(r * 1.0, r * 1.0, 0.035), _at(0, m.brow + up * 0.45 + 0.025, mid), Color("#b8434a")]]
		"petit_haut":
			var tilt := Vector3(0, 0, -0.32)
			return [[_tube(0.085, 0.085, 0.01, 16), _at(0.05, m.crown + 0.012, 0.01, tilt)], [_tube(0.058, 0.052, 0.1, 16), _at(0.065, m.crown + 0.06, 0.01, tilt)], [_tube(0.054, 0.054, 0.02, 16), _at(0.054, m.crown + 0.026, 0.01, tilt), Color("#b8434a")]]
		"lapin", "renard", "ours":
			var out := [[_ring(m.brow_half + 0.002, m.brow_half + 0.016), _at(0, m.eyes + 0.03, 0.0, Vector3(PI / 2, 0, 0)), Color("#2a2430")]]
			var inside := Color("#f4c4d4") if thing == "lapin" else Color("#f6e6d4")
			for side: float in [-1.0, 1.0]:
				var x: float = side * m.brow_half * 0.62
				match thing:
					"lapin":
						out.append([_dome(0.034, 0.24, false), _at(x, m.crown + 0.12, 0.0, Vector3(0, 0, -side * 0.16), Vector3(1.0, 1.0, 0.55))])
						out.append([_dome(0.02, 0.18, false), _at(x, m.crown + 0.12, 0.014, Vector3(0, 0, -side * 0.16), Vector3(1.0, 1.0, 0.5)), inside])
					"renard":
						out.append([_tube(0.002, 0.05, 0.11, 10), _at(x, m.crown + 0.045, 0.0, Vector3(0, 0, -side * 0.28), Vector3(1.0, 1.0, 0.5))])
						out.append([_tube(0.002, 0.03, 0.075, 10), _at(x, m.crown + 0.038, 0.016, Vector3(0, 0, -side * 0.28), Vector3(1.0, 1.0, 0.4)), inside])
					_:
						out.append([_dome(0.045, 0.09, false), _at(x, m.crown + 0.022, 0.0, Vector3.ZERO, Vector3(1.0, 1.0, 0.5))])
						out.append([_dome(0.026, 0.052, false), _at(x, m.crown + 0.022, 0.015, Vector3.ZERO, Vector3(1.0, 1.0, 0.5)), inside])
			return out
		"cupcake":
			var x: float = m.brow_half + 0.012
			return [[_tube(0.034, 0.024, 0.035, 10), _at(x, m.brow + 0.02, 0.03), Color("#f0b050")], [_dome(0.04, 0.05, false), _at(x, m.brow + 0.05, 0.03)], [_dome(0.022, 0.03, false), _at(x, m.brow + 0.078, 0.03)], [_dome(0.011, 0.022, false), _at(x, m.brow + 0.1, 0.03), Color("#e02838")]]
		"bandeau":
			return [[_tube(0.032, 0.032, 0.008, 12), _at(m.half * 0.42, m.eyes + 0.002, m.face + 0.012, Vector3(PI / 2, 0, 0.12))], [_ring(m.half + 0.002, m.half + 0.008), _at(0, m.eyes + 0.02, 0.0, Vector3(0.05, 0, 0.2), Vector3(1.0, 0.7, (m.face + 0.01) / (m.half + 0.005)))]]
		"masque":
			var turn := Vector3(PI / 2, 0, -PI / 2 * 0.86)
			var place := Vector3(m.brow_half + 0.03, m.brow + 0.02, 0.01)
			return [[_dome(0.082, 0.07), _at(place.x - 0.02, place.y, place.z, turn, Vector3(1.0, 1.0, 1.25))], [_tube(0.017, 0.017, 0.01, 10), _at(place.x + 0.04, place.y + 0.018, place.z + 0.032, turn), Color("#17171c")], [_tube(0.017, 0.017, 0.01, 10), _at(place.x + 0.04, place.y + 0.018, place.z - 0.03, turn), Color("#17171c")],
				[_box(0.01, 0.055, 0.012), _at(place.x + 0.042, place.y - 0.03, place.z + 0.034), Color("#8a4fc9")], [_box(0.01, 0.055, 0.012), _at(place.x + 0.042, place.y - 0.03, place.z - 0.032), Color("#8a4fc9")], [_dome(0.013, 0.02, false), _at(place.x + 0.048, place.y - 0.035, place.z), Color("#e02838")]]
		"etoile":
			var x: float = -m.brow_half - 0.008
			return [[_box(0.01, 0.045, 0.045), _at(x, m.brow + 0.02, 0.04)], [_box(0.01, 0.045, 0.045), _at(x, m.brow + 0.02, 0.04, Vector3(PI / 4, 0, 0))]]
		"antenne":
			return [[_ring(m.brow_half + 0.002, m.brow_half + 0.014), _at(0, m.eyes + 0.03, 0.0, Vector3(PI / 2, 0, 0)), Color("#c9d4de")], [_tube(0.004, 0.006, 0.16, 6), _at(0.05, m.crown + 0.08, 0.0, Vector3(0, 0, -0.2)), Color("#c9d4de")], [_dome(0.018, 0.036, false), _at(0.067, m.crown + 0.165, 0.0)]]
		"moustache":
			return [[_dome(0.02, 0.04, false), _at(0.024, m.lip + 0.012, m.lip_front + 0.006, Vector3(0, 0, -0.3), Vector3(1.7, 0.75, 0.7))], [_dome(0.02, 0.04, false), _at(-0.024, m.lip + 0.012, m.lip_front + 0.006, Vector3(0, 0, 0.3), Vector3(1.7, 0.75, 0.7))]]
		"lunettes", "rondes":
			var apart: float = m.half * 0.42
			var size: float = m.half * 0.36
			var out := []
			for side in [-1.0, 1.0]:
				if thing == "rondes":
					out.append([_ring(size * 0.86, size), _at(side * apart, m.eyes, m.face + 0.014, Vector3(PI / 2, 0, 0))])
				else:
					out.append([_tube(size, size, 0.01, 14), _at(side * apart, m.eyes, m.face + 0.014, Vector3(PI / 2, 0, 0), Vector3(1.0, 1.0, 0.8))])
				out.append([_box(0.006, 0.008, m.face + 0.02), _at(side * (m.half + 0.004), m.eyes + 0.006, m.face * 0.5)])
			out.append([_box(apart * 2.0 - size * 1.6, 0.008, 0.008), _at(0, m.eyes + size * 0.25, m.face + 0.016)])
			return out
	return []
