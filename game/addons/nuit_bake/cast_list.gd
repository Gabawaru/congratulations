extends RefCounted
# Who cast.gd prepares, one scene each: the file it comes from ("from", a catalog id), its outfit (or
# the names of the pieces), the pieces left out ("drop"), the colours changed by material name
# ("tint", "shine", "recolor": brightness, contrast, saturation), shorts painted on a body the outfit
# leaves bare ("shorts": metres above the hips, share of the thigh, colour), the fingers ("pose") and its moves
# by role: {anim, loop, speed, start, end, in_place, from (another file), upright}, or made from
# another role ({like, swing, lean, elbows, upright, arms}), see _remade. The game asks for the roles, see
# scripts/nuit/cast.gd: the ids here are the ones it knows.
# People of the story mode (cast_people.gd): "woman", "hair": [kind, colour], "dye": {piece: colour}, "shaved",
# "size", "error" and "sheet" (lighter ones for the crowd); a move {pose, of}: the limbs of another, held;
# "limbs": what a skeleton calls LeftArm, RightLeg... when it is not made like the others.

const MOVE_SOURCES := ["avatar", "chiku"]

const UPRIGHT := {"*Spine": 0.55, "*Spine1": 0.55, "*Spine2": 0.6, "*Neck": 0.8, "*Head": 0.9, "*Shoulder": 0.9}
const STROLL := {"swing": 24.0, "bend": 24.0, "out": 17.0}  # the arms of a walk, and of a run
const DASH := {"swing": 38.0, "bend": 88.0, "out": 22.0}
const FACE_SEEN := {"*Neck": 0.3, "*Head": 0.35}  # still sad, but not looking at her feet

const GIRL := {
	"idle": {"anim": "PARADAedit"},
	"wave": {"anim": "SALUDO chiku edit", "loop": false},
	"clap": {"anim": "APLAUSOedit"},
	"dance": {"anim": "BAILE2", "from": "chiku"},
	"sad": {"anim": "SAD_Idle", "from": "chiku", "upright": FACE_SEEN},
	"walk": {"anim": "CHIKU_SAD_WALK", "from": "chiku", "in_place": true, "upright": UPRIGHT, "arms": STROLL},
	"run": {"like": "walk", "swing": 1.7, "lean": 6.0, "upright": UPRIGHT, "arms": DASH},
}
# The files' own moves turn finger bones the mesh does not follow: the hands stayed flat as boards.
const FINGERS := {"Pointer*": Vector3(18, 0, 0), "Middle*": Vector3(20, 0, 0), "Ring*": Vector3(22, 0, 0), "Pinky*": Vector3(24, 0, 0), "Little*": Vector3(24, 0, 0)}

# For the outfits that leave the hips bare: from 14 cm above the top of the thigh to a third of it.
const SHORTS := [0.14, 0.34]

const PLAYER := {
	"idle": {"anim": "IDIOT IDLE1"},
	"walk": {"anim": "PROTA WALK fachero2", "in_place": true},
	"run": {"anim": "IDIOT corre frente", "in_place": true},
	"down": {"anim": "IDIOT_AGACHADO_IDLE"},
}
const POSED := {
	"sit": {"pose": "sit", "of": "idle"}, "drive": {"pose": "drive", "of": "idle"}, "aim": {"pose": "aim", "of": "idle"},
	"hands_up": {"pose": "hands_up", "of": "idle"}, "talk": {"pose": "talk", "of": "idle"}, "phone": {"pose": "phone", "of": "idle"}, "carry": {"pose": "carry", "of": "idle"},
}
const GESTURES := {
	"wave": {"anim": "SALUDO chiku edit", "from": "chiku", "loop": false},
	"clap": {"anim": "APLAUSOedit", "from": "chiku"},
	"dance": {"anim": "BAILE2", "from": "chiku"},
}
# What the hunters of the basements do once they have found a job in town (Padoru's bag hangs from her hand).
const HIRED := {
	"hands_up": {"pose": "hands_up", "of": "idle"}, "wave": {"pose": "hello", "of": "idle"}, "dance": {"pose": "cheer", "of": "walk"},
}
const TALKING := {"talk": {"pose": "talk", "of": "idle"}, "phone": {"pose": "phone", "of": "idle"}, "carry": {"pose": "carry", "of": "idle"}}
const WOMAN := {
	"idle": {"anim": "PARADAedit", "from": "chiku"},
	"walk": {"anim": "CHIKU_SAD_WALK", "from": "chiku", "in_place": true, "upright": UPRIGHT, "arms": STROLL},
	"run": {"like": "walk", "swing": 1.7, "lean": 6.0, "upright": UPRIGHT, "arms": DASH},
	"down": {"anim": "IDIOT_AGACHADO_IDLE"},
}
const CROWD := {"error": {"pc": 0.007, "mobile": 0.02}, "sheet": {"pc": Vector2i(1024, 1024), "mobile": Vector2i(512, 1024)}}

const HEAD := "CABEZA_JASON_(hair|eyes|head)$"
const HEAD_GLASSES := "CABEZA_SIN_MASCARA_(glasses|eyes|head|SOMBRERO_hair)$"
const HEAD_BALD := "CABEZA_JP_(eyes|head)$"
const HEAD_AFRO := "CABEZA_PAYASO_(eyes|head|PELUCA)$"
const UNIFORM := "UNIFORME_%s_(belt|body|buckle|neck|pants|shirt|shoes|tie|tieNeck)$"
const TEE := "TRAJE_CAMISETA_(body|neck|shirt|shoes|pants__1_)$"

const BROWN := Color(0.40, 0.25, 0.16)
const BLACK := Color(0.22, 0.19, 0.21)
const BLOND := Color(0.98, 0.80, 0.48)
const GINGER := Color(0.80, 0.33, 0.15)
const GREY := Color(0.80, 0.80, 0.83)
const PINK := Color(1.0, 0.48, 0.68)
const LILAC := Color(0.66, 0.50, 0.95)
const TAN := Color(0.86, 0.72, 0.62)  # skins, over the pictures'
const OLIVE := Color(0.76, 0.60, 0.48)
const DARK := Color(0.64, 0.46, 0.37)


static func all() -> Dictionary:
	var sad := {"dance": {"anim": "BAILE2"}, "sad": {"anim": "SAD_Idle", "upright": FACE_SEEN}, "walk": {"anim": "CHIKU_SAD_WALK", "in_place": true, "upright": UPRIGHT, "arms": STROLL}}
	var out := {}
	for outfit: Array in [["habillee", "Habillée"], ["mcronalds", "McRonalds"]]:
		out["bonfie-" + outfit[0]] = _girl("bonfie", outfit[1], {"wave": {"anim": "SALUDO Bonfie edit", "loop": false}}, {"drop": "VALE_Body$"})
	for outfit: Array in [["habillee", "Habillée"], ["max888", "Max888"]]:
		out["chiku-" + outfit[0]] = _girl("chiku", outfit[1], sad, {"drop": "Pizza"})
	out["chiku-habillee"].shorts = SHORTS + [Color(0.09, 0.11, 0.2)]
	out["fexa-habillee"] = _girl("fexa", "Habillée", {"wave": {"anim": "SALUDA marie", "loop": false}})
	out["frenni-habillee"] = _girl("frenni", "Habillée", {"idle": {"anim": "FRENNIPARADAedit"}, "wave": {"anim": "SALUDO frenni edit", "loop": false}, "dance": {"anim": "FRENNI BAILE1"}},
		{"shorts": SHORTS + [Color(0.05, 0.05, 0.06)]})
	for outfit: Array in [["habillee", "Habillée"], ["noel", "Noël"], ["grenouillere", "Grenouillère"]]:
		out["marie-" + outfit[0]] = _girl("marie", outfit[1], sad.merged({"wave": {"anim": "SALUDA marie", "loop": false}}))
	var golden := sad.merged({"idle": {"anim": "PARADAedit", "from": "chiku"}, "wave": {"anim": "SALUDA GOLDIE", "loop": false}})
	out["goldie-habillee"] = _girl("goldie", "Habillée", golden, {"shorts": SHORTS + [Color(0.06, 0.05, 0.05)]})
	# The same body as Goldie in both games; here hers is steel and not gold.
	out["type0-habillee"] = _girl("goldie", "Habillée", golden, {"shorts": SHORTS + [Color(0.07, 0.09, 0.12)],
		"recolor": {"^Type 0 Texture$": [1.25, 1.0, 0.08], "Clothes": [1.15, 1.05, 0.25]},
		"tint": {"^Type 0 Texture$": Color(0.86, 0.94, 1.0), "Clothes": Color(0.7, 0.85, 1.0)}})

	var looks := ["UNIFORME_REGULAR|CABEZA_SIN_MASCARA_(glasses|eyes|head|SOMBRERO_hair)$", "TRAJE_RAPERO|CABEZA_GORRA", "TRAJE_NCE|CABEZA_NCE",
		"TRAJE_NAVID|GORRO_NAVIDEÑO", "TRAJE_SNAKE|CABEZA_SNAKE"]
	for i in looks.size():
		out["avatar-%d" % (i + 1)] = {"from": "avatar", "pieces": looks[i], "moves": PLAYER.merged(GESTURES).merged(POSED)}

	out["endo"] = {"from": "endo", "tint": {"Limbs": Color(0.52, 0.5, 0.5), "Joints": Color(0.16, 0.15, 0.17)}, "moves": {
		"idle": {"anim": "ROBOT_QUIETO_edit"}, "walk": {"anim": "ROBOT WALKING edit", "in_place": true}, "run": {"like": "walk", "swing": 1.6, "lean": 13.0, "elbows": 55.0}, "stun": {"anim": "ROBOT_DISTRAE1"}}.merged(GESTURES).merged(POSED)}
	var his := {"Head": "Head", "RightHand": "Hands_R", "LeftHand": "Hand_L"}
	for side: Array in [["Left", "_L"], ["Right", "_R"]]:
		for limb: Array in [["Arm", "Arm"], ["ForeArm", "Elbow"], ["UpLeg", "Leg"], ["Leg", "Knee"], ["Foot", "Foot"]]:
			his[side[0] + limb[0]] = limb[1] + side[1]
	out["dr_livesey"] = {"from": "dr_livesey", "limbs": his, "moves": {
		"idle": {"anim": "LIVstandX"}, "walk": {"anim": "LIVwalkX", "in_place": true}, "run": {"like": "walk", "swing": 1.6, "lean": 8.0}, "stun": {"anim": "LIVdistraccionX"}}.merged(HIRED).merged(TALKING)}
	out["padoru"] = {"from": "padoru", "limbs": {"Head": "Spine", "face": 0.62, "LeftArm": "Arm_L", "LeftForeArm": "Forearm_L", "RightArm": "Arm_R", "RightForeArm": "Forearm_R", "RightHand": "Hand_R"}, "moves": {
		"idle": {"anim": "PadoruSTAND1"}, "walk": {"anim": "PadoruWALK1", "in_place": true}, "run": {"like": "walk", "swing": 1.5, "lean": 10.0}, "stun": {"anim": "PadoruEXPLOTA1"}}.merged(HIRED)}
	out.merge(_town())
	return out


# Baie-Néon: who has a name, who has a uniform, who passes by.
static func _town() -> Dictionary:
	var out := {}
	out["nadia"] = _woman("TRAJE_NCE|" + HEAD, ["chignon", BROWN], {"tint": {"PIEL": OLIVE}, "size": 0.96})
	out["ines"] = _woman(TEE + "|CABEZA_SNAKE", ["queue", GINGER], {"dye": {"CAMISETA_shirt": Color(1.0, 0.72, 0.18), "SnakeBanadana": Color(0.85, 0.16, 0.18), "CABELLO": GINGER}, "print": 2, "size": 0.97})
	out["lea"] = _woman("TRAJE_POSTAL|TRAJE_MASTERMAX_(pants|shoes)$|" + HEAD, ["carre", BLOND], {"size": 0.95})
	out["maud"] = _woman("TRAJE_MASTERMAX|" + HEAD_GLASSES, ["chignon", GREY], {"tint": {"PIEL": TAN}, "size": 0.96})
	var navy := {"_shirt$": Color(0.34, 0.46, 0.70), "_pants$": Color(0.16, 0.19, 0.29)}
	out["agent-h"] = _man(UNIFORM % "REGULAR" + "|CABEZA_FACHA", {"dye": navy, "size": 1.03})
	out["agent-f"] = _woman(UNIFORM % "REGULAR" + "|CABEZA_FACHA", ["queue", BROWN], {"dye": navy, "size": 0.98})
	out["vasseur"] = _man(UNIFORM % "REGULAR" + "|TemplarHat|CABEZA_JP_head$", {"dye": {"_shirt$": Color(0.17, 0.18, 0.24), "_pants$": Color(0.10, 0.10, 0.14)}, "size": 1.1})
	out["fusible-1"] = _man("TRAJE_JP|CABEZA_GORRA", {"dye": {"CABEZA_GORRA_hair": Color(0.35, 0.95, 0.75)}, "size": 1.04})
	out["fusible-2"] = _woman("TRAJE_JP|CABEZA_GORRA", ["queue", PINK], {"size": 0.98})
	out["fusible-3"] = _man("TRAJE_GAPA|" + HEAD_BALD, {"tint": {"PIEL": DARK}, "size": 1.08})
	out["collegue-1"] = _man("TRAJE_NCE|CABEZA_NCE", {"shaved": true})
	out["collegue-2"] = _woman(UNIFORM % "YOUHUBE" + "|" + HEAD_GLASSES, ["carre", BLACK], {"size": 0.95})
	out["patron"] = _man("TRAJE_MASTERMAX|CABEZA_CALVO", {"dye": {"_shirt$": Color(0.45, 0.46, 0.52)}, "size": 1.06})
	out["passant-1"] = _man("TRAJE_FACHA|" + HEAD, {"shaved": true, "size": 1.02})
	out["passant-2"] = _man("TRAJE_CASUAL|" + HEAD_BALD, {"dye": {"_shirt$": Color(0.30, 0.55, 0.95)}, "tint": {"PIEL": DARK}, "size": 1.05})
	out["passant-3"] = _man(TEE + "|" + HEAD_AFRO, {"dye": {"_shirt$": Color(1.0, 0.45, 0.25), "PELUCA": BLACK}, "print": 1, "tint": {"PIEL": DARK}})
	out["passant-4"] = _man("TRAJE_MASTERMAX|CABEZA_DROSS_(eyes|head|GORRO|hair)$", {"dye": {"_shirt$": Color(0.92, 0.88, 0.76), "DROSS_hair": GREY}, "size": 0.98})
	out["passant-5"] = _man("TRAJE_RAPERO|" + HEAD, {"dye": {"JASON_hair": BLOND}, "shaved": true, "size": 1.0})
	out["passant-6"] = _man(UNIFORM % "YOUHUBE" + "|CABEZA_CALVO", {"dye": {"_shirt$": Color(0.45, 0.88, 0.85)}, "tint": {"PIEL": TAN}, "size": 1.03})
	out["passante-1"] = _woman("TRAJE_CASUAL|" + HEAD, ["long", BROWN], {"dye": {"_shirt$": Color(0.25, 0.80, 0.78)}, "size": 0.95})
	out["passante-2"] = _woman(TEE + "|" + HEAD, ["carre", PINK], {"dye": {"_shirt$": Color(0.62, 0.66, 0.95)}, "print": 3, "size": 0.94})
	out["passante-3"] = _woman("TRAJE_FACHA|" + HEAD, ["queue", BLOND], {"dye": {"FACHA_shirt": Color(0.95, 0.42, 0.55)}, "size": 0.97})
	out["passante-4"] = _woman("TRAJE_NCE|" + HEAD_GLASSES, ["chignon", GINGER], {"size": 0.96})
	out["passante-5"] = _woman(TEE + "|" + HEAD_AFRO, [], {"dye": {"_shirt$": Color(1.0, 0.82, 0.25), "PELUCA": BLACK}, "tint": {"PIEL": DARK}, "size": 0.98})
	out["passante-6"] = _woman("TRAJE_ONESIE|" + HEAD, ["long", LILAC], {"tint": {"PIEL": TAN}, "size": 0.94})
	# The seven once Épiderme is done: a woman's body each, and what is left of who they were goes on her head (wear.gd, PAST).
	out["bonfie-humaine"] = _woman(TEE + "|" + HEAD, ["long", LILAC], {"dye": {"_shirt$": Color(0.42, 0.28, 0.72)}, "print": 2, "size": 1.01})
	out["chiku-humaine"] = _woman("TRAJE_CASUAL|" + HEAD, ["carre", BLOND], {"dye": {"_shirt$": Color(1.0, 0.76, 0.22)}, "size": 0.95})
	out["fexa-humaine"] = _woman("TRAJE_FACHA|" + HEAD, ["queue", GINGER], {"dye": {"FACHA_shirt": Color(0.86, 0.22, 0.16)}, "size": 0.98})
	out["frenni-humaine"] = _woman("TRAJE_NCE|" + HEAD, ["long", BROWN], {"tint": {"PIEL": DARK}, "size": 0.96})
	out["marie-humaine"] = _woman("TRAJE_MASTERMAX|" + HEAD, ["long", BLACK], {"dye": {"_shirt$": Color(0.16, 0.16, 0.2)}, "size": 0.99})
	out["goldie-humaine"] = _woman(UNIFORM % "REGULAR" + "|" + HEAD_GLASSES, ["carre", BLOND], {"dye": {"_shirt$": Color(1.0, 0.82, 0.36), "_pants$": Color(0.24, 0.2, 0.18)}, "tint": {"PIEL": OLIVE}, "size": 1.02})
	out["type0-humaine"] = _woman("TRAJE_CASUAL|" + HEAD, ["queue", GREY], {"dye": {"_shirt$": Color(0.62, 0.82, 1.0)}, "tint": {"PIEL": TAN}, "size": 1.0})
	for id: String in out:
		if id.get_slice("-", 0) in ["passant", "passante", "agent", "fusible", "collegue", "patron"]:
			out[id].merge(CROWD)
	# More looks for the players of the story, women included.
	var more := {"avatar-6": ["TRAJE_POSTAL|TRAJE_MASTERMAX_(pants|shoes)$|" + HEAD, false, []], "avatar-7": ["TRAJE_TEMPLARIO_(body|pants|shirt|shoes)$|TemplarHat|CABEZA_JP_head$", false, []],
		"avatar-8": ["TRAJE_PAYASO|CABEZA_PAYASO", false, []], "avatar-9": ["TRAJE_VAMPIRO|CABEZA_NCE_(eyes|head)|" + HEAD, false, []],
		"avatar-10": [UNIFORM % "REGULAR" + "|" + HEAD_GLASSES, true, ["long", BLACK]], "avatar-11": ["TRAJE_CASUAL|" + HEAD, true, ["queue", GINGER]], "avatar-12": ["TRAJE_FACHA|" + HEAD, true, ["carre", BROWN]]}
	for id: String in more:
		out[id] = _woman(more[id][0], more[id][2], {"size": 0.97}) if more[id][1] else _man(more[id][0], {})
	out["avatar-9"].pieces = "TRAJE_VAMPIRO|" + HEAD
	return out


static func _man(pieces: String, more := {}) -> Dictionary:
	return {"from": "avatar", "pieces": pieces, "print": 0, "moves": PLAYER.merged(GESTURES).merged(POSED)}.merged(more, true)


# Her hair takes the dye of the locks added to it.
static func _woman(pieces: String, hair: Array, more := {}) -> Dictionary:
	var out := {"from": "avatar", "pieces": pieces, "print": 0, "woman": true, "moves": WOMAN.merged(GESTURES).merged(POSED)}.merged(more, true)
	if not hair.is_empty():
		out.hair = hair
		out.dye = {"_hair$": hair[1], "CABELLO$": hair[1]}.merged(out.get("dye", {}), true)
	return out


static func _girl(from: String, outfit: String, own: Dictionary, more := {}) -> Dictionary:
	return {"from": from, "outfit": outfit, "pose": FINGERS, "moves": own.merged(GIRL).merged(POSED)}.merged(more)
