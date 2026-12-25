extends RefCounted
# A level on its way to the baked scene: its triangles in world space, one part per mesh surface,
# and its materials as plain dictionaries. Filled from an imported map or by make_levels.gd.
#   material: {name, image (or null), tint, emit (Color added, times the texture), mode, two_sided}
#     mode: "opaque", "cutout" (alpha is a stencil), "glass" (blended), "water"
#   part: {name, material, v, n, uv, idx, solid, shown, door}   door: -1, or the door it belongs to

const SMALL := 0.3  # props smaller than this do not collide (see map_loader.gd)

var materials: Array[Dictionary] = []
var parts: Array[Dictionary] = []
var lamps: Array[Dictionary] = []  # of the made levels: {at, size, color, power, flicker}
var _by_material := {}  # source Material -> index
var _pictures := {}  # file -> Image, one for all its tints


func add_material(name: String, image: Image = null, tint := Color.WHITE, mode := "opaque", emit := Color.BLACK) -> int:
	materials.append({"name": name, "image": image, "tint": tint, "emit": emit, "mode": mode, "two_sided": false})
	return materials.size() - 1


func add_part(name: String, material: int, v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, idx: PackedInt32Array, solid := true) -> Dictionary:
	# The Salon's export has one normal in two upside down, and its ceilings lean by half a right
	# angle: the winding is what the eye sees, the normals follow it, and a wide face is flat. Those
	# corners get vertices of their own.
	var turned := {}
	for i in range(0, idx.size() - 2, 3):
		var out := (v[idx[i + 2]] - v[idx[i]]).cross(v[idx[i + 1]] - v[idx[i]])
		var longest := maxf(v[idx[i]].distance_to(v[idx[i + 1]]), maxf(v[idx[i + 1]].distance_to(v[idx[i + 2]]), v[idx[i + 2]].distance_to(v[idx[i]])))
		var wide := out.length() > longest * 0.3  # its height: a pipe's long triangles stay round
		out = out.normalized()
		for k in 3:
			var old := idx[i + k]
			var along := n[old].dot(out)
			if along >= (0.93 if wide else -0.2):
				continue
			var key := [old, out.snappedf(0.01)] if wide else [old]
			if not turned.has(key):
				turned[key] = v.size()
				v.append(v[old])
				n.append(out if wide else -n[old])
				uv.append(uv[old])
			idx[i + k] = turned[key]
	var part := {"name": name, "material": material, "v": v, "n": n, "uv": uv, "idx": idx, "solid": solid, "shown": true, "door": -1}
	parts.append(part)
	return part


# Shows the other side of a part.
static func turn(p: Dictionary) -> void:
	var idx: PackedInt32Array = p.idx
	for i in range(0, idx.size() - 2, 3):
		var swap := idx[i + 1]
		idx[i + 1] = idx[i + 2]
		idx[i + 2] = swap
	p.idx = idx
	var n: PackedVector3Array = p.n
	for i in n.size():
		n[i] = -n[i]
	p.n = n


# Every visible mesh under root (in the tree or not).
func add_scene(root: Node3D) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var xform := Transform3D()
		var node: Node = mi
		while node != root and node is Node3D:
			xform = (node as Node3D).transform * xform
			node = node.get_parent()
		var flip := xform.basis.determinant() < 0.0
		var normals := xform.basis.inverse().transposed()
		var solid := (xform * mi.get_aabb()).get_longest_axis_size() >= SMALL
		for s in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = xform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var idx := PackedInt32Array()
			if arrays[Mesh.ARRAY_INDEX] != null and not (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
				idx = arrays[Mesh.ARRAY_INDEX]
			else:
				idx = PackedInt32Array(range(v.size()))
			if flip:
				for i in range(0, idx.size() - 2, 3):
					var swap := idx[i + 1]
					idx[i + 1] = idx[i + 2]
					idx[i + 2] = swap
			var n := PackedVector3Array()
			if arrays[Mesh.ARRAY_NORMAL] != null:
				n = arrays[Mesh.ARRAY_NORMAL]
				for i in n.size():
					n[i] = (normals * n[i]).normalized()
			else:
				n = face_normals(v, idx)
			var uv := PackedVector2Array()
			if arrays[Mesh.ARRAY_TEX_UV] != null:
				uv = arrays[Mesh.ARRAY_TEX_UV]
			else:
				uv.resize(v.size())
			add_part(_name_of(mi), _material(mi.get_active_material(s)), v, n, uv, idx, solid)


# A mesh's own name, or its scene's when it says nothing (the Fnop export: every mesh is "Mesh").
static func _name_of(mi: Node) -> String:
	if not String(mi.name).begins_with("Mesh") or mi.get_parent() == null:
		return String(mi.name)
	var name := String(mi.get_parent().name)
	return name.get_slice("@", 1) if name.begins_with("@") else name  # Godot's own suffix for a name already taken


func _material(source: Material) -> int:
	if _by_material.has(source):
		return _by_material[source]
	var i := add_material(source.resource_name if source != null else "none")
	if source is BaseMaterial3D:
		var m: Dictionary = materials[i]
		m.tint = source.albedo_color
		if source.albedo_texture != null:
			m.image = source.albedo_texture.get_image()
			if m.image != null and m.image.is_compressed():
				m.image.decompress()
		if source.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			m.mode = "glass"
		elif source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			m.mode = "cutout" if is_stencil(m.image) else "opaque"
		if source.emission_enabled:
			m.emit = source.emission * source.emission_energy_multiplier
	_by_material[source] = i
	return i


# Whether an alpha channel is a cut-out. Unity's opaque materials keep a gloss map there: the
# pizzeria's floor, made of half-tones, was exported as a cut-out and could be seen through.
static func is_stencil(image: Image) -> bool:
	if image == null or image.detect_alpha() == Image.ALPHA_NONE:
		return false
	var small: Image = image.duplicate()
	if small.is_compressed():
		small.decompress()
	small.convert(Image.FORMAT_RGBA8)
	small.resize(64, 64, Image.INTERPOLATE_NEAREST)
	var between := 0
	var clear := 0
	for y in 64:
		for x in 64:
			var a := small.get_pixel(x, y).a8
			between += 1 if a > 6 and a < 248 else 0
			clear += 1 if a <= 6 else 0
	return between < 0.45 * 4096 and clear > 0.01 * 4096


static func face_normals(v: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	var n := PackedVector3Array()
	n.resize(v.size())
	for i in range(0, idx.size() - 2, 3):
		var c := (v[idx[i + 2]] - v[idx[i]]).cross(v[idx[i + 1]] - v[idx[i]])  # clockwise = front
		for k in 3:
			n[idx[i + k]] += c
	for i in n.size():
		n[i] = n[i].normalized() if n[i].length_squared() > 0.0 else Vector3.UP
	return n


# A material made for the game: one of the pictures of res://assets/textures (tools/make_level_textures.py).
func texture(file: String, tint := Color.WHITE, emit := Color.BLACK, gloss := 0.0) -> int:
	var name := "%s %s %s" % [file, tint.to_html(), emit.to_html()] + (" gloss %.2f" % gloss if gloss > 0.0 else "")
	for i in materials.size():
		if materials[i].name == name:
			return i
	if not _pictures.has(file):
		_pictures[file] = Image.load_from_file("res://assets/textures/%s.jpg" % file)
	var index := add_material(name, _pictures[file], tint, "opaque", emit)
	if gloss > 0.0:
		materials[index].gloss = gloss
	return index


# The picture of a leaf without the handle painted on it, for a door that has a real one.
func bare(file: String) -> int:
	var name := file + " bare"
	for i in materials.size():
		if materials[i].name == name:
			return i
	var image: Image = materials[texture(file)].image.duplicate()
	var size := Vector2(image.get_size())
	var below := image.get_region(Rect2i(Vector2i(size * Vector2(0.79, 0.62)), Vector2i(size * Vector2(0.17, 0.15))))
	image.blit_rect(below, Rect2i(Vector2i.ZERO, below.get_size()), Vector2i(size * Vector2(0.79, 0.455)))
	return add_material(name, image)


# The material of an imported map by its name, or one of the made pictures ("tex:metal").
func find_material(name: String) -> int:
	if name.begins_with("tex:"):
		return texture(name.substr(4))
	for i in materials.size():
		if materials[i].name == name:
			return i
	if name.begins_with("color:"):
		return add_material(name, null, Color(name.substr(6)))
	push_error("no material " + name)
	return 0


func triangles() -> int:
	var sum := 0
	for p in parts:
		sum += p.idx.size() / 3
	return sum


static func box_of(part: Dictionary) -> AABB:
	var box := AABB((part.v as PackedVector3Array)[part.idx[0]], Vector3.ZERO) if not part.idx.is_empty() else AABB()
	for i: int in part.idx:
		box = box.expand(part.v[i])
	return box


# --- building blocks (patches in the imported maps, and everything in the made levels) ---

# A box from a to b, textured in world units (metres per texture repeat), or once per face (fit).
# faces: which sides to draw, among "x", "X", "y", "Y", "z", "Z" (minus / plus).
func add_box(name: String, material: int, a: Vector3, b: Vector3, metres := 2.0, faces := "xXyYzZ", fit := false, solid := true) -> Dictionary:
	return add_box_at(name, material, Transform3D(Basis(), (a + b) / 2.0), (b - a).abs(), metres, faces, fit, solid)


func add_box_at(name: String, material: int, xform: Transform3D, size: Vector3, metres := 2.0, faces := "xXyYzZ", fit := false, solid := true) -> Dictionary:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var h := size / 2.0
	for f in faces:
		var normal := {"x": Vector3.LEFT, "X": Vector3.RIGHT, "y": Vector3.DOWN, "Y": Vector3.UP, "z": Vector3.FORWARD, "Z": Vector3.BACK}[f] as Vector3
		var up := Vector3.UP if absf(normal.y) < 0.5 else Vector3.FORWARD
		var right := up.cross(normal)
		var centre := normal * h
		var hu := absf(right.dot(h))
		var hv := absf(up.dot(h))
		var base := v.size()
		for corner: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var p := centre + right * hu * corner.x + up * hv * corner.y
			v.append(xform * p)
			n.append((xform.basis * normal).normalized())
			if fit:
				uv.append(Vector2(corner.x + 1.0, 1.0 - corner.y) / 2.0)
			else:
				var w := xform.origin + xform.basis.orthonormalized() * p
				uv.append(Vector2(w.dot(xform.basis.orthonormalized() * right), -w.dot(xform.basis.orthonormalized() * up)) / metres)
		idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	return add_part(name, material, v, n, uv, idx, solid)


# An upright cylinder or cone frustum.
func add_tube(name: String, material: int, foot: Vector3, height: float, r0: float, r1: float, sides := 16, metres := 1.0, solid := true) -> Dictionary:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var slope := (r0 - r1) / maxf(height, 0.001)
	for i in sides + 1:
		var a := TAU * i / sides
		var d := Vector3(cos(a), 0, sin(a))
		v.append(foot + d * r0)
		v.append(foot + d * r1 + Vector3.UP * height)
		var normal := (d + Vector3.UP * slope).normalized()
		n.append(normal)
		n.append(normal)
		uv.append(Vector2(a * maxf(r0, r1) / metres, 0))
		uv.append(Vector2(a * maxf(r0, r1) / metres, -height / metres))
		if i < sides:
			var b := i * 2
			idx.append_array([b, b + 3, b + 1, b, b + 2, b + 3])
	for top in [false, true]:
		var r := r1 if top else r0
		if r < 0.01:
			continue
		var base := v.size()
		for i in sides:
			var a := TAU * i / sides
			v.append(foot + Vector3(cos(a), 0, sin(a)) * r + Vector3.UP * (height if top else 0.0))
			n.append(Vector3.UP if top else Vector3.DOWN)
			uv.append(Vector2(cos(a), sin(a)) * r / metres)
		for i in range(1, sides - 1):
			idx.append_array([base, base + i, base + i + 1] if top else [base, base + i + 1, base + i])
	return add_part(name, material, v, n, uv, idx, solid)


func add_ball(name: String, material: int, centre: Vector3, radius: float, rings := 6, solid := false) -> Dictionary:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var sides := rings * 2
	for j in rings + 1:
		for i in sides + 1:
			var a := TAU * i / sides
			var b := PI * j / rings
			var d := Vector3(cos(a) * sin(b), cos(b), sin(a) * sin(b))
			v.append(centre + d * radius)
			n.append(d)
			uv.append(Vector2(float(i) / sides, float(j) / rings))
			if i < sides and j < rings:
				var k := j * (sides + 1) + i
				idx.append_array([k, k + sides + 2, k + 1, k, k + sides + 1, k + sides + 2])
	return add_part(name, material, v, n, uv, idx, solid)


# A picture ready for the graphics chip: with mipmaps, compressed for the platform.
static func squeeze(image: Image, platform: String, alpha: bool) -> ImageTexture:
	image.convert(Image.FORMAT_RGBA8 if alpha else Image.FORMAT_RGB8)
	image.generate_mipmaps()
	image.compress(Image.COMPRESS_S3TC if platform == "pc" else Image.COMPRESS_ETC2, Image.COMPRESS_SOURCE_SRGB)
	return ImageTexture.create_from_image(image)
