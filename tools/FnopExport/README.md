# Export des pieces Fnop

Outil local .NET 10, CUE4Parse et CUE4Parse-Conversion 1.2.2.202610.
Il ne lance aucun executable Fnop. Pour une map donnee, il exporte les composants
StaticMesh visibles des bibliotheques de mobilier/architecture (GentlemensNightClub,
LPGenericPropsSet02, StylizedKitchen) et les cubes moteur (barres neon du Salon),
plus les lumieres (lights.json) et le PlayerStart (spawn.json) quand la map en a.
Personnages, Blueprints, sons et accessoires adultes (1_SALON/Modelo_DEco) exclus ;
les composants attaches a un Blueprint (spots disco, boule a facettes, pass VIP) aussi.

Maps importees :
- Cuarto_1 -> game/assets/fnop/cuarto1 (91 placements ; piece du restaurant et map du sandbox).
  Cuarto_2 a Cuarto_4 sont la meme chambre a quelques centimetres pres : non importees.
- SALON_Level -> game/assets/fnop/salon (731 placements, 21 lumieres ; map du sandbox).

Extraire d'abord les fichiers Content de l'archive sans modifier l'original ;
la racine source doit contenir Engine/Content et FNOP_New_Version/Content.
Le fichier de correspondance de reference Unreal 5.3 utilise vient de :
https://github.com/WL-Mechanics/mappings/blob/main/Mappings_20240614.usmap
SHA256 : F1659CF73321FEB9E68C40E04B2664F6604D3EEE40E9379BD103D3F1DF57D640.
Ce mapping vient d'un autre jeu ; seuls les types standards necessaires a ces
pieces ont ete verifies par lecture, geometrie, transformations et parcours Godot.

Depuis la racine du depot, avec le mapping en dehors des sources :

```powershell
dotnet run --project tools/FnopExport -c Release -- sources/fnop-alpha1 SALON_Level work/Mappings_20240614.usmap game/assets/fnop/salon
dotnet run --project tools/FnopExport -c Release -- sources/fnop-alpha1 Cuarto_1 work/Mappings_20240614.usmap game/assets/fnop/cuarto1
```

Pour cuarto1, ne pas garder lights.json si l'on veut conserver l'eclairage d'origine
de la visite depuis le restaurant (4 lampes par defaut de fnop_room.gd).
Les JSON de placements, materiaux et associations font partie des donnees requises.
Les textures restent PNG et les maillages GLB, charges a l'execution par le chargeur
existant du projet (assets/.gdignore est volontaire).

Attention technique : la version publiee de CUE4Parse-Conversion impose
ImageSharp 3.1.12, signalee vulnerable par NuGet. Elle reste limitee a cet export
local des sources fournies ; cette dependance n'est pas utilisee par le jeu Godot.
La mise a jour testee vers ImageSharp 3.2.0 exige une licence SixLabors absente.
Les avertissements NuGet ne sont pas masques. Ne pas traiter de fichiers inconnus
avec cet outil avant une mise a jour compatible de l'exporteur.

Projet de l'exporteur : https://github.com/FabianFG/CUE4Parse (licence Apache-2.0).
Le rendu Godot reprend les couleurs et textures principales ; les shaders Unreal,
reflets et scripts du jeu source ne sont pas reproduits a l'identique.
