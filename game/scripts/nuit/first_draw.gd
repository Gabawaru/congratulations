extends Node3D
# Draws one of each thing the game shows, tiny, behind the poster of the launch. The first time the
# graphics card meets a material it gets it ready, and the game stops for that long (0.1 to 0.5 s
# each): all of them here rather than one by one in a corridor. It keeps on the disk what it learned,
# so that only the very first launch takes a while.

const Cast := preload("res://scripts/nuit/cast.gd")
const Quality := preload("res://scripts/nuit/quality.gd")
const Pickups := preload("res://scripts/nuit/pickups.gd")
const SHADERS := ["level", "level_two", "level_cut", "level_glass", "level_water", "night_character", "night_model"]

static var kept: Array[Shader] = []  # freed with the last decor that uses them, they would have to be made ready again

var left := 0.0  # share still to be drawn
var _todo: Array[Callable] = []  # each makes a thing
var _many := 1
var _last := 0  # when the last ones were asked for
var _shown: Array[Node] = []
var _lamp: SpotLight3D


func _ready() -> void:
	var phone := Cast.platform() == "mobile"
	for name: String in SHADERS + ["night_outline"]:
		_todo.append(_square.bind("res://shaders/%s%s.gdshader" % [name, "_phone" if phone and name in SHADERS else ""]))
	for kind in ["token", "battery"]:
		_todo.append(Pickups.make.bind(kind))
	_todo.append(Cast.halo)
	for through in [false, true]:
		_todo.append(_sign.bind(through))
	_todo.append(_flat)
	if not phone:  # there the engine lights with the torch: other programs, and others again with its shadow
		_lamp = SpotLight3D.new()
		_lamp.spot_range = 5.0
		_lamp.visible = false
		add_child(_lamp)
		Quality.apply(get_viewport(), _lamp)
		var again: Array[Callable] = [func() -> Node3D:
			_lamp.visible = true
			return Node3D.new()]
		_todo.append_array(again + _todo.slice(0, SHADERS.size()))
	_many = _todo.size()
	left = 1.0


# The next ones, once those before were drawn. True when all of them were.
func step() -> bool:
	for thing in _shown:
		thing.free()
	_shown.clear()
	var now := Time.get_ticks_msec()
	var at_once := 4 if now - _last < 60 else 1  # one by one when each one takes long: the bar moves
	_last = now
	for k in at_once:
		if not _todo.is_empty():
			var thing: Node3D = (_todo.pop_front() as Callable).call()
			add_child(thing)
			thing.position = Vector3(0.02 * k, 0.0, -0.6)
			thing.scale = Vector3.ONE * 0.02
			_shown.append(thing)
	left = float(_todo.size()) / _many
	return _shown.is_empty()


func _square(file: String) -> Node3D:
	var out := MeshInstance3D.new()
	out.mesh = QuadMesh.new()
	var material := ShaderMaterial.new()
	material.shader = load(file)
	if material.shader not in kept:
		kept.append(material.shader)
	out.material_override = material
	return out


func _sign(through: bool) -> Node3D:
	var out := Label3D.new()
	out.text = "E"
	out.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	out.no_depth_test = through
	return out


func _flat() -> Node3D:
	var out := MeshInstance3D.new()
	out.mesh = QuadMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	out.material_override = material
	return out
