# Fnop Cuarto_1 dans le restaurant

Le decor est importe depuis les ressources de l'archive fournie : 22 GLB, 91
placements conserves, 49 textures PNG et les associations de materiaux. Ce n'est
pas une reconstruction en primitives. Les personnages, Blueprints et accessoires
adultes de la source sont exclus. Aucun executable Fnop n'a ete lance.

Lancer **Jouer-Restaurant.bat**. Au fond du restaurant, au centre pres de la scene,
approcher le panneau **PIECE FNOP** et appuyer sur **E**. Dans la piece, revenir
pres de la porte portant **RESTAURANT**, puis **E**. Le restaurant continue de
fonctionner pendant la visite ; fermer depuis la tablette pour mettre l'equipe
en pause. Les quatre employes restent dans le restaurant.

## Verification du 28 octobre 2026

- Export refait avec tools/FnopExport : termine, 22 maillages attendus presents.
- Godot : **82 tests passes, aucun echec**. Le nouveau test verifie 91 instances
  et corps de collision, le sol sous le joueur, la marche physique vers l'interieur
  puis vers la sortie, l'aller-retour, l'argent et les quatre employes conserves,
  le retour de l'eclairage du restaurant et l'echelle locale d'un lit tourne.
- Tests Python des outils existants : **10 passes**.
- Rendu OpenGL reel sur Intel UHD 630 : capture Fnop-Piece.png inspectee,
  aucun message d'erreur de rendu. Gestionnaire de touche E exerce en mode rendu :
  tablette ouverte = passage bloque ; E = entree, retour, puis seconde entree
  avec reutilisation de la meme piece. Journal : FNOP_E_ROUNDTRIP_OK.
- Revue independante : deux defauts corriges (pack execute hors assert en release,
  echelle dans les axes locaux). Le test d'echelle a echoue avant la correction
  puis reussi apres celle-ci.
- Le lanceur pointe vers le moteur et la scene presents. Sandbox et scripts de
  sauvegarde inchanges ; les tests et captures utilisent save_path vide.
- Archive originale conservee, SHA256 :
  C78A46821A149326BBC17DA46C0C6AB85E369C0C8A2612C147F025D1E5EAFB98.

## Limites connues

Une seule piece est importee. Les materiaux principaux sont adaptes en Godot ;
shaders, reflets et eclairage Unreal ne sont pas reproduits a l'identique.
La premiere visite charge les ressources et peut provoquer une courte attente.
Pas de dialogues de dating ajoutes par cette integration.

Le mapping Unreal 5.3 de reference provient d'un autre jeu ; sa compatibilite
est validee pour les composants standards utilises ici, pas pour tout Fnop.
L'outil d'export impose une dependance ImageSharp signalee vulnerable par NuGet ;
elle n'est pas chargee par le jeu Godot. Detail et reproduction :
UFN-mod/tools/FnopExport/README.md. Ne pas employer cet outil pour des sources
inconnues sans mise a jour compatible. Les avertissements n'ont pas ete masques.

La suite Godot signale 4 instances ObjectDB encore presentes a la fermeture
(2 etaient deja signalees avant cet import). Pas d'export autonome release
produit ou teste : la livraison se lance avec le moteur Godot local fourni.
