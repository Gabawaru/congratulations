extends RefCounted
# A town on its way to the baked scene: nothing but quads, each with its picture (a layer of the town's
# array of pictures), its colour, the way it takes light and how finely its light is computed.
# make_town.gd draws with it, town_bake.gd turns it into meshes. Metres; y up.

enum {OUT, IN, SELF, NEON}  # lit by the lamps at night only; by lamps that are always on; shines always; shines at night
enum {SOLID, CUT, GLASS}  # opaque; cut out by its alpha (leaves, wire fences); see-through
enum {NONE, GROUND, WALL}  # what stops nobody; what one walks and drives on; what stops a car

const PLAIN := 0.5  # texels of light per metre for walls high up and roofs
const FINE := 4.0  # and near the ground
const ROOM := 8.0  # inside

var layers: PackedStringArray
var pos := PackedVector3Array()  # four per quad: bottom left, bottom right, top right, top left
var nor := PackedVector3Array()  # four per quad
var uvs := PackedVector2Array()  # four per quad
var tint := PackedColorArray()  # one per quad, as all that follows; alpha holds the layer and the mode
var kind := PackedByteArray()
var body := PackedByteArray()
var dens := PackedFloat32Array()  # 0: one light for the whole quad
var place := PackedInt32Array()
var places := PackedStringArray()  # names of the pieces of town: "3_4", or a room's name
var lamps: Array[Dictionary] = []
var blocks: Array[AABB] = []  # what stops people but shows nothing

# The pen: what the next quads are like.
var mode := OUT
var solid := WALL
var fine := FINE
var stuff := SOLID
var room := ""  # the room being furnished: its quads are kept together

var _layer := {}
var _place := {}


func _init(names: PackedStringArray) -> void:
	layers = names
	assert(names.size() <= 64)
	for i in names.size():
		_layer[names[i]] = i


# A quad seen from the side where `right` goes to the right and `up` goes up.
func quad(o: Vector3, right: Vector3, up: Vector3, layer: String, uv0 := Vector2(0, 1), uv1 := Vector2(1, 0), color := Color.WHITE) -> void:
	var n := right.cross(up).normalized()
	face([o, o + right, o + right + up, o + up], [n, n, n, n], [uv0, Vector2(uv1.x, uv0.y), uv1, Vector2(uv0.x, uv1.y)], layer, color)


func face(p: Array, n: Array, t: Array, layer: String, color := Color.WHITE) -> void:
	assert(_layer.has(layer), "make_town: no picture called %s" % layer)
	# Its corners go round counterclockwise as seen from where its normals point: that side is the one that gets light.
	if (p[2] - p[0]).cross(p[3] - p[1]).dot(n[0] + n[1] + n[2] + n[3]) < 0.0:
		p = [p[1], p[0], p[3], p[2]]
		n = [n[1], n[0], n[3], n[2]]
		t = [t[1], t[0], t[3], t[2]]
	for k in 4:
		pos.append(p[k])
		nor.append(n[k])
		uvs.append(t[k])
	color.a8 = int(_layer[layer]) + mode * 64
	tint.append(color)
	kind.append(stuff)
	body.append(solid)
	dens.append(fine)
	var middle: Vector3 = (p[0] + p[1] + p[2] + p[3]) / 4.0
	var name := room if room != "" else "%d_%d" % [floori(middle.x / 28.0), floori(middle.z / 28.0)]
	if not _place.has(name):
		_place[name] = places.size()
		places.append(name)
	place.append(_place[name])


# A box in the frame of `xf`. Pictures repeat every `metres` (0: one picture per face).
func box(xf: Transform3D, centre: Vector3, dims: Vector3, layer: String, color := Color.WHITE, metres := 2.0, faces := "xXYzZ") -> void:
	var h := dims / 2.0
	var was := [fine, solid]
	if maxf(dims.x, maxf(dims.y, dims.z)) < 1.6 or minf(maxf(dims.x, dims.z), dims.y) < 0.3 and minf(dims.x, dims.z) < 0.3:
		fine = 0.0
	if solid == WALL and maxf(dims.x, maxf(dims.y, dims.z)) < 0.35:
		solid = NONE
	for f in faces:
		var right := Vector3.ZERO
		var up := Vector3.UP
		var out := Vector3.ZERO
		match f:
			"Z": right = Vector3.RIGHT; out = Vector3.BACK
			"z": right = Vector3.LEFT; out = Vector3.FORWARD
			"X": right = Vector3.FORWARD; out = Vector3.RIGHT
			"x": right = Vector3.BACK; out = Vector3.LEFT
			"Y": right = Vector3.RIGHT; up = Vector3.FORWARD; out = Vector3.UP
			"y": right = Vector3.RIGHT; up = Vector3.BACK; out = Vector3.DOWN
		var w := absf(right.dot(dims))
		var t := absf(up.dot(dims))
		var o := centre + out * absf(out.dot(h)) - right * w / 2.0 - up * t / 2.0
		var uv := Vector2.ONE if metres <= 0.0 else Vector2(w, t) / metres
		quad(xf * o, xf.basis * right * w, xf.basis * up * t, layer, Vector2(0, uv.y), Vector2(uv.x, 0), color)
	fine = was[0]
	solid = was[1]


# A tube along the y of `xf`, one light per side and ring.
func tube(xf: Transform3D, height: float, r0: float, r1: float, sides: int, layer: String, color := Color.WHITE, rings := 1, cap := true, metres := 1.0) -> void:
	var was := fine
	fine = 0.0
	for j in rings:
		var a := float(j) / rings
		var b := float(j + 1) / rings
		var ra := lerpf(r0, r1, a)
		var rb := lerpf(r0, r1, b)
		for i in sides:
			var d0 := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / sides)
			var d1 := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / sides)
			var n0 := (xf.basis * d0).normalized()
			var n1 := (xf.basis * d1).normalized()
			var u := TAU * maxf(r0, r1) / metres
			face([xf * (d0 * ra + Vector3.UP * a * height), xf * (d1 * ra + Vector3.UP * a * height), xf * (d1 * rb + Vector3.UP * b * height), xf * (d0 * rb + Vector3.UP * b * height)],
				[n0, n1, n1, n0], [Vector2(u * i / sides, a * height / metres), Vector2(u * (i + 1) / sides, a * height / metres), Vector2(u * (i + 1) / sides, b * height / metres), Vector2(u * i / sides, b * height / metres)], layer, color)
	if cap and r1 > 0.02:
		disc(xf * Transform3D(Basis(), Vector3.UP * height), r1, sides, layer, color, metres)
	fine = was


# A disc facing the y of `xf`: quads fanned in pairs of slices.
func disc(xf: Transform3D, r: float, sides: int, layer: String, color := Color.WHITE, metres := 1.0) -> void:
	var up := (xf.basis * Vector3.UP).normalized()
	var at := func(i: int) -> Vector3: return Vector3.RIGHT.rotated(Vector3.UP, TAU * i / sides) * r
	for i in range(0, sides, 2):
		var p := [Vector3.ZERO, at.call(i), at.call(i + 1), at.call(mini(i + 2, sides))]
		face(p.map(func(q: Vector3) -> Vector3: return xf * q), [up, up, up, up], p.map(func(q: Vector3) -> Vector2: return Vector2(q.x, q.z) / metres), layer, color)


func ball(xf: Transform3D, r: float, layer: String, color := Color.WHITE, sides := 8, rings := 5, low := -1.0) -> void:
	var was := fine
	fine = 0.0
	for j in rings:
		var a := asin(low) + (PI / 2.0 - asin(low)) * j / rings
		var b := asin(low) + (PI / 2.0 - asin(low)) * (j + 1) / rings
		for i in sides:
			var pts := []
			var ns := []
			var ts := []
			for q: Array in [[i, a], [i + 1, a], [i + 1, b], [i, b]]:
				var d := Vector3(cos(q[1]), sin(q[1]), 0).rotated(Vector3.UP, TAU * q[0] / sides)
				pts.append(xf * (d * r))
				ns.append((xf.basis * d).normalized())
				ts.append(Vector2(float(q[0]) / sides, q[1] / PI) * 2.0)
			face(pts, ns, ts, layer, color)
	fine = was


# A bar of square section from a to b.
func bar(a: Vector3, b: Vector3, thick: float, layer: String, color := Color.WHITE, ends := false) -> void:
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
	var xf := Transform3D(Basis(side, dir, side.cross(dir)), (a + b) / 2.0)
	box(xf, Vector3.ZERO, Vector3(thick, a.distance_to(b), thick), layer, color, 1.0, "xXzZyY" if ends else "xXzZ")


# What shines light for the bake: a rectangle facing `to`, or a ball (dims.y = 0).
func lamp(at: Vector3, dims: Vector2, color: Color, power: float, to := Vector3.DOWN) -> void:
	lamps.append({"at": at, "size": dims, "color": color, "power": power, "to": to.normalized()})


func block(xf: Transform3D, centre: Vector3, dims: Vector3) -> void:
	blocks.append(xf * AABB(centre - dims / 2.0, dims))


static func put(p: Vector3, degrees := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(degrees)), p)
