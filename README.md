# Save them FNAF Edition

Le mode « Nuit Blanche » du projet : un mode arcade (descendre dans les sous-sols, sauver les filles) puis un mode
histoire dans une ville ouverte, seul ou en ligne, au clavier, à la manette ou sur téléphone.

**À garder privé** : les personnages, les maps et une partie des sons viennent de jeux du commerce. Les garder pour
soi, c'est une sauvegarde ; les mettre en public, ce serait les distribuer.

## Jouer

Sur le Drive, dossier **Save Them > Save them FNAF Edition 8** :

- `SaveThem.apk` : Android. L'ouvrir sur le téléphone, il s'installe par-dessus l'ancienne version.
- `SaveThem-PC.zip` : Windows. Tout extraire, puis lancer `SaveThem.exe`. Rien à installer.
- `LISEZ-MOI.txt` : les commandes, la manette, le jeu en ligne.

## Reprendre le projet sur un autre PC

1. Le code : sur le Drive, dans « Projet complet », prendre tous les zips et les extraire au même endroit. Ils forment
   un seul dossier, « Save them - projet ». (`projet-git.zip` est la même chose, avec tout l'historique Git.)
2. Les ressources : extraire `ressources-personnages.zip` et `ressources-decors-sons.zip` dans ce dossier. Ils
   remplissent `game/assets/`. Ces fichiers ne sont pas dans Git.
   `ressources-animations.zip` ne sert qu'à refaire des animations ou à ajouter un personnage.
3. Mettre Godot 4.7.2 (version standard, Windows 64 bits) dans `tools/godot/`, et ouvrir une fois `game/project.godot`.
4. `jouer-nuit-blanche.bat` lance le jeu, `tools/harness.sh tests` passe les tests.

Pour refaire le jeu : `construire-nuit-blanche.bat pc` ou `android` (le début du fichier dit ce qu'il faut installer).
Android n'accepte une mise à jour que si elle a la même signature : copier
`tools/godot/export/editor_data/keystores/debug.keystore` du premier PC. Sans lui, il faut désinstaller l'ancienne
version, et la partie enregistrée est perdue.

## Où est quoi

| Dossier | Contenu |
|---|---|
| `game/scripts/nuit/` | le mode arcade, le Salon, les menus, la manette, le tactile |
| `game/scripts/histoire/` | la ville et le mode histoire |
| `game/addons/nuit_bake/` | fabrique les décors préparés (`game/assets/baked`) |
| `game/assets/voix`, `sons`, `textures` | faits pour ce jeu : voix, bruitages, textures de la ville |
| `game/tests/` | les tests et les robots qui jouent toute l'histoire |
| `docs/superpowers/specs/` | ce qui a été décidé, et pourquoi |
| `tools/` | outils ; `UFNMod` et `Patcher` sont le mod d'origine, voir `LISEZMOI.txt` |
