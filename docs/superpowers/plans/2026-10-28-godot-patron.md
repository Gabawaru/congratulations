# Godot Patron Implementation Plan

> **For agentic workers:** Use executing-plans to implement inline; request one independent final code review.

**Goal:** L'equipe habillee validee (Bonfie, Chiku, Fexa, Frenni) travaille selon les ordres du patron dans le restaurant Godot existant.
**Architecture:** Reutiliser catalogue, Spawner, stations, clients et tablette. Un gestionnaire Staff fait marcher les employes entre postes et tables, cuisine avec les stations existantes et sert avec Customer.serve(). Un fichier de progression conserve affectations, ouverture, caisse, tarifs et ameliorations ; une nouvelle session commence une journee fraiche.
**Tech Stack:** Godot 4.7.2/GDScript, outils UnityPy/glTF existants, aucun nouveau paquet.
**Spec:** Equipe de quatre validee dans le chat, role patron approuve, docs/2026-10-28-jeu-restaurant-design.md sections 5ter, 7bis, 8 ; execution autonome autorisee pendant l'absence de Gabriel.

## Global Constraints
- Garder les originaux, le mod Unity et les donnees de joueur ; Godot reste le projet principal.
- Modeles habilles et animations ordinaires uniquement pour le restaurant.
- Bonfie existante reutilisee ; imports partages par le sandbox et le restaurant.
- Les sauvegardes de test utilisent un chemin distinct ou aucun chemin.
- Fnop est inventorie comme source Unreal ; ne pas promettre un import sans exporteur compatible.

## Review Focus
- Changement d'affectation avec plat en main : rendre le plat disponible sans perdre la commande.
- Deux employes : une station ou un plat ne peut pas etre pris deux fois.
- Client parti avant livraison : aucun paiement, reprendre une autre livraison.
- Fermeture : plus d'arrivees, clients existants vers la sortie et personnel en pause ; affectations gardees.
- Sauvegarde invalide/interrompue : preservation et erreur visible, pas d'ecrasement silencieux.

### Task 1: Imports
- [x] Inventorier les modeles et valider les quatre personnages avec Gabriel.
- [x] Convertir Chiku/Fexa/Frenni, verifier squelette/animations/tenues et catalogue.
- [x] Corriger et tester la conversion des accessoires a deux influences osseuses.

### Task 2: Personnel et commandes
Files: game/scripts/restaurant/staff.gd, restaurant.gd, customer.gd, tablet.gd; tests/test_staff.gd.
- [x] Tester equipe, affectations, fermeture, absence de cuisine, journee sans bot, reaffectation avec un plat.
- [x] Implementer Staff.setup(restaurant), assign(id,role), step(delta), has_role(role), held_dishes(), set_open(open).
- [x] Integrer les commandes dans un onglet Equipe de la tablette existante.

### Task 3: Progression
Files: game/scripts/restaurant/progress.gd, restaurant.gd, restaurant_model.gd, tests/test_progress.gd; existing restaurant fixtures.
- [x] Tester sauvegarde aller-retour, contenu invalide, erreurs d'ecriture et sauvegarde precedente.
- [x] Enregistrer affectations, ouverture, caisse, prix et ameliorations ; sauver commandes/fin de journee/quitter et toutes les 30 secondes.
- [x] Garder les tests isoles des donnees de jeu.

### Task 4: Livraison
- [x] Completer docs/fnop-alpha1-source.md a partir de l'archive lue sans lancer ses executables.
- [x] Suite Godot/Python, capture de l'equipe et d'un service, revue independante puis corrections necessaires.
- [x] Lanceurs et notice en outputs ; rapport des limites reelles et objectif termine seulement apres verification.

