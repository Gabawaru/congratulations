extends RefCounted

func test_fnop_round_trip_keeps_the_restaurant() -> String:
	var r: Node = load("res://scenes/restaurant.tscn").instantiate()
	r.save_path = ""
	(Engine.get_main_loop() as SceneTree).root.add_child(r)
	var visit: Node3D = r.get_node("FnopVisit")
	if visit.try_passage() or visit.room != null:
		r.free()
		return "remote passage should not teleport or load the room"
	r.player.global_position = visit.ENTRY
	var before: Transform3D = r.player.global_transform
	var staff: Node = r.staff
	var money: float = r.model.money
	r.set_physics_process(false)
	r.player.set_physics_process(false)
	var entered: bool = visit.try_passage()
	var meshes: int = visit.room.mesh_count
	var bodies: int = visit.room.find_children("*", "StaticBody3D", true, false).size()
	var bed_scale_ok := false
	for child: Node in visit.room.get_children():
		if child is Node3D and child.name == "SM_BedSet01Wood":
			bed_scale_ok = is_equal_approx(child.basis.x.length(), 1.0616484) and is_equal_approx(child.basis.z.length(), 0.7370064)
	var placed: bool = r.player.global_position.distance_to(visit.ROOM_ORIGIN + visit.ROOM_SPAWN) < 0.01
	await (Engine.get_main_loop() as SceneTree).physics_frame
	var space: PhysicsDirectSpaceState3D = r.get_world_3d().direct_space_state
	var from: Vector3 = visit.ROOM_ORIGIN + visit.ROOM_SPAWN + Vector3(0, 0.6, 0)
	var query := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 2, 0))
	query.exclude = [r.player.get_rid()]
	var floor_hit := space.intersect_ray(query)
	for i in 40:
		r.player.velocity = Vector3(0, -2, 0)
		r.player.move_and_slide()
		await (Engine.get_main_loop() as SceneTree).physics_frame
	var walking_start: Vector3 = r.player.global_position
	for i in 60:
		r.player.velocity = Vector3(0, -2, -2)
		r.player.move_and_slide()
		await (Engine.get_main_loop() as SceneTree).physics_frame
	var walked_in: bool = walking_start.z - r.player.global_position.z > 1.8
	for i in 90:
		r.player.velocity = Vector3(0, -2, 2)
		r.player.move_and_slide()
		await (Engine.get_main_loop() as SceneTree).physics_frame
	var walked_out: bool = r.player.global_position.distance_to(visit.ROOM_ORIGIN + visit.ROOM_EXIT) < visit.REACH
	var returned: bool = visit.try_passage()
	var preserved: bool = r.staff == staff and r.staff.members.size() == 4 and r.model.money == money
	var at_start: bool = r.player.global_transform.is_equal_approx(before)
	var light: DirectionalLight3D = r.find_children("*", "DirectionalLight3D", true, false)[0]
	var light_restored: bool = light.visible
	r.free()
	return "" if light_restored and bed_scale_ok and entered and placed and walked_in and walked_out and returned and preserved and at_start and meshes == 91 and bodies == 91 and not floor_hit.is_empty() else "Fnop geometry/collisions/walking/round trip must preserve the live restaurant (scale %s, walk in %s, walk out %s)" % [bed_scale_ok, walked_in, walked_out]
