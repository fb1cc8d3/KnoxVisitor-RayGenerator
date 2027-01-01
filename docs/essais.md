# Essais

Les résultats, version par version, sont dans [`../CHANGELOG.md`](../CHANGELOG.md) (✅ vu en jeu, ❌ problème vu en
jeu, ⏳ pas encore testé). Ici : comment le mod est contrôlé, et ce qui reste à voir en jeu.

## Banc d'essai hors jeu

`dev/test_raygen.lua` (Lua 5.4 ou plus) :

```sh
lua dev/test_raygen.lua               # les cas, en solo, sur un serveur et chez un joueur
lua dev/test_raygen.lua --mutations   # chaque mutation du code du mod doit faire échouer le banc
```

- Un « jeu simulé strict » : chaque machine (solo, serveur, joueur) a son propre environnement Lua, avec seulement les
  fonctions du jeu dont le mod se sert (vérifiées dans Umbrella et le jar 42.22.2) ; toute autre variable globale lue
  est une erreur. Comme dans Kahlua : pas de `next`, pas de `math.random`.
- Le dossier `server/` est chargé aussi chez le joueur (comme dans le jeu), le dossier `client/` jamais sur le
  serveur. L'envoi d'une action au serveur imite `NetTimedAction` (42.22.2) : le joueur lit les champs nommés comme
  les paramètres de `new`, le serveur rappelle `new` avec ces valeurs puis `complete` (jamais `isValid`).
- 11 cas (0.2.2), dont le Cœur du Visiteur dans le même bâtiment (option de Knox Visitor active, coupée, remise ;
  avec un générateur à essence en plus), le carton (double-clic = déballer, 1 → 12, action du jeu ; icône et modèle du jeu prouvés par
  les scripts du jeu ; butin à l'usine seulement) et les fichiers de langue (chaque langue comparée à EN fichier par
  fichier, chaque clé du code Lua, chaque recette, objet et option dans les 9 dossiers, un `Mod.json` avec la
  description). Mutations : 36 attrapées sur 36.
- 0.2.5 : 16 cas. Les fumées suivent l'ordre mesuré en jeu (42.23.0) : dans une image, `OnPlayerUpdate`, puis la
  blessure si le bâtiment est encore toxique, puis `OnTick` ; à l'heure pleine, `EveryHours` et `OnTick` dans l'image
  N, le générateur passe l'heure dans l'image N+1 ; sur un serveur, la copie du joueur est blessée sans
  `OnPlayerUpdate`. Cas : heures pleines en solo (masque, allumage, garde), masque horaire sur le serveur (copie du
  joueur jamais blessée en 10 heures, case rendue deux ticks plus tard, case déjà « extérieur », générateur éteint ou
  sans bâtiment, générateur à essence, option coupée, générateur tout juste posé), générateur à essence allumé
  (recompté tout de suite) ou posé sur une case « extérieur », garde chez un joueur (relectures au plus une fois par
  seconde), générateur à essence éteint en solo. Mutations : 62 attrapées sur 62. Une mutation dont le texte n'est
  plus dans le fichier compte maintenant comme survivante (« INTROUVABLE ») : jusqu'à la 0.2.4, elle comptait comme
  attrapée, et l'une d'elles (oubli d'un générateur ramassé) ne testait plus rien depuis un changement du code.

## Autres contrôles

| Contrôle | Commande |
|---|---|
| Traductions : mêmes clés, paramètres (`%1`, `%%`) et balises que EN, JSON valide sans clé en double, textes restés en anglais, caractères absents des polices du jeu | `check_translations.py . --game "<dossier Java du jeu>"` (skill pz-mod-docs) |
| README et docs : sections, liens, images, noms en jeu, version, bandeau de la série | `check_readme.py .` (skill pz-mod-docs) |
| Fonctions Lua sous la limite de 200 variables locales de Kahlua | `kahlua_limits.py` (skill pz-mod-docs) |

Contrôles de la 0.2.10 : banc 21 cas TOUT OK ; mutations 90 / 90. Contrôles de la 0.2.9 : banc 21 cas TOUT OK ; `dev/test_volume.lua` 5 mutations sur 5. Contrôles de la 0.2.8 : banc 20 cas TOUT OK ; mutations 87 / 87. Contrôles de la 0.2.7 : banc 19 cas TOUT OK ; mutations 78 / 78. Contrôles de la 0.2.6 : banc 17 cas TOUT OK ; mutations 64 / 64. Contrôles de la 0.2.5 : banc 16 cas TOUT OK ; mutations 62 / 62 ; pz-modkit 0.5.94 `lint_mod` 0 erreur, 0
avertissement ; `check_kahlua` : pire fonction 34 locales. Contrôles de la 0.2.2 : banc 11 cas TOUT OK ; mutations 36 / 36 ; `kahlua_limits.py` et `check_readme.py` : voir le
CHANGELOG. Contrôles de la 0.2.1 : `check_translations.py` 0 erreur ; banc 10 cas TOUT OK ; mutations 33 / 33 ;
`check_readme.py` 0 erreur.

## Essais en jeu

Lancer le jeu avec `-debug`. Fichier à lire après un essai : `~/Zomboid/console.txt` (lignes `[RayGenerator]`).

| Point | État |
|---|---|
| Le mod se charge sans erreur avec les autres mods de la série | ✅ 0.1.0 (2026-12-01) ; ✅ 0.2.1 (2026-12-04) |
| « Insérer des cellules » avec 1 cellule : 0,50 sur 10, soit 5 % (option à 20) ; charge gardée après rechargement | ✅ 2026-12-04, solo |
| Le modèle 3D s'affiche à la place du générateur rouge, bien tourné (cadrans à gauche, batterie à droite) | ✅ affiché (2026-12-05, solo, capture) ; ⏳ le sens vu de près |
| La recette apparaît après la revue ; elle marche avec le groupe électrogène en main (pas posé au sol : le jeu ne le voit pas, 2026-12-28, hors jeu) ; où arrive le générateur fabriqué (mains ou sol) | ✅ 2026-12-05, solo : apprise en lisant la revue (Électricité 5), fabriquée avec les pièces dans l'inventaire ; le générateur arrive **posé au sol** sous le personnage ; ❌ en 0.2.2, la batterie de voiture était vidée (1,00 → 0) mais restait dans l'inventaire ; ✅ corrigé en 0.2.3 (`mode:destroy`) : fabriqué le 2026-12-05 avec une batterie vide, elle est acceptée puis retirée, le groupe électrogène, les amplis et l'ampoule aussi, le générateur arrive posé |
| Poser, brancher, allumer : la maison a le courant ; ramasser rend un générateur à rayons avec sa charge | ✅ 2026-12-05, solo, réseau coupé : 194 cases de la maison sur 194 ont le courant (2 luminaires, un réfrigérateur) ; ramassé, il garde sa charge (10 sur 10), reposé à 100 % ; en multijoueur local, posé, branché et allumé (le courant y venait encore du réseau) |
| « Insérer des cellules » : 5 cellules, « Remplir » ; cellules prises dans un sac ; plein = grisé | ✅ 2026-12-05, solo : menu « 1 cellule », « 5 cellules », « Remplir : 20 cellules » ; 5 cellules = 25 %, puis plein = 100 % ; plein = grisé (« Le générateur est plein. ») ; les cellules du sac comptées dans l'infobulle. Cellules prises dans un sac : ❌ 2026-12-26 en 0.2.6, solo (5 cellules dans un sac : rien ne se passe, charge 0) ; ✅ 0.2.7 en solo, en dédié et en partie hébergée : charge 2,5 sur 10, 0 cellule dans le sac |
| Pas de « Ajouter du carburant » avec un bidon d'essence en main | ✅ 2026-12-05, solo (bidon plein en main : aucune option de carburant dans le menu) |
| Allumé dans la maison : pas de fumées (pas de fatigue qui monte), fenêtre d'infos sans avertissement | ✅ 2026-12-05, solo : bâtiment pas toxique après 12 minutes de jeu, fenêtre d'infos en vert « Électrique : aucune fumée » (capture) ; fatigue pas mesurable (mode debug) |
| Heures pleines dans la maison : le jeu ne pose plus le drapeau toxique (masque horaire, 0.2.5) ; aucune perte de santé, même pour la copie du joueur que tient le serveur | ✅ 2026-12-16, banc de pz-modkit (42.23.0, temps x40) : dédié 12 h (bob et alice à 100), hébergé 10 h (admin et alice), solo 2 sommeils de 6,3 h ; témoins sans masque : -11,9 (dédié) et -11,8 (hébergé) au haut du torse à chaque heure pleine, une mise à jour toxique par heure en solo |
| Allumage dans la maison : le drapeau posé par le jeu est effacé tout de suite (0.2.5) | ✅ 2026-12-16, dédié : posé aussitôt par `setActivated(true)` (5/5), effacé aussitôt par l'action enveloppée (5/5), aucune perte |
| Zombies : ne viennent pas de loin au bruit | ⏳ (banc du 2026-12-17, partie hébergée : 6 zombies à 12 cases dehors, puis 3 à 6 cases dans la maison, joueurs invisibles puis à 35 cases ; ni le générateur à rayons ni le générateur du jeu (témoin) ne les attirent nettement en 80 à 120 s : l'essai ne distingue pas les deux) |
| « Remplir » avec les cellules des deux mods, en multijoueur : toutes entrent (0.2.6) | ✅ 2026-12-17 : partie hébergée en 0.2.5, 5 cellules à rayons mises et les 5 cellules d'énergie restées (la première action s'arrêtait chez le joueur, `stop` vidait la file) ; correctif essayé à chaud (2 + 4 cellules, plein) ; 0.2.6 en dédié (3 + 3 → 3,0, filmé) et en solo (3 + 3 → 3,0, filmé) |
| Triche : une charge montée depuis le jeu d'un joueur est annulée par le serveur | ✅ 2026-12-17, partie hébergée : base 3, alice envoie 10 (`setFuel` + `sync`) ; témoin sans le contrôle du mod : 10 partout ; avec le mod : 2,998 partout |
| Recettes des cellules (pile, batterie de voiture) | ✅ 2026-12-05, solo : batterie de voiture 1,00 → 0,98 pour 4 cellules ; recette des piles possible avec une pile neuve |
| Avec Knox Retro Ray Gun : ses cellules dans le menu | ✅ 2026-12-05, solo : « Cellule d'énergie : 3 » dans l'infobulle d'« Insérer des cellules » |
| Avec Knox Visitor : 1 à 2 Cellules à rayons dans la caisse K-7 | ✅ 2026-12-17, serveur dédié avec toute la série : 2 Cellules à rayons dans la caisse K-7 (avec 5 Cellules d'énergie et 2 Cellules de sabre) |
| Avec Knox Visitor : un générateur à rayons et un Cœur du Visiteur allumés dans la même maison : pas de fumées (pas de fatigue qui monte), fenêtre d'infos sans avertissement (corrigé en 0.2.2, `technique.md` § 11) | ✅ bâtiment pas toxique d'après le serveur (2026-12-05, multijoueur local) ; ⏳ fatigue et fenêtre d'infos |
| Carton 58-K : double-clic = 12 cellules ; « Afficher les recettes » sur la revue | ✅ 2026-12-28, serveur dédié (0.2.7) |
| « Remplir » avec 12 cellules dont 8 en favori : 4 insérées, 8 gardées | ✅ 2026-12-28, dédié, hébergé et solo (0.2.7) |
| Deux générateurs à rayons sur une case, dans un bâtiment : pas de fumées | ✅ 2026-12-28, serveur dédié (0.2.7) |
| Le carton 58-K à l'usine de radios de Louisville (12552, 3700) ; au sol, l'aspect d'un colis | ⏳ (usine visitée le 2026-12-04, pas de carton trouvé : ≈ 9,3 % par meuble, pas encore un problème) |
| Le nom « Knox Ray Generator » dans la liste des mods et sur la page d'options ; l'infobulle du générateur ; le nom de l'option « Accepter les cellules du Knox Retro Ray Gun » ; la description dans la liste des mods | ⏳ |
| Langues : Español (España) puis Español (México), Português (Brasil), Russian, Chinese (Simplified) : noms, infobulles, menus, options de partie, description traduite (en chinois, des caractères peuvent manquer, comme dans les menus du jeu) | ⏳ |
| Partie sans le mod où un générateur a tourné, retour au menu, même partie avec le mod sans quitter le jeu : reconnu, ramassé puis reposé | ✅ 2026-12-28, solo (0.2.8) : il reste un générateur à rayons, charge 8 gardée ; en 0.2.7, pas reconnu (plus de cellules dans le menu) |
| Deux joueurs ramassent le même générateur à rayons au même instant : un seul l'obtient (0.2.8) | ✅ 2026-12-28 : partie hébergée, les deux finissent à la même milliseconde et le second est refusé ; serveur dédié, 8 essais, un seul à chaque fois |
| Bruit des cellules qu'on insère : une fois chez chaque joueur, moins fort avec la distance, réglé par le volume du jeu (0.2.9) | ✅ 2026-12-28, solo, serveur dédié à deux et partie hébergée |
| Autonomie de la fenêtre d'infos (0.2.9) : charge 8, 0,002 L/h, option de consommation d'origine (0,1) | ✅ 2026-12-28, dédié et hébergé : « environ 166 jours », 0,006 L brûlés en 3 h de jeu ; ❌ en 0.2.8 : « environ 1666 jours » |
| Générateur entouré de huit caisses (0.2.10) : *Insérer des cellules* grisée ; caisses retirées, elle s'ouvre et 4 cellules entrent | ✅ 2026-12-28, solo, serveur dédié à deux et partie hébergée |
| Icône de la ligne *Insérer des cellules* (0.2.11) : celle de la cellule à rayons | ✅ 2027-01-01, solo, serveur dédié et partie hébergée : 32x32, vue à l'image (aucune icône avant) |
| Ajouter le mod à une partie existante ; retirer le mod (le générateur posé devient un générateur rouge) | ⏳ |
| Multijoueur (Héberger + un deuxième ordinateur) : `multijoueur.md` ; un autre joueur voit les mêmes meubles (butin du serveur) | ⏳ |
