# Où trouver les objets, et comment fabriquer le générateur

Le générateur à rayons lui-même ne se trouve jamais : **il se fabrique**. La revue qui apprend la recette et quelques
cellules se trouvent, rarement. Depuis la 0.2.0, l'usine de radios de Louisville garde aussi des **cartons de 12
cellules** (la « commande 58-K »).

Chances calculées le 2026-12-04 avec `loot_chance.py` (skill pz-mod-docs ; algorithme de
`zombie/inventory/ItemPickerJava`, jeu 42.22.2), préréglage Apocalypse, rareté par défaut : chaque objet d'une liste
est tiré à part, plusieurs fois par meuble. Ce n'est pas une part du poids total. Pièces et villes : `pz_where.py`
(fichiers de carte du jeu). L'option de partie « Multiplicateur de butin du générateur à rayons » multiplie ces
chances (0 = jamais) ; elle vaut pour la revue, les cellules et le carton, et seulement pour les meubles remplis après
son réglage.

## La revue et les cellules

<img src="images/ou_trouver.png" width="640" alt="Carte du comté : magasins d'électronique et quincailleries numérotés">

*Exemples de magasins d'électronique et de quincailleries (pas tous). Carte tirée des fichiers de carte du jeu
(`pz_map.py`).*

| Objet | Où chercher (liste du jeu, tirages) | Villes | Chance par meuble |
|---|---|---|---|
| L'Énergie de demain, vol. 1 : le générateur à rayons (`RayGenerator.RayGeneratorMagazine`) | caisses militaires des bureaux (`ArmyStorageElectronics`, 4) | bases de l'armée | ≈ 1,2 % par caisse |
| | étagères métalliques des magasins d'électronique (`ElectricianTools`, 3) | 13 magasins : Louisville (4), Riverside (3), Muldraugh, West Point, Fallas Lake, Brandenburg, Ekron, et un près de Valley Station | ≈ 0,9 % par étagère |
| | étagères des quincailleries (`ToolStoreBooks`, 4, imposée sur ces étagères) | 42 quincailleries (Louisville 14, Muldraugh 4, Fallas Lake 3, Rosewood 3…) | ≈ 0,7 % par étagère ; comptoirs ≈ 0,1 % ; étagères de garage ≈ 0,01 à 0,03 % |
| | dépôts de l'armée (`ArmyStorageElectronics`) | 18 dépôts (12 côté Valley Station, 3 côté Brandenburg, 2 côté Echo Creek, 1 à Louisville) | ≈ 0,5 % par meuble |
| | prêteurs sur gages (`ArmyStorageElectronics`, quand le meuble tire cette liste) | Louisville, Rosewood, Brandenburg, Muldraugh | ≈ 0,04 à 0,2 % |
| | présentoirs à magazines (`MagazineRackMixed`, 4) | épiceries, stations-service, pharmacies, supérettes | ≈ 0,03 à 0,24 % par présentoir |
| | caisse des générateurs (`CrateGenerator`, 4) | magasins d'électronique | ≈ 0,01 % (cette caisse est rarement choisie par le jeu : 0,4 %) |
| Cellule à rayons (`RayGenerator.RayCell`) | caisses militaires des bureaux | bases de l'armée | ≈ 3,2 % par caisse |
| | étagères métalliques des magasins d'électronique | (comme ci-dessus) | ≈ 2,4 % par étagère |
| | dépôts de l'armée | 18 dépôts | ≈ 1,2 à 1,5 % par meuble |
| | prêteurs sur gages | (comme ci-dessus) | ≈ 0,1 à 0,5 % |
| | caisse des générateurs | magasins d'électronique | ≈ 0,05 % |

Pour comparer : la revue du jeu qui apprend les générateurs (`ElectronicsMag4`) a un poids de 6 dans
`CrateGenerator` et de 2 ailleurs ; la nôtre (poids 1, 0,5, 0,3, 0,1 et 0,5) est plus rare. Les listes viennent de
`server/RayGenerator/RGEN_Loot.lua` ; toutes sont tirées par des pièces de la carte (vérifié avec `pz_where.py`).

**Avec Knox Visitor** : la caisse « pièces à conviction K-7 » du site du crash contient aussi 1 à 2 Cellules à rayons
(`technique.md` § 11).

## Le carton de la commande 58-K (0.2.0)

<img src="images/usine_radios_plan.png" width="480" alt="Plan de Louisville : l'usine de radios, sur la Dixie Highway, à 12552, 3700">
<img src="images/usine_radios.png" width="480" alt="Carte du comté : l'usine de radios de Louisville et deux autres pièces d'expédition de radios, à West Point et à l'est de Louisville">

*L'usine de radios de Louisville, la seule de la carte (point rouge), et les deux autres pièces d'expédition de
radios (points bleus). Cartes tirées des fichiers de carte du jeu.*

| Objet | Où chercher | Villes | Chance |
|---|---|---|---|
| Carton de cellules à rayons (`RayGenerator.RayCellBox`) : 12 cellules, tampon « Commande permanente 58-K » | tous les meubles de l'atelier (y compris les armoires à outils), du stockage et de l'expédition de l'usine de radios (`RadioFactoryComponents`, 4 tirages par meuble ; pièces `radiofactory`, `radiostorage`, `radioshipping`) | Louisville (12552, 3700, Dixie Highway) ; pièces d'expédition de radios à West Point (12021, 7134) et à l'est de Louisville, près de l'aéroport (15595, 2786) | ≈ 9,3 % par meuble |

Un double-clic sur le carton le déballe en 12 cellules (comme les boîtes de 12 du jeu), aussi dans le noir. Le carton
a l'aspect du colis générique du jeu, comme sa boîte de piles. Dans la série, c'est la commande permanente de cellules
de l'armée (étape 7 de la feuille de route de l'histoire : « une caisse de cellules à l'usine de radios de
Louisville, le seul bâtiment de ce type sur la carte »).

## Le fabriquer

| Recette | Compétence | Outils (gardés) | Ingrédients |
|---|---|---|---|
| **Assembler un générateur à rayons** (`RGEN_AssembleRayGenerator`) | Électricité 5 ; recette apprise avec la revue, ou d'office à Électricité 8 | tournevis, clé (étiquettes `base:screwdriver`, `base:wrench`) | 1 groupe électrogène du jeu en état de marche (Lectromax, Premium Technologies, ValuTech ou Vieux modèle ; le nouveau garde son état, l'essence restée dedans est perdue), 1 Batterie de voiture (chargée ou pas : elle sert de pièce), 2 Amplificateurs, 4 Fils électriques, 15 Pièces électroniques, 1 Ampoule - Verte |
| **Fabriquer des cellules à rayons** (`RGEN_MakeRayCells`) | Électricité 2 | tournevis | la moitié de la charge d'une Pile (71 utilisations), 2 Pièces électroniques → 4 cellules |
| **Fabriquer des cellules à rayons (batterie de voiture)** (`RGEN_MakeRayCellsCarBattery`) | Électricité 3 | tournevis | 2 % de la charge d'une Batterie de voiture (2 000 utilisations), 2 Pièces électroniques → 4 cellules |
| **Déballer les cellules à rayons** (`RGEN_UnpackRayCellBox`, 0.2.0) | aucune | aucun | 1 Carton de cellules à rayons → 12 cellules ; aussi par double-clic, possible dans le noir |

- Catégorie Électricité de la fenêtre d'artisanat (Empaquetage pour le carton). Assembler : durée 800, 60 points
  d'expérience en Électricité ; cellules : durée 120, 5 points.
- Le groupe électrogène du jeu pèse 40 kg : ayez-le **en main**. Posé, il devient un `IsoGenerator`, que la fenêtre
  d'artisanat ne voit pas : elle ne lit au sol que les objets (`ISInventoryPage.lua`, `getWorldObjects()`, 42.23.0, vérifié hors
  jeu avec les classes du jeu). `CanBeDoneFromFloor` (`RGEN_Recipes.txt`) sert aux autres pièces, qui peuvent rester au sol à
  côté de vous. Le générateur à rayons pèse aussi 40 kg.
- Un plein coûte 2,5 piles (ou 10 % d'une batterie de voiture) et 10 Pièces électroniques.
- Les cellules coûtent comme celles de Knox Retro Ray Gun.
