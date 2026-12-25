extends RefCounted
# The 320 inhabitants of Baie-Néon. None of them is stored: the number of one gives the name, the body, the clothes, the
# job, the home, the hours, the temper, a secret and the people they know, the same on every machine and every day.
# Only what was done with them is kept (story_model.gd, "folks"). people.gd shows those who are near the players.

const MANY := 320
const WOMEN := ["Agathe", "Brigitte", "Camille", "Danielle", "Élodie", "Farida", "Ghislaine", "Hélène", "Irène", "Josette", "Karima", "Lucette", "Mireille", "Noémie", "Odile", "Paulette", "Rachida", "Solange", "Thérèse", "Ursule",
	"Valérie", "Wanda", "Yvonne", "Zoé", "Aïcha", "Béatrice", "Chantal", "Denise", "Estelle", "Fatou", "Gisèle", "Huguette", "Inaya", "Jacqueline", "Kenza", "Liliane", "Mariama", "Nicole", "Ophélie", "Pascale"]
const MEN := ["Alphonse", "Bernard", "Cyril", "Didier", "Étienne", "Farid", "Gérard", "Hugo", "Ibrahim", "Jean-Luc", "Kamel", "Lucien", "Marcel", "Norbert", "Omar", "Patrice", "Rachid", "Serge", "Thierry", "Ulysse",
	"Victor", "Willy", "Yannick", "Zinedine", "Armand", "Boris", "Christophe", "Damien", "Ernest", "Félix", "Gaston", "Henri", "Idriss", "Joël", "Karim", "Léon", "Mathieu", "Nestor", "Olivier", "Prosper"]
const NAMES := ["Abadie", "Bouchon", "Carotte", "Delabaie", "Écluse", "Fournil", "Grandvoile", "Haddad", "Izard", "Jolibois", "Kerbel", "Lampion", "Marquise", "N'Diaye", "Orvet", "Paillasson", "Quenelle", "Rabiot", "Sablier", "Traoré",
	"Urbain", "Vasistas", "Wagon", "Xandre", "Ydier", "Zébulon", "Benali", "Cotillon", "Dujardin", "Épinard", "Fontana", "Guimauve", "Houblon", "Isidore", "Javel", "Klaxon", "Lebrun", "Moutarde", "Nguyen", "Oseille", "Pistache"]
const TEMPERS := ["calme", "nerveux", "bavard", "grognon", "rêveur", "farceur", "curieux", "peureux"]
const TEMPERS_F := ["calme", "nerveuse", "bavarde", "grognon", "rêveuse", "farceuse", "curieuse", "peureuse"]

# [him, her, where, from, to, inside?, what they say about it]
const JOBS := [
	["boulanger", "boulangère", "boutique0", 5, 13, true, "Le pain, c'est comme les gens : ça gonfle quand on ne le regarde pas."],
	["repasseur", "repasseuse", "boutique1", 9, 18, true, "Je repasse. Ensuite je repasse voir si c'est repassé."],
	["costumier", "costumière", "boutique2", 10, 19, true, "Un ours est venu louer un costume d'ours. J'ai fait un prix."],
	["bijoutier", "bijoutière", "boutique3", 10, 19, true, "Tout est vrai, chez nous. Sauf les sourires."],
	["fleuriste", "fleuriste", "boutique4", 8, 18, true, "Les roses, c'est pour s'excuser. Les cactus, c'est pour expliquer."],
	["épicier", "épicière", "boutique5", 7, 21, true, "On est ouverts vingt-quatre heures. Pas d'affilée."],
	["coiffeur", "coiffeuse", "boutique6", 9, 18, true, "Une cliente m'a demandé une permanente et une mise à jour."],
	["libraire", "libraire", "boutique7", 10, 19, true, "Le roman le plus emprunté, c'est la notice du four."],
	["vendeur de grille-pain", "vendeuse de grille-pain", "boutique8", 9, 18, true, "On rappelle les modèles qui disent bonjour. Surtout ceux qui le disent bien."],
	["pharmacien", "pharmacienne", "boutique9", 8, 19, true, "Pour les robots, on a de l'huile. Sur ordonnance."],
	["agent de voyages", "agente de voyages", "boutique10", 9, 18, true, "La destination qui marche le mieux, c'est « ailleurs ». Il reste deux places."],
	["banquier", "banquière", "boutique11", 9, 17, true, "Votre argent travaille. Lui aussi, il aimerait des vacances."],
	["encadreur", "encadreuse", "boutique12", 9, 18, true, "Je mets des bords à tout. Ça rassure les gens."],
	["poissonnier", "poissonnière", "boutique13", 6, 13, true, "Il est frais, mon poisson. Il est même un peu distant."],
	["marchand de jouets", "marchande de jouets", "boutique14", 10, 19, true, "Les peluches se vendent mal depuis que certaines répondent."],
	["agent immobilier", "agente immobilière", "boutique15", 9, 18, false, "C'est à louer. C'est toujours à louer. On ne demande pas pourquoi."],
	["infirmier", "infirmière", "clinique", 7, 19, true, "Aujourd'hui, on a recousu un canapé. Il était très courageux."],
	["pompier", "pompière", "pompiers", 7, 19, false, "On éteint surtout des disputes. Et un barbecue, le dimanche."],
	["facteur", "factrice", "poste", 6, 14, false, "J'ai une lettre pour une dame qui n'a pas de serrure, mais un port USB."],
	["employé de mairie", "employée de mairie", "mairie", 9, 17, true, "Pour ce papier, il faut l'autre papier. L'autre, c'est moi qui l'ai."],
	["maître-nageur", "maître-nageuse", "beach", 10, 19, false, "Personne ne s'est noyé cette année. C'est qu'on n'a pas le droit de se baigner."],
	["vendeur de glaces", "vendeuse de glaces", "ice", 11, 20, false, "Le parfum du jour, c'est « vanille ». Celui d'hier aussi. Je suis quelqu'un de fidèle."],
	["pêcheur", "pêcheuse", "peche1", 5, 12, false, "Ça mord. Ça mord surtout les autres."],
	["gardien de musée sans musée", "gardienne de musée sans musée", "statue", 9, 18, false, "Il n'y a pas de musée. C'est pour ça qu'il n'y a jamais eu de vol."],
	["jardinier", "jardinière", "park_lawn", 7, 16, false, "Les palmiers, il faut leur parler. Moi, c'est eux qui commencent."],
	["professeur", "professeure", "faculty", 8, 18, true, "Je note sévèrement. Même les courses."],
	["étudiant", "étudiante", "faculty", 9, 17, false, "Je suis en sixième année de première année."],
	["mécanicien", "mécanicienne", "garage", 8, 18, true, "Le bruit que fait votre voiture ? C'est qu'elle roule."],
	["pompiste", "pompiste", "station", 7, 20, false, "Une dame a fait le plein. Pas de la voiture. D'elle."],
	["bagagiste", "bagagiste", "airport", 6, 18, false, "On ne perd pas les valises. On leur rend leur liberté."],
	["docker", "docker", "dock_c", 6, 15, false, "J'ai porté une caisse qui m'a dit merci. J'ai reposé la caisse."],
	["croupier", "croupière", "casino", 15, 26, true, "La banque gagne toujours. Le croupier, lui, prend le bus."],
	["coach sportif", "coach sportive", "gym", 8, 19, false, "On souffle, on pousse, on regrette. Et on recommence."],
	["journaliste", "journaliste", "journal", 9, 18, true, "On cherche un scoop. On a trouvé un sandwich. C'est en page trois."],
	["videur", "videuse", "arcade", 18, 26, false, "Je ne laisse entrer personne. Sauf ceux qui veulent."],
	["chauffeur de bus sans bus", "chauffeuse de bus sans bus", "cafe", 7, 15, false, "Le bus est parti sans moi. Il connaissait la route."],
	["influenceur", "influenceuse", "pier", 11, 20, false, "J'ai quarante abonnés. Trente-neuf sont des frigos."],
	["philosophe municipal", "philosophe municipale", "park_east", 10, 17, false, "Est-ce qu'un trottoir sait où il va ? La mairie me paie pour ça."],
	["testeur de bancs", "testeuse de bancs", "bridge_view", 9, 17, false, "Celui-là est bien. Un peu ferme au niveau de l'avenir."],
	["détective à la retraite", "détective à la retraite", "kiosk", 9, 18, false, "Je ne travaille plus. Mais je vous ai vu arriver, il y a trois jours."],
	["musicien de rue", "musicienne de rue", "stage_front", 14, 22, false, "Je joue du triangle. En solo. C'est un choix de carrière."],
	["veilleur de nuit", "veilleuse de nuit", "warehouse", 20, 30, false, "La nuit, tout est calme. C'est justement ça qui fait du bruit."],
	["taxidermiste de voitures", "taxidermiste de voitures", "pound", 9, 18, false, "Elles ont l'air de rouler encore, vous ne trouvez pas ?"],
	["vendeur de voitures", "vendeuse de voitures", "auto_porte", 9, 19, false, "Elle a peu roulé. Elle a surtout reculé."],
]
# Where they go when nothing keeps them: [where, how far around, what they do there, from, to]
const LEISURE := [
	["park_lawn", 9.0, "idle", 7, 21], ["park_east", 6.0, "talk", 8, 22], ["beach", 14.0, "idle", 9, 21], ["pier", 5.0, "phone", 9, 25], ["kiosk", 4.0, "talk", 7, 21], ["statue", 5.0, "phone", 7, 26],
	["cafe", 3.5, "talk", 7, 20], ["pizzeria", 4.0, "talk", 11, 25], ["casino", 3.5, "phone", 14, 27], ["arcade", 3.5, "talk", 12, 26], ["stage_front", 7.0, "dance", 17, 25], ["faculty_bench", 4.0, "talk", 9, 20],
	["gym", 4.0, "idle", 7, 21], ["panier", 4.0, "clap", 9, 21], ["ice", 4.0, "talk", 11, 21], ["pier_mime", 4.5, "clap", 10, 20], ["bridge_view", 5.0, "phone", 8, 22], ["journal", 3.0, "phone", 8, 21],
	["airport_hall", 5.0, "phone", 6, 24], ["auto", 3.0, "talk", 10, 19],
	["boutique5", 2.5, "phone", 7, 22], ["boutique7", 2.5, "idle", 10, 19], ["boutique2", 2.5, "talk", 10, 19], ["mairie", 4.0, "talk", 9, 20], ["station", 4.0, "phone", 7, 23], ["alley", 2.5, "talk", 22, 26],
]
const FOOD := ["cafe", "pizzeria", "kiosk", "ice", "boutique0"]
const SECRETS := ["collectionne les notices d'aspirateur", "parle à sa plante, qui répond", "a gagné au loto, une fois, un autre ticket", "dort avec un casque de vélo", "n'a jamais vu la mer, et habite en face",
	"a fait semblant d'avoir le permis pendant onze ans", "écrit des lettres anonymes et les signe", "écrit des poèmes à une voix de GPS", "garde une clé dont personne ne connaît la porte", "a peur des pigeons depuis « l'incident »",
	"a mangé la part de gâteau du maire", "fait bouger la statue, le mardi", "sait siffler l'hymne d'un pays qui n'existe plus", "cache trois nains de jardin au grenier", "a joué dans une publicité pour fourchettes",
	"fait croire que son chien est un chat", "a déjà arrêté un distributeur de billets, qui courait", "compte les fenêtres allumées, toutes les nuits", "joue au casino avec l'argent de la tombola", "a un double des clés de la grande roue",
	"n'aime pas la pizza, et vit dans la honte", "a dit « toi aussi » à un serveur, en 2011, et y pense encore", "loue sa place de parking à un fantôme", "répète des discours pour un prix que personne ne donne", "sait très bien pour les robots, et ne dit rien",
	"prête de l'argent aux Fusibles", "doit de l'argent aux Fusibles", "a vu la Brigade enterrer un grille-pain", "s'entraîne à être mystérieux devant la glace", "a déjà changé de trottoir pour éviter son reflet",
	"commande des colis pour voir le facteur", "a retrouvé un doigt en métal sur la plage, et l'a gardé", "repeint un mur chaque nuit de la même couleur", "a appris le morse pour parler au frigo", "croit que Goldie a toujours raison, et ne sort plus le jeudi",
	"a volé un cône de chantier, par amour", "envoie des fleurs à la fourrière", "est la troisième personne à avoir fini le jeu du bas", "tricote des housses pour les bornes de recharge", "a un frère à la Brigade et un cousin chez les Fusibles"]

# --- what they say ---
# They share eight voices, four of women and four of men; one's trade says which (see one(), "voice"). The third of each is
# the youngest, the fourth the oldest: those have grey hair. In a table of eight lines (or sixteen, or forty) each voice has
# one of its own (or two, or five), in the order of VOICES; in one of four, a woman and a man share theirs: see own().
const VOICES := ["rue_f0", "rue_f1", "rue_f2", "rue_f3", "rue_m0", "rue_m1", "rue_m2", "rue_m3"]
# Hello, by temper.
const HELLO := {
	"calme": ["Bonjour. Prenez votre temps, moi je l'ai déjà.", "Tiens, vous. Asseyez-vous. Enfin, si vous trouvez un banc.", "Tout va bien ? Tout va bien.", "Il n'y a pas d'urgence. J'ai vérifié.",
		"Salut. Moi, je ne fais rien. Et je le fais bien.", "On n'est pas pressés. Surtout moi.", "Bonjour. Respirez. Voilà, c'était tout.", "Doucement. La journée ne va pas se sauver."],
	"nerveux": ["Quoi ? Qui ? Ah, c'est vous.", "Ne faites pas de gestes brusques. Moi, j'en fais assez.", "J'ai bu neuf cafés. J'entends les couleurs.", "Vous avez entendu ? Non ? Alors c'était moi.",
		"Je suis très détendu ! On me le dit dès que je crie !", "Vite, vite, vite ! ... Non, rien. C'est de naissance.", "Ne criez pas ! ... C'est moi qui crie ? Pardon !", "Ah ! Prévenez, avant de dire bonjour !"],
	"bavard": ["Ah ! Vous tombez bien. Je disais justement à personne que...", "Je ne vous retiens pas. Alors, d'abord, en 1994...", "Vous avez cinq minutes ? Moi, j'ai l'après-midi.", "On m'a dit de moins parler. J'en ai parlé à tout le monde.",
		"J'en ai une bonne ! Elle est longue. Asseyez-vous !", "Vous connaissez l'histoire du facteur ? Moi non plus. Je la raconte.", "Alors moi, ma vie, en deux mots... Disons en huit cents.", "Je vais faire court. C'était en 1961..."],
	"grognon": ["C'est pour quoi ?", "J'étais bien, là. Avant.", "Si c'est pour un sondage : non. À toutes les questions.", "Encore quelqu'un. Il y en a partout.",
		"Bonjour, bonjour... On voit que ce n'est pas vous qui l'écoutez.", "Quoi, encore ? Vous étiez déjà là hier !", "Non. ... Quelle que soit la question : non.", "C'était mieux quand vous n'étiez pas là. Il y a dix secondes."],
	"rêveur": ["Vous avez vu ce nuage ? On dirait un autre nuage.", "Pardon, j'étais loin. Il faisait beau.", "Je me demandais si les feux rouges dorment.", "Un jour, je partirai. Ou alors je rentrerai plus tard.",
		"J'écoutais la mer. Elle raconte toujours la même chose. Bien.", "Si j'étais une rue, je serais celle-là. En pente.", "Vous croyez que les lampadaires se connaissent, entre eux ?", "Je compte les vagues. J'en étais à... Bon. Une."],
	"farceur": ["Vous avez un lacet défait. Ah non, c'est le mien.", "Attention, derrière vous ! ... Non, rien. Mais avouez.", "Je vous reconnais ! Vous êtes la personne que je n'ai jamais vue.", "Vous avez quelque chose, là. Un visage. Il est très bien.",
		"Toc toc ! ... Il n'y a pas de porte. C'est ça, la blague.", "Vous avez gagné ! Rien ! Mais vous avez gagné !", "Je suis en carton. Touchez. Non, ne touchez pas, je suis en carton.", "Vous avez l'heure ? Moi aussi ! On devrait comparer."],
	"curieux": ["C'est vrai que vous travaillez au Frenni Fazx ? Il y a quoi, en bas ?", "On vous voit partout, vous. Vous êtes combien ?", "Vous faites quoi, dans la vie ? Et la nuit ?", "J'ai vu de la lumière dans la ruelle, à trois heures. Racontez.",
		"Vous allez où ? Vous venez d'où ? C'était comment ?", "Il paraît que vous connaissez des gens très grands.", "Je peux vous poser une question ? C'était la première.", "Vous étiez où, avant-hier, à 14 h 12 ? J'ai noté."],
	"peureux": ["Ah ! ... Pardon. J'ai cru que c'était quelqu'un.", "Vous n'êtes pas un robot, vous ? Vous avez hésité.", "Je ne reste pas longtemps dehors. J'ai lu le journal.", "Marchez devant moi, s'il vous plaît. Et derrière.",
		"Ne dites pas « bouh ». On me l'a déjà fait. J'en garde un tic.", "Je n'ai pas peur. Je recule par politesse.", "C'est vous, le bruit ? Dites oui. S'il vous plaît, dites oui.", "Qui va là ? ... Ah. Allez-y doucement, avec les « bonjour »."],
}
# About the town, to anyone.
const STREET := [
	"Le loyer, 900 euros. La vue sur mer, en option.", "Mon psy dit que j'ai la rancune tenace. Je m'en souviendrai.", "Je cours trois fois par semaine. Après le bus.", "L'horoscope m'a dit d'éviter les gens qui m'adressent la parole.",
	"J'ai commandé une pizza. Elle est arrivée avant que je raccroche.", "Il paraît que la fourrière est pleine de distributeurs de boissons.", "Pardon, je révise mon permis. Reculez.", "La statue de la mairie a bougé. Ma femme dit que c'est moi.",
	"Vous n'auriez pas vu un pigeon vexé ?", "La Brigade a encore arrêté mon grille-pain.", "J'ai voté pour le wifi.", "Je ne dis rien. Mais je n'en pense pas moins. Mais je ne dis rien.",
	"Je suis d'ici. Enfin, de deux rues plus loin.", "La grande roue tourne même débranchée. On ne pose pas de questions.", "J'ai un ami qui travaille chez Néotronique. Il ne cligne plus.", "Quarante ans que je prends cette rue. Un jour, je la rendrai.",
	"Vous sentez ? C'est la mer. Ou la pizza. Souvent la pizza.", "J'ai adopté une plante. Elle me juge.", "On ne dort pas, ici. On clignote.", "J'ai fait le ménage. J'ai retrouvé 1998.",
	"J'ai gagné au casino ! Un verre. Vide.", "Ils ont ouvert une salle de sport. Je passe devant. Ça compte.", "Je suis en avance. De quoi, je ne sais pas encore.", "Avant, ici, c'était des champs. Avant, c'était la mer. Avant, c'était calme.",
	"Vous avez vu le prix du pain ? Moi non plus. Je ferme les yeux.", "Quelqu'un m'a dit « bonne journée ». Depuis, j'ai la pression.", "Je fais un régime. Je ne mange plus devant les gens.", "On m'a vendu un parapluie contre le soleil. Il marche.",
	"J'ai perdu mes clés. Elles étaient sur la porte. Avec la porte.", "Mon ascenseur est en panne. J'habite au rez-de-chaussée. C'est pour le principe.", "Ma montre retarde. Elle a ses raisons.", "Le médecin m'a dit de marcher. Il ne m'a pas dit quand m'arrêter.",
	"Mon voisin répète la batterie. Moi, je répète la politesse.", "Le parking est gratuit. C'est la voiture qui disparaît.", "Je collectionne les débuts de phrases. Par exemple...", "Le Petit Néon a mis ma photo. Dans « objets trouvés ».",
	"J'ai appelé le service client. On est partis en vacances ensemble.", "À la télé, ils disent de ne pas paniquer. J'étais très calme avant.", "Il fait beau. Je me méfie.", "On a changé l'horloge de la mairie. Maintenant, elle a tort à l'heure."]
# To someone who walks with one of the seven.
const ROBOTS := [
	"Elle fait du 58 ? Il y a des soldes boulevard de la Mer.", "Ma belle-sœur aussi a les yeux qui s'allument. Le soir.", "C'est un déguisement ? Il est réussi. Ne me dites pas.", "J'ai entendu « batterie faible ». C'est l'âge, je connais.",
	"Elle est grande, votre amie. Elle fait du basket ?", "Votre amie a dit bonjour à l'horodateur. Il a répondu.", "Elle a une très bonne posture.", "Bonjour madame. Vous brillez. Non, vraiment : vous brillez.",
	"Elle chauffe un peu, non ? On est bien, à côté.", "Votre amie ne cligne pas. C'est très reposant.", "Elle a quel âge ? Non, pardon. Elle a quelle version ?", "Ce sont ses vraies oreilles ? Non, je demande pour ma fille aînée.",
	"Elle m'a tenu la porte. J'ai la porte dans les mains, maintenant.", "On ne dit rien, hein. On trouve ça un peu bizarre, c'est tout.", "Vous allez bien ensemble. C'est... haut.", "Elle a souri. Ça a fait « clic ». J'ai souri aussi, par politesse."]
# Once they like someone, or not at all.
const WARM := ["Ah, c'est vous ! La journée s'arrange.", "Je parlais de vous à ma mère. En bien. Elle est au Portugal.", "Besoin de quelque chose ? Demandez à la ronde. Et si personne ne peut : à moi.", "Vous êtes la meilleure chose qui soit arrivée à ce trottoir.",
	"Ma personne préférée ! Après moi, mais de peu.", "Vous, je vous prêterais ma voiture. Si j'en avais une. Et si elle roulait.", "J'ai donné votre nom à mon wifi. C'est dire.", "Des gens comme vous, on n'en fait plus. Je crois qu'on n'en a jamais fait."]
const COLD := ["Vous. Je vous ai à l'œil. Au moins un.", "Je n'ai rien à vous dire. Et je pourrais le dire longtemps.", "J'ai un carnet. Vous êtes dedans.", "Reculez. Encore. Encore. Voilà : là-bas, c'est bien."]
# What they say of what was done to them.
const REMEMBERS := {
	"vole": ["On m'a pris mon portefeuille. Il y avait douze euros et ma dignité.", "Depuis qu'on m'a volé, je marche les mains dans les poches. Les vôtres.", "Mes poches sont vides. Vous voulez vérifier ? Encore ?", "Rendez-moi au moins le mouchoir. Il est de famille."],
	"aide": ["Vous m'avez rendu service. Je l'ai raconté à trois personnes, et à un arbre.", "Je n'oublie pas ce que vous avez fait. J'ai mis une alarme.", "Vous êtes sur ma liste. La bonne. Il n'y a que vous dessus.", "J'ai ajouté votre nom à mon testament. Vous avez le parapluie."],
	"renverse": ["Mon dos se souvient de votre pare-chocs.", "La dernière fois qu'on s'est vus, j'étais à l'horizontale.", "Je regarde à gauche, à droite, et si c'est vous.", "J'ai une hanche qui annonce la pluie. Et vos phares."],
	"don": ["Votre billet, je l'ai encadré. Puis dépensé. Puis encadré le ticket.", "Votre billet ? Il va bien. Il a une nouvelle vie, à la boulangerie.", "Vous donnez de l'argent dans la rue ? Ne changez rien. Repassez demain.", "J'ai acheté du pain avec votre billet. Il avait un petit goût de vous."],
	"battu": ["Vous avez gagné notre course. J'avais des chaussures de ville.", "Je m'entraîne. Un jour, je vous dépasserai. Ce sera un lundi.", "Depuis notre course, je prends l'escalier. En descente.", "Vous couriez contre mes genoux. Ils veulent une revanche."],
	"perdu": ["J'ai gagné notre course. Je l'ai fait graver.", "Alors, on a retrouvé son souffle ?", "J'ai gagné. J'y pense le matin, et ça me réveille.", "Battre quelqu'un de votre âge... Tout l'immeuble est au courant."],
	"danse": ["J'ai encore mal au genou de notre danse. C'était beau.", "Depuis qu'on a dansé, les gens me saluent. De loin.", "J'ai refait le pas devant la glace. La glace a applaudi.", "On a dansé. Mon kiné vous remercie. Il s'est acheté un bateau."],
	"moque": ["Votre blague, je l'ai racontée. On ne m'invite plus.", "Je ris encore. À l'intérieur. Très à l'intérieur.", "La personne drôle, c'est vous ? ... Allez-y. J'attends.", "Je l'ai racontée à mon chat. Il vit chez la voisine, maintenant."],
	"accuse": ["Vous avez donné mon nom, à tort. Le journal l'a mal écrit. Merci.", "Pas coupable. C'était écrit sur le papier. En petit.", "Vous m'avez accusé à tort. J'ai adoré. On m'a enfin écouté.", "À mon âge, on n'avoue plus rien. On a trop de choses."],
}
# What they answer, there and then.
const SAYS := {
	"alms": ["Pour moi ? Vous êtes sûr ? Trop tard, je l'ai plié.", "Dix euros ! Je vais enfin finir ma collection de billets de dix.", "Vous avez fait tomber ça. Ah non, c'est un don. Bizarre.", "Merci. Je le rendrai. À quelqu'un d'autre."],
	"work": ["Justement ! Mon cousin cherche quelqu'un de fiable. Vous ferez l'affaire.", "Oui. C'est mal payé, c'est loin, et c'est pressé. Félicitations.", "J'ai entendu parler d'un truc. Si on demande : je n'ai rien entendu.", "Du travail ? Tenez. Moi, je suis à la retraite de celui-là."],
	"no_work": ["Du travail ? Pour vous ? Demandez à quelqu'un qui oublie vite.", "Rien aujourd'hui. Demain non plus. Mais demandez demain.", "J'ai donné votre nom à tout le monde. Ils ont déménagé.", "Je vous ai dit tout ce que je savais. C'était peu, mais c'était tout."],
	"race": ["Jusque là-bas ? Je vous préviens : j'ai fait un trimestre d'athlétisme.", "Une course ? Avec ces chaussures ? ... D'accord. Avec ces chaussures.", "On part à trois ? Moi, je pars à deux.", "J'ai deux genoux neufs. Il faut bien que ça serve."],
	"race_won": ["Bon. Vingt euros. Mais vous avez triché avec vos jambes.", "Vingt euros. Je les avais préparés. On ne sait jamais.", "Vous courez toujours comme ça ? Qui vous poursuit ? Voilà vingt euros.", "Tenez, vingt euros. J'ai couru contre le vent. Vous aussi ? Taisez-vous."],
	"race_lost": ["Voilà. C'était un trimestre intensif.", "J'ai gagné ? J'ai GAGNÉ ! ... Il faut que je m'assoie.", "Je vous avais laissé de l'avance, pourtant. Dans ma tête.", "Soixante ans de sprint. Surtout dans les escaliers."],
	"dance_won": ["D'accord. D'ACCORD. Voilà l'argent, et vous m'apprenez le truc avec les épaules.", "Mes genoux vous saluent. Moi, je boude.", "C'était beau. C'était illégal, par endroits.", "J'ai déjà vu ce pas. En 1987. Il m'avait battu aussi."],
	"dance_lost": ["Et ça, vous savez le faire ? Non. Personne ne sait. C'est une blessure.", "On aurait dit une chaise. Une bonne chaise.", "Vous dansez comme une mise à jour. Bloquée à 99 %.", "Revenez quand vous aurez des hanches. On en vend, maintenant."],
	"theft": ["Au voleur ! ... Enfin, à la personne qui a sa main dans ma poche !", "Hé ! Cette poche est occupée !", "Au voleur ! Rendez-moi mon chewing-gum !", "Au voleur ! ... Ah, ça faisait longtemps."],
	"painted": ["C'était ma chemise blanche !", "Ah ! ... C'est plutôt joli, en fait.", "Je suis une œuvre ? JE SUIS UNE ŒUVRE ?", "Vous paierez le pressing ! Et le miroir !"],
	"hit": ["Aïe ! ... Tiens, ça fait du bien au dos.", "Refaites-le, pour voir ?", "J'avais rendez-vous, moi !", "Je vois des petites étoiles. Elles sont jolies."],
	"scared": ["Hé ! Le trottoir, c'est pour les pieds !", "Au secours ! Enfin, au secours poliment !", "J'ai failli renverser mon café !", "Je vais écrire au Petit Néon !"],
}
# What a player tells them, and how they take it.
const JOKES := ["C'est un robot qui entre dans un bar. Il ressort, c'était une barre.", "Tu connais la différence entre un capitaine et un grille-pain ? Le grille-pain, lui, il lâche quand c'est cuit.",
	"J'ai demandé mon chemin à un horodateur. Il m'a dit : « ça dépend, vous avez combien ? »", "Pourquoi les pigeons ne prennent pas le bus ? Ils n'ont pas l'appoint.", "Mon frigo est parti. Il trouvait que c'était trop froid entre nous.",
	"Un animatronique va chez le médecin. Le médecin dit : « Dites 33. » Il répond : « Tours par minute ? »", "J'ai acheté une horloge parlante. Elle ne parle que d'elle."]
const LAUGHS := ["Ha ! ... Non, attendez. Ha !", "Je la note. Je la raconterai mal.", "Elle est nulle. Encore une.", "Elle est de vous ? Ça se voit. Je l'aime bien.",
	"HA HA ! ... Je ne l'ai pas comprise. HA HA !", "Ha ! Je la ressors ce soir. Je dirai qu'elle est de moi.", "Arrêtez, j'ai mal aux côtes. Aux deux.", "Hé hé. ... Je la connaissais. J'avais oublié la fin."]
const GROANS := ["C'est fini ?", "Je vais faire comme si on n'avait pas parlé.", "Appelez la Brigade. Pas pour les robots.", "Ma pauvre mère riait pour moins que ça. Pas moi.",
	"J'ai ri. À l'intérieur. Il fait noir, à l'intérieur.", "Mon beau-frère la fait mieux. Il est mort.", "Et là, c'est le moment où je ris ? D'accord. Non.", "Parlez plus fort. ... Non, finalement, moins fort."]
# Up to the first stop it is their voice, then they lower it (voices.gd, head): the names could not all be recorded.
const TALES := ["Ne le répétez pas : {ami} {secret}.", "Vous ne le tenez pas de moi. {ami} {secret}.", "Vous voulez du croustillant ? {rival} {secret2}.", "Moi, je ne dis rien. Mais {ami} {secret}."]
const CLOTHES := ["#d94f4f", "#4f7fd9", "#4fae6a", "#e8b84a", "#8a5fc9", "#e88ab4", "#3f4654", "#e6e2d8", "#d97a3a", "#4cb8b8", "#7a5a44", "#a8c94f", "#2f5a4a", "#c9a0d8", "#f0d8b0"]
const HAIRS := ["#2a201c", "#5a3a22", "#8a5a30", "#c9a25a", "#a8a8b0", "#7a2f22", "#2f3a5a", "#d977a8", "#e8e4dc", "#1a1a22"]
const GREY := ["#a8a8b0", "#e8e4dc"]
const SKINS := ["", "", "#e0b08a", "#c08a62", "#9a6a48", "#f0c8a8", "#7a5238"]

static var _kept := {}  # number -> who they are


static func _mix(k: int, salt: int) -> int:
	var x := (k + 1) * 2654435761 + salt * 40503
	x = (x ^ (x >> 15)) * 2246822519 & 0x7fffffff
	return (x ^ (x >> 13)) & 0x7fffffff


static func is_woman(k: int) -> bool:
	return k % 2 == 1


# {k, name, first, woman, body, cloth, hair, skin, size, temper, job, work, home (a number), friend, rival, secret, pace, night, arm}
static func one(k: int) -> Dictionary:
	if _kept.has(k):
		return _kept[k]
	var woman := is_woman(k)
	var first: String = (WOMEN if woman else MEN)[(k / 2) % 40]
	var job: int = _mix(k, 1) % JOBS.size() if k >= JOBS.size() else k
	var temper: int = _mix(k, 2) % TEMPERS.size()
	var c := {"k": k, "first": first, "name": "%s %s" % [first, NAMES[(k * 7 + k / 80) % NAMES.size()]], "woman": woman, "body": "%s-%d" % ["passante" if woman else "passant", _mix(k, 3) % 6 + 1],
		"cloth": CLOTHES[_mix(k, 4) % CLOTHES.size()], "hair": HAIRS[_mix(k, 5) % HAIRS.size()], "skin": SKINS[_mix(k, 6) % SKINS.size()], "size": 0.94 + (_mix(k, 7) % 12) * 0.01, "temper": TEMPERS[temper],
		"temper_name": (TEMPERS_F if woman else TEMPERS)[temper], "job": JOBS[job][1 if woman else 0], "work": job, "home": _mix(k, 8), "door": _mix(k, 9) % 30 + 1, "friend": (k + 37 + _mix(k, 10) % 200) % MANY, "rival": (k + 91 + _mix(k, 11) % 120) % MANY,
		"secret": SECRETS[_mix(k, 12) % SECRETS.size()], "pace": 1.22 + (_mix(k, 13) % 40) * 0.01, "night": _mix(k, 14) % 4 == 0, "arm": ["impulsion", "confettis", "peinture"][_mix(k, 15) % 3] if _mix(k, 16) % 11 == 0 else "",
		"hat": ["", "", "", "", "casquette", "bonnet", "paille", "beret"][_mix(k, 17) % 8], "pitch": (1.12 if woman else 0.78) + (_mix(k, 18) % 30) * 0.01,
		"voice": VOICES[job % 4 + (0 if woman else 4)], "tone": 0.95 + (_mix(k, 19) % 11) * 0.01}
	var old: bool = job % 4 == 3  # as their voice is
	if old != (c.hair in GREY):
		c.hair = GREY[_mix(k, 5) % 2] if old else HAIRS[(HAIRS.find(c.hair) + 1) % HAIRS.size()]
	_kept[k] = c
	return c


# The next one from k on who has one of these voices.
static func with_voice(k: int, voices: Array) -> int:
	while not one(k).voice in voices:
		k = (k + 1) % MANY
	return k


# The day of one: [[hour, place, what they do there, inside?], ...] in order; places: a spot of the town, "home".
# Hours go past 24 for those who go to bed late.
static func plan(k: int, day: int) -> Array:
	var c := one(k)
	var job: Array = JOBS[c.work]
	var late: float = (_mix(k, 20) % 60) / 60.0
	var from: float = job[3]
	var to: float = job[4]
	var out := [[from - 1.4 + late * 0.4, job[2], "idle" if job[5] else ["idle", "phone", "talk"][_mix(k, 21) % 3], job[5]]]
	var rest: bool = _mix(k + day * 7, 22) % 5 == 0  # a day off: they stroll instead
	if rest:
		out = [[8.0 + late * 2.0, _free(k, day, 9.0, 1), "", false], [13.5 + late, _free(k, day, 14.5, 2), "", false]]
		to = 16.5
	elif from <= 11.0 and to >= 15.0 and _mix(k, 23) % 3 > 0:
		out.append([12.0 + late * 0.8, FOOD[_mix(k + day, 24) % FOOD.size()], "talk", false])
		out.append([13.6 + late * 0.6, job[2], "idle", job[5]])
	if to < 22.0:
		out.append([to + late * 0.5, _free(k, day, to + 1.5, 3), "", false])
		if to < 19.0:
			out.append([maxf(to + 2.6, 18.6 + late), _free(k, day, maxf(to + 4.0, 20.0), 4), "", false])
		out.append([maxf((23.6 if c.night else 20.6) + late * 1.6, out[-1][0] + 1.2), "home", "", true])
	else:
		out.append([to + late * 0.3, "home", "", true])
	for e: Array in out:
		if e[2] == "":
			e[2] = "idle"
			for l: Array in LEISURE:
				if l[0] == e[1]:
					e[2] = l[2]
	return out


static func _free(k: int, day: int, at: float, salt: int) -> String:
	for n in 12:
		var l: Array = LEISURE[_mix(k * 5 + day * 3 + n, 30 + salt) % LEISURE.size()]
		if at >= l[3] and at < l[4]:
			return l[0]
	return "home"


# What they are up to: {to, from, since (hours since they set out), do, inside}. day: today's; hour: 0 to 24.
static func now(k: int, day: int, hour: float) -> Dictionary:
	var h := hour
	var d := day
	var p := plan(k, d)
	if h < p[0][0] or h < 5.0 and p[0][0] > 5.0:  # still last night
		h += 24.0
		d -= 1
		p = plan(k, d)
	var last := -1
	for i in p.size():
		if h >= p[i][0]:
			last = i
	if last < 0:
		return {"to": "home", "from": "home", "since": 24.0, "do": "idle", "inside": true, "leg": d * 10}
	return {"to": p[last][1], "from": p[last - 1][1] if last > 0 else "home", "since": h - p[last][0], "do": p[last][2], "inside": p[last][3], "leg": d * 10 + last}


# --- what they say, now ---

# folk: what is remembered of them (story_model.gd, folk()); turn: how many times they were spoken to.
static func line(k: int, folk: Dictionary, turn: int, robots := false) -> String:
	var c := one(k)
	var mood: int = folk.get("mood", 0)
	var did: Array = folk.get("did", [])
	var r := _mix(k * 31 + turn * 17, 40)
	var words: Array = [HELLO[c.temper], [JOBS[c.work][6]], TALES, STREET][(turn + k) % 4]
	if words.size() == 1:  # their trade: one voice for each, the other people who have it speak of the town
		if VOICES[c.work % 8] == c.voice:
			return words[0]
		words = STREET
	if turn % 3 == 0 and not did.is_empty() and REMEMBERS.has(did.back()):
		words = REMEMBERS[did.back()]
	elif mood <= -20:
		words = COLD
	elif robots and r % 3 == 0:
		words = ROBOTS
	elif mood >= 25 and r % 4 == 0:
		words = WARM
	var f := one(c.friend)
	var v := one(c.rival)
	return own(c.voice, words, r / 12).format({"ami": f.name, "secret": f.secret, "rival": v.name, "secret2": v.secret})


# What someone with this voice says of a table (see VOICES).
static func own(voice: String, table: Array, r: int) -> String:
	var step := 8 if table.size() % 8 == 0 else 4
	return table[VOICES.find(voice) % step + step * (r % (table.size() / step))]


# One of their answers (SAYS), or of another table.
static func says(k: int, what: Variant, r := 0) -> String:
	return own(one(k).voice, SAYS[what] if what is String else what, r)


# Do they laugh? Some always do.
static func laughs(k: int, turn: int) -> bool:
	var t: String = one(k).temper
	return t in ["farceur", "bavard", "curieux"] or t != "grognon" and _mix(k + turn * 13, 50) % 2 == 0


# "Marcel Lampion, poissonnier, grognon"
static func title(k: int) -> String:
	var c := one(k)
	return "%s, %s" % [c.name, c.job]


# The number of someone of this trade, for the contracts.
static func who_works(job: int, salt := 0) -> int:
	var found := []
	for k in MANY:
		if one(k).work == job:
			found.append(k)
	return found[salt % found.size()]
