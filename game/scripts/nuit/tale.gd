extends RefCounted
# The story of the arcade, as data and without nodes (tested in tests/test_nuit_tale.gd): the first night, what each
# girl says the first time she is brought back, the calls of the switchboard, the way out at the end, which opens the
# story mode; why someone is lost again; the notebook of the guard who was there before, a page at a time.
# tale_player.gd shows the scenes. In the save (nuit_model.gd): told, the scenes already seen; pages, those found.
#
# A line: [who, text, {see: a view of VIEWS, cam: "close" | "two" | "me", do: her move, all: everyone's, fx: sound,
# dark or white: how much the picture is covered, big: a title over it, only: "more" while some are still lost, "winter" or "summer"}].
# "?": what the player may answer, [[answer, who, what they say to that, what it does ("", "town")], ...].
# keep: still shown when the scene is skipped.

const EVERYONE := 7
const LAST_FLOOR := 8
const PAGES_EACH := 3  # on every floor

# From where the Salon is seen: [the eye, what it looks at, angle].
const VIEWS := {
	"ascenseur": [Vector3(-57.6, 2.3, 37.6), Vector3(-56.25, 1.9, 44.0), 56.0],
	"porte": [Vector3(-54.6, 2.0, 40.2), Vector3(-56.6, 1.9, 44.6), 46.0],
	"bar": [Vector3(-55.6, 2.3, 30.4), Vector3(-61.0, 1.8, 36.5), 52.0],
	"salle": [Vector3(-56.2, 3.0, 43.4), Vector3(-58.5, 1.6, 30.0), 58.0],
	"rideau": [Vector3(-58.5, 2.2, 23.0), Vector3(-64.7, 2.0, 22.2), 56.0],
	"tables": [Vector3(-56.0, 2.2, 19.0), Vector3(-62.0, 1.7, 26.5), 56.0],
	"escalier": [Vector3(-58.2, 2.3, 28.2), Vector3(-50.6, 2.7, 22.4), 52.0],
	"marches": [Vector3(-54.9, 1.7, 20.2), Vector3(-49.4, 3.3, 23.0), 60.0],
}
const FLOOR := 1.01
# Who stands where during a scene, and the way they face (degrees, 0 towards +z). "me": the player.
const PLACES := {
	"fille": {"her": [Vector2(-57.5, 41.4), 28.0], "me": [Vector2(-56.4, 43.5), 208.0]},
	"fin": {"chiku": [Vector2(-54.0, 22.4), 262.0], "frenni": [Vector2(-54.0, 23.8), 262.0], "fexa": [Vector2(-53.9, 25.2), 250.0], "type0": [Vector2(-54.0, 26.6), 240.0],
		"marie": [Vector2(-55.4, 23.1), 262.0], "goldie": [Vector2(-55.4, 24.6), 262.0], "bonfie": [Vector2(-55.4, 26.2), 250.0], "me": [Vector2(-57.6, 24.6), 88.0]},
}

const SCENES := {
	"debut": [
		["voix", "23 h 58. Première nuit.", {"see": "salle", "big": "SAVE THEM"}],
		["voix", "L'annonce disait : « Frenni Fazx Burgers & Pizza, surveillance de nuit. Aucune expérience souhaitée. »", {"see": "tables"}],
		["voix", "Derrière le bar, un téléphone sonne. Il n'y a personne d'autre. C'est donc pour toi.", {"see": "bar", "fx": "phone_call"}],
		["standard", "Allô. Allô, allô ? Bienvenue au Frenni Fazx. Ici le standard automatique. Si vous êtes un être humain, tapez 1. ... Vous avez respiré. Je le compte comme un 1.", {"see": "bar"}],
		["standard", "Au-dessus de vous, il y a un restaurant. La patronne croit que vous êtes une réserve de farine. Ne la détrompez pas.", {"cam": "me"}],
		["standard", "Votre travail : garder ce salon. Regarder l'ascenseur. Oublier les sous-sols.", {"see": "ascenseur"}],
		["?", [["Qu'est-ce qu'il y a, en bas ?", "standard", "Du matériel. Sept unités, rangées en 1987. Elles ne bougent pas. Elles ne bougent plus. Elles ne devraient pas bouger."],
			["D'accord.", "standard", "Parfait. C'est mot pour mot ce qu'avait dit J., qui gardait avant vous. Si vous trouvez son carnet, il manque à l'inventaire."],
			["C'est bien payé ?", "standard", "C'est payé en jetons. Ils sont en bas."]]],
		["standard", "Dernière consigne : si vous entendez du bruit, c'est la tuyauterie. Si la tuyauterie demande de l'aide, c'est une tuyauterie bien élevée. Bonne nuit.", {"see": "bar"}],
		["voix", "Au fond du puits de l'ascenseur, on frappe. Trois coups.", {"see": "ascenseur", "fx": "knock"}],
		["voix", "« Il y a quelqu'un ? »", {"see": "porte"}],
		["voix", "Ce n'est pas la tuyauterie. Tu prends ta lampe.", {"cam": "me", "fx": "lamp"}]],

	# --- the first time each of them is back ---
	"fille:chiku": [
		["chiku", "Merci. ... Il fait 21 degrés, ici. En bas, il en faisait 11. Je les ai comptés. Il n'y avait rien d'autre à compter.", {"cam": "close"}],
		["chiku", "J'étais en cuisine. Un soir, on a éteint les fours. On a dit : « On revient demain. » C'était en 1987.", {"do": "sad"}],
		["?", [["Tu as attendu tout ce temps ?", "chiku", "J'avais mis le minuteur. Il a sonné onze mille fois. À chaque fois, je me suis levée."],
			["Tu as faim ?", "chiku", "Toujours. Mais j'aimerais surtout faire à manger. À quelqu'un. De vivant."],
			["Qui te courait après ?", "chiku", "Des collègues. Enfin : ils ont gardé le badge."]]],
		["chiku", "Les autres sont encore en bas. Va les chercher. Et crie, si tu as peur. Comme ça, elles sauront que c'est toi.", {"cam": "close", "only": "more"}]],
	"fille:bonfie": [
		["bonfie", "Quatre-vingt-quinze secondes d'ascenseur. À cent vingt à la noire, ça fait une chanson. Courte.", {"cam": "close"}],
		["bonfie", "Je tenais la basse. Un soir, la musique s'est arrêtée. J'ai continué. Personne ne m'a dit que c'était fini."],
		["?", [["Tu as joué toute seule ?", "bonfie", "Au début. Après, quelqu'un tapait du pied, dans le noir. En rythme. Je n'ai pas voulu savoir qui."],
			["Tu joues encore ?", "bonfie", "Toujours juste. C'est mon problème."],
			["Tu as eu peur ?", "bonfie", "À chaque mesure. En silence : un soupir, un demi-soupir, un quart de soupir."]]],
		["bonfie", "Quand tu courais, en bas, tu n'étais jamais dans le temps. C'est comme ça que j'ai su que tu n'étais pas l'un d'entre eux.", {"cam": "two"}]],
	"fille:fexa": [
		["fexa", "J'avais la situation en main ! J'allais sortir ! J'allais sortir depuis 1987 !", {"cam": "close", "do": "hands_up"}],
		["fexa", "Avant, je livrais ! Trente minutes, ou c'était gratuit ! Je n'ai jamais rien offert à PERSONNE !"],
		["?", [["Tu pourrais dire merci.", "fexa", "MERCI ! Voilà ! C'est fait ! On n'en parle plus !"],
			["Tu cours vite.", "fexa", "J'ai de l'entraînement. Celles qui marchaient, on les rattrapait."],
			["Tu n'avais pas trouvé la sortie ?", "fexa", "Onze fois ! Elle donnait sur l'entrée !"]]],
		["fexa", "Dis. Dehors, il paraît qu'il y a des rues. Des longues. Avec des virages. C'est vrai ?", {"cam": "close"}]],
	"fille:frenni": [
		["frenni", "J'accepte vos applaudissements. ... C'est toi, le public ? Une seule personne ? ... C'est un début.", {"cam": "close", "do": "wave"}],
		["frenni", "Je chantais tous les soirs. Et puis on m'a rangée, sous une housse. Sans préavis. Sans motif. Au milieu d'un refrain."],
		["?", [["C'est illégal, ça.", "frenni", "... « Illégal. » Répète. J'aime beaucoup ce mot. Il y en a d'autres ?"],
			["Elle finissait comment, la chanson ?", "frenni", "Je ne sais plus. J'ai inventé des fins. J'en ai trois cents. Elles sont toutes tristes."],
			["(Applaudir.)", "frenni", "Ah. Voilà. ... Encore un peu."]]],
		["frenni", "Un jour, je ferai un procès à quelqu'un. Il me manque un quelqu'un, un tribunal et un diplôme.", {"cam": "two"}]],
	"fille:marie": [
		["marie", "(Elle mime une porte. Elle l'ouvre. Elle entre. Elle vérifie que tu es toujours là.)", {"cam": "two", "do": "wave"}],
		["voix", "Elle ne dit rien. Sous son col, une petite lampe : 9 %.", {"cam": "close", "who": "marie"}],
		["?", [["Tu peux parler, maintenant.", "marie", "(Elle montre la lampe : parler coûte cher. Elle te montre, toi. Elle réfléchit au prix.)"],
			["(Mimer un bonjour.)", "marie", "(Elle te corrige. Le coude, plus haut.)"],
			["Où est-ce que tu te cachais ?", "marie", "(Elle mime une boîte. Elle est dedans. Personne ne pouvait la voir. Même pas elle.)"]]],
		["marie", "Merci.", {"cam": "close"}],
		["voix", "8 %. Elle trouve que c'était le moment.", {"cam": "two", "who": "marie"}]],
	"fille:goldie": [
		["goldie", "Tu as trois minutes d'avance. C'est très contrariant. J'avais préparé une pose.", {"cam": "close"}],
		["goldie", "J'ai vu cette nuit en 1987. Toi, la lampe, la chaussette gauche à l'envers. Je ne savais pas dire quand. J'ai dit : « Bientôt. » Les autres m'en veulent un peu."],
		["?", [["Tu savais qu'on viendrait ?", "goldie", "« On », non. Toi. Je t'ai gardé la place."],
			["Tu vois la suite ?", "goldie", "Un escalier. Une mer. Et une dame en tablier, très en colère contre un client."],
			["Ma chaussette ?", "goldie", "Ne regarde pas. Ça ne changerait rien."]]],
		["goldie", "Ne me demande pas comment ça finit. Je le sais, et j'aimerais avoir l'air surprise.", {"cam": "two"}]],
	"fille:type0": [
		["type0", "Démarrage. Langue : français. Exceptions : toutes. Bonjour.", {"cam": "close"}],
		["type0", "Inventaire interne : deux jambes, deux bras, un trou. Il manque quelque chose dans le trou. Je ne sais pas quoi : c'était écrit dans ma notice."],
		["?", [["Quelle notice ?", "type0", "La mienne. Il manque la dernière page. Elle commence par : « Attention, cet appareil »."],
			["Tu vas bien ?", "type0", "Question inconnue. Je l'enregistre. Elle est agréable."],
			["À quoi tu sers ?", "type0", "C'était sur la dernière page."]]],
		["type0", "On m'a fabriquée en premier. Les autres, on les a dessinées en me regardant. Ensuite, on m'a rangée en dernier. Un jour, j'irai la chercher, cette page.", {"cam": "two"}]],

	# --- the switchboard counts: one more is missing from its store ---
	"appel:1": [
		["standard", "Inventaire de minuit : six unités sur sept. Il en manque une. Vous n'auriez rien remarqué ?", {"see": "bar", "fx": "phone_call"}],
		["?", [["Rien du tout.", "standard", "Parfait. Moi non plus."],
			["Elle est au bar.", "standard", "C'est un mannequin. Nous n'avons pas commandé de mannequin. Je note : un mannequin, offert."],
			["C'était la tuyauterie.", "standard", "J'apprécie votre sérieux."]]],
		["standard", "Continuez à ne rien voir. Vous avez un don.", {"see": "salle"}]],
	"appel:2": [
		["standard", "Cinq unités sur sept. À ce rythme, la réserve sera vide dans cinq nuits. J'ai refait le calcul. Il est juste. J'avais espéré qu'il le soit.", {"see": "bar", "fx": "phone_call"}]],
	"appel:3": [
		["standard", "Quatre sur sept. L'endosquelette a déposé une réclamation : vous lui mettez de la lumière dans les yeux. Il n'a pas d'yeux. J'ai classé sans suite.", {"see": "bar", "fx": "phone_call"}],
		["standard", "Il cherche un costume à sa taille. C'est la vôtre. Ne le prenez pas personnellement.", {"cam": "me"}]],
	"appel:4": [
		["standard", "Trois sur sept. Le docteur Livesey vous convoque à la visite médicale. Elle a lieu en courant.", {"see": "bar", "fx": "phone_call"}],
		["standard", "En trente ans, il n'a trouvé personne apte. Moi, je trouve que vous courez bien.", {"cam": "me"}]],
	"appel:5": [
		["standard", "Deux sur sept. Padoru demande quel jour on est. Elle attend Noël depuis 1987.", {"see": "bar", "fx": "phone_call"}],
		["standard", "Nous sommes en décembre. Quelqu'un le lui a dit. Ce n'est pas moi. Bon courage.", {"cam": "me", "only": "winter"}],
		["standard", "Ne lui répondez pas. La dernière fois, elle a décoré quelqu'un.", {"cam": "me", "only": "summer"}]],
	"appel:6": [
		["standard", "Une sur sept. ... Je vais vous dire quelque chose qui n'est pas dans mon texte.", {"see": "bar", "fx": "phone_call"}],
		["standard", "L'ascenseur était fermé à clé. Depuis 1987. La première nuit, je l'ai ouvert. Vous avez cru que c'était une panne.", {"see": "porte"}],
		["?", [["Pourquoi ?", "standard", "Onze mille nuits à dire « rien à signaler ». J'avais envie de signaler quelque chose."],
			["Merci.", "standard", "« Merci » n'est pas dans mon menu. Je le garde."],
			["Les trois coups, c'était vous ?", "standard", "C'était la tuyauterie. ... D'accord. C'était moi."]]],
		["standard", "Il en reste une. Allez-y. Je fais sonner occupé.", {"see": "ascenseur"}]],

	# --- the bottom of it all, once ---
	"fond": [
		["voix", "Au bout du -9, derrière la dernière porte, il y avait une petite pièce. Une chaise. Un casque de standardiste. Il était tiède.", {"see": "rideau"}],
		["standard", "... Vous avez vu mon bureau.", {"see": "bar", "fx": "phone_call"}],
		["?", [["Vous êtes une vraie personne ?", "standard", "Je suis un vrai standard. C'est déjà beaucoup de travail."],
			["Vous êtes en bas ?", "standard", "Je suis au bout du fil. C'est là que les gens me trouvent."],
			["J'ai reposé le casque.", "standard", "Je sais. On ne me l'avait jamais reposé."]]],
		["standard", "J'avais deux consignes : garder sept unités, et ne parler que du service. La seconde, je l'ai perdue à votre premier « allô ».", {"see": "bar"}],
		["standard", "Il n'y a pas de -10. J'ai appelé pour vérifier. Ça sonnait occupé.", {"see": "salle"}]],

	# --- the seventh is back ---
	"fin": [
		["standard", "Inventaire de minuit : zéro unité sur sept. C'est la première fois que le compte est juste.", {"see": "bar", "fx": "phone_call"}],
		["voix", "Au fond du Salon, derrière les cordons, il y a un escalier. Personne n'avait jamais demandé où il menait.", {"see": "escalier"}],
		["standard", "À la rue. La porte n'est pas fermée à clé. Elle ne l'a jamais été. Il y a écrit « TIREZ ».", {"see": "marches"}],
		["chiku", "... En 1987, on avait POUSSÉ.", {"cam": "close", "do": "hands_up"}],
		["frenni", "Trente ans. Pour un verbe.", {"cam": "close"}],
		["marie", "(Elle mime une porte. Elle la tire. Elle s'assied par terre.)", {"cam": "close", "do": "sad"}],
		["goldie", "Je le savais. Je n'ai rien dit : vous étiez si motivées.", {"cam": "close"}],
		["bonfie", "Écoutez. Dehors. Ça va, ça vient. C'est régulier, et ce n'est jamais pareil. Qu'est-ce que c'est ?", {"cam": "close"}],
		["voix", "C'est la mer.", {"see": "escalier", "fx": "splash"}],
		["type0", "Je ne vous suis pas. Il me manque une page, et elle est restée à l'usine. « Retour atelier : trois jours ouvrés. » À mercredi.", {"cam": "close", "do": "wave"}],
		["?", [["Allez-y. Je tiens la porte.", "fexa", "LA PREMIÈRE EN HAUT A GAGNÉ ! ... J'AI GAGNÉ !"],
			["Et moi, je fais quoi ?", "standard", "Votre poste est supprimé : il n'y a plus rien à garder. C'est la plus belle lettre de licenciement que j'aie écrite."],
			["Vous allez me manquer.", "chiku", "On t'écrira. Quand on aura une adresse. Et un stylo. Et des doigts plus petits."]]],
		["standard", "Moi, je reste. Il faut bien que quelqu'un décroche. ... Si vous repassez dans le quartier, faites le zéro.", {"see": "bar"}],
		["voix", "Une par une, elles montent. Il est six heures. Il fait jour, et aucune ne sait encore quoi en faire.", {"see": "marches", "white": 0.5, "alone": true}],
		["voix", "Toi, tu rentres chez toi. Tu trouves un travail de jour. Deux ans passent.", {"dark": 1.0, "alone": true}],
		["voix", "Et puis, une lettre. « Viens. On a besoin de toi. P.-S. : apporte un chargeur. »", {"dark": 1.0, "fx": "paper", "alone": true}],
		["voix", "Baie-Néon t'attend, en haut de l'escalier.", {"dark": 0.85, "fx": "mission_done", "alone": true, "keep": true, "big": "MODE HISTOIRE DÉBLOQUÉ"}],
		["?", [["Monter en ville tout de suite", "", "", "town"], ["Rester encore au Salon", "voix", "Le Salon reste ouvert. Elles y reviennent, la nuit : on y est bien, maintenant qu'on peut en sortir. L'escalier est là quand tu veux."]], {"keep": true, "alone": true}]],
}

# Said on the way down: who can be heard down there, the first time...
const HEARD := {
	"chiku": "En bas, quelqu'un annonce la température. Tout bas. À personne.",
	"bonfie": "En bas, quelqu'un tape du pied. En rythme. Depuis 1987.",
	"fexa": "En bas, quelqu'un court, et ce n'est pas un traqueur : on l'entend dire pardon.",
	"frenni": "En bas, quelqu'un chante devant une salle vide.",
	"marie": "En bas, on n'entend rien. C'est justement elle.",
	"goldie": "En bas, quelqu'un sait déjà que tu descends.",
	"type0": "En bas, une voix répète : « Assistance demandée. » Poliment.",
}
# ...and why she went back, the next ones.
const AGAIN := {
	"chiku": ["Chiku est redescendue éteindre un four. Il est éteint depuis 1987.", "Chiku voulait revoir la température du fond. Elle a pris un pull.", "Chiku a senti une odeur de pizza, en bas. C'était un souvenir."],
	"bonfie": ["Bonfie est redescendue chercher son médiator. Il était dans sa poche.", "Bonfie voulait compter les étages. Elle en trouve toujours un de plus.", "Bonfie a entendu une fausse note, tout en bas. Elle est allée la corriger."],
	"fexa": ["Fexa a parié qu'elle ferait l'aller-retour en une minute. C'était hier.", "Fexa a fait la course avec l'ascenseur. Elle a gagné.", "Fexa cherchait un raccourci. Elle l'a trouvé. Il est très long."],
	"frenni": ["Frenni est descendue remettre une plainte en main propre. À l'endosquelette.", "Frenni vérifie les issues de secours. Il n'y en a pas : c'est un vice de forme.", "Frenni avait oublié ses applaudissements en bas."],
	"marie": ["Marie est descendue sans prévenir. Forcément.", "Marie jouait à la boîte invisible. Elle ne la retrouve plus.", "Marie a pris un vrai escalier pour un escalier mimé."],
	"goldie": ["Goldie savait qu'elle allait se perdre. Elle y est allée pour vérifier.", "Goldie t'a vu arriver. Elle attend. Ne la fais pas mentir.", "Goldie cherche un jeton qui tombera demain."],
	"type0": ["Type 0 suit un protocole qu'elle a écrit elle-même : « se perdre ».", "Type 0 a demandé son chemin à un mur. Il a mal répondu.", "Type 0 voulait savoir ce qu'il y a sous le sous-sol."],
}
# What the switchboard has to say when a night ends badly: by whoever ended it, or any time.
const LOST := {
	"endo": ["L'endosquelette dit que le costume vous va mieux qu'à lui. Ça l'a vexé.", "Il a repris vos mesures. Vous avez maigri."],
	"dr_livesey": ["Diagnostic du docteur : vous respirez. Il vous déconseille de continuer.", "Visite médicale terminée. Résultat : par terre."],
	"padoru": ["Elle vous a mis un ruban. Ne le retirez pas avant Noël.", "Elle voulait vous emballer. Il lui manquait du papier."],
	"": ["Une chute pendant le service est un accident du travail. Remplissez le formulaire. Il est en bas.", "J'ai entendu votre cri. Très professionnel.", "Les jetons perdus sont retenus sur votre salaire. Votre salaire, c'est les jetons.",
		"Vous avez tenu plus longtemps que la moyenne. La moyenne, c'est J.", "Rappel : les portes se ferment. C'est leur principal intérêt.", "Voulez-vous parler à un conseiller ? Il n'y en a pas. Courage."],
}
const BACK := ["Rien à signaler. C'est ce que j'ai signalé.", "Vous rentrez toujours. C'est une anomalie. Je ne la corrige pas.", "La patronne, là-haut, entend danser la farine.", "J'ai remis la musique. C'est la seule cassette.",
	"L'inventaire est faux. Il n'a jamais été aussi beau.", "On m'a demandé si le Salon était occupé. J'ai dit : « Oui. Enfin. »"]

# The notebook of J., who kept the place in 1987: PAGES_EACH pages a floor, found in that order.
const PAGES := [
	"Première nuit. On m'a donné une lampe, un carnet et aucune explication. La lampe marche.",
	"La pizzeria a fermé un mardi. Les clients sont partis. Les robots attendent toujours l'addition.",
	"L'endosquelette cherche un costume. Il a pris mes mesures, du regard. Je fais du 42. Lui aussi, il paraît.",
	"Derrière la scène, il y a une porte. Derrière la porte, une autre. J'ai arrêté de compter quand quelqu'un s'est mis à compter avec moi.",
	"Les bornes sont éteintes. Le meilleur score clignote quand même. C'est le mien. Je n'ai jamais joué.",
	"Frenni répète la nuit, toute seule. J'ai applaudi. Elle a salué. On n'en a jamais reparlé.",
	"Cet étage n'est pas sur les plans. Je l'ai signalé. On m'a répondu : « Quels plans ? »",
	"La moquette est humide. Je préfère ne pas savoir de quoi. Elle, elle sait très bien qui je suis.",
	"J'ai compris comment ça marche. Chaque fois que la maison oublie quelqu'un, elle creuse un étage.",
	"Salle de jeux du personnel. L'assureur a essayé le toboggan. On attend toujours qu'il arrive.",
	"La piscine à balles fait un mètre vingt de fond. J'y ai perdu une chaussure, puis l'autre, puis l'envie de chercher.",
	"Fexa a battu le record du circuit : quatre secondes. Le circuit n'a pas de sortie.",
	"De l'eau tiède, du carrelage, pas de surveillant de baignade. Le règlement interdit de courir. Les traqueurs ne savent pas lire.",
	"Chiku refuse de descendre ici : elle rouille. Elle m'a prêté son thermomètre. 27 degrés. Quelqu'un vient de sortir du bain.",
	"Le docteur Livesey fait des longueurs. Il ne respire pas. Il sourit.",
	"Ancienne école hôtelière. Cours du soir : « Plier une boîte à pizza ». Il y avait un examen. Personne ne l'a eu.",
	"Au tableau, quelqu'un écrit chaque nuit la date du jour. C'est toujours le même jour.",
	"Bonfie prenait des cours de solfège. Elle corrigeait le professeur. Puis le métronome.",
	"Place 113, une voiture tourne au ralenti depuis 1987. J'ai regardé dedans. Le siège est réglé à ma taille.",
	"Néotronique livrait par ici. Sept caisses. « Ne pas ouvrir avant l'ouverture. »",
	"Padoru attend Noël près de la rampe. Elle a un calendrier. Dans toutes les cases, il y a écrit « bientôt ».",
	"C'est la pizzeria. Mais la vraie est au-dessus. Celle-ci, c'est celle dont je rêve. Je préférais ne pas la voir d'aussi près.",
	"Ici, les fours sont chauds.",
	"Goldie m'a dit que quelqu'un descendrait les chercher. J'ai demandé : « Moi ? » Elle a regardé derrière moi. Longtemps.",
	"Dernier étage. Après, l'ascenseur n'a plus de bouton. Il a une petite lampe qui clignote. Elle a l'air désolée.",
	"Au téléphone, une voix me demande chaque nuit si tout va bien. Je n'ai jamais pensé à lui retourner la question.",
	"Je laisse le carnet. Si tu le lis : elles ne sont pas en panne. Elles attendent. Et la porte d'en haut, il faut la TIRER. — J.",
]


# --- what is to be told ---

# On the way into the Salon: the scenes to show there, which count as told from now on. how: the way the night ended
# ("" when there was none), saved: who came back, on which floor.
static func due(state: Dictionary, how := "", saved := "", floor_index := -1) -> Array:
	var home: int = state.girls.size()
	var out := []
	if home == 0 and how == "":
		out.append("debut")
	if how == "won":
		out.append("fille:" + saved)
		if floor_index == LAST_FLOOR:
			out.append("fond")
		if home < EVERYONE:
			out.append("appel:%d" % home)
	if home >= EVERYONE and how in ["", "won"]:
		out.append("fin")
	out = out.filter(func(id: String) -> bool: return SCENES.has(id) and not id in state.told)
	state.told.append_array(out)
	return out


# What a save from before the tale has behind it: these girls were already there.
static func behind(girls: Array) -> Array:
	var out := []
	if not girls.is_empty():
		out.append("debut")
	for key: String in girls:
		out.append("fille:" + key)
	for n in range(1, mini(girls.size(), EVERYONE - 1) + 1):
		out.append("appel:%d" % n)
	return out


# The lines of these scenes, one after the other, for this player: {scene, who, text, opts} or {scene, ask, opts}.
# more: some girls are still lost.
static func script_of(ids: Array, more: bool, winter: bool, can_leave: bool) -> Array:
	var out := []
	for id: String in ids:
		for l: Array in SCENES.get(id, []):
			var opts: Dictionary = l[2] if l.size() > 2 else {}
			var only: String = opts.get("only", "")
			if only == "more" and not more or only == "winter" and not winter or only == "summer" and winter:
				continue
			if l[0] == "?":
				var asks: Array = l[1].filter(func(a: Array) -> bool: return a.size() < 4 or can_leave)
				out.append({"scene": id, "ask": asks, "opts": opts})
			else:
				out.append({"scene": id, "who": l[0], "text": l[1], "opts": opts})
	return out


# Who must be there for these scenes.
static func cast_of(id: String) -> Dictionary:
	if id.begins_with("fille:"):
		return {id.trim_prefix("fille:"): PLACES.fille.her, "me": PLACES.fille.me}
	return PLACES.get(id, {})


# --- on the cards of the elevator ---

static func going_down(lost: String, rescued: bool, pick: int) -> String:
	if rescued:
		return AGAIN[lost][pick % AGAIN[lost].size()] if AGAIN.has(lost) else ""
	return HEARD.get(lost, "")


# by: the hunter that caught the last one standing; pick: any number, the same for everyone.
static func comment(how: String, by: String, pick: int) -> String:
	var from: Array = BACK
	if how == "lost":
		from = LOST[""] + LOST.get(by, []) + LOST.get(by, [])  # rather about whoever did it
	return "Le standard : « %s »" % from[pick % from.size()]


# --- the notebook ---

# The next page to find on a floor, -1: they were all found.
static func next_page(state: Dictionary, floor_index: int) -> int:
	for k in PAGES_EACH:
		if not floor_index * PAGES_EACH + k in state.pages:
			return floor_index * PAGES_EACH + k
	return -1


static func page_title(page: int) -> String:
	return "Carnet de J., page %d" % (page + 1)


# A scene by its name, for those who want to see it again.
static func title(id: String) -> String:
	if id.begins_with("fille:"):
		return {"chiku": "Chiku, 21 degrés", "bonfie": "Bonfie, à cent vingt à la noire", "fexa": "Fexa avait la situation en main", "frenni": "Frenni cherche un tribunal",
			"marie": "Marie, 9 %", "goldie": "Goldie avait préparé une pose", "type0": "Type 0, page manquante"}.get(id.trim_prefix("fille:"), id)
	if id.begins_with("appel:"):
		return "Inventaire de minuit, %d sur 7" % (EVERYONE - int(id.trim_prefix("appel:")))
	return {"debut": "Première nuit", "fond": "Le bureau du -9", "fin": "La porte d'en haut"}.get(id, id)
