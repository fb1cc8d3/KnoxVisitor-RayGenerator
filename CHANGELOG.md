# Journal des versions

Légende des tests en jeu : ✅ vu en jeu · ❌ problème vu en jeu · ⏳ pas encore testé.

## 0.2.11 — 01/01/2027

### Ce qui change pour les joueurs
- **La ligne *Insérer des cellules* du menu du générateur n'avait pas d'icône.** Elle montre maintenant celle de la
  cellule à rayons.

### Technique
- `getTexture("Item_RGEN_RayCell")` rend `nil` : l'image d'un mod ne se trouve que par son chemin depuis `media/`, même
  quand un objet l'affiche déjà comme icône. Seules les images du jeu se trouvent par leur nom court (mesuré sur 42.23.0).
  `C.addCellsMenu` cherche maintenant `media/textures/Item_RGEN_RayCell.png`.
- Trouvé par le contrôle `texture-short-name` de pz-modkit 0.5.176.
- Essai hors jeu `dev/test_raygen.lua` : l'icône de la ligne est vérifiée par son chemin. Avec l'ancien appel, le banc échoue.

### Tests en jeu
- ✅ 01/01/2027, 42.23.0, solo, serveur dédié (bob) et partie hébergée (admin) : *Insérer des cellules* montre l'icône de
  la cellule (32x32), vue à l'image. Aucune erreur Lua.

## 0.2.10 — 28/12/2026

### Ce qui change pour les joueurs
- **Générateur entouré de murs ou de meubles** : *Insérer des cellules* est grisée, comme *Ajouter du carburant* du jeu. Le clic ne
  faisait rien, sans rien dire.
- **Serveur** : un jeu modifié pouvait donner à un générateur à rayons une charge sans fin. Elle est refusée.

### Technique
- `C.addCellsMenu` : `luautils.walkAdjTest`, le même chemin que `walkAdj`, sans marcher.
- Un nombre « nan » passe toutes les comparaisons du genre `n < 1` : `RGEN_InsertCellsAction:complete` et `S.checkFuel` testent
  maintenant l'inverse.

### Tests en jeu
- 42.23.0, solo, serveur dédié à deux et partie hébergée, sans erreur Lua du mod : [docs/essais.md](docs/essais.md). La charge sans fin
  demande un jeu modifié : essayée hors jeu seulement.

## 0.2.9 — 28/12/2026 (l'autonomie et le son des cellules)

### Ce qui change pour les joueurs
- **L'autonomie affichée était dix fois trop longue** avec la consommation d'origine du jeu : la fenêtre *Info du groupe électrogène*
  annonçait 1 666 jours pour un générateur qui en tient 166. Elle est juste maintenant, quelle que soit l'option de
  consommation du monde. Le générateur, lui, n'a pas changé : il consomme comme avant.
- **Le son des cellules qu'on insère suit enfin le réglage *Volume des sons* du jeu.** Il l'ignorait : à 2 sur 10, il arrivait à
  pleine force, et même à 0 on l'entendait. C'est un défaut du jeu, qui touche les sons de tous les mods. Il se tait
  maintenant à 0, et baisse avec le reste. À 8 sur 10, il est donc un peu moins fort qu'avant.
- **Ce bruit s'entendait de très loin, à pleine force.** Il porte maintenant à 10 cases, en baissant avec la distance.
- **En chinois, plusieurs phrases disaient le contraire** : la police chinoise du jeu n'a pas le caractère « 没 » (« pas ») et ne
  dessine rien à sa place. « Sans fumées » se lisait « avec fumées ». Ces textes emploient maintenant des mots qu'elle sait écrire.
- Menu *Insérer des cellules* : le nombre de cellules s'écrit entre parenthèses, dans toutes les langues.
- README et page du Workshop : 2,4 % de chance de cellule par étagère d'électronique, et non 2,5 %.

### Technique
- `RG.hoursLeft` : en 42.23, `IsoGenerator:getTotalPowerUsing()` rend déjà des litres par heure, option `GeneratorFuelConsumption`
  comprise. Le mod multipliait encore par cette option (0,1 d'origine).
- Portée : le jeu affaiblit un son à partir de `distanceMin`, 10 cases d'origine. Un son réglé à 10 cases ou moins (`distanceMax`)
  n'était donc jamais affaibli. `distanceMin = 1` ajouté à `RGEN_CellsIn`.
- Volume : `lua/client/RayGenerator/RGEN_Volume.lua`. Le jeu joue un fichier `.wav` dans un groupe à part
  (`FMODManager.channelGroupInGameNonBankSounds`), dont il ne règle jamais le volume. On recopie le réglage dans le volume par son
  du jeu (`GameSound:setUserVolume`), qui ne compte que si `SystemDisabler.setEnableAdvancedSoundOptions(true)`. Le jeu
  remet cette option à faux en quittant la partie : son bouton *Advanced* ne doit pas apparaître dans les options (lu dans le code).
- Nouvel essai hors jeu `dev/test_volume.lua` : 1 son, 5 mutations sur 5.
- `dev/test_raygen.lua` : 21 cas, dont la portée du son et l'autonomie à deux consommations ; son faux générateur rend maintenant
  la même valeur que celui du jeu.

### Tests en jeu
- 42.23.0, solo, serveur dédié à deux et partie hébergée, sans erreur Lua du mod : [docs/essais.md](docs/essais.md).

## 0.2.8 — 28/12/2026 (il reste un générateur à rayons, même sans relancer le jeu)

### Ce qui change pour les joueurs
- **Ajouté à une partie sans quitter le jeu, le générateur à rayons n'était plus reconnu** si un générateur avait tourné ou
  avait été ramassé avant, dans une partie sans le mod : plus d'« Insérer des cellules » dans le menu, des fumées dans la
  maison, et, ramassé, il devenait le générateur rouge du jeu. Il est maintenant reconnu, sans fumées, et ramassé tel quel avec
  sa charge. En solo ; en multijoueur, seul le menu manquait, chez le joueur concerné.
- Reste une limite dans ce cas : tant que le jeu n'est pas relancé, les zombies l'entendent à 20 cases au lieu de 4 et il
  s'use comme celui du jeu. Après avoir ajouté le mod, quittez le jeu et relancez-le.
- **Deux joueurs qui ramassent le même générateur à rayons au même instant** pouvaient en recevoir un chacun. Un seul l'obtient.
- **Menu « Insérer des cellules »** : « Remplir : 3 cellules » s'affichait même quand 3 cellules ne remplissaient pas le générateur ;
  « Remplir » n'est dit que s'il sera plein. Et à 81 % avec *Cellules pour un plein* à 5, il se disait plein : il n'a plus de place
  pour une cellule entière, et le dit.
- **README et page Workshop** : ils disaient que le groupe électrogène pouvait être posé au sol à côté de vous pour la
  fabrication. Le jeu ne voit pas un groupe posé : il faut l'avoir en main.

### Technique
- `RGEN_Core.lua` (`RG.isRayGenerator`, `RG.isFumelessCore`) : reconnus par la tuile (`RG.tileOf`), plus par
  `IsoGenerator.getGeneratorItemType`, qui lit une liste privée faite une seule fois par lancement du jeu.
- `RGEN_Server.lua` (`S.wrapTakeGenerator`) : le temps de `ISTakeGenerator.complete`, `instanceItem` rend notre objet à la place
  du type que donne cette liste. Rien ne change quand la liste est bonne. Un générateur déjà pris (`getObjectIndex() == -1`) est refusé.
- `dev/test_raygen.lua` : 20 cas, 87 mutations sur 87.

### Tests en jeu
- ✅ Solo, 28/12/2026, banc de pz-modkit, filmé : [docs/essais.md](docs/essais.md).
- ✅ Même jour, filmé, deux joueurs et un seul générateur. Partie hébergée : les deux ramassages finissent à la même milliseconde, un seul
  l'obtient. Serveur dédié : 8 essais, un seul l'obtient à chaque fois.
- ✅ Menu « Insérer des cellules », même jour, trois modes : avec 3 cellules, « 3 cellules » ; avec assez de cellules (serveur dédié),
  « Remplir : 17 cellules », et +85 % pour une charge de 15 %.

## 0.2.7 — 28/12/2026 (les cellules rangées dans un sac entrent dans le générateur)

**Correction.** « Insérer des cellules » avec des cellules rangées dans un sac ne faisait rien : elles étaient comptées
dans l'infobulle, le personnage marchait jusqu'au générateur, et les cellules restaient dans le sac, sans message. Avec
quelques cellules en poche et le reste dans un sac, seules celles de la poche entraient. Le mod demandait les transferts
vers l'inventaire, puis la marche ; or la marche du jeu commence par vider la file d'actions du personnage : les
transferts étaient perdus. En solo comme en multijoueur. Point noté ⏳ depuis la 0.1.0. Rien ne change pour un générateur
déjà posé.

### Ce qui change pour les joueurs
- Les cellules portées dans un sac entrent dans le générateur, comme celles de l'inventaire.
- Double-cliquer sur le Carton de cellules à rayons ne faisait rien. Le carton se déballe maintenant en 12 cellules.
- L'infobulle de « 5 cellules » et de « Remplir » annonçait trop de charge quand l'option *Cellules pour un plein* ne
  divise pas 100 (à 30 cellules, 5 cellules : 20 % au lieu de 17). Les infobulles des objets disent maintenant que « 20 »
  est la valeur par défaut, dans les 9 langues.
- « Insérer des cellules » prenait aussi les cellules mises en favori, par exemple celles gardées pour le pistolet à
  rayons ; on ne peut pas les ressortir du générateur. Elles restent maintenant sur le joueur, et le menu le dit.
- L'infobulle d'*Assembler un générateur à rayons* prévient que l'essence restée dans le générateur utilisé est perdue :
  elle disparaissait sans un mot. Le jeu n'a pas d'action pour vider un générateur.
- « Afficher les recettes » sur la revue ouvrait une liste vide. L'assemblage y est maintenant.
- Multijoueur : deux générateurs à rayons sur la même case, dont un éteint posé en second, et les fumées revenaient dans le
  bâtiment à chaque heure. L'allumé reste sans fumées.
- Un groupe à essence allumé sur la même case qu'un générateur à rayons perdait ses fumées : il tournait dans une maison
  sans danger. Il fume comme les autres.
- **Option *Multiplicateur de butin du générateur à rayons* changée sur un serveur en marche** : elle ne comptait qu'au redémarrage suivant. Elle est maintenant
  prise en compte en 10 minutes de jeu, pour les meubles pas encore ouverts.

- L'infobulle du générateur tenait sur une seule ligne, plus large que bien des écrans. Elle est coupée, dans les 9 langues.

### Technique
- `client/RayGenerator/RGEN_Client.lua`, `C.insert` : la marche (`luautils.walkAdj`) d'abord, puis les transferts, puis
  les actions.
- `RGEN_Items.txt` : `DoubleClickRecipe` avec son module (`RayGenerator.RGEN_UnpackRayCellBox`). Sans lui,
  `getCraftRecipe` ne cherche que dans `Base`, comme pour Retro Ray Gun 0.1.0.
- `dev/test_raygen.lua` : la marche factice vide la file, comme celle du jeu, et les transferts passent par la file ; 19
  cas (2 nouveaux : cellules dans un sac, du menu au réservoir ; cellules en favori ; l'ancien code y échoue),
  78 mutations (14 nouvelles), toutes attrapées.
- `RGEN_Server.lua` : `S.known` a pour clé le générateur, plus sa case ; le dernier enregistré y remplaçait l'autre. Vérifié
  aussi hors jeu avec les vraies classes du jeu 42.23 (deux `IsoGenerator` sur une case, bâtiment toxique ou non).
- `S.maskSquares` ne marque plus « extérieur » une case où tourne aussi un générateur qui fume (`RG.smokes`) : le jeu lit
  cette marque pour tous les générateurs de la case.
- `RG.freeCells` (`shared/RayGenerator/RGEN_Core.lua`) : les cellules d'un type sans les favorites, pour le menu et pour
  l'action (donc aussi sur le serveur).
- `RGEN_Recipes.txt` : `RGEN_AssembleRayGenerator` dans `module Base`. Une revue ne donne que le nom court d'une recette, que
  le jeu ne cherche que là (essayé avec les vraies classes du jeu 42.23.0). La recette déjà apprise le reste.
- `RGEN_Recipes.txt` : `Tooltip` de la recette ; deux nouvelles clés de texte dans les 9 langues.
- Trouvé par la nouvelle règle `walk-clears-queue` du lint de pz-modkit 0.5.135.
- README (anglais et français, essais), `docs/technique.md` § 4, `docs/essais.md`.

### Tests en jeu (banc de pz-modkit, jeu 42.23.0)
- ❌ Témoin, 0.2.6, solo : 5 Cellules à rayons dans un sac, « Remplir » : charge 0, les 5 cellules toujours dans le sac.
- ✅ 0.2.7, même essai en solo, sur serveur dédié (bob) et en partie hébergée (alice, invitée) : charge 2,50 sur 10, plus
  aucune cellule ; le serveur est d'accord ; 0 erreur Lua. Filmé.
- ✅ Serveur dédié, partie hébergée et solo (28/12/2026) : 12 cellules dont 8 en favori, « Remplir » : 4 insérées, les 8 gardées ;
  le menu les annonce.
- ✅ Serveur dédié : « Afficher les recettes » sur la revue ; double-clic sur le carton, 12 cellules ; deux générateurs à rayons sur
  une case dans un bâtiment, sans fumées.
- ⏳ L'infobulle de la recette, et un groupe à essence sur la même case.

## 0.2.6 — 17/12/2026 (« Remplir » met aussi les cellules du Retro Ray Gun en multijoueur)

Publiée sur GitHub le 17/12/2026 ; pas encore envoyée sur le Workshop, qui reste en 0.2.5.

**Correction.** En multijoueur, « Insérer des cellules » > « Remplir » avec des Cellules à rayons et des Cellules
d'énergie de Knox Retro Ray Gun ne mettait que les premières : les autres restaient dans l'inventaire, sans message.
Trouvé pendant la campagne d'essais de la série Knox et de Deadhide (banc multijoueur de pz-modkit, 17/12/2026).
Le menu lance une action par sorte de cellule. Le serveur retire les cellules et ajoute la charge avant que l'action
finisse chez le joueur ; chez lui, l'action recomptait les cellules à chaque image, n'en trouvait plus, et s'arrêtait
au lieu de finir. Or un arrêt vide toute la file d'actions du joueur : la seconde action disparaissait. La charge de
la première était bien ajoutée. Le solo n'avait pas ce défaut. Rien ne change pour un générateur déjà posé.

### Ce qui change pour les joueurs
- En multijoueur, « Remplir » met toutes les cellules acceptées, des deux mods, jusqu'au plein.

### Technique
- `shared/TimedActions/RayGenerator/RGEN_InsertCellsAction.lua` : une fois l'action commencée (`start`) dans le jeu
  d'un joueur, `isValid` ne regarde plus que le générateur et le type de cellule ; `complete()` revérifie tout sur le
  serveur, comme avant (le jeu fait de même pour `ISInsertMagazine`).
- `dev/test_raygen.lua` : 17 cas (1 nouveau : serveur passé avant le joueur, solo, générateur retiré), 64 mutations
  (2 nouvelles), toutes attrapées.
- README (anglais et français, essais), `docs/technique.md` § 4, `docs/multijoueur.md`, `docs/essais.md`.

### Tests en jeu (banc multijoueur de pz-modkit, jeu 42.23.0, les 6 mods de la série et Deadhide ensemble)
- ❌ puis ✅ Partie hébergée (admin et alice), 0.2.5 : 5 Cellules à rayons mises, les 5 Cellules d'énergie restées
  (trace : `start`, puis `isValid` faux et `stop`) ; correctif posé à chaud dans le jeu de l'hôte : 2 Cellules à rayons
  et 4 Cellules d'énergie mises, plein, les deux actions finies par `perform`.
- ✅ Même partie : essence refusée (`ISAddFuel` invalide), Cellule de sabre jamais prise ; allumé quatre heures pleines
  dans la maison (temps x40) : aucune image toxique sur le serveur ni chez l'hôte ni chez alice ; le générateur du jeu
  au même endroit (témoin) rend la maison toxique aussitôt ; charge mise à 3, alice envoie 10 depuis son jeu : annulé
  partout (2,998), alors que le témoin sans le contrôle du mod passe à 10 partout ; éteint, débranché, ramassé puis
  reposé : charge gardée (2,998).
- ✅ Serveur dédié (bob et alice), 0.2.6 : 3 Cellules à rayons et 3 Cellules d'énergie mises d'un coup (3,0), Cellule de
  sabre restée ; filmé (`Films/KnoxVisitor-RayGenerator/campagne_01_remplir_deux_cellules_026.mov`). La caisse K-7 de
  Knox Visitor contenait 2 Cellules à rayons.
- ✅ Solo, 0.2.6 : la même chose (3,0), filmé ; trois heures allumé : aucune image toxique.
- ⏳ Bruit pour les zombies : 6 zombies à 12 cases dehors, puis 3 à 6 cases dans la maison, joueurs invisibles puis
  éloignés de 35 cases : ni le générateur à rayons ni le générateur du jeu ne les attirent nettement en 80 à 120 s ;
  l'essai ne distingue pas les deux.

## 0.2.5 — 16/12/2026 (plus de fumées du tout)

**Correction : plus de fumées du tout, même une seconde par heure.** Le jeu rend toxique le bâtiment d'un générateur
allumé à l'intérieur, à l'allumage puis à chaque heure pleine. Jusqu'à la 0.2.4, le serveur effaçait ce drapeau à
chaque tick : il restait une image par heure pleine, assez pour que l'icône des fumées passe et que le personnage soit
blessé une fois. Sur un serveur, c'est le serveur lui-même qui blesse sa copie du joueur : environ 12 points de santé
au haut du torse à chaque heure pleine, jusqu'à la mort à force (même défaut mesuré sur le Cœur du Visiteur de Knox
Visitor, signalé par un joueur le 14/12/2026). Depuis la 0.2.5, le jeu ne pose plus du tout le drapeau à l'heure
pleine, et celui qui viendrait quand même est effacé avant de blesser. Un générateur à essence dans le même bâtiment
garde ses fumées, comme avant.

Technique (`docs/technique.md` § 5) :

- `RGEN_Server.lua` : **masque horaire** ; à `EveryHours`, la case de chaque générateur à rayons allumé d'un bâtiment
  est marquée « extérieur » (`IsoFlagType.exterior`), puis rendue deux ticks plus tard : `IsoGenerator.update` ne rend
  le bâtiment toxique que si sa case n'est pas « extérieur ». Un générateur posé dans la dernière minute est relu à ce
  moment-là.
- `RGEN_Server.lua` : `ISActivateGenerator.complete` enveloppée ; un générateur à rayons allumé voit ses fumées
  effacées dans la foulée (au lieu du tick suivant), et allumer ou éteindre n'importe quel générateur fait recompter
  son bâtiment (un générateur à essence allumé gardait sinon jusqu'à 60 ticks une réponse « pas d'essence ici »).
- `RGEN_Core.lua` : **garde du personnage** (`RG.guardPlayer`, `OnPlayerUpdate`, solo et chaque joueur) : le drapeau
  est effacé juste avant la blessure s'il ne vient que d'un générateur à rayons. `RG.otherFumes` (venue de
  `S.otherGeneratorRunning`) ne compte plus un générateur à essence posé sur une case « extérieur ».
- `dev/test_raygen.lua` : 16 cas (5 nouveaux, dans l'ordre des évènements mesuré en jeu), 62 mutations (26 nouvelles) ;
  une mutation dont le texte n'est plus dans le fichier compte comme survivante (une ancienne ne testait plus rien).
- README (anglais et français, paragraphe technique), `docs/technique.md`, `docs/multijoueur.md`, `docs/essais.md`.

**Tests** :

- Hors jeu ✅ : `dev/test_raygen.lua`, 16 cas, mutations 62 / 62 ; pz-modkit 0.5.94 `lint_mod` 0 erreur, 0
  avertissement ; `check_kahlua` : pire fonction 34 locales.
- En jeu ✅ (banc multijoueur de pz-modkit, jeu 42.23.0, 16/12/2026, Ray Generator seul, temps x40), chaque mode
  avec un témoin (le même essai sans le masque horaire) :
  - serveur dédié, bob et alice dans la maison du générateur : 12 heures pleines, santé des deux joueurs vue par le
    serveur restée à 100, aucun drapeau posé (aucun effacement, ni au serveur ni dans les jeux) ; témoin, 10 heures :
    -11,9 au haut du torse à chaque heure pleine pour chacun (le serveur efface bien au tick, trop tard) ; masque
    remis : plus aucune perte. Allumage : `setActivated(true)` pose le drapeau aussitôt (5 fois sur 5), l'action
    enveloppée l'efface aussitôt (5 fois sur 5), aucune perte ;
  - partie hébergée, admin et alice : 10 heures pleines, aucune perte, aucun effacement ; témoin, 5 heures : -11,8 à
    chaque heure pleine pour chacun (revenus à 100 au relevé suivant, contrairement au dédié) ; masque remis, 6
    heures : aucune perte ;
  - solo : deux sommeils de 6,3 heures à côté du générateur, réveil à l'heure prévue, santé pleine, aucune mise à jour
    toxique ; témoin (masque et garde retirés, effacement au tick seul, comme la 0.2.4) : une mise à jour toxique à
    chaque heure pleine, sans perte mesurable. Le témoin s'est réveillé au bout de 3 heures au lieu de 7 : pas relié
    aux fumées (le jeu réveille au hasard par des cauchemars, `SleepingEvent`, qui ne lit pas la toxicité).
  - Aucune erreur Lua dans les trois modes.
- Essai refait en jeu ✅ le 16/12/2026 avec Knox Visitor 0.5.12 (même correction pour le Cœur) : trois maisons
  voisines, l'une avec un générateur à rayons, l'autre avec le Cœur du Visiteur, la troisième avec un générateur à
  essence (témoin), tous allumés par l'action du jeu, sans mode dieu, temps x40 :
  - serveur dédié (Muldraugh) : 10 heures puis une nuit (alice 6,3 heures de sommeil à côté du générateur à rayons,
    bob 7,7 heures à côté du Cœur, réveils à l'heure prévue) ; santé vue par le serveur toujours à 100 ; maisons des
    rayons et du Cœur jamais toxiques (0 tick) ; chaque jeu n'a reçu pour elles qu'un « toxique » suivi d'un « sain »
    0,1 seconde plus tard, à l'allumage. Témoin : maison à essence toxique tout du long (un paquet par heure pleine) ;
    alice, envoyée dedans, perd 11,7 au torse à chaque tick, jusqu'à 0,2 ;
  - partie hébergée (Rosewood) : 9 heures puis une nuit (7,7 heures de sommeil pour admin et alice), même résultat ;
    témoin : alice à 0,2 au torse dans la maison à essence ;
  - solo (Muldraugh) : deux sommeils de 6,3 heures, à côté du générateur à rayons puis du Cœur, réveils à l'heure
    prévue, aucune mise à jour toxique, santé pleine ; témoin : 100 → 56 au torse en une heure dans la maison à
    essence ;
  - aucune erreur Lua.

## 0.2.4 — 06/12/2026

**L'espagnol aussi pour l'Argentine.** Un joueur dont le jeu est en espagnol d'Argentine voyait le mod en anglais. La
langue « Español (Argentina) » du jeu (`AR`) ne reprend pas l'espagnol d'elle-même : son `language.json` n'a pas de
clé `base`, comme `ES_MX` et `ES_CL`, que le mod recopie déjà. Il manquait le dossier `AR`. Trouvé par pz-modkit
(`check_translations`), corrigé par son outil `fix_translations`. Rien d'autre ne change, ni dans le monde ni dans une
partie en cours.

- `Translate/AR/` : copie exacte de `ES` (7 fichiers), comme `ES_MX` et `ES_CL`.
- `dev/test_raygen.lua` : `AR` dans les langues contrôlées.
- README (langues), `docs/technique.md`, `docs/sources.md`, `docs/essais.md`, `workshop.txt`.

**Tests** :

- Hors jeu ✅ : `dev/test_raygen.lua`, 11 cas (solo, serveur, joueur).
- En jeu ⏳ : pas encore essayé avec un jeu en espagnol d'Argentine.

## 0.2.3 — 05/12/2026

**Correction : la recette d'assemblage consomme la batterie de voiture.** Jusqu'à la 0.2.2, « Assembler un générateur
à rayons » vidait la batterie de voiture (charge 1,00 → 0) mais la laissait dans l'inventaire (vu en jeu en solo le
05/12/2026, essai ci-dessous). L'ingrédient avait `flags[ItemCount]` sans `mode:destroy` : le jeu prenait les
utilisations de la batterie au lieu de la batterie elle-même. Il porte maintenant `flags[ItemCount] mode:destroy`,
comme la recette du jeu qui met une pile dans une lampe torche (`recipes_electrical.txt`, `item 1 [Base.Battery]
flags[ItemCount] mode:destroy`). Une batterie de voiture vide ou chargée convient toujours, et elle est consommée.

- `RGEN_Recipes.txt` : `mode:destroy` sur la batterie de voiture de `RGEN_AssembleRayGenerator`. Les recettes des
  cellules ne changent pas (elles prennent bien 2 % de la charge, la batterie reste).
- README (anglais et français), page Workshop, `docs/essais.md` : version 0.2.3, bug noté corrigé.

Tests :
- ✅ en jeu, solo (`-debug`), le 05/12/2026 : fabriqué avec une batterie de voiture **vide** (charge 0) : recette
  possible, puis plus aucune batterie de voiture dans l'inventaire ; groupe électrogène, amplis et ampoule consommés ;
  le générateur à rayons arrive posé au sol. Aucune erreur du mod.
- ⏳ multijoueur : pas refait. En multijoueur, la recette est faite par le serveur avec le même script
  (`ISHandcraftAction:complete`, jeu 42.22) ; le changement ne touche que ce script.

## 0.2.2 — 04/12/2026

**Essai en jeu, le 05/12/2026** (essai multijoueur local de la série Knox : un serveur dédié et deux jeux sur un même
Mac). Le joueur 2 pose le générateur à rayons dans une maison, le branche, y met 20 cellules (de 0 à 100 %) et
l'allume ; le joueur 1 allume un Cœur du Visiteur de Knox Visitor dans le même bâtiment. ✅ Le serveur voit les deux
machines allumées et la maison **pas toxique** : la correction ci-dessous marche. La charge baisse lentement
(99,96 %). Le courant de la maison venait encore du réseau (premier jour de ce monde d'essai) : il ne prouve rien.

**Essai en solo, le 05/12/2026 au soir** (mode debug, réseau électrique coupé, avec Knox Retro Ray Gun). ✅ La revue
apprend la recette ; le générateur fabriqué arrive posé au sol ; le modèle 3D s'affiche ; branché, 5 cellules = 25 %,
« Remplir » = 100 %, puis « Insérer des cellules » grisé ; allumé, les 194 cases de la maison ont le courant, le
bâtiment n'est pas toxique et la fenêtre d'infos dit « aucune fumée » ; aucune option de carburant avec un bidon en
main ; ramassé, il garde sa charge ; le carton donne 12 cellules ; la recette des cellules à la batterie de voiture
prend 2 % de sa charge pour 4 cellules ; les cellules de Knox Retro Ray Gun sont comptées. Aucune erreur du mod.
⚠️ La recette d'assemblage vide la batterie de voiture (1,00 → 0) mais la laisse dans l'inventaire : il manque
`mode:destroy` à cet ingrédient (comme `item 1 [Base.Battery] flags[ItemCount] mode:destroy` dans une recette du
jeu). Corrigé en 0.2.3.

**Correction : générateur à rayons et Cœur du Visiteur (Knox Visitor) dans le même bâtiment.** Jusqu'à la 0.2.1,
chaque mod comptait la machine de l'autre comme un générateur qui fume, et aucun n'effaçait les fumées : avec les
réglages par défaut, le bâtiment restait toxique (trouvé en relisant le code le 2026-12-04, pas vu en jeu).
Maintenant le générateur à rayons ne compte plus le Cœur tant que l'option de Knox Visitor « Cœur du Visiteur :
énergie sans fin » est active (par défaut) : le bâtiment est assaini. Option coupée, le Cœur brûle de l'essence et
fume : il compte, comme un générateur à essence.

- `RGEN_Core.lua` : `RG.isFumelessCore`, un générateur dont `IsoGenerator.getGeneratorItemType()` vaut
  `KnoxVisitor.VisitorCore`, sauf si `SandboxVars.KnoxVisitor.CoreEnabled` est coupée. `RGEN_Server.lua` :
  `S.otherGeneratorRunning` l'ignore. Sans Knox Visitor, rien ne change. Knox Visitor n'a pas besoin de changer :
  c'est le générateur à rayons qui efface les fumées du bâtiment.
- README (anglais et français) et `docs/` : l'avertissement ⚠️ est retiré.

Tests :
- ✅ banc hors jeu : 11 cas TOUT OK, dont un nouveau « Cœur du Visiteur (Knox Visitor) dans le même bâtiment »
  (option par défaut, coupée, remise ; avec un générateur à essence en plus) ; mutations 36 sur 36 (3 nouvelles,
  dont le retour au code de la 0.2.1) ; `kahlua_limits.py` 0 fonction au-dessus de 200 locales ;
  `check_translations.py` 0 erreur ; `check_readme.py` 0 erreur.
- ⏳ en jeu : générateur à rayons et Cœur allumés dans la même maison : pas de fatigue qui monte, fenêtre d'infos sans
  avertissement.

## 0.2.1 — 04/12/2026

**Essai du 04/12/2026 (soir)**, solo, `-debug`, dans une partie de Knox Visitor. Vu dans le journal, sans erreur du
mod : un générateur à rayons, posé par le joueur en mode debug sur le site du crash (2959, 11783, niveau 2), vide ; « Insérer des cellules » avec
1 cellule : carburant 0,50 sur 10, soit 5 % (option « Cellules pour un plein » à 20) ✅ ; partie rechargée : toujours
0,50 ✅. Usine de radios de Louisville visitée : pas de carton trouvé (≈ 9,3 % par meuble : ce n'est pas encore un
problème). ⏳ Pas encore vu : le carton 58-K, 5 cellules et « remplir », le courant dans la maison, les langues, le
multijoueur.

- `Translate/FR/Mod.json` : la description de la liste des mods en français aussi.

**Quatre langues de plus : espagnol, portugais du Brésil, russe et chinois simplifié.** Traductions faites par IA,
annoncées comme telles sur la page Workshop (« corrections welcome »).

- `Translate/ES`, `PTBR`, `RU`, `CN` : les 34 textes des fichiers EN, mêmes paramètres (`%1`, `%%`) et
  balises (`<br>`) ; les noms du jeu sont repris tels que le jeu les écrit dans chaque langue, par exemple
  « Elaboración > Electricidad », « Fabricação > Elétrica », « Создание предметов > Электроника », « 制作 > 电工 » (fenêtre et catégorie d'artisanat du jeu, dans l'infobulle « il faut des cellules »). Registre du jeu : tutoiement en espagnol, « você » en portugais, vouvoiement en russe, point décimal
  partout (le jeu écrit « 2.5 »), ponctuation demi-chasse en chinois comme le jeu. Le nom du mod reste en anglais.
- `Translate/ES_MX`, `ES_CL` : copies de `ES`. Vérifié dans le jeu 42.22.2 : la langue de secours d'une langue est la
  clé `base` de son `language.json` (`LanguageFile`, `Translator.forLanguageStack`) ; ES_MX et ES_CL n'en ont pas,
  donc sans copie ces joueurs verraient l'anglais. Le russe n'est pas copié en ukrainien ni le chinois simplifié en
  chinois traditionnel.
- `Mod.json` (ES, PTBR, RU, CN et copies) : la description de la liste des mods est traduite
  (`Translator.readModTranslation`, appelé à la lecture de chaque `mod.info`) ; sans clé `name`, le nom reste
  « Knox Ray Generator ».
- Polices : rien à livrer, le jeu prend ses polices russe et chinoise selon la langue (`TextManager.Init`). Sa police
  chinoise (la même que pour le chinois traditionnel) n'a pas tous les caractères simplifiés : ceux qui manquent ne
  s'affichent pas, exactement comme dans les textes chinois du jeu (aucun caractère du mod ne manque en plus).
- Banc : `dev/test_raygen.lua` (cas « fichiers ») compare maintenant chaque langue à EN fichier par fichier, exige chaque clé du code Lua, chaque recette, objet et option dans les 8 dossiers, et un `Mod.json` avec la description ; mutations 33 / 33 attrapées.
- README : section « Langues » et « Sources et outils » ; `mod/workshop.txt` : ligne « Languages: … ».

Contrôles hors jeu : `check_translations.py . --game …` 0 erreur ; `lua dev/test_raygen.lua` 10 cas TOUT OK ; `lua dev/test_raygen.lua --mutations` 33 / 33 ; `check_readme.py` 0 erreur.

### ⏳ À essayer en jeu

1. Options > Langue > Español (España), puis Español (México) : noms, infobulles, menus et options de partie en
   espagnol ; description traduite dans la liste des mods.
2. Même chose en Português (Brasil), Russian et Chinese (Simplified) ; en chinois, des caractères peuvent manquer
   (police du jeu), comme dans les menus du jeu.

## 0.2.0 — 03/12/2026 (pas encore essayée en jeu)

**La commande 58-K.** L'usine de radios de Louisville, la seule de la carte (12552, 3700, sur la Dixie Highway),
garde des **cartons de 12 cellules à rayons**, tamponnés « Commande permanente 58-K ». C'est l'étape 7 de la feuille
de route de l'histoire de la série Knox Visitor ; le carton se comprend seul et ne nomme aucun autre mod.

- Objet `RayGenerator.RayCellBox` (« Carton de cellules à rayons », 1,5 kg) : comme les boîtes de 12 du jeu
  (`Base.BatteryBox`) : colis générique du jeu (`Parcel_Small_Food`, `Parcel_Food_Small`), pas de nouvelle image.
- Recette `RGEN_UnpackRayCellBox` (« Déballer les cellules à rayons ») : 1 carton → 12 cellules, l'action et la
  durée du jeu pour les boîtes de 12 (`UnPackBox_Small`, 50), possible dans le noir ; aussi par double-clic.
- Butin : poids 3 dans `RadioFactoryComponents` (4 tirages par meuble), tirée seulement par l'atelier, le stockage
  et l'expédition de l'usine de radios, et par deux autres pièces d'expédition de radios (West Point, et à l'est de
  Louisville près de l'aéroport) : **≈ 9,3 % par meuble** (`loot_chance.py`, préréglage Apocalypse). L'option
  « Multiplicateur de butin » s'applique aussi.
- README : section « Le carton de la commande 58-K » avec le plan de l'usine et la carte du comté (`pz_map.py`).

Bancs : `lua dev/test_raygen.lua` 10 cas OK (le carton : double-clic = déballer, 1 → 12, action du jeu ; icône et
modèle du jeu prouvés par les scripts du jeu ; butin à l'usine seulement) ; mutations 33 attrapées sur 33 (2 de
plus).

### ⏳ À essayer en jeu

1. Aller à l'usine de radios de Louisville (12552, 3700) avec `-debug`, fouiller les meubles : trouver un carton.
2. Double-cliquer dessus : 12 cellules ; le carton disparaît. Au sol, il a l'aspect d'un colis.
3. Multijoueur : un autre joueur voit les mêmes meubles (butin du serveur).

## 0.1.2 — 01/12/2026

**Textes de l'histoire de la série.** Le 01/12/2026, le joueur a validé l'histoire de la série Knox Visitor (relecture
de la bible, décisions 1A 2A 3A 4C 5A) : une seule promesse des années 50 et deux constructeurs. Des bricoleurs ont
monté, d'après les revues, des copies qui marchent à moitié ; les visiteurs ont fait les vrais objets. Le générateur
n'est donc plus « copié sur une source d'énergie qui n'est pas de ce monde » : une revue des années 50 ne pouvait pas
copier un objet tombé en 1993. Seuls des textes changent ; le code, les objets, leurs noms, les clés de traduction et
le butin ne changent pas.

- **Infobulle du générateur** (`Tooltip_RGEN_RayGenerator`) : « Un générateur fait maison, rouge et chrome, d'après
  une revue des années 50 qui promettait « l'énergie sans fin dans chaque foyer ». Il n'est pas sans fin : il marche
  aux cellules (20 pour un plein), sans fumées, presque sans bruit. Se pose et se branche comme un générateur du
  jeu. » (EN : …from a 1950s magazine that promised "endless power in every home". It is not endless: …).
- **Description dans la liste des mods** (`mod.info`) : « A home-built generator from the plans of a 1950s magazine.
  It runs on cells, gives off no fumes and is quiet. Goes with Knox Visitor (optional). » Avant : « …copied from an
  alien power source ».
- **Option `RayGunCells`** (`Sandbox_RayGenerator_RayGunCells` et son infobulle, FR et EN) : le mod s'appelle
  « Knox Retro Ray Gun ».
- **Section « La série Knox Visitor »** du README et de `workshop.txt`, la même mot pour mot dans les quatre mods
  (Knox Retro Ray Gun, Knox Ray Saber, Knox Ray Generator, Knox Parachute) : la phrase de la série (« Dans les
  années 50, les revues pulp et la télé pour enfants promettaient… », **cinq mods**), un paragraphe sur les vrais
  objets, et un tableau promesse / vrai objet / version humaine / mod / comment l'obtenir, avec la ligne de Knox
  Parachute. Ensuite, un paragraphe propre à ce mod. Noms longs « Knox … » dans `workshop.txt`.
- README : introduction, ligne de version, nom à cocher (« Knox Ray Generator »), noms longs des autres mods (option
  `RayGunCells`, compatibilité), source « Histoire de la série ».
- Pas encore : la signature « Docteur Mardi » sur la revue du générateur, renvoyée à la V3 de l'histoire.

Tests :
- ✅ 0.1.0 : se charge sans erreur (01/12/2026, solo, `-debug`, avec les autres mods de la série ; `console.txt`).
- ⏳ 0.1.1 et 0.1.2 : pas encore chargées en jeu.
- ⏳ en jeu : la nouvelle infobulle du générateur, le nom de l'option « Accepter les cellules du Knox Retro Ray Gun »,
  la description dans la liste des mods.
- Bancs : `lua dev/test_raygen.lua` 10 cas ✅, `--mutations` 31 attrapées ✅ ; `kahlua_limits.py` 0 fonction
  au-dessus de 200 locales ✅ ; `check_readme` 0 erreur ✅ ; JSON lus, mêmes clés en FR et en EN ✅.

## 0.1.1 — 01/12/2026

**Nom du mod : « Knox Ray Generator ».** Demande du joueur : les mods de la série Knox Visitor portent « Knox » devant
leur nom dans la liste des mods du jeu. Changent : `mod.info` (`name`), la page d'options de la partie
(`Sandbox_RayGenerator`, FR et EN), le titre et la liste des mods liés de `workshop.txt`, le README. Ne changent pas :
le Mod ID `RayGenerator`, les objets et leurs noms.

- ✅ 0.1.0 : se charge sans erreur (01/12/2026, solo, `-debug`, avec les autres mods de la série ; `console.txt`).
- ⏳ 0.1.1 : le nom « Knox Ray Generator » dans la liste des mods et sur la page d'options.
- Bancs : `lua dev/test_raygen.lua` 10 cas ✅ ; `check_readme` 0 erreur ✅.

## 0.1.0 — 30/11/2026

Première version : le générateur à rayons, copie humaine du Cœur du Visiteur (mod Knox Visitor).

- **Générateur à rayons** (`RayGenerator.RayGenerator`) : un vrai générateur du jeu, modèle 3D « Le Bocal » (choix V1
  du joueur), texture usée dans le style du jeu. Tuile `appliances_misc_01_1`, modèle lié à la tuile par un bloc
  `spriteModel`.
- **Aux cellules** : 20 Cellules à rayons (`RayGenerator.RayCell`) pour un plein (option 5 à 100). « Ajouter du
  carburant » remplacé par « Insérer des cellules » (1, 5, remplir), même allumé ; l'essence est refusée partout.
  Cellules du Retro Ray Gun acceptées si ce mod est actif (option) ; cellules du Ray Saber jamais.
- **Mieux que le jeu** : pas de fumées dans un bâtiment (le serveur efface le drapeau toxique), bruit 4 cases (2 dans
  une pièce), usure 1 chance sur 120 par heure (rouge du jeu : 30).
- **Recettes** : assembler le générateur (revue ou Électricité 8 ; Électricité 5, tournevis, clé, un générateur du
  jeu, une batterie de voiture, 2 amplificateurs, 4 fils, 15 Pièces électroniques, une ampoule verte) ; cellules
  (demi-pile ou 2 % de batterie de voiture + 2 Pièces électroniques → 4).
- **Butin** : la revue et quelques cellules, rarement (magasins d'électronique, quincailleries, présentoirs,
  dépôts de l'armée).
- **Fenêtre d'infos** : cellules, état, autonomie, « aucune fumée ».
- **Options de partie** (page Ray Generator) : CellsPerTank, NoFumes, RayGunCells, LootMultiplier.
- **Multijoueur** : les cellules sont retirées et la charge ajoutée par le serveur (complete de l'action) ; le
  serveur annule toute autre hausse de la charge.
- Hors jeu : `dev/test_raygen.lua` (10 cas en solo, serveur et joueur, 31 mutations toutes attrapées).
- **Série** : section « La série Knox Visitor » du README, la même dans les quatre mods (tableau original ↔ copie avec les dépôts, chaque mod marche seul, caisse K-7, cellules acceptées ou refusées par Ray Generator), et une ligne sur la série dans `workshop.txt`.

### Tests en jeu

- ⏳ Le modèle 3D s'affiche à la place du générateur rouge, bien tourné (cadrans à gauche, batterie à droite).
- ⏳ La recette apparaît après la revue ; elle marche en tenant un générateur à deux mains ; où arrive le générateur fabriqué (mains ou sol).
- ⏳ Poser, brancher, allumer : la maison a le courant ; ramasser rend un générateur à rayons avec sa charge.
- ⏳ « Insérer des cellules » : 1, 5, remplir ; cellules prises dans un sac (❌ vu le 26/12/2026, corrigé en 0.2.7) ; plein = grisé.
- ⏳ Pas de « Ajouter du carburant » avec un bidon d'essence en main.
- ⏳ Allumé dans la maison : pas de fumées (pas de fatigue qui monte), fenêtre d'infos sans avertissement.
- ⏳ Zombies : ne viennent pas de loin au bruit.
- ⏳ Recettes des cellules (pile, batterie de voiture).
- ⏳ Avec Retro Ray Gun : ses cellules dans le menu.
- ⏳ Multijoueur (Héberger + un deuxième ordinateur).
