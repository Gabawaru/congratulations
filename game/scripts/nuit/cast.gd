extends RefCounted
# The characters of Nuit Blanche. Those prepared by addons/nuit_bake (one mesh, one picture, clean
# moves) come from res://assets/baked/<platform>/cast; the other outfits of the girls are read from
# the original files, slower, and put under the same light. Every one is an actor.gd.

const Actor := preload("res://scripts/nuit/actor.gd")
const Outfits := preload("res://scripts/outfits.gd")
const GlbLoader := preload("res://scripts/glb_loader.gd")

const LAYER := 4  # aimed at with E, never in the way of the walk grid
const RADIUS := 0.35
const HEIGHT := 1.75
const LOOKS := 5  # avatar-1 to avatar-5, one per player

# What the girls can wear without reading their original file: outfit in the catalog -> prepared id.
const DRESSED := {
	"bonfie": {"Habillée": "bonfie-habillee", "McRonalds": "bonfie-mcronalds"},
	"chiku": {"Max888": "chiku-max888", "Habillée": "chiku-habillee"},
	"fexa": {"Habillée": "fexa-habillee"},
	"frenni": {"Habillée": "frenni-habillee"},
	"marie": {"Habillée": "marie-habillee", "Noël": "marie-noel", "Grenouillère": "marie-grenouillere"},
	"goldie": {"Habillée": "goldie-habillee"},
	"type0": {"Habillée": "type0-habillee"},
}
const TOP := {"bonfie": 2.82, "chiku": 2.31, "fexa": 2.41, "frenni": 2.14, "marie": 2.42, "goldie": 2.79, "type0": 2.79}  # metres in their files: ears and hat included
# Their files make giants of some of them beside the players (1.87 m): how much smaller they are in the game.
const SIZE := {"bonfie": 0.87, "goldie": 0.87, "type0": 0.87, "fexa": 0.94, "marie": 0.94}
# Metres the original files sink them into the floor by when they stand, wave or clap (addons/nuit_bake/cast.gd
# puts the soles of those it prepares on the floor); an outfit with thicker soles needs more, in every move.
const SOLES := {"bonfie": 0.065, "chiku": 0.045, "fexa": 0.06, "frenni": 0.055, "marie": 0.05}
const THICK_SOLES := {"Soubrette": 0.05}
const HUNTER_SCALE := {"endo": 1.42, "dr_livesey": 1.2, "padoru": 1.25}  # bigger than in their game
# Moves of the original files, best first, for the outfits that were not prepared.
const ORIGINAL := {
	"idle": ["PARADAedit", "FRENNIPARADAedit", "zomb IDLE"],
	"sad": ["SAD_Idle"],
	"walk": ["CHIKU_SAD_WALK"],
	"clap": ["APLAUSOedit"],
	"wave": ["SALUDO Bonfie edit", "SALUDO chiku edit", "SALUDO frenni edit", "SALUDA marie", "SALUDA GOLDIE"],
	"dance": ["BAILE2", "FRENNI BAILE1"],
}

static var owed := PackedStringArray()  # files the title screen asked for and left before they came
static var _scenes := {}  # id -> PackedScene, kept: a night needs the same ones every time (and the Salon)
static var _halo: QuadMesh
static var _shadow: PlaneMesh


static func platform() -> String:
	return "mobile" if OS.has_feature("mobile") or "--phone-files" in OS.get_cmdline_user_args() else "pc"


static func file(id: String) -> String:
	return "res://assets/baked/%s/cast/%s.scn" % [platform(), id]


static func decor(level: String) -> String:
	return "res://assets/baked/%s/%s.scn" % [platform(), level]


# How tall a girl is in the game, ears and hat included.
static func tall(girl: String) -> float:
	return TOP.get(girl, 2.4) * SIZE.get(girl, 1.0)


static func holds(id: String) -> bool:
	return _scenes.has(id)


static func kept(id: String) -> PackedScene:
	return _scenes.get(id)


static func avatar(look: int) -> String:
	return "avatar-%d" % (look % LOOKS + 1)


# The prepared character for a girl and an outfit ("" = her usual one), or "" when there is none.
static func dressed(girl: String, outfit := "") -> String:
	var wardrobe: Dictionary = DRESSED.get(girl, {})
	return wardrobe.values()[0] if outfit == "" and not wardrobe.is_empty() else wardrobe.get(outfit, "")


# Files to load before these characters (or the Salon) can be made without a wait (see nuit.gd, _go_to).
static func missing(ids: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in ids:
		var path := decor(id) if id == "salon" else file(id)
		if id != "" and not _scenes.has(id) and not path in out:
			out.append(path)
	return out


static func keep(path: String, scene: PackedScene) -> void:
	if scene != null:
		_scenes[path.get_file().get_basename()] = scene


# A prepared character, or null when its file is missing.
static func make(id: String) -> Actor:
	if not _scenes.has(id):
		if not ResourceLoader.exists(file(id)):
			push_error("cast: %s is missing (construire-nuit-blanche.bat prepares it)" % file(id))
			return null
		_scenes[id] = load(file(id))
	var actor := Actor.new()
	actor.name = id
	var body: Node3D = _scenes[id].instantiate()
	actor.add_child(body)
	actor.moves = body.get_node("Moves")
	actor.bodies = [body.get_node("Skeleton/Body")]
	actor.once = {"wave": true}
	actor.scale = Vector3.ONE * float(HUNTER_SCALE.get(id, body.get_meta("size", SIZE.get(id.get_slice("-", 0), 1.0))))
	_add_handle(actor)
	_add_shadow(actor)
	return actor


# A girl in one of her outfits. When it was not prepared, she comes from her original file: `got` is what
# GlbLoader.read made of it, else it is read here and now.
static func make_girl(girl: String, entry: Dictionary, outfit := "", got := []) -> Actor:
	var id := dressed(girl, outfit)
	var actor: Actor = make(id) if id != "" else make_original(entry, outfit, got, SIZE.get(girl, 1.0))
	if actor != null:
		if id == "":
			var more: float = THICK_SOLES.get(outfit, 0.0)
			actor.lifts = {"": more}
			for role in ["idle", "wave", "clap"]:
				actor.lifts[role] = more + float(SOLES.get(girl, 0.0))
		actor.set_meta("girl", girl)
		actor.set_meta("outfit", outfit)
	return actor


static func make_original(entry: Dictionary, outfit: String, got := [], size := 1.0) -> Actor:
	var model := GlbLoader.build(got) if not got.is_empty() else GlbLoader.load_glb(entry.glb)
	if model == null:
		return null
	var actor := Actor.new()
	actor.name = "Model"
	actor.add_child(model)
	actor.set_meta("original", true)
	Outfits.apply(actor, entry, outfit)
	for left: Node in actor.find_children("*CROSENEU__Accordion", "MeshInstance3D", true, false):
		left.free()  # no hand holds it: it would lie half in the floor, between the feet
	var shader: Shader = load("res://shaders/night_model%s.gdshader" % ("_phone" if platform() == "mobile" else ""))
	for mi: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):  # those of the other outfits too
		var lengths := range(mi.mesh.get_surface_count()).map(func(s): return mi.mesh.surface_get_array_index_len(s))
		var total: int = lengths.reduce(func(a, b): return a + b, 0)
		for i in lengths.size():
			var source := mi.mesh.surface_get_material(i) as BaseMaterial3D
			var night := ShaderMaterial.new()
			night.shader = shader
			if source != null:
				night.set_shader_parameter("picture", source.albedo_texture)
				night.set_shader_parameter("tint", source.albedo_color)
			if lengths.size() > 1 and lengths[i] * 2 == total:  # the whole mesh once more, over itself
				night.set_shader_parameter("hole", 2.0)
			mi.set_surface_override_material(i, night)  # no contour added: most of these models carry their own
		actor.bodies.append(mi)
	var players := actor.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		actor.moves = players[0]
		for role: String in ORIGINAL:
			for move: String in ORIGINAL[role]:
				if actor.moves.has_animation(move):
					actor.names[role] = move
					actor.moves.get_animation(move).loop_mode = Animation.LOOP_NONE if role == "wave" else Animation.LOOP_LINEAR
					break
		actor.once = {"wave": true}
	actor.scale = Vector3.ONE * size
	_add_handle(actor)
	_add_shadow(actor)
	return actor


static func _round(middle: Color, edge: Color) -> GradientTexture2D:
	var fade := Gradient.new()
	fade.set_color(0, middle)
	fade.set_color(1, edge)
	var out := GradientTexture2D.new()
	out.gradient = fade
	out.fill = GradientTexture2D.FILL_RADIAL
	out.fill_from = Vector2(0.5, 0.5)
	out.fill_to = Vector2(1.0, 0.5)
	out.width = 64
	out.height = 64
	return out


# The soft shadow under someone, who would float without it: the lamps' own were computed before.
static func _add_shadow(actor: Node3D) -> void:
	if _shadow == null:
		var dark := StandardMaterial3D.new()
		dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dark.disable_fog = true
		dark.albedo_texture = _round(Color(0, 0, 0, 0.7), Color(0, 0, 0, 0))
		_shadow = PlaneMesh.new()
		_shadow.size = Vector2(1.1, 1.1)
		_shadow.material = dark
	var patch := MeshInstance3D.new()
	patch.name = "Shadow"
	patch.mesh = _shadow
	patch.position.y = 0.02
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	actor.add_child(patch)


# The red glow of a hunter, seen from far in the dark.
static func halo(id := "") -> Node3D:
	if _halo == null:
		var red := StandardMaterial3D.new()
		red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		red.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		red.disable_fog = true  # it would add the fog's colour over the whole square
		red.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		red.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		red.albedo_texture = _round(Color(1, 1, 1), Color(0, 0, 0))
		red.albedo_color = Color(0.5, 0.03, 0.01)
		_halo = QuadMesh.new()
		_halo.size = Vector2(1.5, 1.5)
		_halo.material = red
	var glow := MeshInstance3D.new()
	glow.mesh = _halo
	glow.position.y = {"endo": 0.9, "dr_livesey": 1.15, "padoru": 0.7}.get(id, 1.15)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return glow


# What the player's aim touches.
static func _add_handle(actor: Node3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = LAYER
	body.collision_mask = 0
	var capsule := CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = HEIGHT
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = HEIGHT / 2.0
	body.add_child(shape)
	actor.add_child(body)
	body.scale = Vector3.ONE / actor.scale
