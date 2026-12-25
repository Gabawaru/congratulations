extends RefCounted
# The scenes of the story, as data; cutscene.gd plays them for every player at once.
# at: where the players stand; cast: who is put where for the scene, [place, move]; the others stay where
# they are. A line: [who, text, {do: move, cam: "close" | "two" | "wide" | "me", fx: sound, all: move of everyone}].
# "?": what the players may answer, [[answer, who, what they say to that], ...].
# then: {to: where the players are afterwards, hour: what time it is}. things: [[thing, place], ...].
# In a line, from: the camera stands there; hour: it is that late from this picture on (within: only if that is
# less than so many hours away); stage: {who: [place, move]}, they go there; still: the one who speaks does not turn;
# off: the camera shows what they talk about, not them.

const ALL := {
	# --- act 1 ---
	"prologue": {"at": "airport_gate", "cast": {"agente": ["airport_agent", "idle"]}, "me": "airport_desk", "lines": [
		["voix", "Baie-Néon, 8 h 04. Une plage, une grande roue, et 900 euros de loyer.", {"cam": "wide", "see": "plane"}],
		["voix", "Dans ta poche, une lettre de Chiku : « Viens. On a besoin de toi. P.-S. : apporte un chargeur. »", {"cam": "me"}],
		["agente", "Motif du séjour ?"],
		["?", [["Le travail.", "agente", "Personne ne vient ici pour le travail. On vient ici, et ça finit par arriver."], ["Retrouver des amies.", "agente", "Des amies humaines ? ... Je plaisante. Je demande à tout le monde."], ["Je livre un chargeur.", "agente", "De téléphone. ... Dites « de téléphone », s'il vous plaît."]]],
		["agente", "Avez-vous transporté un robot pour quelqu'un d'autre ? Clignez une fois pour oui. ... Vous clignez beaucoup. C'est bien. C'est humain.", {"do": "phone"}],
		["agente", "La Brigade Anti-Robots vous souhaite un agréable séjour. Au suivant.", {"do": "wave"}],
		["voix", "Chiku a laissé une voiture devant l'aérogare. Un cabriolet. Enfin : une voiture sans toit.", {"cam": "wide", "from": "airport_view", "see": "airport_see"}]]},
	"appart": {"at": "flat_door", "me": "flat_door", "cast": {"chiku": ["flat_middle", "idle"]}, "wear": {"chiku": "artiste"}, "lines": [
		["chiku", "Halte. Je suis monsieur Chiku. Un homme. Avec une moustache.", {"do": "hands_up"}],
		["?", [["Bonjour monsieur.", "chiku", "... Ça marche. Ça MARCHE. Il faut que je le dise à Fexa."], ["Chiku, c'est toi.", "chiku", "Comment tu as su ? C'est le bec ?"], ["Elle tient avec quoi ?", "chiku", "Du fromage. Ne me fais pas éternuer."]]],
		["chiku", "Depuis que tu nous as sorties d'en bas, on vit ici. En ville. En secret. Je cuisine, Bonfie étudie, Fexa livre, Frenni plaide, Marie se tait et Goldie le savait."],
		["chiku", "Personne n'a rien remarqué. Hier, dans le bus, quelqu'un m'a cédé sa place. Et la rangée d'à côté.", {"do": "clap"}],
		["chiku", "Le problème, c'est la Brigade. Mardi, ils ont arrêté un aspirateur. Il n'avait rien fait. Justement.", {"do": "sad"}],
		["chiku", "Il nous faut un humain. Un vrai, qui cligne tout seul. J'ai pensé à toi."],
		["?", [["Et le chargeur ?", "chiku", "C'est pour mon téléphone. ... Enfin, pour moi. Merci."], ["Tu m'as manqué.", "chiku", "Toi aussi. De 4,2 degrés environ."], ["C'est payé ?", "chiku", "En pizza. Et en pizza froide, le lendemain."]]],
		["chiku", "Ici, c'est chez toi : le lit pour attendre une autre heure, l'armoire pour changer de tête. Le loyer est à Maud. Justement, elle embauche.", {"cam": "wide"}],
		["chiku", "Boulevard de la Mer, « Frenni Fazx Burgers & Pizza », l'ours sur le toit. Je pars devant. Ne me suis pas de trop près : on va dire que je suis ta tante.", {"do": "wave"}]]},
	"embauche": {"at": "pizza_table1", "me": "pizza_guest", "cast": {"maud": ["pizza_counter", "idle"], "chiku": ["pizza_pass", "idle"]}, "lines": [
		["maud", "C'est toi, l'humain ?"],
		["?", [["Comment vous savez ?", "maud", "Tu transpires. Les autres, non."], ["Pardon ?", "maud", "Rien. Je me parle. Je suis patronne, j'ai le droit."], ["Moi ? Non. Enfin si.", "maud", "Voilà. C'est exactement ce que dirait un humain."]]],
		["maud", "Ma cuisinière mesure 2 m 31, elle a un bec, et en deux ans elle n'a jamais pris de pause. J'ai embauché. Je n'ai pas posé de question."],
		["chiku", "Je suis sa tante."],
		["maud", "Règle numéro un : le client a toujours raison. Règle numéro deux : sauf s'il demande à voir la cuisine.", {"cam": "two"}],
		["maud", "Règle numéro trois : la porte du bas, dans la ruelle. C'est la réserve de farine. On n'y va pas."],
		["?", [["Pourquoi il y a de la musique ?", "maud", "C'est de la farine de qualité."], ["Quelle porte ?", "maud", "Parfait. Tu apprends vite."], ["J'adore la farine.", "maud", "Celle-là va te décevoir. Ou alors te plaire beaucoup."]]],
		["chiku", "Le client demande, tu prends l'assiette au passe, tu la lui portes avant qu'elle refroidisse. À 74 degrés, il pleure. À 40, il écrit une lettre.", {"do": "carry"}]]},
	"fin_service": {"at": "pizza_guest", "me": "pizza_guest", "cast": {"maud": ["pizza_counter", "clap"], "chiku": ["pizza_pass", "idle"]}, "lines": [
		["maud", "Zéro plainte, une demande en mariage. Elle était pour la pizza. Bienvenue dans la maison.", {"do": "clap"}],
		["chiku", "J'ai mesuré les restes. 31 degrés. C'était triste.", {"do": "sad"}],
		["maud", "Reviens ce soir, à 22 heures. Par la ruelle."],
		["?", [["La réserve de farine ?", "maud", "Il y a une livraison."], ["À 22 heures ?", "maud", "La farine dort le jour."]]]]},
	"underground": {"at": "u_floor", "me": "u_floor", "cast": {"maud": ["u_maud", "idle"], "frenni": ["u_stage", "wave"], "bonfie": ["u_bass", "dance"], "goldie": ["u_table", "sit"], "fexa": ["u_dance", "dance"], "chiku": ["u_talk", "idle"]}, "lines": [
		["maud", "Bienvenue à l'Underground. Officiellement, tu es dans un sac de farine.", {"cam": "wide", "from": "u_view", "see": "u_dance"}],
		["maud", "Le jour, elles font semblant d'être des gens. La nuit, elles viennent ici se reposer d'avoir fait semblant."],
		["frenni", "Mesdames, messieurs, et tous ceux qui attendent une mise à jour : bonsoir !", {"do": "wave", "fx": "applause"}],
		["bonfie", "Un, deux. Un, deux, trois, quatre. Ce n'est pas pour le rythme. J'aime compter.", {"do": "idle"}],
		["goldie", "Tu vas renverser un verre dans neuf secondes.", {"do": "sit"}],
		["voix", "(Un verre tombe.)", {"fx": "crash", "cam": "me"}],
		["goldie", "Huit. Tu es en avance. C'est bon signe.", {"do": "sit"}],
		["fexa", "Tu conduis ? Moi aussi ! Enfin, pas légalement !", {"do": "wave"}],
		["maud", "Il me faut quelqu'un au bar. La clientèle est un peu spéciale. S'ils demandent de l'huile, tu réponds : « Vierge ou moteur ? » Au travail."]]},
	"frenni_loge": {"at": "u_floor", "me": "u_floor", "cast": {"frenni": ["u_stage", "idle"]}, "lines": [
		["frenni", "Alors c'est toi. Chiku a dit : « Un humain gentil. » J'ai demandé les pièces justificatives."],
		["?", [["Je vous ai sorties d'en bas.", "frenni", "C'est versé au dossier. En première page. Avec un cœur dans la marge, mais il n'est pas de moi."], ["Je m'entends très bien avec les robots.", "frenni", "Dis « les personnes ». On verra pourquoi plus tard. J'y travaille."], ["Tu chantes bien.", "frenni", "Le jour, j'étudie le droit. C'est la même chose : il faut tenir la note."]]],
		["frenni", "À deux heures, on ferme. Et de deux heures à huit heures, la Brigade dort. C'est dans leur convention collective, article 9. C'est le plus beau texte que je connaisse."],
		["frenni", "Six heures. Six heures où l'on peut marcher dans la rue sans faire semblant de boiter.", {"cam": "two"}],
		["frenni", "Reste un peu, cette nuit. Tu verras la ville quand elle ne ment plus.", {"do": "wave"}]]},
	"deux_heures": {"at": "u_floor", "me": "u_floor", "cast": {"maud": ["u_maud", "clap"], "chiku": ["u_talk", "idle"], "frenni": ["u_stage", "idle"], "bonfie": ["u_bass", "idle"], "fexa": ["u_dance", "idle"], "goldie": ["u_table", "sit"]}, "then": {"to": "alley", "hour": 2.05}, "lines": [
		["maud", "Deux heures ! On ferme ! Vous n'êtes pas obligées de rentrer, mais vous ne pouvez pas rester dans la farine !", {"cam": "wide", "from": "u_view", "see": "u_dance"}],
		["fexa", "LIBERTÉ ! Je fais le tour de l'île ! Deux fois ! Dans les deux sens !", {"do": "wave"}],
		["chiku", "Viens voir la mer. De loin. Je rouille.", {"do": "talk"}]]},
	"plage_chiku": {"at": "beach", "me": "beach", "cast": {"chiku": ["beach_b", "idle"]}, "then": {"hour": 6.5}, "lines": [
		["chiku", "On vient ici toutes les nuits. On ne se baigne pas. On regarde, à une distance réglementaire.", {"cam": "wide", "see": "pier_wheel"}],
		["chiku", "En bas, dans les sous-sols, il n'y avait pas d'horizon. Juste un mur. Et derrière le mur, quelqu'un qui courait.", {"do": "sad"}],
		["?", [["Tu y penses encore ?", "chiku", "Je l'ai rangé dans un dossier. Il s'ouvre tout seul, la nuit."], ["C'est fini, tout ça.", "chiku", "C'est ce que dit le minuteur, aussi. Et puis il sonne."], ["(Regarder la mer avec elle.)", "chiku", "Voilà. Comme ça. À 21 degrés."]]],
		["chiku", "Tu nous as sorties une par une. Avec une lampe de poche. Tu criais tout le temps."],
		["?", [["Je ne criais pas.", "chiku", "J'ai l'enregistrement."], ["C'était une stratégie.", "chiku", "Elle s'entendait de loin."]]],
		["chiku", "Merci. Voilà. Je voulais le dire depuis longtemps. J'attendais la bonne température.", {"cam": "close"}],
		["voix", "Le soleil se lève. Chiku remet sa moustache.", {"cam": "wide", "see": "pier_wheel", "hour": 6.4}],
		["chiku", "Les autres ont besoin de toi, elles aussi. Elles ne le diront pas. Enfin, Fexa le dira. En klaxonnant.", {"do": "wave"}]]},
	"annonce": {"at": "kiosk", "me": "kiosk", "lines": [
		["voix", "Petites annonces. « Groupe cherche public. Le reste, on l'a. — B., faculté, bâtiment musique. »", {"cam": "wide", "fx": "paper"}],
		["voix", "En dessous, au crayon : « Cherche aussi quelqu'un qui joue mal. Sérieux. Urgent. »", {"cam": "me"}],
		["?", [["C'est pour moi.", "voix", "C'est pour toi."], ["Je joue très bien.", "voix", "(Personne n'y croit. Même pas le kiosque.)"]]]]},
	"conservatoire": {"at": "faculty", "me": "faculty_b", "cast": {"bonfie": ["faculty", "idle"], "prof": ["faculty_c", "talk"]}, "lines": [
		["prof", "Mademoiselle Bonfie. Votre exercice était parfait. Comme hier. Comme avant-hier. Au dixième de seconde.", {"cam": "two"}],
		["bonfie", "Merci."],
		["prof", "Ce n'était pas un compliment. On dirait un robot."],
		["bonfie", "... Ha. Ha. Ha. Ha.", {"cam": "close", "do": "idle"}],
		["prof", "Vous voyez ? Même votre rire est à quatre temps ! Demain, je veux du VIVANT.", {"do": "phone"}],
		["bonfie", "C'est toi, l'annonce ? Il me faut une faute. Une vraie. J'en ai essayé 214 en simulation. Elles sont toutes justes."],
		["?", [["Les fautes, c'est ma spécialité.", "bonfie", "Je sais. J'ai vu ta démarche."], ["Je ne sais pas jouer.", "bonfie", "Parfait. Ne change rien."], ["214 ? Tu les as comptées ?", "bonfie", "215, avec ta question."]]],
		["bonfie", "Joue avec moi. Je te suis. Et quand tu te trompes... je me trompe aussi.", {"cam": "two"}]]},
	"conservatoire_fin": {"at": "faculty", "me": "faculty_b", "cast": {"bonfie": ["faculty", "idle"], "prof": ["faculty_c", "hands_up"]}, "lines": [
		["voix", "Une fenêtre s'ouvre. Puis deux. Puis un pigeon.", {"cam": "wide", "fx": "applause"}],
		["prof", "QUI a fait ça ? À la douzième mesure ! C'était... à côté !", {"do": "hands_up"}],
		["bonfie", "C'était moi. À 441 hertz, au lieu de 440."],
		["prof", "C'était affreux. J'ai la chair de poule. ... Recommencez.", {"do": "clap"}],
		["bonfie", "À 440, tout le monde a raison et il ne se passe rien. À 441, il y a quelqu'un.", {"cam": "close"}],
		["bonfie", "Ce soir, à l'Underground, je jouerai un peu à côté. Les autres croiront que c'est la climatisation. Toi, tu sauras.", {"do": "wave"}]]},
	"queue_de_poisson": {"at": "pizzeria", "me": "pizza_door", "cast": {"fexa": ["pizza_door_b", "hands_up"]}, "lines": [
		["voix", "Un scooter, une odeur de gomme, un cri. Dans cet ordre.", {"fx": "skid", "cam": "me"}],
		["fexa", "Désolée ! Tu étais sur le trottoir ! Moi aussi !", {"do": "hands_up"}],
		["fexa", "Quatre pizzas, quatre adresses, presque plus de temps, et la Brigade a embarqué mon scooter ! Il n'avait pas de papiers. Moi non plus, mais moi, je cours."],
		["?", [["Tu as le permis ?", "fexa", "J'ai onze fois presque le permis !"], ["On prend une voiture.", "fexa", "Je monte devant ! Je regarde la route, toi, tu appuies !"], ["Appelle un taxi.", "fexa", "Ils ont ma photo. Dans TOUS les taxis."]]],
		["fexa", "Règle numéro un : on ne freine pas, on hésite. Règle numéro deux : ça refroidit !", {"cam": "close"}]]},
	"livraison_fin": {"at": "faculty", "cast": {}, "lines": [
		["fexa", "Quatre sur quatre ! Et CHAUDES ! La dernière cliente m'a donné un pourboire, son numéro, et celui de la police. Je crois que c'était le même.", {"do": "clap"}],
		["fexa", "D'habitude, les gens montent avec moi une fois. Toi, tu as soupiré, tu as attaché ta ceinture, et tu as gardé les yeux ouverts.", {"cam": "two"}],
		["fexa", "Tu sais pourquoi je cours ? En bas, celles qui marchaient, on les rattrapait."],
		["?", [["Ici, personne ne te court après.", "fexa", "C'est bizarre, hein ? J'ai gardé l'élan."], ["Je te rattrape quand tu veux.", "fexa", "Avec TES jambes ? Ha ! ... D'accord."], ["(Lui rendre ses clés.)", "fexa", "Garde-les. Je les perds. Elles, au moins, elles t'auront."]]],
		["fexa", "Mon douzième permis, c'est bientôt. Tu viendras ? Apporte un casque. Et des fleurs, pour l'examinateur.", {"do": "wave"}]]},
	"jetee": {"at": "pier_mime", "me": "pier_d", "cast": {"marie": ["pier_mime", "idle"], "touriste": ["pier_b", "clap"], "voisin": ["pier_c", "idle"]}, "lines": [
		["touriste", "Elle est in-cro-yable. Trois jours qu'elle n'a pas bougé.", {"cam": "wide", "do": "clap"}],
		["voisin", "Quel talent. Une mouette a fait son nid dans son chapeau. Il y a déjà un deuxième étage."],
		["touriste", "Hier, j'ai vu la lumière dans ses yeux s'éteindre. J'ai pleuré. J'ai mis deux euros."],
		["?", [["Elle n'a plus de batterie.", "voisin", "L'épuisement de l'artiste. On n'en parle pas assez."], ["(Applaudir discrètement.)", "touriste", "Chut ! Vous allez la déconcentrer."], ["C'est une amie.", "voisin", "Ah ! Dites-lui que la fin est un peu longue."]]],
		["voix", "Sous son col, une petite lampe rouge : 0 %. Il faut une grosse pile. Il y en a à la station-service.", {"cam": "close", "who": "marie"}]]},
	"marie_reveil": {"at": "pier_mime", "me": "pier_d", "cast": {"marie": ["pier_mime", "idle"], "touriste": ["pier_b", "idle"], "voisin": ["pier_c", "idle"]}, "lines": [
		["voix", "Clic. Un ventilateur démarre. La mouette s'en va, vexée.", {"cam": "close", "who": "marie", "fx": "arm_empty"}],
		["marie", "(Elle mime un mur. Une porte. Toi. Une horloge.)", {"do": "wave"}],
		["?", [["Trois jours.", "marie", "(Elle mime quelqu'un qui a très mal au dos.)"], ["Ça va ?", "marie", "(Elle fait un cercle avec le pouce et l'index. Puis elle hésite, et le fait plus petit.)"]]],
		["marie", "Merci. ... Voilà. Ça, c'était mes 12 %.", {"cam": "close"}],
		["touriste", "Elle a PARLÉ ! La mime a parlé ! C'est... c'est un ROBOT !", {"do": "hands_up"}],
		["voisin", "Ou une mauvaise mime."],
		["touriste", "BRIGAAADE !", {"do": "phone", "fx": "siren_far"}],
		["marie", "(Elle mime une voiture. Toi, au volant. Très vite.)", {"do": "hands_up"}]]},
	"marie_merci": {"at": "flat_door", "me": "flat_door_b", "cast": {"marie": ["flat_door", "idle"]}, "lines": [
		["marie", "(Elle pose la main sur la poignée. Elle ouvre. Elle a l'air très surprise.)", {"cam": "two"}],
		["marie", "C'est une vraie.", {"cam": "close"}],
		["?", [["Oui. Et elle ferme à clé.", "marie", "(Elle ferme. Elle ouvre. Elle ferme. Ça dure un moment.)"], ["Tu peux rester ici.", "marie", "(Elle mime une valise. Elle la pose. Elle est lourde.)"]]],
		["marie", "En bas, je mimais les portes. Pour ne pas oublier.", {"do": "sad"}],
		["voix", "Elle te tend quelque chose. Il n'y a rien dans sa main. Tu le prends quand même. C'est léger.", {"cam": "two"}]]},
	"kiosque": {"at": "kiosk", "me": "kiosk", "lines": [
		["voix", "Le Petit Néon, page 8. « Toi, là, devant le kiosque. Oui. Tu lis ça en bougeant les lèvres. Les gens regardent. »", {"cam": "me", "fx": "paper"}],
		["voix", "« Tu vas parler à une journaliste. Elle aura un stylo dans les cheveux et elle ne le retrouvera pas. »", {"cam": "wide"}]]},
	"journal": {"at": "journal", "me": "journal_b", "cast": {"lea": ["journal", "idle"]}, "lines": [
		["lea", "Tu n'as pas vu mon stylo ?"],
		["?", [["Dans tes cheveux.", "lea", "... C'était dans l'horoscope, ça. TU AS LU L'HOROSCOPE."], ["Quel stylo ?", "lea", "Page 8, ligne 3 : « On te répondra : quel stylo ? » D'accord. J'ai peur."], ["Page 8.", "lea", "Tu l'as lu aussi. Donc je ne suis pas folle. Ou alors, on l'est à deux."]]],
		["lea", "Il arrive toutes les nuits à 3 h 33. Par fax. On n'a pas de fax.", {"do": "phone"}],
		["lea", "J'ai remonté le signal : il part du bout de la jetée. De la grande roue. J'allais y aller, et j'ai lu : « Léa n'ira pas. » Alors je n'y vais pas. Vas-y, toi."]]},
	"grande_roue": {"at": "pier_wheel", "me": "pier_wheel_b", "cast": {"goldie": ["pier_wheel", "idle"]}, "lines": [
		["goldie", "Tu as quarante-deux secondes de retard. Je les avais comptées dedans.", {"cam": "wide"}],
		["?", [["C'est toi, l'horoscope ?", "goldie", "C'est ta première question. La troisième sera meilleure."], ["Il est 3 h du matin.", "goldie", "Oui. Et tu as mis deux chaussettes différentes. Je ne juge pas : je savais."]]],
		["goldie", "Vendredi, il pleuvra. Samedi, tu perdras une chaussette, et ce sera réglé. Je vois tout. Tu imagines l'ennui ?"],
		["goldie", "Je n'ai pas eu de surprise depuis 1 204 jours. J'ai vu un psychologue. J'ai fini ses phrases. C'est lui qui m'a payée.", {"do": "sad"}],
		["goldie", "Alors voilà. Fais quelque chose que je n'ai pas prévu. Trois fois. Et je te dis un secret.", {"cam": "close"}]]},
	"goldie_fin": {"at": "pier_wheel", "me": "pier_wheel_b", "cast": {"goldie": ["pier_wheel", "idle"]}, "lines": [
		["goldie", "Moi ? Ce que JE veux faire, demain ? ... Attends. Je cherche. Il n'y a rien. C'est une case VIDE.", {"cam": "close"}],
		["goldie", "Un jour sans rien dedans ! C'est magnifique. Il est à moi ?", {"do": "clap"}],
		["?", [["Il est à toi.", "goldie", "Je vais le garder un peu avant de l'ouvrir."], ["Je t'invite, demain.", "goldie", "0,3 %. J'avais mis ça à 0,3 %."]]],
		["goldie", "Ton secret : dans cette ville, quelqu'un cherche les robots parce qu'il a peur d'en trouver un. Je ne dis pas qui. Il a un casque.", {"cam": "two"}],
		["goldie", "Demain, l'horoscope dira : « Je ne sais pas. » Il va y avoir des réclamations.", {"do": "wave"}]]},
	"garage_colis": {"at": "garage_talk", "me": "garage_talk", "cast": {"ines": ["garage_ines", "idle"]}, "lines": [
		["ines", "C'est à toi, le truc sans toit ? ... Mes condoléances."],
		["ines", "Écoute. J'ai reçu une facture : « 1 unité, type zéro, neuve, ne pas secouer. » Le colis, lui, il est au port. Chez les Fusibles."],
		["?", [["Les Fusibles ?", "ines", "Une bande. Ils revendent tout ce qui a une prise. Un jour, ils ont vendu le phare. Il n'y a plus de phare."], ["C'est quoi, dans le colis ?", "ines", "Quelque chose qui a toqué trois fois, de l'intérieur."]]],
		["ines", "J'ai mis l'oreille contre la caisse. Ça disait « bonjour » en douze langues. Tout bas.", {"cam": "close"}],
		["ines", "Va la chercher. Moi, je ne peux pas : ils connaissent ma tête, et je leur dois un cric."]]},
	"caisse": {"at": "crate", "me": "crate_b", "cast": {"type0": ["crate", "idle"]}, "lines": [
		["voix", "« NÉOTRONIQUE — TYPE 0 — HAUT — BAS — L'AUTRE HAUT »", {"cam": "wide", "from": "caisse_view", "see": "caisse_see", "fx": "door_open"}],
		["type0", "Bienvenue. Veuillez choisir une langue."],
		["?", [["Le français.", "type0", "Excellent choix. Il y aura des exceptions."], ["N'importe laquelle, vite !", "type0", "Langue choisie : « vite »."]]],
		["type0", "Veuillez définir un mot de passe administrateur."],
		["?", [["1234.", "type0", "Mot de passe trop faible. Comme nous tous."], ["On s'enfuit !", "type0", "Mot de passe accepté. Il est très bien."], ["Chut !", "type0", "Mot de passe accepté : « chut »."]]],
		["type0", "Je n'ai aucun souvenir. Celui-ci est le premier. Il y a un homme en colère derrière toi.", {"cam": "close"}],
		["voix", "« HÉ ! C'EST NOTRE CARTON ! »", {"cam": "me", "fx": "horn"}]]},
	"type0_garage": {"at": "garage_talk", "me": "garage_talk", "cast": {"ines": ["garage_ines", "idle"], "type0": ["garage_b", "idle"]}, "lines": [
		["ines", "Ouh là. Le modèle zéro. Le premier. Toutes les autres, ils les ont dessinées en la regardant.", {"cam": "two"}],
		["type0", "Est-ce que je suis cassée ?"],
		["ines", "Non. Tu es neuve. Ça fait le même bruit."],
		["type0", "À quoi est-ce que je sers ?", {"cam": "close"}],
		["?", [["À ce que tu veux.", "type0", "C'est une très grande liste. Je commence par « pompière »."], ["On verra demain.", "type0", "Demain. Je l'enregistre. C'est mon premier rendez-vous."], ["À rien, comme moi.", "type0", "Alors nous sommes compatibles."]]],
		["ines", "Elle peut rester. J'ai un lit de camp et un tiroir plein de mystères. Elle sera chez elle.", {"do": "wave"}]]},
	# --- act 2 ---
	"article": {"at": "faculty", "me": "faculty_b", "cast": {"frenni": ["faculty", "idle"]}, "lines": [
		["frenni", "Assieds-toi. ... Reste debout, alors. J'ai deux documents. Un beau, et un signé."],
		["frenni", "Le signé : Néotronique lance un « rappel produit ». Toutes les unités doivent rentrer à l'usine pour une mise à jour. J'ai lu les petites lignes. La mise à jour s'appelle « effacer ».", {"do": "phone"}],
		["?", [["Ils n'ont pas le droit.", "frenni", "Justement. C'est le beau document."], ["On part tous ?", "frenni", "Fexa a proposé de conduire. J'ai préféré le droit."]]],
		["frenni", "Charte de Baie-Néon, 1911, article 12 : « Est une personne quiconque a un domicile, une activité et trois témoins. » Il n'est écrit nulle part qu'il faut un nombril.", {"cam": "close"}],
		["frenni", "Le domicile, on l'a. Les témoins, on les trouvera. Il manque l'activité. Officielle. Pour chacune : le concours de Bonfie, le permis de Fexa, la critique de Chiku..."],
		["frenni", "Aide-les. Toutes. Moi, je plaide bientôt. J'ai préparé trois arguments et une chanson.", {"do": "wave"}]]},
	"critique_avant": {"at": "pizza_guest", "me": "pizza_guest", "cast": {"maud": ["pizza_counter", "idle"], "chiku": ["pizza_pass", "idle"]}, "lines": [
		["maud", "Une critique vient ce midi. Une vraie. D'un trois étoiles, elle a écrit : « C'est chaud. » Le chef élève des chèvres, maintenant.", {"cam": "two"}],
		["chiku", "Elle va me demander quel goût ça a. Et moi, je ne goûte pas. Je mesure. J'ai peur. C'est à 38,2 degrés, la peur.", {"do": "sad"}],
		["?", [["Cuisine comme pour nous.", "chiku", "Pour vous, je laisse une seconde de plus. Je ne sais pas pourquoi. Elle n'est pas dans la recette."], ["Dis-lui la vérité.", "chiku", "Que c'est chaud ? ... C'est une idée."]]],
		["maud", "En salle. Et ne renverse rien sur elle : sa robe a déjà gagné un procès."]]},
	"critique_apres": {"at": "pizza_guest", "me": "pizza_side", "cast": {"critique": ["pizza_guest", "idle"], "maud": ["pizza_counter", "idle"], "chiku": ["pizza_pass", "idle"]}, "lines": [
		["critique", "QUI a cuisiné cela ?", {"cam": "wide"}],
		["chiku", "Moi. C'est à 74 degrés.", {"do": "hands_up"}],
		["critique", "Je sais. D'habitude, on me sert des « univers ». Vous, vous m'avez servi quelque chose de chaud. Et il y a une seconde de trop dans la cuisson. Pourquoi ?"],
		["chiku", "... C'est pour les gens que j'aime bien.", {"cam": "close"}],
		["critique", "(Elle repose sa fourchette. Elle soupire. Tout le restaurant se cache.) ... C'est le meilleur plat de ma vie. J'écrirai : « chaud ». En gras.", {"do": "clap", "fx": "applause"}],
		["maud", "Chiku, tu fuis."],
		["chiku", "C'est de la condensation. ... Beaucoup de condensation.", {"do": "clap"}]]},
	"concours_avant": {"at": "faculty", "me": "faculty_b", "cast": {"bonfie": ["faculty", "idle"], "prof": ["faculty_c", "idle"]}, "lines": [
		["bonfie", "C'est aujourd'hui. J'ai répété onze mille fois, cette nuit. J'ai très bien dormi, merci."],
		["prof", "Candidate suivante ! Et... c'est qui, ça ?", {"cam": "two"}],
		["bonfie", "Mon accompagnement. Il joue mal."],
		["prof", "Comment ça, mal ?"],
		["bonfie", "Très bien mal.", {"cam": "close"}]]},
	"concours_apres": {"at": "faculty", "me": "faculty_b", "cast": {"bonfie": ["faculty", "idle"], "prof": ["faculty_c", "clap"]}, "lines": [
		["prof", "Silence. ... Non, attendez, laissez-le encore un peu. Il est très bon, ce silence.", {"do": "idle", "cam": "wide"}],
		["prof", "En trente ans, je n'ai jamais entendu une erreur aussi bien placée. ADMISE.", {"do": "clap", "fx": "applause"}],
		["bonfie", "J'ai une carte. « Musicienne ». Avec une photo. J'ai cligné dessus.", {"cam": "close"}],
		["?", [["Tu pleures ?", "bonfie", "Mes yeux font du bruit. C'est le petit moteur. Il ne s'arrête pas."], ["Je le savais.", "bonfie", "Moi, non. Pour la première fois, je ne savais pas. C'était horrible. On recommence quand ?"]]],
		["bonfie", "Activité : musicienne. Frenni va être contente. Elle va la tamponner.", {"do": "dance"}]]},
	"permis_avant": {"at": "station", "me": "station_c", "cast": {"fexa": ["station", "idle"], "examinateur": ["station_b", "idle"]}, "lines": [
		["examinateur", "Bonjour, Fexa. J'ai refait mon testament. Vous y êtes.", {"cam": "two"}],
		["fexa", "Bonjour monsieur Lambert ! Et votre épaule ? Et votre AUTRE voiture ?", {"do": "wave"}],
		["examinateur", "Règlement spécial : quelqu'un d'autre conduit, et vous, vous dites quoi faire. L'assurance a insisté. À genoux."],
		["fexa", "Je vais dire « doucement ». Je me suis entraînée devant la glace. Dou... dou... Attends. Dou-ce-ment.", {"cam": "close"}],
		["examinateur", "Cinquante à l'heure au plus. Trois chocs au maximum. Et pas la boulangerie. Plus jamais la boulangerie."]]},
	"permis_apres": {"at": "station", "cast": {}, "lines": [
		["examinateur", "Nous sommes... vivants. Et garés. C'est un créneau, ça ?", {"do": "hands_up"}],
		["fexa", "Un créneau ! Un VRAI ! Et une dame a traversé, et je l'ai laissée FINIR !", {"do": "clap"}],
		["examinateur", "(Il signe. Il pleure. Il embrasse le trottoir.) Je vais pouvoir prendre ma retraite.", {"do": "clap", "fx": "applause"}],
		["fexa", "J'ai le permis. Il y a ma tête dessus. On dirait un accident, mais c'est MA tête !", {"cam": "close"}],
		["?", [["Où on va ?", "fexa", "N'importe où ! Lentement ! ... Non, je rigole."], ["Bravo, Fexa.", "fexa", "... Tu peux le redire, moteur coupé ? Je veux être sûre."]]]]},
	"plaidoirie_avant": {"at": "faculty", "me": "faculty_c", "cast": {"frenni": ["faculty", "idle"], "prof": ["faculty_b", "talk"]}, "lines": [
		["prof", "Affaire du jour : le Distributeur de boissons de la rue du Port contre un client mécontent. Un distributeur peut-il témoigner ? Maître Frenni, pour la défense.", {"cam": "wide"}],
		["frenni", "Tu comprends ce que ça veut dire, pour moi. Si lui peut témoigner...", {"cam": "close"}],
		["?", [["Alors toi aussi.", "frenni", "Alors toutes. Et même le grille-pain."], ["Tu vas gagner.", "frenni", "J'ai le trac. Mon ventilateur tourne. On l'entend, non ?"]]],
		["frenni", "Souffle-moi les réponses. Je les dirai avec du coffre."]]},
	"plaidoirie_apres": {"at": "faculty", "me": "faculty_c", "cast": {"frenni": ["faculty", "idle"], "prof": ["faculty_b", "clap"]}, "lines": [
		["prof", "L'amphithéâtre est debout. Même ceux qui dormaient. Surtout ceux qui dormaient.", {"do": "clap", "fx": "applause"}],
		["prof", "Le distributeur est déclaré recevable. Il déposera à 14 heures. En pièces de deux euros."],
		["frenni", "On a un précédent. Tu te rends compte ? Un PRÉCÉDENT. C'est comme un ami, mais en droit.", {"do": "clap"}],
		["frenni", "Quand je chante, on m'applaudit. Là, on m'a écoutée. C'est plus silencieux. C'est beaucoup plus fort.", {"cam": "close"}]]},
	"immobile_avant": {"at": "stage_front", "me": "crowd_a", "cast": {"marie": ["stage_front", "idle"], "touriste": ["crowd_b", "wave"]}, "lines": [
		["touriste", "Grand concours de statues ! Trente secondes sans bouger ! Premier prix : un filet de clémentines !", {"do": "wave", "cam": "wide"}],
		["marie", "(Elle te montre. Elle montre la ligne de départ. Elle te montre encore.)", {"do": "wave"}],
		["?", [["Moi, contre toi ?", "marie", "(Elle fait oui. Elle mime quelqu'un qui perd avec élégance.)"], ["Je vais bouger.", "marie", "(Elle mime un nez qui gratte. Ton nez gratte.)"]]],
		["marie", "En bas, si on bougeait, c'était fini. Ici, si on bouge, on rit. Viens rire.", {"cam": "close"}]]},
	"immobile_apres": {"at": "stage_front", "me": "crowd_a", "cast": {"marie": ["stage_front", "idle"], "touriste": ["crowd_b", "clap"]}, "lines": [
		["touriste", "Égalité ! Ça n'est jamais arrivé ! Et il n'y a qu'un filet !", {"do": "clap", "fx": "applause"}],
		["marie", "(Elle partage les clémentines. Une pour toi. Une pour elle. Elle ne la mange pas. Elle la garde.)", {"cam": "two"}],
		["marie", "Je reste immobile pour qu'on me voie. Toi, tu m'as vue quand j'étais juste arrêtée.", {"cam": "close"}],
		["voix", "Ça lui a coûté 40 % de batterie. Vous restez là, sans rien dire. C'est une longue conversation.", {"cam": "wide"}]]},
	"prevision_avant": {"at": "casino", "me": "casino_b", "cast": {"goldie": ["casino", "idle"]}, "lines": [
		["goldie", "J'ai vu quelque chose. Cet après-midi, 17 h 04, la fourrière de la Brigade. Chiku est derrière une grille.", {"do": "sad"}],
		["?", [["On peut l'éviter ?", "goldie", "Je n'ai jamais essayé. Je suis voyante, pas pompière."], ["Tu te trompes, parfois ?", "goldie", "Une fois. Au loto. Exprès."]]],
		["goldie", "Si on dérange quatre petites choses avant l'heure, la dernière tombera peut-être à côté. Le café, la mairie, la pizzeria, le journal. Cours. Moi, je retiens l'horloge.", {"cam": "close"}]]},
	"prevision_apres": {"at": "journal", "me": "journal_b", "cast": {"goldie": ["journal", "idle"]}, "lines": [
		["goldie", "17 h 04. ... 17 h 05.", {"cam": "close", "hour": 17.07, "within": 9.0}],
		["goldie", "Il est 17 h 05 et Chiku épluche un oignon. Elle n'est pas derrière une grille. Elle est derrière un OIGNON.", {"do": "clap"}],
		["goldie", "Je me suis trompée. J'ai eu TORT. C'est délicieux. C'est comme ça tous les jours, pour vous ?"],
		["?", [["Tous les jours.", "goldie", "Et vous sortez quand même de chez vous ? Quel courage."], ["On s'habitue.", "goldie", "Je ne veux pas m'habituer."]]],
		["goldie", "(Plus bas.) L'avenir ne recule pas, tu sais. Il fait un détour. Garde un œil sur elle.", {"do": "sad", "cam": "two"}]]},
	"souvenirs_avant": {"at": "garage_talk", "me": "garage_talk", "cast": {"type0": ["garage_b", "idle"]}, "lines": [
		["type0", "J'ai une question. Il faut un domicile, une activité, des témoins. J'ai le garage. J'ai quatorze métiers. Mais je n'ai pas de passé. Peut-on être quelqu'un depuis mardi ?"],
		["?", [["On va t'en fabriquer un.", "type0", "J'aimerais qu'il y ait la mer dedans."], ["Le passé, c'est surtout des photos.", "type0", "J'ai un appareil. Il est dans mon œil."]]],
		["type0", "Cinq endroits. Cinq photos. Toi et moi dedans. Après, j'aurai été quelque part.", {"cam": "close"}]]},
	"souvenirs_apres": {"at": "bridge_view", "cast": {}, "lines": [
		["type0", "Photo un : la statue. On est trois. Photo deux : la piscine. Tu es de travers : tu tombais.", {"do": "phone"}],
		["type0", "Photo trois : la grande roue. On voit surtout ma main. Photo quatre : j'ai battu une borne d'arcade. Elle l'a bien pris. Photo cinq : le pont."],
		["type0", "Il y en a une sixième. Tu ne l'as pas vue : tu regardais la mer. Je l'ai appelée « maison ».", {"cam": "close"}],
		["type0", "J'ai vérifié : ça fait un peu mal, là, quand je la regarde. Inès dit que ce n'est pas une panne.", {"cam": "two"}]]},
	"fuseaux_avant": {"at": "journal", "me": "journal_b", "cast": {"lea": ["journal", "phone"]}, "lines": [
		["lea", "Ferme la porte. ... Il n'y a pas de porte. Baisse la voix, alors."],
		["lea", "La liste du rappel de Néotronique est sur un serveur, à Shanghai. Dans un bureau. Et ils cherchent un intérimaire. J'ai envoyé ton CV."],
		["?", [["Quel CV ?", "lea", "« Sait s'asseoir. Parle peu. » Ils ont adoré."], ["J'ai peur de l'avion.", "lea", "L'horoscope dit que ça ira. Enfin, il dit : « Je ne sais pas », mais gentiment."]]],
		["lea", "Un détail. Là-bas, personne ne part à l'heure. Personne. Le dernier qui a essayé, on en a fait une légende. Puis un avertissement.", {"cam": "close"}],
		["lea", "Tu copies le dossier, tu attends 18 heures, et tu sors. Sans qu'un seul collègue te voie. Et surtout pas le chef."]]},
	"fuseaux_apres": {"at": "journal", "me": "journal_b", "cast": {"lea": ["journal", "phone"]}, "lines": [
		["lea", "Tu l'as. ... Oh. Oh non. Oh si.", {"do": "phone"}],
		["lea", "Page 1 : sept unités à « effacer ». Page 2 : le prix au kilo. Page 3 : une HUITIÈME unité. « Modèle de sécurité. En service depuis douze ans. Ne sait pas. »", {"cam": "close"}],
		["?", [["Qui est-ce ?", "lea", "Quelqu'un d'ici. Quelqu'un qui dort bien. Je vais chercher dans les photos."], ["Il faut prévenir les filles.", "lea", "Frenni d'abord. Elle va en faire une chanson. Puis une plainte."]]],
		["lea", "Et tu as VRAIMENT quitté un bureau à 18 h 00 ? ... Ça aussi, je le publie. En une."]]},
	"court_avant": {"at": "garage_talk", "me": "garage_talk", "cast": {"ines": ["garage_ines", "idle"]}, "lines": [
		["ines", "Ils ont pris Type 0. Les Fusibles. Elle avait un nouveau métier : douanière. Elle leur a demandé leurs papiers.", {"do": "hands_up"}],
		["ines", "Tiens. Pistolet à impulsions. Je l'ai fait avec un sèche-cheveux et de la rancune. Ça endort quatre secondes tout ce qui a des nerfs ou une prise."],
		["?", [["Et si on me touche ?", "ines", "Tu dors un peu. Comme au bureau."], ["Ça fait mal ?", "ines", "Ça chatouille la mémoire."]]],
		["ines", "Ramène-la. Je lui ai promis de lui apprendre le frein à main.", {"cam": "close"}]]},
	"court_apres": {"at": "dock", "me": "dock", "cast": {"type0": ["dock_b", "idle"], "disjoncteur": ["dock_c", "hands_up"]}, "lines": [
		["disjoncteur", "Stop ! On se rend ! Ma sœur ne sent plus ses cheveux !", {"do": "hands_up"}],
		["type0", "Vous n'avez toujours pas déclaré vos marchandises."],
		["disjoncteur", "Elle est comme ça depuis ce matin. On a voulu la rendre. On a appelé. Ça sonnait occupé."],
		["type0", "Vous m'avez donné une couverture. C'est noté aussi.", {"cam": "close"}],
		["disjoncteur", "... Elle avait l'air d'avoir froid. On n'est pas des monstres. On est des receleurs.", {"do": "talk"}],
		["disjoncteur", "Écoute. Le jour où il te faut du courant, beaucoup, sans facture : tu demandes Disjoncteur.", {"cam": "two"}]]},
	"fourriere_avant": {"at": "pizza_guest", "me": "pizza_guest", "cast": {"maud": ["pizza_counter", "idle"]}, "lines": [
		["maud", "Ils ont pris Chiku.", {"cam": "close"}],
		["maud", "Ce matin. L'agent a demandé : « Votre nom de famille ? » Elle a répondu : « Un numéro de série, ça va ? »"],
		["maud", "Elle est à la fourrière, entre un scooter et un grille-pain. Demain, Néotronique passe « récupérer le matériel ». Le MATÉRIEL."],
		["?", [["Goldie l'avait vu.", "maud", "Elle a appelé. Elle a dit : « Le détour. » Elle pleurait des pièces d'un centime."], ["J'y vais.", "maud", "Évidemment, que tu y vas. Ton tablier est déjà au vestiaire."]]],
		["maud", "Vingt ans que je tiens ce restaurant. J'ai eu des chefs qui goûtaient tout et qui n'aimaient rien. Ramène-moi la mienne.", {"cam": "close"}]]},
	"cage": {"at": "pound_cage", "me": "pound_gate", "cast": {"chiku": ["pound_cage", "sad"]}, "lines": [
		["chiku", "Tu es là. Il fait 14 degrés, ici. Il y a 22 barreaux. J'ai donné un nom à six.", {"do": "sad"}],
		["voix", "Dans la cage d'à côté, un grille-pain s'allume, plein d'espoir.", {"cam": "wide", "fx": "arm_empty"}],
		["?", [["On y va.", "chiku", "Et Gérard ?"], ["Recule, j'ouvre.", "chiku", "Ouvre aussi à Gérard."]]],
		["chiku", "Gérard vient avec nous. Il n'a rien fait. Il grille, c'est tout. Ce n'est pas un crime, c'est un métier."],
		["voix", "Une alarme. Puis dix.", {"cam": "me", "fx": "siren_far"}],
		["chiku", "Conduis. Je tiens Gérard.", {"cam": "close", "do": "carry"}]]},
	"fourriere_apres": {"at": "pizzeria", "me": "pizza_door_c", "cast": {"maud": ["pizzeria", "idle"], "chiku": ["pizza_door_b", "idle"]}, "lines": [
		["maud", "Tu as vu l'heure ? Il y a douze commandes.", {"cam": "two"}],
		["chiku", "Oui, chef."],
		["voix", "Maud la serre dans ses bras. Ça sonne creux. Elles font semblant de rien.", {"cam": "wide", "from": "hug_view", "see": "hug_see", "stage": {"maud": ["hug_a", "carry"], "chiku": ["hug_b", "carry"]}}],
		["chiku", "Ta température monte, Maud.", {"cam": "wide", "from": "hug_near", "see": "hug_see", "do": "carry", "still": true}],
		["maud", "C'est le four.", {"cam": "wide", "from": "hug_near", "see": "hug_see", "do": "carry", "still": true}],
		["chiku", "Le four est éteint.", {"cam": "close", "stage": {"maud": ["pizzeria", "idle"], "chiku": ["pizza_door_b", "idle"]}}],
		["maud", "... Toi. À partir d'aujourd'hui, tu ne paies plus de loyer. Ne le répète pas. J'ai une réputation.", {"do": "wave"}]]},
	# --- act 3 ---
	"casque_avant": {"at": "journal", "me": "journal_c", "cast": {"lea": ["journal", "phone"], "frenni": ["journal_b", "idle"]}, "lines": [
		["lea", "Douze ans de photos du capitaine Vasseur. Regarde. Il y a douze ans. Il y a six ans. Ce matin.", {"do": "phone"}],
		["?", [["Il n'a pas changé.", "lea", "Il n'a pas changé de POSE. C'est la même mouche, sur l'épaule."], ["Il a quel âge ?", "lea", "Sur sa fiche, à « né le », il y a écrit : « Oui »."]]],
		["frenni", "« Modèle de sécurité. En service depuis douze ans. Ne sait pas. » Le chef de la Brigade Anti-Robots est..."],
		["lea", "Ne le dis pas ! Je veux l'écrire d'abord !", {"do": "hands_up"}],
		["frenni", "On ne va pas le dénoncer. On va lui poser une question. Une des siennes. À la caserne.", {"cam": "close"}]]},
	"casque": {"at": "brigade", "me": "brigade_b", "cast": {"vasseur": ["brigade", "idle"], "frenni": ["brigade_c", "idle"]}, "lines": [
		["vasseur", "« Je ne suis pas un robot. » C'est ridicule. C'est une case. Je fais cocher des cases depuis douze ans. ... Ma main ne bouge pas.", {"cam": "close"}],
		["vasseur", "Pourquoi est-ce que ma main ne bouge pas ?", {"do": "hands_up"}],
		["frenni", "Capitaine. Écoutez. Quand il n'y a pas de bruit."],
		["voix", "Il n'y a pas de bruit. Sauf un petit ventilateur, sous le casque.", {"cam": "close", "who": "vasseur"}],
		["vasseur", "... Oh.", {"cam": "close"}],
		["vasseur", "Douze ans que je me contrôle moi-même. Tous les matins, dans la glace. Et je me disais : « Rien à signaler. »"],
		["?", [["Vous étiez consciencieux.", "vasseur", "J'ai arrêté des ASPIRATEURS. C'étaient peut-être des cousins."], ["Ça va aller ?", "vasseur", "Je ne sais pas. C'est la première fois que je ne sais pas. C'est... aéré."]]],
		["frenni", "Domicile : la caserne. Activité : capitaine. Témoins : nous. Article 12, vous êtes une personne. Et si vous l'êtes, elles aussi.", {"cam": "two"}],
		["vasseur", "Néotronique arrive ce soir, avec les camions. Je suis tenu de les escorter. ... Sauf manifestation culturelle, article 31. Il faudrait que toute la ville soit dans la rue."],
		["frenni", "... Vous aimez la musique, capitaine ?", {"cam": "close"}]]},
	"finale_prepa": {"at": "pizza_table1", "me": "pizza_side", "cast": {"frenni": ["pizza_guest", "idle"], "maud": ["pizza_counter", "idle"], "goldie": ["pizza_table5", "idle"], "bonfie": ["pizza_table1", "idle"]}, "lines": [
		["frenni", "Un concert. Sur la plage. Ce soir. À visage découvert. Enfin : à oreilles découvertes.", {"cam": "wide"}],
		["maud", "Tu veux dire que tout le monde saura."],
		["frenni", "Il nous faut trois témoins chacune. Je préfère en avoir neuf mille.", {"cam": "close"}],
		["goldie", "Je ne vois rien, pour ce soir. Rien du tout. C'est tout noir. C'est MERVEILLEUX.", {"do": "clap"}],
		["bonfie", "J'ai une basse, une chanson et une faute."],
		["frenni", "Toi, va voir Nadia : elle connaît tout le monde. Et trouve-nous du courant. Beaucoup.", {"do": "wave"}]]},
	"finale_nadia": {"at": "cafe_counter", "me": "cafe_counter", "cast": {"nadia": ["cafe_nadia", "idle"]}, "lines": [
		["nadia", "Un concert de robots ? Ce soir ? Attends, je note. Douze tables, neuf thermos."],
		["?", [["Tu savais ?", "nadia", "Elle a commandé un cappuccino « sans les mises à jour ». Alors, oui."], ["Tu n'as pas peur ?", "nadia", "Du monde qu'il va y avoir ? Si."]]],
		["nadia", "Je vais te dire un secret de patronne. TOUT LE MONDE sait. Depuis le début. On attendait qu'elles soient prêtes à le dire. On ne voulait pas les gêner.", {"cam": "close"}],
		["nadia", "File. J'ai neuf mille personnes à prévenir de faire semblant d'être surprises.", {"do": "wave"}]]},
	"finale_courant": {"at": "dock", "me": "dock_b", "cast": {"disjoncteur": ["dock", "idle"]}, "lines": [
		["disjoncteur", "Du courant. Il t'en faut combien ?"],
		["?", [["Tout.", "disjoncteur", "Tout ? « Tout » tout ? ... J'ai attendu cette phrase toute ma vie."], ["Assez pour une scène.", "disjoncteur", "Quelle taille, la scène ? ... Ah. Oui. Donc : tout."]]],
		["disjoncteur", "On branche le port sur la plage. Ça coupera juste le casino, la fourrière et ma mère."],
		["disjoncteur", "En échange, on veut être sur la liste. Celle des gens bien.", {"cam": "close"}],
		["?", [["C'est fait.", "disjoncteur", "... Attends, je le dis à ma sœur. MULTIPRISE ! ON Y EST !"], ["Il y a une liste ?", "disjoncteur", "Maintenant, oui. On est trois dessus."]]]]},
	"finale_debut": {"at": "stage_front", "me": "stage_front", "cast": {"frenni": ["stage", "idle"], "bonfie": ["stage_b", "dance"], "chiku": ["stage_c", "idle"], "fexa": ["stage_d", "dance"], "marie": ["stage_e", "idle"], "goldie": ["stage_f", "clap"], "type0": ["stage_g", "idle"],
		"nadia": ["crowd_a", "clap"], "lea": ["crowd_c", "clap"], "ines": ["crowd_b", "clap"], "maud": ["crowd_d", "idle"], "prof": ["crowd_e", "clap"], "examinateur": ["crowd_f", "idle"], "touriste": ["crowd_g", "wave"], "voisin": ["crowd_h", "idle"]}, "lines": [
		["voix", "21 heures. La plage est pleine. Au fond, les camions de Néotronique attendent : devant eux, un capitaine règle la circulation. Très, très lentement.", {"cam": "wide", "from": "crowd_view", "see": "stage"}],
		["frenni", "Bonsoir, Baie-Néon ! Je m'appelle Frenni. Je suis avocate, presque. Je suis chanteuse, un peu. Et je suis un robot.", {"do": "wave"}],
		["voix", "(Un silence. Quelqu'un tousse.)", {"cam": "wide", "from": "stage_view", "see": "crowd_e"}],
		["nadia", "ON SAIT !", {"do": "wave"}],
		["lea", "DEPUIS LONGTEMPS !", {"do": "wave"}],
		["voisin", "Elle, je croyais juste qu'elle était grande."],
		["frenni", "... Ah.", {"cam": "close", "do": "idle"}],
		["bonfie", "On peut commencer ? Ma faute refroidit."],
		["frenni", "Toi. Monte. On ne fait pas ça sans toi.", {"cam": "me", "do": "wave"}]]},
	"finale": {"at": "stage_front", "me": "stage_me", "then": {"hour": 6.5}, "cast": {"frenni": ["stage", "clap"], "bonfie": ["stage_b", "dance"], "chiku": ["stage_c", "clap"], "fexa": ["stage_d", "dance"], "marie": ["stage_e", "idle"], "goldie": ["stage_f", "clap"], "type0": ["stage_g", "idle"],
		"vasseur": ["stage_front", "idle"], "nadia": ["crowd_a", "clap"], "lea": ["crowd_c", "clap"], "ines": ["crowd_b", "clap"], "maud": ["crowd_d", "idle"], "prof": ["crowd_e", "clap"], "examinateur": ["crowd_f", "idle"], "touriste": ["crowd_g", "wave"], "voisin": ["crowd_h", "idle"]}, "lines": [
		["voix", "Neuf mille témoins. Frenni a compté. Puis recompté. Puis elle a posé le stylo.", {"cam": "wide", "from": "crowd_view", "see": "stage", "fx": "applause"}],
		["vasseur", "Par arrêté du capitaine Vasseur, modèle de sécurité, douze ans de service : le rappel est ANNULÉ. Motif : les articles rappelés ne sont pas des articles.", {"do": "wave"}],
		["chiku", "Il fait 21 degrés.", {"cam": "close"}],
		["marie", "On reste ?", {"cam": "close"}],
		["voix", "Ça lui a coûté 6 %. Elle trouve que c'est donné."],
		["goldie", "Je ne sais pas ce qui va se passer demain.", {"cam": "close", "do": "clap"}],
		["fexa", "MOI NON PLUS ! C'EST TOUJOURS COMME ÇA ! ON Y VA ?", {"do": "wave"}],
		["type0", "J'enregistre. J'enregistre. J'enregistre.", {"cam": "close"}],
		["bonfie", "441.", {"cam": "close"}],
		["frenni", "Le jour se lève. Et personne ne remet sa moustache.", {"cam": "wide", "from": "stage_view", "see": "crowd_e", "hour": 6.4, "all": "wave"}]]},
	"epilogue": {"at": "beach", "me": "beach", "cast": {"chiku": ["beach_b", "idle"]}, "then": {"hour": 9.0}, "lines": [
		["voix", "Le lendemain, Le Petit Néon a titré : « RIEN À SIGNALER ». C'était la plus belle une de son histoire.", {"cam": "wide", "see": "pier_wheel", "fx": "paper"}],
		["voix", "La Brigade Anti-Robots s'appelle maintenant la Brigade. Elle aide les gens à traverser. Les aspirateurs sont libres.", {"cam": "wide", "see": "beach_sit"}],
		["voix", "Gérard a ouvert un café. Il ne fait que des tartines.", {"cam": "me"}],
		["chiku", "Et toi, tu restes ? ... J'ai mis une assiette de plus. Une seconde de trop, aussi.", {"cam": "close"}],
		["voix", "MODE LIBRE. Tout est ouvert, la Brigade te salue, la ville est à toi. Fais ce que tu veux.", {"cam": "wide", "see": "pier_wheel", "fx": "star"}]]},
	# --- beside the story ---
	"noel_avant": {"at": "pizza_guest", "me": "pizza_guest", "cast": {"maud": ["pizza_counter", "idle"]}, "lines": [
		["maud", "On m'a volé mon sapin. Mes cadeaux. Et ma caisse enregistreuse. À la place, il y avait un ruban."],
		["?", [["Un ruban ?", "maud", "Avec un nœud. Très bien fait, le nœud. C'est ça qui m'inquiète."], ["C'était assuré ?", "maud", "Contre le vol, oui. Contre l'emballage, non. J'ai relu le contrat deux fois."]]],
		["maud", "Le boulanger a perdu ses croissants. La mairie, son drapeau. À chaque fois, un ruban. Quelqu'un emballe cette ville, morceau par morceau.", {"cam": "close"}],
		["maud", "Retrouve-moi ça avant ce soir. Je ne ferme pas pour le réveillon. Je ne ferme jamais. Mais celui-là, j'avais acheté des serviettes.", {"cam": "close"}]]},

	"noel_padoru": {"at": "crate_b", "me": "crate_b", "things": [["renne", "noel_renne"], ["traineau", "noel_traineau"]], "cast": {"padoru": ["crate", "idle"], "marie": ["crate_c", "idle"]}, "lines": [
		["voix", "Un sapin volé. Trois cent vingt paquets. Et, au milieu, une toute petite silhouette rouge qui fait un nœud.", {"cam": "wide", "from": "noel_view", "see": "noel_see"}],
		["padoru", "Padoru !", {"cam": "close", "do": "wave"}],
		["?", [["Tu as volé tout ça ?", "padoru", "Padoru ! (Elle secoue la tête. Elle montre un ruban. Elle a l'air très fière du ruban.)"], ["Les mains en l'air !", "padoru", "Padoru ? (Elle lève les mains. Dans chaque main, il y a un nœud.)"]]],
		["marie", "(Elle mime une vitrine. De la neige en coton. Puis quelqu'un qui part, et qui oublie d'éteindre.)", {"cam": "close"}],
		["marie", "Un automate de vitrine. On lui a appris à emballer. Personne ne lui a appris à offrir.", {"cam": "close"}],
		["voix", "Douze pour cent de batterie, pour deux phrases. Ça valait le coup.", {"cam": "close", "who": "marie"}],
		["voix", "Tu regardes les paquets. Trois cent vingt. Et pas une seule étiquette. Elle attendait qu'on lui dise pour qui.", {"cam": "close", "who": "padoru"}],
		["?", [["Viens. On va te montrer.", "padoru", "Padoru !! (Elle part en courant. Elle revient avec un renne.)"], ["Et la caisse de Maud ?", "padoru", "Padoru. (Elle la rend. Elle garde le ruban. Puis elle va chercher un renne.)"]]],
		["voix", "Le renne est en tôle. Le traîneau aussi. Il y a de la place pour deux, et pour trois cent vingt.", {"cam": "wide", "from": "noel_street", "see": "noel_sleigh", "angle": 58, "fx": "sleigh"}]]},

	"noel_reveillon": {"at": "pizza_feast", "me": "pizza_feast", "cast": {"padoru": ["pizza_padoru", "idle"], "maud": ["pizza_counter", "idle"], "chiku": ["pizza_pass", "idle"], "bonfie": ["pizza_seat4", "sit"], "fexa": ["pizza_seat4_b", "sit"],
		"goldie": ["pizza_seat5", "sit"], "type0": ["pizza_seat5_b", "sit"], "marie": ["pizza_side", "idle"], "frenni": ["frenni_stage", "idle"], "nadia": ["pizza_seat1", "sit"], "ines": ["pizza_seat1_b", "sit"], "lea": ["pizza_seat2", "sit"]}, "lines": [
		["voix", "Au Frenni Fazx, on a allumé toutes les bougies. Maud dit que c'est une panne.", {"cam": "wide", "see": "frenni_stage", "fx": "bell", "hour": 20.5, "within": 12.4}],
		["chiku", "Dinde : 74 degrés. Bûche : 4 degrés. Moi : 21. Ce soir, tout le monde est à la bonne température.", {"cam": "close"}],
		["fexa", "C'EST QUOI ? C'EST QUOI ? ... Une HORLOGE ? ... Elle AVANCE ! Elle avance de DIX MINUTES ! JE L'AIME !", {"cam": "close"}],
		["goldie", "Je savais ce qu'il y avait dans le mien. Je l'ai quand même ouvert très lentement.", {"cam": "close"}],
		["type0", "« Offrir » : donner une chose, et en avoir plus qu'avant. L'opération est fausse. J'enregistre quand même.", {"cam": "close"}],
		["maud", "Toi, la petite. Tu sais plier une serviette ? ... En forme de quoi ? ... En forme de TOUT ? Tu commences demain. Huit heures.", {"cam": "close"}],
		["padoru", "Padoru !!", {"cam": "close", "do": "dance", "fx": "applause"}],
		["marie", "(Elle te tend un tout petit paquet. Il n'y a rien dedans. Elle l'a mimé elle-même.)", {"cam": "two"}],
		["?", [["Il est magnifique.", "marie", "... Joyeux Noël. (Six pour cent. Elle a branché sa rallonge exprès.)"], ["(Mimer qu'on l'ouvre.)", "marie", "(Elle applaudit. Sans un bruit. De toutes ses forces.)"]]],
		["frenni", "Et maintenant, une chanson. Elle n'a qu'un seul mot. Vous allez l'apprendre très vite.", {"cam": "close", "all": "dance", "fx": "sleigh"}],
		["voix", "Le traîneau reste à vous. Le renne préfère l'huile d'olive. Il est dans ton téléphone, page Voitures. Joyeux Noël.", {"cam": "wide", "from": "pizza_view", "see": "pizza_see"}]]},

	"epiderme_avant": {"at": "garage_talk", "me": "garage_talk", "cast": {"ines": ["garage_ines", "idle"], "type0": ["garage_b", "idle"]}, "lines": [
		["ines", "Regarde. C'était au fond de la caisse de Type 0, sous le mode d'emploi. « Programme Épiderme. Abandonné : trop cher, trop réussi. »", {"cam": "two"}],
		["type0", "C'est moi, sur le schéma. Avec des coudes.", {"cam": "close"}],
		["ines", "Une carrosserie humaine. La peau, les joues, les genoux, tout. Je sais la monter. Il me manque les teintes. Elles sont chez Néotronique, dans l'ordinateur de l'accueil."],
		["?", [["Elles sont d'accord ?", "type0", "On a voté. Sept oui. Marie a mimé le sien."], ["Elles sont très bien comme ça.", "ines", "Évidemment qu'elles sont bien comme ça. C'est pour ça que ça s'enlève. Comme une veste."], ["Ça fait mal ?", "type0", "Le mode d'emploi dit : « ça chatouille ». Je ne connais pas. J'ai hâte."]]],
		["type0", "Une condition, votée aussi. Chacune garde quelque chose d'avant. Pour ne pas se perdre en se regardant.", {"cam": "close"}],
		["ines", "Leurs accessoires de scène, du temps des restaurants. Quelqu'un les a semés dans toute la ville. Commence par là. Moi, je mélange la peinture.", {"do": "wave"}]]},

	"epiderme": {"at": "garage_row", "me": "garage_row", "cast": {"fexa": ["garage_r1", "idle"], "chiku": ["garage_r2", "idle"], "bonfie": ["garage_r3", "idle"], "frenni": ["garage_r4", "idle"], "marie": ["garage_r5", "idle"], "goldie": ["garage_r6", "idle"], "type0": ["garage_r7", "idle"], "ines": ["garage_ines", "idle"]}, "lines": [
		["voix", "Le garage, rideau baissé. Sept places de parking. Une odeur de peinture et de trac.", {"cam": "wide", "from": "garage_view", "see": "garage_see", "angle": 70}],
		["ines", "Je préviens : garantie deux ans, et on ne passe pas au lavage automatique. Qui commence ?", {"cam": "close"}],
		["fexa", "MOI ! ... C'est fait ? C'EST FAIT ? ... J'AI DES GENOUX !", {"cam": "close", "become": ["fexa"], "fx": "flash", "do": "wave"}],
		["chiku", "36,6. Je suis à 36,6. Et c'est moi qui les fais.", {"cam": "close", "become": ["chiku"], "fx": "flash"}],
		["bonfie", "J'ai une peau. Elle a du grain. Comme un vieux disque.", {"cam": "close", "become": ["bonfie"], "fx": "flash"}],
		["frenni", "Je me suis vue dans la vitre. J'ai dit : « Bonjour madame. » Et personne n'a ri.", {"cam": "close", "become": ["frenni"], "fx": "flash"}],
		["marie", "(Elle pose la main sur la vitre. Cette fois, il y en a une. Elle laisse une trace de doigts. Elle recommence.)", {"cam": "close", "become": ["marie"], "fx": "flash"}],
		["goldie", "J'avais prévu de ne rien sentir. ... C'est raté. C'est complètement raté.", {"cam": "close", "become": ["goldie"], "fx": "flash"}],
		["type0", "Nouveau souvenir : un courant d'air. Je le mets en favori.", {"cam": "close", "become": ["type0"], "fx": "flash"}],
		["voix", "Sept femmes se regardent. Deux oreilles de lapin, un cupcake, un masque. Elles se reconnaissent tout de suite.", {"cam": "wide", "from": "garage_view", "see": "garage_see", "angle": 70}],
		["?", [["Vous êtes magnifiques.", "fexa", "ON SAIT ! Il y a des RÉTROVISEURS PARTOUT !"], ["Ça change quelque chose ?", "bonfie", "Deux choses. J'ai froid aux pieds. Et tu me regardes exactement pareil. ... C'est la deuxième que je voulais vérifier."], ["Qui a faim ?", "chiku", "Moi. ... Attends. C'est ÇA, la faim ? C'est affreux. On recommence quand ?"]]],
		["frenni", "J'ai relu l'article 12. Il ne parle pas de peau. Il n'en a jamais parlé. C'est pour ça que je l'aime.", {"cam": "close"}],
		["ines", "Si l'une d'elles veut redevenir comme avant, ou l'inverse : passez au garage. C'est compris dans la vidange.", {"do": "wave"}]]},

	"thermos_avant": {"at": "cafe_counter", "me": "cafe_counter", "cast": {"nadia": ["cafe_nadia", "idle"]}, "lines": [
		["nadia", "Goûte.", {"cam": "close"}],
		["?", [["C'est... parfait.", "nadia", "Voilà. C'est exactement ça, le problème."], ["C'est tiède.", "nadia", "C'est à la température où personne ne se plaint. Ils l'ont calculée."]]],
		["nadia", "Néo-Café. Dix centimes la tasse. Néotronique s'est installé en face, ce matin.", {"cam": "wide", "from": "neo_view", "see": "neo", "off": true}],
		["nadia", "J'ai perdu quarante clients. Et le monsieur qui se plaint. Le monsieur qui se plaint ! Il venait depuis 1994 !", {"cam": "close"}],
		["nadia", "Mon café, il est trop fort, trop chaud, et la tasse est ébréchée. Les gens venaient pour ça.", {"cam": "close"}],
		["nadia", "Passe derrière le comptoir. On va inventer quelque chose qu'une machine n'oserait jamais servir.", {"do": "wave"}]]},

	"thermos_panne": {"at": "neo_front", "me": "neo_front", "cast": {"barista": ["neo_b", "idle"]}, "lines": [
		["voix", "Au Néo-Café, la file d'attente est partie. Le serveur, non. Il ne bouge plus. Il fume un peu.", {"cam": "wide", "from": "neo_view", "see": "neo"}],
		["barista", "Neuf cents... cafés... Sucre... ?", {"cam": "close"}],
		["?", [["Je vais te réparer.", "barista", "Option... inconnue. Personne... n'a jamais coché... cette case."], ["Et toi, tu en veux un ?", "barista", "Un... café ? Pour... moi ? ... Recherche... Recherche..."]]],
		["voix", "Derrière la tôle, tout est chaud. Il n'a pas eu une seule pause. Il n'y avait pas de bouton pour ça.", {"cam": "close", "who": "barista"}]]},

	"thermos_apres": {"at": "cafe_counter", "me": "cafe_counter", "cast": {"nadia": ["cafe_nadia", "idle"], "barista": ["cafe_b", "idle"]}, "lines": [
		["barista", "On s'est déjà vus. En bas. Dans les sous-sols. J'étais... de mauvaise humeur.", {"cam": "close"}],
		["?", [["C'était TOI ?", "barista", "Moi, ou une copie. On nous fait en lot. Les autres sont toujours en bas. Elles n'ont toujours pas eu de café."], ["Tu m'as poursuivi sur neuf étages.", "barista", "Je voulais demander où était la machine à café. Vous couriez très vite."]]],
		["nadia", "Tiens. Trop fort, trop chaud, tasse ébréchée. Bois.", {"cam": "close"}],
		["barista", "Erreur. ... Erreur. ... Erreur. ... C'est délicieux.", {"cam": "close", "do": "hands_up"}],
		["nadia", "Neuf cents cafés, et personne ne lui en a offert un. Ça, c'est un défaut de fabrication. Et ce n'est pas le sien.", {"cam": "close"}],
		["nadia", "Tu es embauché. Deux pauses par jour, et tu rates une tasse sur dix. C'est la recette.", {"cam": "two", "who": "barista"}],
		["voix", "Le lendemain, Néo-Café a fermé : plus personne derrière le comptoir. Chez Nadia, le monsieur qui se plaint est revenu. Il est ravi.", {"cam": "wide", "from": "cafe_view", "see": "cafe_see"}]]},

	"conge_avant": {"at": "brigade", "me": "brigade_b", "cast": {"vasseur": ["brigade", "idle"]}, "lines": [
		["vasseur", "J'ai consulté un médecin. Le docteur Livesey. Il a écouté mon ventilateur, il a ri très fort, et il m'a prescrit ceci.", {"cam": "close"}],
		["voix", "« Un jour de congé. À prendre en une seule fois, avec un grand verre d'eau. Ne pas avaler l'eau. »", {"cam": "close", "who": "vasseur", "fx": "paper"}],
		["vasseur", "Douze ans de service, et pas un jour posé. Je ne sais même pas où ça se pose.", {"cam": "close"}],
		["?", [["Sur une plage.", "vasseur", "Une plage. Bien. Quel est le protocole ?"], ["Suivez-moi, capitaine.", "vasseur", "C'est vous qui commandez ? ... C'est reposant. Est-ce que ça a déjà commencé ?"]]],
		["vasseur", "J'emporte mon sifflet. Au cas où quelqu'un se reposerait mal.", {"do": "wave"}]]},

	"conge_plage": {"at": "beach", "me": "beach", "cast": {"vasseur": ["beach_b", "idle"]}, "lines": [
		["vasseur", "Je suis à la plage. Je constate du sable. ... Et maintenant ?", {"cam": "two"}],
		["?", [["Maintenant, rien.", "vasseur", "Rien. ... Combien de temps, rien ?"], ["On regarde la mer.", "vasseur", "Elle circule. Elle est en règle. ... Ensuite ?"]]],
		["vasseur", "D'accord. Je ne fais rien. Chronométrez-moi.", {"cam": "close"}]]},

	"conge_peche": {"at": "peche1", "me": "peche1", "cast": {"vasseur": ["peche_b", "idle"]}, "lines": [
		["vasseur", "J'en ai pris un. Je lui ai demandé ses papiers. Il n'en avait pas. ... Je l'ai laissé partir.", {"cam": "close"}],
		["vasseur", "C'est la première fois que je laisse partir quelqu'un. Ça fait comme un clic, à l'intérieur.", {"cam": "close"}],
		["?", [["C'est peut-être un vrai clic.", "vasseur", "J'en parlerai au docteur."], ["Vous souriez, capitaine.", "vasseur", "Où ça ? ... Ah. Oui. Ça tire un peu."]]],
		["vasseur", "Je crois que je sais quoi faire de mes soirées. Il y a un règlement, pour les cannes à pêche ? ... Non ? Quel dommage. Je vais l'écrire.", {"cam": "two"}]]},

	"conge_docteur": {"at": "clinique_c", "me": "clinique_c", "cast": {"livesey": ["clinique", "idle"], "vasseur": ["clinique_b", "idle"]}, "lines": [
		["livesey", "HA HA HA ! Capitaine ! Vous avez du sable dans les articulations ! C'est EXCELLENT !", {"cam": "close", "do": "hands_up"}],
		["livesey", "Et vous, on se connaît ! Les sous-sols ! Je marchais derrière vous. Votre cœur faisait 160. Un vrai plaisir de médecin !", {"cam": "close"}],
		["?", [["Vous me poursuiviez !", "livesey", "Je faisais ma tournée ! Vous partiez toujours avant la fin de l'examen. HA HA HA !"], ["Vous soignez des gens, maintenant ?", "livesey", "Les gens, les robots, les grille-pain ! Tout ce qui chauffe trop ! Le rire est remboursé !"]]],
		["livesey", "Ordonnance : le même jour de congé, une fois par semaine. À vie ! ... À garantie, pardon. HA HA !", {"cam": "close", "fx": "paper"}],
		["vasseur", "À vos ordres, docteur. ... C'était une blague ? C'était une blague. ... Ha. ... Ha.", {"cam": "close"}],
		["voix", "Il a ri. Deux fois. C'est la première fois que la Brigade a quelque chose à signaler.", {"cam": "wide", "from": "clinique_view", "see": "clinique", "fx": "star"}]]},
	# --- life ---
	"demande": {"at": "", "lines": [
		["voix", "Tu ouvres la petite boîte. La bague brille. Un pigeon retient son souffle.", {"cam": "two"}],
		["%", "RING"]]},
	"mariage": {"at": "wedding", "me": "wedding_b", "lines": [
		["maud", "Mesdames, messieurs, et tous ceux qui sont encore en charge : silence. Je suis patronne, j'ai le droit de marier les gens. J'ai vérifié. C'est à côté du droit d'expulser.", {"cam": "wide"}],
		["maud", "Promets-tu de l'aimer, de l'écouter, et de ne jamais lui parler avant le café ?"],
		["?", [["Oui.", "%", "VOW"], ["Oui, et même avant le café.", "%", "VOW"]]],
		["nadia", "(Elle pleure dans un thermos.) C'est le vent. C'est le thermos.", {"do": "clap", "fx": "applause"}],
		["maud", "Alors c'est dit. Vive vous. Il y a de la pizza pour tout le monde, à 74 degrés.", {"cam": "two", "all": "clap", "fx": "star"}]]},
	"boulon": {"at": "garage_talk", "me": "garage_talk", "things": [["boulon", "garage_pet"]], "cast": {"ines": ["garage_ines", "idle"]}, "lines": [
		["ines", "Celui-là, personne n'en veut. Il a une roue de trop. Et il mord les prises."],
		["boulon", "Bip."],
		["?", [["Il est parfait.", "ines", "Il s'appelle Boulon. Il dort huit heures, il ronfle en 220 volts."], ["Il obéit ?", "ines", "Oui. À lui."]]],
		["boulon", "Bip bip. (Il est déjà dans ta voiture.)"]]},
	"ko": {"at": "flat_bed", "me": "flat_bed", "lines": [
		["voix", "Tu ouvres un œil. Plafond connu. Quelqu'un t'a ramené chez toi, et a bordé la couverture à 21 degrés.", {"cam": "me"}]]},
}

# What she answers to a ring, and what she promises.
const RING := {
	"chiku": "37,2. Je suis à 37,2. C'est la température des humains heureux. Oui. OUI.", "bonfie": "... J'ai perdu le compte. Je n'ai JAMAIS perdu le compte. Oui.", "fexa": "OUI ! Vite ! Oui ! Pourquoi on marche ? OUI !",
	"frenni": "J'ai lu. Il n'y a rien à redire. C'est la première fois. Oui.", "marie": "(Elle mime une bague. Elle voit la vraie. Elle s'arrête de mimer.) Oui.", "goldie": "Je ne l'avais pas vu. JE NE L'AVAIS PAS VU ! Oui !",
	"type0": "Nouveau souvenir. Je le mets en premier. Avant le premier. Oui.", "nadia": "Dépêche-toi de me la mettre, j'ai un café qui passe. ... Oui. Bien sûr que oui.", "ines": "Attends, je m'essuie les mains. ... Non, tant pis. Oui. Avec le cambouis.",
	"lea": "Une citation ? ... « Oui. » Point. Fin de l'article.",
}
const VOW := {
	"chiku": "Je promets de te garder au chaud. J'ai choisi la température. C'est la tienne.", "bonfie": "Je promets d'être juste. Et, pour toi, un peu à côté.", "fexa": "Je promets de freiner ! Devant toi ! À chaque fois !",
	"frenni": "Article unique : je t'aime. Il n'y a pas d'article 2.", "marie": "(Elle ouvre une porte qui n'existe pas, et elle te fait entrer.)", "goldie": "Je promets de ne jamais te dire la fin.",
	"type0": "Je promets de m'en souvenir. Et j'ai fait une copie.", "nadia": "Je promets le premier café du matin. Le bon. Pas celui des clients.", "ines": "Garantie à vie. Pièces, main-d'œuvre et mauvaise humeur.", "lea": "Je promets de ne rien publier. Sauf que je suis heureuse.",
}
# Said in passing in the street by the one who walks along.
const ALONG := {
	"chiku": ["Trottoir : 19 degrés.", "Tu marches à 3,8 km/h. C'est cuit à point."], "bonfie": ["Nos pas sont synchronisés. C'est moi. Pardon.", "Cette sonnette est un fa dièse."], "fexa": ["On court ? On court !", "Je connais un raccourci ! Il y a un mur, mais il est petit !"],
	"frenni": ["Le piéton a priorité. J'adore cette phrase.", "Ce panneau est anticonstitutionnel."], "marie": ["(Elle contourne un arbre qui n'existe pas.)", "(Elle marche contre un vent imaginaire. Tu ralentis aussi.)"], "goldie": ["Attention, pigeon. ... Voilà.", "Dans trois mètres, tu vas sourire. Oui, là."],
	"type0": ["C'est quoi, ça ? Et ça ? Et ça ?", "Je note : un nuage. Forme : nuage."], "nadia": ["Qui garde le café ? Personne. C'est merveilleux.", "Je marche. Sans plateau. Regarde mes mains !"], "ines": ["Celle-là, c'est la courroie. Tu entends ?", "Joli pneu. Pardon. Tu disais ?"], "lea": ["Continue, continue. Je ne note pas. Je note.", "Ça ferait un bon titre, nous deux."],
}
