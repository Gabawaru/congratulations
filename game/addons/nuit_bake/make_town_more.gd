extends RefCounted
# What Baie-Néon needs for all there is to do in it: the Frenni Fazx and its lift, Auto Néon, the hideout of
# the port, the four places one burgles (far away, next to the offices), a gym on the sand, ramps, a hoop,
# cash machines. t: the town being drawn (make_town.gd), whose tools are used here.

const Faces := preload("res://addons/nuit_bake/town_faces.gd")
const FLOOR := 0.17
const KERB := 0.14
const HIGH := 40.0  # where the far rooms are
const WARM := Color(1.0, 0.72, 0.42)
const PINK := Color(1.0, 0.25, 0.66)
const CYAN := Color(0.2, 0.9, 1.0)
const GOLD := Color(1.0, 0.75, 0.25)
const RED := Color(1.0, 0.2, 0.2)
const MOON := Color(0.5, 0.66, 1.0)
const WOOD := Color(0.95, 0.82, 0.72)

var t: RefCounted
var g: Faces
var kit: RefCounted


func _init(town: RefCounted) -> void:
	t = town
	g = town.g
	kit = town.kit


func far_away() -> void:
	flat()
	villa()
	jeweller()
	bank()
	t.outside()


# --- Frenni Fazx Burgers & Pizza ---

func frenni(r: Rect2, holes: Dictionary) -> void:
	const TALL := 4.7
	t.room("pizzeria", r, TALL, holes, {"floor": "damier", "floor_m": 4.4, "wall": "lambris", "wall_c": Color(1.0, 0.84, 0.74), "wall_m": TALL, "ceiling_c": Color(0.62, 0.36, 0.42), "frame": Color(0.8, 0.2, 0.22)})
	var y := FLOOR
	# the wall between the kitchen and the room, open over the counter and at the side
	var gap := [[188.0, 199.6, 1.05 + y, 2.7 + y], [201.6, 203.4, 0.0, 2.5 + y]]
	for facing: int in [1, -1]:
		t.wall(2, 155.0 + facing * 0.1, facing, 182.9, 205.7, y, y + TALL, "lambris", Color(1.0, 0.84, 0.74), Vector2(TALL, TALL), gap)
	for h: Array in gap:
		t._jamb(2, 154.9, 155.1, h, Color(0.8, 0.2, 0.22))
	t.counter(g.put(Vector3(193.8, y, 155.45)), 11.6, 1.08, 0.7, "lambris", Color(0.95, 0.5, 0.45), Color(0.92, 0.9, 0.86))
	g.box(Transform3D(), Vector3(189.2, y + 1.3, 155.45), Vector3(0.5, 0.36, 0.42), "blanc", Color(0.25, 0.26, 0.3))  # the till
	t.board(t.Board.PIZZERIA, g.put(Vector3(193.8, y + 3.6, 155.12)), 5.6, WARM)
	_kitchen(y, TALL)
	_show(y)
	# the tables; three in front of the stage
	var n := 0
	for p: Vector2 in [Vector2(190.4, 158.4), Vector2(190.4, 161.6), Vector2(190.4, 164.8), Vector2(198.8, 159.2), Vector2(198.8, 163.6), Vector2(202.5, 159.2)]:
		n += 1
		g.box(Transform3D(), Vector3(p.x, y + 0.74, p.y), Vector3(1.3, 0.05, 0.9), "blanc", Color(0.82, 0.16, 0.2), 1.0, "xXYyzZ")
		g.box(Transform3D(), Vector3(p.x, y + 0.755, p.y), Vector3(0.9, 0.03, 0.915), "blanc", Color(0.96, 0.93, 0.88), 1.0, "xXYzZ")
		g.box(Transform3D(), Vector3(p.x, y + 0.37, p.y), Vector3(0.12, 0.72, 0.12), "metal", Color(0.6, 0.6, 0.64), 1.0, "xXzZ")
		g.tube(g.put(Vector3(p.x - 0.1, y + 0.77, p.y - 0.3)), 0.17, 0.03, 0.022, 6, "blanc", Color(0.85, 0.12, 0.1))
		g.tube(g.put(Vector3(p.x + 0.06, y + 0.77, p.y - 0.32)), 0.17, 0.03, 0.022, 6, "blanc", Color(0.95, 0.75, 0.15))
		if n == 2:  # someone's birthday
			for k in 4:
				g.tube(g.put(Vector3(p.x - 0.42 + k * 0.28, y + 0.77, p.y + 0.22)), 0.17, 0.06, 0.004, 6, "blanc", [PINK, CYAN, GOLD, Color(0.4, 0.8, 0.4)][k], 1, false)
		g.block(Transform3D(), Vector3(p.x, y + 0.4, p.y), Vector3(1.1, 0.8, 0.7))
		t.chair(g.put(Vector3(p.x - 0.95, y, p.y), 90), Color(0.95, 0.85, 0.6))
		t.chair(g.put(Vector3(p.x + 0.95, y, p.y), -90), Color(0.95, 0.85, 0.6))
		t.spot("pizza_table%d" % n, Vector3(p.x, y, p.y + 1.1), 180)
		t.spot("pizza_seat%d" % n, Vector3(p.x - 0.95, y, p.y), 90)
		t.spot("pizza_seat%d_b" % n, Vector3(p.x + 0.95, y, p.y), -90)
	kit.arcade(g.put(Vector3(204.7, y, 155.12), -90), 0, "color:#b03a3a")
	kit.arcade(g.put(Vector3(182.92, y, 156.3)), 2, "color:#7a3fc0")
	kit.vending(g.put(Vector3(183.0, y, 166.3), 90))
	for e: Array in [[Vector3(187.07, y + 4.14, 157.4), Vector3(205.7, y + 4.3, 158.6)], [Vector3(187.01, y + 4.14, 161.4), Vector3(205.7, y + 4.3, 162.2)], [Vector3(187.07, y + 4.14, 165.4), Vector3(205.7, y + 4.3, 166.0)]]:  # from the stage's frame to the wall
		kit.garland(e[0], e[1], 0.3)
	kit.balloons(Vector3(192.0, y, 166.7), 4)
	kit.balloons(Vector3(205.2, y, 166.6), 5)
	# the house bear waves at the street; it was a costume
	g.tube(g.put(Vector3(197.6, y, 166.0)), 0.22, 0.55, 0.5, 12, "blanc", Color(0.82, 0.16, 0.2))
	kit.doll(g.put(Vector3(197.6, y + 0.22, 166.0), 8), "color:#8a5a38", "color:#e2bd8c")
	take_hat(g.put(Vector3(197.6, y + 0.22, 166.0), 8), 1.99, 0.8)
	t.take()
	lift_doors(g.put(Vector3(205.68, y, 163.6), -90))
	for p: Vector2 in [Vector2(189.0, 159.6), Vector2(192.0, 157.4), Vector2(195.8, 157.4), Vector2(200.8, 159.6), Vector2(189.0, 164.4), Vector2(194.3, 163.6), Vector2(200.8, 164.4)]:
		t.ceiling_lamp(Vector3(p.x, y + TALL, p.y), WARM, 92.0, 1.7, 0.27)
	for p: Vector2 in [Vector2(187.6, 150.6), Vector2(194.0, 151.6), Vector2(201.0, 150.6)]:
		t.ceiling_lamp(Vector3(p.x, y + TALL, p.y), Color(1.0, 0.93, 0.82), 110.0)
	t.poster(8, Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(205.68, y + 1.9, 160.6)), 1.4)
	t.poster(5, Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(205.68, y + 1.9, 158.4)), 1.4)
	t.poster(9, g.put(Vector3(186.2, y + 1.9, 155.12)), 1.4)
	t.poster(11, g.put(Vector3(200.55, y + 1.9, 155.12)), 1.2)
	t.spot("pizza_till", Vector3(189.2, y, 154.5), 0)
	t.spot("pizza_counter", Vector3(193.8, y, 156.6), 180)
	t.spot("pizza_pass", Vector3(193.8, y, 153.9), 0)
	t.spot("pizza_oven", Vector3(194.0, y, 148.7), 180)
	t.spot("pizza_prep", Vector3(188.6, y, 151.9), 180)
	t.spot("pizza_chiku", Vector3(191.6, y, 151.0), 0)
	t.spot("pizza_door", Vector3(194.3, y, 166.4), 180)
	t.spot("pizza_maud", Vector3(196.6, y, 154.3), 0)
	t.spot("ascenseur", Vector3(204.2, y, 163.6), 90)


func _kitchen(y: float, tall: float) -> void:
	g.box(Transform3D(), Vector3(194.0, y + 1.0, 147.0), Vector3(3.4, 2.0, 1.3), "briques", Color(1.0, 0.94, 0.9), 1.6)
	g.box(Transform3D(), Vector3(194.0, y + (2.0 + tall) / 2.0, 146.9), Vector3(1.4, tall - 2.0, 1.0), "briques", Color(1.0, 0.94, 0.9), 1.6)
	g.mode = Faces.SELF
	g.box(Transform3D(), Vector3(194.0, y + 1.15, 147.66), Vector3(1.5, 0.5, 0.03), "tube", Color(1.0, 0.42, 0.1), 1.0, "Z")
	g.mode = Faces.IN
	g.lamp(Vector3(194.0, y + 1.2, 148.1), Vector2(1.4, 0.5), Color(1.0, 0.45, 0.15), 50.0, Vector3(0, -0.2, 1))
	t.counter(g.put(Vector3(188.6, y, 150.6)), 4.6, 0.95, 1.1, "metal", Color(1.1, 1.1, 1.15), Color(0.9, 0.9, 0.92))
	for k in 5:  # what goes on a pizza
		g.tube(g.put(Vector3(187.0 + k * 0.8, y + 0.98, 150.4)), 0.16, 0.13, 0.17, 8, "metal", Color(1.1, 1.1, 1.15), 1, false)
		g.disc(g.put(Vector3(187.0 + k * 0.8, y + 1.12, 150.4)), 0.15, 8, "blanc", [Color(0.85, 0.2, 0.12), Color(0.98, 0.9, 0.55), Color(0.55, 0.25, 0.2), Color(0.35, 0.6, 0.25), Color(0.75, 0.62, 0.5)][k])
	# the grill, its burgers, its hood
	t.counter(g.put(Vector3(197.8, y, 146.85)), 2.4, 0.95, 0.9, "metal", Color(0.9, 0.9, 0.95), Color(0.16, 0.16, 0.18))
	for k in 6:
		var p := Vector3(197.0 + (k % 3) * 0.6, y + 0.98, 146.68 + (k / 3) * 0.36)
		g.tube(g.put(p), 0.04, 0.12, 0.12, 8, "blanc", Color(0.36, 0.17, 0.1))
	g.box(Transform3D(), Vector3(197.8, y + 2.5, 146.8), Vector3(2.4, 0.5, 1.0), "metal", Color(0.95, 0.95, 1.0), 2.0, "xXYyzZ")
	g.box(Transform3D(), Vector3(197.8, y + (2.75 + tall) / 2.0, 146.65), Vector3(0.6, tall - 2.75, 0.6), "metal", Color(0.9, 0.9, 0.95), 2.0, "xXzZ")
	g.box(Transform3D(), Vector3(184.0, y + 1.0, 148.2), Vector3(1.3, 2.0, 1.0), "metal", Color(1.15, 1.18, 1.22), 2.0)
	kit.rack(g.put(Vector3(184.2, y, 151.4), 90), 2.4)
	kit.rack(g.put(Vector3(205.6, y, 150.6), -90), 3.0)
	t.take()


# The stage: curtains, footlights, three microphones and drums that nobody hits in time.
func _show(y: float) -> void:
	var s := y + 0.4
	g.solid = Faces.GROUND
	g.box(Transform3D(), Vector3(184.95, y + 0.2, 161.3), Vector3(4.1, 0.4, 7.8), "planches", Color(1.0, 0.82, 0.7), 2.0, "Y")
	g.box(Transform3D(), Vector3(187.2, y + 0.1, 161.3), Vector3(0.4, 0.2, 3.0), "planches", Color(0.9, 0.72, 0.6), 2.0, "XYzZ")
	g.solid = Faces.WALL
	g.box(Transform3D(), Vector3(184.95, y + 0.2, 161.3), Vector3(4.1, 0.4, 7.8), "blanc", Color(0.42, 0.08, 0.12), 2.0, "XzZ")
	g.solid = Faces.NONE
	var folds := [Color(0.62, 0.06, 0.1), Color(0.5, 0.04, 0.08), Color(0.7, 0.08, 0.12)]
	for k in 30:
		g.box(Transform3D(), Vector3(183.04 + 0.05 * (k % 2), s + 1.75, 157.53 + k * 0.26), Vector3(0.1, 3.5, 0.26), "blanc", folds[k % 3], 2.0, "XzZ")
	for z: float in [157.5, 165.1]:
		for k in 6:
			g.box(Transform3D(), Vector3(183.3 + k * 0.26, s + 1.75, z + 0.05 * (k % 2)), Vector3(0.26, 3.5, 0.1), "blanc", folds[(k + 1) % 3], 2.0, "xXzZ")
	for k in 13:  # the valance, scalloped
		g.box(Transform3D(), Vector3(186.95, s + 3.45 + 0.08 * (k % 2), 157.7 + k * 0.6), Vector3(0.12, 0.62, 0.6), "blanc", folds[k % 3], 2.0, "xXyzZ")
		g.box(Transform3D(), Vector3(187.02, s + 3.13 + 0.08 * (k % 2), 157.7 + k * 0.6), Vector3(0.05, 0.06, 0.6), "blanc", Color(1.0, 0.78, 0.3), 2.0, "xXyzZ")
	g.solid = Faces.WALL
	for z: float in [157.3, 165.3]:
		g.box(Transform3D(), Vector3(186.95, y + 2.1, z), Vector3(0.24, 4.2, 0.24), "blanc", Color(1.0, 0.78, 0.35), 2.0, "xXzZ")
	g.mode = Faces.SELF
	g.solid = Faces.NONE
	for k in 10:
		g.ball(g.put(Vector3(186.9, s + 0.02, 157.85 + k * 0.77)), 0.07, "tube", [GOLD, PINK][k % 2].lerp(Color.WHITE, 0.4), 6, 3, 0.0)
	g.mode = Faces.IN
	for k in 3:
		var z := 159.2 + k * 2.1
		g.lamp(Vector3(186.5, y + 3.9, z), Vector2(0.5, 0.5), [PINK, GOLD, CYAN][k], 95.0, Vector3(-0.75, -1.0, 0))
		g.tube(g.put(Vector3(185.9, s, z)), 1.35, 0.014, 0.014, 5, "metal", Color(0.7, 0.7, 0.74), 1, false)
		g.tube(g.put(Vector3(185.9, s, z)), 0.03, 0.15, 0.13, 8, "metal", Color(0.3, 0.3, 0.33))
		g.ball(g.put(Vector3(185.9, s + 1.38, z)), 0.05, "metal", Color(0.5, 0.5, 0.54), 6, 4)
	for d: Array in [[Vector3(183.9, 0.0, 161.3), 0.46, 0.4], [Vector3(184.3, 0.42, 160.8), 0.24, 0.2], [Vector3(184.3, 0.42, 161.8), 0.24, 0.2], [Vector3(184.2, 0.0, 162.3), 0.5, 0.22]]:
		var p: Vector3 = d[0]
		g.tube(g.put(Vector3(p.x, s + p.y, p.z)), d[1], d[2], d[2], 10, "blanc", Color(0.75, 0.12, 0.2), 1, false)
		g.disc(g.put(Vector3(p.x, s + p.y + d[1], p.z)), d[2], 10, "blanc", Color(0.96, 0.95, 0.9))
	g.solid = Faces.WALL
	g.block(Transform3D(), Vector3(184.0, s + 0.4, 161.4), Vector3(0.9, 0.8, 1.7))
	for z: float in [158.2, 164.4]:
		g.box(Transform3D(), Vector3(183.7, s + 0.55, z), Vector3(0.6, 1.1, 0.8), "blanc", Color(0.1, 0.1, 0.12), 2.0)
	t.spot("frenni_stage", Vector3(185.4, s, 161.3), 90)
	t.spot("frenni_stage_b", Vector3(185.2, s, 159.2), 80)
	t.spot("frenni_stage_c", Vector3(185.2, s, 163.4), 100)


# A small top hat, `high` over the origin of a costume.
func take_hat(xf: Transform3D, high: float, s: float) -> void:
	var was := g.solid
	g.solid = Faces.NONE
	var at := xf * Transform3D(Basis(Vector3.BACK, -0.16), Vector3(0.05, high, 0.02))
	g.tube(at, 0.03 * s, 0.24 * s, 0.24 * s, 10, "blanc", Color(0.1, 0.1, 0.12))
	g.tube(at, 0.3 * s, 0.14 * s, 0.16 * s, 10, "blanc", Color(0.12, 0.12, 0.14))
	g.tube(at * Transform3D(Basis(), Vector3(0, 0.03 * s, 0)), 0.06 * s, 0.147 * s, 0.15 * s, 10, "blanc", Color(0.8, 0.15, 0.2), 1, false)
	g.solid = was


# What goes on the roof next to the sign: the head of the house, two metres of it.
func roof_head(p: Vector3) -> void:
	var s := 1.35
	kit.mascot(g.put(p + Vector3.UP * s), "color:#8a5a38", "color:#e2bd8c", s)
	t.take()
	take_hat(g.put(p + Vector3.UP * s), s * 0.93, s * 2.6)
	g.tube(g.put(p + Vector3.DOWN * 0.6), 0.8, 0.5, 0.5, 8, "metal", Color(0.4, 0.4, 0.44))


# A lift that is not like the others: its doors, its dial, its sign. +z: towards who waits for it.
func lift_doors(xf: Transform3D) -> void:
	var was := [g.mode, g.solid]
	g.box(xf, Vector3(0, 1.3, 0.05), Vector3(2.5, 2.6, 0.12), "blanc", Color(0.72, 0.52, 0.22), 2.0, "xXYZ")
	for s: float in [-1.0, 1.0]:
		g.box(xf, Vector3(s * 0.47, 1.12, 0.12), Vector3(0.93, 2.22, 0.06), "metal", Color(1.0, 0.86, 0.62), 1.2, "xXYZ")
		for k in 3:
			g.box(xf, Vector3(s * 0.47, 0.5 + k * 0.62, 0.155), Vector3(0.62, 0.44, 0.012), "blanc", Color(0.62, 0.42, 0.18), 1.0, "Z")
	g.solid = Faces.NONE
	g.box(xf, Vector3(0, 1.12, 0.156), Vector3(0.025, 2.2, 0.01), "blanc", Color(0.05, 0.04, 0.04), 1.0, "Z")
	g.box(xf, Vector3(1.5, 1.25, 0.01), Vector3(0.18, 0.34, 0.05), "blanc", Color(0.72, 0.52, 0.22), 1.0, "xXYyZ")
	g.disc(xf * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 2.62, 0.13)), 0.36, 12, "blanc", Color(0.95, 0.9, 0.78))
	g.bar(xf * Vector3(0, 2.62, 0.15), xf * Vector3(-0.2, 2.82, 0.15), 0.025, "blanc", Color(0.1, 0.08, 0.08))
	g.mode = Faces.SELF
	g.box(xf, Vector3(1.5, 1.2, 0.034), Vector3(0.07, 0.07, 0.012), "tube", RED, 1.0, "xXyYZ")
	g.mode = was[0]
	g.solid = was[1]
	g.lamp(xf * Vector3(0, 2.5, 0.9), Vector2(1.6, 0.4), Color(1.0, 0.4, 0.25), 34.0)
	t.board(t.Board.LIFT, xf * Transform3D(Basis(), Vector3(0, 3.42, 0.0)), 3.2, RED)


# --- Auto Néon ---

func dealer(r: Rect2, holes: Dictionary) -> void:
	t.room("auto", r, 4.1, holes, {"floor": "terrazzo", "floor_m": 5.0, "wall": "blanc", "wall_c": Color(0.86, 0.92, 0.97), "ceiling_c": Color(0.9, 0.92, 0.95), "frame": Color(0.14, 0.15, 0.2)})
	var y := FLOOR
	var c := r.get_center()
	var n := 0
	for x: float in [256.7, 262.7, 274.6, 280.6]:
		n += 1
		g.solid = Faces.GROUND
		g.tube(g.put(Vector3(x, y, 145.4)), 0.14, 2.7, 2.65, 28, "blanc", Color(0.2, 0.21, 0.27), 1, false)
		g.disc(g.put(Vector3(x, y + 0.14, 145.4)), 2.65, 28, "blanc", Color(0.3, 0.32, 0.4))
		g.solid = Faces.NONE
		g.mode = Faces.SELF
		for k in 28:
			var a := TAU * k / 28.0
			var b := TAU * (k + 1) / 28.0
			g.bar(Vector3(x + cos(a) * 2.72, y + 0.08, 145.4 + sin(a) * 2.72), Vector3(x + cos(b) * 2.72, y + 0.08, 145.4 + sin(b) * 2.72), 0.035, "tube", [CYAN, PINK, GOLD, CYAN][n - 1])
		g.mode = Faces.IN
		g.solid = Faces.WALL
		t.ceiling_lamp(Vector3(x - 1.4, y + 4.1, 145.0), Color(0.95, 0.98, 1.0), 52.0, 0.0, 0.4)
		t.ceiling_lamp(Vector3(x + 1.4, y + 4.1, 146.0), Color(0.95, 0.98, 1.0), 52.0, 0.0, 0.4)
		t.spot("auto%d" % n, Vector3(x, y + 0.14, 145.4), [150, 205, 155, 210][n - 1])
	t.counter(g.put(Vector3(c.x, y, 147.4), 180), 3.2, 1.0, 0.8, "lambris", Color(0.3, 0.32, 0.4), Color(0.95, 0.95, 0.97))
	g.box(Transform3D(), Vector3(c.x + 0.8, y + 1.2, 147.5), Vector3(0.5, 0.34, 0.04), "blanc", Color(0.1, 0.1, 0.12))
	t.board(t.Board.DEALER, g.put(Vector3(c.x, y + 3.1, r.end.y - 0.32), 180), 5.0, CYAN)
	t.poster(10, g.put(Vector3(c.x - 5.0, y + 1.9, r.end.y - 0.31), 180), 1.5)
	t.poster(2, g.put(Vector3(c.x + 5.0, y + 1.9, r.end.y - 0.31), 180), 1.5)
	t.ceiling_lamp(Vector3(c.x, y + 4.1, 144.6), Color(0.95, 0.98, 1.0), 50.0, 0.0, 0.4)
	for x: float in [c.x - 2.6, c.x + 2.6]:
		g.tube(g.put(Vector3(x, y, 148.6)), 0.5, 0.28, 0.34, 8, "blanc", Color(0.92, 0.9, 0.86))
		t.hedge(Vector3(x - 0.26, y + 0.45, 148.6), Vector3(x + 0.26, y + 0.45, 148.6), 0.9)
	t.spot("auto_bureau", Vector3(c.x, y, 146.1), 0)
	t.spot("auto_vendeur", Vector3(c.x, y, 148.5), 180)
	t.spot("auto_porte", Vector3(c.x, y, 141.8), 0)


# --- the hideout ---

func hideout(r: Rect2, holes: Dictionary) -> void:
	t.room("planque", r, 4.6, holes, {"floor": "toit", "floor_m": 6.0, "floor_c": Color(0.86, 0.84, 0.86), "wall": "atelier", "wall_c": Color(0.8, 0.78, 0.86), "wall_m": 6.5, "ceiling_c": Color(0.4, 0.4, 0.46), "frame": Color(0.95, 0.72, 0.3)})
	var y := FLOOR
	for z: float in [47.0, 50.2, 53.4]:  # where what is not theirs waits
		kit.rack(g.put(Vector3(210.35, y, z), 90), 2.8)
	t.take()
	t.counter(g.put(Vector3(219.9, y, 47.2)), 4.4, 1.05, 0.75, "bois", Color(0.75, 0.6, 0.5), Color(0.3, 0.26, 0.24))
	g.box(Transform3D(), Vector3(219.9, y + 1.5, 44.5), Vector3(4.6, 3.0, 0.36), "etagere", Color(1.0, 0.95, 0.9), 2.4, "xXYZ")
	g.box(Transform3D(), Vector3(218.7, y + 1.26, 47.2), Vector3(0.34, 0.36, 0.3), "metal", Color(0.6, 0.62, 0.66), 1.0)  # the scales
	# the computer everything is bought with
	g.box(Transform3D(), Vector3(214.0, y + 0.74, 44.9), Vector3(1.8, 0.05, 0.8), "bois", WOOD, 1.5, "xXYyzZ")
	for x: float in [213.2, 214.8]:
		g.box(Transform3D(), Vector3(x, y + 0.36, 44.9), Vector3(0.05, 0.72, 0.7), "metal", Color(0.4, 0.4, 0.44), 1.0, "xXzZ")
	g.block(Transform3D(), Vector3(214.0, y + 0.4, 44.9), Vector3(1.8, 0.8, 0.8))
	for k in 3:
		var xf: Transform3D = g.put(Vector3(213.35 + k * 0.65, y + 0.76, 44.66), [14, 0, -14][k])
		_screen(xf, k)
	g.lamp(Vector3(214.0, y + 1.1, 45.3), Vector2(1.5, 0.4), Color(0.4, 0.75, 1.0), 26.0, Vector3(0, 0.1, 1))
	# the wall of plans, with its threads
	g.solid = Faces.NONE
	g.box(Transform3D(), Vector3(222.64, y + 1.7, 52.4), Vector3(0.05, 1.7, 3.4), "bois", Color(0.85, 0.7, 0.55), 1.6, "xYyzZ")
	var pins := []
	for k in 9:
		var p := Vector3(222.6, y + 1.2 + 0.5 * (k % 3), 51.1 + 0.33 * k)
		g.box(Transform3D(), p, Vector3(0.01, 0.26, 0.22), "blanc", [Color(0.95, 0.93, 0.85), Color(0.7, 0.85, 0.95), Color(0.95, 0.85, 0.6)][k % 3], 1.0, "x")
		pins.append(p + Vector3(-0.012, 0.1, 0))
	for k in 8:
		g.bar(pins[k], pins[(k * 5 + 2) % 9], 0.008, "blanc", Color(0.85, 0.1, 0.12))
	g.solid = Faces.WALL
	# where one sleeps when one cannot go home
	g.box(Transform3D(), Vector3(221.7, y + 0.16, 56.4), Vector3(1.9, 0.3, 1.0), "blanc", Color(0.62, 0.64, 0.72), 2.0)
	g.box(Transform3D(), Vector3(222.4, y + 0.36, 56.4), Vector3(0.4, 0.12, 0.7), "blanc", Color(0.92, 0.92, 0.9))
	g.solid = Faces.GROUND
	for z: float in [48.6, 55.2]:
		g.box(Transform3D(), Vector3(216.0, y + 0.012, z), Vector3(3.2, 0.012, 0.12), "blanc", Color(0.95, 0.75, 0.2), 1.0, "Y")
	g.solid = Faces.WALL
	for p: Vector2 in [Vector2(213.6, 48.0), Vector2(219.6, 48.6), Vector2(213.6, 54.0), Vector2(219.6, 54.0)]:
		t.ceiling_lamp(Vector3(p.x, y + 4.6, p.y), WARM, 80.0, 1.3, 0.24)
	t.poster(7, Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(222.68, y + 1.8, 49.0)), 1.2)
	t.spot("planque", Vector3(216.0, KERB, 60.4), 0)
	t.spot("planque_porte", Vector3(216.0, y, 56.8), 180)
	t.spot("planque_stock", Vector3(211.8, y, 50.2), -90)
	t.spot("planque_comptoir", Vector3(219.9, y, 48.4), 180)
	t.spot("planque_receleur", Vector3(219.9, y, 46.1), 0)
	t.spot("planque_ordi", Vector3(214.0, y, 46.0), 180)
	t.spot("planque_plan", Vector3(221.6, y, 52.4), 90)
	t.spot("planque_auto", Vector3(216.0, y, 52.0), 0)
	t.spot("planque_lit", Vector3(220.4, y, 56.2), 90)
	t.outside()


func _screen(xf: Transform3D, which: int, wide := 0.56) -> void:
	var was := [g.mode, g.fine, g.solid]
	g.solid = Faces.NONE
	g.fine = 0.0
	g.box(xf, Vector3(0, wide * 0.36, -0.02), Vector3(wide + 0.06, wide * 0.66, 0.035), "blanc", Color(0.1, 0.1, 0.12))
	g.mode = Faces.SELF
	var low := Vector2(0.01 + (which % 2) * 0.5, 0.01 + (which / 2 % 2) * 0.5)
	g.quad(xf * Vector3(-wide / 2.0, 0.05, 0.002), xf.basis.x * wide, xf.basis.y * wide * 0.6, "ecrans", Vector2(low.x, low.y + 0.48), Vector2(low.x + 0.48, low.y))
	g.mode = was[0]
	g.fine = was[1]
	g.solid = was[2]


# --- the places one burgles: they are dark, with a lamp someone forgot ---

# A wall inside, seen from both sides. holes: [from, to, low, high], metres above the floor.
func _split(axis: int, line: float, s0: float, s1: float, y: float, tall: float, layer: String, color: Color, holes: Array = [], frame := Color(0.9, 0.88, 0.84)) -> void:
	var here := holes.map(func(h: Array) -> Array: return [h[0], h[1], h[2] + y, h[3] + y])
	for facing: int in [1, -1]:
		t.wall(axis, line + facing * 0.08, facing, s0, s1, y, y + tall, layer, color, Vector2(4, tall), here)
	for h: Array in here:
		t._jamb(axis, line - 0.08, line + 0.08, h, frame, h[2] > y + 0.05)


# The moon through a window; `out`: the way its light goes.
func _moon(p: Vector3, dims: Vector2, out: Vector3) -> void:
	g.lamp(p, dims, MOON, 9.0 * dims.x, out + Vector3.DOWN * 0.7)


func _bed(xf: Transform3D, color: Color, wide := 1.7) -> void:  # its head at -z
	g.box(xf, Vector3(0, 0.2, 0), Vector3(wide, 0.36, 2.1), "bois", WOOD, 1.5)
	g.box(xf, Vector3(0, 0.45, 0.02), Vector3(wide - 0.1, 0.2, 2.0), "blanc", Color(0.96, 0.96, 0.98))
	g.box(xf, Vector3(0, 0.49, 0.35), Vector3(wide - 0.04, 0.18, 1.4), "blanc", color)
	for x: float in [-0.4, 0.4] if wide > 1.3 else [0.0]:
		g.box(xf, Vector3(x, 0.6, -0.75), Vector3(0.58, 0.14, 0.36), "blanc", Color(1, 1, 1))
	g.box(xf, Vector3(0, 0.6, -1.08), Vector3(wide + 0.1, 1.1, 0.08), "bois", WOOD, 1.5)


func _sofa(xf: Transform3D, color: Color, wide := 2.1) -> void:  # its back at -z
	g.box(xf, Vector3(0, 0.22, 0), Vector3(wide, 0.4, 0.8), "blanc", color, 2.0)
	g.box(xf, Vector3(0, 0.58, -0.36), Vector3(wide, 0.56, 0.2), "blanc", color, 2.0)
	for s: float in [-1.0, 1.0]:
		g.box(xf, Vector3(s * wide / 2.0, 0.38, 0.02), Vector3(0.18, 0.5, 0.82), "blanc", color * 0.92)


# A piece of furniture with a flat top, its back at -z: what is stolen stands on it.
func _chest(xf: Transform3D, dims: Vector3, color := WOOD, layer := "bois") -> void:
	g.box(xf, Vector3(0, dims.y / 2.0, 0), dims, layer, color, 1.4)
	var was := g.solid
	g.solid = Faces.NONE
	for k in maxi(1, roundi(dims.y / 0.3)):
		g.box(xf, Vector3(0, 0.18 + k * 0.3, dims.z / 2.0 + 0.008), Vector3(dims.x * 0.88, 0.22, 0.012), "blanc", color * 0.7, 1.0, "Z")
	g.solid = was


func _wardrobe(xf: Transform3D) -> void:
	g.box(xf, Vector3(0, 1.05, 0), Vector3(1.3, 2.1, 0.6), "bois", Color(0.9, 0.74, 0.62), 2.0)
	var was := g.solid
	g.solid = Faces.NONE
	g.box(xf, Vector3(0, 1.05, 0.305), Vector3(0.02, 2.0, 0.012), "blanc", Color(0.12, 0.1, 0.1), 1.0, "Z")
	for s: float in [-0.09, 0.09]:
		g.box(xf, Vector3(s, 1.05, 0.33), Vector3(0.03, 0.18, 0.04), "metal", Color(1.1, 1.0, 0.7))
	g.solid = was


func _safe(xf: Transform3D, s := 1.0) -> void:
	g.box(xf, Vector3(0, 0.5 * s, 0), Vector3(0.9, 1.0, 0.7) * s, "metal", Color(0.42, 0.46, 0.52), 1.2)
	var was := g.solid
	g.solid = Faces.NONE
	g.box(xf, Vector3(0, 0.5 * s, 0.36 * s), Vector3(0.74, 0.84, 0.03) * s, "metal", Color(0.6, 0.64, 0.7), 1.2, "xXyYZ")
	g.tube(xf * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.12, 0.55, 0.37) * s), 0.05, 0.1 * s, 0.09 * s, 12, "metal", Color(1.0, 0.95, 0.8))
	g.box(xf, Vector3(-0.2, 0.55, 0.4) * s, Vector3(0.05, 0.26, 0.05) * s, "metal", Color(1.0, 0.95, 0.8))
	g.solid = was


func _rug(p: Vector3, dims: Vector2, color := Color.WHITE) -> void:
	var was := g.solid
	g.solid = Faces.NONE
	g.box(Transform3D(), p + Vector3.UP * 0.01, Vector3(dims.x, 0.02, dims.y), "tapis", color, 2.0, "Y")
	g.solid = was


func _plant(p: Vector3) -> void:
	g.tube(g.put(p), 0.45, 0.2, 0.26, 8, "blanc", Color(0.82, 0.62, 0.5))
	t.hedge(p + Vector3(-0.22, 0.4, 0), p + Vector3(0.22, 0.4, 0), 0.85)


func _standing_lamp(p: Vector3, on := true) -> void:
	g.tube(g.put(p), 1.74, 0.02, 0.02, 5, "metal", Color(0.3, 0.3, 0.33), 1, false)
	g.tube(g.put(p), 0.03, 0.16, 0.14, 8, "metal", Color(0.3, 0.3, 0.33))
	var was := [g.mode, g.solid]
	g.solid = Faces.NONE
	if on:
		g.mode = Faces.SELF
		g.lamp(p + Vector3.UP * 1.6, Vector2(0.3, 0), WARM, 20.0)
	g.tube(g.put(p + Vector3.UP * 1.45), 0.3, 0.2, 0.14, 10, "tube" if on else "blanc", WARM.lerp(Color.WHITE, 0.35) if on else Color(0.8, 0.75, 0.68))
	g.mode = was[0]
	g.solid = was[1]


# A way in, drawn on the wall behind it. +z: into the room.
func _entry(xf: Transform3D, color: Color) -> void:
	g.box(xf, Vector3(0, 1.08, 0.03), Vector3(1.1, 2.16, 0.05), "blanc", color, 2.0, "xXYZ")
	g.box(xf, Vector3(0.42, 1.02, 0.08), Vector3(0.05, 0.16, 0.05), "metal", Color(1.2, 1.1, 0.8))
	var was := g.mode
	g.mode = Faces.SELF
	g.box(xf, Vector3(0, 2.36, 0.01), Vector3(0.5, 0.16, 0.05), "tube", Color(0.3, 1.0, 0.5), 1.0, "xXyYZ")
	g.mode = was
	g.lamp(xf * Vector3(0, 2.2, 0.4), Vector2(0.5, 0.2), Color(0.3, 1.0, 0.5), 5.0)


func flat() -> void:
	var y := HIGH + FLOOR
	t.room("c1", Rect2(472, 90, 12, 10), 2.75, {"S": [[473.6, 477.0, 0.9, 2.3]], "N": [[480.6, 482.8, 0.9, 2.2]]},
		{"base": HIGH, "floor": "parquet", "wall": "papier", "wall_c": Color(0.9, 0.78, 0.7), "wall_m": 2.75})
	var c := Color(0.9, 0.78, 0.7)
	_split(0, 479.2, 90.3, 99.7, y, 2.75, "papier", c, [[92.1, 93.5, 0.0, 2.15], [96.5, 97.9, 0.0, 2.15]])
	_split(2, 95.2, 479.28, 483.7, y, 2.75, "papier", c)
	_moon(Vector3(475.5, y + 1.6, 99.5), Vector2(2.6, 1.2), Vector3(0, 0, -1))
	_moon(Vector3(481.7, y + 1.5, 90.5), Vector2(1.8, 1.1), Vector3(0, 0, 1))
	_entry(g.put(Vector3(478.2, y, 99.68), 180), Color(0.4, 0.25, 0.2))
	_sofa(g.put(Vector3(475.4, y, 96.5), 180), Color(0.35, 0.5, 0.42))
	_rug(Vector3(475.3, y, 94.2), Vector2(3.0, 2.4))
	_chest(g.put(Vector3(475.3, y, 94.3)), Vector3(1.1, 0.42, 0.6))
	_chest(g.put(Vector3(475.2, y, 90.62)), Vector3(1.9, 0.5, 0.45))
	_chest(g.put(Vector3(472.6, y, 97.9), 90), Vector3(1.6, 1.0, 0.42), Color(0.8, 0.62, 0.5))
	_chest(g.put(Vector3(478.86, y, 95.0), -90), Vector3(1.1, 0.9, 0.38))
	_standing_lamp(Vector3(473.0, y, 91.0))
	_plant(Vector3(477.2, y, 90.9))
	_bed(g.put(Vector3(482.7, y, 91.5)), Color(0.5, 0.42, 0.7), 1.5)
	_chest(g.put(Vector3(481.4, y, 90.6)), Vector3(0.5, 0.55, 0.4))
	_wardrobe(g.put(Vector3(482.9, y, 94.75), 180))
	t.counter(g.put(Vector3(483.36, y, 97.3), -90), 3.4, 0.92, 0.6, "lambris", Color(1.0, 0.95, 0.88), Color(0.5, 0.36, 0.28))
	g.box(Transform3D(), Vector3(483.3, y + 0.95, 99.3), Vector3(0.7, 1.9, 0.72), "blanc", Color(0.9, 0.92, 0.94), 2.0)
	t.table(g.put(Vector3(481.0, y, 99.0)), 0.4)
	g.lamp(Vector3(482.6, y + 1.4, 99.2), Vector2(0.4, 0.4), Color(0.8, 0.9, 1.0), 5.0, Vector3(-1, 0, 0))
	_put_loot("c1", [Vector3(475.2, y + 0.5, 90.66), Vector3(472.64, y + 1.0, 98.2), Vector3(475.3, y + 0.42, 94.3), Vector3(481.4, y + 0.55, 90.6), Vector3(483.3, y + 0.95, 96.6), Vector3(478.84, y + 0.9, 95.0), Vector3(481.0, y + 0.76, 99.0), Vector3(472.64, y + 1.0, 97.5)],
		[0, 90, 0, 0, -90, -90, 180, 90])
	_places("c1", {"entree": [Vector3(478.2, y, 98.8), 180], "lit": [Vector3(482.7, y + 0.55, 91.6), 0], "cache1": [Vector3(481.7, y, 94.2), 180], "cache2": [Vector3(473.4, y, 99.2), 180]})
	_round("c1", "ronde", [Vector3(480.4, y, 92.8), Vector3(478.0, y, 92.8), Vector3(477.6, y, 97.2), Vector3(480.8, y, 97.2), Vector3(477.6, y, 97.2), Vector3(476.9, y, 92.4)])


func villa() -> void:
	var y := HIGH + FLOOR
	const TALL := 3.1
	t.room("c2", Rect2(490, 88, 22, 15), TALL, {"S": [[492.0, 496.4, 0.5, 2.5], [506.4, 509.6, 0.9, 2.4]], "N": [[491.6, 496.6, 0.9, 2.6], [499.4, 502.8, 1.2, 2.4]]},
		{"base": HIGH, "floor": "parquet", "floor_c": Color(0.86, 0.74, 0.66), "wall": "papier", "wall_c": Color(0.72, 0.8, 0.86), "wall_m": TALL})
	var c := Color(0.72, 0.8, 0.86)
	_split(0, 498.0, 88.3, 102.7, y, TALL, "papier", c, [[90.5, 91.9, 0.0, 2.25], [98.1, 99.8, 0.0, 2.25]])
	_split(0, 504.4, 88.3, 102.7, y, TALL, "papier", c, [[90.9, 92.3, 0.0, 2.25], [98.1, 99.5, 0.0, 2.25]])
	_split(2, 95.0, 498.08, 504.32, y, TALL, "papier", c, [[500.5, 502.1, 0.0, 2.25]])
	_split(2, 95.0, 504.48, 511.7, y, TALL, "papier", c)
	for m: Array in [[Vector3(494.2, y + 1.6, 102.5), Vector2(4.0, 1.6), Vector3(0, 0, -1)], [Vector3(494.1, y + 1.8, 88.5), Vector2(4.4, 1.4), Vector3(0, 0, 1)], [Vector3(501.1, y + 1.8, 88.5), Vector2(3.0, 1.0), Vector3(0, 0, 1)], [Vector3(508.0, y + 1.7, 102.5), Vector2(2.8, 1.2), Vector3(0, 0, -1)]]:
		_moon(m[0], m[1], m[2])
	_entry(g.put(Vector3(501.2, y, 102.68), 180), Color(0.3, 0.2, 0.16))
	# the living room
	_sofa(g.put(Vector3(493.6, y, 97.4), 180), Color(0.62, 0.3, 0.3), 2.6)
	_sofa(g.put(Vector3(491.2, y, 94.6), 90), Color(0.62, 0.3, 0.3), 1.8)
	_rug(Vector3(493.6, y, 94.6), Vector2(4.0, 3.2), Color(0.8, 0.85, 1.0))
	_chest(g.put(Vector3(493.6, y, 94.6)), Vector3(1.2, 0.42, 0.7), Color(0.7, 0.55, 0.45))
	_chest(g.put(Vector3(493.8, y, 88.65)), Vector3(2.4, 0.5, 0.5), Color(0.5, 0.4, 0.36))
	_chest(g.put(Vector3(492.4, y, 102.35), 180), Vector3(2.2, 1.0, 0.5), Color(0.6, 0.46, 0.38))
	_plant(Vector3(490.9, y, 89.0))
	_plant(Vector3(490.9, y, 102.1))
	_standing_lamp(Vector3(490.9, y, 97.2))
	# the hall and the kitchen
	_rug(Vector3(501.2, y, 98.6), Vector2(2.0, 4.6), Color(1.0, 0.8, 0.7))
	_chest(g.put(Vector3(498.4, y, 101.6), 90), Vector3(1.4, 0.9, 0.42))
	_plant(Vector3(503.9, y, 102.2))
	t.counter(g.put(Vector3(501.2, y, 88.68)), 5.6, 0.92, 0.62, "lambris", Color(0.9, 0.95, 1.0), Color(0.4, 0.34, 0.32))
	t.counter(g.put(Vector3(499.3, y, 93.7)), 1.9, 0.92, 0.9, "lambris", Color(0.9, 0.95, 1.0), Color(0.4, 0.34, 0.32))
	g.box(Transform3D(), Vector3(503.9, y + 0.95, 93.9), Vector3(0.75, 1.9, 0.8), "blanc", Color(0.85, 0.88, 0.9), 2.0)
	# the study
	g.box(Transform3D(), Vector3(508.2, y + 0.74, 91.2), Vector3(1.9, 0.06, 0.9), "bois", Color(0.75, 0.55, 0.45), 1.5, "xXYyzZ")
	for x: float in [507.4, 509.0]:
		g.box(Transform3D(), Vector3(x, y + 0.36, 91.2), Vector3(0.4, 0.72, 0.8), "bois", Color(0.7, 0.5, 0.42), 1.5, "xXzZ")
	t.chair(g.put(Vector3(508.2, y, 90.2)), Color(0.2, 0.22, 0.26))
	g.box(Transform3D(), Vector3(508.0, y + 1.1, 88.5), Vector3(4.4, 2.2, 0.36), "etagere", Color(1.0, 0.92, 0.85), 2.2, "xXYZ")
	_safe(g.put(Vector3(511.3, y, 93.8), -90))
	# the bedroom
	_bed(g.put(Vector3(510.5, y, 97.8), -90), Color(0.75, 0.5, 0.35))
	_chest(g.put(Vector3(511.4, y, 100.6), -90), Vector3(1.4, 0.8, 0.45))
	_wardrobe(g.put(Vector3(506.2, y, 95.45)))
	_wardrobe(g.put(Vector3(508.0, y, 102.3), 180))
	_put_loot("c2", [Vector3(493.8, y + 0.5, 88.68), Vector3(492.0, y + 1.0, 102.3), Vector3(493.6, y + 0.42, 94.6), Vector3(498.44, y + 0.9, 101.6), Vector3(499.3, y + 0.95, 93.7), Vector3(508.2, y + 0.77, 91.2), Vector3(511.36, y + 0.8, 100.6), Vector3(503.0, y + 0.95, 88.7), Vector3(492.9, y + 1.0, 102.3), Vector3(507.6, y + 0.77, 91.1), Vector3(511.36, y + 0.8, 101.0), Vector3(500.2, y + 0.95, 88.7)],
		[0, 180, 0, 90, 0, 180, -90, 0, 180, 180, -90, 0])
	_places("c2", {"entree": [Vector3(501.2, y, 101.8), 180], "lit": [Vector3(510.5, y + 0.55, 97.8), 90], "coffre": [Vector3(510.2, y, 93.8), 90], "cache1": [Vector3(506.2, y, 96.3), 180], "cache2": [Vector3(491.0, y, 100.6), 90],
		"camera1": [Vector3(503.9, y + 2.8, 95.3), -30], "camera2": [Vector3(511.4, y + 2.8, 88.8), -45]})
	_round("c2", "ronde", [Vector3(501.3, y, 98.9), Vector3(496.6, y, 98.9), Vector3(496.6, y, 91.2), Vector3(501.3, y, 91.2), Vector3(505.8, y, 91.6), Vector3(505.8, y, 93.6), Vector3(505.8, y, 91.6), Vector3(501.3, y, 91.4), Vector3(501.3, y, 98.8), Vector3(506.6, y, 98.8), Vector3(508.0, y, 100.4), Vector3(506.6, y, 98.8)])


func jeweller() -> void:
	var y := HIGH + FLOOR
	const TALL := 3.3
	t.room("c3", Rect2(518, 90, 13, 12), TALL, {"S": [[519.0, 523.0, 0.7, 2.6], [526.0, 530.0, 0.7, 2.6]]},
		{"base": HIGH, "floor": "terrazzo", "wall": "papier", "wall_c": Color(0.42, 0.5, 0.62), "wall_m": TALL, "ceiling_c": Color(0.8, 0.82, 0.86)})
	_split(2, 94.6, 518.3, 530.7, y, TALL, "papier", Color(0.42, 0.5, 0.62), [[528.3, 529.7, 0.0, 2.25]])
	_moon(Vector3(521.0, y + 1.7, 101.5), Vector2(3.6, 1.4), Vector3(0, 0, -1))
	_moon(Vector3(528.0, y + 1.7, 101.5), Vector2(3.6, 1.4), Vector3(0, 0, -1))
	_entry(g.put(Vector3(524.5, y, 101.68), 180), Color(0.14, 0.2, 0.28))
	for k in 4:
		_case(g.put(Vector3([521.4, 527.0, 518.75, 530.25][k], y, [98.4, 98.4, 98.0, 98.0][k]), [0, 0, 90, -90][k]), k)
	t.counter(g.put(Vector3(523.4, y, 95.7)), 5.0, 1.0, 0.6, "bois", Color(0.5, 0.4, 0.36), Color(0.2, 0.2, 0.24))
	g.box(Transform3D(), Vector3(521.6, y + 1.18, 95.7), Vector3(0.44, 0.32, 0.36), "metal", Color(0.5, 0.52, 0.56), 1.0)
	_safe(g.put(Vector3(519.2, y, 90.85)), 1.25)
	_chest(g.put(Vector3(524.2, y, 90.7)), Vector3(1.9, 0.76, 0.7), Color(0.6, 0.48, 0.4))
	g.box(Transform3D(), Vector3(527.6, y + 1.0, 90.55), Vector3(2.2, 2.0, 0.4), "etagere", Color(1.0, 0.95, 0.9), 2.0, "xXYZ")
	_screen(g.put(Vector3(524.8, y + 0.745, 90.6)), 2, 0.5)
	g.lamp(Vector3(524.8, y + 1.1, 91.2), Vector2(0.5, 0.3), Color(0.4, 0.75, 1.0), 9.0, Vector3(0, 0.1, 1))
	g.lamp(Vector3(530.2, y + 3.0, 96.6), Vector2(0.4, 0.2), RED, 6.0, Vector3(-1, -1, 0))
	_put_loot("c3", [Vector3(520.9, y + 0.93, 98.4), Vector3(521.9, y + 0.93, 98.4), Vector3(526.5, y + 0.93, 98.4), Vector3(527.5, y + 0.93, 98.4), Vector3(518.75, y + 0.93, 97.5), Vector3(518.75, y + 0.93, 98.5), Vector3(530.25, y + 0.93, 97.5), Vector3(530.25, y + 0.93, 98.5), Vector3(523.6, y + 0.77, 90.8)],
		[0, 0, 0, 0, 90, 90, -90, -90, 0])
	_places("c3", {"entree": [Vector3(524.5, y, 100.8), 180], "coffre": [Vector3(519.4, y, 92.0), 180], "cache1": [Vector3(523.4, y, 94.98), 0], "cache2": [Vector3(525.9, y, 91.0), 0],
		"camera1": [Vector3(530.4, y + 3.0, 101.3), -135], "camera2": [Vector3(518.6, y + 3.0, 95.0), 45], "camera3": [Vector3(530.4, y + 3.0, 90.7), -45]})
	_round("c3", "ronde", [Vector3(524.2, y, 99.9), Vector3(519.9, y, 100.4), Vector3(519.9, y, 96.8), Vector3(524.2, y, 96.9), Vector3(529.0, y, 96.8), Vector3(529.0, y, 92.8), Vector3(521.6, y, 92.8), Vector3(529.0, y, 92.8), Vector3(529.0, y, 96.8), Vector3(528.8, y, 100.4)])


# A glass case, its middle at the origin.
func _case(xf: Transform3D, k: int) -> void:
	g.box(xf, Vector3(0, 0.42, 0), Vector3(2.2, 0.84, 0.7), "blanc", Color(0.16, 0.2, 0.28), 2.0, "xXYzZ")
	g.box(xf, Vector3(0, 0.88, 0), Vector3(2.1, 0.06, 0.6), "blanc", Color(0.75, 0.2, 0.28), 1.0, "xXYzZ")
	g.block(xf, Vector3(0, 0.6, 0), Vector3(2.2, 1.2, 0.7))
	var was := [g.stuff, g.solid, g.mode]
	g.solid = Faces.NONE
	g.stuff = Faces.GLASS
	g.box(xf, Vector3(0, 1.02, 0), Vector3(2.2, 0.3, 0.7), "blanc", Color(0.7, 0.85, 0.92), 1.0, "xXYzZ")
	g.stuff = was[0]
	g.mode = Faces.SELF
	g.box(xf, Vector3(0, 0.93, 0.28), Vector3(1.9, 0.015, 0.02), "tube", Color(1.0, 0.95, 0.8), 1.0, "YZ")
	g.mode = was[2]
	g.solid = was[1]
	g.lamp(xf * Vector3(0, 1.1, 0), Vector2(1.8, 0.4), Color(1.0, 0.93, 0.8), 6.0 + k * 0.01, Vector3.UP)


func bank() -> void:
	var y := HIGH + FLOOR
	const TALL := 3.7
	t.room("c4", Rect2(538, 88, 26, 18), TALL, {"S": [[540.0, 546.0, 0.6, 3.0], [556.0, 562.0, 0.6, 3.0]]},
		{"base": HIGH, "floor": "terrazzo", "floor_c": Color(0.86, 0.84, 0.8), "wall": "lambris", "wall_c": Color(0.86, 0.82, 0.74), "wall_m": TALL})
	var c := Color(0.86, 0.82, 0.74)
	_split(2, 97.0, 538.3, 563.7, y, TALL, "lambris", c, [[544.5, 553.5, 1.08, 2.6], [555.4, 556.9, 0.0, 2.25]])
	_split(0, 554.0, 88.3, 96.92, y, TALL, "lambris", c, [[93.6, 95.1, 0.0, 2.25]])
	_split(0, 558.6, 88.3, 96.92, y, TALL, "blanc", Color(0.55, 0.58, 0.64), [[91.3, 93.3, 0.0, 2.4]], Color(0.75, 0.78, 0.84))
	for m: Array in [[Vector3(543.0, y + 1.9, 105.5), Vector2(5.0, 1.8), Vector3(0, 0, -1)], [Vector3(559.0, y + 1.9, 105.5), Vector2(5.0, 1.8), Vector3(0, 0, -1)]]:
		_moon(m[0], m[1], m[2])
	_entry(g.put(Vector3(551.0, y, 105.68), 180), Color(0.25, 0.3, 0.36))
	# the hall
	t.counter(g.put(Vector3(549.0, y, 97.3)), 9.4, 1.08, 0.6, "bois", Color(0.62, 0.46, 0.38), Color(0.92, 0.9, 0.86))
	for x: float in [543.6, 551.0, 558.4]:
		t.column(Vector3(x, y, 100.9), TALL, 0.3, Color(0.92, 0.9, 0.84))
	for k in 3:
		_sofa(g.put(Vector3(541.2 + k * 2.2, y, 104.6), 180), Color(0.25, 0.3, 0.42), 1.6)
	_chest(g.put(Vector3(562.6, y, 101.4), -90), Vector3(2.4, 1.0, 0.6), Color(0.6, 0.46, 0.38))
	_plant(Vector3(539.0, y, 97.9))
	_plant(Vector3(563.0, y, 104.9))
	_rug(Vector3(551.0, y, 102.8), Vector2(2.4, 5.0), Color(0.6, 0.65, 0.9))
	# behind the counter
	for k in 3:
		g.box(Transform3D(), Vector3(546.0 + k * 3.0, y + 0.8, 96.2), Vector3(1.6, 0.06, 0.6), "bois", Color(0.75, 0.6, 0.5), 1.5, "xXYyzZ")
		for s: float in [-0.76, 0.76]:
			g.box(Transform3D(), Vector3(546.0 + k * 3.0 + s, y + 0.385, 96.2), Vector3(0.05, 0.77, 0.56), "bois", Color(0.7, 0.55, 0.46), 1.5, "xXzZ")
		g.block(Transform3D(), Vector3(546.0 + k * 3.0, y + 0.4, 96.2), Vector3(1.6, 0.8, 0.6))
	_chest(g.put(Vector3(541.4, y, 90.0)), Vector3(2.2, 0.76, 0.9), Color(0.5, 0.36, 0.3))
	t.chair(g.put(Vector3(541.4, y, 89.1)), Color(0.2, 0.22, 0.26))
	g.box(Transform3D(), Vector3(546.6, y + 1.0, 88.6), Vector3(4.0, 2.0, 0.5), "metal", Color(0.8, 0.84, 0.88), 1.4)
	g.box(Transform3D(), Vector3(551.2, y + 1.0, 88.6), Vector3(3.0, 2.0, 0.5), "etagere", Color(1.0, 0.95, 0.9), 2.0, "xXYZ")
	_screen(g.put(Vector3(541.9, y + 0.745, 89.9)), 3, 0.5)
	# the vault, its boxes and its trolleys
	g.box(Transform3D(), Vector3(561.2, y + 1.5, 88.5), Vector3(4.9, 3.0, 0.36), "metal", Color(0.9, 0.86, 0.7), 0.8)
	g.box(Transform3D(), Vector3(563.5, y + 1.5, 92.6), Vector3(0.36, 3.0, 8.4), "metal", Color(0.9, 0.86, 0.7), 0.8)
	for k in 2:
		_chest(g.put(Vector3(561.0, y, [90.2, 95.4][k])), Vector3(2.2, 0.9, 0.8), Color(0.5, 0.54, 0.6), "metal")
	g.tube(Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(558.54, y + 1.2, 94.6)), 0.24, 1.0, 1.0, 20, "metal", Color(0.8, 0.84, 0.9))  # the round door, open
	g.lamp(Vector3(561.0, y + 3.5, 92.4), Vector2(1.2, 0.3), Color(0.9, 0.96, 1.0), 26.0)
	g.lamp(Vector3(556.3, y + 3.5, 92.4), Vector2(0.3, 1.4), Color(0.9, 0.96, 1.0), 12.0)
	g.lamp(Vector3(541.6, y + 1.2, 90.6), Vector2(0.5, 0.3), Color(0.4, 0.75, 1.0), 12.0, Vector3(0, 0.1, 1))
	g.lamp(Vector3(551.0, y + 3.5, 98.6), Vector2(3.0, 0.2), RED, 9.0)
	_put_loot("c4", [Vector3(560.4, y + 0.9, 90.2), Vector3(561.6, y + 0.9, 90.2), Vector3(560.4, y + 0.9, 95.4), Vector3(561.6, y + 0.9, 95.4), Vector3(546.0, y + 0.83, 96.2), Vector3(549.0, y + 0.83, 96.2), Vector3(552.0, y + 0.83, 96.2), Vector3(540.8, y + 0.76, 90.0), Vector3(562.6, y + 1.0, 100.8), Vector3(562.6, y + 1.0, 102.0)],
		[180, 180, 0, 0, 0, 0, 0, 180, -90, -90])
	_places("c4", {"entree": [Vector3(551.0, y, 104.8), 180], "coffre": [Vector3(557.7, y, 92.3), 90], "cache1": [Vector3(548.0, y, 98.2), 0], "cache2": [Vector3(543.6, y, 101.7), 180],
		"camera1": [Vector3(538.7, y + 3.4, 97.4), 45], "camera2": [Vector3(563.3, y + 3.4, 97.4), -45], "camera3": [Vector3(554.4, y + 3.4, 96.6), 160], "camera4": [Vector3(538.7, y + 3.4, 88.8), 45]})
	_round("c4", "ronde", [Vector3(541.0, y, 102.6), Vector3(547.4, y, 102.6), Vector3(554.6, y, 102.6), Vector3(560.8, y, 102.6), Vector3(560.8, y, 99.0), Vector3(554.6, y, 99.0), Vector3(547.4, y, 99.2), Vector3(541.0, y, 99.2)])
	_round("c4", "tour", [Vector3(556.2, y, 95.8), Vector3(556.2, y, 89.8), Vector3(556.2, y, 94.4), Vector3(551.0, y, 94.4), Vector3(543.0, y, 93.2), Vector3(551.0, y, 94.4)])


func _put_loot(name: String, list: Array, turns: Array) -> void:
	for k in list.size():
		t.spot("%s_butin%d" % [name, k + 1], list[k], turns[k])


func _places(name: String, list: Dictionary) -> void:
	for key: String in list:
		t.spot("%s_%s" % [name, key], list[key][0], list[key][1])


func _round(name: String, what: String, list: Array) -> void:
	for k in list.size():
		t.spot("%s_%s%d" % [name, what, k + 1], list[k], 0)


# --- out in the open ---

# Bars, a bench and what one lifts, on the sand.
func gym() -> void:
	g.solid = Faces.GROUND
	g.box(Transform3D(), Vector3(166.5, -0.1, 200.6), Vector3(9.0, 0.5, 5.6), "planches", Color.WHITE, 3.0, "Y")
	g.solid = Faces.WALL
	g.box(Transform3D(), Vector3(166.5, -0.1, 200.6), Vector3(9.0, 0.5, 5.6), "blanc", Color(1.0, 0.6, 0.25), 3.0, "xXzZ")  # down into the sand, which slopes
	var y := 0.15
	for x: float in [163.4, 165.2]:
		g.box(Transform3D(), Vector3(x, y + 1.15, 199.2), Vector3(0.09, 2.3, 0.09), "metal", Color(1.0, 0.75, 0.2), 1.0, "xXzZ")
	g.bar(Vector3(163.4, y + 2.25, 199.2), Vector3(165.2, y + 2.25, 199.2), 0.05, "metal", Color(1.0, 0.8, 0.3))
	t.bench(g.put(Vector3(168.6, y, 199.4)), Color(0.2, 0.2, 0.24))
	for s: float in [-1.0, 1.0]:
		g.box(Transform3D(), Vector3(168.6 + s * 0.62, y + 0.6, 198.86), Vector3(0.07, 1.2, 0.07), "metal", Color(1.0, 0.75, 0.2), 1.0, "xXzZ")
		g.tube(Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(168.6 + s * 0.95 + 0.06, y + 1.16, 198.86)), 0.12, 0.3, 0.3, 12, "blanc", Color(0.12, 0.12, 0.14))
		g.disc(Transform3D(Basis(Vector3.BACK, -PI / 2.0), Vector3(168.6 + s * 0.95 + 0.06, y + 1.16, 198.86)), 0.3, 12, "blanc", Color(0.12, 0.12, 0.14))
	g.bar(Vector3(167.4, y + 1.16, 198.86), Vector3(169.8, y + 1.16, 198.86), 0.035, "metal", Color(0.9, 0.92, 0.95), true)
	for x: float in [163.2, 169.8]:
		g.box(Transform3D(), Vector3(x, 1.7, 203.2), Vector3(0.14, 3.2, 0.14), "bois", Color(0.9, 0.75, 0.6), 1.0, "xXzZ")
	t.board(t.Board.GYM, g.put(Vector3(166.5, 3.4, 203.2), 180), 6.6, Color(1.0, 0.6, 0.3), true)
	t.spot("gym", Vector3(166.5, y, 201.6), 180)
	t.spot("gym_barre", Vector3(164.3, y, 199.7), 180)
	t.spot("gym_banc", Vector3(168.6, y, 200.3), 180)


# Cars fly off its high end, towards -z of its frame.
func ramp(p: Vector3, degrees: float, name: String, long := 6.4, wide := 3.6, tall := 1.5) -> void:
	const LOW := -0.25  # it goes down into the sand, which slopes
	var xf: Transform3D = g.put(p, degrees)
	var w := wide / 2.0
	var l := long / 2.0
	var up := (xf.basis * Vector3(0, long, tall)).normalized()
	var fine := g.fine
	g.fine = 2.0
	g.solid = Faces.GROUND
	for k in 6:  # chevrons
		var a := float(k) / 6.0
		var b := float(k + 1) / 6.0
		g.face([xf * Vector3(-w, a * tall, l - a * long), xf * Vector3(w, a * tall, l - a * long), xf * Vector3(w, b * tall, l - b * long), xf * Vector3(-w, b * tall, l - b * long)], [up, up, up, up],
			[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], "planches", [Color(1.0, 0.55, 0.15), Color(0.98, 0.95, 0.9)][k % 2])
	g.fine = 0.0
	g.solid = Faces.WALL
	for s: float in [-1.0, 1.0]:
		var out := xf.basis * Vector3(s, 0, 0)
		var pts := [xf * Vector3(-w, LOW, -l), xf * Vector3(-w, LOW, l), xf * Vector3(-w, 0, l), xf * Vector3(-w, tall, -l)]
		if s > 0.0:
			pts = [xf * Vector3(w, LOW, l), xf * Vector3(w, LOW, -l), xf * Vector3(w, tall, -l), xf * Vector3(w, 0, l)]
		g.face(pts, [out, out, out, out], [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], "bois", Color(0.8, 0.7, 0.62))
	var back := xf.basis * Vector3.FORWARD
	var front := -back
	g.solid = Faces.NONE
	g.face([xf * Vector3(-w, LOW, l), xf * Vector3(w, LOW, l), xf * Vector3(w, 0, l), xf * Vector3(-w, 0, l)], [front, front, front, front], [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], "bois", Color(0.7, 0.6, 0.52))
	for e: Array in [[LOW, tall - 0.45, Faces.WALL], [tall - 0.45, tall, Faces.NONE]]:  # its lip stops no car that comes up
		g.solid = e[2]
		g.face([xf * Vector3(w, e[0], -l), xf * Vector3(-w, e[0], -l), xf * Vector3(-w, e[1], -l), xf * Vector3(w, e[1], -l)], [back, back, back, back], [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], "bois", Color(0.7, 0.6, 0.52))
	g.solid = Faces.WALL
	g.fine = fine
	t.spot(name, xf * Vector3(0, 0.05, l + 1.0), degrees + 180.0)


func hoop(p: Vector3, degrees: float) -> void:
	var xf: Transform3D = g.put(p, degrees)
	g.tube(xf, 3.6, 0.08, 0.06, 7, "metal", Color(0.3, 0.45, 0.5), 1, false)
	kit._basket(xf)
	t.take()
	g.block(xf, Vector3(0, 1.0, 0), Vector3(0.2, 2.0, 0.2))
	t.spot("panier", xf * Vector3(0, 0, 5.6), degrees + 180.0)


func cash(p: Vector3, degrees: float, name: String) -> void:
	var xf: Transform3D = g.put(p, degrees)
	g.box(xf, Vector3(0, 0.95, 0.1), Vector3(0.86, 1.7, 0.34), "blanc", Color(0.2, 0.32, 0.55), 2.0, "xXYZ")
	g.box(xf, Vector3(0, 0.95, 0.3), Vector3(0.6, 0.05, 0.16), "metal", Color(0.8, 0.82, 0.86), 1.0)
	var was := [g.mode, g.fine, g.solid]
	g.solid = Faces.NONE
	g.fine = 0.0
	g.mode = Faces.NEON
	g.quad(xf * Vector3(-0.24, 1.14, 0.276), xf.basis.x * 0.48, Vector3(0, 0.36, 0), "ecrans", Vector2(0.51, 0.49), Vector2(0.99, 0.01))
	g.box(xf, Vector3(0, 1.72, 0.27), Vector3(0.7, 0.12, 0.03), "tube", Color(0.4, 0.8, 1.0), 1.0, "Z")
	g.mode = was[0]
	g.fine = was[1]
	g.solid = was[2]
	g.lamp(xf * Vector3(0, 1.4, 0.6), Vector2(0.5, 0.3), Color(0.5, 0.8, 1.0), 14.0, xf.basis.z)
	t.spot(name, xf * Vector3(0, 0, 1.2), degrees + 180.0)
