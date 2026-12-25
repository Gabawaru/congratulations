# Save them FNAF Edition

Le mode « Nuit Blanche » du projet : un mode arcade (descendre dans les sous-sols, sauver les filles) puis un mode
histoire dans une ville ouverte, seul ou en ligne, au clavier, à la manette ou sur téléphone.

**Ce dépôt doit rester privé** : les personnages, les maps et une partie des sons viennent de jeux du commerce. Les
garder pour soi, c'est une sauvegarde ; les mettre en public, ce serait les distribuer.

## Jouer

Page **Releases**, dernière version :

- `SaveThem.apk` : Android. L'ouvrir sur le téléphone, il s'installe par-dessus l'ancienne version.
- `SaveThem-PC.zip` : Windows. Tout extraire, puis lancer `SaveThem.exe`.
- `LISEZ-MOI.txt` : les commandes, la manette, le jeu en ligne.

## Reprendre le projet sur un autre PC

1. Récupérer le code : `git clone`, ou le bouton **Code > Download ZIP**.
2. Dans la même Release, prendre `ressources-personnages.zip` et `ressources-decors-sons.zip`, et les extraire à la
   racine du projet : ils remplissent `game/assets/`. Ces fichiers ne sont pas dans Git.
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
