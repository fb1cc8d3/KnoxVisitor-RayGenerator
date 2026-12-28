# Comment ça marche (détail technique)

Le README donne la version courte pour les joueurs. Ici, chaque point avec sa preuve dans le code du jeu
(**42.22.2**). Quand les sources se contredisent, c'est le code du jeu qui a raison. Les fichiers du mod sont sous
`mod/Contents/mods/RayGenerator/42/media/`.

En une phrase : c'est un générateur du jeu, avec notre modèle, notre bruit et notre usure, dont l'essence est
remplacée par des cellules, et dont le serveur efface les fumées.

<img src="images/rendu_jeu.png" width="400" alt="Le générateur à rayons « Le Bocal » en 3D, vu du sud-est">

*Le modèle « Le Bocal » vu comme dans le jeu (caméra au sud-est) : caisse d'acier rouge à deux cadrans, batterie de
voiture posée devant et branchée par deux câbles, gros bocal de verre dans une cage chromée, ampoule verte au sommet. Rendu maison en Python,
pas une capture du jeu.*

## 1. Un vrai générateur du jeu

- **L'objet devient un générateur** : `RayGenerator.RayGenerator` a l'étiquette `base:generator` et une tuile
  (`WorldObjectSprite`) ; posé, le jeu en fait un `IsoGenerator` (vérifié : `IsoGridSquare.AddWorldInventoryItem`,
  `IsoGenerator.<init>`, `setInfoFromItem`). Brancher, allumer, éteindre, réparer, ramasser, la zone alimentée, la
  sauvegarde et le réseau sont ceux du jeu.
- **Le jeu retrouve le type d'objet par le nom de la tuile** (`IsoGenerator.getGeneratorItemType`). La table vient de
  `IsoGenerator.getGeneratorSpriteToType` : pour chaque objet qui a l'étiquette `generator`, le nom **exact** de son
  `WorldObjectSprite` → son nom complet ; une tuile absente de la table donne `Base.Generator` (relu dans le bytecode
  le 2026-12-04). D'où, depuis notre objet : le bruit (`SoundRadius = 4`, divisé par 2 dans une pièce), l'usure
  (`ConditionLowerChanceOneIn = 120`) et l'objet rendu au ramassage (vérifié : `IsoGenerator.update`,
  `ISTakeGenerator.lua`).
- **Cette table n'est faite qu'une fois par lancement du jeu**, au premier générateur allumé ou ramassé ; le retour au menu
  recharge les mods sans la refaire. Après une partie sans le mod, elle ignore le nôtre et répond `Base.Generator` (vu en jeu
  le 28/12/2026). Depuis la 0.2.8, le mod ne s'y fie plus : `RG.isRayGenerator` compare la tuile, et `S.wrapTakeGenerator`
  (`RGEN_Server.lua`) corrige l'objet rendu au ramassage. Restent le bruit (20 cases) et l'usure (1 sur 30), lus en Java :
  il faut relancer le jeu.
- **Le nom de l'objet ne contient pas « .Generator »** : le jeu en ferait un générateur même sans l'étiquette
  (commentaire de `RGEN_Items.txt`).
- **La tuile `appliances_misc_01_1`** (générateur rouge du jeu tourné vers le sud). Aucun objet du jeu ne l'a comme
  `WorldObjectSprite` : les quatre générateurs du jeu utilisent `_0`, `_4`, `_8` et `_12`
  (`media/scripts/generated/items/normal.txt`). Le jeu ne pose jamais de générateur avec elle : `MOGenerator.lua`
  remplace les générateurs de la carte (tuiles `_0` à `_3`) par un `Base.Generator` neuf, donc à la tuile `_0`. Elle
  ne désigne donc que le nôtre. **Réservée par ce mod** : Knox Visitor ne s'en sert jamais (son Cœur du Visiteur a sa
  propre tuile `knoxvisitor_core_01_0`).
- **Le modèle 3D** : un bloc de script `spriteModel appliances_misc_01_1` (`RGEN_Models.txt`) porte le nom de la tuile ;
  le jeu relie ces blocs aux tuiles au démarrage, après la lecture des scripts, puis dessine le modèle à la place de
  l'image (vérifié : `GameWindow.initShared` → `ScriptManager.Load`, puis `SpriteModelManager.init` →
  `SpriteModels.fromScriptManager`, `BaseScriptObject.getScriptObjectName` = le nom sans module ;
  `IsoWorld.loadedTileDefinitions` → `SpriteModelsFile$Tileset.initSprites` pose `IsoSprite.spriteModel` ;
  `IsoObject.render`). Rien à faire en Lua ni à envoyer sur le réseau : chaque joueur dessine le modèle. Si le modèle
  ne charge pas : l'image du générateur rouge. Repère du modèle : +X ouest, +Y haut, +Z sud, 1 unité = 1 case, origine
  au sol au centre de la case (celui de la soucoupe de Knox Visitor).
- La cellule et la revue au sol réutilisent les maillages du jeu `WorldItems/Battery` et `WorldItems/Magazine`, avec
  des textures du mod.

## 2. Mieux que le jeu, mais pas infini

Valeurs des générateurs du jeu relues dans `media/scripts/generated/items/normal.txt` (42.22.2) :

| | Bruit pour les zombies (`SoundRadius`) | Usure (`ConditionLowerChanceOneIn`) |
|---|---|---|
| Générateur du jeu Lectromax (rouge, `Base.Generator`) | 20 cases | 1 chance sur 30 par heure |
| Premium Technologies (`Base.Generator_Yellow`) | 20 | 1 sur 36 |
| ValuTech (`Base.Generator_Blue`) | 23 | 1 sur 24 |
| Vieux modèle (`Base.Generator_Old`) | 25 | 1 sur 25 |
| **Générateur à rayons** | **4 cases (2 dans une pièce)** | **1 sur 120** |

| | Générateur rouge du jeu | Générateur à rayons |
|---|---|---|
| Carburant | 10 unités d'essence | 20 cellules (option 5 à 100), même durée qu'un plein |
| Fumées dans un bâtiment | oui (fatigue puis blessures) | **non** (le serveur efface le drapeau, sauf si un autre générateur qui fume tourne dans le même bâtiment : à essence, ou le Cœur du Visiteur quand son option « énergie sans fin » est coupée, § 11) |
| Réservoir, portée | 10, 20 cases | identiques (codés en dur ou communs à tous) |

**Usure 1/120** : à chaque heure de marche, le jeu enlève 1 ou 2 points d'état avec une chance sur
`ConditionLowerChanceOneIn` (`IsoGenerator.update`). Avec 120 : 0,0125 point par heure, donc de 100 % à 50 % (où il
peut rater son démarrage) en environ 4 000 heures, soit environ 5 mois et demi de jeu en marche continue, contre
6 semaines pour le rouge. Il reste à réparer de temps en temps (Pièces électroniques, comme le jeu).

## 3. Les cellules

- **Le réservoir du jeu fait toujours 10** (vérifié : `IsoGenerator.getMaxFuel`, en dur). Une cellule ajoute
  10 / N, N = option « Cellules pour un plein » (`CellsPerTank`, 20 par défaut, bornée de 5 à 100 dans
  `RG.cellsPerTank`) : 0,5 par cellule à 20. La consommation est celle du jeu : (0,02 + appareils) × option
  `GeneratorFuelConsumption` par heure.
- **Cellules acceptées** (`RG.cellTypes`, `RGEN_Core.lua`) : la Cellule à rayons (`RayGenerator.RayCell`) toujours ;
  la Cellule d'énergie de Knox Retro Ray Gun (`RetroRayGun.EnergyCell`) si l'objet existe dans les scripts et que
  l'option `RayGunCells` est active ; une cellule chacune. Les nôtres sont mises d'abord (`RG.plan`).
- **La cellule de Knox Ray Saber (`PlasmaSaber.SaberCell`) est refusée** : elle se recharge sur le chargeur de
  batterie du jeu, que ce générateur peut alimenter ; l'accepter ferait un générateur sans fin. C'est aussi pourquoi
  les recettes listent les batteries de voiture à la main (`CarBattery1/2/3`) et pas l'étiquette `base:carbattery` :
  la cellule du sabre porte cette étiquette.
- **Recettes des cellules**, aux coûts de celles de Knox Retro Ray Gun (pas d'astuce entre les deux) : 71 utilisations
  d'une Pile (environ 142 par pile, donc la moitié) ou 2 000 d'une batterie de voiture (sur 100 000, donc 2 %), plus
  2 Pièces électroniques → 4 cellules. Un plein coûte 2,5 piles ou 10 % d'une batterie de voiture, **et 10 Pièces
  électroniques** : c'est ce qui l'empêche d'être infini (une batterie de voiture se recharge, les Pièces
  électroniques non).

## 4. « Insérer des cellules » à la place de « Ajouter du carburant »

- **Le menu** : le sous-menu « Groupe électrogène » est fait par le jeu en Java
  (`ISWorldObjectContextMenuLogic.doGeneratorMenu`). Pour l'essence, il appelle la fonction Lua
  `ISWorldObjectContextMenu.onAddFuelGenerator`, qui ajoute « Ajouter du carburant » : pour notre générateur, on ne
  l'ajoute pas (`RGEN_Client.lua`). Brancher demande Électricité 3 ou la recette « Generator » apprise (le magazine
  du jeu sur les groupes électrogènes) : `doGeneratorMenu` lit `Perks.Electricity` ≥ 3 ou la recette (relu le
  2026-12-04).
- **Après le jeu** (`OnFillWorldObjectContextMenu`), le mod ajoute « Insérer des cellules » au même sous-menu, avec
  les choix 1 cellule, 5 cellules et « Remplir : N cellules » (N = ce qui tient et ce que le joueur a), une infobulle
  « Charge : jusqu'à +X % », et la liste des cellules disponibles par type. Grisé avec une infobulle quand le
  générateur est plein ou sans cellules. Les cellules **en favori** (l'étoile) ne sont ni comptées ni prises
  (`RG.freeCells`, dans le menu comme dans l'action, donc aussi sur le serveur, à qui le jeu envoie l'étoile) : elles
  servent peut-être au pistolet à rayons, et on ne les ressort pas du réservoir (0.2.7). Le joueur marche d'abord jusqu'au générateur
  (`luautils.walkAdj`), puis les cellules des sacs transportés sont mises dans l'inventaire principal
  (`ISInventoryPaneContextMenu.transferIfNeeded`). Dans cet ordre : `walkAdj` vide la file d'actions du joueur, et les
  transferts mis en file avant elle étaient perdus (corrigé en 0.2.7).
- **L'action `RGEN_InsertCellsAction`** (`shared/TimedActions/`) : durée 50 + 15 par cellule ; animation de fouille
  basse et son `RGEN_CellsIn` chez le joueur. Elle retire les cellules et ajoute la charge dans `complete()`, qui
  tourne en solo ou sur le serveur, jamais chez un client (vérifié : `LuaTimedActionNew.complete`,
  `NetTimedAction.set/parse`, `PZNetKahluaTableImpl.save`). Le serveur ne rappelle pas `isValid` : `complete()`
  revérifie tout (générateur, place, cellules hors favorites). Chez le joueur, une fois l'action commencée, `isValid` ne regarde plus
  que le générateur et le type de cellule (0.2.6) : le serveur retire les cellules avant que l'action finisse chez le
  joueur, et un `isValid` faux l'arrêtait (`stop`), ce qui vide toute la file d'actions ; la seconde action de
  « Remplir » (les cellules de Knox Retro Ray Gun) disparaissait (banc du 17/12/2026, partie hébergée). `setFuel` est
  borné et envoyé aux joueurs (vérifié :
  `IsoGenerator.setFuel`, `syncIsoObjectReceive`).
- **L'essence est refusée partout** : `ISAddFuel.isValid` et `ISAddFuel.complete` sont enveloppés et refusent notre
  générateur, au cas où une action du jeu arriverait quand même (joueur modifié, autre mod).
- **Charge protégée** : le serveur garde la dernière charge connue (ModData `RGEN_fuel` de l'objet, sauvée avec lui,
  jamais lue par les joueurs). La charge ne doit que baisser (consommation du jeu) ou monter par l'action. Toute autre
  hausse (essence versée par un joueur modifié, valeur envoyée par un client : `IsoGenerator.syncIsoObjectReceive`
  l'accepte sans contrôle, commande de debug qui remplit le réservoir) est annulée (`RGEN_Server.lua`, `S.checkFuel`).
- Recherche d'objets par type complet : `ItemContainer.compareType`.

## 5. Pas de fumées

- Seul un générateur rend un bâtiment toxique : à l'allumage et à chaque heure de jeu (vérifié : seuls
  `IsoGenerator.setActivated`, `IsoGenerator.update` et le réseau appellent `IsoBuilding.setToxic`). Dans un bâtiment
  toxique, un personnage sans masque se fatigue puis perd de la vie (vérifié : `IsoGameCharacter.updateInternal`).
- Tant que le drapeau est posé, chaque mise à jour du personnage lui ôte de la santé à la tête et au haut du torse
  (mesuré sur le Cœur du Visiteur de Knox Visitor, même code du jeu, 42.23.0 : 0,024 point par image à vitesse 1 en
  solo). Ordre mesuré dans une image : le générateur (drapeau posé), puis la mise à jour du personnage
  (`OnPlayerUpdate`, **puis** la blessure), puis `OnTick`. `EveryHours` tourne dans l'image N, le générateur passe
  l'heure dans l'image N+1.
- **Jusqu'à la 0.2.4**, le serveur (et le solo) n'effaçait le drapeau qu'à chaque tick : il restait une image par heure
  pleine, assez pour une blessure. Sur un serveur, c'est grave : le serveur garde sa propre copie de chaque joueur, la
  met à jour et la blesse lui-même, sans lancer `OnPlayerUpdate`. Mesuré sur le Cœur du Visiteur (15/12/2026, serveur
  dédié, vitesse 40) : environ 12 points au haut du torse à chaque heure pleine, jusqu'à la mort de la copie (donc du
  joueur, que le serveur fait mourir). Le défaut avait été signalé par un joueur sur le Cœur (14/12/2026).
- **Depuis la 0.2.5**, trois protections (`RGEN_Server.lua`, `RGEN_Core.lua`) :
  1. **Masque horaire** (serveur et solo). `IsoGenerator.update` ne rend le bâtiment toxique que si la case du
     générateur n'est pas « extérieur » (`IsoGridSquare.getProperties():has(IsoFlagType.exterior)`). À `EveryHours`,
     la case de chaque générateur à rayons allumé d'un bâtiment est marquée « extérieur » (`PropertyContainer:set`),
     puis rendue deux ticks plus tard (`unset`) : le jeu ne pose plus du tout le drapeau à l'heure pleine (ni paquet,
     ni icône, ni blessure, même sur la copie du serveur). Une case déjà « extérieur » n'est pas touchée ; la case
     d'un générateur à essence non plus, même partagée avec un générateur à rayons (0.2.7) : ses fumées restent. Un
     générateur posé dans la dernière minute est relu à ce moment-là (`S.scan`).
  2. **Effacements** (serveur et solo) : dès qu'un joueur allume un générateur à rayons (`ISActivateGenerator.complete`,
     exécutée par le serveur, est enveloppée : `setActivated(true)` pose le drapeau tout de suite), puis à chaque tick :
     si un générateur à rayons est allumé dans un bâtiment toxique et qu'**aucun autre générateur** qui fume n'y tourne,
     le drapeau est enlevé (`setToxic(false)` prévient tous les joueurs, un seul paquet). La réponse « un autre
     générateur tourne-t-il ici ? » est gardée 60 ticks par bâtiment, et oubliée dès qu'un générateur y est allumé ou
     éteint. Un générateur à essence posé sur une case « extérieur » ne compte pas (il ne rend pas le bâtiment
     toxique).
  3. **Garde du personnage** (solo, et chaque joueur pour son personnage) : dans `OnPlayerUpdate`, donc avant la
     blessure, le drapeau du bâtiment du personnage est effacé chez lui s'il ne vient que d'un générateur à rayons
     (`RG.guardPlayer`). Les générateurs à rayons chargés sont relus au plus une fois par seconde, et un « oui, un
     générateur à essence tourne ici » est gardé une seconde. Un serveur dédié ne lance pas `OnPlayerUpdate` : d'où
     le 1.
- Trouver nos générateurs : ceux des cases qui se chargent (`LoadGridsquare`) et, chaque minute de jeu, la liste des
  objets que la cellule met à jour (`IsoCell.getProcessIsoObjects` ; un générateur s'y inscrit dans
  `IsoGenerator.addToWorld`), pour ceux qu'on vient de poser.
- Option « Pas de fumées toxiques » (`NoFumes`) désactivée : ni masque ni effacement, il fume comme un générateur du
  jeu.

## 6. La fenêtre d'infos

Le jeu appelle `ISGeneratorInfoWindow.getRichText` par son nom (depuis `doGeneratorMenu`) : on la remplace pour notre
générateur. Elle montre : cellules restantes sur N et le pourcentage, l'état, l'autonomie à la consommation actuelle
(en heures, ou en jours au-delà de 48 h), les appareils alimentés et la consommation totale, puis « Électrique :
aucune fumée, il peut tourner à l'intérieur. » (ou l'avertissement de fumées du jeu si l'option est coupée et qu'il
est à l'intérieur). `ISGeneratorInfoWindow.setObject` est enveloppée pour le titre « Générateur à rayons ». Dans le
sous-menu, le titre « Groupe électrogène » des infobulles faites par le jeu devient « Générateur à rayons ».

## 7. Les sons

Le générateur en marche a les sons du générateur du jeu. Le jeu les choisit par la propriété `GeneratorSound` de la
tuile, qui ne peut prendre qu'une valeur déjà connue des tuiles (vérifié : `IsoGenerator.getSoundPrefix`,
`PropertyContainer.set`, `TilePropertyAliasMap.getIDFromPropertyValue`). Piste pour un bourdonnement à lui : la tuile
créée en Lua du Cœur du Visiteur (Knox Visitor), qui ajoute sa valeur à `GeneratorSound` dans `OnInitWorld`, avant
la table des propriétés. Le son de l'action « Insérer des cellules » (`RGEN_CellsIn`, `RGEN_Sounds.txt`) est un
`.wav` fait par `make_assets.py`.

## 8. Le carton de la commande 58-K (0.2.0)

`RayGenerator.RayCellBox` (« Carton de cellules à rayons », 1,5 kg = 12 × 0,1 + 0,3 d'emballage) est fait comme les
boîtes de 12 du jeu (`Base.BatteryBox`, `media/scripts/generated/items/normal.txt`) : colis générique du jeu
(`Icon = Parcel_Small_Food`, `WorldStaticModel = Parcel_Food_Small`), pas de nouvelle image ; `DoubleClickRecipe`
pour le déballer d'un double-clic. La recette `RGEN_UnpackRayCellBox` reprend `UnpackBox12` et
`UnpackBoxOfAdhesiveBandages` (`media/scripts/generated/recipes/recipes_packing.txt`) : action `UnPackBox_Small`,
durée 50, `CanBeDoneInDark`. Le tampon « Commande permanente 58-K » est dans l'infobulle ; le carton se comprend seul
et ne nomme aucun autre mod. Butin : `ou-trouver.md`.

## 9. Le butin

`server/RayGenerator/RGEN_Loot.lua` ajoute la revue, les cellules et le carton à des listes du jeu à
`OnPreDistributionMerge`, avec des poids multipliés par l'option « Multiplicateur de butin du générateur à rayons »
(`LootMultiplier`, 0 = jamais). Les listes sont remplies au chargement, avant que les options de la sauvegarde soient connues : à
`OnInitGlobalModData`, si l'option a changé, le mod retire ses entrées, les remet avec le bon poids et relance
`ItemPickerJava.Parse` (solo et serveur). Depuis la 0.2.7, l'option est aussi relue toutes les 10 minutes de jeu
(`EveryTenMinutes`) : changée sur un serveur en marche, elle compte sans redémarrage. Seuls les meubles remplis après cela en profitent. Pour comparer : la revue
du jeu qui apprend les générateurs (`ElectronicsMag4`) a un poids de 6 dans `CrateGenerator` et de 2 ailleurs ; la
nôtre est plus rare. Chances par meuble : `ou-trouver.md`.

## 10. Ce que le mod change dans le jeu de base

Aucun fichier remplacé. Fonctions enveloppées, qui ne changent rien pour les autres générateurs :
`ISAddFuel.isValid`, `ISAddFuel.complete`, `ISWorldObjectContextMenu.onAddFuelGenerator`,
`ISWorldObjectContextMenu.doAddFuelGenerator`, `ISGeneratorInfoWindow.getRichText`, `ISGeneratorInfoWindow.setObject`,
`ISActivateGenerator.complete` (effacement des fumées, § 5), `ISTakeGenerator.complete` (0.2.8 : le générateur ramassé
reste le bon, et un seul joueur l'emporte).

- **Conflits** : aucun connu. Un mod qui utiliserait la tuile `appliances_misc_01_1` pour son propre générateur
  entrerait en conflit.
- **Retirer le mod** : les générateurs à rayons posés deviennent des générateurs rouges du jeu (la tuile reste, et une
  tuile inconnue de la table donne `Base.Generator`) ⏳ pas essayé ; ceux des inventaires et les cellules
  disparaissent. Faire une copie de la sauvegarde avant.
- **Partie existante** : nouvel objet et nouvelles recettes seulement ; ⏳ pas encore essayé en cours de partie.
- Limites qui viennent du jeu : réservoir et portée (codés en dur ou communs à tous les générateurs) ; très abîmé
  (20 % ou moins), il peut prendre feu ou exploser comme tout générateur du jeu ; l'infobulle de la tuile au survol
  reste celle du jeu.

## 11. Avec les autres mods de la série

Chaque mod marche seul ; Knox Ray Generator ne demande aucun des quatre autres. Les liens sont « doux » : le mod teste
que l'objet de l'autre mod existe (`getScriptManager():FindItem`).

- **Knox Retro Ray Gun** : sa Cellule d'énergie marche (§ 3), option `RayGunCells`, activée par défaut. Sans ce mod,
  l'option ne change rien.
- **Knox Ray Saber** : sa cellule est refusée (§ 3). Le générateur peut alimenter le chargeur de batterie du jeu, sur
  lequel elle se recharge. Le mod a changé de nom, pas ses objets : module `PlasmaSaber`.
- **Knox Visitor** (vérifié dans son code, `KV_SiteServer.lua`, `S.FRIEND_CELLS` et `S.addFriendCells`) : quand la
  caisse « pièces à conviction K-7 » du site du crash est posée, elle reçoit 1 à 2 Cellules à rayons
  (`1 + ZombRand(2)`) si `RayGenerator.RayCell` existe ; aussi 3 à 5 cellules d'énergie de Knox Retro Ray Gun et 1 à
  2 cellules de Knox Ray Saber si ces mods sont là. Elle donne un Rayon et une Lame du Visiteur par compte en
  multijoueur (un de chaque par monde en solo) et **un seul Cœur du Visiteur par monde**. Le Cœur est le vrai
  générateur des visiteurs : énergie sans fin, sa propre tuile et ses propres sons ; le générateur à rayons en est la
  copie humaine, d'après la même promesse des années 50.
- **Générateur à rayons et Cœur du Visiteur dans le même bâtiment : corrigé en 0.2.2.** Chaque mod n'efface les
  fumées que si aucun *autre* générateur qui fume ne tourne dans le bâtiment. Jusqu'à la 0.2.1,
  `S.otherGeneratorRunning` (`RGEN_Server.lua`) comptait le Cœur comme un autre générateur, et `Core.otherFumes`
  (Knox Visitor, jusqu'à sa 0.7.1) comptait le générateur à rayons comme un vrai générateur : aucun des deux
  n'effaçait le drapeau, et le bâtiment restait toxique avec les réglages par défaut (trouvé en relisant le code le
  2026-12-04, pas vu en jeu). Depuis la 0.2.2, `S.otherGeneratorRunning` ignore le Cœur grâce à `RG.isFumelessCore`
  (`RGEN_Core.lua`) : un générateur à la tuile du Cœur, `knoxvisitor_core_01_0` (jusqu'à la 0.2.7, par le type que donne le
  jeu), sauf si l'option de partie
  `KnoxVisitor.CoreEnabled` est coupée (le Cœur brûle alors de l'essence et fume : il compte). C'est donc le générateur à
  rayons qui efface le drapeau ; depuis sa 0.7.2, Knox Visitor le reconnaît aussi. Depuis la 0.2.5 (et Knox Visitor 0.5.12 pour le Cœur),
  chacun des deux masque aussi sa propre case à l'heure pleine (§ 5) : dans une maison qui a les deux, le jeu ne pose
  plus le drapeau. Sans Knox Visitor, aucun générateur n'a cette tuile et rien ne change. Banc : cas « Cœur du Visiteur
  (Knox Visitor) dans le même bâtiment » et 3 mutations.
- **Les papiers de l'histoire** (Knox Visitor, spoiler) expliquent d'où viennent les copies : la revue de 1954 qui
  apprend à monter un pistolet à rayons, le jouet rouge « de l'armée » laissé chez un prêteur sur gages, les
  projecteurs XM-58 de l'armée, « copies de l'objet 57-E ».

## 12. Langues

| Langue | Code | Fichiers |
|---|---|---|
| Anglais | EN | `media/lua/shared/Translate/EN/` (`ContextMenu`, `IG_UI`, `ItemName`, `Recipes`, `Sandbox`, `Tooltip`) |
| Français | FR | `media/lua/shared/Translate/FR/` (mêmes fichiers, plus `Mod.json`) |
| Espagnol | ES, ES_MX, ES_CL, AR | `media/lua/shared/Translate/ES/`, copié tel quel dans `ES_MX/`, `ES_CL/` et `AR/` ; plus `Mod.json` |
| Portugais du Brésil | PTBR | `media/lua/shared/Translate/PTBR/` ; plus `Mod.json` |
| Russe | RU | `media/lua/shared/Translate/RU/` ; plus `Mod.json` |
| Chinois simplifié | CN | `media/lua/shared/Translate/CN/` ; plus `Mod.json` |

Les traductions espagnole, portugaise, russe et chinoise sont faites par IA, corrections bienvenues. Le jeu affiche le
mod dans sa langue ; une phrase qui manque reste en anglais. Vérifié dans le code du jeu 42.22.2 (`sources.md`) :

- l'espagnol du Mexique, du Chili et d'Argentine (`ES_MX`, `ES_CL`, `AR`) ne reprend pas `ES` tout seul (pas de clé `base` dans leur
  `language.json`) : sans la copie, ces joueurs verraient l'anglais. Le russe n'est pas copié en ukrainien ni le
  chinois simplifié en chinois traditionnel ;
- `Mod.json` traduit la description dans la liste des mods ; sans clé `name`, le nom reste « Knox Ray Generator » ;
  le mod n'a pas de `language.json` (il remplacerait la langue du jeu) ;
- le jeu prend lui-même ses polices russe et chinoise ; sa police chinoise (la même que pour le chinois
  traditionnel) n'a pas tous les caractères simplifiés : ceux qui manquent ne s'affichent pas, dans le mod comme dans
  les textes du jeu (aucun caractère du mod ne manque en plus) ⏳ à voir en jeu ;
- contrôle : `essais.md`.
