extends Node3D
# Baie-Néon as prepared by addons/nuit_bake/town_bake.gd: its geometry, its light, and what is known of
# its places. Also answers what level.gd answers for the arcade (the light around a character).

const ORDER := [0, 1, 2, 3, 4, 5]
const LIDS := 8  # the layer of the arcade's fences: stops bodies, neither the eye, the camera nor the cars

@export var data := {}

static var _pictures: Texture2DArray  # one for the town, the cars and the rest
static var _others := {}  # "horizon", "map"

var spots: Dictionary:
	get: return data.spots
var sun := Vector3.ONE  # set by the sky, for the light of the characters
var sky := Vector3.ONE * 0.5
var night := 0.0

var _far := []  # the rooms out of town (the offices, the places one burgles)


# The pictures, as one array: what every material of the town looks into.
static func dress(looks: Array, from: String) -> void:
	if _pictures == null:
		var images: Array[Image] = []
		var all: Resource = load(from.get_base_dir() + "/ville_images.res")
		images.assign(all.get_meta("images"))
		for name: String in ["horizon", "map"]:
			_others[name] = ImageTexture.create_from_image(all.get_meta(name))
		_pictures = Texture2DArray.new()
		_pictures.create_from_images(images)
	for look: ShaderMaterial in looks:
		look.set_shader_parameter("pictures", _pictures)


static func picture(name: String) -> Texture2D:
	return _others.get(name)


static func forget_pictures() -> void:
	_pictures = null
	_others = {}


# Once loaded, before it is shown.
func setup() -> void:
	dress(data.looks, scene_file_path)
	_lids()
	_far = get_children().filter(func(n: Node) -> bool: return n.has_meta("room") and data.rooms[n.get_meta("room")][2] > 20.0)


# From the windows of one of them, one would see the others hanging in the sky.
func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var here := room_at(camera.global_position) if camera != null and camera.global_position.y > 20.0 else ""
	for piece: Node3D in _far:
		piece.visible = here == "" or piece.get_meta("room") == here


# The ceilings stop whoever jumps from the top of a wardrobe: they would go over the walls.
func _lids() -> void:
	var lids := StaticBody3D.new()
	lids.name = "Lids"
	lids.collision_layer = LIDS
	lids.collision_mask = 0
	for name: String in data.rooms:
		var r: Array = data.rooms[name]
		var over := (r[0] as Rect2).grow(0.25)
		var box := BoxShape3D.new()
		box.size = Vector3(over.size.x, 0.3, over.size.y)
		var lid := CollisionShape3D.new()
		lid.shape = box
		lid.position = Vector3(over.get_center().x, r[2] + r[1] + 0.15, over.get_center().y)
		lids.add_child(lid)
	add_child(lids)


# A place by its name.
func spot(name: String) -> Vector3:
	return data.spots[name][0]


# The way someone looks there, in radians: 0 towards +z.
func facing(name: String) -> float:
	return deg_to_rad(data.spots[name][1])


# The room p is in: its lamps are always on. "" outside.
func room_at(p: Vector3) -> String:
	for name: String in data.rooms:
		var r: Array = data.rooms[name]
		if (r[0] as Rect2).grow(0.3).has_point(Vector2(p.x, p.z)) and p.y > r[2] - 0.6 and p.y < r[2] + r[1] + 0.2:
			return name
	return ""


# Light around p, as six colours: +x, -x, +y (from above), -y, +z, -z.
func light_at(p: Vector3) -> PackedColorArray:
	var out := PackedColorArray()
	out.resize(6)
	var grid: Vector2i = data.probe_grid
	var at: Vector2 = (Vector2(p.x, p.z) - (data.probe_rect as Rect2).position) / data.probe_step
	if p.x > data.far.position.x - 20.0:  # the offices, the places one burgles
		at = ((Vector2(p.x, p.z) - (data.far as Rect2).position) / data.probe_step).clamp(Vector2(0, 1), Vector2(grid.x - 1.01, data.far_rows - 1.01))
		at.y += grid.y - data.far_rows
	at = at.clamp(Vector2.ZERO, Vector2(grid) - Vector2.ONE * 1.001)
	var i := int(at.x)
	var j := int(at.y)
	var f := at - Vector2(i, j)
	var lamps := 1.0 if room_at(p) != "" else night
	var bytes: PackedByteArray = data.probe
	for c: Array in [[i, j, (1.0 - f.x) * (1.0 - f.y)], [i + 1, j, f.x * (1.0 - f.y)], [i, j + 1, (1.0 - f.x) * f.y], [i + 1, j + 1, f.x * f.y]]:
		var base: int = (c[1] * grid.x + c[0]) * 30
		var w: float = c[2] * 4.0
		for k in 6:
			var b := base + k * 5
			var s := bytes[b + 3] / 255.0
			var a := bytes[b + 4] / 255.0
			s *= s
			a *= a
			var r := bytes[b] / 255.0
			var g := bytes[b + 1] / 255.0
			var l := bytes[b + 2] / 255.0
			var lift := 1.0 + 0.9 / (0.45 + 4.0 * maxf(r * r, maxf(g * g, l * l)))  # as in town_solid.gdshader
			out[k] += Color((r * r * lift * lamps + s * sun.x + a * sky.x) * w, (g * g * lift * lamps + s * sun.y + a * sky.y) * w, (l * l * lift * lamps + s * sun.z + a * sky.z) * w, 0.0)
	return out
