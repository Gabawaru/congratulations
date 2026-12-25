extends Node3D
# What the players can hold: the impulse pistol (whoever it touches takes a nap on the spot), the paint sprayer, the
# confetti cannon; and the phone, as a camera. There is no blood here: people lie down, snore, and get up again. The one
# who shoots says who is touched (with a little help), the host decides what comes of it.

const Pad := preload("res://scripts/nuit/pad.gd")
const Quality := preload("res://scripts/nuit/quality.gd")
const Sound := preload("res://scripts/sound.gd")
const Car := preload("res://scripts/histoire/car.gd")
const Citizens := preload("res://scripts/histoire/citizens.gd")
const Folk := preload("res://scripts/histoire/folk.gd")
const People := preload("res://scripts/histoire/people.gd")
const Roads := preload("res://scripts/histoire/roads.gd")

# metres, share of the charge one shot takes, seconds between two, sound
const ARMS := {"impulsion": [38.0, 0.22, 0.34, "arm_pulse"], "peinture": [9.5, 0.045, 0.12, "arm_paint"], "confettis": [11.0, 0.45, 0.9, "arm_confetti"]}
const ORDER := ["impulsion", "peinture", "confettis"]
const PAINTS := [Color("#ff4f8a"), Color("#36c8e8"), Color("#ffd23c"), Color("#6be07a"), Color("#a06bff"), Color("#ff8a3c")]
const SPLATS := 60
const WHY := ["Une impulsion dans le mollet. Le mollet a prévenu tout le monde.", "Le courant est passé. Dans l'autre sens.", "Tu as vu ta vie défiler. En basse définition.", "Tes cheveux sont restés debout. Toi, non.", "Un disjoncteur t'a disjoncté. C'est dans le nom."]

var story: Node3D
var held := ""
var charge := 1.0
var selfie := false
var aiming: bool:
	get:
		return _aims or _recent > 0.0
var _aims := false
var _recent := 0.0  # seconds since a shot, the arm still up
var _photo := false
var _lens: Camera3D
var _zoom := 52.0
var _wait := 0.0
var _rest := 0.0
var _trigger := false  # held down
var _fov := 0.0
var _view: MeshInstance3D  # what one sees of it in first person
var _view_of := ""
var _paint := 0
var _splats: Array[MeshInstance3D] = []
var _blob: ImageTexture
var _tinted := []  # [seconds left, what, who]
var _angry := {}  # host: inhabitant -> [player, seconds left, before the next shot, is aiming]
var _looks := {}
var _rng := RandomNumberGenerator.new()


func setup(of: Node3D) -> void:
	story = of
	_rng.randomize()
	story.units.shot.connect(_unit_shot)


# --- in hand ---

func _mine() -> Array:
	return ORDER.filter(func(a: String) -> bool: return a in story.model.player(story.my_name()).arms)


# For the touch screen: how many one has, and the one in hand.
func owned() -> int:
	return _mine().size() if not story.jobs.in_office() else 0


func name_of_held() -> String:
	return {"impulsion": "Pistolet", "peinture": "Peinture", "confettis": "Confettis"}.get(held, "Sortir")


func take(k: int) -> void:
	if k == 3:
		photo(not _photo)
		return
	var mine := _mine()
	if story.jobs.in_office() or k >= mine.size():
		if mine.is_empty() and k < 3:
			story.ui.toast("Rien à prendre en main. La planque, près du port, a un ordinateur très bien achalandé.", "")
		return
	_hold_this("" if held == mine[k] else mine[k])


func next(way: int) -> void:
	if _photo:
		_zoom = clampf(_zoom + way * 8.0, 16.0, 76.0)
		return
	var all := [""] + _mine()
	if all.size() > 1 and not story.jobs.in_office():
		_hold_this(all[posmod(all.find(held) + way, all.size())])


func _hold_this(arm: String) -> void:
	if arm != held:
		held = arm
		_aims = false
		Sound.play("choice", -16.0)


func put_away() -> void:
	held = ""
	_aims = false
	_recent = 0.0
	_trigger = false
	photo(false)


func aim(on: bool) -> void:
	if _photo:
		if on:
			selfie = not selfie
	else:
		_aims = on and held != "" and not story.busy()


# The same button to aim and to stop, on a touch screen. (Not "aiming": the arm stays up a moment after a shot.)
func toggle_aim() -> void:
	aim(not (selfie if _photo else _aims))


# The triggers of a controller: left to aim, right to shoot.
func trigger(event: InputEventJoypadMotion) -> void:
	if event.axis == JOY_AXIS_TRIGGER_LEFT and (event.axis_value > 0.5) != _aims and not _photo:
		aim(event.axis_value > 0.5)
	elif event.axis == JOY_AXIS_TRIGGER_RIGHT:
		var down: bool = event.axis_value > 0.5
		if down and not _trigger:
			shoot()
		_trigger = down


# The thing in the hand of a player's body, or of anyone's: along the arm, or straight ahead when aiming.
func hold(node: Node3D, arm: String) -> void:
	var m: MeshInstance3D = node.get_node_or_null("Held")
	if node.get_meta("holds", "") != arm:
		node.set_meta("holds", arm)
		if m != null:
			node.remove_child(m)
			m.free()
			m = null
		if arm != "":
			m = Car.thing(arm)
			m.name = "Held"
			node.add_child(m)
	if m == null or not node.is_visible_in_tree():
		return
	var bones: Skeleton3D = node.get_child(0).get_node_or_null("Skeleton")
	if bones == null:
		return
	if not node.has_meta("hand"):
		node.set_meta("hand", [bones.find_bone("mixamorig_RightHand"), bones.find_bone("mixamorig_RightForeArm")])
	var which: Array = node.get_meta("hand")
	if which[0] < 0 or which[1] < 0:
		m.visible = false
		return
	var hand: Vector3 = bones.global_transform * bones.get_bone_global_pose(which[0]).origin
	var elbow: Vector3 = bones.global_transform * bones.get_bone_global_pose(which[1]).origin
	var ahead := node.global_basis.z.normalized()
	var way := ahead if node.get("role") == "aim" else (hand - elbow).normalized()
	m.global_transform = Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else ahead), hand + way * 0.07)
	if Engine.get_process_frames() % 20 == node.get_instance_id() % 20:
		Car.light_thing(m, story.place(), node.global_position)


# --- shooting ---

func shoot() -> void:
	if _photo:
		_snap()
		return
	if held == "" or _wait > 0.0 or story.busy() or story.ride != null:
		return
	var how: Array = ARMS[held]
	_wait = how[2]
	if charge < how[1]:
		Sound.play("arm_empty", -10.0)
		return
	charge -= how[1]
	_rest = 0.0
	_recent = 0.9
	story.pose = ""
	var cam := get_viewport().get_camera_3d()
	var way := -cam.global_basis.z
	var eye: Vector3 = story.player.head.global_position
	var from := cam.global_position + way * maxf(0.0, (eye - cam.global_position).dot(way))
	var t := _target(from, way, how[0], deg_to_rad(6.0 if Pad.active or Pad.touch else 2.2))
	var to: Vector3 = from + way * how[0]
	var normal := Vector3.ZERO
	if not t.is_empty():
		to = t[2]
	else:
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1 | 8 | 16 | 32 | 64))
		if not hit.is_empty():
			to = hit.position
			normal = hit.normal
			if hit.collider is Car:
				t = ["car", hit.collider.id, to]
				normal = Vector3.ZERO
	if held == "peinture":
		_paint = (Time.get_ticks_msec() / 700) % PAINTS.size()
	var muzzle := _muzzle(way)
	Pad.shake(0.5, 0.2, 0.1)
	_show_shot(held, muzzle, to, normal, _paint)
	story.ask("shot", [held, muzzle, to, normal, t[0] if t.size() > 0 else "", t[1] if t.size() > 0 else 0, _paint])


func _muzzle(way: Vector3) -> Vector3:
	var body: Node3D = story._me
	if body != null and body.visible and body.has_node("Held"):
		return body.get_node("Held").global_position + way * 0.2
	var cam := get_viewport().get_camera_3d()
	return cam.global_position + way * 0.5 + cam.global_basis.x * 0.2 - cam.global_basis.y * 0.18


# Everybody who can be touched: [what, who, body]
func _all_near(from: Vector3, reach: float) -> Array:
	var out := []
	for k: int in story.people.many:
		var w: Dictionary = story.people.walkers[k]
		if not w.gone and not w.hidden and w.node != null and w.node.visible and w.do != People.DOWN:
			out.append(["walker", w.who, w.node])
	for who: String in story.friends.ones:
		var one: Dictionary = story.friends.ones[who]
		if one.node != null and one.node.is_visible_in_tree():
			out.append(["friend", who, one.node])
	for o: Dictionary in story.units.ones:
		var node: Node3D = story.units._nodes.get(o.id)
		if node != null and node.visible and o.stun <= 0.0:
			out.append(["unit", o.id, node])
	for id: int in story.peers:
		var node: Node3D = story.peers[id].node
		if id != story.me() and node != null and node.visible:
			out.append(["peer", id, node])
	return out.filter(func(c: Array) -> bool: return c[2].global_position.distance_squared_to(from) < (reach + 1.0) * (reach + 1.0))


# Who is under the cross, or just beside it: [what, who, where], or [].
func _target(from: Vector3, way: Vector3, reach: float, wide: float) -> Array:
	var best := []
	var least := INF
	for c: Array in _all_near(from, reach):
		for high: float in [1.15, 1.55, 0.6]:
			var at: Vector3 = c[2].global_position + Vector3.UP * high
			var to := at - from
			var angle := way.angle_to(to)
			if angle < maxf(wide, atan(0.38 / maxf(to.length(), 0.3))) and angle + to.length() * 0.002 < least and story.free_line(from, at):
				least = angle + to.length() * 0.002
				best = [c[0], c[1], at]
	return best


# --- host: what comes of it ---

func asked(kind: String, args: Array, id: int) -> void:
	if kind != "shot" or args.size() < 7 or not ARMS.has(args[0]) or story.scene_on():
		return
	var arm: String = args[0]
	var p: Vector3 = story.peer_pos(id)
	if not arm in story.model.player(story.name_of(id)).arms or p == Vector3.INF or p.distance_to(args[1]) > 6.0:
		return
	for peer: int in story.peers:
		if peer != id:
			story.tell("fired", [arm, args[1], args[2], args[3], args[6]], peer)
	match arm:
		"impulsion":
			_pulse(args[4], args[5], args[2], id)
		"peinture":
			_colour(args[4], args[5], args[6], id)
		"confettis":
			_party(args[1], args[2], id)


# In a fight that a contract asked for, nobody calls the Brigade.
func _allowed() -> bool:
	return story.quest.run.get("do", "") in ["stun", "guard", "catch"] or story.crime.inside()


func _pulse(what: String, who: Variant, at: Vector3, id: int) -> void:
	var from: Vector3 = story.peer_pos(id)
	if story.land_of(from) == "ville":
		story.people.scare(from, 13.0)
	for o: Dictionary in story.units.ones:  # a guard hears it
		if o.role in ["guard", "owner"] and not o.camera and o.at.distance_to(from) < 13.0:
			o.alert = minf(0.92, o.alert + 0.4)
	match what:
		"unit":
			var o: Dictionary = story.units.by_id(int(who))
			if o.is_empty() or o.stun > 0.0:
				return
			story.units.stun(o, {"agent": 4.0, "hunter": 6.0, "guard": 14.0, "owner": 16.0, "fan": 9.0}.get(o.role, 5.0))
			story.tell("sound", ["arm_hit", at])
			story.quest.stunned(o, id)
			if o.role == "agent":
				story.heat.add(1, id)
		"walker":
			var k := int(who)
			var slot: int = story.people.slot(k)
			if slot < 0:
				return
			story.people.fall(slot, 5.0)
			story.tell("sound", ["arm_hit", at])
			story.model.remember(k, "renverse", -26)
			story.count("naps", 1, id)
			if not _allowed():
				story.heat.add(1, id)
			angry(k, id, 6.0)
			story.mark()
		"friend":
			var ouch: Array = Folk.ZAPPED.get(who, Folk.ZAPPED[""])
			story.tell("says", [who, ouch[_rng.randi() % ouch.size()]])
		"peer":
			story.tell("hurt", [int(who), 8.0, WHY[_rng.randi() % WHY.size()]])
		"car":
			for v: Dictionary in story.units.vans:
				if v.on and v.car.id == int(who):
					v.block = 3.5
					story.tell("fx", ["smoke", at])


func _colour(what: String, who: Variant, paint: int, id: int) -> void:
	match what:
		"walker":
			var k := int(who)
			if _tinted.any(func(t: Array) -> bool: return t[1] == what and t[2] == who):
				return
			story.tell("tinted", [what, who, paint, 40.0])
			story.people.does(story.people.slot(k), People.HANDS, 2.0)
			story.model.remember(k, "moque", -9)
			story.tell("bubble", [k, Citizens.says(k, "painted")])
			if not _allowed() and _rng.randf() < 0.3:
				story.heat.add(1, id)
			angry(k, id, 5.0)
			story.mark()
		"unit":
			var o: Dictionary = story.units.by_id(int(who))
			if not o.is_empty() and o.stun <= 0.0:
				story.tell("tinted", [what, who, paint, 20.0])
				story.units.stun(o, 2.2)
				if o.role == "agent":
					story.heat.add(1, id)
		"friend", "peer":
			if not _tinted.any(func(t: Array) -> bool: return t[1] == what and t[2] == who):
				story.tell("tinted", [what, who, paint, 25.0])
				if what == "friend":
					story.tell("says", [who, Folk.PAINTED.get(who, Folk.PAINTED[""])])


# Everybody in front dances, whatever they were doing.
func _party(from: Vector3, to: Vector3, id: int) -> void:
	var way := (to - from).normalized()
	var n := 0
	for c: Array in _all_near(from, 11.0):
		var gap: Vector3 = c[2].global_position + Vector3.UP - from
		if gap.length() > 3.0 and way.angle_to(gap) > 0.6:
			continue
		n += 1
		match c[0]:
			"walker":
				story.people.does(story.people.slot(c[1]), [People.DANCE, People.CLAP, People.DANCE][n % 3], 6.0 + n * 0.3)
				if story.model.state.today.get("party", 0) < 30:
					story.model.count("party", 1)
					story.model.remember(c[1], "danse", 5)
			"friend":
				story.friends.speaks(c[1], "dance", 5.0)
			"unit":
				var o: Dictionary = story.units.by_id(c[1])
				if not o.is_empty() and o.role != "boss":
					story.units.stun(o, 3.0)
					o.move = "clap"
	if n > 0:
		story.count("confetti", n, id)
		story.mark()


# An inhabitant who has what it takes to answer.
func angry(k: int, id: int, wait := 1.0) -> void:
	if Citizens.one(k).arm != "" and not _allowed():
		_angry[k] = [id, 16.0 + wait, wait + 1.0, false]


func _answer(delta: float) -> void:
	for k: int in _angry.keys():
		var a: Array = _angry[k]
		var slot: int = story.people.slot(k)
		a[1] -= delta
		var p: Vector3 = story.peer_pos(a[0])
		if a[1] <= 0.0 or slot < 0 or p == Vector3.INF or story.is_out(a[0]) or story.scene_on():
			_angry.erase(k)
			continue
		a[2] -= delta
		var w: Dictionary = story.people.walkers[slot]
		var at := Vector3(w.at.x, w.y, w.at.y)
		if a[2] > 0.0 or w.do == People.DOWN or at.distance_to(p) > 15.0:
			continue
		if not a[3]:
			a[3] = true
			a[2] = 0.9
			story.people.does(slot, People.AIM, 1.8, Roads.flat(p))
			continue
		a[3] = false
		a[2] = _rng.randf_range(2.2, 4.0)
		var arm: String = Citizens.one(k).arm
		var hit: bool = story.free_line(at + Vector3.UP * 1.4, p + Vector3.UP * 1.2) and _rng.randf() < 0.55 - story.peer_speed(a[0]) * 0.05
		_from_someone(arm, at + Vector3.UP * 1.4, p, a[0], hit, 18.0)


func _unit_shot(by: Dictionary, peer: int, hit: bool) -> void:
	if story.is_host():
		_from_someone("impulsion", by.at + Vector3.UP * 1.42 + Vector3(sin(by.yaw), 0, cos(by.yaw)) * 0.5, story.peer_pos(peer), peer, hit, 34.0)


func _from_someone(arm: String, from: Vector3, p: Vector3, peer: int, hit: bool, force: float) -> void:
	if p == Vector3.INF:
		return
	var to := p + Vector3.UP * 1.2
	if not hit:
		to += Vector3(_rng.randf_range(-1.2, 1.2), _rng.randf_range(-0.3, 0.8), _rng.randf_range(-1.2, 1.2))
		to += (to - from).normalized() * 6.0
	story.tell("fired", [arm, from, to, Vector3.ZERO, _rng.randi() % PAINTS.size()])
	if hit and arm == "impulsion":
		story.tell("hurt", [peer, force, WHY[_rng.randi() % WHY.size()]])
	elif hit:
		story.tell("splashed", [arm, _rng.randi() % PAINTS.size()], peer)


# --- everywhere: what one sees of it ---

func told(kind: String, args: Array) -> bool:
	match kind:
		"fired":
			_show_shot(args[0], args[1], args[2], args[3], args[4])
		"tinted":
			_tint(args[0], args[1], PAINTS[args[2] % PAINTS.size()], args[3])
		"splashed":
			story.ui.splash(PAINTS[args[1] % PAINTS.size()], args[0] == "confettis")
			Sound.play("arm_paint" if args[0] == "peinture" else "arm_confetti", -6.0)
		"fx":
			if args[0] == "foam":
				_burst(args[1] + Vector3.UP * 0.4, Vector3.UP, [Color(1, 1, 1, 0.9), Color(0.85, 0.93, 1.0, 0.8)], 46, 2.6, 70.0, 1.1, 0.34, -1.0)
				Sound.at("spray", args[1], -4.0, 25.0)
			elif args[0] == "confetti":
				_burst(args[1] + Vector3.UP * 1.9, Vector3.UP, PAINTS + [Color.WHITE], 70 if not Quality.on_phone() else 40, 5.5, 50.0, 2.6, 0.055, -3.2)
				Sound.at("arm_confetti", args[1], -6.0, 40.0)
			else:
				_burst(args[1] + Vector3.UP * 0.6, Vector3.UP, [Color(0.35, 0.36, 0.4, 0.6), Color(0.6, 0.62, 0.66, 0.4)], 26, 1.4, 40.0, 1.8, 0.5, 0.8)
		_:
			return false
	return true


func _show_shot(arm: String, from: Vector3, to: Vector3, normal: Vector3, paint: int) -> void:
	if not ARMS.has(arm) or from.distance_to(story.ear()) > 90.0:
		return
	Sound.at(ARMS[arm][3], from, -4.0 if arm != "peinture" else -12.0, 40.0)
	var way := (to - from).normalized()
	match arm:
		"impulsion":
			_beam(from, to)
			_burst(to, -way, [Color(0.6, 0.95, 1.0), Color(1, 1, 1)], 14, 3.0, 60.0, 0.35, 0.05, -4.0)
		"peinture":
			var c: Color = PAINTS[paint % PAINTS.size()]
			_burst(from, way, [c, c.lightened(0.25)], 10, 11.0, 5.0, 0.4, 0.07, -5.0)
			if normal != Vector3.ZERO:
				_splat(to, normal, c)
		"confettis":
			_burst(from, way, PAINTS + [Color.WHITE], 110 if not Quality.on_phone() else 60, 8.5, 24.0, 2.6, 0.055, -3.2)


func _look(name: String) -> StandardMaterial3D:
	if not _looks.has(name):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.disable_fog = true
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if name == "beam":
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.albedo_color = Color(0.45, 0.9, 1.0)
		else:
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			m.billboard_keep_scale = true
		_looks[name] = m
	return _looks[name]


func _beam(from: Vector3, to: Vector3) -> void:
	var far := from.distance_to(to)
	if far < 0.1:
		return
	var box := BoxMesh.new()
	box.size = Vector3(0.035, 0.035, far)
	var m := MeshInstance3D.new()
	m.mesh = box
	m.material_override = _look("beam")
	add_child(m)
	m.global_transform = Transform3D(Basis.looking_at((to - from) / far, Vector3.UP if absf((to - from).y / far) < 0.98 else Vector3.RIGHT), (from + to) / 2.0)
	var t := create_tween()
	t.tween_property(m, "scale", Vector3(0.05, 0.05, 1.0), 0.12)
	t.tween_callback(m.queue_free)


func _burst(at: Vector3, way: Vector3, colors: Array, amount: int, speed: float, spread: float, life: float, size: float, pull: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.96
	p.amount = amount
	p.lifetime = life
	p.direction = way
	p.spread = spread
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.damping_min = speed * 0.5
	p.damping_max = speed * 0.9
	p.gravity = Vector3(0, pull, 0)
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -240.0
	p.angular_velocity_max = 240.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array(range(colors.size()).map(func(k: int) -> float: return k / float(colors.size())))
	g.colors = PackedColorArray(colors)
	p.color_initial_ramp = g
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = _look("bit")
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(life + 0.5).timeout.connect(p.queue_free)


# A stain of paint on the wall, for as long as there are not too many.
func _splat(at: Vector3, normal: Vector3, color: Color) -> void:
	if _blob == null:
		_blob = _make_blob()
	var m: MeshInstance3D
	if _splats.size() >= SPLATS:
		m = _splats.pop_front()
	else:
		m = MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		m.mesh = quad
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var look := StandardMaterial3D.new()
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		look.alpha_scissor_threshold = 0.5
		look.albedo_texture = _blob
		m.material_override = look
		add_child(m)
	_splats.append(m)
	var six: PackedColorArray = story.place().light_at(at + normal * 0.6)
	var sum := (six[0] + six[1] + six[2] + six[4] + six[5]) / 5.0
	(m.material_override as StandardMaterial3D).albedo_color = Color(color.r * clampf(sum.r * 1.1, 0.08, 1.05), color.g * clampf(sum.g * 1.1, 0.08, 1.05), color.b * clampf(sum.b * 1.1, 0.09, 1.05))
	var basis := Basis.looking_at(-normal, Vector3.UP if absf(normal.y) < 0.95 else Vector3.RIGHT)
	m.global_transform = Transform3D(basis.rotated(normal, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.35, 0.75)), at + normal * (0.012 + 0.0004 * (_splats.size() % 20)))


static func _make_blob() -> ImageTexture:
	var img := Image.create_empty(64, 64, true, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var v := Vector2(x - 31.5, y - 31.5) / 32.0
			var a := v.angle()
			var edge := 0.6 + 0.13 * sin(a * 5.0 + 0.7) + 0.09 * sin(a * 9.0 + 2.0) + 0.05 * sin(a * 14.0)
			var drop := v.distance_to(Vector2(0.72, -0.5)) < 0.12 or v.distance_to(Vector2(-0.62, 0.66)) < 0.09
			img.set_pixel(x, y, Color(1, 1, 1, 1.0 if v.length() < edge or drop else 0.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# Other colours, for a while.
func _tint(what: String, who: Variant, color: Color, seconds: float) -> void:
	var node := _body_of(what, who)
	if node == null or not node.has_method("recolor"):
		return
	node.recolor(color, color.darkened(0.2))
	_burst(node.global_position + Vector3.UP * 1.2, Vector3.UP, [color], 16, 2.0, 80.0, 0.5, 0.08, -6.0)
	_tinted.append([seconds, what, who])


func _body_of(what: String, who: Variant) -> Node3D:
	match what:
		"walker":
			return story.figure(int(who))
		"friend":
			return story.friends.ones.get(who, {}).get("node")
		"unit":
			return story.units._nodes.get(int(who))
		"peer":
			return story._me if int(who) == story.me() else story.peers.get(int(who), {}).get("node")
	return null


func _wash(what: String, who: Variant) -> void:
	var node := _body_of(what, who)
	if node == null:
		return
	match what:
		"walker":
			var c := Citizens.one(int(who))
			node.recolor(Color(c.cloth), Color(c.hair), Color(c.skin) if c.skin != "" else null)
		"friend":
			story.friends.ones[who].worn = "?"
		"unit":
			node.recolor(null, null, null)
		"peer":
			story.dress_player(node, story.name_of(int(who)))


# --- the camera of the phone ---

func photo_mode() -> bool:
	return _photo


func photo(on: bool) -> void:
	if on == _photo or on and (story.ride != null or story.scene_on() or story.downed.has(story.me())):
		return
	_photo = on
	selfie = false
	if on:
		held = ""
		_aims = false
		_zoom = 52.0
		if _lens == null:
			_lens = Camera3D.new()
			_lens.near = 0.05
			add_child(_lens)
		_lens.far = story.player.camera.far
		_lens.cull_mask = story.player.camera.cull_mask
		_place_lens(1.0)
		_lens.make_current()
	else:
		story._view()


func _place_lens(delta: float) -> void:
	var head: Node3D = story.player.head
	var at := head.global_transform.orthonormalized()
	if selfie:
		var flat := Basis(Vector3.UP, story.player.rotation.y)
		var from := head.global_position
		var to := from - flat.z * 1.15 + flat.x * 0.3 + Vector3.UP * 0.08
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1 | 16 | 32))
		if not hit.is_empty():
			to = hit.position + (from - to).normalized() * 0.1
		at = Transform3D(Basis.looking_at(from + Vector3.UP * (0.02 + tan(head.rotation.x) * 0.5) - to, Vector3.UP), to)
	_lens.global_transform = at
	_lens.fov = lerpf(_lens.fov, _zoom, minf(1.0, delta * 10.0))


func _snap() -> void:
	if _wait > 0.0:
		return
	_wait = 0.9
	Sound.play("camera", -4.0)
	var t := _target(_lens.global_position, -_lens.global_basis.z, 34.0, deg_to_rad(_lens.fov * 0.24))
	var live: Dictionary = story.quest.live
	if live.get("do", "") == "shoot" and t.size() > 0 and t[0] == "walker" and str(t[1]) == str(live.get("shoot", live.get("folk", ""))):
		story.ask("snap", [t[1]])
	else:
		story.ask("stat", ["photos", 1])
		if t.size() > 0 and t[0] == "walker":
			story.ask("stay", [t[1]])
	if DisplayServer.get_name() == "headless":
		return
	story.ui.visible = false
	await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	story.ui.visible = true
	story.ui.flash()
	DirAccess.make_dir_recursive_absolute("user://photos")
	var path := "user://photos/baie-neon-%s.jpg" % Time.get_datetime_string_from_system().replace(":", "-")
	WorkerThreadPool.add_task(func(): picture.save_jpg(path, 0.9))
	story.ui.toast("Photo gardée, dans le dossier « photos » du jeu.", "phone")


# --- every frame ---

func _process(delta: float) -> void:
	if story == null or not story.ready_to_play:
		return
	_wait = maxf(0.0, _wait - delta)
	_recent = maxf(0.0, _recent - delta)
	_rest += delta
	if _rest > 0.6:
		charge = minf(1.0, charge + delta * 0.4)
	if held != "" and (not held in _mine() or story.jobs.in_office()):
		held = ""
	if story.busy() or story.ride != null:
		_aims = false
	if _photo:
		if story.downed.has(story.me()) or story.ride != null:
			photo(false)
		else:
			_place_lens(delta)
	elif held == "peinture" and not story.busy() and story.ride == null and (_trigger or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		shoot()
	var cam: Camera3D = story.player.camera
	if _fov == 0.0:
		_fov = cam.fov
	cam.fov = lerpf(cam.fov, _fov * (0.72 if _aims else 1.0), minf(1.0, delta * 10.0))
	_show_view(cam, delta)
	for t: Array in _tinted.duplicate():
		t[0] -= delta
		if t[0] <= 0.0:
			_tinted.erase(t)
			_wash(t[1], t[2])
	for k: int in story.people.many:
		var w: Dictionary = story.people.walkers[k]
		if w.node != null and not w.gone:
			var arm: String = Citizens.one(w.who).arm if w.do == People.AIM else ""
			if arm != "" or w.node.get_meta("holds", "") != "":
				hold(w.node, arm)
	for o: Dictionary in story.units.ones:
		if o.role == "fusible" and story.units._nodes.has(o.id):
			hold(story.units._nodes[o.id], "impulsion" if o.stun <= 0.0 else "")
	if story.is_host():
		_answer(delta)


# First person: what is in one's own hand.
func _show_view(cam: Camera3D, delta: float) -> void:
	var shown: String = held if cam.current and (story._me == null or not story._me.visible) and story.ride == null and not _photo else ""
	if shown != _view_of:
		_view_of = shown
		if _view != null:
			_view.queue_free()
			_view = null
		if shown != "":
			_view = Car.thing(shown)
			_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cam.add_child(_view)
			_view.position = Vector3(0.2, -0.4, -0.45)
	if _view == null:
		return
	var home := Vector3(0.05, -0.13, -0.42) if _aims else Vector3(0.2, -0.17, -0.45)
	var kick := clampf(1.0 - _rest * 6.0, 0.0, 1.0)
	_view.position = _view.position.lerp(home + Vector3(0, 0.01, 0.05) * kick, minf(1.0, delta * 14.0))
	_view.rotation.x = kick * 0.2
	if Engine.get_process_frames() % 12 == 0:
		Car.light_thing(_view, story.place(), story.player.global_position)
