extends SceneTree
# Looks for holes the way a player would (dev tool): from all over a prepared level, in six directions,
# twice, with a pink void outside and with a green one. What is not the same in both is a hole: prints
# where each one is, the most seen first, and the pictures of the worst ones.
# With --note, what it saw goes to holes/<level>.json: bake.gd closes these holes the next time.
#   godot --path game --script res://addons/nuit_bake/look_out.gd -- --level=salon [--platform=pc] [--out=file.jpg]
#   [--every=1] (one place out of so many) [--from=0] (the first one) [--aside] (not from the middle of the squares) [--note]

const SIZE := Vector2i(384, 216)
const VOIDS := [Color(1, 0, 1), Color(0, 1, 0)]
const TURNS := [Vector2(0, 0), Vector2(90, 0), Vector2(180, 0), Vector2(270, 0), Vector2(45, 55), Vector2(225, -55)]
const NOTES := "res://addons/nuit_bake/holes/%s.json"
const RAYS := 12  # noted for one hole seen from one place


func _initialize() -> void:
	var a := {}
	for x in OS.get_cmdline_user_args():
		a[x.get_slice("=", 0)] = x.get_slice("=", 1)
	await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.disable_3d = true
	RenderingServer.global_shader_parameter_set("level_light", 1.0)
	RenderingServer.global_shader_parameter_set("level_relief", 0.0)
	var level: Node3D = load("res://assets/baked/%s/%s.scn" % [a.get("--platform", "pc"), a["--level"]]).instantiate()
	root.add_child(level)
	var cams: Array[Camera3D] = []  # for each direction, one before each void
	for k in TURNS.size() * 2:
		var view := SubViewport.new()
		view.size = SIZE
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		var cam := Camera3D.new()
		cam.fov = 80.0
		cam.near = 0.05
		cam.environment = Environment.new()
		cam.environment.background_mode = Environment.BG_COLOR
		cam.environment.background_color = VOIDS[k % 2]
		view.add_child(cam)
		cam.make_current()
		cams.append(cam)
	await physics_frame
	await physics_frame
	var space := root.world_3d.direct_space_state
	var luck := RandomNumberGenerator.new()
	luck.seed = 5
	var holes := []  # {at, views, most, eye, turn, image}
	var looked := 0
	var bad := 0
	var rays := []
	for i in range(int(a.get("--from", "0")), level.grid.size(), int(a.get("--every", "1"))):
		var eye: Vector3 = level.grid.points[i] + Vector3.UP * 1.45
		if a.has("--aside"):
			var to := eye + Vector3(luck.randf_range(-0.45, 0.45), luck.randf_range(-0.15, 0.15), luck.randf_range(-0.45, 0.45))
			var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, to + (to - eye).normalized() * 0.25, 1 | 2))
			eye = to if wall.is_empty() else eye
		level.look_from(eye)
		for k in cams.size():
			var t: Vector2 = TURNS[k / 2]
			cams[k].global_transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(t.y), deg_to_rad(fmod(t.x + i * 7.0, 360.0)), 0)), eye)
		await RenderingServer.frame_post_draw
		for t in TURNS.size():
			var shots: Array[PackedByteArray] = []
			var image: Image
			for k in 2:
				image = (cams[t * 2 + k].get_viewport() as SubViewport).get_texture().get_image()
				image.convert(Image.FORMAT_RGB8)
				shots.append(image.get_data())
			looked += 1
			if shots[0] == shots[1]:
				continue
			var open: Array[Vector2i] = []
			var box := Rect2i()
			for k in range(0, shots[0].size(), 3):
				if absi(shots[0][k + 1] - shots[1][k + 1]) > 90:
					var at := Vector2i(k / 3 % SIZE.x, k / 3 / SIZE.x)
					box = box.expand(at) if not open.is_empty() else Rect2i(at, Vector2i.ZERO)
					open.append(at)
			if open.size() < 2:
				continue
			bad += 1
			var cam := cams[t * 2]
			for k in range(0, open.size(), ceili(open.size() / float(RAYS))):
				var way := cam.project_ray_normal(Vector2(open[k]) + Vector2(0.5, 0.5))
				rays.append([eye.x, eye.y, eye.z, way.x, way.y, way.z].map(func(x: float) -> float: return snappedf(x, 0.0001)))
			# Around the hole there is a wall: that is where it is.
			var near := []
			for e: Vector2i in [Vector2i(box.position.x - 2, box.get_center().y), Vector2i(box.end.x + 2, box.get_center().y), Vector2i(box.get_center().x, box.position.y - 2), Vector2i(box.get_center().x, box.end.y + 2)]:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + cam.project_ray_normal(Vector2(e) + Vector2(0.5, 0.5)) * 80.0, 1 | 2))
				if not hit.is_empty():
					near.append(hit.position)
			near.sort_custom(func(x, y): return x.distance_to(eye) < y.distance_to(eye))
			var spot: Vector3 = near[near.size() / 2] if not near.is_empty() else eye
			var same := {}
			for h in holes:
				if (h.at as Vector3).distance_to(spot) < 0.9:
					same = h
			if same.is_empty():
				same = {"at": spot, "views": 0, "most": 0}
				holes.append(same)
			same.views += 1
			if open.size() > same.most:
				same.merge({"most": open.size(), "eye": eye, "turn": Vector2(fmod(TURNS[t].x + i * 7.0, 360.0), TURNS[t].y), "image": image, "at": spot}, true)
	holes.sort_custom(func(x, y): return x.views * 20 + x.most > y.views * 20 + y.most)
	print("OUT %s: %d views, %d with a hole, %d places" % [a["--level"], looked, bad, holes.size()])
	for h: Dictionary in holes.slice(0, 30):
		print("OUT near (%.1f, %.1f, %.1f) %3d views, up to %4d px from %.1f,%.1f,%.1f,%.0f,%.0f" % [h.at.x, h.at.y, h.at.z, h.views, h.most, h.eye.x, h.eye.y, h.eye.z, h.turn.x, h.turn.y])
	if a.has("--note") and not rays.is_empty():
		var path: String = NOTES % a["--level"]
		var known: Array = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else []
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
		FileAccess.open(path, FileAccess.WRITE).store_string("[\n%s\n]\n" % ",\n".join((known + rays).map(func(r: Array) -> String: return JSON.stringify(r))))
		print("OUT %d rays noted" % rays.size())
	if a.has("--out") and not holes.is_empty():
		var n := mini(30, holes.size())
		var sheet := Image.create(SIZE.x * 5, SIZE.y * ceili(n / 5.0), false, Image.FORMAT_RGB8)
		for i in n:
			sheet.blit_rect(holes[i].image, Rect2i(Vector2i.ZERO, SIZE), Vector2i(i % 5 * SIZE.x, i / 5 * SIZE.y))
		sheet.save_jpg(a["--out"], 0.9)
	quit(0 if holes.is_empty() else 1)
