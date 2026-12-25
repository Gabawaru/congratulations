extends RefCounted
# The missions of the story, as data: quest.gd plays them, step after step. A step says what to do ("do") and
# how; "cast" puts characters somewhere for as long as the mission lasts ("" sends one back to their day).
#   cine id                       a scene (scenes.gd)
#   go to near                    someone gets there (on foot or by car)
#   car                           someone sits at the wheel
#   talk who scene                go and speak to them
#   bluff set                     questions with one good answer each (BLUFFS)
#   job job need                  serve this many (jobs.gd)
#   lose stars, or gang           be followed, and shake them off
#   race points seconds [slow]    be at each of these places in time; slow: not faster than this, no more than 3 bumps
#   pick spots thing              find these things
#   play song need                the rhythm game: this share of the notes
#   still seconds                 the game of standing still
#   sneak zone to                 reach a place without being seen
#   stun count at                 the gang of the port, with weapons
#   office country                a day in an office abroad
#   wait hour                     that time (sleeping works)
#   under                         into the Underground
#   game game at level times      a mini-game, there
# pick and race: "words" [[who, text], …], what comes over the phone at each of the places; pick: "things", another one
# at each. car: "give" a spot, a car nobody sells, theirs from now on. "decor" [[thing, spot], …] stands there meanwhile.
# "side": beside the story, which ends without it.

const LIST := [
	{"id": "arrivee", "title": "Premier jour", "who": "chiku", "act": 1, "auto": true, "gain": {"money": 120, "love": {"chiku": 12}}, "steps": [
		{"do": "cine", "id": "prologue"},
		{"do": "car", "car": "cabriolet", "text": "Sors de l'aérogare et monte dans le cabriolet"},
		{"do": "go", "to": "flat_gate", "near": 11.0, "text": "Roule jusqu'à la résidence Les Flamants", "cast": {"chiku": "flat_middle"}},
		{"do": "go", "to": "flat_door", "near": 2.2, "text": "Entre chez toi : la porte au fond de la cour, derrière la piscine"},
		{"do": "cine", "id": "appart"},
		{"do": "go", "to": "pizza_door", "near": 3.0, "text": "Va au restaurant « Frenni Fazx Burgers & Pizza », boulevard de la Mer", "cast": {"chiku": "pizza_chiku", "maud": "pizza_maud"}},
		{"do": "cine", "id": "embauche"},
		{"do": "job", "job": "salle", "need": 3, "text": "Premier service : sers 3 clients"},
		{"do": "cine", "id": "fin_service"}]},
	{"id": "porte", "title": "La porte du bas", "who": "maud", "act": 1, "after": ["arrivee"], "auto": true, "gain": {"money": 100, "love": {"chiku": 8, "frenni": 10, "bonfie": 4}}, "steps": [
		{"do": "wait", "hour": 22, "text": "Attends 22 h (tu peux dormir chez toi)"},
		{"do": "go", "to": "underground", "near": 2.2, "text": "Descends l'escalier de la ruelle, à côté de la pizzeria"},
		{"do": "bluff", "set": "porte"},
		{"do": "under", "cast": {"maud": "u_maud", "frenni": "u_stage", "bonfie": "u_bass", "goldie": "u_table", "fexa": "u_dance", "chiku": "u_talk"}},
		{"do": "cine", "id": "underground"},
		{"do": "job", "job": "bar", "need": 3, "text": "Au bar : sers 3 clients particuliers"},
		{"do": "talk", "who": "frenni", "scene": "frenni_loge", "text": "Parle à Frenni"},
		{"do": "cine", "id": "deux_heures"},
		{"do": "go", "to": "beach", "near": 6.0, "text": "Rejoins Chiku sur la plage", "cast": {"chiku": "beach_b", "maud": "", "frenni": "statue", "bonfie": "park_lawn"}},
		{"do": "cine", "id": "plage_chiku"}]},
	{"id": "annonce", "title": "Petite annonce", "who": "bonfie", "act": 1, "after": ["porte"], "gain": {"money": 60, "love": {"bonfie": 18}}, "steps": [
		{"do": "go", "to": "kiosk", "near": 3.0, "text": "Lis les petites annonces au kiosque du parc"},
		{"do": "cine", "id": "annonce"},
		{"do": "talk", "who": "bonfie", "scene": "conservatoire", "text": "Retrouve Bonfie devant la fac", "cast": {"bonfie": "faculty", "prof": "faculty_c"}},
		{"do": "play", "song": "basse", "need": 0.45, "text": "Joue avec Bonfie"},
		{"do": "cine", "id": "conservatoire_fin"}]},
	{"id": "livraison", "title": "Livraison express", "who": "fexa", "act": 1, "after": ["porte"], "gain": {"money": 90, "love": {"fexa": 18}}, "steps": [
		{"do": "talk", "who": "fexa", "scene": "queue_de_poisson", "text": "Fexa t'attend devant la pizzeria", "cast": {"fexa": "pizza_door_b"}},
		{"do": "car", "text": "Prends une voiture : Fexa monte avec toi", "with": "fexa"},
		{"do": "race", "points": ["cafe", "journal", "garage", "faculty"], "seconds": 200, "text": "Livre les 4 pizzas avant qu'elles refroidissent", "with": "fexa"},
		{"do": "cine", "id": "livraison_fin"}]},
	{"id": "mime", "title": "La mime", "who": "marie", "act": 1, "after": ["porte"], "gain": {"money": 60, "love": {"marie": 18}}, "steps": [
		{"do": "go", "to": "pier_mime", "near": 5.0, "text": "Va voir la mime à l'entrée de la jetée", "cast": {"marie": "pier_mime", "touriste": "pier_b", "voisin": "pier_c"}},
		{"do": "cine", "id": "jetee"},
		{"do": "pick", "spots": ["station"], "thing": "pile", "text": "Trouve une grosse pile à la station-service"},
		{"do": "go", "to": "pier_mime", "near": 4.0, "text": "Rapporte la pile à Marie"},
		{"do": "cine", "id": "marie_reveil"},
		{"do": "lose", "stars": 2, "text": "Emmène Marie et sème la Brigade", "with": "marie", "cast": {"touriste": "", "voisin": ""}},
		{"do": "go", "to": "flat_door", "near": 3.0, "text": "Ramène Marie chez toi", "with": "marie"},
		{"do": "cine", "id": "marie_merci"}]},
	{"id": "horoscope", "title": "L'horoscope de 3 h 33", "who": "goldie", "act": 1, "after": ["porte"], "gain": {"money": 60, "love": {"goldie": 18, "lea": 8}}, "steps": [
		{"do": "go", "to": "kiosk", "near": 3.0, "text": "Achète Le Petit Néon au kiosque du parc"},
		{"do": "cine", "id": "kiosque"},
		{"do": "talk", "who": "lea", "scene": "journal", "text": "Va parler à Léa, au journal", "cast": {"lea": "journal"}},
		{"do": "wait", "hour": 3, "text": "Attends 3 h du matin (tu peux dormir chez toi)", "cast": {"goldie": "pier_wheel"}},
		{"do": "talk", "who": "goldie", "scene": "grande_roue", "text": "Va au bout de la jetée, sous la grande roue"},
		{"do": "bluff", "set": "goldie"},
		{"do": "cine", "id": "goldie_fin"}]},
	{"id": "colis", "title": "Colis sans expéditeur", "who": "ines", "act": 1, "after": ["porte"], "gain": {"money": 110, "love": {"type0": 18, "ines": 10}}, "steps": [
		{"do": "talk", "who": "ines", "scene": "garage_colis", "text": "Inès a un problème : passe au garage", "cast": {"ines": "garage_ines"}},
		{"do": "go", "to": "warehouse_in", "near": 9.0, "text": "Va au port, derrière les entrepôts", "cast": {"type0": "crate"}, "decor": [["caisse0", "caisse"]]},
		{"do": "sneak", "zone": "port", "to": "crate", "text": "Approche-toi de la caisse sans te faire voir", "decor": [["caisse0", "caisse"]]},
		{"do": "cine", "id": "caisse", "decor": [["caisse0", "caisse"]]},
		{"do": "lose", "gang": 1, "text": "Sème les Fusibles", "with": "type0", "decor": [["caisse0", "caisse"]]},
		{"do": "go", "to": "garage", "near": 5.0, "text": "Ramène-la chez Inès", "with": "type0", "decor": [["caisse0", "caisse"]]},
		{"do": "cine", "id": "type0_garage"}]},
	{"id": "article", "title": "Article 12", "who": "frenni", "act": 2, "after": ["annonce", "livraison", "mime", "horoscope", "colis"], "gain": {"money": 50, "love": {"frenni": 8}}, "steps": [
		{"do": "talk", "who": "frenni", "scene": "article", "text": "Frenni a trouvé quelque chose : rejoins-la à la fac", "cast": {"frenni": "faculty"}}]},
	{"id": "critique", "title": "Le goût des autres", "who": "chiku", "act": 2, "after": ["article"], "gain": {"money": 150, "love": {"chiku": 18}}, "steps": [
		{"do": "talk", "who": "chiku", "scene": "critique_avant", "text": "Chiku a besoin de toi en cuisine", "cast": {"chiku": "pizza_chiku", "maud": "pizza_maud"}},
		{"do": "job", "job": "salle", "need": 5, "clean": true, "text": "Sers 5 clients. La critique est l'un d'eux"},
		{"do": "cine", "id": "critique_apres"}]},
	{"id": "concours", "title": "Un peu à côté", "who": "bonfie", "act": 2, "after": ["article"], "gain": {"money": 100, "love": {"bonfie": 18}}, "steps": [
		{"do": "talk", "who": "bonfie", "scene": "concours_avant", "text": "Bonfie passe son concours : va à la fac", "cast": {"bonfie": "faculty", "prof": "faculty_c"}},
		{"do": "play", "song": "concours", "need": 0.5, "text": "Accompagne Bonfie devant le jury"},
		{"do": "cine", "id": "concours_apres"}]},
	{"id": "permis", "title": "Le douzième", "who": "fexa", "act": 2, "after": ["article"], "gain": {"money": 100, "love": {"fexa": 18}}, "steps": [
		{"do": "talk", "who": "fexa", "scene": "permis_avant", "text": "Fexa repasse son permis, à la station-service", "cast": {"fexa": "station", "examinateur": "station_b"}},
		{"do": "car", "text": "Prends une voiture, avec Fexa et l'examinateur", "with": "fexa", "more": "examinateur"},
		{"do": "race", "points": ["garage", "statue", "park_east", "faculty", "station"], "seconds": 420, "slow": 13.9, "text": "L'examen : 50 km/h au plus, et pas plus de 3 chocs", "with": "fexa", "more": "examinateur"},
		{"do": "cine", "id": "permis_apres"}]},
	{"id": "plaidoirie", "title": "Objection", "who": "frenni", "act": 2, "after": ["article"], "gain": {"money": 80, "love": {"frenni": 18}}, "steps": [
		{"do": "talk", "who": "frenni", "scene": "plaidoirie_avant", "text": "Frenni plaide aujourd'hui, devant la fac", "cast": {"frenni": "faculty", "prof": "faculty_b"}},
		{"do": "bluff", "set": "plaidoirie"},
		{"do": "cine", "id": "plaidoirie_apres"}]},
	{"id": "immobile", "title": "Ne bouge pas", "who": "marie", "act": 2, "after": ["article"], "gain": {"money": 80, "love": {"marie": 18}}, "steps": [
		{"do": "talk", "who": "marie", "scene": "immobile_avant", "text": "Marie participe à un concours, devant la scène de la plage", "cast": {"marie": "stage_front", "touriste": "crowd_b"}},
		{"do": "still", "seconds": 30, "text": "Ne bouge pas"},
		{"do": "cine", "id": "immobile_apres"}]},
	{"id": "prevision", "title": "17 h 04", "who": "goldie", "act": 2, "after": ["article"], "gain": {"money": 120, "love": {"goldie": 18}}, "steps": [
		{"do": "talk", "who": "goldie", "scene": "prevision_avant", "text": "Goldie t'attend devant le casino. Elle a l'air inquiète", "cast": {"goldie": "casino"}},
		{"do": "race", "points": ["cafe", "mairie", "pizzeria", "journal"], "seconds": 210, "text": "Empêche la prévision : sois partout avant 17 h 04"},
		{"do": "cine", "id": "prevision_apres"}]},
	{"id": "souvenirs", "title": "Album", "who": "type0", "act": 2, "after": ["article"], "gain": {"money": 80, "love": {"type0": 18}}, "steps": [
		{"do": "talk", "who": "type0", "scene": "souvenirs_avant", "text": "Type 0 a une question. Elle est au garage", "cast": {"type0": "garage_b"}},
		{"do": "pick", "spots": ["statue", "pool", "pier_wheel", "arcade", "bridge_view"], "thing": "photo", "text": "Prends 5 photos avec Type 0", "with": "type0"},
		{"do": "cine", "id": "souvenirs_apres"}]},
	{"id": "fuseaux", "title": "Fuseaux horaires", "who": "lea", "act": 2, "after": ["article"], "few": 3, "gain": {"money": 200, "love": {"lea": 18}}, "steps": [
		{"do": "talk", "who": "lea", "scene": "fuseaux_avant", "text": "Léa a une piste : passe au journal", "cast": {"lea": "journal"}},
		{"do": "go", "to": "airport_desk", "near": 3.0, "text": "Prends l'avion pour Shanghai, à l'aérogare"},
		{"do": "office", "country": "shanghai", "text": "Copie le dossier, puis pars à l'heure sans être vu"},
		{"do": "talk", "who": "lea", "scene": "fuseaux_apres", "text": "Montre le dossier à Léa"}]},
	{"id": "court", "title": "Court-circuit", "who": "ines", "act": 2, "after": ["fuseaux"], "gain": {"money": 220, "love": {"ines": 18, "type0": 8}, "arms": ["impulsion"]}, "steps": [
		{"do": "talk", "who": "ines", "scene": "court_avant", "text": "Urgence au garage", "cast": {"ines": "garage_ines", "type0": "dock_b"}},
		{"do": "go", "to": "warehouse_in", "near": 10.0, "text": "Va au port", "arm": "impulsion"},
		{"do": "stun", "count": 5, "at": "dock", "text": "Endors les Fusibles"},
		{"do": "cine", "id": "court_apres"}]},
	{"id": "fourriere", "title": "Rappel produit", "who": "maud", "act": 2, "after": ["court"], "few": 5, "gain": {"money": 150, "love": {"chiku": 15}}, "steps": [
		{"do": "talk", "who": "maud", "scene": "fourriere_avant", "text": "Maud te cherche partout", "cast": {"maud": "pizza_maud", "chiku": "pound_cage"}},
		{"do": "go", "to": "pound", "near": 12.0, "text": "Va à la fourrière, au nord-est"},
		{"do": "sneak", "zone": "fourriere", "to": "pound_gate", "text": "Atteins la cage sans te faire voir"},
		{"do": "cine", "id": "cage"},
		{"do": "lose", "stars": 3, "text": "Emmène Chiku et sème la Brigade", "with": "chiku"},
		{"do": "go", "to": "pizzeria", "near": 7.0, "text": "Ramène Chiku à la pizzeria", "with": "chiku"},
		{"do": "cine", "id": "fourriere_apres"}]},
	{"id": "casque", "title": "Sous le casque", "who": "lea", "act": 3, "after": ["fourriere", "critique", "concours", "permis", "plaidoirie", "immobile", "prevision", "souvenirs"], "gain": {"money": 100, "love": {"lea": 12}}, "steps": [
		{"do": "talk", "who": "lea", "scene": "casque_avant", "text": "Léa a douze ans de photos à te montrer", "cast": {"lea": "journal", "frenni": "journal_b"}},
		{"do": "go", "to": "brigade", "near": 6.0, "text": "Va à la caserne de la Brigade", "cast": {"vasseur": "brigade", "frenni": "brigade_c"}},
		{"do": "bluff", "set": "vasseur"},
		{"do": "cine", "id": "casque"}]},
	{"id": "finale", "title": "Nuit Blanche", "who": "frenni", "act": 3, "after": ["casque"], "gain": {"money": 1000, "love": {"bonfie": 8, "chiku": 8, "fexa": 8, "frenni": 8, "marie": 8, "goldie": 8, "type0": 8}}, "steps": [
		{"do": "talk", "who": "frenni", "scene": "finale_prepa", "text": "Tout le monde se retrouve à la pizzeria", "cast": {"frenni": "pizza_guest", "maud": "pizza_maud", "goldie": "pizza_counter", "bonfie": "pizza_door"}},
		{"do": "talk", "who": "nadia", "scene": "finale_nadia", "text": "Demande à Nadia de prévenir la ville", "cast": {"nadia": "cafe_nadia"}},
		{"do": "talk", "who": "disjoncteur", "scene": "finale_courant", "text": "Il faut du courant : va voir Disjoncteur, au port", "cast": {"disjoncteur": "dock"}},
		{"do": "wait", "hour": 21, "text": "Attends 21 h (tu peux dormir chez toi)", "cast": {"frenni": "stage", "bonfie": "stage_b", "chiku": "stage_c", "fexa": "stage_d", "marie": "stage_e", "goldie": "stage_f", "type0": "stage_g",
			"nadia": "crowd_a", "ines": "crowd_b", "lea": "crowd_c", "maud": "crowd_d", "prof": "crowd_e", "examinateur": "crowd_f", "touriste": "crowd_g", "voisin": "crowd_h", "disjoncteur": "", "vasseur": ""}},
		{"do": "go", "to": "stage_front", "near": 5.0, "text": "Rejoins les filles sur la scène de la plage", "crowd": "stage_front"},
		{"do": "cine", "id": "finale_debut", "crowd": "stage_front"},
		{"do": "play", "song": "nuit_blanche", "need": 0.5, "text": "Le concert", "crowd": "stage_front"},
		{"do": "cine", "id": "finale", "crowd": "stage_front"},
		{"do": "cine", "id": "epilogue"}]},
	# --- beside the story ---
	{"id": "noel", "title": "Le voleur de Noël", "who": "maud", "act": 1, "after": ["porte"], "winter": true, "side": true, "gain": {"money": 25, "love": {"bonfie": 3, "chiku": 3, "fexa": 3, "frenni": 3, "marie": 10, "goldie": 3, "type0": 3, "nadia": 3, "ines": 3, "lea": 3}}, "steps": [
		{"do": "talk", "who": "maud", "scene": "noel_avant", "text": "Maud a été cambriolée. Très proprement", "cast": {"maud": "pizza_maud"}},
		{"do": "pick", "spots": ["mairie", "kiosk", "boutique0", "station", "dock"], "things": ["cadeau", "cadeau_b", "cadeau", "cadeau_b", "cadeau"], "text": "Suis les paquets : quelqu'un emballe toute la ville", "words": [
			["voix", "Dedans : le drapeau de la mairie, plié en forme de cygne. Avec un ruban."],
			["voix", "Dedans : quarante journaux. Emballés dans d'autres journaux. C'est très beau."],
			["voix", "Dedans : douze croissants tièdes. Chacun a son petit nœud."],
			["voix", "Dedans : un pneu. Emballer un pneu, c'est du grand art."],
			["voix", "Dedans : la caisse de Maud. Les 14 euros y sont. Et des traces de tout petits pieds, vers les entrepôts."]]},
		{"do": "go", "to": "warehouse_in", "near": 10.0, "text": "Suis les petites traces, derrière les entrepôts", "cast": {"padoru": "crate", "marie": "crate_c"}, "decor": [["sapin_petit", "noel_a"], ["cadeau", "noel_b"], ["cadeau_b", "noel_c"], ["cadeau_b", "noel_d"], ["cadeau", "noel_e"]]},
		{"do": "go", "to": "crate_b", "near": 3.5, "text": "Approche de la caisse", "decor": [["sapin_petit", "noel_a"], ["cadeau", "noel_b"], ["cadeau_b", "noel_c"], ["cadeau_b", "noel_d"], ["cadeau", "noel_e"]]},
		{"do": "cine", "id": "noel_padoru", "decor": [["sapin_petit", "noel_a"], ["cadeau", "noel_b"], ["cadeau_b", "noel_c"], ["cadeau_b", "noel_d"], ["cadeau", "noel_e"]]},
		{"do": "car", "car": "traineau", "give": "warehouse_in", "text": "Monte dans le traîneau, avec Padoru", "with": "padoru", "cast": {"marie": ""}},
		{"do": "race", "points": ["garage", "faculty", "park_east", "flat_gate", "cafe", "casino", "pizzeria"], "seconds": 300, "text": "Un cadeau devant chaque porte avant le réveillon", "with": "padoru", "leave": "cadeau_b", "words": [
			["ines", "Une clé de 13. LA clé de 13. Je la cherche depuis 2009."],
			["frenni", "Un code civil, dédicacé par le législateur. Il a fait une faute à « jurisprudence ». Je l'encadre."],
			["lea", "Un paquet vide, avec écrit « scoop ». C'est la meilleure critique qu'on m'ait faite."],
			["bonfie", "Un métronome. Cassé. Elle l'a cassé exprès, pour moi. C'est le plus beau jour de ma vie."],
			["nadia", "Un thermos. J'en avais neuf. Maintenant, j'ai une équipe."],
			["goldie", "Un dé à six faces. Les six disent « surprise ». Elle a triché. J'adore."],
			["maud", "Vous avez quatre secondes de retard. ... Entrez. Il fait froid, et j'ai des principes."]]},
		{"do": "go", "to": "pizza_feast", "near": 4.0, "text": "Entre, tout le monde t'attend", "cast": {"padoru": "pizza_padoru", "maud": "pizza_counter", "chiku": "pizza_pass", "bonfie": "pizza_seat4", "fexa": "pizza_seat4_b", "goldie": "pizza_seat5", "type0": "pizza_seat5_b", "marie": "pizza_side", "frenni": "frenni_stage",
			"nadia": "pizza_seat1", "ines": "pizza_seat1_b", "lea": "pizza_seat2"}, "decor": [["sapin_petit", "pizza_tree"], ["cadeau", "pizza_gift"], ["cadeau_b", "pizza_gift_b"], ["bougies", "bougies_1"], ["bougies", "bougies_2"], ["bougies", "bougies_3"], ["bougies", "bougies_4"], ["bougies", "bougies_5"], ["bougies", "bougies_6"], ["bougies", "bougies_7"], ["bougies", "bougies_8"]]},
		{"do": "cine", "id": "noel_reveillon", "decor": [["sapin_petit", "pizza_tree"], ["cadeau", "pizza_gift"], ["cadeau_b", "pizza_gift_b"], ["bougies", "bougies_1"], ["bougies", "bougies_2"], ["bougies", "bougies_3"], ["bougies", "bougies_4"], ["bougies", "bougies_5"], ["bougies", "bougies_6"], ["bougies", "bougies_7"], ["bougies", "bougies_8"]]}]},
	{"id": "epiderme", "title": "Épiderme", "who": "ines", "act": 2, "after": ["article"], "side": true, "gain": {"money": 100, "love": {"bonfie": 5, "chiku": 5, "fexa": 5, "frenni": 5, "marie": 5, "goldie": 5, "type0": 8, "ines": 12}}, "steps": [
		{"do": "talk", "who": "ines", "scene": "epiderme_avant", "text": "Inès a trouvé un schéma. Elle ne parle plus que de ça", "cast": {"ines": "garage_ines", "type0": "garage_b"}},
		{"do": "pick", "spots": ["faculty_bench", "mairie", "kiosk", "casino_b", "pier_mime", "station", "dock_b"], "text": "Retrouve leurs 7 accessoires de scène",
			"things": ["tete:lapin:#a98ae8", "tete:petit_haut:#2a2a34", "tete:cupcake:#ff9ac4", "tete:etoile:#ffd84a", "tete:masque:#f4f4f6", "tete:bandeau:#2a2a34", "tete:antenne:#8fd4ff"], "words": [
			["bonfie", "Mes premières oreilles. Elles entendaient faux. Rapporte-les."],
			["frenni", "Le chapeau de ma première audition. Il m'a toujours donné de mauvais conseils. Il me manque."],
			["chiku", "LE CUPCAKE ! Il a vingt-deux ans. Ne le mange pas. Il mord."],
			["goldie", "L'étoile. Je savais que tu la trouverais. Je ne savais pas que ça me ferait ça."],
			["marie", "(Un message vocal de onze secondes. Il n'y a rien dessus. C'est un très beau message.)"],
			["fexa", "MON BANDEAU ! Je voyais deux fois moins, j'allais deux fois plus vite !"],
			["type0", "Une antenne. Je ne m'en souviens pas. Elle, si."]]},
		{"do": "game", "game": "piratage", "at": "neotronique", "level": 2, "times": 1, "text": "Copie les teintes de peau dans l'ordinateur de Néotronique"},
		{"do": "lose", "stars": 2, "text": "L'alarme ! Sème la Brigade"},
		{"do": "go", "to": "garage", "near": 5.0, "text": "Rapporte tout au garage. Elles t'attendent", "cast": {"fexa": "garage_r1", "chiku": "garage_r2", "bonfie": "garage_r3", "frenni": "garage_r4", "marie": "garage_r5", "goldie": "garage_r6", "type0": "garage_r7"}},
		{"do": "cine", "id": "epiderme"}]},
	{"id": "thermos", "title": "Le dernier café raté", "who": "nadia", "act": 2, "after": ["article"], "side": true, "gain": {"money": 120, "love": {"nadia": 18}}, "steps": [
		{"do": "talk", "who": "nadia", "scene": "thermos_avant", "text": "Nadia veut que tu goûtes quelque chose", "cast": {"nadia": "cafe_nadia", "barista": "neo_b"}, "decor": [["neocafe", "neo"]]},
		{"do": "game", "game": "cuisine", "at": "cafe_counter", "level": 2, "times": 2, "text": "Invente la carte du jour avec Nadia", "decor": [["neocafe", "neo"]]},
		{"do": "race", "points": ["journal", "faculty", "garage", "brigade"], "seconds": 190, "text": "Fais goûter quatre cafés avant qu'ils refroidissent", "decor": [["neocafe", "neo"]], "words": [
			["lea", "Il est imbuvable. J'en veux un deuxième. Je mets ça en une."],
			["prof", "Les étudiants sont RÉVEILLÉS. En trente ans, je n'avais jamais vu leurs yeux."],
			["ines", "J'ai dégraissé une boîte de vitesses avec le fond. Impeccable. Et c'est bon."],
			["vasseur", "Ce café a un défaut. ... Deux. Je garde la tasse. Comme pièce à conviction."]]},
		{"do": "go", "to": "neo_front", "near": 3.0, "text": "Une fumée monte du Néo-Café, en face de chez Nadia", "decor": [["neocafe", "neo"]]},
		{"do": "cine", "id": "thermos_panne", "decor": [["neocafe", "neo"]]},
		{"do": "game", "game": "reparation", "at": "neo_front", "level": 2, "times": 1, "text": "Répare le serveur", "decor": [["neocafe", "neo"]]},
		{"do": "go", "to": "cafe_counter", "near": 3.0, "text": "Emmène-le boire un café. Un vrai", "with": "barista", "decor": [["neocafe", "neo"]]},
		{"do": "cine", "id": "thermos_apres"}]},
	{"id": "conge", "title": "Un jour de congé", "who": "vasseur", "act": 4, "after": ["finale"], "side": true, "gain": {"money": 150, "love": {"frenni": 3, "lea": 3}}, "steps": [
		{"do": "talk", "who": "vasseur", "scene": "conge_avant", "text": "Le capitaine a une ordonnance", "cast": {"vasseur": "brigade"}},
		{"do": "go", "to": "beach", "near": 6.0, "text": "Emmène le capitaine à la plage", "with": "vasseur"},
		{"do": "cine", "id": "conge_plage"},
		{"do": "still", "seconds": 20, "text": "Ne fais rien. C'est l'exercice"},
		{"do": "go", "to": "peche1", "near": 4.0, "text": "Emmène-le pêcher, sur le ponton de la jetée", "with": "vasseur"},
		{"do": "game", "game": "peche", "at": "peche1", "level": 1, "times": 2, "text": "Pêche avec le capitaine", "cast": {"vasseur": "peche_b"}},
		{"do": "cine", "id": "conge_peche"},
		{"do": "go", "to": "clinique", "near": 4.0, "text": "Dernière étape : la visite de contrôle, à la clinique", "with": "vasseur", "cast": {"livesey": "clinique", "vasseur": ""}},
		{"do": "cine", "id": "conge_docteur"}]},
]

# Question by question: who asks, what; the good answer first, then the others with what they get for it.
const BLUFFS := {
	"porte": [
		["voix", "(Une petite trappe s'ouvre dans la porte.) « Le mot de passe ? »", ["74.", "« ... C'est Chiku qui t'envoie. »"], ["Je suis le livreur.", "« On ne livre pas la farine à cette heure-ci. »"], ["Sésame ?", "« C'est pour les burgers. En face. »"]],
		["voix", "« Et si on te demande ce qu'il y a derrière cette porte ? »", ["De la farine. Qui danse.", "« Entre. Et essuie tes pieds. »"], ["Un club de robots.", "« Mauvaise réponse. Elle est exacte. »"], ["Je ne sais pas.", "« Moi non plus. Recommence. »"]]],
	"goldie": [
		["goldie", "Tu vas dire : « comment tu sais ça ? »", ["Ton banc est en soldes.", "... Attends. Je n'ai pas de ligne pour ça."], ["Comment tu sais ça ?", "Voilà. Trop facile. Encore."], ["Tu m'espionnes ?", "Prévu, en deuxième choix."]],
		["goldie", "Maintenant, tu vas regarder la mer.", ["(Regarder ses genoux.)", "Tes genoux ? Personne ne regarde ses genoux ! ... Ils sont bien."], ["(Regarder la mer.)", "Merci. Recommence."], ["Quelle mer ?", "Celle que tu viens de regarder."]],
		["goldie", "Bon. Là, tu vas me demander ton avenir. Tout le monde le fait.", ["Et toi, tu veux faire quoi, demain ?", "Moi ?"], ["Je serai riche ?", "Non. Suivant."], ["Dis-moi mon avenir.", "Tu vas poser cette question à nouveau, autrement."]]],
	"plaidoirie": [
		["prof", "Un distributeur de boissons ne pense pas, maître !", ["Il hésite avant de rendre la monnaie.", "(Un murmure dans l'amphi.) C'est vrai, ça."], ["Il pense à la soif.", "Joli. Mais ce n'est pas du droit."], ["Et vous ?", "Je vous rappelle que c'est moi qui note."]],
		["prof", "Il n'a pas prêté serment !", ["Il n'a jamais menti sur le prix.", "... Retenu."], ["Il n'a pas de mains.", "Justement !"], ["Il a bipé.", "Le bip n'engage à rien. Arrêt Micro-ondes, 1987."]],
		["prof", "Et s'il tombe en panne au milieu de son témoignage ?", ["Nous aussi, professeur. Ça s'appelle le lundi.", "(Tout l'amphi se lève.)"], ["On le secouera.", "On ne secoue pas un témoin !"], ["Il est sous garantie.", "La garantie n'est pas une vertu."]]],
	"vasseur": [
		["vasseur", "C'est moi qui pose les questions, ici. Que voulez-vous ?", ["Contrôle de routine, capitaine.", "Un contrôle ? ... De moi ?"], ["Rien, pardon.", "Circulez. Ou plutôt non : restez. Je m'ennuie."], ["Vous êtes un robot.", "C'est exactement ce que dirait un grille-pain."]],
		["vasseur", "Je suis en règle ! Je suis la règle ! Posez-la, votre question !", ["Que prenez-vous au petit-déjeuner ?", "Je... Des tartines. À l'huile. D'olive."], ["Votre signe ?", "Interdit de stationner."], ["Vous dormez bien ?", "Je ferme les yeux et j'attends. Comme tout le monde. Non ?"]],
		["vasseur", "Voilà. Ça vous va ? Je peux retourner arrêter des gens ?", ["Cochez juste cette case, capitaine.", "Quelle... quelle case ?"], ["Oui. Bonne journée.", "Bonne journ... Vous abandonnez ? Déjà ?"], ["Enlevez votre casque.", "Il n'est pas prévu qu'il s'enlève."]]],
}


static func get_mission(id: String) -> Dictionary:
	for m: Dictionary in LIST:
		if m.id == id:
			return m
	return {}


static var winter := false  # around Christmas: those marked "winter" can begin


# Those that can begin now. "few": how many of the personal missions must be done as well.
static func open(done: Array) -> Array:
	const PERSONAL := ["critique", "concours", "permis", "plaidoirie", "immobile", "prevision", "souvenirs"]
	var few := PERSONAL.filter(func(id: String) -> bool: return id in done).size()
	return LIST.filter(func(m: Dictionary) -> bool:
		return not m.id in done and m.get("after", []).all(func(id: String) -> bool: return id in done) and few >= int(m.get("few", 0)) and (winter or not m.get("winter", false)))


static func finished(done: Array) -> bool:
	return "finale" in done


# How far they are, in words: the story first, then what they did besides.
static func count(done: Array) -> String:
	var story := LIST.filter(func(m: Dictionary) -> bool: return not m.get("side", false))
	var n := story.filter(func(m: Dictionary) -> bool: return m.id in done).size()
	var more := done.size() - n
	return "%d mission%s sur %d%s" % [n, "s" if n > 1 else "", story.size(), " et %d à côté" % more if more > 0 else ""]
