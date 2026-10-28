extends Node3D
# Static room geometry and placements from Fnop's Cuarto_1; no Blueprint gameplay is run.
const ROOT := "res://assets/fnop/cuarto1/"
const GlbLoader := preload("res://scripts/glb_loader.gd")
var mesh_count := 0

func _ready() -> void:
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "static.json"))
	var scenes := {}
	var materials := {}
	var defaults: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "mesh-materials.json"))
	for row: Dictionary in rows:
		var props: Dictionary = row.Properties
		var source: String = props.StaticMesh.ObjectPath
		if not scenes.has(source):
			var template: Node3D = GlbLoader.load_glb(ROOT + source.get_slice(".", 0) + ".glb")
			assert(template != null, "Missing Fnop mesh: " + source)
			var packed := PackedScene.new()
			var error := packed.pack(template)
			assert(error == OK, "Cannot pack Fnop mesh: " + source)
			scenes[source] = packed
			template.free()
		var instance: Node3D = scenes[source].instantiate()
		var q: Array = row.GltfRotation
		instance.basis = Basis(Quaternion(q[0], q[1], q[2], q[3])).scaled_local(_vector(props.get("RelativeScale3D", {}), 1.0))
		instance.position = _vector(props.get("RelativeLocation", {})) * 0.01
		add_child(instance)
		for mesh: MeshInstance3D in instance.find_children("*", "MeshInstance3D", true, false):
			var slots: Array = defaults[source].duplicate()
			var overrides: Array = props.get("OverrideMaterials", [])
			for i in mini(slots.size(), overrides.size()):
				if overrides[i] != null:
					slots[i] = overrides[i].ObjectPath
			for i in mini(slots.size(), mesh.mesh.get_surface_count()):
				if slots[i] != null:
					if not materials.has(slots[i]):
						materials[slots[i]] = _material(slots[i])
					mesh.set_surface_override_material(i, materials[slots[i]])
			mesh.create_trimesh_collision()
			mesh_count += 1
	for location in [Vector3(-5, 3.5, 6), Vector3(6, 3.5, 6), Vector3(-5, 3.5, 14), Vector3(6, 3.5, 14)]:
		var light := OmniLight3D.new()
		light.position = location
		light.omni_range = 12.0
		light.light_energy = 0.6
		add_child(light)

func _vector(value: Dictionary, fallback := 0.0) -> Vector3:
	return Vector3(value.get("X", fallback), value.get("Z", fallback), value.get("Y", fallback))

func _material(source: String) -> StandardMaterial3D:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT + source.get_slice(".", 0) + ".json"))
	var result := StandardMaterial3D.new()
	result.roughness = 0.8
	for color_key in ["DiffuseColor", "Color", "GlassColor"]:
		if data.Colors.has(color_key):
			var c: Dictionary = data.Colors[color_key]
			result.albedo_color = Color(c.R, c.G, c.B, c.A if color_key == "GlassColor" else 1.0)
			if color_key == "GlassColor":
				result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			break
	for key: String in data.Textures:
		if not (key in ["BaseMap", "PM_Diffuse", "PM_Normals"] or key.ends_with("_Color") or key.ends_with("_NormalDX") or key.ends_with("_Roughness")):
			continue
		var path: String = data.Textures[key].ObjectPath
		var image := Image.load_from_file(ROOT + path.get_slice(".", 0) + ".png")
		assert(image != null and not image.is_empty(), "Missing Fnop texture: " + path)
		var texture := ImageTexture.create_from_image(image)
		if key in ["BaseMap", "PM_Diffuse"] or key.ends_with("_Color"):
			result.albedo_texture = texture
		elif key == "PM_Normals" or key.ends_with("_NormalDX"):
			result.normal_enabled = true
			result.normal_texture = texture
		elif key.ends_with("_Roughness"):
			result.roughness_texture = texture
	return result
