# Jeu perso « restaurant » — design (méthode Musk)

*Version 1 — 2026-10-28. Usage strictement perso / quelques potes, jamais public ni vente.*

## 1. L'intention

Gabriel veut **son propre jeu** : une journée de vie qui commence chez lui, dans une maison
isolée en forêt, et qui l'amène en voiture jusqu'à **son restaurant**, une pizzeria joyeuse
style *Pizza Planet (Toy Story) × diner Nuka-Cola (Fallout)* avec un filtre vintage. Il y fait
tourner le restaurant, **à pied (service) et sur une tablette (gestion)**. Un ascenseur
réservé mène à trois sous-sols (-1, -2, -3) qui contiennent « le reste » : les contenus repris
de ses copies d'Ultimate Freaky Night (UFN), FAPNAF Arcade et Fnop.

Il veut **réutiliser au maximum ses copies** — ressources, animations, fluidité, comportements
— sans que les actions qu'il aime disparaissent. Chaque décision passe par la méthode Musk.

## 2. Ce qu'il a demandé (exigences d'origine, ses mots)

- Matin chez soi : petit-déj, douche, skin care, brossage de dents, **choix de la tenue selon
  l'intention** (sortir se balader / aller au travail / aller dormir).
- Maison un peu loin de la ville, forêt autour ; **trajet en voiture** jusqu'au restaurant.
- Restaurant : porte vitrée un peu jaune, **comptoir avec un tourniquet de chaque côté**
  (entrée / sortie), le reste comme une pizzeria d'animatroniques **mais sans le drame**,
  joyeux, avec des familles et des enfants.
- Gestion de restaurant : **service à pied + gestion** (les deux).
- **Ascenseur** vers -1, -2, -3.
- Se déplacer librement à pied, **lampe torche**.
- **Pas de jumpscare, pas de mort**, **énergie infinie** ; jour/nuit « on verra ».
- Fnop : **importer son décor**, en **PC, pas en VR**, derrière une porte.
- Garder les actions de FAPNAF qu'il aime.
- Plan de secours : jeux lancés séparément + mods + **logs live / pont** entre les jeux.
- Un **harness** (outils pour construire et tester).

## 3. Méthode Musk appliquée au produit final

### Étape 1 — Remettre en question chaque exigence
| Exigence | Verdict |
|---|---|
| Chaque geste du matin = un mini-jeu | **Affaiblie.** Ce qui compte : la sensation de routine. Un seul système « point d'interaction → animation courte + fondu » suffit (voir étape 3). |
| Conduire la voiture | **Gardée**, mais une seule route forêt → restaurant, pas une ville ouverte. |
| « Comme dans FNaF » | **Reformulée** : ses propres mascottes et son restaurant, ambiance pizzeria d'animatroniques, pas une copie de FNaF. |
| Réutiliser *tout* le code des 3 jeux | **Corrigée** par les faits : UFN = code C# lisible ✔ ; FAPNAF = code chiffré par son dev ✘ (on ne le déchiffre pas), contenu lisible ✔ ; Fnop = code C++ avec symboles ✔ mais Blueprints peu exploitables, contenu ✔. |
| Pont live entre jeux séparés | **Plan de secours seulement**, pas construit tant que l'intégration marche. |
| Enfants au rez-de-chaussée | **Gardée avec une règle ferme** : enfants uniquement au rez-de-chaussée, zéro contenu adulte au rez-de-chaussée, ascenseur des sous-sols réservé au joueur. |

### Étape 2 — Supprimer
- Ville ouverte, circulation, autres bâtiments.
- Multijoueur (plus tard, si besoin).
- Jour/nuit (reporté, Gabriel a dit « on verra »).
- Gameplay de Fnop (non récupérable) → on garde son **décor** et ses personnages.
- Code de FAPNAF (chiffré) → on garde son **contenu** ; sa logique est réécrite en l'observant.
- Le mod UFN actuel comme base du jeu final (il reste utile tel quel pour jouer à UFN).

### Étape 3 — Simplifier
- **Moteur : Unity 2022.3 LTS, Built-in Render Pipeline** (comme UFN). Deux sources sur trois
  sont des jeux Unity : AssetRipper les reconvertit en projets ouvrables (scènes, prefabs,
  animators, matériaux ; code C# lisible pour UFN, scripts vides pour FAPNAF). Fnop arrive en
  modèles/animations (FBX/glTF).
- **Un seul système d'interaction** pour tout : gestes du matin, tenue, voiture, tourniquets,
  postes du restaurant, ascenseur, portes.
- **Boucle de restaurant minimale** : un client entre par le tourniquet d'entrée → commande au
  comptoir → tu prépares au poste cuisine → tu sers à table → il paie et sort par le tourniquet
  de sortie. La tablette règle menu/prix, personnel (les mascottes) et améliorations.
- **Sous-sols** : -1 = bureau d'UFN (avec marche libre, sans mort, énergie infinie),
  -2 = scènes de FAPNAF, -3 = décor de Fnop. *(Répartition proposée par Claude, à valider.)*
- **Modèles remplaçables** : chaque modèle est derrière un prefab, pour pouvoir échanger un
  modèle extrait contre un modèle maison (Blender) sans rien casser.

### Étape 4 — Accélérer le cycle
- **Tranche verticale d'abord** : se réveiller → 1 geste du matin → tenue → voiture → route →
  restaurant → servir **un** client. Tout le reste se greffe ensuite.
- Chaque étape est vérifiable par le harness en quelques minutes.

### Étape 5 — Automatiser (en dernier)
**Harness** (scripts dans le projet) :
- import : AssetRipper en ligne de commande sur les copies → paquets Unity ;
- Unity en *batchmode* : compilation, tests EditMode/PlayMode, vérification que chaque scène se
  charge sans erreur, captures d'écran automatiques des scènes clés ;
- logs : lecture du `Editor.log` / `Player.log`, et un journal de jeu (`game-log.jsonl`)
  — base du « log live » si le plan de secours est un jour nécessaire.

## 4. Étapes du projet
1. **Socle** : installer Unity Hub + éditeur 2022.3 (compte créé par Gabriel), AssetRipper,
   projet Unity vide + harness.
2. **Import des copies** : UFN puis FAPNAF via AssetRipper ; Fnop via extraction UE5.
3. **Tranche verticale** (étape 4 ci-dessus).
4. **Restaurant complet** : boucle de service + tablette de gestion.
5. **Ascenseur et sous-sols** -1 / -2 / -3.
6. **Finitions** : filtre vintage, jour/nuit, autres zones de la carte.

## 5. Contraintes
- **Disque** : 28,9 Go libres sur C:. Unity ≈ 10 Go, projets reconvertis ≈ plusieurs Go chacun
  → à surveiller ; libérer de la place ou utiliser un autre disque si besoin.
- Versions : UFN = Unity 2022.3.62f2, FAPNAF = 2021.3.45f1 (s'ouvre dans 2022.3), Fnop = UE 5.6.
- Les originaux ne sont jamais modifiés ; on travaille sur des copies extraites.
- Contenu adulte uniquement aux sous-sols, jamais d'enfant dans ou près d'une scène adulte.

## 5 bis. Ce que contiennent les copies (inventaires)
- **UFN** (`docs/inventory-ufn-animations.md`) : 29 contrôleurs, 41 animations ; personnages
  Bonfie, Chiku, Fexa, Frenni, Marie, Type0 ; bureau, portes, ventilo. Code C# lisible.
- **FAPNAF** (`docs/inventory-fapnaf-animations.md`) : 153 contrôleurs, 724 animations ;
  mêmes personnages + d'autres, **versions habillées** (tablier « DELANTAL », tenue fast-food
  « Mcronalds », tenue normale) → personnel du restaurant au rez-de-chaussée ; un **système de
  choix de tenues** (CAMARA_ROPAS) → réutilisable pour la tenue du matin. Contenu lisible
  (Unity 2021.3.45f1), code chiffré (non utilisé).
- **Fnop** : carte **`Casa-home`** (candidate pour la maison du joueur), personnages
  *show girl* et *space girl*, packs de décors (Asylum Hallway, Horror Apartment, Interior_1,
  Cartoon Street). UE 5.6, fichiers non chiffrés, `.pdb` fourni.

## 5 ter. Limites fermes
- Enfants : uniquement au rez-de-chaussée ; jamais dans ou près d'un contenu adulte.
- Pas de scène sexuelle non consentie (ex. le contrôleur « FEXA NO QUIERE! » n'est pas porté
  s'il en est une).
- Pas de déchiffrement du code protégé de FAPNAF.

## 6. Laissé au constructeur
Style exact des menus, sons, équilibrage de l'argent, IA des clients, organisation interne du code.

## 6 bis. Décisions prises par Claude (à vérifier)
- Unity 2022.3 LTS + Built-in Render Pipeline + Post-Processing v2 (comme UFN) ; le filtre
  vintage sera un profil de post-processing.
- Clavier/souris, interface en français, sauvegarde locale en JSON.
- Répartition des sous-sols : -1 UFN, -2 FAPNAF, -3 Fnop.
- Personnel du rez-de-chaussée = versions habillées des personnages de FAPNAF/UFN.
- Fnop `Casa-home` comme maison du joueur si son import est propre, sinon maison faite dans Blender.

## 7 bis. Réponses de Gabriel (2026-10-28)
1. **Vue interchangeable** première / troisième personne. Avatar du joueur = l'avatar de base de
   FAPNAF (PLAYERskin), habillable.
2. **Gestes du matin = simples actions animées.**
3. **Sortir** = aller **en cours**, faire du **dating** (style Persona 5), faire les **courses**,
   **travailler** (le restaurant). « Aller dormir » = fin de journée. Une source de plus :
   *SpecialHaremClass* (Ren'Py) — **seulement ses décors non sexuels** (salles de cours,
   couloirs) ; aucun contenu sexuel repris, aucun personnage présenté comme élève dans une
   situation sexuelle. Les cours sont une activité normale, non sexuelle.
4. **Les deux, à long terme** : argent et améliorations du restaurant, et le plaisir de le faire
   tourner ; la vie hors travail (dating, courses, cours) structure les journées comme Persona 5.
5. **Répartition des sous-sols validée** : -1 UFN, -2 FAPNAF, -3 Fnop.

## 7 ter. Moteur : décision par un test (méthode Musk)
Gabriel a fourni **Godot 4.7.2** (officiel, signature vérifiée : Prehensile Tales B.V.).
La seule exigence qui favorisait Unity est la **fidélité des animations** reprises des jeux
Unity. Test jetable : convertir **un** personnage animé de FAPNAF vers Godot et le comparer à
l'original. Identique → **Godot** (déjà installé, sans compte, idéal pour les menus 2D façon
Persona et le harness). Sinon → **Unity 2022.3**. Les sections 3 et 6 bis s'adaptent au résultat.

**Résultat du test (2026-10-28) : Godot retenu.** Bonfie (FAPNAF, squelette Mixamo, 2 maillages,
103 os) + l'animation « SALUDO Bonfie edit » (3,8 s, 30 fps) convertis par `tools/unity2gltf.py`
et joués dans Godot 4.7.2 : skinning, textures et timing d'origine corrects (52/52 os de
l'animation retrouvés, courbes d'origine échantillonnées à la cadence du clip). Les rigs de
FAPNAF sont « Generic », pas « Humanoid » → portables. Écarts restants, non bloquants :
superposition de tenues (choisir le bon couple corps + tenue) et rendu (shader toon d'Unity à
refaire en shader Godot). → Les sections 3 et 6 bis passent sur **Godot 4.7** (au lieu d'Unity).

## 8. Évolution : grand bac à sable façon Garry's Mod (demande du 2026-10-28)
Gabriel veut **un grand jeu sandbox style GMod**. Passé à la méthode Musk :
1. **Questionner** : GMod = un monde libre + un menu pour faire apparaître n'importe quel objet
   ou personnage + physique + outils pour les manipuler + des « modes de jeu ». C'est ça qui est
   voulu, pas un clone de GMod.
2. **Supprimer** : pas d'éditeur de code en jeu ni d'atelier en ligne ; pas de multijoueur au
   départ.
3. **Simplifier** — le changement clé : **le bac à sable devient le socle**, et la vie
   quotidienne + le restaurant deviennent **un mode de jeu** posé dessus (comme les gamemodes de
   GMod). Tout ce qu'on importe (personnages, animations, décors des 6 sources) atterrit dans
   **un seul catalogue** : visible dans le menu d'apparition du sandbox *et* utilisable par le
   mode restaurant. Un import sert deux fois.
4. **Accélérer** : la première version jouable = une carte vide + menu d'apparition avec Bonfie
   et quelques objets + physique + outil « attraper / déplacer / figer ». Puis le mode restaurant.
5. **Automatiser** : chaque import passe par le harness (conversion → glb → test Godot qui
   charge, anime et capture), et s'ajoute au catalogue tout seul.

Outils du sandbox (v1, choix de Claude) : apparition, attraper/déplacer/tourner, figer,
supprimer, poser un personnage dans une animation au choix, caméra libre. Les limites fermes
(5 ter) s'appliquent aussi au sandbox : le catalogue ne contient pas de personnage enfant dans
le même espace qu'un contenu adulte, et pas de scène non consentie.

## 9. Sources (mise à jour)
UFN (Unity Mono), FAPNAF (Unity IL2CPP, contenu seulement), Fnop (UE 5.6), SpecialHaremClass
(Ren'Py, **décors non sexuels seulement**), **Goddesses' Whim** (Ren'Py, 2,4 Go : personnages et
fonds 2D pour le dating façon Persona).

## 7. Questions ouvertes (à Gabriel) — répondues en 7 bis
1. **Vue du joueur** : première personne (comme le mode marche) ou troisième personne (on voit
   son personnage et sa tenue) ? — change caméra, animations du joueur et choix des tenues.
2. **Gestes du matin** : simples actions animées (aller au lavabo → courte animation → fondu)
   ou vrais petits jeux ?
3. **« Sortir se balader »** : où va-t-on, puisqu'il n'y a pas de ville (forêt autour de la
   maison) ? Et « aller dormir » termine la journée ?
4. **But du restaurant** : gagner de l'argent pour améliorer le restaurant, ou juste le plaisir
   de le faire tourner, sans objectif ?
5. **Sous-sols** : la répartition -1 UFN / -2 FAPNAF / -3 Fnop te va, et qu'y fais-tu (balade
   et scènes, ou aussi du gameplay) ?
