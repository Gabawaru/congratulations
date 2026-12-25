extends RefCounted
# Baie-Néon, the town of the story mode, invented for it: an island of 24 x 17 tiles of 14 m with a
# ring road, a beach to the south and a dozen blocks. Drawn with quads (town_faces.gd), lit and
# saved by town_bake.gd. x goes east, z goes south (towards the beach), y up; metres.
# Rooms one can walk into are part of the town: the pizzeria, the café, the casino, the arcade hall,
# the garage, the flat and the airport.

const Faces := preload("res://addons/nuit_bake/town_faces.gd")
const Geo := preload("res://addons/nuit_bake/geo.gd")
const Kit := preload("res://addons/nuit_bake/make_levels.gd")
const More := preload("res://addons/nuit_bake/make_town_more.gd")

const T := 14.0  # a tile
const SIDE := 2.5  # the pavement along a road
const KERB := 0.14
const FLOOR := 0.17  # inside the buildings
const SEA := -0.8
const STOREY := 3.2
# "=" road, "~" sea, "q" promenade, "s" beach; the letters are blocks.
const MAP: PackedStringArray = [
	"~~~~~~~~~~~~~~~~~~~~~~~~",
	"~======================~",
	"~=aaaaaaaaaa=nnnn=bbbb=~",
	"~=aaaaaaaaaa=nnnn=bbbb=~",
	"~=aaaaaaaaaa=nnnn=bbbb=~",
	"~======================~",
	"~=fffff=gggg=uuuu=iiii=~",
	"~=fffff=gggg=uuuu=iiii=~",
	"~=fffff=gggg=uuuu=iiii=~",
	"~======================~",
	"~=ccccc=kkkk=pppp=hhhh=~",
	"~=ccccc=kkkk=pppp=hhhh=~",
	"~======================~",
	"~qqqqqqqqqqqqqqqqqqqqqq~",
	"~ssssssssssssssssssssss~",
	"~ssssssssssssssssssssss~",
	"~~~~~~~~~~~~~~~~~~~~~~~~",
]
const PICTURES: PackedStringArray = ["blanc", "tube", "route", "carrefour", "trottoir", "sable", "herbe", "planches", "terrazzo", "damier", "parquet", "toit",
	"f_deco", "f_balcon", "f_hotel", "f_bureau", "f_brique", "f_mur", "f_tole", "f_fac", "boutiques0", "boutiques1", "boutiques2", "boutiques3", "boutiques4",
	"boutiques5", "boutiques6", "boutiques7", "panneaux0", "panneaux1", "panneaux2", "panneaux3", "panneaux4", "panneaux5", "affiches0", "affiches1", "papier",
	"lambris", "atelier", "tapis", "ecrans", "jeux_ecrans", "bois", "metal", "carton", "etagere", "carrosserie", "voiture", "camionnette",
	"panneaux6", "panneaux7", "affiches2", "briques"]
# The pictures that come from the arcade's levels (assets/textures), and what they are called here.
const BORROWED := {"jeux_ecrans": "ecrans", "bois": "bois", "metal": "metal", "carton": "carton", "etagere": "etagere", "carrosserie": "carrosserie",
	"voiture": "voiture", "camionnette": "camionnette"}
enum Board {PIZZERIA, UNDERGROUND, CAFE, GARAGE, CASINO, ARCADE, NEWS, AIRPORT, FACULTY, BRIGADE, NEOTRONIQUE, FLAT, PARASOLS, ICE, ARTISTS, BEACH,
	HOTEL, FLAMBOYANT, MOTEL, CINEMA, SUPER, STATION, BRIDGE, POUND, DEALER, CLINIC, FIRE, POST, GYM, DEPOT, LIFT, TOWN_HALL}

# No palm here: it would hide a sign or stand in a gate.
const CLEAR: Array[Rect2] = [Rect2(180.0, 166.0, 23.0, 17.4), Rect2(42.5, 120.0, 9.0, 5.0), Rect2(246.0, 31.0, 8.0, 13.0), Rect2(263.0, 124.0, 10.0, 18.0)]

const WARM := Color(1.0, 0.72, 0.42)
const PINK := Color(1.0, 0.25, 0.66)
const CYAN := Color(0.2, 0.9, 1.0)
const GOLD := Color(1.0, 0.75, 0.25)
const MINT := Color(0.3, 1.0, 0.7)
const VIOLET := Color(0.62, 0.36, 1.0)
const RED := Color(1.0, 0.2, 0.2)

var g: Faces
var kit: Kit
var more: More
var rng := RandomNumberGenerator.new()
var spots := {}  # name -> [Vector3, yaw in degrees]
var parked: Array = []  # [Vector3, degrees, model, colour]
var cones: Array = []  # what cars knock over: [Vector3, model]
var footprints: Array[Rect2] = []  # where the ground is hidden by a building, or open on a stairway
var roofs: Array = []  # [Rect2, height, colour]: for the map
var signs: Array = []  # [name, Vector3]
var rooms := {}  # name -> [Rect2 (x, z), height, floor]: where the lamps are always on
var homes: Array = []  # in front of the houses, one per side seen from a street: [Vector3, degrees, floors]


func _init() -> void:
	g = Faces.new(PICTURES)
	kit = Kit.new(Geo.new())
	rng.seed = 1987
	kit.rng.seed = 1987
	more = More.new(self)


func make() -> void:
	_block_c()
	_block_k()
	_block_p()
	_block_h()
	_block_f()
	_block_g()
	_block_u()
	_block_i()
	_block_a()
	_block_n()
	_block_b()
	_beach()
	_streets()
	_grounds()
	_quays()
	_offices()
	more.far_away()


static func tile(c: int, r: int) -> String:
	return MAP[r][c] if r >= 0 and r < MAP.size() and c >= 0 and c < MAP[0].length() else "~"


static func block_rect(letter: String) -> Rect2:
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for r in MAP.size():
		for c in MAP[r].length():
			if MAP[r][c] == letter:
				low = low.min(Vector2(c, r) * T)
				high = high.max(Vector2(c + 1, r + 1) * T)
	return Rect2(low, high - low)


func spot(name: String, p: Vector3, yaw := 0.0) -> void:
	spots[name] = [p, yaw]


# --- flat things ---

# The ground of a rectangle (x, z), but where there is a hole.
func ground(r: Rect2, y: float, layer: String, metres: float, holes: Array[Rect2] = [], color := Color.WHITE, piece := T) -> void:
	var xs := [r.position.x, r.end.x]
	var zs := [r.position.y, r.end.y]
	var x := ceilf(r.position.x / piece) * piece
	while x < r.end.x:
		xs.append(x)
		x += piece
	var z := ceilf(r.position.y / piece) * piece
	while z < r.end.y:
		zs.append(z)
		z += piece
	var near: Array[Rect2] = []
	for h in holes:
		if h.intersects(r):
			near.append(h)
			xs.append_array([clampf(h.position.x, r.position.x, r.end.x), clampf(h.end.x, r.position.x, r.end.x)])
			zs.append_array([clampf(h.position.y, r.position.y, r.end.y), clampf(h.end.y, r.position.y, r.end.y)])
	xs = _cuts(xs)
	zs = _cuts(zs)
	var was := g.solid
	if g.solid != Faces.NONE:
		g.solid = Faces.GROUND
	for j in zs.size() - 1:
		var from := -1.0
		for i in xs.size() - 1:
			var middle := Vector2(xs[i] + xs[i + 1], zs[j] + zs[j + 1]) / 2.0
			var hidden := near.any(func(h: Rect2) -> bool: return h.has_point(middle))
			if not hidden and from < 0.0:
				from = xs[i]
			var last := i == xs.size() - 2
			var edge: float = xs[i + 1]
			if from >= 0.0 and (hidden or last or fmod(edge, piece) < 0.01):
				var end: float = xs[i] if hidden else edge
				if end > from + 0.01:
					g.quad(Vector3(from, y, zs[j + 1]), Vector3(end - from, 0, 0), Vector3(0, 0, zs[j] - zs[j + 1]), layer, Vector2(from, zs[j + 1]) / metres, Vector2(end, zs[j]) / metres, color)
				from = -1.0
	g.solid = was


static func _cuts(values: Array) -> Array:
	values.sort()
	var out := []
	for v: float in values:
		if out.is_empty() or v - out[-1] > 0.02:
			out.append(v)
	return out


# A wall across z (axis 2: it goes along x) or across x (axis 0: along z), at `line`, facing +1 or -1, from
# s0 to s1 and y0 to y1, but where there is a hole [s0, s1, y0, y1]. metres: of a picture, across and up.
func wall(axis: int, line: float, facing: int, s0: float, s1: float, y0: float, y1: float, layer: String, color := Color.WHITE, metres := Vector2(4, 4), holes: Array = [], shift := Vector2.ZERO) -> void:
	var cuts := [s0, s1]
	for h: Array in holes:
		cuts.append_array([clampf(h[0], s0, s1), clampf(h[1], s0, s1)])
	cuts = _cuts(cuts)
	for i in cuts.size() - 1:
		var a: float = cuts[i]
		var b: float = cuts[i + 1]
		var free := [[y0, y1]]
		for h: Array in holes:
			if h[0] < (a + b) / 2.0 and h[1] > (a + b) / 2.0:
				var left := []
				for f: Array in free:
					if h[2] > f[0] + 0.01:
						left.append([f[0], minf(h[2], f[1])])
					if h[3] < f[1] - 0.01:
						left.append([maxf(h[3], f[0]), f[1]])
				free = left
		for f: Array in free:
			_plane(axis, line, facing, a, b, f[0], f[1], layer, color, metres, y1, shift)


func _plane(axis: int, line: float, facing: int, a: float, b: float, y0: float, y1: float, layer: String, color: Color, metres: Vector2, top: float, shift := Vector2.ZERO) -> void:
	var ahead := facing if axis == 2 else -facing  # which way "right" goes along the wall
	var from := a if ahead > 0 else b
	var o := Vector3(from, y0, line) if axis == 2 else Vector3(line, y0, from)
	var right := (Vector3.RIGHT if axis == 2 else Vector3.BACK) * (b - a) * ahead
	var u0 := from * ahead / metres.x
	g.quad(o, right, Vector3(0, y1 - y0, 0), layer, Vector2(u0, (top - y0) / metres.y) + shift, Vector2(u0 + (b - a) / metres.x, (top - y1) / metres.y) + shift, color)


# --- buildings ---

# r: its footprint (x, z). floors: with the ground floor. what:
#   low: height of the ground floor; streets: sides seen from a street; shops: {"S": [numbers]};
#   neon: colour of its trims; round: rounded corners; holes: {"S": [[from, to, y0, y1]]} in the ground
#   floor (world x or z, metres above the floor); plain: a ground floor without windows
func building(r: Rect2, floors: int, style: String, color: Color, what := {}) -> void:
	footprints.append(r)
	var low: float = what.get("low", 3.9)
	var top := low + (floors - 1) * STOREY + 0.5
	roofs.append([r, top, color])
	var streets: String = what.get("streets", "S")
	var neon: Variant = what.get("neon")
	var seed_ := Vector2(rng.randi_range(0, 30), rng.randi_range(0, 30))
	var holes: Dictionary = what.get("holes", {})
	var shops: Dictionary = what.get("shops", {})
	for side: String in ["S", "E", "N", "W"]:
		var axis := 2 if side in ["S", "N"] else 0
		var facing := 1 if side in ["S", "E"] else -1
		var line: float = {"S": r.end.y, "N": r.position.y, "E": r.end.x, "W": r.position.x}[side]
		var s0 := r.position.x if axis == 2 else r.position.y
		var s1 := r.end.x if axis == 2 else r.end.y
		var street := side in streets
		var bays := maxi(1, roundi((s1 - s0) / 3.5))
		var across := (s1 - s0) / bays * 2.0  # metres of one picture (two bays)
		var look := style if street or floors > 5 else "f_mur"
		var shift := seed_ + Vector2(-s0 / across if (facing if axis == 2 else -facing) > 0 else s1 / across, 0)
		seed_ += Vector2(7, 3)
		if floors > 1:
			g.fine = 2.0 if street and floors < 6 else 1.0
			wall(axis, line, facing, s0, s1, low, top - 0.5, look, color if look != "f_mur" else color.lerp(Color.WHITE, 0.2), Vector2(across, STOREY * 2.0), [], shift)
		# the ground floor
		g.fine = Faces.FINE
		var here: Array = []
		for h: Array in holes.get(side, []):
			here.append([h[0], h[1], h[2] + FLOOR, h[3] + FLOOR])
		if shops.has(side):
			_shop_row(axis, line, facing, s0, s1, low, shops[side], color, neon)
		elif holes.has(side) or what.get("plain", false) or not street:
			wall(axis, line, facing, s0, s1, 0.0, low, "blanc" if street else "f_mur", color if street else color.lerp(Color.WHITE, 0.2), Vector2(4, 4), here)
		else:
			wall(axis, line, facing, s0, s1, 0.0, low, look, color, Vector2(across, STOREY * 2.0), [], shift + Vector2(0, 5.0))
		g.fine = 1.0
		wall(axis, line, facing, s0, s1, top - 0.5, top, "blanc", color.lerp(Color.WHITE, 0.45), Vector2(4, 4))
		if street:
			var door := (s0 + s1) / 2.0 + rng.randf_range(-0.2, 0.2) * (s1 - s0)
			homes.append([Vector3(door, KERB, line + facing * 1.3) if axis == 2 else Vector3(line + facing * 1.3, KERB, door), (0.0 if facing > 0 else 180.0) if axis == 2 else (90.0 if facing > 0 else -90.0), floors])
			var round_corners := Vector2(1.0 if ("W" if axis == 2 else "N") in streets else 0.0, 1.0 if ("E" if axis == 2 else "S") in streets else 0.0)
			_trims(axis, line, facing, s0, s1, low, top, floors, style, color, neon, round_corners)
	# the roof and its cornice
	var outer := r.grow(0.12)
	var was := g.solid
	g.solid = Faces.NONE
	g.fine = Faces.PLAIN
	ground(r, top, "toit", 7.0, [], Color(0.9, 0.88, 0.86), 28.0)
	for e: Array in [[Vector3(r.get_center().x, top, outer.end.y - 0.15), Vector3(outer.size.x, 0.24, 0.3)], [Vector3(r.get_center().x, top, outer.position.y + 0.15), Vector3(outer.size.x, 0.24, 0.3)],
			[Vector3(outer.end.x - 0.15, top, r.get_center().y), Vector3(0.3, 0.24, outer.size.y - 0.6)], [Vector3(outer.position.x + 0.15, top, r.get_center().y), Vector3(0.3, 0.24, outer.size.y - 0.6)]]:
		g.box(Transform3D(), e[0], e[1], "blanc", color.lerp(Color.WHITE, 0.6), 4.0, "xXYyzZ")
	_roof_things(r, top)
	g.solid = was
	g.fine = Faces.FINE


# Ledges, neon tubes: what makes a flat facade an art deco one. ends: 1 where the side round that corner has them too.
func _trims(axis: int, line: float, facing: int, s0: float, s1: float, low: float, top: float, floors: int, style: String, color: Color, neon: Variant, ends := Vector2.ZERO) -> void:
	var was := g.solid
	g.solid = Faces.NONE
	var middle := (s0 + s1) / 2.0
	var place := func(y: float, out: float) -> Vector3:
		return Vector3(middle, y, line + facing * out) if axis == 2 else Vector3(line + facing * out, y, middle)
	var dims := func(high: float, deep: float, short := 0.0) -> Vector3:
		return Vector3(s1 - s0 - short, high, deep) if axis == 2 else Vector3(deep, high, s1 - s0 - short)
	# A band `deep` metres thick, its back `near` metres from the wall. Where it goes on round a corner, the one of the
	# south or north side runs past it and the other stops against it.
	var band := func(y: float, near: float, deep: float, high: float, layer: String, tint: Color) -> void:
		var past := near + deep if axis == 2 else near
		var a := s0 - ends.x * past
		var b := s1 + ends.y * past
		var out := line + facing * (near + deep / 2.0)
		g.box(Transform3D(), Vector3((a + b) / 2.0, y, out) if axis == 2 else Vector3(out, y, (a + b) / 2.0), Vector3(b - a, high, deep) if axis == 2 else Vector3(deep, high, b - a), layer, tint, 4.0, "xXYyzZ")
	g.fine = 1.0
	if style in ["f_deco", "f_hotel", "f_balcon"]:
		for k in floors - 1:
			var y := top - 0.5 - k * STOREY
			if style == "f_balcon":
				g.box(Transform3D(), place.call(y - STOREY + 0.09, 0.4), dims.call(0.18, 0.8, 0.5), "blanc", color.lerp(Color.WHITE, 0.55), 4.0, "xXYyzZ")
			else:
				g.box(Transform3D(), place.call(y - 0.3, 0.2), dims.call(0.1, 0.4, 0.3), "blanc", color.lerp(Color.WHITE, 0.5), 4.0, "xXYyzZ")
	if floors > 1:
		band.call(low, 0.0, 0.28, 0.22, "blanc", color.lerp(Color.WHITE, 0.6))
	if neon != null:
		var was_mode := g.mode
		g.mode = Faces.NEON
		g.fine = 0.0
		band.call(top + 0.02, 0.12, 0.07, 0.09, "tube", neon)
		if floors > 1:
			band.call(low + 0.02, 0.28, 0.07, 0.08, "tube", neon)
		g.mode = was_mode
		var out := Vector3(0, 0, facing) if axis == 2 else Vector3(facing, 0, 0)
		var n := ceili((s1 - s0) / 9.0)
		for k in n:
			var s := lerpf(s0, s1, (k + 0.5) / n)
			var at := Vector3(s, low + 0.1, line) if axis == 2 else Vector3(line, low + 0.1, s)
			g.lamp(at + out * 0.5, Vector2((s1 - s0) / n * 0.8, 0.1) if axis == 2 else Vector2(0.1, (s1 - s0) / n * 0.8), neon, 26.0, Vector3.DOWN)
			if floors > 1:
				at.y = top
				g.lamp(at + out * 0.5, Vector2((s1 - s0) / n * 0.8, 0.1) if axis == 2 else Vector2(0.1, (s1 - s0) / n * 0.8), neon, 22.0, Vector3.DOWN)
	g.solid = was


func _shop_row(axis: int, line: float, facing: int, s0: float, s1: float, low: float, ids: Array, color: Color, neon: Variant) -> void:
	var n: int = ids.size()
	var gap := (s1 - s0 - n * 7.0) / (n + 1)
	var ahead := facing if axis == 2 else -facing
	var holes := []
	var high := 3.5
	for k in n:
		var a := s0 + gap * (k + 1) + 7.0 * k
		holes.append([a, a + 7.0, 0.0, high])
		var id: int = ids[k if ahead > 0 else n - 1 - k]
		var v0 := (id % 2) * 0.5
		var was := g.mode
		g.mode = Faces.NEON
		var from := a if ahead > 0 else a + 7.0
		var o := Vector3(from, 0.0, line) if axis == 2 else Vector3(line, 0.0, from)
		var right := (Vector3.RIGHT if axis == 2 else Vector3.BACK) * 7.0 * ahead
		g.quad(o, right, Vector3(0, high, 0), "boutiques%d" % (id / 2), Vector2(0, v0 + 0.5), Vector2(1, v0))
		g.mode = was
		var out := Vector3(0, 0, facing) if axis == 2 else Vector3(facing, 0, 0)
		var name := "boutique%d" % id
		while spots.has(name):
			name += "b"
		spot(name, o + right * (0.145 if id % 2 == 0 else 0.855) + out * 1.6 + Vector3.UP * KERB, (0.0 if facing > 0 else 180.0) if axis == 2 else (90.0 if facing > 0 else -90.0))
		var middle := o + right / 2.0 + out * 0.35 + Vector3.UP * 1.9
		g.lamp(middle, Vector2(4.4, 1.6), Color(1.0, 0.86, 0.62), 34.0, out + Vector3.DOWN * 0.35)
		# an awning that comes out
		if id % 3 != 1:
			var solid_was := g.solid
			g.solid = Faces.NONE
			var tilt := Transform3D(Basis(right.normalized(), out.normalized().rotated(right.normalized(), 0.42), right.normalized().cross(out.normalized().rotated(right.normalized(), 0.42))), o + right / 2.0 + Vector3.UP * 2.75)
			for s in 14:
				g.box(tilt, Vector3(-3.25 + s * 0.5, 0.6, 0), Vector3(0.5, 1.2, 0.04), "blanc", [Color(0.95, 0.93, 0.88), color.lerp(Color(0.8, 0.2, 0.25), 0.55)][s % 2], 2.0, "zZY")
			g.solid = solid_was
	wall(axis, line, facing, s0, s1, 0.0, low, "blanc", color.lerp(Color.WHITE, 0.25), Vector2(4, 4), holes)


func _roof_things(r: Rect2, top: float) -> void:
	var c := r.get_center()
	for k in rng.randi_range(1, 3):
		var p := Vector3(rng.randf_range(r.position.x + 2, r.end.x - 2), top, rng.randf_range(r.position.y + 2, r.end.y - 2))
		var high := 1.0 - 0.08 * k
		g.box(g.put(p, rng.randi_range(0, 3) * 90.0), Vector3(0, high / 2.0, 0), Vector3(1.6, high, 1.1), "metal", Color(0.9, 0.9, 0.92), 1.5)
	if r.get_area() > 260.0 and rng.randf() < 0.6:  # a water tank
		var xf := g.put(Vector3(c.x + rng.randf_range(-3, 3), top, c.y + rng.randf_range(-3, 3)))
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			g.box(xf, Vector3(q.x * 0.9, 0.7, q.y * 0.9), Vector3(0.12, 1.4, 0.12), "metal", Color(0.5, 0.5, 0.52))
		g.tube(xf * Transform3D(Basis(), Vector3(0, 1.4, 0)), 2.06, 1.25, 1.25, 10, "bois", Color(0.85, 0.75, 0.68), 1, false)
		g.tube(xf * Transform3D(Basis(), Vector3(0, 3.4, 0)), 0.7, 1.35, 0.05, 10, "metal", Color(0.6, 0.6, 0.62))


# A sign: one of the boards of the sheets, `wide` metres wide, its back to a wall (or on both sides).
func board(which: int, xf: Transform3D, wide: float, glow: Color, two := false) -> void:
	var high := wide / 4.0
	var was := [g.mode, g.solid, g.fine]
	g.solid = Faces.NONE
	g.fine = 0.0
	g.box(xf, Vector3(0, 0, 0.06), Vector3(wide + 0.16, high + 0.16, 0.12), "blanc", Color(0.22, 0.22, 0.26), 2.0, "xXyYzZ")
	g.mode = Faces.SELF if was[0] == Faces.IN else Faces.NEON
	var v := (which % 4) * 0.25
	for turned: float in [0.0, 180.0] if two else [0.0]:
		var f := xf * Transform3D(Basis(Vector3.UP, deg_to_rad(turned)), Vector3(0, 0, 0.13 if turned == 0.0 else -0.01))
		g.quad(f * Vector3(-wide / 2.0, -high / 2.0, 0), f.basis.x * wide, f.basis.y * high, "panneaux%d" % (which / 4), Vector2(0, v + 0.25), Vector2(1, v))
		g.lamp(f * Vector3(0, -high / 2.0, 0.5), Vector2(wide * 0.8, 0.4), glow, 10.0 + wide * 5.0, f.basis.z + Vector3.DOWN)
	g.mode = was[0]
	g.solid = was[1]
	g.fine = was[2]


func poster(which: int, xf: Transform3D, wide := 1.4) -> void:
	var low := Vector2(which % 4 % 2, which % 4 / 2) * 0.5
	g.quad(xf * Vector3(-wide / 2.0, -wide / 2.0, 0.005), xf.basis.x * wide, xf.basis.y * wide, "affiches%d" % (which / 4), Vector2(low.x, low.y + 0.5), Vector2(low.x + 0.5, low.y))


# --- rooms ---

# The inside of a building with holes: r is its footprint, `deep` the thickness of its walls. The same
# holes as in building(). sheet: {floor, wall, ceiling: pictures; *_c: colours; *_m: metres}
func room(name: String, r: Rect2, high: float, holes: Dictionary, sheet: Dictionary, deep := 0.3) -> void:
	g.room = name
	g.mode = Faces.IN
	g.fine = Faces.ROOM
	var i := r.grow(-deep)
	var y0: float = FLOOR + sheet.get("base", 0.0)
	rooms[name] = [i, high, y0]
	var was := g.solid
	ground(i, y0, sheet.floor, sheet.get("floor_m", 4.0), [], sheet.get("floor_c", Color.WHITE), 7.0)
	g.solid = Faces.NONE
	g.quad(Vector3(i.position.x, y0 + high, i.position.y), Vector3(i.size.x, 0, 0), Vector3(0, 0, i.size.y), sheet.get("ceiling", "blanc"), Vector2.ZERO, i.size / 4.0, sheet.get("ceiling_c", Color(0.95, 0.94, 0.92)))
	g.solid = Faces.WALL
	for side: String in ["S", "E", "N", "W"]:
		var axis := 2 if side in ["S", "N"] else 0
		var facing := -1 if side in ["S", "E"] else 1
		var line: float = {"S": i.end.y, "N": i.position.y, "E": i.end.x, "W": i.position.x}[side]
		var outer: float = {"S": r.end.y, "N": r.position.y, "E": r.end.x, "W": r.position.x}[side]
		var here := []
		for h: Array in holes.get(side, []):
			here.append([h[0], h[1], h[2] + y0, h[3] + y0])
		wall(axis, line, facing, i.position.x if axis == 2 else i.position.y, i.end.x if axis == 2 else i.end.y, y0, y0 + high, sheet.wall, sheet.get("wall_c", Color.WHITE), Vector2(sheet.get("wall_m", 4.0), high), here)
		for h: Array in here:  # the thickness of the wall in the opening, and glass in the windows
			_jamb(axis, line, outer, h, sheet.get("frame", Color(0.93, 0.92, 0.9)))
			if h[2] > y0 + 0.2 or h.size() > 4:
				_pane(axis, (line + outer) / 2.0, h)
	g.solid = was


func _jamb(axis: int, line: float, outer: float, h: Array, color: Color, sill := true) -> void:
	var a := minf(line, outer)
	var b := maxf(line, outer)
	var fine := g.fine
	g.fine = 0.0
	var at := func(s: float, y: float, d: float) -> Vector3: return Vector3(s, y, d) if axis == 2 else Vector3(d, y, s)
	var frame := func(o: Vector3, right: Vector3, up: Vector3, want: Vector3) -> void:
		if right.cross(up).dot(want) < 0.0:
			o += right
			right = -right
		g.quad(o, right, up, "blanc", Vector2(0, 1), Vector2(1, 0), color)
	var along := Vector3.RIGHT if axis == 2 else Vector3.BACK
	var across := Vector3.BACK if axis == 2 else Vector3.RIGHT
	frame.call(at.call(h[0], h[2], a), across * (b - a), Vector3.UP * (h[3] - h[2]), along)
	frame.call(at.call(h[1], h[2], a), across * (b - a), Vector3.UP * (h[3] - h[2]), -along)
	frame.call(at.call(h[0], h[3], a), along * (h[1] - h[0]), across * (b - a), Vector3.DOWN)
	if sill and h[2] > 0.05:
		var was := g.solid
		g.solid = Faces.GROUND
		frame.call(at.call(h[0], h[2], a), along * (h[1] - h[0]), across * (b - a), Vector3.UP)
		g.solid = was
	g.fine = fine


func _pane(axis: int, line: float, h: Array) -> void:
	var was := [g.stuff, g.fine, g.mode]
	g.stuff = Faces.GLASS
	g.fine = 0.0
	g.mode = Faces.OUT
	_plane(axis, line, 1, h[0], h[1], h[2], h[3], "blanc", Color(0.62, 0.8, 0.86), Vector2(1, 1), h[3])
	g.stuff = was[0]
	g.fine = was[1]
	g.mode = was[2]


func outside() -> void:
	g.room = ""
	g.mode = Faces.OUT
	g.fine = Faces.FINE
	g.solid = Faces.WALL
	g.stuff = Faces.SOLID


# A lamp of a room: a disc on the ceiling or a globe that hangs.
func ceiling_lamp(p: Vector3, color := WARM, power := 60.0, drop := 0.0, r := 0.28) -> void:
	var was := [g.mode, g.solid]
	g.mode = Faces.SELF
	g.solid = Faces.NONE
	if drop > 0.0:
		g.ball(Transform3D(Basis(), p + Vector3.DOWN * drop), r, "tube", color.lerp(Color.WHITE, 0.5), 8, 4)
		g.mode = Faces.IN
		g.bar(p, p + Vector3.DOWN * (drop - r), 0.02, "blanc", Color(0.15, 0.15, 0.17))
		g.lamp(p + Vector3.DOWN * (drop + 0.02), Vector2(r * 1.6, 0), color, power)
	else:
		g.tube(Transform3D(Basis.from_scale(Vector3(1, -1, -1)), p), 0.07, r, r, 10, "tube", color.lerp(Color.WHITE, 0.6))
		g.lamp(p + Vector3.DOWN * 0.12, Vector2(r * 1.6, r * 1.6), color, power)
	g.mode = was[0]
	g.solid = was[1]


# What the arcade's builder makes (a cabinet, shelves, a car), turned into quads of the town.
func take(paint := false) -> void:
	var geo: Geo = kit.geo
	for p: Dictionary in geo.parts:
		var m: Dictionary = geo.materials[p.material]
		var layer := "blanc"
		var color: Color = m.tint
		if m.has("sheet") or m.image != null:
			layer = _layer_of(m)
		var was := [g.mode, g.fine, g.solid]
		g.fine = 0.0
		if m.emit.r + m.emit.g + m.emit.b > 0.05:
			g.mode = Faces.SELF
			if layer == "blanc":
				layer = "tube"
				color = Color(m.emit.r, m.emit.g, m.emit.b) / maxf(1.0, maxf(m.emit.r, maxf(m.emit.g, m.emit.b)))
		if not p.solid:
			g.solid = Faces.NONE
		var v: PackedVector3Array = p.v
		var n: PackedVector3Array = p.n
		var uv: PackedVector2Array = p.uv
		var idx: PackedInt32Array = p.idx
		if not p.shown:  # a collider without looks
			var box := AABB(v[0], Vector3.ZERO)
			for q in v:
				box = box.expand(q)
			g.blocks.append(box)
		else:
			for i in range(0, idx.size() - 2, 3):
				var t := [idx[i], idx[i + 2], idx[i + 1], idx[i + 1]]  # clockwise there, as quads are written here
				g.face(t.map(func(k: int) -> Vector3: return v[k]), t.map(func(k: int) -> Vector3: return n[k]), t.map(func(k: int) -> Vector2: return uv[k]), layer, color)
		g.mode = was[0]
		g.fine = was[1]
		g.solid = was[2]
	geo.parts.clear()
	geo.lamps.clear()


func _layer_of(m: Dictionary) -> String:
	for name: String in BORROWED:
		if String(m.name).contains(BORROWED[name]):
			return name
	push_error("make_town: no picture for the material %s" % m.name)
	return "blanc"


func table(xf: Transform3D, r := 0.42, top := Color(0.92, 0.88, 0.82), layer := "blanc") -> void:
	g.tube(xf * Transform3D(Basis(), Vector3(0, 0.72, 0)), 0.04, r, r, 12, layer, top)
	g.tube(xf, 0.755, 0.04, 0.04, 6, "metal", Color(0.5, 0.5, 0.53), 1, false)
	g.tube(xf, 0.03, 0.24, 0.22, 10, "metal", Color(0.4, 0.4, 0.43))
	g.block(xf, Vector3(0, 0.4, 0), Vector3(r * 1.3, 0.8, r * 1.3))


func chair(xf: Transform3D, color := Color(0.85, 0.3, 0.35)) -> void:  # its back at -z
	g.box(xf, Vector3(0, 0.45, 0), Vector3(0.42, 0.05, 0.42), "blanc", color, 1.0, "xXYyzZ")
	g.box(xf, Vector3(0, 0.78, -0.2), Vector3(0.42, 0.42, 0.04), "blanc", color)
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var tall := 0.95 if q.y < 0.0 else 0.45  # those of the back go up to it
		g.box(xf, Vector3(q.x * 0.18, tall / 2.0 - 0.005, q.y * 0.18), Vector3(0.03, tall, 0.03), "metal", Color(0.6, 0.6, 0.63), 1.0, "xXzZ")
	g.block(xf, Vector3(0, 0.45, 0), Vector3(0.4, 0.9, 0.4))


func stool(xf: Transform3D, color := Color(0.75, 0.2, 0.25)) -> void:
	g.tube(xf * Transform3D(Basis(), Vector3(0, 0.68, 0)), 0.09, 0.19, 0.19, 10, "blanc", color)
	g.tube(xf, 0.765, 0.03, 0.03, 6, "metal", Color(0.7, 0.7, 0.73), 1, false)
	g.tube(xf, 0.03, 0.2, 0.18, 10, "metal", Color(0.6, 0.6, 0.63))
	g.block(xf, Vector3(0, 0.4, 0), Vector3(0.32, 0.8, 0.32))


# A counter: its front at +z.
func counter(xf: Transform3D, long: float, high := 1.05, deep := 0.65, front := "lambris", color := Color.WHITE, top := Color(0.35, 0.24, 0.18)) -> void:
	g.box(xf, Vector3(0, high / 2.0 - 0.015, 0), Vector3(long, high - 0.03, deep), front, color, 2.0, "xXzZ")
	g.box(xf, Vector3(0, high, 0), Vector3(long + 0.1, 0.06, deep + 0.12), "blanc", top, 2.0, "xXYyzZ")


# --- what stands in the streets ---

func street_lamp(p: Vector3, degrees: float, color := WARM) -> void:  # its arm towards +z of its frame
	var xf := g.put(p, degrees)
	g.tube(xf, 5.0, 0.08, 0.05, 6, "metal", Color(0.35, 0.42, 0.46), 2, false)
	g.tube(xf, 0.5, 0.15, 0.11, 6, "metal", Color(0.3, 0.36, 0.4), 1, true)
	g.bar(xf * Vector3(0, 4.95, 0), xf * Vector3(0, 5.25, 1.3), 0.06, "metal", Color(0.35, 0.42, 0.46))
	var was := [g.mode, g.solid]
	g.solid = Faces.NONE
	g.box(xf, Vector3(0, 5.27, 1.45), Vector3(0.34, 0.1, 0.7), "metal", Color(0.32, 0.38, 0.42), 1.0, "xXYzZ")
	g.mode = Faces.NEON
	g.box(xf, Vector3(0, 5.2, 1.45), Vector3(0.28, 0.05, 0.62), "tube", color.lerp(Color.WHITE, 0.4), 1.0, "xXyzZ")
	g.mode = was[0]
	g.solid = was[1]
	g.lamp(xf * Vector3(0, 5.12, 1.45), Vector2(0.5, 0.5), color, 190.0)
	g.block(xf, Vector3(0, 1.0, 0), Vector3(0.2, 2.0, 0.2))


func palm(p: Vector3, high := 6.5) -> void:
	for r in CLEAR:
		if r.has_point(Vector2(p.x, p.z)):
			return
	var was := [g.solid, g.stuff, g.fine]
	var lean := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
	var at := func(t: float) -> Vector3: return p + Vector3.UP * high * t + lean * t * t
	g.solid = Faces.NONE
	g.fine = 0.0
	for k in 6:
		var a: Vector3 = at.call(k / 6.0)
		var b: Vector3 = at.call((k + 1) / 6.0)
		var y := (b - a).normalized()
		var x := y.cross(Vector3.BACK).normalized()
		g.tube(Transform3D(Basis(x, y, x.cross(y)), a), a.distance_to(b) + 0.02, lerpf(0.2, 0.13, k / 6.0), lerpf(0.17, 0.11, k / 6.0), 6, "bois", Color(0.92, 0.82, 0.72) * (1.0 if k % 2 == 0 else 0.88), 1, false, 0.6)
	var top: Vector3 = at.call(1.0)
	g.ball(Transform3D(Basis(), top), 0.24, "blanc", Color(0.42, 0.36, 0.2), 6, 3)
	g.stuff = Faces.CUT
	var turn := rng.randf() * TAU
	for k in 11:
		var d := Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * k / 11.0 + rng.randf_range(-0.12, 0.12))
		var long := rng.randf_range(2.9, 3.6)
		var rise := rng.randf_range(0.1, 0.8)
		_palm_leaf(top + Vector3.UP * 0.1, d, long, rise, rng.randf_range(0.82, 1.08))
	for k in 5:  # the young ones, in the middle
		_palm_leaf(top + Vector3.UP * 0.16, Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * (k + 0.35) / 5.0), 2.3, 1.7, 1.12)
	g.solid = was[0]
	g.stuff = was[1]
	g.fine = was[2]
	g.block(Transform3D(), p + Vector3.UP, Vector3(0.36, 2.0, 0.36))


# It arches from `a` towards `d`, and its two halves hang on each side of its spine.
func _palm_leaf(a: Vector3, d: Vector3, long: float, rise: float, shade: float) -> void:
	var color := Color(shade, shade, shade)
	var spine := func(t: float) -> Vector3: return a + d * long * t + Vector3.UP * ((1.4 * rise + 1.5) * t - (0.4 * rise + 3.0) * t * t)
	for s: float in [-1.0, 1.0]:
		var half := d.cross(Vector3.UP) * s * 0.73 + Vector3.DOWN * 0.37
		for k in 3:
			var t := [0.0, 0.36, 0.7, 1.0]
			var p := [spine.call(t[k]), spine.call(t[k + 1]), spine.call(t[k + 1]) + half, spine.call(t[k]) + half]
			var n: Vector3 = (p[1] - p[0]).cross(half).normalized()
			n = n if n.y > 0.0 else -n
			g.face(p, [n, n, n, n], [Vector2(t[k], 0.25), Vector2(t[k + 1], 0.25), Vector2(t[k + 1], 0.25 + s * 0.25), Vector2(t[k], 0.25 + s * 0.25)], "blanc", color)


# A round tree: a trunk, and leaves in crossed squares.
func tree(p: Vector3, high := 5.0, r := 1.9) -> void:
	var was := [g.solid, g.stuff, g.fine]
	g.solid = Faces.NONE
	g.tube(g.put(p), high, 0.17, 0.09, 6, "bois", Color(0.6, 0.5, 0.44), 2, false)
	g.stuff = Faces.CUT
	g.fine = 0.0
	for k in 12:
		var out := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 1), rng.randf_range(-1, 1)).normalized()
		var c := p + Vector3.UP * high + out * r * rng.randf_range(0.35, 0.7) * (0.0 if k == 0 else 1.0)  # the first holds on the trunk
		var right := out.cross(Vector3.UP).normalized().rotated(out, rng.randf() * TAU) * r * 0.95
		var up := right.cross(out) * -1.0
		var n := (out + Vector3.UP * 0.6).normalized()
		var u := rng.randf_range(0.0, 0.12)
		var shade := Color.WHITE * rng.randf_range(0.8, 1.15)
		shade.a = 1.0
		g.face([c - right - up, c + right - up, c + right + up, c - right + up], [n, n, n, n], [Vector2(u, 0.98), Vector2(u + 0.36, 0.98), Vector2(u + 0.36, 0.56), Vector2(u, 0.56)], "blanc", shade)
	g.solid = was[0]
	g.stuff = was[1]
	g.fine = was[2]
	g.block(Transform3D(), p + Vector3.UP, Vector3(0.36, 2.0, 0.36))


func hedge(a: Vector3, b: Vector3, high := 1.0, flowers := false) -> void:
	var was := [g.solid, g.stuff, g.fine]
	g.solid = Faces.NONE
	g.fine = 0.0
	var long := a.distance_to(b)
	var d := (b - a) / long
	var side := d.cross(Vector3.UP) * 0.32
	g.box(Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)), (a + b) / 2.0), Vector3(0, high * 0.42, 0), Vector3(long, high * 0.84, 0.5), "herbe", Color(0.5, 0.62, 0.5), 1.5, "xXYzZ")
	g.stuff = Faces.CUT
	var n := maxi(1, roundi(long / (high * 1.1)))
	for k in n:
		var p := a + d * long * (k + 0.5) / n
		var w := d * long / n * 0.5  # side by side: one in front of another would leave it in the shade
		for s: float in [-1.0, 1.0]:
			var o := p + side * s
			var out := (side * s).normalized()
			var right := w if w.cross(Vector3.UP).dot(out) > 0.0 else -w
			var normal := (out + Vector3.UP * 0.5).normalized()
			g.face([o - right, o + right, o + right + Vector3.UP * high * 1.06, o - right + Vector3.UP * high * 1.06], [normal, normal, normal, normal], [Vector2(0.02, 0.985), Vector2(0.48, 0.985), Vector2(0.48, 0.54), Vector2(0.02, 0.54)], "blanc", Color.WHITE)
		var top := Vector3.UP * high * 0.92
		g.face([p - w - side * 1.3 + top, p + w - side * 1.3 + top, p + w + side * 1.3 + top, p - w + side * 1.3 + top],
			[Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], [Vector2(0.02, 0.985), Vector2(0.48, 0.985), Vector2(0.48, 0.54), Vector2(0.02, 0.54)], "blanc", Color.WHITE)
		if flowers:
			var f := p + Vector3.UP * high * 0.9
			var up := Vector3.UP * 0.5
			# Leaning towards the afternoon's sun: a normal that lies in its own face gets no light at all.
			var lit := (side.normalized() * (1.0 if side.dot(Vector3(-0.52, 0, 0.59)) > 0.0 else -1.0) + Vector3.UP).normalized()
			g.face([f - w, f + w, f + w + up, f - w + up], [lit, lit, lit, lit], [Vector2(0.775, 0.99), Vector2(0.975, 0.99), Vector2(0.975, 0.775), Vector2(0.775, 0.775)], "blanc", Color.WHITE)
	g.solid = was[0]
	g.stuff = was[1]
	g.fine = was[2]
	g.block(Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)), (a + b) / 2.0), Vector3(0, high / 2.0, 0), Vector3(long, high, 0.6))


# Wire fences, a panel every two metres.
func fence(a: Vector3, b: Vector3, high := 2.2) -> void:
	var was := [g.solid, g.stuff, g.fine]
	g.solid = Faces.NONE
	g.fine = 0.0
	var long := a.distance_to(b)
	var n := maxi(1, roundi(long / 2.0))
	var step := (b - a) / n
	for k in n + 1:
		g.box(g.put(a + step * k), Vector3(0, high / 2.0, 0), Vector3(0.06, high, 0.06), "metal", Color(0.62, 0.65, 0.68), 1.0, "xXzZ")
		if k < n:
			g.stuff = Faces.CUT
			g.quad(a + step * k, step, Vector3.UP * high, "blanc", Vector2(0.503, 0.747), Vector2(0.747, 0.503), Color(0.85, 0.88, 0.9))
			g.stuff = Faces.SOLID
	g.bar(a + Vector3.UP * high, b + Vector3.UP * high, 0.05, "metal", Color(0.62, 0.65, 0.68))
	g.solid = was[0]
	g.stuff = was[1]
	g.fine = was[2]
	var d := step.normalized()
	g.block(Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)), (a + b) / 2.0), Vector3(0, high / 2.0, 0), Vector3(long, high, 0.12))


func rail(a: Vector3, b: Vector3, color := Color(0.92, 0.95, 0.96), high := 1.0) -> void:
	var was := g.solid
	g.solid = Faces.NONE
	var long := a.distance_to(b)
	var n := maxi(1, roundi(long / 1.8))
	for k in n + 1:
		g.box(g.put(a.lerp(b, float(k) / n)), Vector3(0, high / 2.0, 0), Vector3(0.06, high, 0.06), "blanc", color, 1.0, "xXzZ")
	for y: float in [0.45, 0.98]:
		g.bar(a + Vector3.UP * high * y, b + Vector3.UP * high * y, 0.05, "blanc", color)
	g.solid = was
	var d := (b - a) / long
	g.block(Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)), (a + b) / 2.0), Vector3(0, high / 2.0, 0), Vector3(long, high, 0.1))


func bench(xf: Transform3D, color := Color(0.86, 0.62, 0.42)) -> void:  # its back at -z
	for z: float in [-0.14, 0.02, 0.18]:
		g.box(xf, Vector3(0, 0.44, z), Vector3(1.7, 0.04, 0.13), "blanc", color)
	for y: float in [0.62, 0.8]:
		g.box(xf, Vector3(0, y, -0.24), Vector3(1.7, 0.13, 0.04), "blanc", color)
	for x: float in [-0.7, 0.7]:
		g.box(xf, Vector3(x, 0.22, 0), Vector3(0.07, 0.44, 0.42), "metal", Color(0.3, 0.32, 0.36))
		g.box(xf, Vector3(x, 0.62, -0.2), Vector3(0.06, 0.45, 0.05), "metal", Color(0.3, 0.32, 0.36))
	g.block(xf, Vector3(0, 0.4, -0.04), Vector3(1.7, 0.8, 0.5))


func bin(p: Vector3, color := Color(0.24, 0.5, 0.44)) -> void:
	g.tube(g.put(p), 0.85, 0.24, 0.28, 8, "metal", color, 1, false)
	g.tube(g.put(p + Vector3.UP * 0.85), 0.08, 0.3, 0.22, 8, "metal", color * 0.8)
	g.block(Transform3D(), p + Vector3.UP * 0.45, Vector3(0.45, 0.9, 0.45))


func parasol(p: Vector3, color: Color, chairs := true) -> void:
	var xf := g.put(p, rng.randf_range(-25, 25))
	g.solid = Faces.NONE
	g.tube(xf, 2.4, 0.025, 0.025, 5, "blanc", Color(0.95, 0.95, 0.95), 1, false)
	var was := g.fine
	g.fine = 0.0
	for k in 10:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 10.0) * 1.5
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (k + 1) / 10.0) * 1.5
		var top := Vector3(0, 2.4, 0)
		for under in [false, true]:
			var pts := [a + Vector3.UP * 1.95, b + Vector3.UP * 1.95, top, top]
			if under:
				pts = [pts[1], pts[0], top, top]
			var n: Vector3 = ((pts[1] - pts[0]) as Vector3).cross(pts[2] - pts[0]).normalized()
			g.face(pts.map(func(q: Vector3) -> Vector3: return xf * q), [xf.basis * n, xf.basis * n, xf.basis * n, xf.basis * n], [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN], "blanc", color if k % 2 == 0 else Color(0.96, 0.95, 0.92))
	g.fine = was
	if chairs:
		for s: float in [-1.0, 1.0]:
			var c := xf * Transform3D(Basis(Vector3.UP, PI), Vector3(s * 0.75, 0, 0.3))
			g.box(c, Vector3(0, 0.3, 0.35), Vector3(0.6, 0.05, 1.3), "blanc", color.lerp(Color.WHITE, 0.3), 1.0, "xXYyzZ")
			g.box(c * Transform3D(Basis(Vector3.RIGHT, -0.9), Vector3(0, 0.32, -0.3)), Vector3(0, 0, -0.32), Vector3(0.6, 0.05, 0.68), "blanc", color.lerp(Color.WHITE, 0.3), 1.0, "xXYyzZ")
			for q: Vector2 in [Vector2(-0.26, -0.2), Vector2(0.26, -0.2), Vector2(-0.26, 0.9), Vector2(0.26, 0.9)]:
				g.box(c, Vector3(q.x, 0.14, q.y), Vector3(0.04, 0.28, 0.04), "blanc", Color(0.9, 0.9, 0.9), 1.0, "xXzZ")
	g.solid = Faces.WALL


# A little stall with a counter, facing +z.
func stall(xf: Transform3D, which: int, color: Color) -> void:
	g.box(xf, Vector3(0, 0.5, 1.15), Vector3(3.2, 1.0, 0.3), "blanc", color, 2.0)
	g.box(xf, Vector3(0, 1.25, -1.2), Vector3(3.2, 2.5, 0.12), "blanc", color, 2.0)
	for x: float in [-1.55, 1.55]:
		g.box(xf, Vector3(x, 1.25, 0), Vector3(0.12, 2.5, 2.5), "blanc", color, 2.0)
	g.box(xf, Vector3(0, 1.03, 1.15), Vector3(3.3, 0.06, 0.5), "blanc", Color(0.95, 0.95, 0.93))
	g.box(xf, Vector3(0, 2.56, 0.1), Vector3(3.6, 0.12, 3.1), "blanc", color.lerp(Color.WHITE, 0.6), 2.0, "xXyYzZ")
	board(which, xf * Transform3D(Basis(), Vector3(0, 3.05, 1.45)), 3.4, WARM)
	g.box(xf, Vector3(0, 1.2, -1.155), Vector3(2.8, 1.8, 0.05), "etagere", Color(1.2, 1.1, 1.0), 2.0, "Z")
	g.lamp(xf * Vector3(0, 2.4, 0.3), Vector2(1.6, 0.5), WARM, 60.0)


func column(p: Vector3, high: float, r: float, color: Color) -> void:
	g.tube(g.put(p), high, r, r * 0.9, 10, "blanc", color, 3, false)
	g.box(g.put(p), Vector3(0, 0.12, 0), Vector3(r * 3.0, 0.24, r * 3.0), "blanc", color)
	g.box(g.put(p), Vector3(0, high - 0.1, 0), Vector3(r * 2.8, 0.2, r * 2.8), "blanc", color)


func container(xf: Transform3D, color: Color) -> void:
	g.box(xf, Vector3(0, 1.3, 0), Vector3(6.0, 2.6, 2.4), "f_tole", color, 4.0)


func stairs(from: Vector3, to: Vector3, wide: float, layer: String, color := Color.WHITE) -> void:
	var n := ceili(absf(to.y - from.y) / 0.19)
	var step := (to - from) / n
	var flat := Vector3(step.x, 0, step.z)
	var side := flat.normalized().cross(Vector3.UP) * wide / 2.0
	var was := g.solid
	g.solid = Faces.GROUND
	for k in n:  # each step: its top, and what faces the lower side
		var y := from.y + step.y * (k + 1) if step.y < 0.0 else from.y + step.y * (k + 1)
		var a := from + flat * k
		a.y = y
		var up := flat if flat.cross(side).y < 0.0 else flat
		var right := side * 2.0 if (side * 2.0).cross(up).y > 0.0 else -side * 2.0
		g.quad(a - right / 2.0, right, up, layer, Vector2(0, 0.3), Vector2(wide, 0) / 1.0, color)
		var front := a if step.y > 0.0 else a
		var h := absf(step.y)
		var face_right := right if right.cross(Vector3.UP).dot(flat) * step.y < 0.0 else -right
		var bottom := y - h if step.y > 0.0 else y
		g.quad(Vector3(front.x, bottom, front.z) - face_right / 2.0, face_right, Vector3.UP * h, layer, Vector2(0, 0.2), Vector2(wide, 0), color * 0.85)
	g.solid = was


# --- the blocks ---

func _block_c() -> void:  # on the sea: the café and two hotels; shops behind
	var r := Rect2(28.6, 150, 18.4, 14)
	var holes := {"S": [[36.4, 38.4, 0.0, 2.6], [30.0, 35.4, 0.55, 2.7], [39.4, 45.6, 0.55, 2.7]], "W": [[153.0, 161.0, 0.55, 2.7]]}
	building(r, 3, "f_balcon", Color(1.0, 0.8, 0.66), {"streets": "SW", "neon": GOLD, "holes": holes})
	board(Board.CAFE, g.put(Vector3(37.4, 3.42, 164.0)), 5.2, WARM)
	_cafe(r, holes)
	outside()
	for k in 4:  # the terrace
		var p := Vector3(30.6 + k * 4.4, KERB, 166.3)
		table(g.put(p), 0.4)
		chair(g.put(p + Vector3(-0.75, 0, 0), 90), Color(0.95, 0.9, 0.8))
		chair(g.put(p + Vector3(0.75, 0, 0), -90), Color(0.95, 0.9, 0.8))
		if k != 1:
			parasol(p + Vector3(0, 0, 0.1), Color(0.86, 0.42, 0.3), false)
	spot("cafe", Vector3(37.4, KERB, 166.6), 0)
	building(Rect2(49.4, 150, 23, 17), 6, "f_hotel", Color(0.62, 0.92, 0.93), {"neon": CYAN, "streets": "SEW"})
	board(Board.HOTEL, g.put(Vector3(60.9, 4.6, 167.35)), 8.0, CYAN)
	_blade(Vector3(49.6, 9.0, 167.4), CYAN)
	building(Rect2(75, 150, 22.4, 17), 4, "f_deco", Color(1.0, 0.68, 0.7), {"neon": PINK, "streets": "SEW", "shops": {"S": [12, 3, 7]}})
	board(Board.FLAMBOYANT, g.put(Vector3(86.2, 4.75, 167.4)), 7.0, PINK)
	building(Rect2(28.6, 140.6, 31, 7.6), 2, "f_deco", Color(0.98, 0.92, 0.66), {"streets": "NW", "shops": {"N": [0, 1, 4, 5]}})
	building(Rect2(62.4, 140.6, 35, 7.6), 3, "f_balcon", Color(0.8, 0.86, 1.0), {"streets": "NE", "neon": VIOLET, "shops": {"N": [6, 8, 9, 15]}})


func _blade(p: Vector3, color: Color) -> void:  # neon rings up the corner of a hotel
	var was := g.mode
	g.solid = Faces.NONE
	g.box(g.put(p), Vector3(0, 2.0, 0.55), Vector3(0.24, 8.0, 1.1), "blanc", Color(0.95, 0.95, 0.97), 2.0, "xXyYzZ")
	g.mode = Faces.NEON
	for k in 7:
		g.box(g.put(p), Vector3(0, -1.6 + k * 1.2, 0.6), Vector3(0.36, 0.12, 1.24), "tube", color, 1.0, "xXyYzZ")
	g.mode = was
	g.solid = Faces.WALL
	g.lamp(p + Vector3(0.6, 2, 0.8), Vector2(0.8, 6.0), color, 40.0, Vector3(1, -0.2, 0.6))
	g.lamp(p + Vector3(-0.6, 2, 0.8), Vector2(0.8, 6.0), color, 40.0, Vector3(-1, -0.2, 0.6))


func _cafe(r: Rect2, holes: Dictionary) -> void:
	room("cafe", r, 3.3, holes, {"floor": "parquet", "wall": "papier", "wall_c": Color(0.98, 0.86, 0.72), "wall_m": 3.3, "ceiling_c": Color(0.98, 0.95, 0.9)})
	var y := FLOOR
	counter(g.put(Vector3(37.0, y, 153.4)), 8.0, 1.08, 0.7, "bois", Color(0.9, 0.75, 0.65))
	g.box(Transform3D(), Vector3(37.0, y + 1.5, 150.45), Vector3(9.0, 2.6, 0.3), "etagere", Color(1.25, 1.15, 1.05), 2.6, "Zx")
	g.box(Transform3D(), Vector3(34.6, y + 1.36, 153.3), Vector3(0.9, 0.5, 0.45), "metal", Color(1.2, 1.2, 1.25), 1.0)  # the coffee machine
	g.box(Transform3D(), Vector3(34.6, y + 1.66, 153.3), Vector3(0.96, 0.08, 0.5), "blanc", Color(0.75, 0.2, 0.2))
	for k in 4:
		g.tube(g.put(Vector3(34.3 + k * 0.2, y + 1.7, 153.3)), 0.07, 0.04, 0.05, 6, "blanc", Color(0.98, 0.97, 0.95))
	g.box(Transform3D(), Vector3(39.8, y + 1.32, 153.35), Vector3(1.4, 0.42, 0.5), "blanc", Color(0.96, 0.9, 0.82))
	for k in 5:
		g.ball(g.put(Vector3(39.3 + k * 0.25, y + 1.53, 153.35)), 0.09, "blanc", Color(0.82, 0.56, 0.3), 6, 3, 0.0)
	for k in 4:
		stool(g.put(Vector3(34.6 + k * 1.5, y, 154.6)), Color(0.55, 0.3, 0.2))
	for p: Vector2 in [Vector2(31.2, 157.0), Vector2(31.2, 161.2), Vector2(35.2, 159.6), Vector2(40.6, 159.6), Vector2(44.2, 157.0), Vector2(44.2, 161.4)]:
		table(g.put(Vector3(p.x, y, p.y)), 0.45, Color(0.5, 0.32, 0.22), "bois")
		chair(g.put(Vector3(p.x, y, p.y - 0.85)), Color(0.36, 0.56, 0.5))
		chair(g.put(Vector3(p.x, y, p.y + 0.85), 180), Color(0.36, 0.56, 0.5))
	for p: Vector2 in [Vector2(32, 157), Vector2(37.4, 157), Vector2(42.8, 157), Vector2(34.5, 161.5), Vector2(40.5, 161.5)]:
		ceiling_lamp(Vector3(p.x, y + 3.3, p.y), WARM, 55.0, 0.9)
	for x: float in [34.6, 37.2, 39.8]:  # over those who serve
		ceiling_lamp(Vector3(x, y + 3.3, 152.1), WARM, 42.0, 0.0, 0.2)
	poster(4, Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(46.7, y + 1.8, 158.5)), 1.3)
	poster(3, Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(46.7, y + 1.8, 154.5)), 1.3)
	spot("cafe_nadia", Vector3(37.4, y, 152.3), 0)
	spot("cafe_counter", Vector3(37.4, y, 154.9), 180)
	spot("cafe_table", Vector3(40.6, y, 158.75), 0)
	spot("cafe_table_b", Vector3(40.6, y, 160.45), 180)
	spot("cafe_table2", Vector3(35.2, y, 158.75), 0)
	spot("cafe_table2_b", Vector3(35.2, y, 160.45), 180)


func _block_k() -> void:  # the casino, the arcade hall, the newspaper; a cinema behind
	var r := Rect2(112.6, 148.6, 24, 18.8)
	var holes := {"S": [[122.4, 126.8, 0.0, 3.0], [115.0, 120.4, 0.9, 3.0], [128.8, 134.2, 0.9, 3.0]]}
	building(r, 2, "f_deco", Color(0.72, 0.2, 0.3), {"low": 5.4, "neon": GOLD, "streets": "SWE", "holes": holes})
	board(Board.CASINO, g.put(Vector3(124.6, 4.4, 167.4)), 7.6, GOLD)
	for x: float in [121.4, 127.8]:
		column(Vector3(x, KERB, 168.6 - 0.9), 3.6, 0.2, Color(0.95, 0.85, 0.6))
	_casino(r, holes)
	outside()
	r = Rect2(141, 152.6, 15.6, 14.8)
	holes = {"S": [[147.4, 150.2, 0.0, 2.7], [142.4, 146.2, 0.5, 2.8], [151.4, 155.2, 0.5, 2.8]]}
	building(r, 3, "f_hotel", Color(0.55, 0.42, 0.85), {"low": 4.5, "neon": CYAN, "streets": "S", "holes": holes})
	board(Board.ARCADE, g.put(Vector3(148.8, 3.75, 167.4)), 6.0, CYAN)
	_arcade_hall(r, holes)
	outside()
	building(Rect2(159, 152.6, 8.4, 14.8), 4, "f_brique", Color(1.0, 0.94, 0.88), {"streets": "SE", "plain": true})
	board(Board.NEWS, g.put(Vector3(163.2, 3.2, 167.4)), 4.6, WARM)
	_door(Vector3(163.2, KERB, 167.42), 0, Color(0.3, 0.2, 0.18))
	building(Rect2(112.6, 140.6, 24, 6.4), 2, "f_hotel", Color(0.95, 0.88, 0.76), {"low": 4.6, "neon": RED, "streets": "NW", "plain": true})
	board(Board.CINEMA, g.put(Vector3(124.6, 4.0, 140.6), 180), 8.0, RED)
	for k in 5:
		poster(k, g.put(Vector3(116.0 + k * 4.2, 1.7, 140.58), 180), 1.6)
	building(Rect2(141, 140.6, 26.4, 10), 3, "f_balcon", Color(0.72, 0.93, 0.8), {"neon": MINT, "streets": "NE", "shops": {"N": [10, 13, 14]}})
	board(Board.TOWN_HALL, g.put(Vector3(167.4, 3.1, 145.6), 90), 5.2, WARM)
	_door(Vector3(167.42, KERB, 145.6), 90, Color(0.2, 0.4, 0.34))
	spot("mairie", Vector3(169.2, KERB, 145.6), 90)
	bench(g.put(Vector3(138.8, KERB, 160), 90))
	palm(Vector3(138.8, KERB, 164.6), 6.0)
	palm(Vector3(138.8, KERB, 155.4), 5.4)
	spot("casino", Vector3(124.6, KERB, 169.4), 0)
	spot("arcade", Vector3(148.8, KERB, 169.4), 0)
	spot("journal", Vector3(163.2, KERB, 169.0), 0)


func _door(p: Vector3, degrees: float, color: Color) -> void:
	var xf := g.put(p, degrees)
	g.box(xf, Vector3(0, 1.1, 0.02), Vector3(1.2, 2.2, 0.06), "blanc", color, 2.0, "xXYZ")
	g.box(xf, Vector3(0, 1.45, 0.055), Vector3(0.8, 1.0, 0.02), "blanc", Color(0.4, 0.55, 0.65), 2.0, "Z")
	g.box(xf, Vector3(0.45, 1.05, 0.09), Vector3(0.05, 0.18, 0.06), "metal", Color(1.2, 1.1, 0.8))


func _casino(r: Rect2, holes: Dictionary) -> void:
	room("casino", r, 4.4, holes, {"floor": "tapis", "floor_m": 5.0, "wall": "papier", "wall_c": Color(0.9, 0.5, 0.45), "wall_m": 4.4, "ceiling_c": Color(0.5, 0.2, 0.24), "frame": Color(0.95, 0.8, 0.45)})
	var y := FLOOR
	for row in 2:  # one-armed bandits, back to back
		for k in 5:
			for s: float in [-1.0, 1.0]:
				kit.arcade(g.put(Vector3(116.6 + row * 14.6 + s * 0.02, y, 154.0 + k * 1.7), 0.0 if s > 0 else 180.0), [0, 1][k % 2], ["color:#c8323c", "color:#d8a832", "color:#3b52a8"][k % 3])
	take()
	counter(g.put(Vector3(124.6, y, 150.6)), 6.0, 1.1, 0.7, "bois", Color(0.7, 0.35, 0.3), Color(0.85, 0.65, 0.3))
	for p: Vector2 in [Vector2(118.6, 153.6), Vector2(130.6, 153.6), Vector2(124.6, 157.4), Vector2(118.6, 162.2), Vector2(130.6, 162.2), Vector2(124.6, 164.4)]:
		ceiling_lamp(Vector3(p.x, y + 4.4, p.y), GOLD, 90.0, 1.1, 0.34)
	for x: float in [120.4, 128.8]:
		column(Vector3(x, y, 157.6), 4.4, 0.22, Color(0.95, 0.8, 0.45))
	for x: float in [121.6, 127.6]:  # cards on the left, numbers on the right
		g.tube(g.put(Vector3(x, y, 160.6)), 0.89, 0.34, 0.3, 10, "bois", Color(0.7, 0.4, 0.32), 1, false)
		g.tube(g.put(Vector3(x, y + 0.8, 160.6)), 0.1, 1.12, 1.16, 18, "bois", Color(0.8, 0.5, 0.36))
		g.disc(g.put(Vector3(x, y + 0.905, 160.6)), 1.02, 18, "blanc", Color(0.1, 0.42, 0.26))
		g.block(Transform3D(), Vector3(x, y + 0.45, 160.6), Vector3(1.6, 0.9, 1.6))
		for k in 7:
			var a := PI * (0.12 + 0.76 * k / 6.0)
			if x < 124.0:
				g.box(g.put(Vector3(x + cos(a) * 0.72, y + 0.915, 160.6 + sin(a) * 0.72), 90.0 - rad_to_deg(a)), Vector3.ZERO, Vector3(0.12, 0.008, 0.17), "blanc", Color(0.96, 0.95, 0.92), 1.0, "Y")
			else:
				g.box(g.put(Vector3(x - 0.5 + k * 0.17, y + 0.912, 161.0)), Vector3.ZERO, Vector3(0.15, 0.006, 0.4), "blanc", [Color(0.75, 0.1, 0.12), Color(0.08, 0.08, 0.1)][k % 2], 1.0, "Y")
	g.tube(g.put(Vector3(127.6, y + 0.9, 160.1)), 0.08, 0.36, 0.4, 16, "bois", Color(0.9, 0.6, 0.35))
	for k in 12:
		var a := TAU * k / 12.0
		g.box(g.put(Vector3(127.6 + cos(a) * 0.26, y + 0.985, 160.1 + sin(a) * 0.26), -rad_to_deg(a)), Vector3.ZERO, Vector3(0.16, 0.006, 0.1), "blanc", [Color(0.75, 0.1, 0.12), Color(0.08, 0.08, 0.1)][k % 2], 1.0, "Y")
	spot("casino_21", Vector3(121.6, y, 162.4), 180)
	spot("casino_croupier", Vector3(121.6, y, 158.9), 0)
	spot("casino_numeros", Vector3(127.6, y, 162.4), 180)
	spot("casino_croupier2", Vector3(127.6, y, 158.9), 0)
	spot("casino_sous", Vector3(117.9, y, 157.4), -90)
	spot("casino_wheel", Vector3(124.6, y, 149.0), 0)  # on the wall, behind the counter
	spot("casino_stand", Vector3(124.6, y, 152.4), 180)
	spot("casino_shop", Vector3(127.0, y, 151.8), 180)


func _arcade_hall(r: Rect2, holes: Dictionary) -> void:
	room("arcade", r, 3.6, holes, {"floor": "damier", "wall": "papier", "wall_c": Color(0.34, 0.28, 0.6), "wall_m": 3.6, "ceiling_c": Color(0.14, 0.12, 0.24), "frame": Color(0.3, 0.8, 0.9)})
	var y := FLOOR
	for k in 6:
		kit.arcade(g.put(Vector3(141.36, y, 154.4 + k * 1.75), 0), k % 3, ["color:#2f7fc4", "color:#b03a8c", "color:#4fa35a", "color:#c4622d"][k % 4])
		kit.arcade(g.put(Vector3(156.24, y, 154.4 + k * 1.75), 180), (k + 1) % 3, ["color:#c4622d", "color:#2f7fc4", "color:#7a3fc0", "color:#b03a8c"][k % 4])
	take()
	kit.vending(g.put(Vector3(144.2, y, 152.95)))
	take()
	# the great cabinet that leads to the nights below
	var xf := g.put(Vector3(149.6, y, 154.2))
	g.box(xf, Vector3(0, 1.4, -0.4), Vector3(3.2, 2.8, 1.1), "blanc", Color(0.2, 0.08, 0.32), 2.0)
	g.box(xf, Vector3(0, 0.55, 0.45), Vector3(2.8, 1.1, 0.7), "blanc", Color(0.26, 0.1, 0.4), 2.0)
	g.mode = Faces.SELF
	g.fine = 0.0
	g.quad(xf * Vector3(-1.2, 1.15, 0.17), Vector3(2.4, 0, 0), Vector3(0, 1.4, 0), "ecrans", Vector2(0.01, 0.49), Vector2(0.49, 0.01))
	for x: float in [-1.55, 1.55]:
		g.box(xf, Vector3(x, 1.4, 0.18), Vector3(0.07, 2.8, 0.07), "tube", PINK, 1.0, "xXzZ")
	g.box(xf, Vector3(0, 2.78, 0.18), Vector3(3.1, 0.07, 0.07), "tube", PINK, 1.0, "yYzZ")
	g.mode = Faces.IN
	g.fine = Faces.ROOM
	g.lamp(xf * Vector3(0, 1.9, 0.6), Vector2(2.4, 1.4), Color(0.8, 0.5, 1.0), 40.0, Vector3(0, -0.2, 1))
	for p: Vector2 in [Vector2(144, 157), Vector2(153.6, 157), Vector2(144, 163), Vector2(153.6, 163)]:
		ceiling_lamp(Vector3(p.x, y + 3.6, p.y), VIOLET.lerp(CYAN, 0.5 if p.x > 150 else 0.0), 70.0)
	spot("arcade_cabinet", Vector3(149.6, y, 156.0), 180)
	spot("arcade_date", Vector3(145.2, y, 160.0), 90)
	# the machine one dances on
	g.box(Transform3D(), Vector3(152.4, y + 0.03, 163.0), Vector3(2.0, 0.06, 2.0), "blanc", Color(0.1, 0.1, 0.14), 1.0, "xXYzZ")
	g.box(Transform3D(), Vector3(152.4, y + 1.1, 161.7), Vector3(1.7, 2.2, 0.5), "blanc", Color(0.55, 0.12, 0.4), 2.0)
	g.solid = Faces.NONE
	g.mode = Faces.SELF
	for e: Array in [[-0.62, 0.0, PINK], [0.62, 0.0, CYAN], [0.0, -0.62, GOLD], [0.0, 0.62, MINT]]:
		g.box(Transform3D(), Vector3(152.4 + e[0], y + 0.065, 163.0 + e[1]), Vector3(0.52, 0.012, 0.52), "tube", e[2], 1.0, "Y")
	g.fine = 0.0
	g.quad(Vector3(151.75, y + 1.1, 161.96), Vector3(1.3, 0, 0), Vector3(0, 0.9, 0), "ecrans", Vector2(0.51, 0.99), Vector2(0.99, 0.51))
	g.mode = Faces.IN
	g.fine = Faces.ROOM
	g.solid = Faces.WALL
	spot("arcade_danse", Vector3(152.4, y + 0.06, 163.0), 180)


func _block_p() -> void:  # Frenni Fazx Burgers & Pizza, its alley and the way down to the Underground
	var r := Rect2(182.6, 146, 23.4, 21.4)
	var holes := {"S": [[192.9, 195.7, 0.0, 2.7], [184.4, 191.4, 0.6, 3.3], [197.2, 204.2, 0.6, 3.3]], "N": [[200.0, 201.4, 0.0, 2.4]]}
	building(r, 1, "f_deco", Color(0.98, 0.9, 0.78), {"low": 5.4, "neon": RED, "streets": "SEW", "holes": holes})
	for k in 9:  # stripes under the cornice
		g.box(Transform3D(), Vector3(183.9 + k * 2.6, 5.1, 167.46), Vector3(1.3, 0.6, 0.1), "blanc", Color(0.82, 0.16, 0.2), 2.0, "xXyYZ")
	var top := 5.9
	more.roof_head(Vector3(185.4, top + 0.6, 165.2))
	for x: float in [188.4, 190.6, 198.0, 202.2]:  # the great sign on the roof
		g.box(Transform3D(), Vector3(x, top + 0.9, 165.72), Vector3(0.14, 1.8, 0.18), "metal", Color(0.5, 0.5, 0.55))
	board(Board.PIZZERIA, g.put(Vector3(195.3, top + 2.6, 165.8)), 13.0, RED, true)
	more.frenni(r, holes)
	outside()
	for k in 3:
		var p := Vector3(185.6 + k * 2.8 + (8.0 if k == 2 else 0.0), KERB, 169.2 - 0.4)
		if k < 2:
			hedge(p + Vector3(-1.1, 0, 0), p + Vector3(1.1, 0, 0), 0.7, true)
	# the alley: 206 to 211.6
	var well := Rect2(206.15, 149.0, 1.75, 8.2)
	footprints.append(well)
	g.mode = Faces.IN  # its lamps are on by day too: the sun never gets down there
	stairs(Vector3(207.02, KERB, 149.0), Vector3(207.02, -2.75, 155.4), 1.75, "trottoir", Color(0.7, 0.68, 0.7))
	ground(Rect2(206.15, 155.4, 1.75, 1.8), -2.75, "trottoir", 3.5, [], Color(0.7, 0.68, 0.7))
	wall(0, 206.15, 1, 149.0, 157.2, -2.75, KERB, "f_mur", Color(0.75, 0.7, 0.72), Vector2(7, 7))
	wall(0, 207.9, -1, 149.0, 157.2, -2.75, KERB, "f_mur", Color(0.75, 0.7, 0.72), Vector2(7, 7))
	wall(2, 157.2, -1, 206.15, 207.9, -2.75, KERB, "f_mur", Color(0.75, 0.7, 0.72), Vector2(7, 7))
	g.box(Transform3D(), Vector3(207.02, -1.65, 157.16), Vector3(1.25, 2.2, 0.08), "metal", Color(0.45, 0.2, 0.5), 1.5, "xXYz")
	g.mode = Faces.OUT
	rail(Vector3(207.98, KERB, 149.2), Vector3(207.98, KERB, 157.25), Color(0.75, 0.2, 0.5))
	rail(Vector3(206.2, KERB, 157.28), Vector3(207.98, KERB, 157.28), Color(0.75, 0.2, 0.5))
	board(Board.UNDERGROUND, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(206.02, 3.0, 153.0)), 5.4, PINK)
	g.mode = Faces.NEON
	g.solid = Faces.NONE
	for z: float in [149.6, 151.8, 154.0]:
		g.box(Transform3D(), Vector3(206.2, -0.2 - (z - 149.0) * 0.36, z), Vector3(0.06, 0.06, 1.6), "tube", PINK, 1.0, "XyYzZ")
	g.mode = Faces.OUT
	g.solid = Faces.WALL
	g.lamp(Vector3(207.0, -0.2, 155.6), Vector2(0.6, 0.6), PINK.lerp(Color.WHITE, 0.22), 17.0)
	g.lamp(Vector3(207.0, 0.6, 151.5), Vector2(0.6, 1.6), PINK.lerp(Color.WHITE, 0.22), 15.0)
	_door(Vector3(206.02, KERB, 162.6), 90, Color(0.35, 0.36, 0.4))
	board(Board.ARTISTS, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(206.02, 2.85, 162.6)), 2.2, WARM)
	for z: float in [143.4, 159.6, 160.7]:
		bin(Vector3(210.9, KERB, z), Color(0.3, 0.42, 0.34))
	for k in 3:
		g.box(g.put(Vector3(210.6, KERB, 145.2 + k * 0.9), rng.randf_range(-12, 12)), Vector3(0, 0.3, 0), Vector3(0.7, 0.6, 0.6), "carton", Color.WHITE, 0.0)
	g.lamp(Vector3(208.8, 4.2, 146.0), Vector2(0.4, 0.4), WARM, 60.0)
	g.lamp(Vector3(208.8, 4.2, 163.8), Vector2(0.4, 0.4), WARM, 60.0)
	for k in 7:  # bulbs over the alley, from wall to wall
		var z := 146.4 + k * 3.1
		var a := Vector3(206.0, 4.3, z)
		var b := Vector3(211.6, 4.3, z + 1.2)
		for j in 7:
			var t := (j + 0.5) / 7.0
			g.mode = Faces.NEON
			g.solid = Faces.NONE
			g.ball(g.put(a.lerp(b, t) + Vector3.DOWN * sin(t * PI) * 0.6), 0.055, "tube", [WARM, PINK, CYAN][j % 3].lerp(Color.WHITE, 0.3), 5, 3)
			g.mode = Faces.OUT
			g.bar(a.lerp(b, j / 7.0) + Vector3.DOWN * sin(j / 7.0 * PI) * 0.55, a.lerp(b, (j + 1) / 7.0) + Vector3.DOWN * sin((j + 1) / 7.0 * PI) * 0.55, 0.015, "blanc", Color(0.1, 0.1, 0.12))
			g.solid = Faces.WALL
	building(Rect2(211.6, 140.6, 25.8, 26.8), 5, "f_balcon", Color(0.7, 0.9, 0.95), {"neon": PINK, "streets": "SNE", "shops": {"S": [2, 11, 5], "N": [7, 4, 12]}})
	ground(Rect2(182.6, 140.6, 23.4, 5.4), KERB + 0.02, "toit", 7.0)
	fence(Vector3(182.7, KERB, 140.8), Vector3(196.0, KERB, 140.8), 1.6)
	container(g.put(Vector3(187.0, KERB, 143.6)), Color(0.45, 0.62, 0.55))
	board(Board.CLINIC, g.put(Vector3(237.4, 3.1, 154.0), 90), 4.8, Color(0.7, 1.0, 0.85))
	_door(Vector3(237.42, KERB, 154.0), 90, Color(0.85, 0.95, 0.92))
	spot("clinique", Vector3(239.2, KERB, 154.0), 90)
	spot("pizzeria", Vector3(194.3, KERB, 169.4), 0)
	spot("pizzeria_back", Vector3(200.7, KERB, 144.4), 180)
	spot("alley", Vector3(209.4, KERB, 147.5), 0)
	spot("underground", Vector3(207.0, -2.75, 156.2), 180)


func _block_h() -> void:  # a glass tower, a motel, a supermarket
	building(Rect2(252.6, 150, 22, 17.4), 9, "f_bureau", Color(0.86, 0.94, 1.0), {"neon": VIOLET, "streets": "SEWN"})
	building(Rect2(279, 150, 28.4, 17.4), 3, "f_deco", Color(0.6, 0.86, 0.84), {"neon": CYAN, "streets": "SE"})
	board(Board.MOTEL, g.put(Vector3(293.2, 4.3, 167.4)), 9.0, CYAN)
	var r := Rect2(252.6, 140.6, 32, 9.2)
	var holes := {"N": [[267.2, 270.0, 0.0, 2.8], [253.6, 266.2, 0.35, 3.5], [271.0, 283.6, 0.35, 3.5]]}
	building(r, 1, "f_deco", Color(0.82, 0.9, 1.0), {"low": 5.0, "neon": CYAN, "streets": "NW", "holes": holes})
	board(Board.DEALER, g.put(Vector3(268.6, 6.9, 141.4), 180), 9.0, CYAN)
	for x: float in [265.4, 271.8]:
		g.box(Transform3D(), Vector3(x, 6.3, 141.46), Vector3(0.14, 1.6, 0.14), "metal", Color(0.5, 0.5, 0.55))
	more.dealer(r, holes)
	outside()
	spot("auto", Vector3(268.6, KERB, 138.8), 180)
	spot("auto_livraison", Vector3(258.0, KERB / 2.0, 137.25), 90)  # along the kerb, under the windows
	board(Board.SUPER, g.put(Vector3(297.2, 8.7, 141.6), 180), 8.0, Color(1.0, 0.5, 0.2))
	building(Rect2(287, 140.6, 20.4, 8), 2, "f_brique", Color(1.0, 0.92, 0.86), {"streets": "NE", "shops": {"N": [8, 6]}})


func _block_f() -> void:  # the flat, round a pool
	var r := Rect2(34, 88, 36, 9)
	var holes := {"S": [[46.8, 48.2, 0.0, 2.3], [39.6, 45.2, 0.6, 2.4]]}
	building(r, 2, "f_balcon", Color(1.0, 0.74, 0.8), {"low": 3.3, "neon": PINK, "streets": "S", "holes": holes})
	_door(Vector3(54.4, KERB, 97.02), 0, Color(0.2, 0.55, 0.6))
	_door(Vector3(61.0, KERB, 97.02), 0, Color(0.2, 0.55, 0.6))
	_door(Vector3(36.6, KERB, 97.02), 0, Color(0.2, 0.55, 0.6))
	g.solid = Faces.NONE  # the walkway upstairs makes a roof in front of the doors
	g.box(Transform3D(), Vector3(52, 3.35, 98.1), Vector3(36.04, 0.16, 2.2), "blanc", Color(0.98, 0.92, 0.92), 4.0, "xXYyzZ")
	g.solid = Faces.WALL
	rail(Vector3(34.1, 3.43, 99.1), Vector3(69.9, 3.43, 99.1), Color(0.95, 0.98, 1.0))
	for k in 6:
		column(Vector3(34.6 + k * 6.96, KERB, 99.0), 3.2, 0.12, Color(0.98, 0.95, 0.95))
	building(Rect2(62, 101, 8, 20), 2, "f_balcon", Color(1.0, 0.74, 0.8), {"low": 3.3, "neon": PINK, "streets": "W"})
	_flat(Rect2(38.2, 88, 11.6, 9), holes)
	outside()
	var pool := Rect2(40, 104, 14, 7)
	footprints.append(pool)
	for e: Array in [[Vector3(47, KERB, 103.8), Vector3(14.8, 0.1, 0.4)], [Vector3(47, KERB, 111.2), Vector3(14.8, 0.1, 0.4)], [Vector3(39.8, KERB, 107.5), Vector3(0.4, 0.1, 7.0)], [Vector3(54.2, KERB, 107.5), Vector3(0.4, 0.1, 7.0)]]:
		g.solid = Faces.GROUND
		g.box(Transform3D(), e[0], e[1], "blanc", Color(0.97, 0.97, 0.95), 2.0)
		g.solid = Faces.WALL
	for s: Array in [[2, 104.0, 1, 40.0, 54.0], [2, 111.0, -1, 40.0, 54.0], [0, 40.0, 1, 104.0, 111.0], [0, 54.0, -1, 104.0, 111.0]]:
		wall(s[0], s[1], s[2], s[3], s[4], -1.4, KERB - 0.05, "blanc", Color(0.45, 0.85, 0.92), Vector2(2, 2))
	ground(pool, -1.4, "blanc", 2.0, [], Color(0.4, 0.82, 0.92))
	g.block(Transform3D(), Vector3(47, 0.6, 107.5), Vector3(14.0, 1.4, 7.0))
	g.lamp(Vector3(47, -0.9, 107.5), Vector2(8, 3), Color(0.35, 0.95, 1.0), 120.0, Vector3.UP)
	for k in 4:
		parasol(Vector3(41.4 + k * 3.8, KERB, 113.6), [Color(1.0, 0.45, 0.6), Color(0.3, 0.75, 0.8)][k % 2])
	for p: Vector2 in [Vector2(36.4, 102.6), Vector2(36.4, 112.4), Vector2(57.6, 102.6), Vector2(57.6, 113.4), Vector2(31.0, 121.0), Vector2(47.0, 121.6), Vector2(66.0, 124.0)]:
		palm(Vector3(p.x, KERB, p.y), rng.randf_range(5.0, 7.2))
	hedge(Vector3(30, KERB, 124.6), Vector3(42, KERB, 124.6), 0.9, true)
	hedge(Vector3(52, KERB, 124.6), Vector3(61, KERB, 124.6), 0.9, true)
	for x: float in [43.4, 50.6]:
		g.box(Transform3D(), Vector3(x, 2.0, 124.6), Vector3(0.3, 3.8, 0.3), "blanc", Color(0.98, 0.9, 0.92))
	board(Board.FLAT, g.put(Vector3(47, 4.4, 124.6)), 7.6, PINK, true)
	spot("flat", Vector3(47.5, KERB, 100.4), 0)
	spot("pool", Vector3(47.0, KERB, 101.8), 0)
	building(Rect2(74, 84.6, 23.4, 18), 5, "f_hotel", Color(0.86, 0.78, 1.0), {"neon": VIOLET, "streets": "NES", "shops": {"E": [1, 6]}})
	for x: float in [78.6, 83.2]:
		g.box(Transform3D(), Vector3(x, 1.5, 84.56), Vector3(3.8, 2.9, 0.1), "f_tole", Color(1.0, 0.25, 0.22), 1.6, "xXYz")
	board(Board.FIRE, g.put(Vector3(81.0, 3.6, 84.6), 180), 5.2, RED)
	spot("pompiers", Vector3(81.0, KERB, 82.9), 180)
	building(Rect2(74, 106, 23.4, 19.4), 4, "f_deco", Color(1.0, 0.95, 0.7), {"neon": GOLD, "streets": "SEW", "shops": {"S": [13, 10, 15], "E": [3, 12]}})
	building(Rect2(28.6, 101, 4.4, 18), 1, "f_mur", Color(0.98, 0.9, 0.9), {"low": 2.6, "streets": ""})


func _flat(r: Rect2, holes: Dictionary) -> void:
	room("flat", r, 2.75, holes, {"floor": "parquet", "wall": "papier", "wall_c": Color(0.72, 0.9, 0.88), "wall_m": 2.75, "ceiling_c": Color(0.97, 0.97, 0.95)})
	var y := FLOOR
	# the bed, a rug, a sofa in front of the television, a kitchen along the wall, a table
	g.box(Transform3D(), Vector3(47.9, y + 0.22, 89.8), Vector3(1.7, 0.36, 2.2), "bois", Color(0.9, 0.7, 0.6), 1.5)
	g.box(Transform3D(), Vector3(47.9, y + 0.48, 89.84), Vector3(1.6, 0.2, 2.08), "blanc", Color(0.98, 0.98, 0.98))
	g.box(Transform3D(), Vector3(47.9, y + 0.52, 90.2), Vector3(1.66, 0.18, 1.45), "blanc", Color(0.95, 0.5, 0.6))
	for x: float in [47.5, 48.3]:
		g.box(Transform3D(), Vector3(x, y + 0.64, 89.05), Vector3(0.6, 0.14, 0.38), "blanc", Color(1, 1, 1))
	g.box(Transform3D(), Vector3(47.9, y + 0.6, 88.66), Vector3(1.8, 1.1, 0.1), "bois", Color(0.9, 0.7, 0.6), 1.5)
	g.solid = Faces.NONE
	g.box(Transform3D(), Vector3(42.6, y + 0.01, 94.2), Vector3(3.0, 0.02, 2.0), "tapis", Color.WHITE, 2.0, "Y")
	g.solid = Faces.WALL
	var sofa := g.put(Vector3(42.4, y, 95.5), 180)
	g.box(sofa, Vector3(0, 0.22, 0), Vector3(2.1, 0.4, 0.8), "blanc", Color(0.22, 0.55, 0.62), 2.0)
	g.box(sofa, Vector3(0, 0.6, -0.36), Vector3(2.1, 0.6, 0.2), "blanc", Color(0.22, 0.55, 0.62), 2.0)
	for x: float in [-1.05, 1.05]:
		g.box(sofa, Vector3(x, 0.4, 0.02), Vector3(0.18, 0.5, 0.82), "blanc", Color(0.2, 0.5, 0.57))
	g.box(Transform3D(), Vector3(42.4, y + 0.25, 92.4), Vector3(1.7, 0.5, 0.42), "bois", Color(0.95, 0.85, 0.75), 1.5)
	g.box(Transform3D(), Vector3(42.4, y + 0.915, 92.36), Vector3(1.4, 0.82, 0.08), "blanc", Color(0.1, 0.1, 0.12))
	g.mode = Faces.SELF
	g.quad(Vector3(41.75, y + 0.555, 92.41), Vector3(1.3, 0, 0), Vector3(0, 0.72, 0), "ecrans", Vector2(0.51, 0.99), Vector2(0.99, 0.51))
	g.mode = Faces.IN
	counter(g.put(Vector3(40.6, y, 88.75)), 4.0, 0.92, 0.62, "lambris", Color(1.0, 0.95, 0.88), Color(0.55, 0.38, 0.28))
	g.box(Transform3D(), Vector3(43.3, y + 0.95, 88.7), Vector3(0.75, 1.9, 0.7), "blanc", Color(0.95, 0.85, 0.6), 2.0)
	g.box(Transform3D(), Vector3(40.6, y + 1.95, 88.5), Vector3(3.6, 0.6, 0.4), "lambris", Color(1.0, 0.95, 0.88), 2.0, "xXyYZ")
	table(g.put(Vector3(39.8, y, 91.4)), 0.45, Color(0.95, 0.9, 0.82))
	chair(g.put(Vector3(39.0, y, 91.4), 90), Color(0.95, 0.75, 0.4))
	chair(g.put(Vector3(40.6, y, 91.4), -90), Color(0.95, 0.75, 0.4))
	g.box(Transform3D(), Vector3(45.6, y + 1.0, 88.6), Vector3(1.2, 2.0, 0.55), "bois", Color(1.0, 0.85, 0.75), 2.0)
	ceiling_lamp(Vector3(42.0, y + 2.75, 93.0), WARM, 55.0)
	ceiling_lamp(Vector3(46.8, y + 2.75, 91.6), WARM, 45.0)
	poster(0, Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(49.48, y + 1.6, 93.4)), 1.0)
	poster(4, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(38.52, y + 1.6, 94.6)), 1.0)
	spot("flat_bed", Vector3(46.5, y, 90.6), -90)
	spot("flat_sofa", Vector3(41.9, y, 95.4), 180)
	spot("flat_sofa_b", Vector3(42.9, y, 95.4), 180)
	spot("flat_kitchen", Vector3(40.4, y, 89.7), 180)
	spot("flat_table", Vector3(39.0, y, 91.4), 90)
	spot("flat_table_b", Vector3(40.6, y, 91.4), -90)
	spot("flat_wardrobe", Vector3(45.6, y, 89.6), 180)
	spot("flat_middle", Vector3(45.0, y, 93.6), 0)
	spot("flat_door", Vector3(47.5, y, 95.9), 180)
	spot("flat_pet", Vector3(44.4, y, 94.6), 200)


func _block_g() -> void:  # the park: a pond, paths, a bandstand, the newspaper stand
	var y := KERB + 0.015
	for r: Rect2 in [Rect2(138.4, 84.6, 3.2, 12), Rect2(138.4, 113.4, 3.2, 12), Rect2(112.6, 103.4, 17, 3.2), Rect2(150.4, 103.4, 17, 3.2)]:
		ground(r, y, "trottoir", 3.5, [], Color(1.0, 0.95, 0.88))
	var c := Vector3(140, 0, 105)
	g.solid = Faces.GROUND
	g.fine = 2.0
	for k in 24:  # a ring of paving round the pond
		var a := TAU * k / 24.0
		var b := TAU * (k + 1) / 24.0
		var pts := [Vector2(cos(a), sin(a)) * 10.6, Vector2(cos(b), sin(b)) * 10.6, Vector2(cos(b), sin(b)) * 7.4, Vector2(cos(a), sin(a)) * 7.4]
		pts.reverse()
		var p3 := pts.map(func(q: Vector2) -> Vector3: return c + Vector3(q.x, y + 0.01, q.y))
		if ((p3[1] - p3[0]) as Vector3).cross(p3[3] - p3[0]).y < 0.0:
			p3 = [p3[1], p3[0], p3[3], p3[2]]
		g.face(p3, [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], p3.map(func(q: Vector3) -> Vector2: return Vector2(q.x, q.z) / 3.5), "trottoir", Color(1.0, 0.95, 0.88))
	g.solid = Faces.WALL
	g.fine = Faces.FINE
	g.tube(g.put(c + Vector3(0, KERB, 0)), 0.45, 7.4, 7.4, 24, "blanc", Color(0.95, 0.93, 0.9), 1, false, 4.0)
	for k in 24:  # its rim, its inner side; the water is in sky.gd
		var one := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 24.0)
		var two := Vector3.RIGHT.rotated(Vector3.UP, TAU * (k + 1) / 24.0)
		var high := c + Vector3(0, KERB + 0.45, 0)
		var deep := c + Vector3(0, KERB + 0.03, 0)
		g.face([high + one * 7.4, high + two * 7.4, high + two * 7.1, high + one * 7.1], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], [Vector2(0, 0), Vector2(0.5, 0), Vector2(0.5, 0.1), Vector2(0, 0.1)], "blanc", Color(0.95, 0.93, 0.9))
		g.face([deep + two * 7.1, deep + one * 7.1, high + one * 7.1, high + two * 7.1], [-two, -one, -one, -two], [Vector2(0.5, 0), Vector2(0, 0), Vector2(0, 0.1), Vector2(0.5, 0.1)], "blanc", Color(0.5, 0.82, 0.86))
	g.disc(g.put(c + Vector3(0, KERB + 0.03, 0)), 7.1, 24, "blanc", Color(0.30, 0.62, 0.66), 2.0)
	g.tube(g.put(c + Vector3(0, KERB, 0)), 1.5, 0.5, 0.3, 8, "blanc", Color(0.9, 0.92, 0.95), 1, true)
	g.tube(g.put(c + Vector3(0, KERB + 1.5, 0)), 0.3, 0.3, 1.5, 12, "blanc", Color(0.9, 0.92, 0.95), 1, true)
	g.tube(g.put(c + Vector3(0, KERB + 1.8, 0)), 0.9, 0.18, 0.1, 8, "blanc", Color(0.9, 0.92, 0.95), 1, true)
	g.block(Transform3D(), c + Vector3(0, 0.6, 0), Vector3(12.6, 1.0, 12.6))
	g.lamp(c + Vector3(0, 0.9, 0), Vector2(5, 0), Color(0.4, 0.85, 1.0), 160.0)
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0
		bench(g.put(c + Vector3(cos(a) * 9.6, y, sin(a) * 9.6), rad_to_deg(-a) - 90.0))
	for p: Vector2 in [Vector2(117, 89), Vector2(124, 94), Vector2(130, 88), Vector2(117, 98), Vector2(163, 88), Vector2(155, 91), Vector2(163, 97), Vector2(148, 87), Vector2(116, 112), Vector2(123, 119), Vector2(131, 122), Vector2(150, 121), Vector2(157, 113), Vector2(164, 121)]:
		if rng.randf() < 0.6:
			tree(Vector3(p.x, KERB, p.y), rng.randf_range(4.4, 5.8), rng.randf_range(1.7, 2.4))
		else:
			palm(Vector3(p.x, KERB, p.y), rng.randf_range(5.0, 7.0))
	for e: Array in [[113.2, 84.9, 137.0, 84.9], [143.0, 84.9, 167.0, 84.9], [113.2, 125.2, 134.0, 125.2], [146.0, 125.2, 167.0, 125.2]]:
		hedge(Vector3(e[0], KERB, e[1]), Vector3(e[2], KERB, e[3]), 0.9)
	for p: Vector2 in [Vector2(136.8, 96), Vector2(143.4, 114), Vector2(130, 108.2), Vector2(150, 101.6)]:
		_park_lamp(Vector3(p.x, KERB, p.y))
	more.hoop(Vector3(113.3, KERB, 109.4), 90)
	# the bandstand
	var s := Vector3(158.4, KERB, 105)
	stall(g.put(Vector3(134.6, KERB, 120.8), 90), Board.NEWS, Color(0.3, 0.45, 0.42))
	spot("kiosk", Vector3(136.9, KERB, 120.8), -90)
	spot("park", Vector3(140, KERB, 116.0), 0)
	spot("park_bench", c + Vector3(cos(TAU * 0.5 / 8.0) * 9.6, y, sin(TAU * 0.5 / 8.0) * 9.6), rad_to_deg(-TAU * 0.5 / 8.0) - 90.0)
	spot("park_lawn", Vector3(125, KERB, 114), 0)
	spots["park_east"] = [s, -90.0]


func _park_lamp(p: Vector3) -> void:
	g.tube(g.put(p), 3.0, 0.06, 0.04, 6, "metal", Color(0.2, 0.3, 0.28), 1, false)
	g.mode = Faces.NEON
	g.ball(g.put(p + Vector3.UP * 3.15), 0.2, "tube", WARM.lerp(Color.WHITE, 0.5), 8, 5)
	g.mode = Faces.OUT
	g.lamp(p + Vector3.UP * 3.15, Vector2(0.4, 0), WARM, 150.0)
	g.block(Transform3D(), p + Vector3.UP, Vector3(0.16, 2.0, 0.16))


func _block_u() -> void:  # the university
	building(Rect2(186, 86, 48, 19), 3, "f_fac", Color.WHITE, {"low": 4.6, "streets": "SNEW"})
	var c := Vector3(210, KERB, 105)
	for k in 6:
		column(c + Vector3(-7.5 + k * 3.0, 0.5, 2.6), 5.6, 0.36, Color(0.98, 0.95, 0.88))
	g.box(Transform3D(), c + Vector3(0, 0.25, 2.0), Vector3(18.4, 0.5, 4.4), "blanc", Color(0.94, 0.9, 0.82), 4.0, "xXYZ")
	for k in 3:
		g.solid = Faces.GROUND
		g.box(Transform3D(), c + Vector3(0, 0.42 - k * 0.16 - 0.08, 4.4 + k * 0.4), Vector3(10.0, 0.16, 0.42), "blanc", Color(0.94, 0.9, 0.82), 4.0, "xXYZ")
	g.solid = Faces.WALL
	g.box(Transform3D(), c + Vector3(0, 6.4, 1.7), Vector3(18.8, 0.9, 4.0), "blanc", Color(0.96, 0.92, 0.84), 4.0, "xXYyZ")
	board(Board.FACULTY, g.put(c + Vector3(0, 6.42, 3.7)), 6.4, WARM)
	_door(c + Vector3(-1.0, 0.5, 0.05), 0, Color(0.4, 0.26, 0.18))
	_door(c + Vector3(1.0, 0.5, 0.05), 0, Color(0.4, 0.26, 0.18))
	ground(Rect2(206.5, 110.2, 7, 15.4), KERB + 0.015, "trottoir", 3.5, [], Color(1.0, 0.95, 0.88))
	for p: Vector2 in [Vector2(188, 112), Vector2(196, 118), Vector2(202, 111), Vector2(218, 111), Vector2(225, 118), Vector2(232, 112), Vector2(190, 122), Vector2(231, 122)]:
		tree(Vector3(p.x, KERB, p.y), rng.randf_range(4.6, 6.0), rng.randf_range(1.8, 2.4))
	for x: float in [204.6, 215.4]:
		bench(g.put(Vector3(x, KERB, 117), 90.0 if x < 210 else -90.0))
		_park_lamp(Vector3(x, KERB, 121.5))
		_park_lamp(Vector3(x, KERB, 112.5))
	# the founder, whose name is lost
	var s := g.put(Vector3(222.6, KERB, 121.2))
	g.box(s, Vector3(0, 0.6, 0), Vector3(1.4, 1.2, 1.4), "blanc", Color(0.85, 0.83, 0.8))
	g.tube(s * Transform3D(Basis(), Vector3(0, 1.2, 0)), 1.5, 0.3, 0.24, 8, "metal", Color(0.45, 0.62, 0.55))
	g.ball(s * Transform3D(Basis(), Vector3(0, 2.95, 0)), 0.24, "metal", Color(0.45, 0.62, 0.55))
	for x: float in [-0.14, 0.14]:  # its ears do not lie
		g.tube(s * Transform3D(Basis(Vector3.BACK, -x), Vector3(x, 3.1, 0)), 0.55, 0.07, 0.04, 6, "metal", Color(0.45, 0.62, 0.55))
	spot("faculty", Vector3(210, KERB, 113.6), 0)
	spot("faculty_bench", Vector3(204.6, KERB, 117), 90)
	spot("statue", Vector3(222.6, KERB, 123.4), 180)


func _block_i() -> void:  # Inès's garage, the petrol station, flats behind
	var r := Rect2(252.6, 110, 20, 15.4)
	var holes := {"S": [[256.6, 262.6, 0.0, 3.5], [265.4, 270.8, 0.9, 2.8]]}
	building(r, 1, "f_deco", Color(0.98, 0.86, 0.5), {"low": 4.9, "neon": GOLD, "streets": "SW", "holes": holes})
	board(Board.GARAGE, g.put(Vector3(262.6, 4.35, 125.4)), 8.4, GOLD)
	_garage(r, holes)
	outside()
	# the petrol station
	var c := Vector3(291, KERB, 117.5)
	g.solid = Faces.NONE
	g.box(Transform3D(), c + Vector3(0, 4.7, 0), Vector3(17, 0.5, 10), "blanc", Color(0.98, 0.98, 0.98), 4.0, "xXYyzZ")
	g.box(Transform3D(), c + Vector3(0, 4.7, 5.02), Vector3(17.05, 0.22, 0.06), "blanc", Color(0.9, 0.25, 0.3), 4.0, "xXyYZ")
	g.solid = Faces.WALL
	for x: float in [-6, 6]:
		column(c + Vector3(x, 0, 0), 4.5, 0.22, Color(0.95, 0.95, 0.96))
		g.box(Transform3D(), c + Vector3(x * 0.42, 0.85, 0), Vector3(0.9, 1.6, 0.55), "blanc", Color(0.9, 0.25, 0.3), 2.0)
		g.box(Transform3D(), c + Vector3(x * 0.42, 1.2, 0), Vector3(0.6, 0.4, 0.58), "blanc", Color(0.12, 0.14, 0.16), 2.0, "zZ")
		g.solid = Faces.GROUND
		g.box(Transform3D(), c + Vector3(x * 0.42, 0.05, 0), Vector3(2.4, 0.12, 1.2), "blanc", Color(0.85, 0.85, 0.83))
		g.solid = Faces.WALL
	g.mode = Faces.NEON
	g.solid = Faces.NONE
	for x: float in [-5, 0, 5]:
		g.box(Transform3D(), c + Vector3(x, 4.42, 0), Vector3(1.6, 0.06, 1.6), "tube", Color(0.9, 0.96, 1.0), 2.0, "xXyzZ")
		g.lamp(c + Vector3(x, 4.3, 0), Vector2(1.6, 1.6), Color(0.86, 0.95, 1.0), 190.0)
	g.mode = Faces.OUT
	g.solid = Faces.WALL
	board(Board.STATION, g.put(c + Vector3(0, 5.75, 4.9)), 6.4, RED)
	building(Rect2(282, 105.4, 18, 5.6), 1, "f_deco", Color(0.95, 0.96, 0.98), {"low": 3.9, "streets": "S", "shops": {"S": [5, 15]}})
	building(Rect2(252.6, 84.6, 27, 17), 4, "f_brique", Color(1.0, 0.9, 0.84), {"streets": "NW", "shops": {"N": [12, 1, 4]}})
	building(Rect2(282, 84.6, 25.4, 17), 6, "f_balcon", Color(1.0, 0.86, 0.72), {"neon": MINT, "streets": "NE", "shops": {"N": [2, 13, 8]}})
	board(Board.POST, g.put(Vector3(252.6, 3.1, 93.0), -90), 4.8, GOLD)
	_door(Vector3(252.58, KERB, 93.0), -90, Color(0.2, 0.3, 0.6))
	spot("poste", Vector3(250.8, KERB, 93.0), -90)
	spot("garage", Vector3(259.6, KERB, 128.4), 0)
	spot("station", c + Vector3(0, 0, 3.0), 180)


func _garage(r: Rect2, holes: Dictionary) -> void:
	room("garage", r, 4.5, holes, {"floor": "toit", "floor_m": 6.0, "wall": "atelier", "wall_m": 6.5, "ceiling_c": Color(0.62, 0.64, 0.66), "frame": Color(0.9, 0.7, 0.2)})
	var y := FLOOR
	g.solid = Faces.GROUND
	for x: float in [258.4, 260.8]:  # the ramps of the lift
		g.box(Transform3D(), Vector3(x, y + 0.04, 116.4), Vector3(0.6, 0.08, 5.0), "metal", Color(1.0, 0.85, 0.3), 2.0)
	g.solid = Faces.WALL
	for x: float in [257.2, 262.0]:
		g.box(Transform3D(), Vector3(x, y + 1.7, 116.4), Vector3(0.35, 3.4, 0.4), "metal", Color(1.0, 0.8, 0.25), 2.0)
	counter(g.put(Vector3(268.6, y, 111.2)), 6.4, 0.95, 0.8, "metal", Color(0.75, 0.3, 0.28), Color(0.5, 0.36, 0.26))
	kit.rack(g.put(Vector3(272.2, y, 116.2), -90), 3.0)
	kit.rack(g.put(Vector3(253.0, y, 120.4), 90), 3.0)
	take()
	for k in 4:  # a pile of tyres
		g.tube(g.put(Vector3(270.8, y + k * 0.22, 121.6)), 0.22, 0.34, 0.34, 12, "blanc", Color(0.13, 0.13, 0.14))
		g.tube(g.put(Vector3(270.4, y + k * 0.22, 122.6)), 0.22, 0.34, 0.34, 12, "blanc", Color(0.15, 0.15, 0.16))
	g.block(Transform3D(), Vector3(270.6, y + 0.45, 122.1), Vector3(0.9, 0.9, 1.7))
	for p: Vector2 in [Vector2(259.6, 113.6), Vector2(259.6, 120.4), Vector2(267.6, 114.4), Vector2(267.6, 121.0)]:
		ceiling_lamp(Vector3(p.x, y + 4.5, p.y), Color(0.92, 0.97, 1.0), 110.0, 0.0, 0.42)
	poster(3, Transform3D(Basis(Vector3.UP, PI), Vector3(264.0, y + 1.6, 125.08)), 1.2)
	spot("garage_lift", Vector3(259.6, y, 116.6), 180)
	spot("garage_ines", Vector3(264.4, y, 113.6), 0)
	spot("garage_talk", Vector3(264.4, y, 115.2), 180)


func _block_a() -> void:  # the airport
	var r := Rect2(72, 53, 44, 16.4)
	var holes := {"S": [[91.6, 96.4, 0.0, 3.0], [78.0, 89.6, 0.5, 3.6], [98.4, 110.0, 0.5, 3.6]], "N": [[80.0, 90.0, 0.5, 3.6], [98.0, 108.0, 0.5, 3.6], [93.0, 95.0, 0.0, 2.6]]}
	building(r, 2, "f_bureau", Color(0.95, 0.97, 1.0), {"low": 5.2, "neon": CYAN, "streets": "SNEW", "holes": holes})
	board(Board.AIRPORT, g.put(Vector3(94, 4.55, 69.4)), 9.0, CYAN)
	_terminal(r, holes)
	outside()
	# the tower
	var t := Vector3(126, KERB, 60)
	g.tube(g.put(t), 14.0, 1.9, 1.5, 12, "blanc", Color(0.96, 0.96, 0.98), 5, false, 4.0)
	g.tube(g.put(t + Vector3.UP * 14.0), 0.5, 1.5, 3.0, 12, "blanc", Color(0.9, 0.92, 0.95), 1, false)
	g.mode = Faces.NEON
	g.tube(g.put(t + Vector3.UP * 14.5), 1.9, 3.0, 3.3, 12, "f_bureau", Color.WHITE, 1, false, 6.0)
	g.mode = Faces.OUT
	g.tube(g.put(t + Vector3.UP * 16.4), 0.4, 3.5, 3.2, 12, "blanc", Color(0.9, 0.3, 0.3))
	g.disc(Transform3D(Basis(Vector3.RIGHT, PI), t + Vector3.UP * 16.4), 3.5, 12, "blanc", Color(0.9, 0.3, 0.3))
	g.tube(g.put(t + Vector3.UP * 16.8), 2.4, 0.06, 0.04, 5, "metal", Color(0.8, 0.8, 0.82))
	g.block(Transform3D(), t + Vector3.UP * 2.0, Vector3(3.4, 4.0, 3.4))
	building(Rect2(138, 32, 28, 20), 1, "f_tole", Color(0.8, 0.9, 1.0), {"low": 7.5, "streets": "SW"})
	_plane_parked(g.put(Vector3(96, KERB, 40.5), 90))
	for k in 7:  # the runway's marks
		g.solid = Faces.NONE
		g.box(Transform3D(), Vector3(36 + k * 15.0, KERB + 0.02, 31.4), Vector3(7.0, 0.01, 0.4), "blanc", Color(0.92, 0.92, 0.9), 4.0, "Y")
		g.solid = Faces.WALL
	fence(Vector3(28.4, KERB, 28.4), Vector3(167.6, KERB, 28.4))
	fence(Vector3(28.4, KERB, 28.4), Vector3(28.4, KERB, 54.0))
	fence(Vector3(28.4, KERB, 54.0), Vector3(71.8, KERB, 54.0))
	fence(Vector3(116.2, KERB, 54.0), Vector3(167.6, KERB, 54.0))
	fence(Vector3(167.6, KERB, 28.4), Vector3(167.6, KERB, 54.0))
	for k in 12:  # the car park
		g.solid = Faces.NONE
		g.box(Transform3D(), Vector3(32 + k * 3.0, KERB + 0.02, 60.0), Vector3(0.12, 0.01, 5.0), "blanc", Color(0.95, 0.95, 0.92), 4.0, "Y")
		g.solid = Faces.WALL
	for k: int in [1, 3, 4, 8]:
		parked.append([Vector3(33.5 + k * 3.0, KERB, 60.0), [0.0, 180.0][k % 2], ["berline", "break"][k % 2], ["#c9ced6", "#2f5d8a", "#a33b3b", "#e8e2d2"][k % 4]])
	for p: Vector2 in [Vector2(76, 69.6), Vector2(84, 69.6), Vector2(104, 69.6), Vector2(112, 69.6)]:
		palm(Vector3(p.x, KERB, p.y - 0.0 + 0.0), 6.0)
	for p: Vector2 in [Vector2(120.6, 66.0), Vector2(146, 64), Vector2(156, 60)]:
		palm(Vector3(p.x, KERB, p.y), rng.randf_range(5.4, 7.0))
	hedge(Vector3(124, KERB, 69), Vector3(166, KERB, 69), 0.8, true)
	spot("airport", Vector3(94, KERB, 71.4), 0)
	spot("plane", Vector3(96, KERB, 45.6), 180)


func _plane_parked(xf: Transform3D) -> void:  # its nose towards +z of its frame
	var white := Color(0.97, 0.98, 1.0)
	var lie := xf * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 2.5, -9))  # the tube's y is the plane's z
	g.solid = Faces.NONE
	g.tube(lie, 15.0, 1.5, 1.5, 14, "blanc", white, 5, false, 3.0)
	g.tube(lie * Transform3D(Basis(), Vector3(0, 15, 0)), 3.0, 1.5, 0.35, 14, "blanc", white, 3, true)
	g.tube(lie * Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO), 5.5, 1.5, 0.3, 14, "blanc", white, 3, true)
	for s: float in [-1.0, 1.0]:  # wings, tail, engines
		var wing := xf * Transform3D(Basis(Vector3.UP, s * 0.42), Vector3(s * 1.0, 1.9, 0))
		g.box(wing, Vector3(s * 4.8, 0, -1.2), Vector3(9.6, 0.22, 2.6), "blanc", Color(0.86, 0.9, 0.94), 3.0, "xXyYzZ")
		var fin := xf * Transform3D(Basis(Vector3.UP, s * 0.5), Vector3(s * 0.4, 3.2, -12.6))
		g.box(fin, Vector3(s * 1.9, 0, 0), Vector3(3.8, 0.16, 1.4), "blanc", Color(1.0, 0.4, 0.6), 3.0, "xXyYzZ")
		g.tube(xf * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(s * 4.2, 1.25, -2.4)), 2.6, 0.62, 0.5, 12, "metal", Color(0.9, 0.92, 0.95), 1, false)
		g.disc(xf * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(s * 4.2, 1.25, 0.2)), 0.5, 12, "metal", Color(0.24, 0.26, 0.3))
		g.disc(xf * Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(s * 4.2, 1.25, -2.4)), 0.62, 12, "metal", Color(0.24, 0.26, 0.3))
		g.mode = Faces.NEON
		for k in 9:
			g.box(xf * Transform3D(Basis(Vector3.BACK, s * PI / 14.0), Vector3(s * 1.42, 2.85, 4.2 - k * 1.3)), Vector3.ZERO, Vector3(0.03, 0.34, 0.3), "tube", Color(0.55, 0.7, 0.85), 1.0, "X" if s > 0.0 else "x")
		g.mode = Faces.OUT
		g.box(xf, Vector3(s * 1.4, 0.5, -2.6), Vector3(0.3, 1.0, 0.8), "blanc", Color(0.12, 0.12, 0.13))
		g.box(xf, Vector3(s * 1.4, 1.42, -2.6), Vector3(0.14, 0.9, 0.14), "metal", Color(0.6, 0.62, 0.66), 1.0, "xXzZ")  # its leg
	var tail := xf * Transform3D(Basis(Vector3.RIGHT, -0.45), Vector3(0, 3.6, -12.4))
	g.box(tail, Vector3(0, 1.5, 0), Vector3(0.2, 3.6, 2.0), "blanc", Color(1.0, 0.4, 0.6), 3.0, "xXYzZ")
	g.box(xf, Vector3(0, 0.5, 5.6), Vector3(0.3, 1.0, 0.7), "blanc", Color(0.12, 0.12, 0.13))
	g.box(xf, Vector3(0, 1.02, 5.6), Vector3(0.14, 0.3, 0.14), "metal", Color(0.6, 0.62, 0.66), 1.0, "xXzZ")
	g.solid = Faces.WALL
	g.block(xf, Vector3(0, 1.2, -2), Vector3(3.0, 2.4, 20.0))


func _terminal(r: Rect2, holes: Dictionary) -> void:
	room("airport", r, 4.8, holes, {"floor": "terrazzo", "floor_m": 5.0, "wall": "blanc", "wall_c": Color(0.86, 0.94, 0.97), "ceiling_c": Color(0.96, 0.97, 0.98), "frame": Color(0.4, 0.5, 0.58)})
	var y := FLOOR
	counter(g.put(Vector3(102.6, y, 62.0), 180.0 - 90.0), 7.0, 1.1, 0.8, "lambris", Color(0.6, 0.85, 0.9), Color(0.95, 0.95, 0.96))
	for k in 3:
		for s: float in [-1.0, 1.0]:
			var p := g.put(Vector3(78.4 + k * 4.6, y, 60.4 + s * 0.42), 0.0 if s > 0 else 180.0)
			for q in 4:
				g.box(p, Vector3(-1.05 + q * 0.7, 0.42, 0), Vector3(0.6, 0.08, 0.52), "blanc", Color(0.95, 0.55, 0.3))
				g.box(p, Vector3(-1.05 + q * 0.7, 0.72, -0.26), Vector3(0.6, 0.55, 0.06), "blanc", Color(0.95, 0.55, 0.3))
			g.box(p, Vector3(0, 0.35, 0), Vector3(2.7, 0.06, 0.1), "metal", Color(0.6, 0.62, 0.66))
			for x: float in [-1.05, 1.05]:
				g.box(p, Vector3(x, 0.19, 0), Vector3(0.07, 0.38, 0.34), "metal", Color(0.6, 0.62, 0.66), 1.0, "xXzZ")
			g.block(p, Vector3(0, 0.45, 0), Vector3(2.8, 0.9, 0.6))
	g.box(Transform3D(), Vector3(94, y + 3.5, 57.0), Vector3(5.4, 2.0, 0.24), "blanc", Color(0.1, 0.12, 0.16), 2.0, "xXyYzZ")
	g.mode = Faces.SELF
	g.quad(Vector3(91.45, y + 2.6, 57.14), Vector3(5.1, 0, 0), Vector3(0, 1.8, 0), "ecrans", Vector2(0.505, 0.48), Vector2(0.995, 0.02))
	g.mode = Faces.IN
	for x: float in [91.6, 96.4]:
		g.bar(Vector3(x, y + 4.5, 57.0), Vector3(x, y + 4.8, 57.0), 0.05, "metal", Color(0.6, 0.6, 0.62))
	for p: Vector2 in [Vector2(80, 57.6), Vector2(94, 60.6), Vector2(108, 57.6), Vector2(80, 65), Vector2(94, 66), Vector2(108, 65)]:
		ceiling_lamp(Vector3(p.x, y + 4.8, p.y), Color(0.95, 0.98, 1.0), 118.0, 0.0, 0.6)
	poster(4, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(72.32, y + 2.0, 60.0)), 1.8)
	spot("airport_desk", Vector3(101.2, y, 62.0), 90)
	spot("airport_agent", Vector3(103.8, y, 62.0), -90)
	spot("airport_gate", Vector3(94.0, y, 55.0), 180)
	spot("airport_hall", Vector3(92.0, y, 64.4), 0)


func _block_n() -> void:  # Néotronique: offices, warehouses, containers
	building(Rect2(184, 55, 21, 14.4), 6, "f_bureau", Color(0.8, 0.92, 0.95), {"neon": MINT, "streets": "SEWN"})
	board(Board.NEOTRONIQUE, g.put(Vector3(194.5, 4.6, 69.4)), 7.6, MINT)
	_door(Vector3(194.5, KERB, 69.42), 0, Color(0.2, 0.3, 0.32))
	var holes := {"S": [[214.2, 217.8, 0.0, 3.4]]}
	building(Rect2(210, 44, 27, 14), 1, "f_tole", Color(0.86, 1.0, 0.96), {"low": 7.0, "streets": "SW", "holes": holes})
	board(Board.DEPOT, g.put(Vector3(216.0, 4.4, 58.0)), 5.6, GOLD)
	more.hideout(Rect2(210, 44, 13, 14), holes)
	building(Rect2(184, 29, 22, 17), 1, "f_tole", Color(1.0, 0.95, 0.86), {"low": 7.0, "streets": "SE"})
	building(Rect2(211, 29, 26, 11), 1, "f_tole", Color(0.92, 0.92, 1.0), {"low": 6.0, "streets": "S"})
	for x: float in [224.0, 231.0]:  # loading doors
		g.box(Transform3D(), Vector3(x, 1.9, 58.03), Vector3(4.0, 3.6, 0.08), "f_tole", Color(0.95, 0.72, 0.3), 1.6, "xXYZ")
	var k := 0
	for p: Array in [[215.0, 65.6, 0.0], [215.0, 65.6, 0.0, 2.6], [223.0, 64.0, 90.0], [230.0, 65.6, 0.0], [230.6, 62.4, 4.0], [209.0, 50.0, 90.0]]:
		container(g.put(Vector3(p[0], KERB + (p[3] if p.size() > 3 else 0.0), p[1]), p[2]), [Color(0.85, 0.35, 0.3), Color(0.3, 0.55, 0.75), Color(0.4, 0.7, 0.5), Color(0.92, 0.72, 0.3)][k % 4])
		k += 1
	fence(Vector3(207.0, KERB, 69.5), Vector3(218.0, KERB, 69.5))
	fence(Vector3(226.0, KERB, 69.5), Vector3(237.6, KERB, 69.5))
	fence(Vector3(237.6, KERB, 28.4), Vector3(237.6, KERB, 69.5))
	fence(Vector3(182.4, KERB, 28.4), Vector3(237.6, KERB, 28.4))
	street_lamp(Vector3(220.0, KERB, 60.4), 0, Color(0.8, 0.95, 1.0))
	street_lamp(Vector3(208.0, KERB, 41.5), 90, Color(0.8, 0.95, 1.0))
	spot("neotronique", Vector3(194.5, KERB, 71.2), 0)
	spot("warehouse", Vector3(224.0, KERB, 60.6), 0)
	spot("crate", Vector3(219.4, KERB, 62.8), 20)
	spot("dock", Vector3(222.0, KERB, 69.0), 0)


func _block_b() -> void:  # the Brigade Anti-Robots and its pound
	building(Rect2(254, 51, 36, 18.4), 3, "f_brique", Color(0.72, 0.8, 0.98), {"low": 4.6, "neon": Color(0.3, 0.5, 1.0), "streets": "SWE", "plain": true})
	board(Board.BRIGADE, g.put(Vector3(272, 3.95, 69.4)), 9.0, Color(0.4, 0.6, 1.0))
	_door(Vector3(272, KERB, 69.42), 0, Color(0.2, 0.28, 0.5))
	for x: float in [259.0, 265.0, 279.0, 285.0]:
		g.box(Transform3D(), Vector3(x, 1.7, 69.44), Vector3(4.2, 3.2, 0.08), "f_tole", Color(0.55, 0.66, 0.95), 1.6, "xXYZ")
	for x: float in [294.0, 299.0, 304.0]:
		parked.append([Vector3(x, KERB, 60.0), 180.0, "bar", "#f2f4f8"])
	fence(Vector3(252.4, KERB, 28.4), Vector3(307.6, KERB, 28.4))
	fence(Vector3(252.4, KERB, 47.6), Vector3(307.6, KERB, 47.6))
	fence(Vector3(307.6, KERB, 28.4), Vector3(307.6, KERB, 47.6))
	fence(Vector3(252.4, KERB, 28.4), Vector3(252.4, KERB, 34.0))
	fence(Vector3(252.4, KERB, 41.0), Vector3(252.4, KERB, 47.6))
	for z: float in [34.0, 41.0]:
		g.box(Transform3D(), Vector3(252.4, 2.1, z), Vector3(0.3, 4.0, 0.3), "metal", Color(0.4, 0.45, 0.6))
	board(Board.POUND, g.put(Vector3(252.3, 4.6, 37.5), -90), 6.6, Color(0.7, 0.8, 1.0), true)
	for p: Array in [[262.0, 32.0, 90.0, "berline", "#7d6a55"], [267.0, 32.6, 86.0, "break", "#55707d"], [272.0, 32.0, 95.0, "berline", "#6d4a4a"], [297.0, 43.0, 0.0, "camionnette", "#8d8d86"], [288.0, 43.6, 4.0, "break", "#4d5d49"]]:
		parked.append([Vector3(p[0], KERB, p[1]), p[2], p[3], p[4]])
	# the cage where the "suspects" wait
	for e: Array in [[278, 30, 286, 30], [278, 36, 286, 36], [278, 30, 278, 36], [286, 30, 286, 36]]:
		fence(Vector3(e[0], KERB, e[1]), Vector3(e[2], KERB, e[3]), 2.6)
	container(g.put(Vector3(302, KERB, 33), 90), Color(0.5, 0.55, 0.8))
	street_lamp(Vector3(274.0, KERB, 40.0), 0, Color(0.8, 0.9, 1.0))
	street_lamp(Vector3(300.0, KERB, 40.0), 180, Color(0.8, 0.9, 1.0))
	spot("brigade", Vector3(272, KERB, 71.4), 0)
	spot("pound", Vector3(256.0, KERB, 37.5), -90)
	spot("pound_cage", Vector3(282.0, KERB, 33.0), 0)
	spot("pound_gate", Vector3(282.0, KERB, 37.6), 180)


func _beach() -> void:  # the promenade, the sand, the pier and its wheel, the stage of the festival
	var x := 24.0
	while x < 316.0:  # palms along the promenade
		if absf(x - 140.0) > 8.0:
			palm(Vector3(x, KERB, 184.6), rng.randf_range(6.4, 8.2))
		x += 10.5
	x = 29.0
	var k := 0
	while x < 312.0:
		bench(g.put(Vector3(x, KERB, 193.4), 180.0 if k % 2 == 0 else 0.0), [Color(0.95, 0.6, 0.65), Color(0.5, 0.82, 0.84), Color(0.98, 0.85, 0.5)][k % 3])
		if k % 3 == 1:
			bin(Vector3(x + 2.0, KERB, 193.6))
		x += 13.0
		k += 1
	for q in 11:
		_park_lamp(Vector3(18.0 + q * 28.0 + 8.0, KERB, 190.0) if q != 4 else Vector3(150.0, KERB, 190.0))
	# parasols on the sand
	var colors := [Color(1.0, 0.42, 0.5), Color(0.25, 0.72, 0.8), Color(1.0, 0.78, 0.3), Color(0.6, 0.45, 0.9)]
	for n in 26:
		var p := Vector3(30.0 + n * 10.6 + rng.randf_range(-2, 2), 0, rng.randf_range(203.0, 214.0))
		if absf(p.x - 140.0) < 11.0 or (p.x > 190.0 and p.x < 226.0) or absf(p.x - 166.5) < 7.0 and p.z < 206.0 or p.x < 74.0 and p.z < 206.0 or p.x > 236.0 and p.z < 206.0:
			continue
		p.y = sand(p.z)
		parasol(p, colors[n % 4])
	stall(g.put(Vector3(118, sand(199.4), 199.4), 0), Board.PARASOLS, Color(0.98, 0.9, 0.65))
	for p: Vector2 in [Vector2(70, 207), Vector2(176, 207), Vector2(262, 207)]:  # lifeguards' huts
		_hut(g.put(Vector3(p.x, sand(p.y), p.y)), colors[int(p.x) % 4])
	# the pier
	g.solid = Faces.GROUND
	ground(Rect2(133, 194.6, 14, 1.6), 0.24, "planches", 4.0)
	ground(Rect2(133, 196, 14, 62), 0.42, "planches", 4.0)
	ground(Rect2(127, 238, 6, 20), 0.42, "planches", 4.0)
	ground(Rect2(147, 238, 6, 20), 0.42, "planches", 4.0)
	wall(2, 194.6, -1, 133, 147, 0.0, 0.24, "planches", Color.WHITE, Vector2(4, 4))
	wall(2, 196.0, -1, 133, 147, 0.2, 0.42, "planches", Color.WHITE, Vector2(4, 4))
	g.solid = Faces.WALL
	for e: Array in [[0, 133.0, -1, 194.6, 238.0], [0, 147.0, 1, 194.6, 238.0], [0, 127.0, -1, 238.0, 258.0], [0, 153.0, 1, 238.0, 258.0], [2, 258.0, 1, 127.0, 153.0], [2, 238.0, -1, 127.0, 133.0], [2, 238.0, -1, 147.0, 153.0]]:
		wall(e[0], e[1], e[2], e[3], e[4], -0.1, 0.42, "planches", Color(0.8, 0.75, 0.7), Vector2(4, 4))
	for z in range(202, 258, 7):
		for px: float in [134.0, 146.0]:
			g.tube(g.put(Vector3(px, -4.0, z)), 4.0, 0.22, 0.22, 7, "bois", Color(0.55, 0.48, 0.44), 1, false)
	for e: Array in [[133.1, 198.0, 133.1, 238.0], [146.9, 198.0, 146.9, 238.0], [133.1, 238.1, 127.1, 238.1], [146.9, 238.1, 152.9, 238.1], [127.1, 238.1, 127.1, 257.9], [152.9, 238.1, 152.9, 257.9], [127.1, 257.9, 152.9, 257.9]]:
		rail(Vector3(e[0], 0.42, e[1]), Vector3(e[2], 0.42, e[3]))
	for z in range(202, 240, 12):
		_park_lamp(Vector3(134.2, 0.42, z))
		_park_lamp(Vector3(145.8, 0.42, z + 6))
	stall(g.put(Vector3(135.4, 0.42, 212), 90), Board.ICE, Color(0.98, 0.7, 0.78))
	for s: float in [-1.0, 1.0]:  # what holds the wheel (the wheel itself turns: see town.gd)
		g.bar(Vector3(140 + s * 3.4, 0.42, 252.6), Vector3(140, 12.4, 249.6), 0.35, "metal", Color(0.95, 0.96, 1.0))
		g.bar(Vector3(140 + s * 3.4, 0.42, 244.4), Vector3(140, 12.4, 247.4), 0.35, "metal", Color(0.95, 0.96, 1.0))
	g.box(Transform3D(), Vector3(140, 0.62, 248.5), Vector3(4.6, 0.4, 3.4), "planches", Color.WHITE, 2.0)
	g.block(Transform3D(), Vector3(140, 1.6, 248.5), Vector3(4.6, 2.0, 3.0))
	# the stage of the festival
	var c := Vector3(208, sand(206), 206)
	g.box(Transform3D(), c + Vector3(0, 0.6, 0), Vector3(16, 1.4, 8), "planches", Color.WHITE, 4.0)
	for p: Vector2 in [Vector2(-7.6, -3.6), Vector2(7.6, -3.6), Vector2(-7.6, 3.6), Vector2(7.6, 3.6)]:
		g.box(Transform3D(), c + Vector3(p.x, 3.6, p.y), Vector3(0.35, 6.4, 0.35), "metal", Color(0.7, 0.72, 0.78), 2.0, "xXzZ")
	g.solid = Faces.NONE
	g.box(Transform3D(), c + Vector3(0, 6.9, 0), Vector3(16.4, 0.4, 8.4), "blanc", Color(0.25, 0.14, 0.4), 4.0, "xXyYzZ")
	g.box(Transform3D(), c + Vector3(0, 4.0, 3.5), Vector3(15.0, 5.4, 0.1), "blanc", Color(0.3, 0.12, 0.45), 4.0, "zZ")
	g.mode = Faces.NEON
	for q in 6:
		g.box(Transform3D(), c + Vector3(-6.25 + q * 2.5, 6.6, -3.9), Vector3(0.5, 0.3, 0.3), "tube", [PINK, CYAN, GOLD][q % 3], 1.0, "xXyzZ")
		g.lamp(c + Vector3(-6.25 + q * 2.5, 6.3, -3.6), Vector2(0.4, 0.4), [PINK, CYAN, GOLD][q % 3], 120.0, Vector3(0, -1, 0.35))
	g.quad(c + Vector3(3.0, 1.9, 3.43), Vector3(-6.0, 0, 0), Vector3(0, 4.4, 0), "ecrans", Vector2(0.01, 0.49), Vector2(0.49, 0.01))
	g.mode = Faces.OUT
	g.solid = Faces.WALL
	for s: float in [-1.0, 1.0]:
		g.box(Transform3D(), c + Vector3(s * 9.2, 1.4, -2.6), Vector3(1.6, 2.8, 1.4), "blanc", Color(0.12, 0.12, 0.14), 2.0)
	stairs(c + Vector3(10.0, -0.02, 2.0), c + Vector3(8.0, 1.3, 2.0), 1.6, "planches")
	spot("beach", Vector3(100, sand(205), 205), 0)
	spot("beach_sit", Vector3(104, sand(213), 213), 0)
	spot("pier", Vector3(140, 0.42, 204), 0)
	spot("pier_wheel", Vector3(140, 0.42, 243.0), 0)
	spot("pier_mime", Vector3(137.5, KERB, 190.6), 180)
	spot("ice", Vector3(138.2, 0.42, 212), -90)
	spot("stage", c + Vector3(0, 1.3, -1.0), 180)
	spot("stage_front", Vector3(208, sand(199), 199), 0)
	signs.append(["wheel", Vector3(140, 12.4, 248.5)])
	more.gym()
	more.ramp(Vector3(56.0, sand(201.0) + 0.02, 201.0), -90, "tremplin1")
	more.ramp(Vector3(268.0, sand(201.0) + 0.02, 201.0), 90, "tremplin2")
	more.ramp(Vector3(56.0, KERB + 0.02, 44.0), -90, "tremplin3")
	more.ramp(Vector3(264.0, KERB + 0.02, 37.8), -90, "tremplin4")
	spot("peche1", Vector3(133.7, 0.42, 224.0), -90)
	spot("peche2", Vector3(146.3, 0.42, 230.0), 90)
	spot("peche3", Vector3(132.0, 0.42, 257.2), 0)


static func sand(z: float) -> float:  # how high the beach is
	return lerpf(KERB - 0.04, -1.5, clampf((z - 196.0) / 36.0, 0.0, 1.0))


func _hut(xf: Transform3D, color: Color) -> void:
	for p: Vector2 in [Vector2(-1.2, -1.0), Vector2(1.2, -1.0), Vector2(1.2, 1.0), Vector2(-1.2, 1.0)]:
		g.box(xf, Vector3(p.x, 0.8, p.y), Vector3(0.16, 1.8, 0.16), "blanc", Color(0.95, 0.95, 0.95), 1.0, "xXzZ")
	g.box(xf, Vector3(0, 1.75, 0), Vector3(3.4, 0.14, 2.9), "planches", Color.WHITE, 2.0, "xXyYzZ")
	g.box(xf, Vector3(0, 2.75, -0.2), Vector3(2.4, 1.9, 1.9), "planches", color, 2.0)
	g.box(xf, Vector3(0, 3.8, 0), Vector3(3.0, 0.16, 2.9), "blanc", color.lerp(Color.WHITE, 0.6), 2.0, "xXyYzZ")
	g.box(xf, Vector3(0, 2.85, 0.745), Vector3(1.2, 1.0, 0.04), "blanc", Color(0.3, 0.45, 0.55), 1.0, "Z")
	g.block(xf, Vector3(0, 0.9, 0), Vector3(2.7, 1.8, 2.3))


# --- streets, grounds, quays ---

func _is_road(c: int, r: int) -> bool:
	return tile(c, r) == "="


func _streets() -> void:
	for r in MAP.size():
		for c in MAP[r].length():
			if _is_road(c, r):
				_road(c, r)


func _road(c: int, r: int) -> void:
	var o := Vector3(c * T, 0, r * T)
	var open := {"N": _is_road(c, r - 1), "S": _is_road(c, r + 1), "W": _is_road(c - 1, r), "E": _is_road(c + 1, r)}
	var far := T - SIDE
	g.solid = Faces.GROUND
	var straight: bool = open.N and open.S and not open.W and not open.E or open.W and open.E and not open.N and not open.S
	if straight and open.N:
		g.quad(o + Vector3(SIDE, 0, T), Vector3(far - SIDE, 0, 0), Vector3(0, 0, -T), "route", Vector2(SIDE / T, 1), Vector2(far / T, 0))
	elif straight:
		var up := [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]
		g.face([o + Vector3(0, 0, far), o + Vector3(T, 0, far), o + Vector3(T, 0, SIDE), o + Vector3(0, 0, SIDE)], up,
			[Vector2(far / T, 0), Vector2(far / T, 1), Vector2(SIDE / T, 1), Vector2(SIDE / T, 0)], "route")
	else:
		var arms := [Rect2(SIDE, SIDE, far - SIDE, far - SIDE)]
		if open.N: arms.append(Rect2(SIDE, 0, far - SIDE, SIDE))
		if open.S: arms.append(Rect2(SIDE, far, far - SIDE, SIDE))
		if open.W: arms.append(Rect2(0, SIDE, SIDE, far - SIDE))
		if open.E: arms.append(Rect2(far, SIDE, SIDE, far - SIDE))
		for a: Rect2 in arms:
			g.quad(o + Vector3(a.position.x, 0, a.end.y), Vector3(a.size.x, 0, 0), Vector3(0, 0, -a.size.y), "carrefour", Vector2(a.position.x, a.end.y) / T, Vector2(a.end.x, a.position.y) / T)
	# the pavement: the corners, and the sides without a road
	var cuts := [0.0, SIDE, far, T]
	var paved := func(i: int, j: int) -> bool:
		if i < 0 or j < 0 or i > 2 or j > 2:
			return true
		if i == 1 and j == 1:
			return false
		if i != 1 and j != 1:
			return true
		return not (open.N if j == 0 else open.S if j == 2 else open.W if i == 0 else open.E)
	for i in 3:
		for j in 3:
			if not paved.call(i, j):
				continue
			var a := Vector2(cuts[i], cuts[j])
			var b := Vector2(cuts[i + 1], cuts[j + 1])
			var at := o + Vector3(a.x, KERB, b.y)
			g.quad(at, Vector3(b.x - a.x, 0, 0), Vector3(0, 0, a.y - b.y), "trottoir", Vector2(at.x, at.z) / 3.5, Vector2(at.x + b.x - a.x, at.z + a.y - b.y) / 3.5)
			var fine := g.fine
			g.fine = 0.0
			var kerb := Color(0.86, 0.84, 0.82)
			if i < 2 and not paved.call(i + 1, j):
				wall(0, o.x + b.x, 1, o.z + a.y, o.z + b.y, 0, KERB, "blanc", kerb)
			if i > 0 and not paved.call(i - 1, j):
				wall(0, o.x + a.x, -1, o.z + a.y, o.z + b.y, 0, KERB, "blanc", kerb)
			if j < 2 and not paved.call(i, j + 1):
				wall(2, o.z + b.y, 1, o.x + a.x, o.x + b.x, 0, KERB, "blanc", kerb)
			if j > 0 and not paved.call(i, j - 1):
				wall(2, o.z + a.y, -1, o.x + a.x, o.x + b.x, 0, KERB, "blanc", kerb)
			g.fine = fine
	g.solid = Faces.WALL
	# lamps on one side then the other, palms on the avenues, a few parked cars
	if straight:
		var along := c if open.W else r
		var left := along % 2 == 0
		var p := Vector2(SIDE - 0.45 if left else far + 0.45, T / 2.0)
		if open.W:
			p = Vector2(p.y, p.x)
		street_lamp(o + Vector3(p.x, KERB, p.y), (90.0 if left else -90.0) if open.N else (0.0 if left else 180.0))
		if r == 12 or c == 7 or c == 17:
			for s: float in [3.5, 10.5]:
				var q := Vector2(SIDE - 0.5 if not left else far + 0.5, s)
				if open.W:
					q = Vector2(q.y, q.x)
				if not (r == 12 and c in [9, 10]):
					palm(o + Vector3(q.x, KERB, q.y), rng.randf_range(5.6, 7.4))
	elif (c + r) % 3 == 0:
		var h := g.put(o + Vector3(1.9, KERB, 1.0))  # a hydrant
		g.tube(h, 0.55, 0.12, 0.1, 7, "blanc", Color(0.92, 0.75, 0.2))
		g.ball(h * Transform3D(Basis(), Vector3(0, 0.55, 0)), 0.12, "blanc", Color(0.92, 0.75, 0.2), 7, 3, 0.0)


func _grounds() -> void:
	var fine := {"a": 2.0, "g": 2.0, "u": 2.0}
	for letter: String in ["a", "n", "b", "f", "g", "u", "i", "c", "k", "p", "h"]:
		var r := block_rect(letter)
		if letter == "p":
			r = Rect2(182, 140, 56, 28)
		g.fine = fine.get(letter, Faces.FINE)
		match letter:
			"a", "n", "b", "i":
				ground(r, KERB, "toit", 7.0, footprints, Color(0.92, 0.92, 0.95))
			"g", "u":
				ground(r, KERB, "herbe", 5.0, footprints)
			"f":
				ground(r, KERB, "terrazzo", 5.0, footprints, Color(1.0, 0.94, 0.9))
			_:
				ground(r, KERB, "trottoir", 3.5, footprints, Color(0.95, 0.93, 0.92))
	g.fine = 2.0
	ground(Rect2(14, 182, 308, 14), KERB, "planches", 4.0)
	# the sand goes down to the sea, and under it
	g.solid = Faces.GROUND
	g.fine = 1.0
	for c in range(1, 23):
		for z: float in [196.0, 205.0, 214.0, 223.0, 232.0]:
			var a := Vector3(c * T, sand(z), z)
			var b := Vector3(c * T, sand(z + 9.0) if z < 232.0 else -4.0, z + 9.0)
			g.quad(b, Vector3(T, 0, 0), a - b, "sable", Vector2(b.x, b.z) / 7.0, Vector2(b.x + T, a.z) / 7.0)
	g.fine = 0.0
	wall(2, 196.0, 1, 14, 322, sand(196.0) - 0.02, KERB, "planches", Color.WHITE, Vector2(4, 4))
	g.solid = Faces.WALL
	g.fine = Faces.FINE


# The sea wall all round, a bridge that never opens, and what keeps everyone out of the water.
func _quays() -> void:
	var pale := Color(0.94, 0.9, 0.86)
	g.fine = 1.0
	for e: Array in [[0, 14.0, -1, 14.0, 196.0], [0, 322.0, 1, 14.0, 196.0], [2, 14.0, -1, 14.0, 322.0]]:
		wall(e[0], e[1], e[2], e[3], e[4], -3.0, KERB, "f_mur", Color(0.7, 0.68, 0.7), Vector2(7, 7))
	g.box(Transform3D(), Vector3(168, KERB + 0.35, 14.2), Vector3(308, 0.7, 0.4), "blanc", pale, 4.0)
	g.box(Transform3D(), Vector3(321.8, KERB + 0.35, 105.2), Vector3(0.4, 0.7, 181.6), "blanc", pale, 4.0)
	g.box(Transform3D(), Vector3(14.2, KERB + 0.35, 70.2), Vector3(0.4, 0.7, 111.6), "blanc", pale, 4.0)
	g.box(Transform3D(), Vector3(14.2, KERB + 0.35, 168.0), Vector3(0.4, 0.7, 56), "blanc", pale, 4.0)
	g.fine = Faces.FINE
	# the bridge
	g.solid = Faces.GROUND
	ground(Rect2(-22, 126, 36, 14), KERB, "toit", 7.0)
	g.solid = Faces.WALL
	for z: float in [126.2, 139.8]:
		g.box(Transform3D(), Vector3(-4, KERB + 0.45, z), Vector3(36, 0.9, 0.35), "blanc", pale, 4.0)
		wall(2, z + (-0.2 if z < 130 else 0.2), -1 if z < 130 else 1, -22, 14, -1.2, KERB, "f_mur", Color(0.7, 0.68, 0.7), Vector2(7, 7))
	wall(0, -22.0, -1, 126, 140, -1.2, KERB, "f_mur", Color(0.7, 0.68, 0.7), Vector2(7, 7))
	for k in 4:
		g.box(Transform3D(), Vector3(9.0, 0.75, 127.9 + k * 3.4), Vector3(0.3, 0.9, 3.0), "blanc", [Color(0.95, 0.4, 0.15), Color(0.97, 0.97, 0.95)][k % 2], 2.0, "xXyYzZ")
		for s: float in [-1.1, 1.1]:
			g.box(Transform3D(), Vector3(9.0, 0.24, 127.9 + k * 3.4 + s), Vector3(0.5, 0.2, 0.16), "metal", Color(0.3, 0.3, 0.33))
	board(Board.BRIDGE, g.put(Vector3(9.0, 3.2, 133.0), 90), 7.6, GOLD)
	for z: float in [129.6, 136.4]:
		g.box(Transform3D(), Vector3(8.9, 1.2, z), Vector3(0.16, 2.6, 0.16), "metal", Color(0.6, 0.6, 0.62))
	spot("bridge", Vector3(12.6, KERB, 133.0), 90)
	# invisible: the edge of the water
	g.block(Transform3D(), Vector3(73.5, 0.5, 227.5), Vector3(119, 4, 1))
	g.block(Transform3D(), Vector3(234.5, 0.5, 227.5), Vector3(175, 4, 1))
	g.block(Transform3D(), Vector3(14.0, 0.5, 212), Vector3(0.6, 4, 32))
	g.block(Transform3D(), Vector3(322.0, 0.5, 212), Vector3(0.6, 4, 32))
	for z: float in [14.0]:
		g.block(Transform3D(), Vector3(168, 1.6, z), Vector3(308, 3.2, 0.5))
	g.block(Transform3D(), Vector3(322.0, 1.6, 105), Vector3(0.5, 3.2, 182))
	g.block(Transform3D(), Vector3(14.0, 1.6, 70), Vector3(0.5, 3.2, 112))
	g.block(Transform3D(), Vector3(14.0, 1.6, 168), Vector3(0.5, 3.2, 56))
	for e: Array in [[Vector3(113.8, KERB, 167.44), 0], [Vector3(90.6, KERB, 69.44), 0], [Vector3(281.0, KERB, 167.44), 0], [Vector3(97.44, KERB, 106.9), 90], [Vector3(187.0, KERB, 69.44), 0], [Vector3(282.66, KERB, 111.04), 0]]:
		more.cash(e[0], e[1], "distributeur%d" % (1 + spots.keys().filter(func(n: String) -> bool: return n.begins_with("distributeur")).size()))
	# walls that ask for paint
	for e: Array in [[206.9, 165.4, -90], [111.3, 158.0, 90], [251.3, 118.0, 90], [60.0, 86.9, 0], [195.0, 47.2, 180], [252.7, 60.0, 90], [235.3, 95.0, -90]]:
		spot("mur%d" % (1 + spots.keys().filter(func(n: String) -> bool: return n.begins_with("mur")).size()), Vector3(e[0], KERB, e[1]), e[2])
	# cars along the kerbs, cones to knock over
	for p: Array in [[56.0, 167.0, 0], [70.0, 167.0, 0], [161.0, 167.0, 0], [226.4, 167.0, 0], [120.0, 141.0, 1], [152.0, 141.0, 1], [265.0, 141.0, 1], [60.0, 141.0, 1], [269.4, 85.0, 1], [86.4, 85.0, 1], [296.0, 85.0, 1]]:
		# beside the lane, half on the pavement: the town is like that
		var z: float = p[1] + (3.75 if p[2] == 0 else -3.75)
		parked.append([Vector3(p[0], KERB / 2.0, z), 90.0 if p[2] == 0 else -90.0, ["berline", "break", "berline", "camionnette"][int(p[0]) % 4], ["#d9665b", "#5b9bd9", "#e8d9a0", "#8bc59a", "#f0f0ee", "#3d4452"][int(p[0]) % 6]])
	for k in 5:
		cones.append([Vector3(6.6 + 0.4 * (k % 2), KERB, 127.6 + k * 2.6), "cone"])
	for p: Vector2 in [Vector2(205.0, 143.2), Vector2(205.0, 144.6), Vector2(277.0, 126.6), Vector2(279.0, 126.6)]:
		cones.append([Vector3(p.x, KERB, p.y), "cone"])
	for p: Vector2 in [Vector2(209.2, 142.0), Vector2(136.0, 170.2), Vector2(98.4, 123.6), Vector2(300.0, 126.8)]:
		cones.append([Vector3(p.x, KERB, p.y), "poubelle"])


# --- far away ---

const OFFICE := Rect2(430, 88, 36, 22)  # the same one in every country: it is written in the charter
const HIGH := 40.0


func _offices() -> void:
	var r := OFFICE
	var holes := {"S": [[432, 440, 0.9, 2.6], [442, 450, 0.9, 2.6], [452, 464, 0.9, 2.6]], "N": [[432, 440, 0.9, 2.6], [442, 450, 0.9, 2.6], [452, 464, 0.9, 2.6]], "E": [[90, 96, 0.9, 2.6], [104, 109, 0.9, 2.6]]}
	room("bureau", r, 2.95, holes, {"base": HIGH, "floor": "blanc", "floor_c": Color(0.36, 0.42, 0.50), "wall": "blanc", "wall_c": Color(0.93, 0.94, 0.92), "wall_m": 2.95, "ceiling_c": Color(0.96, 0.97, 0.98)})
	var y := HIGH + FLOOR
	var screen := func(xf: Transform3D, which: int) -> void:
		g.box(xf, Vector3(0, 0.22, 0), Vector3(0.62, 0.40, 0.04), "blanc", Color(0.12, 0.12, 0.14))
		g.box(xf, Vector3(0, 0.02, 0), Vector3(0.22, 0.04, 0.16), "blanc", Color(0.12, 0.12, 0.14))
		var was := [g.mode, g.fine, g.solid]
		g.mode = Faces.SELF
		g.fine = 0.0
		g.solid = Faces.NONE
		var low := Vector2(0.01 + (which % 2) * 0.5, 0.01 + (which / 2 % 2) * 0.5)
		g.quad(xf * Vector3(-0.28, 0.05, 0.025), xf.basis.x * 0.56, Vector3(0, 0.34, 0), "ecrans", Vector2(low.x, low.y + 0.48), Vector2(low.x + 0.48, low.y))
		g.mode = was[0]
		g.fine = was[1]
		g.solid = was[2]
	var cloth := [Color(0.36, 0.56, 0.62), Color(0.62, 0.52, 0.72), Color(0.72, 0.60, 0.42)]
	var desk := func(xf: Transform3D, k: int, closed: bool) -> void:  # one sits at its origin and looks at -z
		g.box(xf, Vector3(0, 0.72, -0.62), Vector3(1.7, 0.05, 0.8), "bois", Color(1.15, 1.05, 0.95), 1.5, "xXYyzZ")
		for x: float in [-0.8, 0.8]:
			g.box(xf, Vector3(x, 0.35, -0.62), Vector3(0.05, 0.7, 0.7), "metal", Color(0.8, 0.8, 0.84), 1.0, "xXzZ")
		screen.call(xf * Transform3D(Basis(), Vector3(0.1, 0.74, -0.78)), k)
		g.box(xf, Vector3(0.1, 0.755, -0.42), Vector3(0.44, 0.02, 0.15), "blanc", Color(0.2, 0.2, 0.22), 1.0, "xXYZ")
		g.box(xf, Vector3(-0.55, 0.80, -0.70), Vector3(0.24, 0.12 + (k % 3) * 0.08, 0.32), "carton", Color(1.2, 1.2, 1.2), 0.0)
		chair(xf * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 0.12)), Color(0.2, 0.22, 0.26))
		if closed:
			var c: Color = cloth[k % 3]
			g.box(xf, Vector3(0, 0.68, -1.1), Vector3(2.5, 1.36, 0.06), "blanc", c, 2.0, "xXYzZ")
			for x: float in [-1.25, 1.25]:
				g.box(xf, Vector3(x, 0.68, -0.2), Vector3(0.06, 1.36, 1.8), "blanc", c.darkened(0.06), 2.0, "xXYzZ")
	var n := 0
	for z: float in [93.0, 99.0, 105.0]:
		for x: float in [437.0, 443.0, 449.0]:
			n += 1
			desk.call(g.put(Vector3(x, y, z)), n, true)
			spot("bureau_place%d" % n, Vector3(x, y, z + 0.08), 180)
	# mine, in the corner that is farthest from the way out
	desk.call(g.put(Vector3(462.4, y, 107.0), -90), 1, false)
	spot("bureau_moi", Vector3(461.2, y, 107.0), -90)
	# the boss, behind glass, and the room of the quick chats
	for e: Array in [[0, 456.0, 88.3, 91.6], [0, 456.0, 93.4, 96.0], [2, 96.0, 456.0, 465.7], [0, 455.0, 97.6, 99.2], [0, 455.0, 101.0, 103.2], [2, 97.6, 455.0, 465.7], [2, 103.2, 455.0, 465.7]]:
		var middle: float = (e[2] + e[3]) / 2.0
		var at := Vector3(e[1], y, middle) if e[0] == 0 else Vector3(middle, y, e[1])
		var dims := Vector3(0.08, 1, e[3] - e[2]) if e[0] == 0 else Vector3(e[3] - e[2], 1, 0.08)
		g.box(Transform3D(), at + Vector3(0, 0.45, 0), dims * Vector3(1, 0.9, 1), "blanc", Color(0.82, 0.85, 0.88), 2.0, "xXYzZ")
		g.box(Transform3D(), at + Vector3(0, 2.9, 0), dims * Vector3(1, 0.1, 1), "blanc", Color(0.7, 0.72, 0.76), 2.0, "xXyzZ")
		_pane(e[0], e[1], [e[2], e[3], y + 0.9, y + 2.85])
	desk.call(g.put(Vector3(461.6, y, 92.2), 90), 2, false)
	g.box(Transform3D(), Vector3(464.6, y + 0.9, 89.4), Vector3(1.6, 1.8, 0.4), "etagere", Color(1.2, 1.15, 1.1), 1.8, "xXYZ")
	spot("bureau_chef", Vector3(461.6, y, 92.2), 90)
	g.box(Transform3D(), Vector3(460.4, y + 0.72, 100.4), Vector3(5.0, 0.06, 1.5), "bois", Color(1.1, 0.95, 0.85), 1.5, "xXYyzZ")
	g.box(Transform3D(), Vector3(460.4, y + 0.36, 100.4), Vector3(3.4, 0.7, 0.5), "blanc", Color(0.3, 0.32, 0.36), 1.5)
	for k in 3:
		chair(g.put(Vector3(458.6 + k * 1.8, y, 98.95)), Color(0.2, 0.22, 0.26))
		chair(g.put(Vector3(458.6 + k * 1.8, y, 101.85), 180), Color(0.2, 0.22, 0.26))
	spot("bureau_reunion", Vector3(456.4, y, 100.4), 90)
	for k in 3:
		spot("bureau_chaise%d" % (k + 1), Vector3(458.6 + k * 1.8, y, 98.95), 0)
	# coffee, a copier, plants to hide behind
	counter(g.put(Vector3(433.6, y, 89.0)), 4.0, 1.0, 0.7, "lambris", Color(0.9, 0.95, 1.0), Color(0.3, 0.32, 0.36))
	g.box(Transform3D(), Vector3(432.8, y + 1.3, 88.9), Vector3(0.5, 0.56, 0.42), "metal", Color(0.9, 0.9, 0.95), 1.0)
	table(g.put(Vector3(434.4, y, 91.8)), 0.4, Color(0.95, 0.95, 0.95))
	spot("bureau_cafe", Vector3(433.0, y, 90.2), 180)
	g.box(Transform3D(), Vector3(431.2, y + 0.55, 107.4), Vector3(0.9, 1.1, 1.3), "blanc", Color(0.86, 0.87, 0.85), 2.0)
	g.box(Transform3D(), Vector3(431.3, y + 1.16, 107.4), Vector3(0.7, 0.12, 1.1), "blanc", Color(0.3, 0.32, 0.36), 2.0)
	spot("bureau_copieur", Vector3(432.4, y, 107.4), -90)
	g.box(Transform3D(), Vector3(446.0, y + 0.7, 109.3), Vector3(5.0, 1.4, 0.5), "metal", Color(0.95, 0.96, 1.0), 1.4)
	spot("bureau_dossiers", Vector3(446.0, y, 108.2), 0)
	for p: Vector2 in [Vector2(453.0, 90.0), Vector2(453.4, 104.6), Vector2(440.0, 96.2), Vector2(446.0, 102.2), Vector2(433.6, 102.6), Vector2(464.6, 104.4)]:
		g.tube(g.put(Vector3(p.x, y, p.y)), 0.55, 0.3, 0.36, 8, "blanc", Color(0.9, 0.88, 0.82))
		hedge(Vector3(p.x - 0.28, y + 0.5, p.y), Vector3(p.x + 0.28, y + 0.5, p.y), 0.95)
	# the lift
	g.box(Transform3D(), Vector3(430.36, y + 1.1, 99.0), Vector3(0.1, 2.2, 1.9), "metal", Color(1.0, 1.02, 1.06), 1.1, "XYzZ")
	g.box(Transform3D(), Vector3(430.42, y + 1.1, 99.0), Vector3(0.02, 2.2, 0.03), "blanc", Color(0.15, 0.15, 0.17), 1.0, "X")
	g.mode = Faces.SELF
	g.box(Transform3D(), Vector3(430.33, y + 2.42, 99.0), Vector3(0.06, 0.2, 0.7), "tube", MINT, 1.0, "XyYzZ")
	g.mode = Faces.IN
	g.box(Transform3D(), Vector3(430.4, y + 1.35, 97.4), Vector3(0.2, 0.36, 0.26), "blanc", Color(0.2, 0.22, 0.26), 1.0)
	spot("bureau", Vector3(431.6, y, 99.0), 90)
	spot("bureau_sortie", Vector3(431.3, y, 99.0), -90)
	for k in 6:
		spot("bureau_ronde%d" % (k + 1), [Vector3(453.2, y, 95.6), Vector3(434.6, y, 95.6), Vector3(434.6, y, 101.6), Vector3(452.6, y, 101.6), Vector3(452.6, y, 107.4), Vector3(434.6, y, 107.4)][k], 0)
	for x: float in [434.0, 440.0, 446.0, 452.0, 460.6]:
		for z: float in [92.0, 99.8, 106.6]:
			ceiling_lamp(Vector3(x, y + 2.95, z), Color(0.93, 0.97, 1.0), 62.0, 0.0, 0.34)
	outside()
