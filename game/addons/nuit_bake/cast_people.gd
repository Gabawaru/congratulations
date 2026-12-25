extends RefCounted
# The people of the story mode, made from the main character (cast.gd calls this on the options "woman",
# "hair", "pose_of" and on every head): another figure, another face, more hair, and the poses none of
# the original files has. Everything here works at rest, in the model's space: metres, y up, facing +z.

const FACE := Vector2(1525, 409)  # where the face is on its picture (2048 pixels), lying on its side

# How wide a woman is compared with him, by height: [height, x, z]
const FIGURE := [[0.0, 0.90, 0.92], [0.10, 0.86, 0.94], [0.30, 0.92, 0.94], [0.52, 0.93, 0.95], [0.78, 1.06, 1.03], [0.92, 1.11, 1.08],
	[1.00, 1.05, 1.04], [1.10, 0.84, 0.90], [1.18, 0.81, 0.87], [1.28, 0.86, 0.95], [1.40, 0.86, 0.92], [1.48, 0.80, 0.84], [1.56, 0.90, 0.92], [1.60, 0.93, 0.98], [1.70, 1.0, 1.0]]
const ARM := Vector3(0.1516, 1.4406, -0.0555)
const WRIST := 0.7133
const NARROWER := 0.024  # each shoulder comes in by this much

# Where the limbs point, facing +z; x: outwards. "still": the feet stay flat.
const POSES := {
	"sit": {"UpLeg": Vector3(0.16, -0.10, 1.0), "Leg": Vector3(0.0, -1.0, 0.10), "Arm": Vector3(0.22, -0.9, 0.22), "ForeArm": Vector3(-0.18, -0.42, 0.9), "flat": true},
	"drive": {"UpLeg": Vector3(0.14, 0.06, 1.0), "Leg": Vector3(0.0, -0.75, 0.62), "Arm": Vector3(0.12, -0.62, 0.62), "ForeArm": Vector3(-0.10, 0.22, 1.0), "flat": true},
	"aim": {"RightArm": Vector3(-0.10, -0.06, 1.0), "RightForeArm": Vector3(-0.06, 0.02, 1.0), "LeftArm": Vector3(-0.42, -0.28, 0.9), "LeftForeArm": Vector3(-0.62, 0.18, 0.9)},
	"hands_up": {"Arm": Vector3(0.62, 0.72, 0.12), "ForeArm": Vector3(-0.12, 1.0, 0.10)},
	"talk": {"RightArm": Vector3(0.24, -0.88, 0.30), "RightForeArm": Vector3(-0.10, 0.34, 0.95), "LeftArm": Vector3(0.20, -0.95, 0.10), "LeftForeArm": Vector3(-0.30, -0.30, 0.85), "sway": Vector3(0.30, 0.34, 0.0), "turns": 3},
	"phone": {"RightArm": Vector3(0.22, -0.72, 0.52), "RightForeArm": Vector3(-0.30, 0.95, 0.12)},
	"carry": {"Arm": Vector3(0.12, -0.86, 0.36), "ForeArm": Vector3(-0.12, 0.06, 1.0)},
	"hello": {"RightArm": Vector3(0.80, 0.42, 0.22), "RightForeArm": Vector3(0.10, 1.0, 0.20), "sway": Vector3(0.62, 0.0, 0.0), "turns": 5},
	"cheer": {"Arm": Vector3(0.66, 0.70, 0.10), "ForeArm": Vector3(0.0, 1.0, 0.10), "sway": Vector3(0.55, 0.0, 0.0), "turns": 2},
}


static func figure(y: float) -> Vector2:
	for i in range(1, FIGURE.size()):
		if y <= FIGURE[i][0]:
			var t := smoothstep(0.0, 1.0, (y - FIGURE[i - 1][0]) / (FIGURE[i][0] - FIGURE[i - 1][0]))
			return Vector2(lerpf(FIGURE[i - 1][1], FIGURE[i][1], t), lerpf(FIGURE[i - 1][2], FIGURE[i][2], t))
	return Vector2.ONE


# Another figure on the same bones; the shoulders come closer, with the arms.
static func reshape(all: Dictionary, skin: Skin, bones: Skeleton3D, place: Transform3D, moves: Dictionary) -> void:
	var arm := {}
	for i in skin.get_bind_count():
		var bone := bones.get_bone_name(skin.get_bind_bone(i)).to_lower()
		arm[i] = "arm" in bone or "hand" in bone or "f_" in bone or "thumb" in bone or "palm" in bone or "index" in bone or "wrist" in bone
	var back := place.affine_inverse()
	for i in all.v.size():
		var p: Vector3 = place * (all.v[i] as Vector3)
		var held := 0.0
		for j in 4:
			held += all.weights[i * 4 + j] if arm.get(all.bones[i * 4 + j], false) else 0.0
		var side := signf(p.x)
		var body := p
		var f := figure(p.y)
		var axis := side * 0.082 * (1.0 - smoothstep(0.80, 0.98, p.y))  # each leg about its own middle
		body.x = axis + (p.x - axis) * f.x
		body.z = p.z * f.y
		if p.y > 1.16 and p.y < 1.46 and p.z > 0.0:
			body.z += 0.030 * exp(-pow((absf(p.x) - 0.068) / 0.052, 2.0) - pow((p.y - 1.305) / 0.058, 2.0)) * smoothstep(0.0, 0.05, p.z)
		var limb := p
		var thin := lerpf(0.9, 0.82, smoothstep(0.16, 0.45, absf(p.x)))
		limb.y = ARM.y + (p.y - ARM.y) * thin
		limb.z = ARM.z + (p.z - ARM.z) * thin
		if absf(p.x) > WRIST:
			limb.x = side * (WRIST + (absf(p.x) - WRIST) * 0.88)
		all.v[i] = back * body.lerp(limb, clampf(held, 0.0, 1.0))
	for side: Array in [["mixamorig_LeftArm", -1.0], ["mixamorig_RightArm", 1.0]]:
		var b := bones.find_bone(side[0])
		var over := bones.get_bone_global_rest(bones.get_bone_parent(b))
		var rest := bones.get_bone_rest(b)
		var moved: Vector3 = over.basis.inverse() * Vector3(NARROWER * side[1], 0, 0)
		rest.origin += moved
		bones.set_bone_rest(b, rest)
		bones.reset_bone_pose(b)
		for role: String in moves:
			var a: Animation = moves[role].animation
			var t := a.find_track(NodePath("Skeleton:" + side[0]), Animation.TYPE_POSITION_3D)
			if t >= 0:
				for k in a.track_get_key_count(t):
					a.track_set_key_value(t, k, (a.track_get_key_value(t, k) as Vector3) + moved)


# --- the face ---

# Face coordinates (as seen from the front, 4 per pixel) to a pixel of the picture.
static func _on(x: float, y: float) -> Vector2:
	return FACE + Vector2(1271.0 - y, x) / 4.0


static func _stroke(image: Image, line: Array, wide: Array, color: Color, strength: float) -> void:
	for k in line.size() - 1:
		var a := _on(line[k].x, line[k].y)
		var b := _on(line[k + 1].x, line[k + 1].y)
		var r := maxf(wide[k], wide[k + 1]) / 4.0 + 1.0
		var low := (a.min(b) - Vector2(r, r)).floor()
		var far := (a.max(b) + Vector2(r, r)).ceil()
		for x in range(int(low.x), int(far.x) + 1):
			for y in range(int(low.y), int(far.y) + 1):
				var p := Vector2(x + 0.5, y + 0.5)
				var t := clampf((p - a).dot(b - a) / maxf((b - a).length_squared(), 0.001), 0.0, 1.0)
				var w := lerpf(wide[k], wide[k + 1], t) / 8.0
				var s := (1.0 - smoothstep(w - 0.5, w + 0.6, p.distance_to(a.lerp(b, t)))) * strength
				if s > 0.0:
					image.set_pixel(x, y, image.get_pixel(x, y).lerp(color, s))


# The colours on both sides of a box instead of what is drawn in it.
static func _wipe(image: Image, x0: int, x1: int, y0: int, y1: int, inside: Callable) -> void:
	for y in range(y0, y1, 2):
		var left := image.get_pixelv(_on(x0, y))
		var right := image.get_pixelv(_on(x1, y))
		for x in range(x0, x1, 2):
			if inside.call(Vector2(x, y)):
				image.set_pixelv(_on(x, y), left.lerp(right, float(x - x0) / (x1 - x0)))


static func shave(image: Image) -> void:
	_wipe(image, 704, 872, 1024, 1172, func(_p: Vector2) -> bool: return true)


static func womans_face(image: Image, lips: Color) -> void:
	shave(image)
	for right in [false, true]:  # no rings under the eyes
		var m := func(x: float) -> float: return 1581.0 - x if right else x
		var a := [Vector2(735, 560), Vector2(738, 610), Vector2(668, 725), Vector2(604, 790), Vector2(574, 752), Vector2(628, 692), Vector2(700, 612), Vector2(712, 566)]
		var shape := PackedVector2Array(a.map(func(p: Vector2) -> Vector2: return Vector2(m.call(p.x), p.y)))
		var x0 := int(minf(m.call(560.0), m.call(745.0)))
		_wipe(image, x0, x0 + 185, 556, 792, func(p: Vector2) -> bool: return Geometry2D.is_point_in_polygon(p, shape))
		var lash := [Vector2(414, 548), Vector2(447, 572), Vector2(470, 520), Vector2(520, 462), Vector2(585, 434), Vector2(645, 452), Vector2(700, 505)]
		_stroke(image, lash.map(func(p: Vector2) -> Vector2: return Vector2(m.call(p.x), p.y)), [6.0, 20.0, 20.0, 17.0, 14.0, 12.0, 8.0], Color(0.16, 0.09, 0.10), 0.95)
		var brow := [Vector2(420, 372), Vector2(500, 322), Vector2(600, 322), Vector2(694, 356)]
		_stroke(image, brow.map(func(p: Vector2) -> Vector2: return Vector2(m.call(p.x), p.y)), [5.0, 13.0, 17.0, 13.0], Color(0.30, 0.20, 0.17), 0.55)
		var cheek := _on(m.call(395.0), 812.0)
		for x in range(-26, 27):
			for y in range(-26, 27):
				var s := exp(-(x * x + y * y) / 210.0) * 0.26
				var at := Vector2i(cheek) + Vector2i(x, y)
				if s > 0.01:
					image.set_pixelv(at, image.get_pixelv(at).lerp(Color(0.93, 0.50, 0.48), s))
	_stroke(image, [Vector2(684, 936), Vector2(735, 872), Vector2(766, 850), Vector2(791, 858), Vector2(816, 850), Vector2(846, 872), Vector2(894, 936)], [10.0, 34.0, 44.0, 40.0, 44.0, 34.0, 10.0], lips, 0.85)
	_stroke(image, [Vector2(684, 940), Vector2(735, 966), Vector2(791, 984), Vector2(846, 966), Vector2(894, 940)], [10.0, 42.0, 58.0, 42.0, 10.0], lips.lightened(0.1), 0.85)


# --- more hair ---

# Locks from the skull down: [start, through, through, end] each, thick then pointed. How much of the head's
# own moves they follow goes down with them: long hair lies on the back.
static func hair(all: Dictionary, kind: String, material: int, place: Transform3D, head: int, back: int, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + seed_
	var locks := []
	var add := func(points: Array, wide: float, thick: float) -> void: locks.append([points, wide, thick])
	var around := func(deg: float, r: float, y: float, z := -0.045) -> Vector3:
		return Vector3(sin(deg_to_rad(deg)) * r, y, z - cos(deg_to_rad(deg)) * r * 1.12)
	var frame := func(low: float) -> void:  # on both sides of the face
		for s: float in [-1.0, 1.0]:
			add.call([Vector3(s * 0.072, 1.775, 0.030), Vector3(s * 0.108, 1.71, 0.030), Vector3(s * 0.108, 1.64, 0.036), Vector3(s * 0.088, low, 0.044)], 0.040, 0.020)
			add.call([Vector3(s * 0.085, 1.79, -0.02), Vector3(s * 0.122, 1.71, -0.015), Vector3(s * 0.120, 1.62, -0.008), Vector3(s * 0.096, low - 0.03, 0.0)], 0.050, 0.022)
	match kind:
		"long":
			frame.call(1.52)
			for k in 11:
				var deg := -88.0 + 176.0 * k / 10.0 + rng.randf_range(-4, 4)
				add.call([around.call(deg, 0.085, 1.82), around.call(deg, 0.122, 1.72), around.call(deg, 0.118, 1.52), around.call(deg * 0.9, 0.108, 1.24 + rng.randf_range(-0.04, 0.06), -0.055)], 0.064, 0.026)
			for k in 8:
				var deg := -70.0 + 140.0 * k / 7.0
				add.call([around.call(deg, 0.07, 1.84), around.call(deg, 0.108, 1.74), around.call(deg, 0.106, 1.56), around.call(deg * 0.9, 0.10, 1.34, -0.055)], 0.060, 0.022)
		"carre":
			frame.call(1.555)
			for k in 13:
				var deg := -100.0 + 200.0 * k / 12.0
				add.call([around.call(deg, 0.082, 1.83), around.call(deg, 0.124, 1.74), around.call(deg, 0.130, 1.64), around.call(deg, 0.100, 1.545 + rng.randf_range(-0.012, 0.012))], 0.062, 0.028)
		"queue":
			frame.call(1.60)
			for k in 9:  # pulled back towards the ribbon
				var deg := -105.0 + 210.0 * k / 8.0
				add.call([around.call(deg, 0.105, 1.70), around.call(deg * 0.8, 0.112, 1.76), around.call(deg * 0.4, 0.122, 1.80), Vector3(0, 1.80, -0.195)], 0.055, 0.022)
			for k in 9:
				var a := TAU * k / 9.0
				var o := Vector3(cos(a) * 0.030, sin(a) * 0.022, 0)
				add.call([Vector3(0, 1.80, -0.185) + o * 0.5, Vector3(0, 1.80, -0.245) + o * 1.4, Vector3(0, 1.64, -0.262) + o * 1.7, Vector3(0, 1.42 + rng.randf_range(-0.05, 0.05), -0.205) + o * 0.7], 0.044, 0.030)
		"chignon":
			frame.call(1.61)
			for k in 9:
				var deg := -105.0 + 210.0 * k / 8.0
				add.call([around.call(deg, 0.104, 1.69), around.call(deg * 0.8, 0.112, 1.76), around.call(deg * 0.4, 0.12, 1.81), Vector3(0, 1.835, -0.165)], 0.055, 0.022)
			for k in 10:
				var a := TAU * k / 10.0
				var o := Vector3(cos(a), sin(a) * 0.8, sin(a) * -0.6)
				add.call([Vector3(0, 1.855, -0.175) + o * 0.020, Vector3(0, 1.865, -0.185) + o * 0.062, Vector3(0, 1.865, -0.215) + o.rotated(Vector3(0, 0.6, -0.8).normalized(), 0.9) * 0.058, Vector3(0, 1.86, -0.235)], 0.050, 0.036)
	var to_skeleton := place.affine_inverse()
	for lock: Array in locks:
		var points: Array = lock[0]
		var base: int = all.v.size()
		const SIDES := 6
		const RINGS := 7
		for ring in RINGS + 1:
			var t := float(ring) / RINGS
			var p: Vector3 = _curve(points, t)
			var along: Vector3 = (_curve(points, minf(t + 0.05, 1.0)) - _curve(points, maxf(t - 0.05, 0.0))).normalized()
			var out: Vector3 = p - Vector3(0, p.y, -0.05)
			out = (out - along * out.dot(along)).normalized()
			var side := along.cross(out).normalized()
			var size := pow(sin(PI * (0.16 + 0.84 * t)), 0.55) if t > 0.45 else lerpf(0.72, 1.0, smoothstep(0.0, 0.45, t))
			size = maxf(size, 0.02)
			for k in SIDES:
				var a := TAU * k / SIDES
				var o := side * cos(a) * float(lock[1]) * 0.5 * size + out * sin(a) * float(lock[2]) * 0.5 * size
				var n := (side * cos(a) / float(lock[1]) + out * sin(a) / float(lock[2])).normalized()
				all.v.append(to_skeleton * (p + o))
				all.n.append((to_skeleton.basis * n).normalized())
				all.uv.append(Vector2((k + 0.5) / SIDES, lerpf(0.04, 0.96, t)))
				all.mat.append(material)
				var down := smoothstep(1.62, 1.42, p.y) * 0.85 if kind != "queue" else smoothstep(1.62, 1.40, p.y) * 0.4
				all.bones.append_array([head, back, 0, 0])
				all.weights.append_array([1.0 - down, down, 0.0, 0.0])
		for ring in RINGS:
			for k in SIDES:
				var a := base + ring * SIDES + k
				var b := base + ring * SIDES + (k + 1) % SIDES
				all.idx.append_array([a, b, a + SIDES, b, b + SIDES, a + SIDES])


static func _curve(p: Array, t: float) -> Vector3:
	var at := t * (p.size() - 1)
	var i := mini(int(at), p.size() - 2)
	var a: Vector3 = p[maxi(i - 1, 0)]
	var d: Vector3 = p[mini(i + 2, p.size() - 1)]
	return (p[i] as Vector3).cubic_interpolate(p[i + 1], a, d, at - i)


# Streaks, lighter near the crown: grey, the dye gives the colour.
static func hair_picture() -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var out := Image.create(48, 64, false, Image.FORMAT_RGBA8)
	for x in 48:
		var streak := 0.52 + rng.randf_range(-0.10, 0.10)
		for y in 64:
			var l := streak + 0.16 * exp(-pow((y - 17.0) / 6.0, 2.0)) - 0.12 * smoothstep(40, 64, y)
			out.set_pixel(x, y, Color(l, l, l))
	return out


# --- poses ---

# The limbs of a move, held where `pose` says (see POSES); the rest of the body goes on moving.
# limbs: what this skeleton calls LeftArm, RightForeArm... when it is not made like the others.
static func posed(base: Animation, name: String, bones: Skeleton3D, stage: Skeleton3D, hold: Callable, limbs := {}) -> Animation:
	var pose: Dictionary = POSES[name]
	var out: Animation = base.duplicate(true)
	out.loop_mode = Animation.LOOP_LINEAR
	var find := func(end: String) -> int:
		if not limbs.is_empty():
			return bones.find_bone(limbs.get(end, ""))
		for b in bones.get_bone_count():
			if bones.get_bone_name(b).ends_with(end):
				return b
		return -1
	var frames := maxi(roundi(out.length * 30.0), 1)
	var turns := {}
	for f in range(0, frames + 1, 2):
		var at := minf(f / 30.0, out.length)
		hold.call(stage, base, at)
		for side: Array in [["Left", 1.0], ["Right", -1.0]]:
			for chain: Array in [["UpLeg", "Leg"], ["Leg", "Foot"], ["Arm", "ForeArm"], ["ForeArm", "Hand"]]:
				var way: Variant = pose.get(side[0] + chain[0], pose.get(chain[0]))
				var b: int = find.call(side[0] + chain[0])
				var next: int = find.call(side[0] + chain[1])
				if way == null or b < 0 or next < 0:
					continue
				var to := Vector3((way as Vector3).x * side[1], way.y, way.z)
				if pose.has("sway") and chain[0] == "ForeArm":
					var w := TAU * at / out.length * float(pose.turns) + (0.0 if side[1] < 0 else 2.1)
					to += Vector3(sin(w) * pose.sway.x * side[1], cos(w * 0.5) * pose.sway.y, 0) * (1.0 if side[1] < 0 else 0.5)
				to = to.normalized()
				var over := stage.get_bone_global_pose(bones.get_bone_parent(b)).basis.get_rotation_quaternion()
				var rest := over * bones.get_bone_rest(b).basis.get_rotation_quaternion()
				var points := (rest * bones.get_bone_rest(next).origin).normalized()
				var turned := (over.inverse() * (Quaternion(points, to) * rest)).normalized()
				stage.set_bone_pose_rotation(b, turned)
				turns.get_or_add(b, []).append([at, turned])
				if pose.get("flat", false) and chain[0] == "Leg":
					var up := bones.get_bone_global_rest(next).basis.get_rotation_quaternion()
					var foot := (stage.get_bone_global_pose(b).basis.get_rotation_quaternion().inverse() * up).normalized()
					turns.get_or_add(next, []).append([at, foot])
	for b: int in turns:
		var path := NodePath("Skeleton:" + bones.get_bone_name(b))
		var old := out.find_track(path, Animation.TYPE_ROTATION_3D)
		if old >= 0:
			out.remove_track(old)
		var t := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(t, path)
		for key: Array in turns[b]:
			out.rotation_track_insert_key(t, key[0], key[1])
	return out


# --- heads ---

# Where a hat and glasses go: the top of the skull, the middle of the eyes and half the width there, in the
# space of the head's bone (ears and hair apart: only what is near the middle counts for the top).
# limbs.Head: the bone of a head called otherwise; limbs.face: how far up it, on the way to the top, the face is.
static func measure(all: Dictionary, skin: Skin, bones: Skeleton3D, place: Transform3D, limbs := {}) -> Dictionary:
	var head := bones.find_bone(limbs.get("Head", ""))
	for b in bones.get_bone_count():
		if bones.get_bone_name(b).ends_with("mixamorig_Head"):
			head = b
	if head < 0:
		return {}
	var on := {}
	for i in skin.get_bind_count():
		var b := skin.get_bind_bone(i)
		while b >= 0 and b != head:
			b = bones.get_bone_parent(b)
		on[i] = b == head
	var at := bones.get_bone_global_rest(head)
	var top := -INF
	var front := {}  # height, by 2 cm -> how far forward near the middle
	var wide := {}
	for i in all.v.size():
		var w := 0.0
		for j in 4:
			w += all.weights[i * 4 + j] if on.get(all.bones[i * 4 + j], false) else 0.0
		if w < 0.6:
			continue
		var p: Vector3 = place * (all.v[i] as Vector3)
		var y := roundi((p.y - at.origin.y) / 0.02)
		if absf(p.x) < 0.035:
			top = maxf(top, p.y)
			front[y] = maxf(front.get(y, -INF), p.z)
		wide[y] = maxf(wide.get(y, 0.0), absf(p.x))
	var out := {"bone": bones.get_bone_name(head), "at": at, "top": top, "front": front, "wide": wide}
	if limbs.has("face"):
		out.lift = (top - at.origin.y) * float(limbs.face)
	return out
