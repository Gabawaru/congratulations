extends Node3D
# The fortune wheel on the wall of the Salon: twelve wedges of the same size, a pointer, and a camera in
# front of it for whoever plays. Its face looks along +Z. What it stops on was decided by the host
# (nuit_model.gd, spin): everyone sees the same spin.

signal stopped

const Style := preload("res://scripts/nuit/style.gd")
const Wardrobe := preload("res://scripts/nuit/wardrobe.gd")
const Model := preload("res://scripts/nuit/nuit_model.gd")
const Sound := preload("res://scripts/sound.gd")

const RADIUS := 0.92
const HUB := 0.13
const SECONDS := 5.6
const TURNS := 6
const TICK_EVERY := 0.035  # seconds: at full speed the pegs go by faster than one can hear
const WOOD := Color(0.13, 0.05, 0.035)
const GOLD := Color(0.93, 0.66, 0.2)
const WEDGE := {"clothes": Color(0.62, 0.04, 0.1), "tokens": Color(0.05, 0.36, 0.17), "gift": Color(0.72, 0.16, 0.42), "again": Color(0.12, 0.2, 0.5),
	"outfit": Color(0.42, 0.1, 0.45), "cash": Color(0.1, 0.42, 0.4)}

var view: Camera3D
var turning := false
var _disc := Node3D.new()
var _face := MeshInstance3D.new()
var _pointer := Node3D.new()
var _words: Array[Label3D] = []
var _bulbs: Array[MeshInstance3D] = []
var _angle := 0.0  # of the disc, in radians: the wedge at the top is the one at this angle, clockwise
var _from := 0.0
var _to := 0.0
var _time := 0.0
var _blink := 0.0
var _peg := 0
var _tick_left := 0.0
var _v := PackedVector3Array()
var _c := PackedColorArray()


func _init() -> void:
	name = "Wheel"
	_board()
	add_child(_disc)
	_disc.position.z = 0.09
	_disc.add_child(_face)
	_rim()
	for i in Model.WHEEL.size():
		var word := Label3D.new()
		word.font = Style.bold()
		word.font_size = 44
		word.pixel_size = 0.00115
		word.outline_size = 12
		word.width = 580
		word.autowrap_mode = TextServer.AUTOWRAP_OFF
		var a := i * TAU / Model.WHEEL.size()
		word.position = Vector3(sin(a), cos(a), 0) * RADIUS * 0.56 + Vector3(0, 0, 0.016)
		word.rotation.z = PI / 2.0 - a
		_disc.add_child(word)
		_words.append(word)
	view = Camera3D.new()
	view.fov = 62.0
	view.position = Vector3(0.66, 0.16, 2.62)
	add_child(view)


# The prizes, one per wedge.
func show_prizes(prizes: Array) -> void:
	if prizes.size() != Model.WHEEL.size():
		return
	var step := TAU / prizes.size()
	for i in prizes.size():
		var prize: Dictionary = prizes[i]
		var color: Color = WEDGE.get(prize.kind, Color.BLACK)
		if prize.kind == "colour":
			color = Wardrobe.COLOURS[prize.name].dye
			color = Color.from_hsv(color.h, color.s, clampf(color.v, 0.18, 0.8)) if color.s > 0.02 else Color(0.35, 0.36, 0.4)
		elif prize.kind == "tokens" and prize.n >= 50:
			color = GOLD.darkened(0.15)
		for k in 4:
			var a := (i - 0.5 + k / 4.0) * step
			var b := (i - 0.5 + (k + 1) / 4.0) * step
			var inner := color.darkened(0.45)
			_corner(Vector3.ZERO, inner)
			_corner(Vector3(sin(a), cos(a), 0) * RADIUS, color)
			_corner(Vector3(sin(b), cos(b), 0) * RADIUS, color)
		_words[i].text = Model.prize_name(prize)
		_words[i].font_size = 44 if _words[i].text.length() < 17 else 36
	for i in prizes.size():  # a thin line of gold between two wedges
		var a := (i - 0.5) * step
		var out := Vector3(sin(a), cos(a), 0)
		var side := Vector3(cos(a), -sin(a), 0) * 0.006
		_quad(out * HUB - side, out * RADIUS - side, out * RADIUS + side, out * HUB + side, GOLD, 0.006)
	_face.mesh = _mesh()


# Turns until the wedge `index` is under the pointer, `off` (-1 to 1) away from its middle.
func spin(index: int, off: float) -> void:
	var step := TAU / Model.WHEEL.size()
	var target := index * step + off * step * 0.38
	_from = fposmod(_angle, TAU)
	_to = _from - fposmod(_from - target, TAU) - TURNS * TAU
	_time = 0.0
	turning = true


func _process(delta: float) -> void:
	_blink += delta * (3.0 if turning else 1.0)
	for k in _bulbs.size():
		_bulbs[k].visible = fposmod(_blink * 1.6 + k * 0.5, 1.0) < 0.5
	_tick_left -= delta
	_pointer.rotation.z = lerpf(_pointer.rotation.z, 0.0, 1.0 - exp(-16.0 * delta))
	if not turning:
		return
	_time += delta
	var share := minf(_time / SECONDS, 1.0)
	_angle = lerpf(_from, _to, 1.0 - pow(1.0 - share, 3.4))
	_disc.rotation.z = _angle
	var peg := floori(_angle / TAU * Model.WHEEL.size() + 0.5)
	if peg != _peg:
		_peg = peg
		_pointer.rotation.z = -0.34
		if _tick_left <= 0.0:
			_tick_left = TICK_EVERY
			Sound.at("wheel_tick", global_position, -4.0, 14.0)
	if share >= 1.0:
		turning = false
		stopped.emit()


# --- its pieces ---

func _corner(p: Vector3, color: Color) -> void:
	_v.append(p)
	_c.append(color)


# Four corners, clockwise seen from the front.
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, z := 0.0) -> void:
	var up := Vector3(0, 0, z)
	for p: Vector3 in [a, b, c, a, c, d]:
		_corner(p + up, color)


# A box with its own light: brighter above, darker below, as if the lamps were on the ceiling.
func _box(at: Vector3, size: Vector3, color: Color) -> void:
	var h := size / 2.0
	for n: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK]:
		var u := Vector3.UP if absf(n.y) < 0.5 else Vector3.FORWARD * n.y
		var r := u.cross(n)
		var shade := color * (0.75 + 0.35 * n.y + 0.2 * n.z)
		shade.a = 1.0
		_quad(at + (n - r - u) * h, at + (n - r + u) * h, at + (n + r + u) * h, at + (n + r - u) * h, shade)


func _mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _v
	arrays[Mesh.ARRAY_COLOR] = _c
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var plain := StandardMaterial3D.new()
	plain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	plain.vertex_color_use_as_albedo = true
	plain.vertex_color_is_srgb = true
	mesh.surface_set_material(0, plain)
	_v = PackedVector3Array()
	_c = PackedColorArray()
	return mesh


func _piece(parent: Node3D) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = _mesh()
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece


# What does not turn: the board on the wall, its title, the pointer and the bulbs.
func _board() -> void:
	_box(Vector3(0, 0.12, 0.02), Vector3(2.3, 2.62, 0.05), WOOD)
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 1.14, 0.12, 0.035), Vector3(0.05, 2.62, 0.08), GOLD.darkened(0.3))
		_box(Vector3(0, 0.12 + side * 1.3, 0.035), Vector3(2.33, 0.05, 0.08), GOLD.darkened(0.3))
	for k in 48:  # a darker round behind the wheel
		var a := k * TAU / 48.0
		var b := (k + 1) * TAU / 48.0
		for p: Vector3 in [Vector3.ZERO, Vector3(sin(a), cos(a), 0) * 1.04, Vector3(sin(b), cos(b), 0) * 1.04]:
			_corner(p + Vector3(0, 0, 0.05), WOOD.darkened(0.55))
	_piece(self)
	for odd in 2:
		for k in range(odd, 28, 2):
			var a := k * TAU / 28.0
			_box(Vector3(sin(a), cos(a), 0) * 1.04 + Vector3(0, 0, 0.06), Vector3(0.045, 0.045, 0.03), Color(1.35, 1.15, 0.7))
		_bulbs.append(_piece(self))
	var title := Label3D.new()
	title.text = "ROULETTE"
	title.font = Style.bold()
	title.font_size = 96
	title.pixel_size = 0.0021
	title.modulate = Color(1.0, 0.82, 0.35)
	title.outline_size = 20
	title.outline_modulate = Color(0.25, 0.02, 0.04)
	title.position = Vector3(0, 1.225, 0.075)
	add_child(title)
	_corner(Vector3(-0.055, 0.1, 0), GOLD)
	_corner(Vector3(0.055, 0.1, 0), GOLD)
	_corner(Vector3(0, -0.1, 0), GOLD.lightened(0.4))
	_pointer.position = Vector3(0, RADIUS + 0.05, 0.16)
	add_child(_pointer)
	_piece(_pointer)


# The ring, its pegs and the hub, which turn.
func _rim() -> void:
	var steps := 72
	for k in steps:
		var a := k * TAU / steps
		var b := (k + 1) * TAU / steps
		var from := Vector3(sin(a), cos(a), 0)
		var to := Vector3(sin(b), cos(b), 0)
		var light := GOLD * (0.72 + 0.4 * absf(sin(a * 2.0 + 0.6)))
		light.a = 1.0
		_quad(from * (RADIUS - 0.012), from * (RADIUS + 0.055), to * (RADIUS + 0.055), to * (RADIUS - 0.012), light, 0.02)
		for p: Vector3 in [Vector3(0, 0, 0.05), from * HUB + Vector3(0, 0, 0.022), to * HUB + Vector3(0, 0, 0.022)]:
			_corner(p, light)
	for i in Model.WHEEL.size():
		var a := (i + 0.5) * TAU / Model.WHEEL.size()
		_box(Vector3(sin(a), cos(a), 0) * (RADIUS + 0.022) + Vector3(0, 0, 0.045), Vector3(0.03, 0.03, 0.05), Color(1, 0.93, 0.75))
	_piece(_disc)
