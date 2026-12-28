-- Ray Generator : où trouver la revue et quelques cellules (le générateur lui-même ne se trouve pas : il se
-- fabrique). Chaque ligne : { poids, "NomDeLaListe" }. Le poids est à peu près la chance en % à chaque tirage
-- d'un meuble (zombie/inventory/ItemPickerJava, 42.22.2) ; un meuble fait 3 ou 4 tirages.
--
-- Seulement des listes que des pièces de la carte tirent vraiment (Distributions.lua, vérifié avec pz_where.py
-- du skill pz-mod-docs) :
--   CrateGenerator          caisse des générateurs, magasins d'électronique (13 magasins)
--   ElectricianTools        étagères des magasins d'électronique
--   ToolStoreBooks          livres des quincailleries (42 magasins) et étagères des garages
--   MagazineRackMixed       présentoirs à magazines (épiceries, stations-service, pharmacies...)
--   ArmyStorageElectronics  matériel électronique des dépôts de l'armée
--   RadioFactoryComponents  (0.2.0) l'usine de radios de Louisville, la seule de la carte (pièces radiofactory,
--                           radiostorage, radioshipping, autour de 12552, 3700), et deux autres pièces d'expédition
--                           de radios (West Point, et à l'est de Louisville près de l'aéroport) : 4 tirages par
--                           meuble ; le carton de 12 cellules de la « commande permanente 58-K »
-- Pour comparer : la revue du jeu qui apprend le générateur (ElectronicsMag4) a un poids de 6 dans
-- CrateGenerator et de 2 ailleurs. La nôtre est plus rare.
--
-- L'option de partie « Multiplicateur de butin » multiplie ces poids (0 = jamais). Les listes sont remplies
-- au chargement, avant que les options de la sauvegarde soient connues : on les remplit à nouveau ensuite si
-- l'option a changé (même méthode que Retro Ray Gun).

require "Items/ProceduralDistributions"
require "RayGenerator/RGEN_Core"

local RG = RayGenerator

RG.LOOT = {
    ["RayGenerator.RayGeneratorMagazine"] = {
        { 1,   "CrateGenerator" },
        { 0.5, "ElectricianTools" },
        { 0.3, "ToolStoreBooks" },
        { 0.1, "MagazineRackMixed" },
        { 0.5, "ArmyStorageElectronics" },
    },
    ["RayGenerator.RayCell"] = {
        { 4, "CrateGenerator" },
        { 1, "ElectricianTools" },
        { 1, "ArmyStorageElectronics" },
    },
    ["RayGenerator.RayCellBox"] = {
        { 3, "RadioFactoryComponents" },
    },
}

local PREFIX = "RayGenerator."
local touched = {}
local appliedMultiplier

local function lootMultiplier()
    local m = tonumber(RG.sandbox("LootMultiplier", 1.0)) or 1.0
    if m < 0 then m = 0 end
    return m
end

local function insertLoot(multiplier)
    if multiplier <= 0 then return end
    for fullType, entries in pairs(RG.LOOT) do
        for _, e in ipairs(entries) do
            local list = ProceduralDistributions.list[e[2]]
            if list and list.items then
                table.insert(list.items, fullType)
                table.insert(list.items, e[1] * multiplier)
                touched[list] = true
            else
                print("[RayGenerator] loot list not found: " .. e[2])
            end
        end
    end
end

local function removeLoot()
    for list in pairs(touched) do
        local items = list.items
        for i = #items - 1, 1, -2 do
            if type(items[i]) == "string" and string.sub(items[i], 1, #PREFIX) == PREFIX then
                table.remove(items, i + 1)
                table.remove(items, i)
            end
        end
    end
    touched = {}
end

local function onPreDistributionMerge()
    appliedMultiplier = lootMultiplier()
    insertLoot(appliedMultiplier)
end

local function onInitGlobalModData()
    local m = lootMultiplier()
    if m == appliedMultiplier then return end
    removeLoot()
    appliedMultiplier = m
    insertLoot(m)
    if not isClient() then
        ItemPickerJava.Parse()
    end
    print("[RayGenerator] loot multiplier from the save options: " .. tostring(m))
end

Events.OnPreDistributionMerge.Add(onPreDistributionMerge)
Events.OnInitGlobalModData.Add(onInitGlobalModData)
-- 0.2.7 : l'option changée sur un serveur en marche ne comptait qu'au redémarrage suivant : relue toutes les 10 minutes de jeu
if not isClient() then Events.EveryTenMinutes.Add(onInitGlobalModData) end
