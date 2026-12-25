extends RefCounted
# The player's own settings: image quality, speed of the look, volumes, and what they typed on the
# title screen. Kept in user://reglages.cfg, never sent to the others. In "Auto" the image goes down
# a step when the game is slow, and back up when it has been smooth for a while.

const Music := preload("res://scripts/nuit/music.gd")
const Pad := preload("res://scripts/nuit/pad.gd")
const FILE := "user://reglages.cfg"
const NAMES := ["Auto", "Basse", "Moyenne", "Haute"]
const TONGUES := {"en": "Anglais", "fr": "Français"}  # of the voices alone: what is written stays in French
# From the finest to the lightest. scale: share of the screen's pixels the 3D is drawn with; relief:
# bumps of the walls under the torch; shadows: of the torch.
const STEPS := [
	{"scale": 1.0, "msaa": Viewport.MSAA_4X, "relief": 0.06, "shadows": true},
	{"scale": 1.0, "msaa": Viewport.MSAA_2X, "relief": 0.06, "shadows": false},
	{"scale": 0.85, "msaa": Viewport.MSAA_2X, "relief": 0.0, "shadows": false},
	{"scale": 0.72, "msaa": Viewport.MSAA_2X, "relief": 0.0, "shadows": false},
	{"scale": 0.6, "msaa": Viewport.MSAA_DISABLED, "relief": 0.0, "shadows": false},
	{"scale": 0.5, "msaa": Viewport.MSAA_DISABLED, "relief": 0.0, "shadows": false},
]
const WHOLE := 1.0002  # the screen's own size, but drawn aside first as the smaller ones are: the graphics card
# needs other programs to draw straight onto the screen, and would stop to make them at a change of step
const SLOW := 1.0 / 45.0  # seconds per frame: past this for 1.5 s, one step down
const SMOOTH := 1.0 / 56.0  # under this for 10 s, one step up
const FAILS := 2  # a step up that had to be taken back this many times is not tried again

static var choice := 0  # index in NAMES
static var look := 1.0  # times the normal speed of the mouse, finger or stick
static var volume := 1.0
static var music := 1.0  # times the volume, for the music alone
static var voice := 1.0  # and for those who speak
static var tongue := "en"  # what they speak, see TONGUES
static var pseudo := ""  # as typed last time, "" when they left the usual one
static var friend := "127.0.0.1"  # the host they joined last
static var step := 0

static var _slow := 0.0
static var _smooth := 0.0
static var _fails := {}
static var _climbed := false
static var _owed := false  # smooth enough for the shadows of the torch, see settle()
static var _read := false


static func on_phone() -> bool:
	return OS.has_feature("mobile") or "--phone-files" in OS.get_cmdline_user_args()


static func read() -> void:
	if _read:
		return
	_read = true
	var file := ConfigFile.new()
	if file.load(FILE) == OK:
		choice = clampi(int(file.get_value("image", "qualite", 0)), 0, NAMES.size() - 1)
		look = clampf(float(file.get_value("jeu", "regard", 1.0)), 0.3, 3.0)
		volume = clampf(float(file.get_value("son", "volume", 1.0)), 0.0, 1.0)
		music = clampf(float(file.get_value("son", "musique", 1.0)), 0.0, 1.0)
		voice = clampf(float(file.get_value("son", "voix", 1.0)), 0.0, 1.0)
		set_tongue(String(file.get_value("son", "langue", tongue)))
		Pad.shakes = bool(file.get_value("jeu", "vibrations", true))
		pseudo = String(file.get_value("ligne", "pseudo", "")).substr(0, 20)
		friend = String(file.get_value("ligne", "hote", friend)).substr(0, 120)
	step = _first_step()


static func write() -> void:
	var file := ConfigFile.new()
	file.set_value("image", "qualite", choice)
	file.set_value("jeu", "regard", look)
	file.set_value("jeu", "vibrations", Pad.shakes)
	file.set_value("son", "volume", volume)
	file.set_value("son", "musique", music)
	file.set_value("son", "voix", voice)
	file.set_value("son", "langue", tongue)
	file.set_value("ligne", "pseudo", pseudo)
	file.set_value("ligne", "hote", friend)
	file.save(FILE)


static func _first_step() -> int:
	match choice:
		1: return 4
		2: return 3 if on_phone() else 2
		3: return 1 if on_phone() else 0
	return 2 if on_phone() else 1


# An image picked in the options; apply() shows it. "Auto" starts afresh, whatever it had learnt.
static func choose(index: int) -> void:
	choice = clampi(index, 0, NAMES.size() - 1)
	step = _first_step()
	_fails.clear()
	_owed = false
	_climbed = false
	_slow = 0.0
	_smooth = 0.0


static func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	apply_volume()


static func set_music(value: float) -> void:
	music = clampf(value, 0.0, 1.0)
	apply_volume()


static func set_voice(value: float) -> void:
	voice = clampf(value, 0.0, 1.0)
	apply_volume()


static func set_tongue(which: String) -> void:
	tongue = which if TONGUES.has(which) else "en"


static func apply_volume() -> void:
	for level: Array in [[0, volume], [Music.bus(), music], [Music.speech_bus(), voice]]:
		AudioServer.set_bus_volume_db(level[0], linear_to_db(maxf(level[1], 0.0001)))
		AudioServer.set_bus_mute(level[0], level[1] <= 0.0)


static func apply(viewport: Viewport, lamp: SpotLight3D) -> void:
	var s: Dictionary = STEPS[step]
	var shadows: bool = s.shadows and not on_phone()  # there the torches have none (torches.gd)
	viewport.scaling_3d_scale = s.scale if s.scale < 1.0 else WHOLE
	viewport.msaa_3d = s.msaa
	RenderingServer.global_shader_parameter_set("level_relief", s.relief)
	if lamp != null:
		lamp.shadow_enabled = shadows
		lamp.shadow_bias = 0.06
		lamp.shadow_normal_bias = 1.2
	# The torch is the only light with a shadow: a quarter of the map for it alone, and distances
	# precise to the end of its beam (with 16 bits, the far walls had stripes).
	viewport.positional_shadow_atlas_size = 2048 if shadows else 0
	viewport.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
	viewport.positional_shadow_atlas_16_bits = false
	if on_phone():
		Engine.max_fps = 60  # more only heats the phone
	apply_volume()


# Every frame, while playing: "Auto" follows what the machine can do.
static func follow(delta: float, viewport: Viewport, lamp: SpotLight3D) -> void:
	if choice != 0 or delta > 0.5:  # half a second: something was loading
		return
	_slow = _slow + delta if delta > SLOW else maxf(0.0, _slow - delta * 2.0)
	_smooth = _smooth + delta if delta < SMOOTH else 0.0
	if _slow > 1.5 and step < STEPS.size() - 1:
		if _climbed:
			_fails[step] = _fails.get(step, 0) + 1
		step += 1
		_climbed = false
		_owed = false
	elif _smooth > 10.0 and step > 0 and _fails.get(step - 1, 0) < FAILS:
		if STEPS[step - 1].shadows and not on_phone():
			_owed = true
			_smooth = 0.0
			return
		step -= 1
		_climbed = true
	else:
		return
	_slow = 0.0
	_smooth = 0.0
	apply(viewport, lamp)


# Between two places, behind the doors: the shadows of the torch need programs of their own, which would
# stop the game for a second in the middle of a chase. True when they have just been lit.
static func settle(viewport: Viewport, lamp: SpotLight3D) -> bool:
	if not _owed:
		return false
	_owed = false
	_climbed = true
	step -= 1
	apply(viewport, lamp)
	return true
