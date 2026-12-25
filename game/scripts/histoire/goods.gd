extends RefCounted
# What money buys: businesses, shares, clothes, burglar's tools; and what can be taken, won or collected.

# id: [name, where, price of the first level, what it gives each morning at that level, words]
const SHOPS := {
	"glace": ["Le glacier de la plage", "ice", 300, 26, "Deux parfums : vanille, et « l'autre »."],
	"laverie": ["La laverie", "boutique1", 650, 48, "Une machine sur trois rend les chaussettes."],
	"kiosque": ["Le kiosque du parc", "kiosk", 900, 62, "Les nouvelles d'hier, au prix d'aujourd'hui."],
	"arcade": ["La salle d'arcade", "arcade", 1800, 110, "Les bornes trichent, mais avec le sourire."],
	"cafe": ["Le Café Rideau", "cafe", 2400, 140, "Nadia reste. C'est dans le contrat. C'est elle qui l'a écrit."],
	"garage": ["La moitié du garage", "garage", 3600, 200, "La moitié gauche. Celle avec la machine à café."],
	"journal": ["Le Petit Néon", "journal", 7000, 360, "Vous pourrez choisir l'horoscope."],
	"neon": ["Auto Néon", "auto", 9500, 470, "Les ballons sont inclus."],
	"frenni": ["Des parts du Frenni Fazx", "pizzeria", 14000, 660, "Maud garde la cuisine, les clés et le dernier mot."],
	"casino": ["Le casino", "casino", 30000, 1350, "La maison gagne toujours. Autant être la maison."],
}
# id: [name, base price, how wild it is]
const SHARES := {"neotronique": ["Néotronique", 120, 0.32], "boulon": ["Boulon & Fils", 42, 0.18], "sardine": ["Sardines du Port", 18, 0.45], "flamant": ["Flamant Rose Immobilier", 260, 0.22], "mime": ["Radio Mime (silence)", 7, 0.8]}
const LUCK := [["Une journée normale. On n'y croyait plus.", 1.0], ["Un car de touristes s'est trompé de ville.", 1.5], ["La Brigade a contrôlé le tiroir-caisse. Il a coopéré.", 0.8], ["Quelqu'un a laissé un énorme pourboire. Ou l'a oublié.", 1.25],
	["Fuite d'eau. L'eau va bien.", 0.7], ["Un critique a adoré. Il s'était trompé d'adresse.", 1.4], ["Rien à signaler, c'est signalé.", 1.0]]
# id: [name, price, words, which mini-game it makes easier]
const TOOLS := {"crochet": ["Un crochet de serrurier", 60, "Ouvre les portes sans les vexer."], "sac": ["Un très grand sac", 150, "Dix objets au lieu de six."], "chaussures": ["Des semelles de mime", 90, "On vous entend deux fois moins."],
	"verre": ["Un coupe-verre", 130, "Les vitrines n'ont plus de secret."], "brouilleur": ["Un brouilleur", 220, "Les caméras clignent des yeux cinq secondes, une fois par coup."], "stetho": ["Un stéthoscope", 180, "Les coffres parlent. Il suffit d'écouter."]}
# id: [name, worth, the model in the town's things]
const LOOT := {"montre": ["Une montre en or", 90, "montre"], "bague": ["Une bague", 120, "bague"], "collier": ["Un collier", 160, "collier"], "tablette": ["Une tablette", 60, "tablette"], "console": ["Une console de jeux", 70, "console"],
	"ordi": ["Un ordinateur", 95, "ordi"], "tele": ["Une télévision", 110, "tele"], "drone": ["Un drone", 80, "drone"], "vase": ["Un vase sûrement ancien", 75, "vase"], "tableau": ["Un tableau", 140, "tableau"], "peluche": ["Une peluche à l'œil inquiet", 25, "peluche"],
	"cartes": ["Des cartes cadeaux", 45, "cartes"], "liasse": ["Une liasse de billets", 100, "liasse"], "lingot": ["Un lingot", 260, "lingot"], "cadeau": ["Un cadeau saisi", 55, "cadeau"], "nain": ["Un nain de jardin", 30, "nain"], "poisson": ["Un poisson", 12, "poisson"]}
# id, name, stat, how many
const TROPHIES := [
	["premier", "Première promesse tenue", "gigs", 1], ["dix", "Quelqu'un de parole", "gigs", 10], ["cent", "On peut compter dessus", "gigs", 100], ["mille", "Légende locale", "gigs", 1000],
	["ville", "Citoyen modèle", "gigs_ville", 25], ["rue", "Ombre de la ville", "gigs_rue", 25], ["dossiers", "Classeur plein", "dossiers", 5], ["service", "Trois assiettes par bras", "served", 50], ["pourboire", "Garde la monnaie", "tips", 1000],
	["taxi", "Compteur affolé", "fares", 30], ["km", "Tour de l'île", "km", 25], ["kms", "Tour du monde", "km", 500], ["sauts", "Sans parachute", "jumps", 10], ["poissons", "La mer se vide", "fish", 40], ["photos", "Paparazzi", "photos", 25],
	["poches", "Doigts de fée", "stolen", 30], ["murs", "Rétrospective", "walls", 14], ["paniers", "Dans le cercle", "hoops", 50], ["danse", "Pied agile", "dances", 10], ["blagues", "Humoriste municipal", "jokes", 40], ["bavard", "Tout le monde me connaît", "talks", 200],
	["brigade", "Introuvable", "escaped", 15], ["fusibles", "Disjoncté", "stunned", 60], ["coups", "Perceur", "robbed", 10], ["banque", "Le grand coup", "banks", 1], ["casino", "Chance insolente", "wins", 50], ["marche", "Semelles neuves", "steps", 20000],
	["fetes", "Fête permanente", "confetti", 100], ["nains", "Garde des nains", "gnomes", 12], ["jetons", "Œil de lynx", "tokens", 20], ["cadeaux", "Généreux", "gifts", 20], ["jours", "Une vie ici", "days", 30], ["musique", "Tête d'affiche", "songs", 20],
	["feu", "Sang-froid", "fires", 30], ["colis", "Toujours à l'heure", "parcels", 100], ["morts", "Neuf vies", "falls", 9], ["roue", "La tête dans les étoiles", "rides", 5],
]
# What the shops on the boulevards sell: [name, price, what it is, value]
const HATS := {"toque": 25, "paille": 20, "casquette": 15, "bonnet": 15, "beret": 20, "noeud": 12, "foulard": 18, "couronne": 400, "haut": 90}
const CLOTHES := ["#e8506a", "#4f7fd9", "#4fae6a", "#e8b84a", "#8a5fc9", "#f0f0ee", "#2a2d38", "#ff7ab8", "#48c8c8", "#b8542a"]
const HAIRS := ["#2a201c", "#7a4a28", "#c9a25a", "#7a2f22", "#e8e4dc", "#d977a8", "#4f7fd9", "#4fae6a"]
const BULLETS := {"impulsion": 260, "peinture": 90, "confettis": 70}


# The price of a share on a day: the same for everyone, never settled.
static func share(id: String, day: int) -> int:
	var s: Array = SHARES[id]
	var h := float(id.hash() % 1000)
	var wave := sin(day * 0.9 + h) * 0.5 + sin(day * 0.31 + h * 2.0) * 0.8 + sin(day * 2.3 + h * 0.7) * 0.35
	return maxi(1, int(s[1] * exp(wave * float(s[2]))))


# What a place to burgle holds today.
static func loot(house: String, seed_of: int, count: int) -> Array:
	const WHAT := {"c1": ["tablette", "console", "tele", "montre", "peluche", "cartes", "vase", "ordi", "bague"], "c2": ["tableau", "vase", "montre", "collier", "ordi", "drone", "bague", "tele", "liasse", "nain"],
		"c3": ["bague", "collier", "montre", "bague", "collier", "montre", "lingot"], "c4": ["liasse", "liasse", "lingot", "lingot", "collier", "liasse"]}
	var r := RandomNumberGenerator.new()
	r.seed = seed_of * 31 + house.hash()
	var out := []
	for k in count:
		out.append(WHAT[house][r.randi() % WHAT[house].size()])
	return out
