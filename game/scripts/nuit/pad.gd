extends RefCounted
# Game controllers in Nuit Blanche (Xbox, PlayStation, Switch, on a PC or a phone, or the one Steam
# Link passes on): which button does what, what it is called on screen, and whether the player is
# using one at the moment. Buttons are Godot's positions: JOY_BUTTON_X is the left one of the four
# (Xbox X, PlayStation square, Switch Y). The player reads the sticks, A (jump), Y (lamp), R3 (view)
# and LT / a click of the left stick (run); the game (nuit.gd) reads the buttons below.

const USE := JOY_BUTTON_X
const BACK := JOY_BUTTON_B
const PING := JOY_BUTTON_RIGHT_SHOULDER
const MENU := JOY_BUTTON_START
const GALLERY := JOY_BUTTON_BACK
const STUCK := JOY_BUTTON_DPAD_DOWN
const NEXT := JOY_BUTTON_DPAD_RIGHT
const PREVIOUS := JOY_BUTTON_DPAD_LEFT

const XBOX := {"use": "X", "jump": "A", "light": "Y", "back": "B", "ping": "RB", "run": "LT",
	"view": "R3", "menu": "Start", "gallery": "Select", "stuck": "Flèche bas"}
const PLAYSTATION := {"use": "Carré", "jump": "Croix", "light": "Triangle", "back": "Rond", "ping": "R1",
	"run": "L2", "view": "R3", "menu": "Options", "gallery": "Share", "stuck": "Flèche bas"}
const SWITCH := {"use": "Y", "jump": "B", "light": "X", "back": "A", "ping": "R", "run": "ZL",
	"view": "stick droit (clic)", "menu": "+", "gallery": "-", "stuck": "Flèche bas"}

# The help line of each place, and every button at once ("all": title screen, pause menu).
const HELP := {
	"moment": "Moment intime  |  flèches gauche / droite : animation  |  {use} : revenir au Salon",
	"hub": "{use} : parler / porte / ascenseur   {gallery} : galerie   {light} : lampe   {view} : vue   {run} : courir   {stuck} : débloquer   {ping} : signaler   {menu} : menu",
	"night": "{light} : lampe (%s)   {use} : porte / fille / relever / ascenseur   {run} : courir   {ping} : signaler   {stuck} : débloquer   {menu} : menu",
	"all": "Manette : stick gauche marcher, stick droit regarder, {jump} sauter, {run} courir, {use} agir, {light} lampe, {view} vue 1re / 3e personne, {ping} signaler, {gallery} galerie, {stuck} se débloquer, {menu} menu, {back} fermer.",
}

# The buttons on a touch screen (touch_controls.gd), where a text would name a key.
const TOUCH := {"menu": "Menu", "stuck": "Coincé", "light": "Lampe", "ping": "Ping", "gallery": "Galerie"}

static var touch := false  # the touch buttons are on the screen
static var active := false  # the last input came from a controller: the texts name its buttons
static var device := 0  # the controller used last
static var shakes := true  # an option (quality.gd)


# Notes which device the player is using. True when this event is a controller's: a button pressed,
# or a stick pushed past half way (one at rest is never quite still).
static func note(event: InputEvent) -> bool:
	if (event is InputEventJoypadButton and event.pressed) or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		active = true
		device = event.device
		return true
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch:
		active = false
	return false


# Menus: Godot's own actions have the D-pad and the left stick to move between buttons, but nothing
# to press one (A) or to leave a list (B).
static func setup_menus() -> void:
	var buttons := {"ui_accept": JOY_BUTTON_A, "ui_cancel": JOY_BUTTON_B}
	for action in buttons:
		var e := InputEventJoypadButton.new()
		e.device = -1  # any controller
		e.button_index = buttons[action]
		if not InputMap.action_has_event(action, e):
			InputMap.action_add_event(action, e)


# The D-pad or the left stick held up (-1) or down (1), else 0.
static func held() -> int:
	var stick := Input.get_joy_axis(device, JOY_AXIS_LEFT_Y)
	if stick > 0.5 or Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_DOWN):
		return 1
	if stick < -0.5 or Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_UP):
		return -1
	return 0


# The controller in use shakes: `strong` the slow heavy motor, `weak` the fast light one, both 0 to 1.
static func shake(weak: float, strong: float, seconds: float) -> void:
	if active and shakes:
		Input.start_joy_vibration(device, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), seconds)


# What the buttons are called on the controller used last.
static func names() -> Dictionary:
	return names_for(Input.get_joy_name(device))


static func names_for(controller: String) -> Dictionary:
	var brands := {
		"playstation": PLAYSTATION, "dualsense": PLAYSTATION, "dualshock": PLAYSTATION, "sony": PLAYSTATION,
		"ps3": PLAYSTATION, "ps4": PLAYSTATION, "ps5": PLAYSTATION,
		"nintendo": SWITCH, "switch": SWITCH, "joy-con": SWITCH,
	}
	var joy := controller.to_lower()
	for brand: String in brands:
		if brand in joy:
			return brands[brand]
	return PLAYSTATION if joy == "wireless controller" else XBOX  # all a PS4 one says on Android


static func help(where: String) -> String:
	return HELP[where].format(names())


# Every command of what the player holds: a controller, a touch screen, or a keyboard and a mouse.
static func controls(touching: bool) -> String:
	if active:
		return help("all")
	if touching:
		return "À gauche de l'écran, glisse le pouce pour marcher ; à droite, pour regarder. Les gros boutons font le reste. Bloqué dans le décor ? « Coincé »."
	return ("ZQSD ou flèches : marcher.  Souris : regarder.  Maj : courir.  Espace : sauter.\n"
		+ "F : lampe.  E : portes, parler, « Suis-moi ! », relever, ascenseur.  V : vue 1re / 3e personne.\n"
		+ "Tab : galerie, au Salon.  G : montrer un endroit aux autres.  Entrée : écrire.\n"
		+ "K : se débloquer.  Échap : menu.")


# What to press on the device in use: press("menu", "Échap") is "Start" with a controller.
static func press(what: String, key: String) -> String:
	if active:
		return names()[what]
	return TOUCH.get(what, key) if touch else key


# Our prompts name the E key ("E : parler à Fexa"): the controller's button instead when one is used,
# nothing on a touch screen, where the button itself says what it does.
static func prompt(text: String) -> String:
	if active:
		return text.replace("E : ", names().use + " : ")
	var at := text.find("E : ")
	return text if not touch or at < 0 else text.left(at) + text.substr(at + 4, 1).to_upper() + text.substr(at + 5)
