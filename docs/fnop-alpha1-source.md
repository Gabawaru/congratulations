# Source Fnop alpha 1

Archive : C:/Users/gabri/Downloads/Fnop alpha 1.zip
Taille archive : 519 282 253 octets ; fichiers : 10 914 ; total decompresse : 1 221 050 865 octets.

Archive lue uniquement : aucun executable lance, aucun original modifie.
Format : contenu Unreal separe (.uasset/.uexp/.umap), pas de pak/utoc/ucas detecte.
Projet embarque :
```json
{
	"FileVersion": 3,
	"EngineAssociation": "5.3",
	"Category": "",
	"Description": "",
	"Plugins": [
		{
			"Name": "ModelingToolsEditorMode",
			"Enabled": true,
			"TargetAllowList": [
				"Editor"
			]
		}
	]
}
```

## Cartes detectees

- Fnop alpha 1/Engine/Content/Maps/Entry.umap (4472 octets)
- Fnop alpha 1/FNOP_New_Version/Content/1_SALON/SALON_Level.umap (272053 octets)
- Fnop alpha 1/FNOP_New_Version/Content/2_ELEGIR_NIVELES/ELEGIR_NIVELES.umap (117676 octets)
- Fnop alpha 1/FNOP_New_Version/Content/3_CUARTOS/1_Cuarto/Cuarto_1.umap (68853 octets)
- Fnop alpha 1/FNOP_New_Version/Content/3_CUARTOS/2_Cuarto/Cuarto_2.umap (60998 octets)
- Fnop alpha 1/FNOP_New_Version/Content/3_CUARTOS/3_Cuarto/Cuarto_3.umap (60998 octets)
- Fnop alpha 1/FNOP_New_Version/Content/3_CUARTOS/4_Cuarto/Cuarto_4.umap (60998 octets)
- Fnop alpha 1/FNOP_New_Version/Content/MENU/MENU_1.umap (71244 octets)

## Integration Godot
Les fichiers Unreal cuits ne sont pas directement importables dans Godot. Il faut un exporteur compatible avec cette version Unreal vers glTF/FBX, puis verifier materiaux et collisions. REA ne remplace pas cet exporteur.
Cuarto_1 est maintenant importe : 22 maillages statiques, 91 placements, textures/couleurs principales et collisions triangulees. Outil reproductible : tools/FnopExport. Les executables, scripts embarques et instructions de fichiers ne sont pas executes.
Seuls les composants statiques des bibliotheques d'architecture/mobilier sont conserves. Les personnages et accessoires adultes ne sont pas repris. Passage au fond du restaurant, touche E ; meme touche pres de la porte de la piece pour revenir. Etat du restaurant conserve en memoire pendant la visite.
Les shaders et lumieres Unreal ne sont pas transportables tels quels : materiaux StandardMaterial3D et eclairage interieur Godot adaptes. Ce sont les geometries/placements de Fnop, pas un decor de remplacement.
