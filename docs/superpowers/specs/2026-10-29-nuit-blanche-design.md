# Nuit Blanche — design (v1)

Usage perso, entre potes. Gabriel a laissé carte blanche : « un jeu fun en multi comme en solo,
avec les scènes explicites incluses ». Lancement : `jouer-nuit-blanche.bat`.

## La boucle

1. **Salon** (map Fnop Salon) : les filles sauvées y vivent, dansent, posent. E sur une fille :
   - cadeau (5 jetons, +8 de confiance) ;
   - tenue suivante ;
   - si la confiance suffit, elle propose un moment (c'est elle qui invite, le joueur accepte ou dit « pas ce soir »).
2. **Ascenseur** (E au point d'arrivée) : l'hôte choisit un sous-sol déjà débloqué.
3. **Nuit** dans le sous-sol. Il faut :
   - trouver la fille perdue et lui dire « Suis-moi » (E) ;
   - la ramener à l'ascenseur ;
   - ramasser les jetons (jaunes) et les piles (vertes) ;
   - éviter les traqueurs (Endosquelette, Dr Livesey, Padoru). Une lampe braquée sur un traqueur pendant 0,9 s l'éblouit 4 s, puis il fuit.
   - Courir use l'endurance.
4. **Fin de nuit** :
   - **Réussite** : jetons × valeur de l'étage, la fille est sauvée (ou +15 de confiance si elle l'était déjà), +4 de confiance pour toutes, et l'étage suivant s'ouvre.
   - **Retraite** (E deux fois à l'ascenseur) : on garde les jetons, pas la fille.
   - **Tout le monde à terre** : on perd tout ce qui a été gagné dans la nuit.

| Étage | Map | Filles | Traqueurs | Vitesse | Jetons × |
|---|---|---|---|---|---|
| -1 | Pizzeria UFN | modèles UFN | 2 | 4,6 | 1 |
| -2 | Backroom FAPNAF | modèles FAPNAF | 3 | 5,0 | 2 |
| -3 | Pizzeria cauchemar | UFN | 4 | 5,4 | 3 |
| -4 | Backroom cauchemar | FAPNAF | 6 | 5,8 | 4 |

**Les 7 filles** : Bonfie, Chiku, Fexa, Frenni, Marie, Goldie (FAPNAF seulement), Type 0 (UFN seulement).
Chacune a sa personnalité (répliques et invitation dans `nuit_model.gd`).

## Les scènes (les 59 du catalogue)

- **Propriétaire** : chaque scène appartient à une fille, déduite de son nom dans le catalogue.
- **Ordre de déblocage** : du plus doux au plus explicite (bisou → seins → main → … → Krampus). La première s'ouvre à 20 de confiance, la dernière à 100, et les autres sont réparties entre les deux.
- **Scènes spéciales** :
  - Trios : Frenni **et** Bonfie à 90.
  - Fredina : 5 filles sauvées.
- **Où elles se jouent** : uniquement dans une pièce privée chargée à part (Chambre Fnop, Vestiaire, Bureau, Boutique, Salle des skins), avec un spawner `adult_area = true`. Le Salon et les sous-sols n'en montrent jamais, et c'est testé.
- **Contrôles** : clic ou molette passe à l'animation suivante, E revient au Salon.
- **Galerie** (Tab) : x/59, avec la condition affichée pour chaque scène verrouillée.

## Multijoueur

- **Connexion** : ENet sur le port UDP 7777, jusqu'à 5 joueurs. L'hôte est le serveur : il fait tourner les traqueurs, la fille et la sauvegarde. Chaque joueur envoie sa position, son regard et sa lampe 20 fois par seconde.
- **Validation** : toutes les actions (ramasser, escorter, relever, ascenseur, cadeau, tenue) passent par une requête que l'hôte vérifie, notamment la distance.
- **Ce qui est partagé** : la progression, sauvegardée chez l'hôte. Les jetons sont communs. Un joueur à terre se relève avec E, puis reste protégé 2 s.
- **Scènes privées** : une scène ne s'affiche que chez le joueur qui l'a lancée. Les autres ne voient rien (sa silhouette est partie dans la pièce privée, à 3 km).
- **Rejoindre en cours de nuit** : on reçoit la disposition de l'étage et l'état d'avancement.
- **Test** : `tools/harness.sh nettest` lance un hôte et un client dans deux processus. L'hôte lance l'étage -1 dès que le client arrive, puis le client vérifie la nuit, les traqueurs, les jetons et la silhouette de l'hôte.

## Choix techniques (mes choix)

- **Déplacements** : le navmesh de Godot grimpe sur les toits et les meubles de ces décors importés. À la place, `walk_grid.gd` remplit les zones marchables à partir du point d'arrivée avec des rayons physiques (cases de 0,75 m, marche max 0,45 m, 1,5 m de hauteur libre). Tout ce qui est posé dessus est donc accessible à pied, et les traqueurs suivent un AStar3D sur ces cases.
- **Correctif des collisions de maps** (`map_loader.gd`) :
  - **Le problème** : la pizzeria UFN est en 1/100 sous un nœud ×100, et ses triangles étaient écartés comme dégénérés. On pouvait tomber à travers le sol, aussi dans le sandbox.
  - **La correction** : les collisions sont maintenant créées une seule fois, directement à l'échelle de la map.
- **Petites salles** : les 5 salles FAPNAF (5 à 8 m) sont trop petites pour une poursuite. Elles servent de pièces privées.

## Limites fermes (inchangées)

- Adultes uniquement : le catalogue rejette déjà les scènes `child`, et le modèle les ignore aussi.
- Consentement explicite : c'est elle qui invite.
- Aucune scène hors des pièces privées.
- Les contenus bloqués ne sont pas dans le catalogue.

## Suite possible

- Dialogues plus longs et petit arc perso par fille.
- Son des traqueurs selon la distance.
- Contenu Fnop (persos).
- Mode rivalité entre potes.
