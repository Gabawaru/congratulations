extends Node3D
# The sky of Baie-Néon and what the hour does to everything: the colours of the sun, of the sky and of
# the haze, the stars, how much the lamps are on. The light itself was computed once (town_bake.gd);
# here its three parts get their strength.

const FAR := 1400.0
# hour: [sun or moon, light of the sky, top of the dome, its foot, glow, haze, night, windows lit]
const HOURS := {
	0.0: [Color(0.20, 0.25, 0.46), Color(0.17, 0.18, 0.34), Color(0.015, 0.025, 0.09), Color(0.16, 0.08, 0.24), Color(0.12, 0.14, 0.24), Color(0.13, 0.08, 0.21), 1.0, 0.34],
	4.5: [Color(0.20, 0.25, 0.46), Color(0.17, 0.18, 0.35), Color(0.02, 0.03, 0.11), Color(0.17, 0.10, 0.27), Color(0.12, 0.14, 0.24), Color(0.14, 0.09, 0.23), 1.0, 0.10],
	6.3: [Color(0.55, 0.30, 0.30), Color(0.30, 0.27, 0.40), Color(0.15, 0.20, 0.44), Color(0.98, 0.55, 0.50), Color(0.9, 0.45, 0.3), Color(0.72, 0.46, 0.50), 0.6, 0.14],
	7.6: [Color(1.0, 0.74, 0.52), Color(0.44, 0.45, 0.55), Color(0.28, 0.50, 0.85), Color(1.0, 0.80, 0.68), Color(0.8, 0.5, 0.3), Color(0.86, 0.76, 0.74), 0.0, 0.0],
	10.0: [Color(1.06, 0.96, 0.82), Color(0.50, 0.56, 0.66), Color(0.19, 0.48, 0.92), Color(0.74, 0.88, 0.98), Color(0.4, 0.35, 0.25), Color(0.72, 0.84, 0.93), 0.0, 0.0],
	15.5: [Color(1.08, 0.97, 0.80), Color(0.50, 0.55, 0.65), Color(0.18, 0.46, 0.92), Color(0.78, 0.88, 0.96), Color(0.45, 0.36, 0.24), Color(0.75, 0.84, 0.91), 0.0, 0.0],
	18.3: [Color(1.10, 0.74, 0.46), Color(0.47, 0.42, 0.52), Color(0.24, 0.36, 0.76), Color(1.0, 0.72, 0.52), Color(0.95, 0.5, 0.2), Color(0.92, 0.68, 0.58), 0.0, 0.08],
	19.8: [Color(0.95, 0.42, 0.34), Color(0.38, 0.29, 0.44), Color(0.20, 0.18, 0.50), Color(1.0, 0.42, 0.46), Color(1.0, 0.4, 0.25), Color(0.78, 0.38, 0.46), 0.65, 0.35],
	21.2: [Color(0.26, 0.22, 0.42), Color(0.21, 0.18, 0.36), Color(0.05, 0.05, 0.20), Color(0.50, 0.17, 0.42), Color(0.4, 0.15, 0.3), Color(0.30, 0.13, 0.31), 1.0, 0.55],
	22.5: [Color(0.20, 0.25, 0.46), Color(0.18, 0.18, 0.35), Color(0.02, 0.03, 0.11), Color(0.20, 0.09, 0.28), Color(0.12, 0.14, 0.24), Color(0.16, 0.09, 0.24), 1.0, 0.55],
	24.0: [Color(0.20, 0.25, 0.46), Color(0.17, 0.18, 0.34), Color(0.015, 0.025, 0.09), Color(0.16, 0.08, 0.24), Color(0.12, 0.14, 0.24), Color(0.13, 0.08, 0.21), 1.0, 0.34],
}

var hour := 12.0
var sun := Vector3(1, 1, 1)  # what the town's light is multiplied by, for the characters too
var sky := Vector3(0.5, 0.5, 0.5)
var night := 0.0
var snow := 0.0  # on the ground and the roofs
var wet := 0.0  # the ground after the rain
var dark := 0.0  # clouds: how much of the sun they keep
var cut := 0.0  # 1: no more electricity in the streets
var cut_to := 0.0
var red := 0.0  # 1: the red night (events.gd): the moon, the sky and the haze take its colour
var red_to := 0.0
var sun_from := Vector3(-0.52, 0.62, 0.59)

var _dome := MeshInstance3D.new()
var _ring := MeshInstance3D.new()
var _sea := MeshInstance3D.new()
var _dome_look := ShaderMaterial.new()
var _sea_look := ShaderMaterial.new()
var _pools := MeshInstance3D.new()
var _pool_look := ShaderMaterial.new()


func _ready() -> void:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 24
	ball.rings = 12
	_dome_look.shader = load("res://shaders/town_dome.gdshader")
	_dome.mesh = ball
	_dome.material_override = _dome_look
	_dome.custom_aabb = AABB(Vector3.ONE * -FAR, Vector3.ONE * FAR * 2.0)
	_dome.sorting_offset = -4000.0
	add_child(_dome)
	_sea_look.shader = load("res://shaders/town_sea.gdshader")
	_sea.mesh = _water()
	_sea.material_override = _sea_look
	_sea.position.y = -0.8
	add_child(_sea)
	_pool_look.shader = load("res://shaders/town_pool.gdshader")
	_pools.mesh = _ponds()
	_pools.material_override = _pool_look
	add_child(_pools)
	for thing: MeshInstance3D in [_dome, _ring, _sea, _pools]:
		thing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	set_hour(hour)


# The other shore: `strips` is the picture (one row per strip).
func shore(strips: Texture2D) -> void:
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/town_ring.gdshader")
	look.set_shader_parameter("strips", strips)
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	const SIDES := 40
	const R := 620.0
	for k in SIDES:
		if k % 7 == 3:  # the open sea, here and there
			continue
		var row := (k * 3) % 4
		var base := v.size()
		for e: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			var a := TAU * (k + e.x) / SIDES
			v.append(Vector3(168 + cos(a) * R, -2.0 + e.y * 46.0, 105 + sin(a) * R))
			uv.append(Vector2((k + e.x) * 0.38, (row + 0.99 - e.y * 0.98) / 4.0))
		idx.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_ring.mesh = mesh
	_ring.material_override = look


static func _water() -> ArrayMesh:  # a ring of squares, finer near the island
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	var cuts_x := [-FAR, -300.0, -60.0, 14.0, 91.0, 168.0, 245.0, 322.0, 400.0, 700.0, FAR + 300.0]
	var cuts_z := [-FAR, -300.0, -60.0, 14.0, 105.0, 196.0, 230.0, 270.0, 340.0, 600.0, FAR]
	for j in cuts_z.size() - 1:
		for i in cuts_x.size() - 1:
			if i in [3, 4, 5, 6] and j in [3, 4]:  # under the island
				continue
			var base := v.size()
			v.append_array([Vector3(cuts_x[i], 0, cuts_z[j]), Vector3(cuts_x[i + 1], 0, cuts_z[j]), Vector3(cuts_x[i + 1], 0, cuts_z[j + 1]), Vector3(cuts_x[i], 0, cuts_z[j + 1])])
			idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _ponds() -> ArrayMesh:  # the swimming pool behind the flat, the pond of the park (make_town.gd)
	const SIDES := 24
	var v := PackedVector3Array([Vector3(40, 0, 104), Vector3(54, 0, 104), Vector3(54, 0, 111), Vector3(40, 0, 111), Vector3(140, 0.48, 105)])
	var idx := PackedInt32Array([0, 1, 2, 0, 2, 3])
	for k in SIDES:
		var a := TAU * k / SIDES
		v.append(v[4] + Vector3(cos(a), 0, sin(a)) * 7.1)
		idx.append_array([4, 5 + k, 5 + (k + 1) % SIDES])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func at_hour(h: float) -> Array:
	h = fposmod(h, 24.0)
	var before := 0.0
	var after := 24.0
	for k: float in HOURS:
		if k <= h:
			before = maxf(before, k)
		else:
			after = minf(after, k)
	var t := smoothstep(0.0, 1.0, (h - before) / (after - before))
	var out := []
	for i in 8:
		out.append(lerp(HOURS[before][i], HOURS[after][i], t))
	return out


func set_hour(h: float) -> void:
	hour = h
	var c := at_hour(h)
	sun = Vector3(c[0].r, c[0].g, c[0].b)
	sky = Vector3(c[1].r, c[1].g, c[1].b)
	if dark > 0.0:
		sun *= 1.0 - 0.62 * dark
		sky *= 1.0 - 0.18 * dark
		var grey := Color(0.42, 0.46, 0.54) * (1.0 - 0.75 * float(c[6]))
		for i: int in [2, 3, 5]:
			c[i] = (c[i] as Color).lerp(grey, 0.72 * dark)
	red = move_toward(red, red_to, 0.012)
	if red > 0.0:
		sun = sun.lerp(Vector3(0.62, 0.10, 0.12), red)
		sky = sky.lerp(Vector3(0.30, 0.09, 0.15), red)
		c[2] = (c[2] as Color).lerp(Color(0.10, 0.0, 0.03), red)
		c[3] = (c[3] as Color).lerp(Color(0.66, 0.06, 0.10), red)
		c[4] = (c[4] as Color).lerp(Color(0.9, 0.12, 0.10), red)
		c[5] = (c[5] as Color).lerp(Color(0.40, 0.04, 0.09), red)
	cut = cut_to if cut_to < 0.5 or cut > 0.6 else lerpf(cut, 1.0, 0.7)
	night = c[6] * (1.0 - 0.93 * cut)
	c[7] *= 1.0 - cut
	var by_night := h > 20.6 or h < 5.6
	# the disc goes round; the shadows do not: the light was computed for one place of the sun
	var turn := fposmod(h - (20.6 if by_night else 5.6), 24.0) / (9.0 if by_night else 15.0)
	var way := Vector3(cos(PI * turn), sin(PI * turn) * 0.75 + 0.04, 0.62).normalized()
	RenderingServer.global_shader_parameter_set("town_sun", sun)
	RenderingServer.global_shader_parameter_set("town_sky", sky)
	RenderingServer.global_shader_parameter_set("town_haze", Vector4(c[5].r, c[5].g, c[5].b, 0.0021))
	RenderingServer.global_shader_parameter_set("town_night", Vector4(night, c[7], wet, snow))
	night = c[6]
	var disc := (Color(0.92, 0.95, 1.0) if by_night else Color(1.0, 0.95, 0.85)).lerp(Color(1.0, 0.22, 0.16), red)
	for look: ShaderMaterial in [_dome_look, _sea_look, _pool_look]:
		look.set_shader_parameter("top", c[2])
		look.set_shader_parameter("low", c[3])
		look.set_shader_parameter("disc", disc if look == _dome_look else c[0])
		look.set_shader_parameter("sun_from", way)
	_dome_look.set_shader_parameter("glow", c[4])
	_dome_look.set_shader_parameter("size", 0.99965 if by_night else 0.9990)
	_dome_look.set_shader_parameter("stars", clampf(night * 1.6 - 0.75, 0.0, 0.8) * (1.0 - dark))
	_dome_look.set_shader_parameter("cloud", (c[3] as Color).lerp(Color.WHITE, 0.55 * (1.0 - night)))
