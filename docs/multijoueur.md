# Multijoueur

Règle de la série : chaque mod marche en solo, sur un serveur dédié et en partie hébergée. Knox Ray Generator est écrit
pour que **le serveur décide** ; les joueurs ne font qu'afficher et demander.

## Qui exécute quoi

| Quoi | Qui l'exécute | Comment |
|---|---|---|
| Poser, brancher, allumer, consommation, usure, ramasser | le jeu (serveur) | `complete()` des actions du jeu et calcul horaire de `IsoGenerator.update` sur le serveur |
| Insérer des cellules | le joueur lance l'action ; le **serveur** revérifie, retire les cellules, ajoute la charge et l'envoie à tous | `RGEN_InsertCellsAction:complete()` ne tourne qu'en solo ou sur le serveur (`LuaTimedActionNew.complete`) ; le joueur envoie les champs nommés comme les paramètres de `new` (`generator`, `cellType`, `count` : `NetTimedAction.set/parse`) ; le serveur ne rappelle pas `isValid`, donc `complete()` revérifie tout ; chez le joueur, `isValid` ne recompte plus les cellules une fois l'action commencée (0.2.6 : le serveur les a déjà retirées, et un arrêt vidait la file : la seconde action de « Remplir » disparaissait) ; `sendRemoveItemFromContainer` pour l'inventaire, `setFuel` envoie la charge |
| Refuser l'essence | le joueur (menu sans « Ajouter du carburant ») et le serveur (action du jeu `ISAddFuel` refusée) | `RGEN_Client.lua`, `RGEN_InsertCellsAction.lua` |
| Empêcher les fumées à l'heure pleine | le **serveur** | `RGEN_Server.lua` : masque horaire (case du générateur marquée « extérieur » de `EveryHours` à deux ticks plus tard) ; aucun drapeau, donc rien à envoyer (0.2.5) |
| Effacer les fumées | le **serveur** (le drapeau est envoyé à tous) | `RGEN_Server.lua` : à l'allumage (`ISActivateGenerator.complete` enveloppée) et à chaque tick, `setToxic(false)` prévient tous les joueurs |
| Protéger le personnage | **chaque joueur** pour le sien (et le solo) | `RGEN_Core.lua` : `OnPlayerUpdate`, juste avant la blessure de la fumée ; l'effacement ne vaut que chez lui. Le serveur ne lance pas `OnPlayerUpdate` et blesse sa propre copie du joueur : c'est le masque horaire qui la protège |
| Protéger la charge | le **serveur** annule toute hausse qui ne vient pas des cellules (valeur envoyée par un client modifié, essence, commande de debug) | ModData `RGEN_fuel` de l'objet, sauvé avec lui, jamais lu par les joueurs |
| Butin (revue, cellules, carton) | le serveur | listes remplies dans `server/` ; `ItemPickerJava.Parse` relancé seulement hors client |
| Modèle 3D, menu, fenêtre d'infos | chaque joueur | le modèle est lié à la tuile au démarrage de chaque jeu ; rien n'est envoyé |

- Le fichier `server/RayGenerator/RGEN_Server.lua` commence par `if isClient() then return end` : dans le jeu, le
  dossier `server/` est aussi chargé chez les joueurs, et ce fichier s'y arrête tout de suite.
- Aucun message réseau propre au mod : tout passe par l'action (envoyée par le jeu) et par les paquets du jeu
  (`setFuel`, `setToxic`, retrait d'objet).

## Pour l'administrateur

- Fichier du serveur (`.ini`) : `Mods=RayGenerator`, et `WorkshopItems=` avec le numéro Workshop une fois publié.
- Rien à régler. Les options de partie sont sur la page « Knox Ray Generator » (README).
- Une commande de debug qui remplit le réservoir sera annulée sur ce générateur (charge protégée).

## Tester à plusieurs

« Héberger » depuis le menu (vrai serveur, mais l'hôte est administrateur et l'anti-triche est coupé), puis un
deuxième ordinateur qui rejoint la partie (le mod copié dans son `Zomboid/mods/` s'il n'est pas sur le Workshop).
Lire `console.txt` des deux ordinateurs ; en `-debug`, les lignes `[RayGenerator]` disent `isClient` et `isServer`.

À regarder : un joueur insère des cellules, l'autre voit la charge monter (fenêtre d'infos) ; les cellules
disparaissent de l'inventaire du premier ; générateur allumé dans une maison, aucun des deux ne se fatigue ; une
cellule de trop ou un bidon d'essence ne change rien ; après un redémarrage du serveur, la charge est la même.

## État

- Hors jeu : le banc `dev/test_raygen.lua` fait tourner chaque cas en solo, sur un serveur et chez un joueur, chacun
  dans son propre environnement Lua (`essais.md`). ✅
- En jeu, solo : essai du 2026-12-04 (`CHANGELOG.md`, 0.2.1). ✅
- En jeu, à plusieurs : ✅ en partie, essai multijoueur local de la série Knox du 2026-12-05 (un serveur dédié et deux
  jeux sur un même Mac, plan : `KnoxVisitor/docs/multijoueur/test_multijoueur.md`, étape 8). Le joueur 2 pose le
  générateur à rayons dans une maison, le branche, y met 20 cellules (de 0 à 100 %) et l'allume, par les actions du
  menu ; le joueur 1 allume un Cœur du Visiteur (Knox Visitor) dans le même bâtiment. Le serveur voit les deux
  machines allumées et la maison **pas toxique** (correction de la 0.2.2) ; la charge baisse lentement (99,96 % après
  quelques minutes). Le courant de la maison ne prouvait rien : dans ce monde d'essai, le réseau électrique marchait
  encore (premier jour, `ElecShutModifier = 14`) ; le courant du générateur seul est vu en solo, réseau coupé
  (`essais.md`). ⏳ La fatigue et la fenêtre d'infos n'ont pas été regardées en multijoueur ; pas encore essayé par
  deux personnes sur deux ordinateurs.
