extends RefCounted
# The torches on phones. Their materials work out the light of a torch themselves
# (shaders/torch.gdshaderinc): the SpotLight3D nodes only say where each one is and how strong, the
# renderer no longer knows them.

const MANY := 4  # columns in the shader


# Takes a lamp away from the renderer.
static func take(lamp: Light3D) -> void:
	RenderingServer.instance_set_base(lamp.get_instance(), RID())


# Every frame. lamps: the player's own, then the others'; beyond MANY, those far from `eye` stay dark.
static func shine(lamps: Array, eye := Vector3.ZERO) -> void:
	var lit := lamps.filter(func(l: Light3D): return l != null and l.is_visible_in_tree())
	if lit.size() > MANY:
		lit.sort_custom(func(a: Light3D, b: Light3D): return a.global_position.distance_squared_to(eye) < b.global_position.distance_squared_to(eye))
	var at := Projection(Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO)
	var to := at
	for k in mini(lit.size(), MANY):
		var lamp: Light3D = lit[k]
		var place := lamp.global_position
		var way := -lamp.global_basis.z.normalized()
		at[k] = Vector4(place.x, place.y, place.z, lamp.light_energy)
		to[k] = Vector4(way.x, way.y, way.z, 0.0)
	RenderingServer.global_shader_parameter_set("torch_at", at)
	RenderingServer.global_shader_parameter_set("torch_to", to)
