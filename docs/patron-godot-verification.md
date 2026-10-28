# Verification Godot Patron

- Base reprise : main 7483c11 ; 66 tests Godot d'origine passent avant modifications.
- Equipe : Bonfie reutilisee ; Chiku/Fexa/Frenni converties depuis level9, selection explicite de maillages habilles et salut/applaudissement uniquement.
- Corrections convertisseur : accessoires a 2 influences completes a 4, normalisation ; os de renderer inutilises exclus apres verification des indices. Tests Python : 10/10.
- Suite finale Godot : 81 passes, 0 echec.
- Journee complete sans bot joueur : cuisine et service effectues par l'equipe, recettes encaissees.
- Reaffectation : plats rendus une seule fois ; absence de cuisinier : aucun repas automatique ; deux serveurs : pas de double paiement ; fermeture : pas d'arrivees, roles conserves.
- Revue independante : trois problemes reproduits par des tests en echec puis corriges : reprise de sauvegarde interrompue, plat orphelin bloquant le serveur, tarifs charges non synchronises dans la tablette.
- Verification supplementaire : limite d'achat de tables alignee sur les 8 emplacements de la carte, sauvegarde et interface coherentes.
- Service avec rendu OpenGL : PASS, 3 clients servis dans la capture apres simulation de 65 secondes.
- Captures equipe, restaurant et tablette generees et inspectees ; aucun script error dans le rendu.
- Sandbox : lancement de 120 images sans erreur ; les nouveaux modeles utilisent le catalogue partage.
- Avertissement Godot de deux ObjectDB a la fermeture : deja present dans la base, pas une regression nouvelle.
- Fnop : archive inspectee sans executer son contenu ; projet Unreal 5.3, 8 cartes, 10 914 entrees, 1 221 050 865 octets decompressees. Exporteur de contenu Unreal requis avant un import de decors dans Godot.

Choix de cette version : nouvelle journee au relancement, progression economique et affectations conservees ; pas de restauration des clients/plats en cours. Les trajets utilisent les couloirs fixes de la carte, sans navigation generale ni animation de marche dediee.

Code Godot conserve dans le commit local a908b24. Verification terminee le 2026-10-28 04:45 (Europe/Paris).
Les fichiers glb restent locaux dans game/assets/characters, comme les autres ressources du projet.
