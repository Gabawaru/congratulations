extends RefCounted
# The voices: every line of the characters is recorded in the two languages, the player's choice says which one is
# played, and what was not recorded is babbled. The inhabitants share eight voices, that go with who they are.

const Voices := preload("res://scripts/histoire/voices.gd")
const VoiceLines := preload("res://addons/nuit_bake/voice_lines.gd")
const Citizens := preload("res://scripts/histoire/citizens.gd")
const Folk := preload("res://scripts/histoire/folk.gd")
const Music := preload("res://scripts/nuit/music.gd")
const Quality := preload("res://scripts/nuit/quality.gd")
const TOYS := ["padoru", "boulon"]  # little machines: they only babble


func _frames(n: int) -> void:
	for i in n:
		await (Engine.get_main_loop() as SceneTree).process_frame


func test_every_line_is_recorded_in_two_languages() -> String:
	var missing := []
	var lines: Array = VoiceLines.all()
	for tongue: String in Quality.TONGUES:
		Quality.set_tongue(tongue)
		for l: Dictionary in lines:
			if not l.who in TOYS and not Voices.has(l.who, l.text):
				missing.append("%s, %s: %s" % [tongue, l.who, l.text])
	Quality.set_tongue("en")
	if lines.size() < 1000:
		return "only %d lines listed" % lines.size()
	return "" if missing.is_empty() else "%d lines without a voice, as %s" % [missing.size(), missing[0]]


func test_the_language_of_the_voices_is_kept() -> String:
	var kept := FileAccess.get_file_as_string(Quality.FILE)
	var line := "Bonsoir."
	var out := ""
	Quality.set_tongue("fr")
	if not Voices.file("frenni", line).begins_with("res://assets/voix/fr/"):
		out = "French voices come from %s" % Voices.file("frenni", line)
	Quality.write()
	Quality.set_tongue("en")
	if not Voices.file("frenni", line).begins_with("res://assets/voix/en/"):
		out = "English voices come from %s" % Voices.file("frenni", line)
	Quality._read = false
	Quality.read()
	if Quality.tongue != "fr":
		out = "the choice was not kept (%s)" % Quality.tongue
	Quality.set_tongue("klingon")
	if Quality.tongue != "en":
		out = "an unknown language should be English, not « %s »" % Quality.tongue
	var file := FileAccess.open(Quality.FILE, FileAccess.WRITE)
	file.store_string(kept)
	file.close()
	return out


# One line said in the two languages: two recordings, and a third way when nobody recorded it.
func test_a_line_is_said_or_babbled() -> String:
	var l: Dictionary = VoiceLines.all().filter(func(x: Dictionary) -> bool: return x.who == "livesey")[0]
	var out := ""
	for tongue: String in Quality.TONGUES:
		Quality.set_tongue(tongue)
		var long := Voices.say(l.who, l.text)
		await _frames(2)
		if long < 0.3 or not Voices._player.playing:
			out = "%s: « %s » lasts %.1f s, playing: %s" % [tongue, l.text, long, Voices._player.playing]
	Quality.set_tongue("en")
	var none := Voices.say("livesey", "Personne n'a enregistré cette phrase-là, évidemment.")
	if none != 0.0 or Voices._babble == 0 or Voices._player.playing:
		out = "a line without a recording: %.1f s, %d syllables, playing: %s" % [none, Voices._babble, Voices._player.playing]
	Voices.hush()
	return out


# Up to the first stop it can be a voice, then syllables: the names could not all be recorded.
func test_how_a_line_begins() -> String:
	for pair: Array in [["Ne le répétez pas : Léa a volé un bus.", "Ne le répétez pas :"], ["Je l'ai vue ! Elle court.", "Je l'ai vue !"], ["Non... Peut-être.", ""], ["Rien à dire", ""], ["Bonjour.", ""]]:
		if Voices.head(pair[0]) != pair[1]:
			return "« %s » begins with « %s »" % [pair[0], Voices.head(pair[0])]
	return "" if Voices.spoken("(Elle rit.) Bonsoir (tout bas) à toi.") == "Bonsoir  à toi." else "« %s »" % Voices.spoken("(Elle rit.) Bonsoir (tout bas) à toi.")


func test_the_music_steps_back_for_a_voice() -> String:
	Music.dj()
	Music.make_room(5.0, 1.0)
	for i in 300:
		if Music._down < Music.BACK - 0.1:
			await _frames(1)
	var back: float = Music._down
	Music.make_room(0.0)
	for i in 600:
		if Music._down > 0.0:
			await _frames(1)
	return "" if back > Music.BACK - 0.2 and Music._down == 0.0 else "%.1f dB lower while someone speaks, %.1f after" % [back, Music._down]


# A deep voice and grey hair go together, and nobody has the voice of somebody else.
func test_a_voice_goes_with_who_they_are() -> String:
	var heard := {}
	for k in Citizens.MANY:
		var c := Citizens.one(k)
		heard[c.voice] = true
		if (c.voice.right(1) == "3") != (c.hair in Citizens.GREY):
			return "%s has %s and hair %s" % [c.name, c.voice, c.hair]
		if c.voice.begins_with("rue_f") != c.woman:
			return "%s has %s" % [c.name, c.voice]
		if Voices.voice_of("c%d" % k) != c.voice:
			return "%s would speak with %s" % [c.name, Voices.voice_of("c%d" % k)]
	if heard.size() != Citizens.VOICES.size():
		return "%d voices for the whole town" % heard.size()
	for k: int in [0, 57, 319]:
		var one := Citizens.with_voice(k, ["rue_m2"])
		if Citizens.one(one).voice != "rue_m2":
			return "asked for rue_m2 from %d on, got %s" % [k, Citizens.one(one).voice]
	return ""


# Whatever the turn, each of the eight voices has a line of its own in every table of the street.
func test_the_lines_of_the_street_are_shared_out() -> String:
	for table: Array in [Citizens.LAUGHS, Citizens.GROANS, Citizens.TALES]:
		if table.size() % 4 != 0:
			return "a table of %d lines cannot be shared between eight voices" % table.size()
		for voice: String in Citizens.VOICES:
			for r in 5:
				if Citizens.own(voice, table, r) == "":
					return "%s has nothing to say" % voice
	return ""
