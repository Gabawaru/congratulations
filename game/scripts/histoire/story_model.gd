extends RefCounted
# What the story remembers, and its rules: the calendar, the money, what each player is to each
# character, the missions done, the cars, the clothes, the newspaper. No scene, no network here: the
# host holds one, changes it, saves it and sends its state to the others.

const Folk := preload("res://scripts/histoire/folk.gd")
const Missions := preload("res://scripts/histoire/missions.gd")
const Wear := preload("res://scripts/histoire/wear.gd")
const Gigs := preload("res://scripts/histoire/gigs.gd")
const Goods := preload("res://scripts/histoire/goods.gd")
const Citizens := preload("res://scripts/histoire/citizens.gd")

const FORMAT := 1
const SHARED := "histoire.json"  # beside the save of the arcade
const LOOKS := 12
const TOKENS := 20  # hidden in the town
const PRESENTS := ["traineau"]  # what drives and is not for sale
const CARS := {"berline": 420, "break": 380, "taxi": 520, "camionnette": 460, "cabriolet": 690, "bar": 2400}
const ENGINES := [180, 420]  # price of each step
const PAINT := 40
const RIMS := 35
const NEON := 90
const RING := 250
const TICKET := 60  # a plane, return included
const FINE := 80
const BOLT := 120  # the little robot
const MOST_GIGS := 3  # contracts one can have promised at the same time
const PER_RANK := 12  # reputation points
const NEWS_ORDER := ["wedding", "concert", "office", "chase", "caught", "splash", "paint", "confetti", "crash", "wheel", "service", "date", "start"]

var state := fresh()


static func fresh() -> Dictionary:
	return {
		"format": FORMAT, "day": 1, "minute": 484.0, "money": 40,
		"done": [], "mission": "", "step": 0,
		"people": {},  # player's name -> {look, cloth, hair, hat, arms, love: {who: see _entry}}
		"cars": [{"kind": "cabriolet", "paint": "#e8506a", "rims": 0, "neon": "", "engine": 0, "seized": false}],
		"wear": {}, "clothes": [],  # who -> what she wears; what was bought or won
		"pet": false, "deeds": ["start"], "paper": {}, "tokens": [], "brigade": true, "seen": [],
		"xp": 0, "rep": {"ville": 0, "rue": 0},
		"gigs": [], "gig": "", "taken": [],  # contracts promised (an offer and "due"); the one under way; offers that left the board
		"dossier": {"seed": 1, "part": 0},  # the endless stories: the one under way
		"folks": {},  # inhabitant's number -> {mood, did, turn}: what they remember of the players
		"stats": {}, "today": {}, "won": [],  # since the beginning, since this morning; the challenges of the day already paid
		"shops": {}, "shares": {}, "bank": 0, "trophies": [],  # businesses -> level; how many of each share
		"jetons": 0, "prizes": [], "hats": [],  # the tokens (those of the arcade, doings.gd); what is on the casino's wheel; the hats bought
		"dyes": {}, "dyes_won": {},  # who -> the colour of the wheel she wears; those won for her (the arcade's save says)
		"tools": [], "bag": [], "stash": [], "human": [], "shut": 0,  # of the burglar; the girls who took the human skin; the day the restaurant was closed by a scandal
	}


# A save made of the right kinds of things, whatever the file held; {} when it cannot be used.
static func normalise(got: Variant) -> Dictionary:
	if typeof(got) != TYPE_DICTIONARY or int(got.get("format", 0)) != FORMAT:
		return {}
	var out := fresh()
	for key: String in out:
		if not got.has(key):
			continue
		var is_number: bool = typeof(out[key]) in [TYPE_INT, TYPE_FLOAT] and typeof(got[key]) in [TYPE_INT, TYPE_FLOAT]
		if is_number:
			out[key] = float(got[key]) if key == "minute" else int(got[key])
		elif typeof(out[key]) == typeof(got[key]):
			out[key] = got[key]
	out.day = maxi(1, out.day)
	out.minute = fposmod(out.minute, 1440.0)
	out.money = clampi(out.money, 0, 9999999)
	out.done = out.done.filter(func(id: Variant) -> bool: return typeof(id) == TYPE_STRING and not Missions.get_mission(id).is_empty())
	if Missions.get_mission(out.mission).is_empty():
		out.mission = ""
	_normalise_more(out)
	var steps: int = 0 if out.mission == "" and out.gig == "" else (Missions.get_mission(out.mission) if out.mission != "" else _made(out, out.gig)).steps.size()
	out.step = clampi(out.step, 0, maxi(0, steps - 1))
	out.tokens = out.tokens.map(func(k: Variant) -> int: return int(k))
	out.clothes = out.clothes.filter(func(id: Variant) -> bool: return Wear.OUTFITS.has(id))
	var cars := []
	for car: Variant in out.cars:
		if typeof(car) == TYPE_DICTIONARY and (CARS.has(car.get("kind", "")) or car.get("kind", "") in PRESENTS):
			cars.append({"kind": car.kind, "paint": String(car.get("paint", "#e8506a")), "rims": int(car.get("rims", 0)), "neon": String(car.get("neon", "")), "engine": clampi(int(car.get("engine", 0)), 0, 2), "seized": bool(car.get("seized", false))})
	out.cars = cars if not cars.is_empty() else fresh().cars
	var people := {}
	for who: Variant in out.people:
		if typeof(who) == TYPE_STRING and typeof(out.people[who]) == TYPE_DICTIONARY:
			people[who] = _player(out.people[who])
	out.people = people
	for who: Variant in out.wear.keys():
		if not Folk.WHO.has(who) or not Wear.OUTFITS.has(out.wear[who]):
			out.wear.erase(who)
	return out


static func _normalise_more(out: Dictionary) -> void:
	out.xp = maxi(0, out.xp)
	out.bank = maxi(0, out.bank)
	for side: String in ["ville", "rue"]:
		out.rep[side] = maxi(0, int(out.rep.get(side, 0)))
	var gigs := []
	for g: Variant in out.gigs:
		if typeof(g) == TYPE_DICTIONARY and (Gigs.ALL.has(g.get("key", "")) or g.get("key", "") == "dossier"):
			gigs.append({"id": String(g.get("id", "")), "key": g.key, "seed": int(g.get("seed", 0)), "side": "rue" if g.get("side", "") == "rue" else "ville", "rank": int(g.get("rank", 0)), "due": float(g.get("due", 0.0)), "part": clampi(int(g.get("part", 0)), 0, 3)})
	out.gigs = gigs
	if out.mission != "" or not gigs.any(func(g: Dictionary) -> bool: return g.id == out.gig):
		out.gig = ""
	out.dossier = {"seed": int(out.dossier.get("seed", 1)), "part": clampi(int(out.dossier.get("part", 0)), 0, 3)}
	var folks := {}
	for k: Variant in out.folks:
		var f: Variant = out.folks[k]
		if typeof(f) == TYPE_DICTIONARY and String(k).is_valid_int() and int(String(k)) < Citizens.MANY:
			folks[String(k)] = {"mood": clampi(int(f.get("mood", 0)), -100, 100), "did": f.get("did", []), "turn": int(f.get("turn", 0))}
	out.folks = folks
	for key: String in ["stats", "today", "shares", "shops"]:
		for name: Variant in out[key].keys():
			if typeof(name) == TYPE_STRING and typeof(out[key][name]) in [TYPE_INT, TYPE_FLOAT] and (key != "shares" or Goods.SHARES.has(name)) and (key != "shops" or Goods.SHOPS.has(name)):
				out[key][name] = maxi(0, int(out[key][name]))
			else:
				out[key].erase(name)
	out.tools = out.tools.filter(func(t: Variant) -> bool: return Goods.TOOLS.has(t))
	out.human = out.human.filter(func(who: Variant) -> bool: return who in Folk.GIRLS)
	out.hats = out.hats.filter(func(id: Variant) -> bool: return Wear.FOR_PLAYERS.has(id) and id != "")
	out.prizes = []  # the wheel is filled again
	for who: Variant in out.dyes.keys():
		if not who in Folk.GIRLS or typeof(out.dyes[who]) != TYPE_STRING:
			out.dyes.erase(who)
	for key: String in ["bag", "stash"]:
		out[key] = out[key].filter(func(t: Variant) -> bool: return Goods.LOOT.has(t))
	out.won = out.won.map(func(k: Variant) -> int: return int(k))


static func _player(p: Dictionary) -> Dictionary:
	var out := {"look": clampi(int(p.get("look", 0)), 0, LOOKS - 1), "cloth": String(p.get("cloth", "")), "hair": String(p.get("hair", "")), "hat": String(p.get("hat", "")), "arms": [], "love": {}}
	for arm: Variant in p.get("arms", []):
		if arm in ["impulsion", "peinture", "confettis"] and not arm in out.arms:
			out.arms.append(arm)
	var love: Variant = p.get("love", {})
	if typeof(love) == TYPE_DICTIONARY:
		for who: Variant in love:
			if (who in Folk.GIRLS or who in Folk.HUMANS) and typeof(love[who]) == TYPE_DICTIONARY:
				var e := _entry()
				for key: String in e:
					if typeof(e[key]) == TYPE_BOOL:
						e[key] = bool(love[who].get(key, false))
					else:
						e[key] = int(love[who].get(key, 0))
				e.points = clampi(e.points, 0, 100)
				out.love[who] = e
	return out


# points; heard: talks they had; the days of the last talk, gift and date; what was said and done.
static func _entry() -> Dictionary:
	return {"points": 0, "heard": 0, "talked": 0, "given": 0, "dated": 0, "word": false, "ring": false, "married": false}


# "" or what went wrong.
func load_file(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var got := normalise(JSON.parse_string(FileAccess.get_file_as_string(path)))
	if got.is_empty():
		DirAccess.copy_absolute(path, path + ".illisible")
		return "La sauvegarde de l'histoire est illisible : une copie est gardée, l'histoire recommence."
	state = got
	return ""


func save_file(path: String) -> String:
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return "Impossible d'écrire la sauvegarde de l'histoire."
	file.store_string(JSON.stringify(state))
	file.close()
	return "" if DirAccess.rename_absolute(tmp, path) == OK else "Impossible d'écrire la sauvegarde de l'histoire."


# --- calendar ---

func hour() -> float:
	return state.minute / 60.0


# True when a new day began (at midnight) on the way.
func advance(minutes: float) -> bool:
	state.minute += minutes
	if state.minute < 1440.0:
		return false
	state.minute = fposmod(state.minute, 1440.0)
	state.day += 1
	return true


# Minutes until this hour comes.
func until(h: float) -> float:
	return fposmod(h * 60.0 - state.minute, 1440.0)


static func clock(minute: float) -> String:
	return "%d h %02d" % [int(minute / 60.0) % 24, int(minute) % 60]


# The girls are free from 2:00 to 8:00; once the story is finished it is the Brigade that is off (state.brigade).
func free_hours() -> bool:
	return hour() >= 2.0 and hour() < 8.0


func finished() -> bool:
	return Missions.finished(state.done)


func has_brigade() -> bool:
	return state.brigade and not free_hours()


# --- money ---

func can_pay(price: int) -> bool:
	return state.money >= price


func pay(price: int) -> bool:
	if price < 0 or state.money < price:
		return false
	state.money -= price
	return true


func earn(sum: int) -> void:
	state.money = maxi(0, state.money + sum)


# --- people ---

func player(name: String) -> Dictionary:
	if not state.people.has(name):
		var p := _player({})
		var taken: Array = state.people.values().map(func(o: Dictionary) -> int: return o.look)
		while p.look in taken and p.look < LOOKS - 1:
			p.look += 1
		state.people[name] = p
	return state.people[name]


func love(name: String, who: String) -> Dictionary:
	var all: Dictionary = player(name).love
	if not all.has(who):
		all[who] = _entry()
	return all[who]


func points(name: String, who: String) -> int:
	return player(name).love.get(who, {"points": 0}).points


func level(name: String, who: String) -> int:
	var e: Dictionary = player(name).love.get(who, _entry())
	return Folk.level(e.points, e.ring, e.married)


func level_name(name: String, who: String) -> String:
	return Folk.LEVELS[level(name, who)][0]


# More, or less; never past what was said so far: love takes a word, then a ring, then a wedding.
func like(name: String, who: String, more: int) -> void:
	if not (who in Folk.GIRLS or who in Folk.HUMANS):
		return
	var e := love(name, who)
	var top := 100 if e.married else 94 if e.ring else 94 if e.word else Folk.LOVE - 1
	e.points = clampi(e.points + more, 0, maxi(top, e.points if more < 0 else 0))


# Today's subject: [] when they already talked today.
func topic(name: String, who: String) -> Array:
	var e := love(name, who)
	return [] if e.talked == state.day else Folk.talk(who, level(name, who), e.heard)


# The answer k to today's subject: what she says to that, "" when it does not count.
func answer(name: String, who: String, k: int) -> String:
	var t := topic(name, who)
	if t.is_empty() or k < 0 or k >= t[2].size():
		return ""
	var e := love(name, who)
	e.talked = state.day
	e.heard += 1
	like(name, who, t[2][k][1])
	return t[2][k][2]


# A gift a day. [what she says, points], [] when it cannot be.
func give(name: String, who: String, thing: String) -> Array:
	var e := love(name, who)
	if not Folk.GIFTS.has(thing) or e.given == state.day or not pay(Folk.GIFTS[thing][1]):
		return []
	e.given = state.day
	var p := Folk.person(who)
	var how := 0 if thing in p.likes else 2 if thing in p.hates else 1
	var worth: int = [10, 4, -3][how]
	like(name, who, worth)
	return [Folk.THANKS[who][how], worth]


# Why they cannot go out there now, "" when they can.
func no_date(name: String, who: String, where: String) -> String:
	var d: Dictionary = Folk.DATES[where]
	var h := hour()
	if level(name, who) < 1:
		return "Vous ne vous connaissez pas assez."
	if love(name, who).dated == state.day:
		return "Vous êtes déjà sortis aujourd'hui."
	if not (h >= d.hours[0] and h < d.hours[1] or h + 24.0 < d.hours[1]):
		return "C'est fermé à cette heure-ci (ouvert de %d h à %d h)." % [d.hours[0], int(d.hours[1]) % 24]
	if not can_pay(d.price):
		return "Il faut %d €." % d.price
	return ""


func went_out(name: String, who: String, where: String) -> void:
	pay(Folk.DATES[where].price)
	love(name, who).dated = state.day
	like(name, who, 10)
	deed("date")


# The one they are engaged or married to, "".
func partner(name: String) -> String:
	for who: String in player(name).love:
		var e: Dictionary = player(name).love[who]
		if e.ring or e.married:
			return who
	return ""


func can_say_word(name: String, who: String) -> bool:
	return not love(name, who).word and points(name, who) >= Folk.LOVE - 1


func say_word(name: String, who: String) -> bool:
	if not can_say_word(name, who):
		return false
	love(name, who).word = true
	like(name, who, 6)
	return true


func can_propose(name: String, who: String) -> bool:
	return love(name, who).word and points(name, who) >= Folk.RING and partner(name) == ""


func propose(name: String, who: String) -> bool:
	if not can_propose(name, who) or not pay(RING):
		return false
	love(name, who).ring = true
	return true


func marry(name: String, who: String) -> bool:
	var e := love(name, who)
	if not e.ring or e.married:
		return false
	e.married = true
	e.points = 100
	deed("wedding")
	return true


func break_up(name: String, who: String) -> void:
	var e := love(name, who)
	e.word = false
	e.ring = false
	e.married = false
	e.points = mini(e.points, 40)


# Who lives in the flat: the partners of the players.
func at_home() -> Array:
	var out := []
	for name: String in state.people:
		var who := ""
		for w: String in state.people[name].love:
			if state.people[name].love[w].married:
				who = w
		if who != "" and not who in out:
			out.append(who)
	return out


# --- missions ---

# The one under way: of the story, or a contract, written the same way.
func mission() -> Dictionary:
	return Missions.get_mission(state.mission) if state.mission != "" else made(state.gig) if state.gig != "" else {}


func busy() -> bool:
	return state.mission != "" or state.gig != ""


func step() -> Dictionary:
	var m := mission()
	return m.steps[state.step] if not m.is_empty() and state.step < m.steps.size() else {}


# Those that can begin, none while one is under way.
func open_missions() -> Array:
	return Missions.open(state.done) if not busy() else []


func start(id: String) -> bool:
	if not open_missions().any(func(m: Dictionary) -> bool: return m.id == id):
		return false
	state.mission = id
	state.step = 0
	return true


# The next step; true when the mission is over: its reward is paid.
func next_step() -> bool:
	var m := mission()
	if m.is_empty():
		return false
	state.step += 1
	if state.step < m.steps.size():
		return false
	state.step = 0
	if state.gig != "":
		_gig_done(m)
		return true
	state.done.append(m.id)
	state.mission = ""
	gain_xp(90 + 15 * m.steps.size())
	var gain: Dictionary = m.get("gain", {})
	earn(gain.get("money", 0))
	for name: String in state.people:
		for who: String in gain.get("love", {}):
			like(name, who, gain.love[who])
		for arm: String in gain.get("arms", []):
			arm_with(name, arm)
	if m.id == "finale":
		deed("concert")
		state.brigade = false
	if m.id == "epiderme":
		state.human = Folk.GIRLS.duplicate()
	return true


func give_up() -> void:
	state.mission = ""
	state.gig = ""
	state.step = 0


# --- contracts ---

# Minutes since the very beginning.
func now() -> float:
	return (state.day - 1) * 1440.0 + state.minute


# The board changes every eight hours.
func slot() -> int:
	return int(now() / 480.0)


func rank(side: String) -> int:
	return state.rep[side] / PER_RANK


# What is on the board: what was taken, or done, is no longer there.
func offers(winter: bool) -> Array:
	var out := Gigs.offers(slot(), {"ville": rank("ville"), "rue": rank("rue")}, winter)
	var d: Dictionary = state.dossier
	out.append({"id": "dossier-%d-%d" % [d.seed, d.part], "key": "dossier", "seed": int(d.seed), "side": "ville", "rank": maxi(rank("ville"), rank("rue")), "part": int(d.part)})
	return out.filter(func(o: Dictionary) -> bool: return not o.id in state.taken)


static func _made(from: Dictionary, id: String) -> Dictionary:
	for g: Dictionary in from.gigs:
		if g.id == id:
			var out := Gigs.make(g)
			out.id = id
			return out
	return {"steps": []}


var _last_made := {}

func made(id: String) -> Dictionary:
	if _last_made.get("id", "") != id:
		_last_made = _made(state, id)
	return _last_made


# Promised: from now on, time runs. "" or why not.
func accept(o: Dictionary) -> String:
	if state.gigs.size() >= MOST_GIGS + (1 if o.key in Gigs.IMPOSED else 0):
		return "Trois promesses à la fois, c'est déjà beaucoup."
	if o.id in state.taken:
		return "Trop tard, c'est pris."
	var g := o.duplicate()
	g.due = now() + float(Gigs.make(o).hours) * 60.0
	state.gigs.append(g)
	state.taken.append(o.id)
	if state.taken.size() > 60:
		state.taken = state.taken.slice(-40)
	return ""


func begin_gig(id: String) -> bool:
	if busy() or not state.gigs.any(func(g: Dictionary) -> bool: return g.id == id):
		return false
	state.gig = id
	state.step = 0
	return true


func drop(id: String) -> void:
	state.gigs = state.gigs.filter(func(g: Dictionary) -> bool: return g.id != id)
	if state.gig == id:
		state.gig = ""
		state.step = 0


func _gig_done(m: Dictionary) -> void:
	var g: Dictionary = state.gigs.filter(func(o: Dictionary) -> bool: return o.id == state.gig)[0]
	earn(m.pay)
	gain_xp(m.xp)
	state.rep[m.side] += 4
	count("gigs", 1)
	count("gigs_" + m.side, 1)
	remember(m.who, "aide", 18)
	drop(g.id)
	if g.key == "dossier":
		for k: int in m.three:
			remember(k, "aide", 10)
		state.dossier = {"seed": g.seed, "part": g.part + 1} if g.part < 3 else {"seed": g.seed + 1, "part": 0}
		if g.part == 3:
			count("dossiers", 1)


# The contracts whose time has run out are lost, and it costs something. [[title, what it costs, words], ...]
func late() -> Array:
	var out := []
	for g: Dictionary in state.gigs.duplicate():
		if now() >= g.due:
			var m := Gigs.make(g)
			drop(g.id)
			out.append([m.title, m.cost, punish(m.cost, m)])
			if g.key == "dossier":  # it goes on without the players
				state.dossier = {"seed": g.seed + 1, "part": 0}
	return out


# What it costs not to keep one's word: the words for it. "brigade" and "death" are for the engine to play.
func punish(cost: String, m: Dictionary) -> String:
	match cost:
		"fine":
			var sum: int = mini(state.money, maxi(40, state.money / 7))
			state.money -= sum
			return "Amende : %d €." % sum
		"rep":
			state.rep[m.side] = maxi(0, state.rep[m.side] - 9)
			return "Ta réputation en prend un coup."
		"upset":
			remember(m.who, "perdu", -45)
			return "%s ne l'oubliera pas." % Citizens.one(m.who).name
		"car":
			for car: Dictionary in state.cars:
				if not car.get("seized", false):
					car.seized = true
					return "Une de tes voitures est à la fourrière (%d € pour la reprendre)." % FINE
			state.money = maxi(0, state.money - FINE)
			return "Amende : %d €." % FINE
		"shut":
			state.shut = state.day
			return "Le Frenni Fazx reste fermé aujourd'hui. Maud ne dit rien, et c'est pire."
		"brigade":
			return "Quelqu'un a donné ton nom à la Brigade."
		"death":
			return "Ils te cherchent. Et ils savent où tu habites."
	return ""


# --- what one becomes ---

# There is no last level: each one takes a little longer than the one before.
static func level_at(xp: int) -> int:
	return int(pow(xp / 40.0, 1.0 / 1.6))


static func xp_for(level: int) -> int:
	return int(ceilf(40.0 * pow(level, 1.6)))


func gain_xp(more: int) -> bool:  # true: a new level
	var before := level_at(state.xp)
	state.xp += more
	return level_at(state.xp) > before


# What is counted: since the beginning, and today for the challenges. The challenges and trophies it completes: [[title, money], ...].
func count(stat: String, more: int) -> Array:
	state.stats[stat] = int(state.stats.get(stat, 0)) + more
	state.today[stat] = int(state.today.get(stat, 0)) + more
	var out := []
	var three := Gigs.challenges(state.day, level_at(state.xp))
	for k in three.size():
		if three[k].stat == stat and not k in state.won and state.today[stat] >= three[k].need:
			state.won.append(k)
			earn(three[k].pay)
			state.xp += three[k].xp
			out.append(["Défi du jour : %s" % three[k].text, three[k].pay])
	for t: Array in Goods.TROPHIES:
		if t[2] == stat and not t[0] in state.trophies and state.stats[stat] >= t[3]:
			state.trophies.append(t[0])
			state.xp += 60
			out.append(["Trophée : %s" % t[1], 0])
	return out


# --- the inhabitants ---

func folk(k: int) -> Dictionary:
	return state.folks.get(str(k), {"mood": 0, "did": [], "turn": 0})


func remember(k: int, what: String, mood: int) -> void:
	if not state.folks.has(str(k)):
		state.folks[str(k)] = {"mood": 0, "did": [], "turn": 0}
	var f: Dictionary = state.folks[str(k)]
	f.mood = clampi(f.mood + mood, -100, 100)
	if what != "":
		f.did.erase(what)
		f.did.append(what)
		f.did = f.did.slice(-3)


func spoke(k: int) -> void:
	remember(k, "", 1)
	state.folks[str(k)].turn += 1


# --- money that works ---

func shop_price(id: String) -> int:
	var at: int = state.shops.get(id, 0)
	return Goods.SHOPS[id][2] if at == 0 else int(roundf(Goods.SHOPS[id][2] * 0.5 * pow(1.35, at) / 10.0)) * 10


func shop_gives(id: String, at := -1) -> int:
	var n: int = state.shops.get(id, 0) if at < 0 else at
	return 0 if n == 0 else int(roundf(Goods.SHOPS[id][3] * (0.6 + 0.4 * n)))


func buy_shop(id: String) -> bool:
	if not Goods.SHOPS.has(id) or not pay(shop_price(id)):
		return false
	state.shops[id] = int(state.shops.get(id, 0)) + 1
	return true


func buy_share(id: String, n: int) -> bool:  # n < 0: sold
	var price := Goods.share(id, state.day)
	var has: int = state.shares.get(id, 0)
	if n < 0 and has < -n or n > 0 and not pay(price * n):
		return false
	if n < 0:
		earn(price * -n)
	state.shares[id] = has + n
	return true


func buy_tool(id: String) -> bool:
	if id in state.tools or not Goods.TOOLS.has(id) or not pay(Goods.TOOLS[id][1]):
		return false
	state.tools.append(id)
	return true


func bag_size() -> int:
	return 10 if "sac" in state.tools else 6


# The fence keeps his share, a little less each time one gets better known.
func fence(thing: String) -> int:
	return int(Goods.LOOT[thing][1] * minf(0.95, 0.62 + 0.03 * rank("rue")))


func sell_stash() -> int:
	var sum := 0
	for thing: String in state.stash:
		sum += fence(thing)
	state.stash = []
	earn(sum)
	return sum


# What was taken goes into the hideout.
func empty_bag() -> int:
	var n: int = state.bag.size()
	state.stash.append_array(state.bag)
	state.bag = []
	return n


func put_in_bag(thing: String) -> bool:
	if not Goods.LOOT.has(thing) or state.bag.size() >= bag_size():
		return false
	state.bag.append(thing)
	return true


# sum < 0: taken out.
func bank(sum: int) -> bool:
	if sum > state.money or -sum > state.bank or sum == 0:
		return false
	state.money -= sum
	state.bank += sum
	return true


# A car at the pound: it comes back for a fine.
func free_car(index: int) -> bool:
	if index < 0 or index >= state.cars.size() or not state.cars[index].get("seized", false) or not pay(FINE):
		return false
	state.cars[index].seized = false
	return true


# The human skin, once Inès knows how to make it: on or off.
# A car nobody sells, once. Its number among theirs.
func give_car(kind: String) -> int:
	for k in state.cars.size():
		if state.cars[k].kind == kind:
			state.cars[k].seized = false
			return k
	state.cars.append({"kind": kind, "paint": "#c9ced6", "rims": 0, "neon": "", "engine": 0, "seized": false})
	return state.cars.size() - 1


func change_skin(who: String, human: bool) -> bool:
	if not who in Folk.GIRLS or not "epiderme" in state.done or (who in state.human) == human:
		return false
	if human:
		state.human.append(who)
	else:
		state.human.erase(who)
	return true


# A token or a gnome found in the town: false when someone already had it.
func found(what: String) -> bool:
	if what in state.seen:
		return false
	state.seen.append(what)
	return true


# Every morning: what the businesses gave, and the board of today. [money, words]
func morning() -> Array:
	state.bank += mini(400, int(state.bank * 0.02))
	var sum := 0
	for id: String in state.shops:
		sum += shop_gives(id)
	var words := ""
	if sum > 0:
		var luck: Array = Goods.LUCK[(state.day * 13 + 5) % Goods.LUCK.size()]
		sum = int(sum * luck[1])
		words = luck[0]
	earn(sum)
	state.today = {}
	state.won = []
	return [sum, words]


func arm_with(name: String, arm: String) -> void:
	var arms: Array = player(name).arms
	if not arm in arms:
		arms.append(arm)


# Where the characters are for the mission under way: the last word of each step up to this one.
func cast() -> Dictionary:
	var out := {}
	var m := mission()
	if m.is_empty():
		return out
	for k in state.step + 1:
		var c: Dictionary = m.steps[k].get("cast", {})
		for who: String in c:
			out[who] = c[who]
	for who: String in out.keys():
		if out[who] == "":
			out.erase(who)
	return out


# --- the newspaper ---

func deed(what: String) -> void:
	if not what in state.deeds:
		state.deeds.append(what)


# Tomorrow's paper, from today's deeds: {day, title, text, horoscope, ads}.
func print_paper() -> Dictionary:
	var what := "quiet"
	for d: String in NEWS_ORDER:
		if d in state.deeds:
			what = d
			break
	var day: int = state.day
	state.paper = {"day": day, "title": Folk.NEWS[what][0], "text": Folk.NEWS[what][1], "horoscope": Folk.HOROSCOPES[(day * 7 + 3) % Folk.HOROSCOPES.size()],
		"ads": [Folk.ADS[(day * 3) % Folk.ADS.size()], Folk.ADS[(day * 3 + 4) % Folk.ADS.size()]]}
	state.deeds = []
	return state.paper


# --- the garage ---

func buy_car(kind: String) -> bool:
	if not CARS.has(kind) or state.cars.size() >= 8 or not pay(CARS[kind]):
		return false
	state.cars.append({"kind": kind, "paint": "#c9ced6", "rims": 0, "neon": "", "engine": 0, "seized": false})
	return true


# what: "paint", "rims", "neon", "engine"; false when it cannot be paid.
func tune(index: int, what: String, value: Variant) -> bool:
	if index < 0 or index >= state.cars.size():
		return false
	var car: Dictionary = state.cars[index]
	match what:
		"paint":
			if not Color.html_is_valid(String(value)) or not pay(PAINT):
				return false
			car.paint = String(value)
		"rims":
			if not pay(RIMS):
				return false
			car.rims = int(value)
		"neon":
			if String(value) != "" and (not Color.html_is_valid(String(value)) or not pay(NEON)):
				return false
			car.neon = String(value)
		"engine":
			if car.engine >= ENGINES.size() or not pay(ENGINES[car.engine]):
				return false
			car.engine += 1
		_:
			return false
	return true
