# Verification Patron v1 - 2026-10-28

- Build netstandard2.1 : 0 avertissement, 0 erreur.
- Tests sauvegarde : valeurs initiales, aller-retour, remplacement atomique, backup, validation et preservation de 7 entrees corrompues : PASS.
- Smoke dans Unity 2022.3.62f2 avec rendu : PATRON SMOKE PASS.
- Controleurs detectes : Bonfie, Chiku, Fexa, Frenni, Type 0 ; Marie indisponible (reference absente).
- Affectation deplace le modele, fermeture envoie en pause, affectation memorisee, menu prend et rend les entrees : PASS.
- Restauration position/visibilite du jeu normal : PASS.
- Regressions sequences et energie : echec observe avec sequence held=False, power held=False avant correction ; PASS apres correction.
- Sequence de survie en attente : suspendue en Patron et reprise en jeu normal : PASS.
- Marche + menu + changement de scene : curseur et controles liberes : PASS.
- Revue independante : 3 problemes corriges (sequences, modes d'energie, curseur). Aucun mineur differe.
- REA 6.8.0 : setup Codex ready, doctor du client healthy=true. Redemarrage du client necessaire ; aucun moteur natif configure.

Limites : pas de test manuel exhaustif des interactions du jeu ; pas de clients, de commandes, de recettes ni de trajets animes dans cette premiere version.

DLL precedentes sauvegardees : C:\Users\gabri\Desktop\UFN-mod\tools\backups\patron-20261028-034740
- Lancement standard -patron-start : entree dans Map et detection de l'equipe confirmees.
- Empreinte de la DLL installee identique a celle compilee et testee.
- Quatre gardes Update du patch installe verifies.

Correction sortie du bureau : blocage reproduit dans une copie isolee avec les collisions actives. La capsule touchait le linteau durant le franchissement automatique de 35 cm. Avec stepOffset=0.15, quatre points de parcours du bureau vers la salle sont atteints. Le test de parcours fait maintenant partie du smoke Unity ; PATRON SMOKE PASS avec rendu. DLL installee apres fermeture du jeu par Gabriel.
