extends Node3D

const Room := preload("res://scenes/fnop_room.tscn")
const ENTRY := Vector3(0, 0, -7.3)
const ROOM_ORIGIN := Vector3(50, 0, 0)
const ROOM_SPAWN := Vector3(-3.8, 1.15, 15.3)
const ROOM_EXIT := Vector3(-3.8, 1.1, 16.8)
const REACH := 2.0
var room: Node3D
var visiting := false
var return_transform: Transform3D
var return_head := Vector3.ZERO
var return_spawn := Vector3.ZERO
var sunlight := {}

func _ready() -> void:
	_sign("PIECE FNOP\nE : visiter", ENTRY + Vector3(0, 1.7, 0))

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		var restaurant := get_parent()
		if not restaurant.tablet.visible and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and try_passage():
			get_viewport().set_input_as_handled()

func try_passage() -> bool:
	var player: CharacterBody3D = get_parent().player
	var target := ROOM_ORIGIN + ROOM_EXIT if visiting else ENTRY
	if player.global_position.distance_to(target) > REACH:
		return false
	if visiting:
		for light: DirectionalLight3D in sunlight:
			light.visible = sunlight[light]
		player.global_transform = return_transform
		player.head.rotation = return_head
		player.spawn_point = return_spawn
	else:
		for light: DirectionalLight3D in get_parent().find_children("*", "DirectionalLight3D", true, false):
			sunlight[light] = light.visible
			light.visible = false
		if room == null:
			room = Room.instantiate()
			room.position = ROOM_ORIGIN
			add_child(room)
			_sign("RESTAURANT\nE : revenir", ROOM_ORIGIN + ROOM_EXIT + Vector3(0, 1.6, 0))
		return_transform = player.global_transform
		return_head = player.head.rotation
		return_spawn = player.spawn_point
		player.global_position = ROOM_ORIGIN + ROOM_SPAWN
		player.rotation = Vector3.ZERO
		player.head.rotation = Vector3.ZERO
		player.spawn_point = player.global_position
	player.velocity = Vector3.ZERO
	player.fly_enabled = false
	visiting = not visiting
	return true

func _sign(text: String, location: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = location
	label.font_size = 48
	label.outline_size = 12
	label.pixel_size = 0.007
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)
