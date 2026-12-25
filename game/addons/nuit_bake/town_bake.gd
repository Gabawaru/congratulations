extends SceneTree
# Prepares the town of the story mode (run before an export, see construire-nuit-blanche.bat):
#   godot --headless --path game --script res://addons/nuit_bake/town_bake.gd [-- --draft | --samples=8]
# make_town.gd draws it; here its pictures become one array per platform, its light is computed by
# Blender (light_town.py) and everything is saved in res://assets/baked/<pc|mobile>: ville.scn (the
# town), ville_images.res (the pictures) and ville_objets.scn (cars and what moves).
# --draft: a guess instead of the light, into baked/draft: to look at the shapes without waiting.
# --samples=8: the true light, but grainy, in two minutes instead of ten.

const Faces := preload("res://addons/nuit_bake/town_faces.gd")
const Maker := preload("res://addons/nuit_bake/make_town.gd")
const Things := preload("res://addons/nuit_bake/make_town_things.gd")

const SIZE := 2048  # of the light map
const PIECE := 28.0
const PICTURE := "res://assets/textures/ville/%s.png"
const BORROWED := "res://assets/textures/%s.jpg"
const OUT_DIR := "res://assets/baked/%s"
const SUN_FROM := Vector3(-0.52, 0.62, 0.59)  # the only shadows there are: an afternoon's, from over the sea
const PROBE_STEP := 2.0
const PROBES := Rect2(14, 14, 308, 248)
const FAR_ROWS := 13  # after the town's: those of the offices and of the places one burgles, which are elsewhere
const BLENDER: PackedStringArray = ["C:/Program Files/Blender Foundation/Blender 5.1/blender.exe", "blender"]
const WALK_SIZE := Vector2i(336, 262)
const GROUND := 1 | 16  # layers: the decor's, and one for the wheels
const WALL := 1 | 32

var town: Maker
var g: Faces
var draft := false
var samples := 64
var chart := PackedInt32Array()  # five per quad, see light_town.py
var uv2 := PackedVector2Array()  # four per quad
var lamp_map := PackedByteArray()
var sky_map := PackedByteArray()
var probe := PackedByteArray()
var probe_grid := Vector2i.ZERO
var _clock := 0


func _initialize() -> void:
	draft = "--draft" in OS.get_cmdline_user_args()
	for option in OS.get_cmdline_user_args():
		if option.begins_with("--samples="):
			samples = maxi(1, option.get_slice("=", 1).to_int())
	_clock = Time.get_ticks_msec()
	town = Maker.new()
	town.make()
	g = town.g
	note("%d quads, %d lamps, %d blocks, %d parked cars, %d spots, %d places" % [g.kind.size(), g.lamps.size(), g.blocks.size(), town.parked.size(), town.spots.size(), g.places.size()])
	if not _charts():
		quit(1)
		return
	probe_grid = Vector2i(PROBES.size / PROBE_STEP) + Vector2i.ONE
	probe_grid.y += FAR_ROWS
	if draft:
		_guess()
	elif not _light():
		quit(1)
		return
	for platform: String in ["draft"] if draft else ["pc", "mobile"]:
		_save(platform)
	quit()


func note(text: String) -> void:
	print("%6.1f s  %s" % [(Time.get_ticks_msec() - _clock) / 1000.0, text])


# --- places on the light map ---

# Quads large enough have a rectangle of it, the others one texel.
func _charts() -> bool:
	var many := g.kind.size()
	chart.resize(many * 5)
	uv2.resize(many * 4)
	var big := []  # [columns, rows, quad, turned]
	var small := PackedInt32Array()
	for q in many:
		var d := g.dens[q]
		var p := g.pos[q * 4]
		var across := maxf(p.distance_to(g.pos[q * 4 + 1]), g.pos[q * 4 + 3].distance_to(g.pos[q * 4 + 2]))
		var up := maxf(p.distance_to(g.pos[q * 4 + 3]), g.pos[q * 4 + 1].distance_to(g.pos[q * 4 + 2]))
		if d <= 0.0 or maxf(across, up) * d < 1.5:
			small.append(q)
			continue
		var w := clampi(ceili(across * d), 1, 700) + 1
		var h := clampi(ceili(up * d), 1, 700) + 1
		big.append([maxi(w, h), mini(w, h), q, 1 if h > w else 0])
	big.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1] if a[1] != b[1] else a[0] > b[0])
	var rows := ceili(small.size() / float(SIZE))
	for k in small.size():
		var q := small[k]
		chart[q * 5] = k % SIZE
		chart[q * 5 + 1] = k / SIZE
		for c in 4:
			uv2[q * 4 + c] = (Vector2(k % SIZE, k / SIZE) + Vector2(0.5, 0.5)) / SIZE
	var shelves := []  # [y, height, x reached]
	var bottom := rows + 1
	var used := 0
	for b: Array in big:
		var w: int = b[0] + 2
		var h: int = b[1] + 2
		used += w * h
		var shelf: Array = []
		for s: Array in shelves:  # the best place among those already open
			if s[1] >= h and s[2] + w <= SIZE and (shelf.is_empty() or s[1] < shelf[1]):
				shelf = s
		if shelf.is_empty() or shelf[1] > h * 1.35 + 2 and bottom + h <= SIZE:
			shelf = [bottom, h, 0]
			shelves.append(shelf)
			bottom += h
			if bottom > SIZE:
				push_error("the light map is too small: %d quads of %d placed" % [big.find(b), big.size()])
				return false
		var x: int = shelf[2] + 1
		var y: int = shelf[0] + 1
		shelf[2] += w
		var q: int = b[2]
		chart[q * 5] = x
		chart[q * 5 + 1] = y
		chart[q * 5 + 2] = b[0]
		chart[q * 5 + 3] = b[1]
		chart[q * 5 + 4] = b[3]
		var low := Vector2(x + 0.5, y + 0.5) / SIZE
		var high := Vector2(x + b[0] - 0.5, y + b[1] - 0.5) / SIZE
		var corners := [Vector2(low.x, high.y), high, Vector2(high.x, low.y), low]
		if b[3] == 1:
			corners = [Vector2(low.x, high.y), low, Vector2(high.x, low.y), high]
		for c in 4:
			uv2[q * 4 + c] = corners[c]
	note("light map: %d charts and %d texels, %d of %d rows, %.0f %% of them used" % [big.size(), small.size(), bottom, SIZE, 100.0 * used / (bottom * SIZE)])
	return true


# --- light ---

func _guess() -> void:
	lamp_map.resize(SIZE * SIZE * 4)
	sky_map.resize(SIZE * SIZE)
	sky_map.fill(115)
	var sun := SUN_FROM.normalized()
	for q in g.kind.size():
		var lit := roundi(sqrt(maxf(0.0, g.nor[q * 4].dot(sun)) / 4.0) * 255.0)
		if chart[q * 5 + 2] == 0:
			lamp_map[(chart[q * 5 + 1] * SIZE + chart[q * 5]) * 4 + 3] = lit
			continue
		for y in range(chart[q * 5 + 1], chart[q * 5 + 1] + chart[q * 5 + 3]):
			for x in range(chart[q * 5], chart[q * 5] + chart[q * 5 + 2]):
				lamp_map[(y * SIZE + x) * 4 + 3] = lit
	probe.resize(probe_grid.x * probe_grid.y * 30)
	probe.fill(110)


func _light() -> bool:
	var dir := ProjectSettings.globalize_path("res://../build/nuit_light/ville")
	DirAccess.make_dir_recursive_absolute(dir)
	var means := {}
	for name in Maker.PICTURES:
		var image := _picture(name)
		image.resize(1, 1, Image.INTERPOLATE_LANCZOS)
		means[name] = image.get_pixel(0, 0)
	var albedo := PackedFloat32Array()
	var flags := PackedByteArray()
	for q in g.kind.size():
		var c := g.tint[q]
		var mean: Color = means[g.layers[c.a8 & 63]] if g.kind[q] != Faces.CUT else Color(0.25, 0.45, 0.2)
		albedo.append_array([c.r * mean.r, c.g * mean.g, c.b * mean.b])
		var shines := (c.a8 >> 6) >= Faces.SELF and g.layers[c.a8 & 63] == "tube"
		flags.append((0 if g.kind[q] == Faces.GLASS or shines else 1) | (2 if g.kind[q] == Faces.CUT else 0))
	var probes := PackedVector3Array()
	for j in probe_grid.y:
		for i in probe_grid.x:
			var p := PROBES.position + Vector2(i, j) * PROBE_STEP
			if j >= probe_grid.y - FAR_ROWS:
				p = Maker.OFFICE.position + Vector2(i, j - (probe_grid.y - FAR_ROWS + 1)).max(Vector2.ZERO) * PROBE_STEP
				probes.append(Vector3(clampf(p.x, Maker.OFFICE.position.x + 0.8, Maker.OFFICE.end.x - 0.8 if i < 19 else INF), Maker.HIGH + Maker.FLOOR + 1.45, clampf(p.y, Maker.OFFICE.position.y + 0.8, Maker.OFFICE.end.y - 0.8)))
				continue
			probes.append(Vector3(p.x, (Maker.sand(p.y) if p.y > 196.0 and (p.x < 133.0 or p.x > 147.0) else Maker.KERB) + 1.15, p.y))
	var files := {"pos": g.pos.to_byte_array(), "nor": g.nor.to_byte_array(), "uv": g.uvs.to_byte_array(), "albedo": albedo.to_byte_array(), "flags": flags, "chart": chart.to_byte_array(), "probes": probes.to_byte_array()}
	var stamp := FileAccess.get_md5("res://addons/nuit_bake/light_town.py") + FileAccess.get_md5(PICTURE % "feuilles")
	for name: String in files:
		var f := FileAccess.open("%s/%s.bin" % [dir, name], FileAccess.WRITE)
		f.store_buffer(files[name])
		f.close()
		stamp += FileAccess.get_md5("%s/%s.bin" % [dir, name])
	var list := g.lamps.map(func(l: Dictionary) -> Dictionary: return {"at": [l.at.x, l.at.y, l.at.z], "size": [l.size.x, l.size.y], "color": [l.color.r, l.color.g, l.color.b], "power": l.power, "to": [l.to.x, l.to.y, l.to.z]})
	var json := JSON.stringify({"size": SIZE, "samples": samples, "lamps": list, "sun_from": [SUN_FROM.x, SUN_FROM.y, SUN_FROM.z], "leaves": ProjectSettings.globalize_path(PICTURE % "feuilles"), "probe_grid": [probe_grid.x, probe_grid.y]})
	var f := FileAccess.open(dir + "/town.json", FileAccess.WRITE)
	f.store_string(json)
	f.close()
	stamp += json.md5_text()
	if not FileAccess.file_exists(dir + "/done.txt") or FileAccess.get_file_as_string(dir + "/done.txt") != stamp:
		DirAccess.remove_absolute(dir + "/done.txt")
		var blender := "blender"
		for path: String in BLENDER:
			if FileAccess.file_exists(path):
				blender = path
				break
		note("Blender at work")
		var said := []
		var code := OS.execute(blender, ["--background", "--factory-startup", "--python-exit-code", "1", "--python", ProjectSettings.globalize_path("res://addons/nuit_bake/light_town.py"), "--", dir], said, true)
		if code != 0:
			push_error("Blender could not compute the light of the town (code %d)\n%s" % [code, "\n".join(said).right(3000)])
			return false
		for line in "\n".join(said).split("\n"):
			if line.begins_with("LIGHT"):
				note(line.strip_edges())
		f = FileAccess.open(dir + "/done.txt", FileAccess.WRITE)
		f.store_string(stamp)
		f.close()
	else:
		note("light: unchanged since the last bake")
	lamp_map = FileAccess.get_file_as_bytes(dir + "/lamps.bin")
	sky_map = FileAccess.get_file_as_bytes(dir + "/sky.bin")
	probe = FileAccess.get_file_as_bytes(dir + "/probe.bin")
	return true


# --- pictures ---

# One picture of the town: its alpha is what shines at night. Those that come from the arcade do not.
func _picture(name: String) -> Image:
	var image: Image
	if Maker.BORROWED.has(name):
		image = Image.load_from_file(BORROWED % Maker.BORROWED[name])
		image.convert(Image.FORMAT_RGBA8)
		if name not in ["voiture", "jeux_ecrans"]:
			var data := image.get_data()
			for i in range(3, data.size(), 4):
				data[i] = 0
			image = Image.create_from_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, data)
	else:
		image = Image.load_from_file(PICTURE % name)
		image.convert(Image.FORMAT_RGBA8)
	return image


# The pictures, compressed: town.gd makes one array of them (without a screen, Godot cannot save an array).
func _images(platform: String) -> void:
	var side := 512 if platform == "mobile" else 1024
	var path := (OUT_DIR % platform) + "/ville_images.res"
	var stamp := ""
	for name in Maker.PICTURES:
		stamp += FileAccess.get_md5(BORROWED % Maker.BORROWED[name] if Maker.BORROWED.has(name) else PICTURE % name)
	stamp = (stamp + platform + "rgba" + FileAccess.get_md5(PICTURE % "horizon") + str(hash(town.roofs)) + "map1").md5_text()
	if FileAccess.file_exists(path):
		var before: Resource = load(path)
		if before != null and before.get_meta("stamp", "") == stamp and before.has_meta("images"):
			return
	var list: Array[Image] = []
	for name in Maker.PICTURES:
		var image := _picture(name)
		if image.get_width() != side or image.get_height() != side:
			image.resize(side, side, Image.INTERPOLATE_LANCZOS)
		image.generate_mipmaps()
		image.compress_from_channels(Image.COMPRESS_ETC2 if platform == "mobile" else Image.COMPRESS_S3TC, Image.USED_CHANNELS_RGBA)
		list.append(image)
	var out := Resource.new()
	out.set_meta("stamp", stamp)
	out.set_meta("images", list)
	var horizon := Image.load_from_file(PICTURE % "horizon")
	horizon.convert(Image.FORMAT_RGBA8)
	if platform == "mobile":
		horizon.resize(horizon.get_width() / 2, horizon.get_height() / 2, Image.INTERPOLATE_LANCZOS)
	horizon.generate_mipmaps()
	horizon.compress(Image.COMPRESS_ETC2 if platform == "mobile" else Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_GENERIC)
	out.set_meta("horizon", horizon)
	out.set_meta("map", _map())
	ResourceSaver.save(out, path, ResourceSaver.FLAG_COMPRESS)
	note("%s: %d pictures of %d, %s, %.0f MB" % [platform, list.size(), side, list[0].get_format(), list.size() * list[0].get_data_size() / 1048576.0])


# The town seen from above, for the map of the phone: four pixels per metre.
func _map() -> Image:
	const M := 4.0
	var out := Image.create(int(Maker.MAP[0].length() * Maker.T * M), int(Maker.MAP.size() * Maker.T * M), false, Image.FORMAT_RGB8)
	out.fill(Color("#1c3f5e"))
	var fill := func(r: Rect2, c: Color) -> void: out.fill_rect(Rect2i(r.position * M, r.size * M), c)
	for r in Maker.MAP.size():
		for c in Maker.MAP[r].length():
			var letter := Maker.MAP[r][c]
			var tile := Rect2(Vector2(c, r) * Maker.T, Vector2.ONE * Maker.T)
			match letter:
				"~": pass
				"s": fill.call(tile, Color("#e3cd96"))
				"q": fill.call(tile, Color("#c9a27c"))
				"=":
					fill.call(tile, Color("#8a8c98"))
					fill.call(tile.grow(-Maker.SIDE), Color("#474a57"))
					for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						if Maker.tile(c + d.x, r + d.y) == "=":
							fill.call(tile.grow(-Maker.SIDE).merge(Rect2(tile.get_center() + Vector2(d) * (Maker.T / 2.0) - Vector2.ONE * 0.1, Vector2.ONE * 0.2).grow_individual(0 if d.x != 0 else 4.4, 0 if d.y != 0 else 4.4, 0 if d.x != 0 else 4.4, 0 if d.y != 0 else 4.4)), Color("#474a57"))
				"g", "u": fill.call(tile, Color("#4f8a56"))
				"a": fill.call(tile, Color("#7f8a86"))
				_: fill.call(tile, Color("#9c97a3"))
	fill.call(Rect2(134.0, 196.0, 12.0, 60.0), Color("#b98f66"))
	for roof: Array in town.roofs:
		fill.call((roof[0] as Rect2).grow(0.5), Color("#2b2338"))
		fill.call(roof[0], (roof[2] as Color).lerp(Color("#6b6480"), 0.35))
	out.generate_mipmaps()
	return out


# --- the scenes ---

func _save(platform: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR % platform))
	_images(platform)
	var leaves := Image.load_from_file(PICTURE % "feuilles")
	if platform == "mobile":
		leaves.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	leaves.convert(Image.FORMAT_RGBA8)
	leaves.generate_mipmaps()
	leaves.compress(Image.COMPRESS_ETC2 if platform == "mobile" else Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_GENERIC)
	var lamps := ImageTexture.create_from_image(Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, lamp_map))
	var sky := ImageTexture.create_from_image(Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_R8, sky_map))
	var materials := []
	for name: String in ["solid", "cut", "glass"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/town_%s.gdshader" % name)
		if name != "glass":
			m.set_shader_parameter("lamp_map", lamps)
			m.set_shader_parameter("sky_map", sky)
		if name == "cut":
			m.set_shader_parameter("leaves", ImageTexture.create_from_image(leaves))
		materials.append(m)

	var scene := Node3D.new()
	scene.name = "Ville"
	scene.set_script(load("res://scripts/histoire/town.gd"))
	var add := func(parent: Node, child: Node, name: String) -> void:
		child.name = name
		parent.add_child(child)
		child.owner = scene
	var of := []  # place -> kind -> quads
	for p in g.places.size():
		of.append([PackedInt32Array(), PackedInt32Array(), PackedInt32Array()])
	for q in g.kind.size():
		of[g.place[q]][g.kind[q]].append(q)
	var triangles := 0
	var surfaces := 0
	for p in g.places.size():
		var mesh := ArrayMesh.new()
		for k in 3:
			var quads: PackedInt32Array = of[p][k]
			if quads.is_empty():
				continue
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(quads))
			mesh.surface_set_material(mesh.get_surface_count() - 1, materials[k])
			triangles += quads.size() * 2
			surfaces += 1
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not g.places[p].contains("_"):  # a room: from the street, one sees only what is near its windows
			mi.set_meta("room", g.places[p])
			mi.visibility_range_end = 75.0
		add.call(scene, mi, "Piece_" + g.places[p])

	# collisions, by pieces of 28 m
	var faces := {Faces.GROUND: {}, Faces.WALL: {}}
	for q in g.kind.size():
		var b := g.body[q]
		if b == Faces.NONE:
			continue
		var m := (g.pos[q * 4] + g.pos[q * 4 + 2]) / 2.0
		var where := Vector2i(floori(m.x / PIECE), floori(m.z / PIECE))
		if not faces[b].has(where):
			faces[b][where] = PackedVector3Array()
		var i := q * 4
		faces[b][where].append_array([g.pos[i], g.pos[i + 3], g.pos[i + 2], g.pos[i], g.pos[i + 2], g.pos[i + 1]])
	for box: AABB in g.blocks:
		var m := box.get_center()
		var where := Vector2i(floori(m.x / PIECE), floori(m.z / PIECE))
		if not faces[Faces.WALL].has(where):
			faces[Faces.WALL][where] = PackedVector3Array()
		faces[Faces.WALL][where].append_array(_box_faces(box))
	for b: int in faces:
		var solid := StaticBody3D.new()
		solid.collision_layer = GROUND if b == Faces.GROUND else WALL
		solid.collision_mask = 0
		add.call(scene, solid, "Ground" if b == Faces.GROUND else "Walls")
		for where: Vector2i in faces[b]:
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(faces[b][where])
			var col := CollisionShape3D.new()
			col.shape = shape
			add.call(solid, col, "Shape_%d_%d" % [where.x, where.y])

	var walk := _walk()
	scene.data = {"walk": walk, "walk_size": WALK_SIZE, "spots": town.spots, "parked": town.parked, "cones": town.cones, "signs": town.signs, "map": Maker.MAP, "sun_from": SUN_FROM.normalized(),
		"far": Rect2(Maker.OFFICE.position - Vector2(0, PROBE_STEP), Vector2((probe_grid.x - 1) * PROBE_STEP, 24)), "homes": town.homes, "far_rows": FAR_ROWS, "probe": probe, "probe_rect": PROBES, "probe_step": PROBE_STEP, "probe_grid": probe_grid, "rooms": town.rooms, "roofs": town.roofs, "looks": materials}
	var packed := PackedScene.new()
	packed.pack(scene)
	var path := (OUT_DIR % platform) + "/ville.scn"
	var error := ResourceSaver.save(packed, path, ResourceSaver.FLAG_COMPRESS)
	scene.free()
	note("%s: %s, %.1f MB on disk, %d draws, %d triangles" % [platform, error_string(error), FileAccess.get_file_as_bytes(path).size() / 1048576.0, surfaces, triangles])
	var things := Things.new()
	path = (OUT_DIR % platform) + "/ville_objets.scn"
	packed = things.pack()
	error = ResourceSaver.save(packed, path, ResourceSaver.FLAG_COMPRESS)
	note("%s: things %s, %.1f MB, %s" % [platform, error_string(error), FileAccess.get_file_as_bytes(path).size() / 1048576.0, things.said])


func _arrays(quads: PackedInt32Array) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedVector2Array()
	var l := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for q in quads:
		var base := v.size()
		for k in 4:
			v.append(g.pos[q * 4 + k])
			n.append(g.nor[q * 4 + k])
			t.append(g.uvs[q * 4 + k])
			l.append(uv2[q * 4 + k])
			c.append(g.tint[q])
		idx.append_array([base, base + 3, base + 2, base, base + 2, base + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = t
	arrays[Mesh.ARRAY_TEX_UV2] = l
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_INDEX] = idx
	return arrays


# Where people can stand, one bit per square metre: nothing between the knee and the head, and dry land.
func _walk() -> PackedByteArray:
	const BODY := 0.28
	var shut := PackedByteArray()
	shut.resize(WALK_SIZE.x * WALK_SIZE.y)
	var close := func(low: Vector2, high: Vector2) -> void:
		for z in range(maxi(0, ceili(low.y - BODY - 0.5)), mini(WALK_SIZE.y - 1, floori(high.y + BODY - 0.5)) + 1):
			for x in range(maxi(0, ceili(low.x - BODY - 0.5)), mini(WALK_SIZE.x - 1, floori(high.x + BODY - 0.5)) + 1):
				shut[z * WALK_SIZE.x + x] = 1
	for q in g.kind.size():
		if g.body[q] != Faces.WALL:
			continue
		var low := g.pos[q * 4]
		var high := low
		for k in range(1, 4):
			low = low.min(g.pos[q * 4 + k])
			high = high.max(g.pos[q * 4 + k])
		var under := 0.62 if low.z < 197.0 else 0.9 + Maker.sand(low.z)
		if high.y > under and low.y < under + 1.2 and low.x < 340.0:
			close.call(Vector2(low.x, low.z), Vector2(high.x, high.z))
			var behind := g.nor[q * 4] * -0.3  # a wall between two squares closes the one behind it
			for z in range(maxi(0, floori(low.z + behind.z + 0.01)), mini(WALK_SIZE.y - 1, floori(high.z + behind.z - 0.01)) + 1):
				for x in range(maxi(0, floori(low.x + behind.x + 0.01)), mini(WALK_SIZE.x - 1, floori(high.x + behind.x - 0.01)) + 1):
					shut[z * WALK_SIZE.x + x] = 1
	for box: AABB in g.blocks:
		if box.end.y > 0.62 and box.position.y < 1.8 and box.position.x < 340.0:
			close.call(Vector2(box.position.x, box.position.z), Vector2(box.end.x, box.end.z))
	close.call(Vector2(206.2, 149.4), Vector2(207.9, 157.2))  # the stairs to the Underground
	var out := PackedByteArray()
	out.resize(ceili(shut.size() / 8.0))
	var free := 0
	for z in WALK_SIZE.y:
		for x in WALK_SIZE.x:
			var letter := Maker.tile(floori(x / Maker.T), floori(z / Maker.T))
			var dry := letter != "~" or (x >= 134 and x < 146 and z >= 196 and z < 236) or (x >= 126 and x < 154 and z >= 236 and z < 258)
			if dry and shut[z * WALK_SIZE.x + x] == 0:
				var k := z * WALK_SIZE.x + x
				out[k >> 3] |= 1 << (k & 7)
				free += 1
	note("%d square metres to walk on" % free)
	return out


static func _box_faces(box: AABB) -> PackedVector3Array:
	var out := PackedVector3Array()
	var p := func(i: int) -> Vector3: return box.get_endpoint(i)  # bit 2: x, bit 1: y, bit 0: z
	for f: Array in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		out.append_array([p.call(f[0]), p.call(f[1]), p.call(f[2]), p.call(f[0]), p.call(f[2]), p.call(f[3])])
	return out
