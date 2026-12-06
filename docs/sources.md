# Sources et outils

Tout ce sur quoi le mod s'appuie. Quand les sources se contredisent, c'est le code du jeu qui a raison.

## Ressources de tiers incluses

Aucune : modèle, textures, icônes, affiche et son sont générés par les scripts du dépôt (`developper.md`). La cellule
et la revue au sol réutilisent les maillages du jeu `WorldItems/Battery` et `WorldItems/Magazine` ; le carton
réutilise l'icône et le modèle du colis générique du jeu (`Parcel_Small_Food`, `Parcel_Food_Small`).

## Code du jeu (42.22.2)

| Comportement | Vérifié dans |
|---|---|
| Objet générateur → `IsoGenerator` au sol | `IsoGridSquare.AddWorldInventoryItem`, `IsoGenerator.<init>`, `setInfoFromItem` |
| Type d'objet retrouvé par la tuile (nom exact, sinon `Base.Generator`) ; bruit, usure | `IsoGenerator.getGeneratorSpriteToType`, `getGeneratorItemType`, `update` (relu le 2026-12-04) |
| Bruit et usure des quatre générateurs du jeu (20 à 25 cases ; 1 sur 24 à 36) | `media/scripts/generated/items/normal.txt` (`Generator`, `Generator_Yellow`, `Generator_Blue`, `Generator_Old`) |
| Générateurs de la carte → objet neuf (tuile `_0` pour le rouge) | `media/lua/server/Map/MapObjects/MOGenerator.lua` |
| Brancher : Électricité 3 ou la recette « Generator » | `ISWorldObjectContextMenuLogic.doGeneratorMenu` (relu le 2026-12-04) |
| Carton de 12 (0.2.0) : colis générique, double-clic, déballage | `Base.BatteryBox` (`media/scripts/generated/items/normal.txt` : `Icon = Parcel_Small_Food`, `WorldStaticModel = Parcel_Food_Small`, `DoubleClickRecipe`) ; `UnpackBox12` et `UnpackBoxOfAdhesiveBandages` (`media/scripts/generated/recipes/recipes_packing.txt` : `UnPackBox_Small`, 50, `CanBeDoneInDark`) |
| L'usine de radios et ses pièces (0.2.0) | `RadioFactoryComponents` (`media/lua/server/Items/ProceduralDistributions.lua`, 4 tirages) tirée par `radiofactory`, `radiostorage` et `radioshipping` (`Distributions.lua`) ; pièces de la carte lues par `pz_where.py` : 1 usine (Louisville), 3 pièces d'expédition |
| Réservoir 10, `setFuel` borné et envoyé | `IsoGenerator.getMaxFuel`, `setFuel`, `syncIsoObjectReceive` |
| Fumées toxiques | `IsoGenerator.setActivated`, `update`, `IsoBuilding.setToxic`, `IsoGameCharacter.updateInternal` |
| Lien tuile → modèle 3D | `GameWindow.initShared`, `SpriteModelManager.init`, `SpriteModels.fromScriptManager`, `BaseScriptObject.getScriptObjectName`, `SpriteModelsFile$Tileset.initSprites`, `IsoObject.render` |
| Sons du générateur | `IsoGenerator.getSoundPrefix`, `PropertyContainer.set`, `TilePropertyAliasMap` |
| Menu du générateur | `ISWorldObjectContextMenuLogic.doGeneratorMenu`, `media/lua/client/ISUI/ISWorldObjectContextMenu.lua` |
| Actions en multijoueur | `LuaTimedActionNew.complete`, `NetTimedAction.set/parse`, `PZNetKahluaTableImpl.save` |
| Recherche d'objets par type complet | `ItemContainer.compareType` |
| Butin | `media/lua/server/Items/ProceduralDistributions.lua`, `Distributions.lua` ; algorithme : `zombie/inventory/ItemPickerJava` (`loot_chance.py`) |
| Ingrédients et leurs noms | `media/scripts/generated/items/normal.txt`, `drainable.txt` ; `media/lua/shared/Translate/EN/ItemName.json`, `FR/ItemName.json` |
| Une phrase absente dans la langue du joueur reste en anglais ; `ES_MX`, `ES_CL` et `AR` n'ont pas de langue de base (d'où la copie de `ES`) ; `Mod.json` traduit la description du `mod.info` dans la liste des mods ; un `language.json` dans un mod remplacerait la langue du jeu (le mod n'en a pas) | `Translator.forLanguageStack`, `Translator.tryFillMapFromFile`, `Translator.readModTranslation` (appelé par `ChooseGameInfo.readModInfoAux`), `LanguageFile` (clé `base`), `Languages.loadTranslateDirectory` ; `media/lua/shared/Translate/*/language.json` (aucun n'a de `base`) |
| Le jeu charge lui-même ses polices selon la langue ; la police chinoise (la même que pour le chinois traditionnel, « Noto Sans TC », 15 862 caractères) n'a pas une partie des caractères simplifiés, qui ne sont pas dessinés | `TextManager.Init`, `TextManager.getFontFilePath`, `AngelCodeFont.render` ; `media/fonts/CN/fonts.txt`, `media/fonts/CN/1x/zomboidSmallChinese.fnt`, `media/fonts/RU/fonts.txt` |
| Noms du jeu repris dans les traductions (objets, compétences, artisanat, options, « option de partie ») et registre de chaque langue (tutoiement, guillemets, point décimal) | `media/lua/shared/Translate/ES/`, `PTBR/`, `RU/`, `CN/` (`ItemName.json`, `IG_UI.json`, `Sandbox.json`, `UI.json`, `ContextMenu.json`) |

## Documentation et outils de la communauté

| Source | Rôle pour ce mod |
|---|---|
| Umbrella (stubs EmmyLua 42.22) | chaque méthode Lua appelée par le mod |
| pz-scripts-data | clés des scripts d'objets et de recettes |

## Mods d'autres auteurs étudiés

| Mod | Ce qui a servi |
|---|---|
| Plysken Solar Revolution | idée : un `IsoGenerator` de mod réglé par Lua (lu dans la recherche `E_energie.md`, rien de repris) |

## Outils

| Outil | Rôle |
|---|---|
| `dev/modele/modele_jeu.py`, `make_energie.py`, `preview_model.py` | modèle, texture, rendus |
| `make_assets.py` | images et son |
| `dev/test_raygen.lua` | banc d'essai (`essais.md`) |
| `dev/jdis.py` du dépôt KnoxVisitor-RayGun | lecture du code du jeu (jar), sans décompilateur |
| skill pz-mod-docs : `pz_where.py`, `loot_chance.py`, `pz_map.py`, `pz_style.py`, `check_readme.py`, `serie_sync.py` | où trouver, chances, cartes (fichiers de carte du jeu), style des textures, contrôle du README, bandeau de la série |
| `check_translations.py` (skill pz-mod-docs) | contrôle des traductions : dans chaque langue, mêmes clés, paramètres (`%1`, `%%`) et balises que EN, JSON valide sans clé en double, textes restés en anglais, caractères absents des polices du jeu (`--game`) |

## Recherches

- [`plan_0.1.md`](plan_0.1.md) : choix de la 0.1.0.
- Recherche moteur sur les générateurs (`E_energie.md`, série Knox, hors dépôt) et repère des modèles de la soucoupe
  (`docs/soucoupe.md`, dépôt KnoxVisitor, branche `v0.1/soucoupe`).
- **Histoire de la série** (2026-12-01) : la bible de l'histoire de la série Knox et sa relecture, faites par des
  agents et validées par le joueur (hors dépôt). Elles fixent la règle des textes : une seule promesse des années 50 et
  deux constructeurs (les bricoleurs et les visiteurs), rien de repris d'un film, d'une série, d'un livre ou d'un jeu.
  Les textes de la 0.1.2 en viennent.
- **La commande 58-K** (0.2.0) : étape 7 de la feuille de route de cette histoire : « une caisse de cellules à l'usine
  de radios de Louisville, le seul bâtiment de ce type sur la carte » ; dans la série, c'est la commande permanente de
  cellules de l'armée. Le carton se comprend seul : il ne nomme aucun autre mod.
- **Notes d'histoire de la série** : le crash de la soucoupe était d'abord dans Retro Ray Gun 0.3.0 ; depuis Retro Ray
  Gun 0.4.0, il est dans Knox Visitor, et Knox Retro Ray Gun garde seulement le pistolet rouge. Depuis le 2026-12-01,
  les trois copies s'appellent « Knox Retro Ray Gun », « Knox Ray Saber » et « Knox Ray Generator » dans la liste des
  mods du jeu ; leurs Mod ID ne changent pas.

## Droits

© 2026 fb1cc8d3. Tous droits réservés. Rien n'est repris d'une marque, d'un film ou d'un jeu. Project Zomboid est un
jeu de The Indie Stone ; ce mod n'est pas officiel.
