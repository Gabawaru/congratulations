# Premier decor Fnop

Objectif : importer un vrai decor non sexuel Fnop dans Godot et le relier au
restaurant, sans remplacer la source par une reconstruction.

- [x] Inventorier l'archive Unreal 5.3 et conserver les originaux.
- [x] Exporter Cuarto_1 avec CUE4Parse, verifier mappings et transformations.
- [x] Charger les 22 maillages/91 placements via le chargeur GLB existant,
  appliquer materiaux, creer collisions et passage E dans les deux sens.
- [x] Tests, rendu, parcours et revue independante.
- [x] Corriger les deux constatations de revue : pack hors assert et scaled_local.
- [x] Notice, lanceur et rapport de verification actualises.

Decisions : le contenu Blueprint, personnages et accessoires adultes est exclu.
Le mapping de reference sert uniquement aux composants standards verifies.
Les shaders Unreal deviennent des materiaux Godot approchants, pas une promesse
de rendu identique. Le restaurant reste charge pendant la visite.

Preuves : docs/fnop-verification.md, 82 tests Godot, 10 tests Python,
capture rendue et controle E dans les deux sens. Exporteur local reproductible
dans tools/FnopExport. Limites de dependances et avertissements ObjectDB explicites.
