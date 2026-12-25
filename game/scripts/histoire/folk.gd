extends RefCounted
# Who lives in Baie-Néon: what they are called, how their voice sounds, where they are at each hour, what
# they like, and what they talk about. Everyone here is an adult. Pure data, and a few readers.

const Citizens := preload("res://scripts/histoire/citizens.gd")

const GIRLS := ["bonfie", "chiku", "fexa", "frenni", "marie", "goldie", "type0"]
const HUMANS := ["nadia", "ines", "lea"]  # those one can go out with, besides the seven
const LEVELS := [["Inconnue", 0], ["Connaissance", 8], ["Amie", 25], ["Proche", 45], ["Amoureuse", 65], ["Fiancée", 85], ["Mariée", 95]]
const LOVE := 65  # from here on it takes a word of love, then a ring, then a wedding
const RING := 85

# day: [from this hour on, spot, what she does]; before the first one, the last one goes on. "" : not in town.
# The spots that begin with "u_" are in the Underground.
const WHO := {
	"chiku": {"name": "Chiku", "id": "chiku-habillee", "color": Color(1.0, 0.85, 0.3), "pitch": 1.45, "robot": true, "home": "flat_kitchen",
		"job": "cuisinière au Frenni Fazx", "likes": ["epices", "thermometre"], "hates": ["parfum"],
		"day": [[2, "beach_sit", "sit"], [5, "pizza_oven", "idle"], [9, "pizza_chiku", "talk"], [20, "u_bar", "wave"]]},
	"bonfie": {"name": "Bonfie", "id": "bonfie-habillee", "color": Color(0.72, 0.5, 1.0), "pitch": 0.95, "robot": true, "home": "flat_sofa",
		"job": "étudiante au conservatoire", "likes": ["vinyle", "mediator"], "hates": ["metronome"],
		"day": [[2, "park_lawn", "idle"], [6, "beach", "idle"], [10, "faculty_bench", "sit"], [19, "u_bass", "dance"]]},
	"fexa": {"name": "Fexa", "id": "fexa-habillee", "color": Color(1.0, 0.45, 0.4), "pitch": 1.15, "robot": true, "home": "flat_middle",
		"job": "coursière", "likes": ["pneu", "carte"], "hates": ["horloge"],
		"day": [[2, "station", "idle"], [7, "garage", "phone"], [11, "pizza_door", "idle"], [16, "garage", "talk"], [20, "u_dance", "dance"]]},
	"frenni": {"name": "Frenni", "id": "frenni-habillee", "color": Color(0.95, 0.65, 0.4), "pitch": 1.25, "robot": true, "home": "flat_table",
		"job": "étudiante en droit, chanteuse la nuit", "likes": ["code", "micro"], "hates": ["tampon"],
		"day": [[2, "statue", "talk"], [6, "stage_front", "idle"], [9, "faculty", "phone"], [18, "park_bench", "idle"], [21, "u_stage", "dance"]]},
	"marie": {"name": "Marie", "id": "marie-habillee", "color": Color(0.9, 0.92, 1.0), "pitch": 1.6, "robot": true, "home": "flat_pet",
		"job": "mime sur la jetée", "likes": ["pile", "ballon"], "hates": ["megaphone"],
		"day": [[2, "pier", "idle"], [10, "pier_mime", "idle"], [20, "u_curtain", "idle"]]},
	"goldie": {"name": "Goldie", "id": "goldie-habillee", "color": Color(1.0, 0.75, 0.2), "pitch": 0.8, "robot": true, "home": "flat_window",
		"job": "horoscopes et bourse de nuit", "likes": ["de", "journal"], "hates": ["calendrier"],
		"day": [[2, "pier_wheel", "idle"], [8, "kiosk", "phone"], [14, "casino", "idle"], [21, "u_table", "sit"]]},
	"type0": {"name": "Type 0", "id": "type0-habillee", "color": Color(0.55, 0.8, 1.0), "pitch": 1.0, "robot": true, "home": "flat_wardrobe",
		"job": "stagiaire en tout", "likes": ["album", "graine"], "hates": ["gomme"],
		"day": [[2, "dock", "idle"], [8, "garage_lift", "idle"], [13, "park_east", "idle"], [17, "pool", "idle"], [21, "u_coats", "idle"]]},
	"nadia": {"name": "Nadia", "id": "nadia", "color": Color(0.6, 0.9, 0.75), "pitch": 1.2, "home": "flat_table",
		"job": "patronne du café", "likes": ["epices", "vinyle"], "hates": ["megaphone"],
		"day": [[1, "", ""], [6, "cafe_nadia", "idle"], [20, "park_bench", "phone"], [23, "casino_stand", "idle"]]},
	"ines": {"name": "Inès", "id": "ines", "color": Color(1.0, 0.6, 0.25), "pitch": 1.1, "home": "flat_sofa",
		"job": "garagiste", "likes": ["pneu", "ballon"], "hates": ["parfum"],
		"day": [[1, "", ""], [7, "garage_ines", "idle"], [20, "arcade_date", "idle"]]},
	"lea": {"name": "Léa", "id": "lea", "color": Color(0.95, 0.8, 0.55), "pitch": 1.3, "home": "flat_window",
		"job": "journaliste au Petit Néon", "likes": ["journal", "carte"], "hates": ["gomme"],
		"day": [[1, "", ""], [8, "journal", "phone"], [19, "cafe_counter", "talk"], [22, "alley", "phone"]]},
	"maud": {"name": "Maud", "id": "maud", "color": Color(1.0, 0.5, 0.55), "pitch": 0.72, "job": "patronne du Frenni Fazx Burgers & Pizza",
		"day": [[2, "", ""], [9, "pizza_maud", "idle"], [21, "u_maud", "idle"]]},
	"vasseur": {"name": "Capitaine Vasseur", "id": "vasseur", "color": Color(0.7, 0.78, 0.9), "pitch": 0.55, "job": "chef de la Brigade Anti-Robots",
		"day": [[2, "", ""], [8, "brigade", "idle"], [20, "", ""]], "later": ["conge", [[2, "", ""], [8, "brigade", "idle"], [17, "peche_b", "idle"], [22, "", ""]]]},
	# Those who hunted in the basements: they needed something to do.
	"padoru": {"name": "Padoru", "id": "padoru", "color": Color(1.0, 0.5, 0.45), "pitch": 1.75, "robot": true, "job": "plieuse de serviettes, emballeuse en chef",
		"day": [[0, "", ""]], "later": ["noel", [[2, "", ""], [8, "pizza_padoru", "idle"], [22, "", ""]]]},
	"barista": {"name": "Endo", "id": "endo", "color": Color(0.75, 0.82, 0.85), "pitch": 0.5, "robot": true, "job": "barista chez Nadia", "hat": ["beret", "#6a3a24"],
		"day": [[0, "", ""]], "later": ["thermos", [[2, "", ""], [6, "cafe_barista", "idle"], [20, "", ""]]]},
	"livesey": {"name": "Docteur Livesey", "id": "dr_livesey", "color": Color(0.7, 1.0, 0.75), "pitch": 0.85, "job": "médecin, spécialité : le rire", "far": 1.7,
		"day": [[0, "", ""]], "later": ["conge", [[2, "", ""], [8, "clinique", "idle"], [20, "", ""]]]},
	"agent": {"name": "Agent de la Brigade", "id": "agent-h", "color": Color(0.6, 0.7, 1.0), "pitch": 0.75, "day": [[0, "", ""]]},
	"agente": {"name": "Agente de la Brigade", "id": "agent-f", "color": Color(0.6, 0.7, 1.0), "pitch": 1.05, "day": [[0, "", ""]]},
	"disjoncteur": {"name": "Disjoncteur", "id": "fusible-1", "color": Color(0.5, 1.0, 0.8), "pitch": 0.65, "day": [[0, "", ""]]},
	"fusible2": {"name": "Petite Prise", "id": "fusible-2", "color": Color(1.0, 0.6, 0.85), "pitch": 1.1, "day": [[0, "", ""]]},
	"fusible3": {"name": "Multiprise", "id": "fusible-3", "color": Color(1.0, 0.55, 0.45), "pitch": 0.6, "day": [[0, "", ""]]},
	"patron": {"name": "Le chef", "id": "patron", "color": Color(0.85, 0.85, 0.9), "pitch": 0.7, "day": [[0, "", ""]]},
	"collegue1": {"name": "Collègue", "id": "collegue-1", "color": Color(0.8, 0.85, 0.95), "pitch": 0.95, "day": [[0, "", ""]]},
	"collegue2": {"name": "Collègue", "id": "collegue-2", "color": Color(0.95, 0.85, 0.9), "pitch": 1.2, "day": [[0, "", ""]]},
	"prof": {"name": "Le professeur", "id": "passant-3", "color": Color(0.9, 0.85, 0.7), "pitch": 0.7, "day": [[0, "", ""]]},
	"critique": {"name": "La critique", "id": "passante-4", "color": Color(0.9, 0.7, 0.9), "pitch": 1.0, "day": [[0, "", ""]]},
	"examinateur": {"name": "L'examinateur", "id": "passant-5", "color": Color(0.85, 0.9, 0.7), "pitch": 0.85, "day": [[0, "", ""]]},
	"touriste": {"name": "Une touriste", "id": "passante-2", "color": Color(0.8, 0.95, 0.9), "pitch": 1.35, "day": [[0, "", ""]]},
	"voisin": {"name": "Un voisin", "id": "passant-1", "color": Color(0.85, 0.9, 0.95), "pitch": 0.8, "day": [[0, "", ""]]},
	"standard": {"name": "Le Standard", "color": Color(1.0, 0.8, 0.42), "pitch": 1.2, "day": [[0, "", ""]]},  # on the phone of the arcade (nuit/tale.gd)
	"boulon": {"name": "Boulon", "color": Color(0.7, 1.0, 0.9), "pitch": 2.0, "day": [[0, "", ""]]},
	"voix": {"name": "", "color": Color(0.9, 0.9, 0.95), "pitch": 0.9, "day": [[0, "", ""]]},
}

# What can be given, and what it costs in the shop of the casino or at the kiosk.
const GIFTS := {
	"epices": ["Coffret d'épices", 25], "thermometre": ["Thermomètre de luxe", 40], "parfum": ["Parfum « Prise murale »", 35],
	"vinyle": ["Vinyle de collection", 30], "mediator": ["Médiator signé", 45], "metronome": ["Métronome", 20],
	"pneu": ["Porte-clés pneu", 15], "carte": ["Carte de l'île", 12], "horloge": ["Horloge parlante", 30],
	"code": ["Code civil relié", 50], "micro": ["Micro doré", 60], "tampon": ["Tampon encreur", 10],
	"pile": ["Pile longue durée", 18], "ballon": ["Ballon rouge", 8], "megaphone": ["Mégaphone", 28],
	"de": ["Dé à 7 faces", 33], "journal": ["Abonnement au Petit Néon", 22], "calendrier": ["Calendrier des pompiers", 14],
	"album": ["Album photo vide", 26], "graine": ["Graines de tournesol", 9], "gomme": ["Gomme géante", 7],
	"fleurs": ["Bouquet de fleurs", 20], "chocolats": ["Chocolats", 18],
}

# Her talks, one a day: [from this level on, what she says, [[answer, points, what she replies], ...]]
const TALKS := {
	"chiku": [
		[0, "J'ai goûté ta recette. 74 degrés. Délicieux.", [["Je n'ai rien cuisiné.", 6, "Alors qu'est-ce que j'ai mangé ?"], ["Et le goût ?", 4, "Le quoi ?"], ["Trop cuit, non ?", 2, "Trop cuit, c'est à partir de 74,1."]]],
		[0, "Un client dit que ma pizza a du caractère. J'ai compté : 412, espaces compris. C'est écrit sur le carton.", [["C'était un compliment.", 5, "Ah. Je vais en imprimer davantage, alors."], ["Tu lis les cartons ?", 3, "C'est la seule littérature de la cuisine."], ["Il se plaignait, je crois.", -2, "Il a mangé le carton. On ne se plaint pas la bouche pleine."]]],
		[1, "On m'a demandé la recette de ma grand-mère. J'ai donné le manuel du lave-vaisselle.", [["C'est la même marque ?", 6, "Même usine, même caractère. Elle fait aussi trois programmes."], ["Il a cuisiné quoi ?", 4, "Des assiettes. Très propres."], ["Tu aurais pu inventer.", 1, "Je n'ai pas l'option."]]],
		[2, "Un jour j'aurai un camion. Un vrai. Avec un four dedans et une fenêtre sur le monde.", [["Je conduirai.", 8, "Tu ferais ça ? Je mettrai ton nom sur la cloche."], ["Et tu vendrais quoi ?", 4, "Du 74 degrés. À emporter."], ["Ça consomme beaucoup.", -1, "Moi aussi, et personne ne me le dit."]]],
		[3, "Quand tu entres en cuisine, ma température monte de 0,4. Le technicien dit que c'est le ventilateur.", [["Moi aussi, j'ai 0,4 de plus.", 10, "Alors c'est contagieux. Je note."], ["C'est l'été.", 2, "On est en intérieur."], ["Change le ventilateur.", 0, "Je l'ai changé trois fois. C'est bien toi."]]],
		[4, "J'ai demandé à quoi ressemble le goût du sucre. On m'a dit : « comme quand on rentre chez soi ». Maintenant je sais.", [["Et c'est comment ?", 8, "Ça a ta voix."], ["Alors on rentre ?", 10, "On rentre. J'ai laissé le four allumé pour toi."], ["Le sucre, c'est mauvais.", -2, "Alors je suis très malade."]]],
	],
	"bonfie": [
		[0, "Mon prof dit que je joue comme une machine. Je ne sais pas s'il sait.", [["Il sait ?", 4, "Il m'a demandé où j'avais été « formée ». J'ai dit : à la chaîne."], ["C'est un compliment.", 5, "C'est ce que j'ai répondu. Il a rayé mon nom, puis il l'a réécrit."], ["Joue plus mal.", 2, "J'ai cherché le réglage. Il n'y en a pas."]]],
		[0, "Depuis « bonjour », tu as cligné des yeux quatorze fois. C'est un joli tempo.", [["Tu comptes tout ?", 4, "Oui. Mais toi, je recompte."], ["Et toi, zéro.", 5, "On m'a dit de cligner toutes les six secondes. J'oublie. Voilà. Et voilà."], ["Arrête de me fixer.", -2, "Je ne fixe pas. Je vise mal."]]],
		[1, "Au cinéma, on me demande d'enlever mes oreilles. Je dis que c'est une coiffure.", [["Et ça marche ?", 4, "On me demande l'adresse du coiffeur."], ["Assieds-toi au fond.", 3, "Je suis au fond. L'écran est petit, vu de la rue."], ["Baisse-les un peu.", 6, "Elles se baissent quand je suis triste. Le film était drôle. Dommage."]]],
		[2, "J'ai écrit une chanson. Elle dure trois minutes zéro zéro. Le silence à la fin est de moi.", [["Je veux l'entendre.", 8, "Le silence d'abord. C'est la meilleure partie."], ["Et le début ?", 4, "Le début est de Bach. Il ne s'en sert plus."], ["C'est court.", 1, "Pour toi. Moi j'y ai mis deux millions d'opérations."]]],
		[3, "Hier, j'ai fait une fausse note. Exprès. Je pensais à toi.", [["C'était laquelle ?", 8, "Un la. À 441. Tu te rends compte ? 441."], ["C'est la plus belle.", 10, "Je l'ai gardée. Je la rejouerai quand tu seras au premier rang."], ["Le public a remarqué ?", 2, "Une dame a pleuré. C'était peut-être la climatisation."]]],
		[4, "On m'a accordée une fois, à l'usine. Depuis que tu es là, je me réaccorde toute seule.", [["Sur quelle note ?", 10, "Sur ton pas dans l'escalier."], ["Moi, je chante faux.", 7, "Alors on sera faux ensemble. C'est une harmonie."], ["C'est grave ?", 2, "Non. C'est une basse : c'est toujours grave."]]],
	],
	"fexa": [
		[0, "Livré en quatre minutes ! Bon, c'était la pizza du voisin. Mais quatre minutes !", [["Et la bonne adresse ?", 3, "Une adresse à la fois."], ["Record battu !", 6, "Tu es la première personne à regarder le bon chiffre !"], ["Le voisin était content ?", 5, "Il dormait. Maintenant il a une pizza."]]],
		[0, "Onze examens ratés. L'examinateur m'appelle par mon prénom. Sa femme aussi.", [["Qu'est-ce que tu rates ?", 4, "Les poteaux. Justement, je ne les rate pas."], ["Le douzième sera le bon.", 6, "C'est ce qu'il a dit. En se signant."], ["Prends le bus.", -3, "J'ai doublé le bus. C'était le dixième examen."]]],
		[1, "Un feu orange, c'est un feu vert qui manque de confiance en lui.", [["Et le rouge ?", 5, "Un feu vert timide."], ["Tu l'encourages ?", 6, "Je passe devant lui en klaxonnant. Il se sent soutenu."], ["C'est interdit.", -1, "On m'a déjà dit ça. Onze fois."]]],
		[2, "Je cours tout le temps parce que, si je m'arrête, j'entends mon moteur. Il fait un bruit triste.", [["Fais-moi écouter.", 8, "... Tiens. Là, il ne le fait plus."], ["On ira voir Inès.", 5, "Elle dit que la pièce s'appelle « repos ». Elle ne la fait pas."], ["Mets de la musique.", 4, "Bonne idée. Monte le son. Plus fort. Voilà."]]],
		[3, "J'ai fait trois fois le tour de l'île pour te croiser par hasard.", [["Et tu m'as vu quand ?", 6, "Au premier tour. Les deux autres, c'était pour le style."], ["Au quatrième, prends-moi.", 10, "Ceinture ! Enfin, si on en trouve une."], ["Ça fait combien de litres ?", 1, "Je préfère compter en battements. J'en ai pas non plus."]]],
		[4, "Un jour, je m'arrêterai pour de vrai. Il faudra juste que ce soit devant chez toi.", [["Il y a une place.", 10, "Je la prends. Même en double file."], ["Chez nous, tu veux dire.", 10, "... Attends. Redis-le. Je démarre mieux avec ça."], ["Tu sais freiner ?", 3, "Pour toi, j'apprendrai."]]],
	],
	"frenni": [
		[0, "On m'a demandé de prouver que je ne suis pas un robot. J'ai coché tous les feux tricolores. Refusé.", [["Il manquait un passage piéton.", 5, "Il manque toujours un passage piéton. J'ai déposé un recours."], ["Et c'est vrai ?", 1, "Mon avocate me conseille de ne pas répondre. C'est moi."], ["Moi aussi, je rate.", 6, "Intéressant. Tu veux qu'on ouvre un dossier commun ?"]]],
		[0, "Le jour, je lis la loi. La nuit, je la chante. Personne n'écoute la première version.", [["Chante-moi l'article 1.", 6, "« Tous les hommes naissent »... tu vois ? Ça commence mal pour moi."], ["La nuit rapporte plus ?", 3, "En applaudissements, oui. En jurisprudence, non."], ["Il faut choisir.", -1, "Objection."]]],
		[1, "Au micro, personne ne me demande mes papiers.", [["Tu en as ?", 4, "Une notice de 80 pages. En douze langues."], ["C'est pour ça que tu chantes.", 7, "C'est noté au procès-verbal : « le témoin comprend vite »."], ["Tu devrais les demander, toi.", 3, "J'y pense. Tu as les tiens ?"]]],
		[2, "Article 12 : est une personne qui a un domicile, une activité et trois témoins. Il ne me manque que les témoins.", [["J'en suis un.", 9, "... Je consigne. Avec la date et l'heure. Et ton sourire."], ["Le domicile, ça s'arrange.", 7, "Est-ce une proposition ou une hypothèse ?"], ["C'est un vieil article.", 2, "De 1911. Il visait un perroquet. Il a gagné."]]],
		[3, "J'ai plaidé toute la nuit contre moi-même. J'ai perdu : je tiens à toi.", [["Tu fais appel ?", 7, "Non. J'accepte la peine."], ["Moi, je plaide coupable.", 10, "Alors l'affaire est entendue."], ["Qui était le juge ?", 3, "Le réfrigérateur. Il est froid, mais juste."]]],
		[4, "J'ai rédigé un contrat. Il n'y a qu'une clause : « pour toujours ». Je n'arrive pas à la raccourcir.", [["Je signe où ?", 10, "Là. Et là. Et là aussi, mais ça, c'est pour le plaisir."], ["Il y a un délai ?", 5, "Sept jours de rétractation. Je compte sur ta distraction."], ["Lis-moi les petites lignes.", 8, "« Et même après. » C'est tout."]]],
	],
	"marie": [
		[0, "(Elle mime un mur. Un pigeon se cogne dedans.)", [["(Mimer une porte.)", 7, "(Elle entre. Elle s'essuie les pieds.)"], ["C'est du béton ?", 4, "(Elle fait signe que non : du placo.)"], ["Et sinon, tu parles ?", 1, "Oui. Mais ça coûte 12 % de batterie."]]],
		[0, "Les gens me jettent des pièces pour que je ne bouge pas. Avant, on me criait dessus pour la même raison.", [["C'est mieux payé.", 5, "Et il y a la mer."], ["Tu préfères ici ?", 5, "Ici, quand je bouge, on applaudit."], ["Combien de pièces ?", 2, "Assez pour une pile. Donc : trois phrases."]]],
		[1, "J'ai fait la statue devant la mairie. On m'a inaugurée.", [["Il y a eu un discours ?", 5, "Quarante minutes. J'ai failli cligner."], ["Tu as une plaque ?", 6, "« À nos disparus ». J'ai trouvé ça un peu tôt."], ["Tu es restée longtemps ?", 3, "Jusqu'aux petits fours."]]],
		[2, "Je parle peu. Chaque phrase me coûte. Celle-ci, je te l'offre.", [["(Se taire avec elle.)", 9, "(Un long silence. Elle sourit : tu viens de lui en offrir une aussi.)"], ["Je te recharge ?", 6, "Tu le fais déjà. Sans câble."], ["Écris-les.", 3, "(Elle mime un stylo. Il n'a plus d'encre.)"]]],
		[3, "Avec les autres, je mime. Avec toi, je cherche mes mots. C'est nouveau. Je n'en ai pas beaucoup.", [["Prends les miens.", 10, "« Moi aussi. » Voilà. Je prends ceux-là."], ["Prends ton temps.", 8, "J'en ai mis de côté."], ["Mime-le.", 6, "(Elle pose la main sur ta joue, à deux centimètres. L'air est tiède.)"]]],
		[4, "Un jour ma pile s'arrêtera pour de bon. Je voudrais que ce soit au milieu d'un geste vers toi.", [["Je la changerai avant.", 10, "(Elle hoche la tête. Tu entends son moteur ronronner.)"], ["Fais-le maintenant, ce geste.", 9, "(Elle ouvre les bras. Il n'y a pas de vitre.)"], ["Ne dis pas ça.", 4, "Je l'ai dit. 12 %. Ça les valait."]]],
	],
	"goldie": [
		[0, "Tu vas me demander comment je vais.", [["Il paraît que les mouettes votent.", 7, "Tiens. Celle-là, je l'avais à 2 %."], ["Comment tu vas ?", 4, "Gagné. Bien, merci."], ["(Partir en courant.)", 5, "Il va revenir. Trois, deux, un."]]],
		[0, "Mon horoscope a 100 % de réussite. Ce n'est pas de l'astrologie. C'est de l'observation et un peu de rancune.", [["De la rancune ?", 5, "Le Scorpion du troisième a rayé ma voiture. Il aura une semaine difficile."], ["Et moi, demain ?", 4, "Tu marcheras dans quelque chose. Je ne dirai pas quoi : ça gâcherait."], ["Je n'y crois pas.", 3, "Les gens comme toi n'y croient jamais. C'est écrit dans ton signe."]]],
		[1, "J'ai acheté des parapluies à trois heures du matin. Il pleuvra jeudi, sur un seul quartier. J'ai aussi acheté le quartier.", [["Tu es riche ?", 4, "Sur l'écran, oui. Dans la vraie vie j'ai quarante parapluies."], ["Je t'en prends un.", 6, "Celui-là est à toi depuis lundi."], ["C'est du délit d'initié.", 2, "L'initiée, c'est la météo. Je n'ai fait que l'écouter."]]],
		[2, "Je connais la fin de tous les films. Raconte-moi ta journée : ça, je ne l'ai pas.", [["Je me suis réveillé avant le réveil.", 8, "Non ! Et après ? Ne me dis pas. Si, dis-moi."], ["Rien de spécial.", 5, "C'est ce que disent les gens juste avant quelque chose."], ["Devine.", 3, "Pizza, embouteillage, moi. Dans cet ordre. J'aurais préféré l'inverse."]]],
		[3, "Il y avait 0,3 % de chances que tu reviennes me voir. J'ai tout misé dessus.", [["Et tu as gagné combien ?", 6, "Une conversation. Je ne revends pas."], ["Mauvais calcul : c'était 100 %.", 10, "... Il faut que je refasse tous mes tableaux. Reste là."], ["Tu devrais diversifier.", 1, "J'ai aussi quarante parapluies."]]],
		[4, "Je peux te dire comment ça finit, toi et moi.", [["Non. Je veux la surprise.", 10, "Moi aussi. Alors j'ai effacé le fichier."], ["Bien ?", 8, "Avec des parapluies. Et du soleil quand même."], ["Mal ?", 5, "À 0,3 %. Tu sais ce que je fais des 0,3 %."]]],
	],
	"type0": [
		[0, "Bonjour. Je suis Type 0. J'ai zéro souvenir. C'est peut-être lié.", [["On va t'en faire.", 7, "Premier souvenir enregistré. Il est gentil."], ["Tu as mangé quoi hier ?", 4, "Une rondelle. Elle était dans un bol. J'ai cru bien faire."], ["Ça doit être reposant.", 3, "Je ne sais pas. Je n'ai pas de comparaison."]]],
		[0, "Hier j'étais plombière. Aujourd'hui, fleuriste. J'ai arrosé un robinet.", [["Il a poussé ?", 7, "De quatre millimètres. Je suis fière."], ["Et demain ?", 4, "Notaire. J'ai déjà le stylo."], ["Ce n'est pas comme ça...", 1, "C'est noté. Je recommencerai mieux. Ou autrement."]]],
		[1, "Qu'est-ce qu'un souvenir ? Inès dit que c'est comme une vis qui manque, mais à l'envers.", [["C'est ce qui reste.", 7, "Alors toi, tu es un souvenir ? Tu es toujours là."], ["C'est une photo floue.", 5, "J'ai une meilleure résolution. Tu veux que je me souvienne à ta place ?"], ["C'est encombrant.", 2, "J'ai de la place. J'ai surtout de la place."]]],
		[2, "J'ai enregistré ton rire. Quatre secondes. Je l'écoute quand je me recharge.", [["Je t'en fais un plus long.", 9, "Onze secondes ! Je supprime mes mises à jour, il faut de la place."], ["C'est un peu bizarre.", 3, "Je peux le rendre. Mais il est très bien ici."], ["Fais écouter ?", 6, "Non. Il est à moi. ... D'accord. Une fois."]]],
		[3, "On m'a dit qu'une personne, c'est quelqu'un à qui il arrive des choses. Il m'arrive toi.", [["Il m'arrive toi aussi.", 10, "Alors nous sommes deux personnes. Le compte est bon."], ["C'est joli.", 6, "C'est mesuré."], ["Et des ennuis.", 3, "Ils sont fournis avec toi. J'ai lu la notice."]]],
		[4, "J'ai fait de la place. Douze téraoctets. C'est pour nous.", [["On commence par quoi ?", 10, "Par maintenant. Ça y est, c'est commencé."], ["Il faudra une sauvegarde.", 6, "J'en ai fait trois. Une chez Inès, une chez Maud, une dans ta poche."], ["C'est trop !", 5, "J'ai compté ton rire. Onze secondes. Il en rentre beaucoup."]]],
	],
	"nadia": [
		[0, "Un café ? Et pour ta copine de deux mètres quatre-vingts, un litre d'huile, comme d'habitude ?", [["Elle est... grecque.", 6, "Bien sûr. De la Grèce de l'usine d'à côté."], ["Quelle copine ?", 3, "Celle qui a salué mon percolateur en l'appelant « tonton »."], ["Chut !", 5, "Moi, je ne dis rien. Je sers."]]],
		[0, "J'ai compris le premier jour. Elle a payé son croissant en disant « transaction acceptée ».", [["Et tu n'as rien dit ?", 6, "Elle laisse des pourboires. Les gens, eux, laissent des miettes."], ["C'est une façon de parler.", 3, "Elle a aussi imprimé le ticket. Avec le doigt."], ["Ne le répète pas.", 4, "Je suis patronne de café. Je sais tout, je ne sais rien, et c'est deux euros."]]],
		[1, "Les gens croient que je les écoute. J'écoute les tasses. Une tasse posée trop vite, c'est un chagrin.", [["Et la mienne ?", 6, "La tienne, tu l'oublies. C'est quelqu'un qui pense à quelqu'un."], ["Tu devrais écrire.", 5, "J'écris. Sur l'ardoise. « Plat du jour »."], ["Et les cuillères ?", 3, "Les cuillères mentent."]]],
		[2, "Tu passes toujours à l'heure où je pourrais m'asseoir cinq minutes. Tu l'as fait exprès ?", [["Oui.", 8, "... Bon. Alors je m'assieds dix minutes."], ["C'est le hasard.", 3, "Il prend toujours un allongé, le hasard ?"], ["Je peux repasser.", 1, "Reste. J'ai déjà posé le torchon."]]],
		[3, "J'ai refusé trois fois de vendre ce café. La dernière, c'est parce que tu n'aurais plus su où venir.", [["Je t'aurais suivie.", 10, "Avec ta tasse ?"], ["C'était cher ?", 2, "Assez pour ne plus jamais voir un percolateur. Quelle horreur."], ["Tu as bien fait.", 7, "Je sais. Mais dis-le encore."]]],
		[4, "Je connais les secrets de toute la ville. Il m'en manquait un à moi. Voilà, c'est toi.", [["Je sais me taire.", 8, "Pas trop, quand même."], ["Dis-le à tout le monde.", 10, "Au micro ? Frenni me doit un service."], ["Et si on se fait prendre ?", 6, "On dira qu'on parlait de tasses."]]],
	],
	"ines": [
		[0, "Toutes les voitures me parlent. La tienne supplie.", [["Elle dit quoi ?", 5, "« Pas les trottoirs. »"], ["C'est le toit qui manque.", 6, "Il ne manque pas. Il est tombé. C'est un choix qu'il a fait."], ["Elle est très bien.", 2, "C'est ce qu'on dit aux enterrements."]]],
		[0, "Une cliente est venue pour un bruit dans le genou. J'ai dit : ici on fait les voitures. Elle a dit : « et alors ? ».", [["Tu l'as réparée ?", 6, "Un joint à deux euros. Elle a couru jusqu'au phare et retour."], ["Il n'y a pas de phare.", 5, "C'est ce qui m'inquiète."], ["Elle était rousse ?", 4, "Rousse et garée sur mon comptoir."]]],
		[1, "Mon père disait : une vis de trop, c'est un problème. Une vis de moins, c'est un mystère.", [["Et chez toi ?", 5, "Un tiroir de mystères. Il ferme mal."], ["Il était garagiste ?", 4, "Dentiste."], ["Et zéro vis ?", 6, "C'est de la colle. On n'en parle pas à table."]]],
		[2, "Type 0 m'a demandé si je pouvais lui visser un souvenir. J'ai pleuré dans le cambouis. Ça ne se voit pas.", [["Un peu, là.", 8, "Touche pas. ... Bon. Touche."], ["Tu as fait quoi ?", 5, "Je lui ai donné la photo de ma première bagnole. Elle l'appelle « maman »."], ["Tu es trop gentille.", 3, "Dis ça à la fourrière."]]],
		[3, "J'ai réparé ta voiture trois fois cette semaine. Elle n'avait rien.", [["Je sais. C'est moi qui l'ai cassée.", 10, "... Tu es le pire client du monde. Reviens demain."], ["Tu me rembourses ?", 1, "En courbatures, si tu veux."], ["Alors pourquoi ?", 8, "Parce que tu attends toujours sur le même pneu."]]],
		[4, "D'habitude je dis « ça tiendra jusqu'à l'hiver ». Nous deux, je n'ai pas mis de date.", [["Garantie à vie ?", 10, "Pièces et main-d'œuvre."], ["Et l'hiver ?", 6, "On mettra des chaînes."], ["Révision tous les ans ?", 8, "Tous les soirs. Je suis consciencieuse."]]],
	],
	"lea": [
		[0, "En off ? Rien n'est off. C'est écrit sur ma carte. Au dos.", [["Je ne dis rien, alors.", 4, "« Source silencieuse, mais bien coiffée. » Merci."], ["Montre la carte.", 5, "C'est une carte de fidélité. Presque dix sandwichs."], ["Tu enquêtes sur quoi ?", 5, "Sur une ville où personne n'a remarqué qu'une lapine de deux mètres prend le bus."]]],
		[0, "Mon rédacteur en chef veut du chien écrasé. Il n'y a pas de chien écrasé. J'ai proposé un pigeon vexé.", [["Contre une mime ?", 7, "Comment tu sais ça ? ... Tu sais des choses, toi."], ["Il l'a pris ?", 4, "En une. Avec photo du pigeon."], ["Écris sur le port.", 5, "Le port ? Pourquoi le port ? Non, ne réponds pas. Si."]]],
		[1, "L'horoscope arrive tout seul à 3 h 33. Pas de signature. Il a prévu ma rupture, mon loyer et mon sandwich.", [["Et il a raison ?", 5, "Le sandwich, au cornichon près."], ["C'est peut-être quelqu'un.", 6, "Quelqu'un qui ne dort pas et qui sait compter. Je ne connais que des gens fatigués."], ["Arrête de le lire.", 2, "Il l'avait prévu, ça aussi."]]],
		[2, "J'ai un papier prêt. « Elles sont parmi nous. » Je ne l'ai pas publié. Je ne sais pas à qui je fais peur, avec ce titre.", [["Garde-le encore.", 7, "Encore un peu. Parce que c'est toi."], ["Change le titre.", 9, "« Elles sont nos voisines. » ... Oui. C'est déjà un autre journal."], ["Publie.", -3, "Et demain matin, qui vient frapper chez elles ? Non."]]],
		[3, "Je pose des questions toute la journée. Le soir, je n'en ai plus qu'une et je ne la pose pas.", [["Pose-la.", 10, "Tu restes ? ... Voilà. C'était court. J'ai l'habitude des accroches."], ["La réponse est oui.", 10, "Sans relire ? C'est très mauvais journalisme."], ["C'est en rapport avec moi ?", 6, "Sans commentaire. Ça veut dire oui."]]],
		[4, "J'ai écrit notre histoire. Quatre mille signes. Il manque la chute.", [["Pas de chute.", 10, "Une suite, alors. À paraître tous les jours."], ["Titre ?", 7, "« Rien à signaler ». C'est la plus belle phrase du métier."], ["Je veux relire.", 5, "Jamais avant publication. Même toi. Surtout toi."]]],
	],
}

# What she says in passing, when one has already talked today.
const AGAIN := {
	"chiku": ["Attention, l'assiette est chaude. Moi aussi, mais c'est normal.", "J'ai une commande : une calzone sans pizza.", "Four : content. Moi : content aussi."],
	"bonfie": ["Je révise. Silence, puis pas silence.", "Tes lacets font la-si-do.", "On se revoit dans 1 435 minutes ?"],
	"fexa": ["Pas le temps ! Si, un peu. Non !", "J'ai garé le vent en bas.", "Dis « top ». Allez, dis-le."],
	"frenni": ["Notre entretien d'aujourd'hui est clos. J'en ai gardé copie.", "Je répète. Le droit pénal en si bémol.", "Rien ne t'oblige à partir. Article 3."],
	"marie": ["(Elle te salue de derrière une vitre qui n'existe pas.)", "(Elle remonte une fermeture éclair sur ses lèvres.)", "(Elle tire une corde. Au bout, il y a toi.)"],
	"goldie": ["Tu reviendras demain. Vers 14 h. Avec une tache.", "Baisse la tête. ... Rien. Mais tu l'as fait.", "J'ai fini ta phrase, tu peux y aller."],
	"type0": ["Tu es toujours là. C'est mon passage préféré.", "J'apprends à siffler. Pour l'instant, je souffle.", "Rappel : tu existes. C'est tout."],
	"nadia": ["Le café du matin est à toi. Celui du soir est à moi.", "Assieds-toi, ça ne coûte rien. Le café, si.", "Ta copine a encore dit merci au sucrier."],
	"ines": ["Je t'écoute, j'ai juste la tête dans un moteur.", "Passe-moi la clé de douze. Non, l'autre douze.", "Si ça fume, c'est moi. Si ça chante, c'est Fexa."],
	"lea": ["J'ai une info. Je ne peux rien dire. C'est horrible.", "Une citation, vite, n'importe quoi.", "Tu n'as rien vu ? Moi non plus. On compare ?"],
}

# At a gift she likes, one she takes, one she would rather not have had.
const THANKS := {
	"chiku": ["Oh ! Ça va sur l'étagère du haut. Celle des choses à 37 degrés.", "Merci. Ça se cuit ?", "Je vais le ranger au congélateur. Loin."],
	"bonfie": ["C'est... accordé sur moi.", "Merci. Je le mettrai entre deux silences.", "Merci. Ça fait tic. Il fallait que ça fasse tic."],
	"fexa": ["À moi ? À MOI ! Je fais un tour et je reviens !", "Cool ! Ça roule ?", "Euh. Merci. Ça a l'air... lent."],
	"frenni": ["La cour est bouleversée.", "Je l'accepte, sous réserve d'inventaire.", "Pièce à conviction numéro un."],
	"marie": ["(Elle le serre. Elle ne mime pas.)", "(Elle l'ouvre trois fois, pour le plaisir.)", "(Elle mime une poubelle. Puis elle s'excuse.)"],
	"goldie": ["Je le savais. J'ai quand même le cœur qui bourdonne.", "Prévu à 61 %. Emballage à 12 %. Bravo pour l'emballage.", "Je savais aussi pour ça. J'ai eu une semaine pour m'y préparer."],
	"type0": ["Je l'enregistre. Je l'enregistre deux fois.", "Merci. Dans quel métier ça sert ?", "J'ai supprimé quelque chose. Je ne sais plus quoi."],
	"nadia": ["Pose ça sur le comptoir. Non : donne. C'est pour moi, pas pour le comptoir.", "C'est gentil. Allez, le café est offert.", "Tu gardes le ticket ?"],
	"ines": ["Je vais le visser au mur. Bien. Avec quatre vis.", "Merci. Fais pas attention aux traces, c'est moi.", "Ça se démonte, au moins ?"],
	"lea": ["Sans commentaire. C'est... sans commentaire.", "Merci. Je ne citerai pas ma source.", "Je le garde. Ça peut resservir, contre toi."],
}

# Going out: where, at what hours, what is said there. %s: her name.
# She is asked to come along; to stay; she is told the word; one leaves her. What she says after an outing.
const COMES := {
	"chiku": "J'éteins le four. ... J'ai vérifié. J'arrive.", "bonfie": "J'arrive en quatre temps.", "fexa": "Je suis déjà là ! Où ça ? LÀ !", "frenni": "Je t'accompagne. À titre gracieux.",
	"marie": "(Elle enfile un manteau imaginaire et te suit.)", "goldie": "J'avais déjà pris mon sac.", "type0": "Promenade. J'aime bien ce mot.",
	"nadia": "Dix minutes. J'ai mis « je reviens » sur la porte.", "ines": "Ça me sortira le nez du moteur.", "lea": "Si c'est pour l'article, oui. Si ce n'est pas pour l'article, oui aussi.",
}
const STAYS := {
	"chiku": "Je retourne à mes 74 degrés.", "bonfie": "Silence. Soupir. À bientôt.", "fexa": "Je rentre en courant ! Évidemment !", "frenni": "La séance est levée. Provisoirement.",
	"marie": "(Elle agite un mouchoir qui n'existe pas.)", "goldie": "Je sais quand on se revoit. Je ne dis rien.", "type0": "Je reste ici. « Ici » : noté.",
	"nadia": "File. J'ai des tasses à gronder.", "ines": "Ramène la voiture entière.", "lea": "Je note : « départ sans explication ».",
}
const WORD := {
	"chiku": "Attends. Ma température monte. ... 37. Elle reste à 37. Moi aussi.", "bonfie": "Je t'avais entendu le dire trois fois, dans ta respiration. Moi aussi. Sur le temps.",
	"fexa": "MOI AUSSI ! Je l'ai dit en premier ! Non ? Presque !", "frenni": "J'accepte. Sans réserve, sans annexe, sans témoin. Moi aussi.", "marie": "(Elle attrape les mots dans l'air. Elle les met contre son cœur.) Moi aussi.",
	"goldie": "Je le savais depuis mardi. J'ai attendu quand même. Moi aussi.", "type0": "Définition trouvée. C'est donc ça. Moi aussi.",
	"nadia": "Tu en as mis, du temps. Le café est froid. Moi aussi, je t'aime.", "ines": "... Passe-moi un chiffon. J'ai une poussière. Dans les deux yeux. Moi aussi.", "lea": "C'est la meilleure phrase de l'année, et je ne peux pas la publier. Moi aussi.",
}
const PARTS := {
	"chiku": "D'accord. Je baisse le feu. Je ne l'éteins pas tout à fait.", "bonfie": "C'est un accord mineur. On ne le joue qu'une fois.", "fexa": "Oh. ... Je vais courir un peu.", "frenni": "Je ne fais pas appel. Mais je garde le dossier.",
	"marie": "(Elle rend une bague, un cœur, un ballon. Rien de tout ça n'existe. C'est pire.)", "goldie": "Je l'avais vu. J'espérais avoir mal lu.", "type0": "Je ne supprime pas. Je range.",
	"nadia": "Le café restera ouvert pour toi. Au prix normal.", "ines": "Bon. Au moins, ça, je ne pourrai pas le réparer à ta place.", "lea": "Pas de commentaire.",
}
const GOODBYE := {
	"chiku": ["C'était tiède. Chez moi, c'est un compliment.", "Je mets cette soirée au congélateur. Pour la garder."], "bonfie": ["J'ai compté : 214 sourires. Dont 3 de moi.", "On recommence ? Da capo."],
	"fexa": ["Déjà fini ? On recommence ! Plus vite !", "Je te raccompagne ! J'ai déjà fait le tour !"], "frenni": ["Je n'ai aucune réserve à formuler. C'est très rare.", "Le procès-verbal dira : « moment agréable ». Signé."],
	"marie": ["(Elle range la soirée dans une boîte. Elle ferme la boîte. Elle te donne la clé.)", "(Elle dessine un cœur sur une vitre qui n'existe pas.)"], "goldie": ["Je savais que ça me plairait. J'ai fait semblant d'avoir des doutes.", "La prochaine fois, prends un parapluie. Fais-moi confiance."],
	"type0": ["Souvenir enregistré. Je l'ai mis en fond d'écran.", "Question : est-ce que c'était ça, « bien » ? Alors c'était bien."], "nadia": ["Voilà. Zéro pourboire, et je suis ravie.", "Tu m'as fait rire. D'habitude, je souris au travail."],
	"ines": ["J'ai oublié de penser à un moteur pendant une heure. Record.", "C'était chouette. Ne le dis pas à mes clients."], "lea": ["Je ne publierai rien de tout ça. C'est dire si c'était bien.", "Titre : « Une bonne soirée ». Sous-titre : « Enfin »."],
}
# Those one speaks with in passing.
const SMALL := {
	"maud": ["Ici, on paie à l'heure. Il est l'heure.", "Le sous-sol ? Quel sous-sol ? L'escalier est décoratif.", "Un client a demandé si les serveuses étaient vraies. J'ai dit : demandez-leur l'addition.", "Si la Brigade passe, on sert des burgers. Si elle repasse, on sert les mêmes.",
		"J'ai ouvert en 1987. Le carrelage aussi.", "Je ne souris pas. C'est un choix d'entreprise.", "La pizza du jour, c'est la pizza d'hier, avec de l'assurance.", "Les filles ne prennent pas de pause. Alors je les prends pour elles."],
	"vasseur": ["Je les sens. Ça sent le plastique tiède.", "Mon grille-pain me regarde. Je l'ai muté aux archives.", "Vous clignez des yeux. C'est bien. Continuez.", "J'ai arrêté un aspirateur, hier. Il a tout avalé, sauf sa fierté.", "Le Frenni Fazx... Un jour, je descendrai cet escalier.",
		"Circulez. Naturellement, je veux dire. Comme un être humain."],
	"padoru": ["Padoru !", "Padoru ? ... Padoru.", "(Elle te tend une serviette pliée en forme de renne. C'est la quatorzième.)", "(Elle a emballé la salière. Personne n'ose la déballer.)", "Padoru padoru !"],
	"barista": ["Un café. Raté. Exprès. C'est la recette.", "Première pause. J'ai regardé un mur. Il était très bien.", "Avant, je courais après les gens. Maintenant, ils font la queue. C'est... mieux.", "Mes copies, en bas ? Je leur descends un thermos. Elles ne remontent pas la tasse."],
	"livesey": ["HA HA HA ! Bonjour ! Vous respirez ! C'est excellent !", "Prenez deux blagues et rappelez-moi demain. HA HA !", "Un grille-pain est venu ce matin. Il était grillé. HA HA HA ! ... Il va mieux.", "Le secret de la santé : marcher. Comme ça. Vous voyez ? Avec les épaules."],
}
# What some say once something has happened: [mission, words].
const SMALL_LATER := {
	"vasseur": ["casque", ["J'ai coché la case, ce matin. « Je suis un robot. » Ça fait un très joli bruit.", "Le grille-pain des archives et moi, on déjeune ensemble. Il fait les tartines. Moi, la conversation.", "Mes agents savent. Ils m'ont offert une burette d'huile. Avec un nœud.", "Je clignais des yeux toutes les quatre secondes. J'avais un tableau. Je l'ai brûlé.",
		"Un aspirateur m'a pardonné. Il a fait un bruit... Vous connaissez ce bruit.", "Circulez. Ou restez. Les deux sont autorisés."]],
}

const DATES := {
	"cafe": {"name": "Prendre un café", "spot": "cafe_table", "with": "cafe_table_b", "move": "sit", "hours": [6, 20], "price": 8,
		"robot": ["Elle commande une huile d'olive « bien frappée ». Le serveur note sans lever les yeux.", "À la table d'à côté, un homme chuchote : « Elle a bu la bouteille. » Sa femme répond : « Elle fait du sport. »"],
		"human": ["Deux cafés, une seule cuillère. La négociation dure vingt minutes.", "Le percolateur siffle au bon moment. On dirait qu'il est payé."]},
	"plage": {"name": "Marcher sur la plage", "spot": "beach", "with": "beach_b", "move": "idle", "hours": [0, 24], "price": 0,
		"robot": ["Elle marche au bord de l'eau, à une distance réglementaire de l'eau.", "Un surveillant demande si elle sait nager. « Je sais couler », dit-elle. Il prend ça pour une blague."],
		"human": ["Le vent mange la moitié des phrases. L'autre moitié est très bien.", "Une mouette vole le goûter. On décide que c'était un cadeau."]},
	"roue": {"name": "Monter sur la grande roue", "spot": "pier_wheel", "with": "pier_wheel_b", "move": "wave", "hours": [10, 26], "price": 12,
		"robot": ["En haut, son compas dit « nord ». Elle dit « toi ».", "La cabine penche un peu de son côté. Beaucoup. Le forain regarde ailleurs."],
		"human": ["En haut, on voit toute la ville. On dirait qu'elle fait semblant de rien.", "La roue s'arrête. Personne ne demande qu'elle reparte."]},
	"arcade": {"name": "Jouer aux bornes d'arcade", "spot": "arcade_date", "with": "arcade_date_b", "move": "clap", "hours": [0, 24], "price": 6,
		"robot": ["Elle bat le record sans toucher la manette. « On a discuté », dit-elle.", "La machine à pinces lui donne tout. Par solidarité."],
		"human": ["Elle triche. Toi aussi. C'est un match très serré.", "Dernière vie, dernier jeton, premier fou rire."]},
	"parc": {"name": "S'asseoir au parc", "spot": "park_bench", "with": "park_bench_b", "move": "sit", "hours": [0, 24], "price": 0,
		"robot": ["Un pigeon se pose sur elle. Elle ne bouge plus. Quarante minutes. C'était parfait.", "Un petit chien aboie, renifle, puis s'endort sur ses pieds : ils sont tièdes."],
		"human": ["Le banc est trop court. On fait avec.", "On nourrit les canards. Il n'y a pas de canards. On nourrit quand même."]},
	"danse": {"name": "Danser à l'Underground", "spot": "u_floor", "with": "u_floor_b", "move": "dance", "hours": [22, 26], "price": 10,
		"robot": ["Elle danse exactement sur le temps. Puis un tout petit peu à côté. Pour toi.", "La salle fait de la place : elle a dit « attention, je tourne »."],
		"human": ["Ici, personne ne juge ta façon de danser. Ils ont vu pire : ils ont vu des mises à jour.", "Le DJ passe un slow. C'est Bonfie. Elle fait un clin d'œil, avec du retard."]},
}

# At the top of the big wheel, to the player they came with (fair.gd).
const WHEEL := {
	"chiku": "Vingt et un mètres, dix-neuf degrés. C'est la bonne cuisson, pour une soirée.", "bonfie": "Quatre temps pour monter, quatre pour redescendre. Cette roue joue de la basse.",
	"fexa": "C'est LENT ! Il est où, l'accélérateur ?! ... D'accord. C'est joli. Mais LENT !", "frenni": "Article 12 du règlement forain : tout en haut, on a le droit de ne rien dire.",
	"marie": "... (Elle montre la mer. Puis toi. Puis la mer. Puis toi.)", "goldie": "Dans trois secondes, tu vas dire que c'est beau. ... Voilà.",
	"type0": "J'enregistre. Nom du fichier : « En haut ».", "nadia": "D'ici, on voit mon café. On voit surtout la queue devant. Il faudra que je redescende.",
	"ines": "Il y a un roulement qui grince. Je ne dis rien. J'écoute. ... C'est celui de gauche.", "lea": "« Deux passagers aperçus en haut de la grande roue. » Je ne publierai pas. Pas avant lundi.",
}

# Shot with the impulse gun, which only tickles a friend (arms.gd).
const ZAPPED := {
	"chiku": ["Ça chatouille. Et ça fait monter le four de deux degrés.", "Doucement ! J'ai une quiche en mémoire."], "bonfie": ["Un la. Un peu trop fort, mais un la.", "Recommence sur le troisième temps, pour voir ?"],
	"fexa": ["OH ! Encore ! Ça m'a donné dix pour cent !", "Raté ! Non ? Bon. Presque raté !"], "frenni": ["Voie de fait. Légère. Je ne porterai pas plainte.", "Je note l'heure, le lieu, et mes cheveux."],
	"marie": ["(Elle s'effondre au ralenti. Elle salue. Elle se relève.)", "(Elle mime ses cheveux dressés sur la tête.)"], "goldie": ["Je savais que tu allais tirer. J'ai choisi de ne pas bouger.", "Merci. J'étais à douze pour cent."],
	"type0": ["J'ai vu mon numéro de série. Il est joli.", "Sensation nouvelle : « zzz ». Je classe dans « amis »."], "nadia": ["Hé ! Je tiens un plateau, moi !", "Tu veux un café ou tu veux des ennuis ?"],
	"ines": ["Ah ! ... J'ai pris pire avec une batterie de camion.", "Garde ça pour ma soudure, au lieu de gâcher."], "lea": ["Je note : « agression au jouet, en pleine rue ». Avec ton nom.", "Aïe ! C'est pour la une, ça ?"],
	"maud": ["Ça, c'est retenu sur ta paie.", "J'ai ouvert en 1987. J'en ai vu d'autres."], "vasseur": ["Outrage à capitaine ! ... Refaites voir ? Non. Outrage.", "Ça n'a rien fait. Rien du tout. Pourquoi ça sent la tartine ?"],
	"barista": ["Ça a réveillé un vieux réflexe. Je respire. Voilà.", "Ne faites plus ça. J'ai mis des années à ralentir."], "livesey": ["HA HA HA ! Excellent réflexe ! Le vôtre, pas le mien !", "Une décharge par jour ! HA HA ! Non. Zéro. Zéro par jour."],
	"disjoncteur": ["Tu voles MON numéro, là.", "Deux cents volts ? Petit joueur."], "prof": ["Ce n'est pas au programme !"], "critique": ["Service... piquant. Je note."],
	"examinateur": ["Faute éliminatoire. Même à pied."], "touriste": ["Oh ! C'est une coutume locale ?"], "voisin": ["J'appelle le syndic !"],
	"": ["Ça chatouille.", "Encore une fois et je redémarre.", "On ne vise pas ses amis. On vise un peu à côté."],
}
# Painted from head to foot.
const PAINTED := {
	"chiku": "Je suis devenue un glaçage.", "bonfie": "C'est une fausse note, mais en couleur.", "fexa": "Ça va plus vite, peint comme ça ?", "frenni": "Je préférais ma couleur. J'en prends acte.",
	"marie": "(Elle se regarde dans un miroir qui n'existe pas. Elle approuve.)", "goldie": "Je l'avais vu en rêve. C'était moins voyant.", "type0": "Nouvelle apparence enregistrée. Nom : « oups ».", "nadia": "C'est toi qui paies la laverie.",
	"ines": "Deux couches, et je passe au four.", "lea": "Ma carte de presse ! Enfin... elle est plus jolie.", "maud": "Mon tailleur est de 1987. Cours.", "vasseur": "Je suis repéré. Par tout le monde. Bravo.",
	"barista": "Une tache. ... Elle est très bien, cette tache.", "livesey": "HA HA ! Diagnostic : vous faites de la peinture !", "disjoncteur": "Je voulais passer inaperçu. C'est raté.", "prof": "Je vous mettrais bien un neuf. Pour la couleur.",
	"critique": "Audacieux. Trois étoiles. À distance.", "examinateur": "Vous n'avez pas mis votre clignotant.", "touriste": "C'est compris dans la visite ?", "voisin": "Mon manteau ! ... Il était triste, remarque.",
	"": "Je préférais ma couleur. Mais je note l'intention.",
}
# First words in her human version, and once back in the other one.
const SKIN := {
	"chiku": ["J'ai des doigts ! Dix ! Je vais pouvoir goûter la pâte !", "Ah. Mes degrés. Trente-sept, c'était un peu frais."], "bonfie": ["J'ai un cœur. Il bat à soixante-douze. Je peux jouer dessus.", "Ah. Mes oreilles. J'entendais la ville en mono."],
	"fexa": ["J'ai des POUMONS ! Ça sert à courir ! Attends, j'essaie !", "Fini, les points de côté ! On y va ?"], "frenni": ["J'ai une empreinte digitale. Je vais pouvoir tout signer.", "Je retrouve mes pièces. D'origine, et au complet."],
	"marie": ["(Elle touche son nez. Elle touche le tien. Elle rit, presque tout haut.)", "(Elle remonte une clé dans son dos. La clé n'existe pas. Elle, si.)"], "goldie": ["Je ne vois plus l'avenir. C'est reposant. C'est terrifiant. Tu disais ?", "Ah. Demain est revenu. Il fera beau, vers seize heures."],
	"type0": ["Bonjour. ... J'ai des coudes. Regarde.", "Ah. Mes vis. Elles m'avaient manqué."],
}
# She said she was somewhere, by chance, and one came (events.gd).
const FOUND := {
	"chiku": ["Te voilà ! J'ai gardé ta part au chaud.", "Je passais par là. Avec une pizza entière. Par hasard."], "bonfie": ["J'ai entendu tes pas à deux rues. En sol.", "Tu as douze minutes de retard. C'est une belle mesure."],
	"fexa": ["Tu as couru ? Moi aussi ! Trois fois ! Aller-retour !", "Enfin ! J'ai eu le temps de faire le tour de la ville !"], "frenni": ["Tu comparais à l'heure. La cour apprécie.", "J'avais préparé un discours. Il commence par « ah »."],
	"marie": ["(Elle regarde une montre qui n'existe pas. Puis elle la jette.)", "(Elle a tracé au sol un cercle pour deux.)"], "goldie": ["Te voilà. J'avais calculé 43 % de chances.", "J'ai fait semblant de regarder les bateaux. Il n'y a pas de bateau."],
	"type0": ["Te voilà. Dans mon agenda, j'avais écrit : « espérer ».", "J'attends depuis une heure. J'aime bien attendre. C'est plein."], "nadia": ["J'ai fermé cinq minutes plus tôt. Ne le répète pas.", "Assieds-toi. Cette fois, c'est moi qui commande."],
	"ines": ["Tu as couru ? Moi aussi. Ne le dis pas.", "Je me suis lavé les mains. Deux fois. Regarde."], "lea": ["Je passais par là. Trois fois.", "Ma source disait que tu viendrais. Ma source, c'est moi."],
}
# Asked to leave in the middle of what they are doing together.
const BUSY := {
	"chiku": "On ne sort pas un plat à moitié cuit. On finit.", "bonfie": "On finit le morceau d'abord. Le rappel, c'est après.", "fexa": "Après ! On n'a pas fini ! Vite, on finit !", "frenni": "L'affaire en cours d'abord. C'est la procédure.",
	"marie": "(Elle montre la mission. Puis elle tapote sa montre imaginaire.)", "goldie": "Je nous ai vus finir ça d'abord. Alors on finit.", "type0": "Une tâche est ouverte. J'aimerais la fermer avec toi.",
	"nadia": "On finit le service d'abord. Après, on verra.", "ines": "On remonte le moteur avant de partir, d'accord ?", "lea": "On boucle d'abord celui-là. Après, promis.",
}

# The Brigade's questions: [what the agent says, the answer that passes, two that do not].
const CONTROL := [
	["Votre amie ne cligne pas des yeux.", "Elle est comptable.", "Elle économise l'énergie.", "Elle est en plastique."],
	["Pourquoi a-t-elle dit « batterie faible » ?", "Elle joue de la batterie. Faiblement.", "Elle est à 4 %.", "C'est son prénom."],
	["Que prend-elle au petit-déjeuner ?", "Des tartines. À l'huile. D'olive.", "220 volts.", "Rien, elle est neuve."],
	["Date de naissance ?", "Un mardi.", "Version 2.1.", "Voir l'étiquette."],
	["Peut-elle cocher « je ne suis pas un robot » ?", "Elle a peur des cases.", "Elle a déjà essayé 400 fois.", "Non."],
	["Ces oreilles sont-elles réglementaires ?", "C'est de famille.", "C'est pour capter.", "Elles se dévissent."],
	["Elle pèse combien, exactement ?", "On ne demande pas ça à une dame.", "140 kilos sans le câble.", "Ça dépend des options."],
	["Pourquoi ronronne-t-elle ?", "Elle est contente de vous voir.", "C'est le ventilateur.", "C'est l'usure."],
	["Que fait cette prise dans son dos ?", "C'est très à la mode à Milan.", "C'est pour la nuit.", "Quelle prise ? La grosse ?"],
	["Elle vient de répéter ma phrase mot pour mot.", "Elle est très bien élevée.", "Elle enregistre.", "Elle bogue un peu."],
	["Profession ?", "Mannequin. Grandes tailles.", "Appareil.", "Garantie deux ans."],
	["A-t-elle un cœur ?", "Elle vient de vous sourire, non ?", "En option.", "Il est chez le réparateur."],
	["Elle a salué ma voiture de service.", "Elle salue tout le monde. Essayez, vous aussi.", "Elles se connaissent.", "C'est sa cousine."],
	["Regardez-moi dans les yeux. Est-ce un robot ?", "Et vous ?", "Oui.", "Un petit."],
]

# Headlines of Le Petit Néon: what happened the day before -> [title, text].
const NEWS := {
	"start": ["UNE INCONNUE DE 2,80 M PREND LE BUS", "« Elle a composté », confirme le chauffeur. La mairie appelle au calme et à relever les barres."],
	"chase": ["COURSE-POURSUITE : UN VAINQUEUR, ZÉRO PERMIS", "La Brigade a poursuivi un véhicule pendant plusieurs rues. Le véhicule a mis son clignotant. « Ça nous a déstabilisés », dit un agent."],
	"caught": ["CONTRÔLE DE ROUTINE : « ELLE EST COMPTABLE »", "Un contrôle de la Brigade s'est bien terminé. Aucun distributeur n'a été blessé."],
	"service": ["FRENNI FAZX : ON REVIENT POUR LA TEMPÉRATURE", "« 74 degrés, c'est une signature », estime notre critique, brûlée au palais mais conquise."],
	"crash": ["TÔLE : LA SEMAINE NOIRE", "Le garage Inès, Mécanique & Discrétion, remercie sa clientèle pour sa régularité."],
	"paint": ["ART DE RUE : UN ARTISTE VISE LES GENS", "Des passants repeints de la tête aux pieds. « Le turquoise me va », reconnaît une victime."],
	"confetti": ["CONFETTIS : LE NETTOYAGE DURERA JUSQU'À MARDI", "On en retrouve dans les tiroirs, les dossiers et un pigeon, plus vexé que jamais."],
	"date": ["VU AU BORD DE L'EAU", "Deux silhouettes, dont une très haute. Notre photographe a eu la délicatesse de rater la photo."],
	"wedding": ["MARIAGE SUR LA PLAGE : LE BOUQUET MESURÉ À 21 DEGRÉS", "« C'est la bonne température pour un bouquet », a déclaré une invitée, cuisinière de son état."],
	"wheel": ["CASINO : LA ROUE DE LA FORTUNE GARDE LES VÊTEMENTS", "Quelqu'un est reparti avec une tenue. Elle n'est pas à sa taille. « C'est pour une amie », nous a-t-on dit."],
	"office": ["TRAVAIL : QUELQU'UN EST PARTI À L'HEURE", "Une personne en intérim a quitté son bureau à 18 h 00. L'enquête se poursuit."],
	"splash": ["UNE VOITURE À LA MER, ENCORE", "« Elle flottait presque », assure-t-on côté volant, en séchant."],
	"quiet": ["RIEN À SIGNALER", "Journée calme. Trop calme ? Non. Juste calme. Profitez-en."],
	"concert": ["NUIT BLANCHE : TOUTE LA VILLE DEBOUT", "Ils savaient tous. Ils n'avaient rien dit. Hier soir, ils l'ont dit très fort."],
}
const HOROSCOPES := ["Toi, là. Oui. Tu vas lire ceci avec une miette sur le pull.", "Balance : la réponse est oui. La question viendra vers 15 h.", "Poisson : évitez la plage, elle vous connaît.",
	"Lion : quelqu'un vous trouve bruyant. C'est votre voisine. Bonne journée.", "Taureau : ne passez pas à l'orange. Pas aujourd'hui.", "Vierge : le colis est chez le voisin. Le voisin l'a ouvert.",
	"Gémeaux : l'un de vous deux a raison.", "Bélier : la porte s'ouvre en tirant.", "Capricorne : une grande nouvelle. Environ 2,80 m.", "Toi encore. Appelle-la."]
const ADS := ["Vends toit de cabriolet, tombé une fois.", "Cherche colocataire silencieux. Mime bienvenue.", "Perdu : grille-pain, répond au nom de Gérard. La Brigade l'a.",
	"Donne cours de conduite. Venir en casque.", "Groupe cherche public. Le reste, on l'a.", "Échange deux parapluies contre du beau temps.", "Vends montre, avance un peu, comme moi.", "Coursière cherche rue sans poteaux."]


# One of them; "c12" is an inhabitant of the town (citizens.gd), who has their say in some contracts.
static func person(who: String) -> Dictionary:
	if WHO.has(who):
		return WHO[who]
	if who.begins_with("c") and who.substr(1).is_valid_int():
		var c := Citizens.one(int(who.substr(1)))
		return {"name": c.name, "color": Color(c.cloth).lightened(0.45), "pitch": c.pitch, "voice": c.voice, "tone": c.tone, "robot": false, "home": "home:%d" % c.home, "day": [[0.0, "", ""]]}
	return WHO.voix


static func title(who: String) -> String:
	return person(who).name


# Where she is at this hour, and what she does: [spot, move], or ["", ""].
# Some live otherwise once a mission is done ("later": [mission, their day from then on]).
static func at_hour(who: String, hour: float, done := []) -> Array:
	var p := person(who)
	var day: Array = p.later[1] if p.has("later") and p.later[0] in done else p.day
	var last: Array = day[-1]
	for slot: Array in day:
		if slot[0] <= hour:
			last = slot
	return [last[1], last[2]]


static func level(points: int, fiancee: bool, married: bool) -> int:
	var at := 0
	for i in LEVELS.size():
		if points >= LEVELS[i][1]:
			at = i
	if at >= 5 and not (fiancee or married):
		at = 4
	if at >= 6 and not married:
		at = 5
	return at


# Today's subject for this level: those not heard yet come first, then they go round.
static func talk(who: String, at_level: int, heard: int) -> Array:
	var open: Array = TALKS.get(who, []).filter(func(t: Array) -> bool: return t[0] <= at_level)
	return open[heard % open.size()] if not open.is_empty() else []
