extends RefCounted
# Loads a .glb at runtime (no editor import step): catalog assets live under res://assets,
# which is .gdignore'd so Godot's importer never duplicates them.


# Phones and tablets have a fraction of a PC's video memory, and the girls' textures are up to
# 4K: there, textures are brought down to this size (4K -> 1K is 16 times less memory).
const MOBILE_TEXTURE_SIZE := 1024

static var _smaller := _bring_down()


# On phones, brings each picture down as it is read, on the thread that reads: afterwards it would have
# to come back from the graphics card.
class Smaller:
	extends GLTFDocumentExtension

	func _parse_image_data(_state: GLTFState, data: PackedByteArray, type: String, into: Image) -> Error:
		if type == "image/png":
			into.load_png_from_buffer(data)
		elif type == "image/jpeg":
			into.load_jpg_from_buffer(data)
		if not into.is_empty():
			bring_down(into, MOBILE_TEXTURE_SIZE)
		return OK  # an empty one is left to the engine

	static func bring_down(image: Image, size: int) -> void:
		if maxi(image.get_width(), image.get_height()) <= size:
			return
		var scale := float(size) / maxi(image.get_width(), image.get_height())
		image.resize(maxi(1, roundi(image.get_width() * scale)), maxi(1, roundi(image.get_height() * scale)), Image.INTERPOLATE_BILINEAR)
		image.generate_mipmaps()


static func _bring_down() -> Smaller:
	if not (OS.has_feature("mobile") or "--phone-files" in OS.get_cmdline_user_args()):
		return null
	var out := Smaller.new()
	GLTFDocument.register_gltf_document_extension(out, true)
	return out


static func load_glb(path: String) -> Node3D:
	var got := []
	read(path, got)
	return build(got)


# The long part of it (a second or more for a girl), which another thread can do: fills `into` with what
# build() needs, or with nothing when the file cannot be read.
static func read(path: String, into: Array) -> void:
	if not FileAccess.file_exists(path):
		return
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		push_error("glb_loader: cannot read %s" % path)
		return
	into.append_array([doc, state])


static func build(got: Array) -> Node3D:
	if got.is_empty():
		return null
	var state: GLTFState = got[1]
	if OS.has_feature("mobile"):
		shrink_textures(state.get_materials(), MOBILE_TEXTURE_SIZE)
	return (got[0] as GLTFDocument).generate_scene(state) as Node3D


# Replaces the textures of these materials larger than `size` by smaller copies (shared ones once).
static func shrink_textures(materials: Array, size: int) -> void:
	var smaller := {}
	for material in materials:
		if not material is BaseMaterial3D:
			continue
		for param in BaseMaterial3D.TEXTURE_MAX:
			var texture: Texture2D = material.get_texture(param)
			if texture == null:
				continue
			if not smaller.has(texture):
				smaller[texture] = shrunk(texture, size)
			material.set_texture(param, smaller[texture])


static func shrunk(texture: Texture2D, size: int) -> Texture2D:
	if maxi(texture.get_width(), texture.get_height()) <= size:
		return texture
	var image := texture.get_image()
	if image == null:
		return texture
	if image.is_compressed():
		image.decompress()
	Smaller.bring_down(image, size)
	return ImageTexture.create_from_image(image)
