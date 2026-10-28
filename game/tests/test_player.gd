extends RefCounted
# Player: respawn below the map, fly mode without gravity.

const PlayerScene := preload("res://scenes/player.tscn")


func _player() -> CharacterBody3D:
	var p: CharacterBody3D = PlayerScene.instantiate()
	Engine.get_main_loop().root.add_child(p)
	return p


func test_player_respawns_below_limit() -> String:
	var p := _player()
	p.spawn_point = Vector3(0, 2, 0)
	p.global_position = Vector3(0, -60, 0)
	p._physics_process(1.0 / 60.0)
	var y := p.global_position.y
	p.free()
	return "" if absf(y - 2.0) < 0.1 else "player should respawn at y=2, is at %.2f" % y


func test_fly_mode_ignores_gravity() -> String:
	var p := _player()
	p.global_position = Vector3(0, 10, 0)
	p.fly_enabled = true
	for i in 30:
		p._physics_process(1.0 / 60.0)
	var y := p.global_position.y
	p.free()
	return "" if absf(y - 10.0) < 0.01 else "fly mode should hold altitude, y=%.3f" % y
