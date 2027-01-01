-- Ray Generator : ce que voit le joueur (menu du clic droit, fenêtre d'infos). Rien n'est décidé ici : les
-- cellules sont retirées et la charge ajoutée par l'action RGEN_InsertCellsAction, dont complete() tourne en
-- solo ou sur le serveur.
--
-- Le menu « Générateur » est fait par le jeu en Java (ISWorldObjectContextMenuLogic.doGeneratorMenu, 42.22.2).
-- Pour l'essence, il appelle la fonction Lua ISWorldObjectContextMenu.onAddFuelGenerator, qui ajoute « Ajouter
-- du carburant » : pour notre générateur, on ne l'ajoute pas. Puis, après le jeu (OnFillWorldObjectContextMenu),
-- on met « Insérer des cellules » dans le même sous-menu, et le titre « Générateur à rayons » dans ses
-- infobulles. La fenêtre et les infobulles d'infos passent par ISGeneratorInfoWindow.getRichText, appelée par le
-- Java par son nom : on la remplace pour notre générateur (cellules, autonomie, pas de fumées).

require "ISUI/ISWorldObjectContextMenu"
require "ISUI/ISGeneratorInfoWindow"
require "RayGenerator/RGEN_Core"
require "TimedActions/RayGenerator/RGEN_InsertCellsAction"

local RG = RayGenerator
RG.Client = RG.Client or {}
local C = RG.Client

-- ---------------------------------------------------------------- textes de la fenêtre d'infos
function C.richText(gen, displayStats)
    local square = gen:getSquare()
    local inside = square and not square:isOutside() and square:getBuilding() ~= nil
    local fumes
    if RG.noFumes() then
        fumes = " <GREEN> " .. getText("IGUI_RGEN_NoFumes")
    elseif inside then
        fumes = " <RED> " .. getText("IGUI_Generator_IsToxic")
    end
    if not displayStats then
        return " <INDENT:10> " .. (fumes or "")
    end
    local pct = math.ceil(gen:getFuelPercentage())
    local text = getText("IGUI_RGEN_Cells", math.floor(RG.cellsInside(gen)), RG.cellsPerTank(), pct) .. " <LINE> "
        .. getText("IGUI_Generator_Condition", gen:getCondition()) .. " <LINE> "
    if gen:isActivated() then
        local h = RG.hoursLeft(gen)
        if h then
            if h >= 48 then
                text = text .. getText("IGUI_RGEN_DaysLeft", math.floor(h / 24)) .. " <LINE> "
            else
                text = text .. getText("IGUI_RGEN_HoursLeft", math.floor(h)) .. " <LINE> "
            end
        end
        text = text .. " <LINE> " .. getText("IGUI_PowerConsumption") .. ": <LINE> <INDENT:10> "
        local items = gen:getItemsPowered()
        for i = 0, items:size() - 1 do
            text = text .. "   " .. items:get(i) .. " <LINE> "
        end
        text = text .. getText("IGUI_RGEN_Type") .. " (" .. gen:getBasePowerConsumptionString() .. ") <LINE> "
        text = text .. getText("IGUI_Total") .. ": " .. gen:getTotalPowerUsingString() .. " <LINE> "
    end
    if fumes then text = text .. " <LINE> " .. fumes end
    return text
end

local vanillaRichText = ISGeneratorInfoWindow.getRichText
function ISGeneratorInfoWindow.getRichText(object, displayStats)
    if RG.isRayGenerator(object) then return C.richText(object, displayStats) end
    return vanillaRichText(object, displayStats)
end

local vanillaSetObject = ISGeneratorInfoWindow.setObject
function ISGeneratorInfoWindow:setObject(object)
    vanillaSetObject(self, object)
    if RG.isRayGenerator(object) and self.panel then self.panel:setName(getText("IGUI_RGEN_Type")) end
end

-- ---------------------------------------------------------------- pas d'essence
local vanillaOnAddFuel = ISWorldObjectContextMenu.onAddFuelGenerator
ISWorldObjectContextMenu.onAddFuelGenerator = function(worldobjects, petrolCan, generator, player, context)
    if RG.isRayGenerator(generator) then return end
    return vanillaOnAddFuel(worldobjects, petrolCan, generator, player, context)
end

local vanillaDoAddFuel = ISWorldObjectContextMenu.doAddFuelGenerator
ISWorldObjectContextMenu.doAddFuelGenerator = function(worldobjects, generator, list, container, player)
    if RG.isRayGenerator(generator) then return end
    return vanillaDoAddFuel(worldobjects, generator, list, container, player)
end

-- ---------------------------------------------------------------- insérer des cellules
-- Cellules disponibles par type (inventaire principal et sacs portés), sans les favorites ; rend aussi le nombre de
-- favorites laissées au joueur.
function C.available(playerObj)
    local inv = playerObj:getInventory()
    local avail, total, kept = {}, 0, 0
    for _, t in ipairs(RG.cellTypes()) do
        local free, favorites = RG.freeCells(inv, t, true)
        avail[t] = #free
        total = total + #free
        kept = kept + favorites
    end
    return avail, total, kept
end

-- Marche jusqu'au générateur, met les cellules dans l'inventaire principal, puis lance une action par type.
-- 0.2.7 : la marche d'abord. luautils.walkAdj commence par vider la file d'actions du joueur (jeu 42.23.0,
-- shared/luautils.lua) : les transferts mis en file avant elle étaient perdus, les cellules restaient dans le sac et
-- l'action, qui les veut dans l'inventaire principal, était refusée sans un mot (essai du 26/12/2026, solo).
function C.insert(worldobjects, generator, playerNum, want)
    local playerObj = getSpecificPlayer(playerNum)
    if not playerObj or not RG.isRayGenerator(generator) then return end
    local avail = C.available(playerObj)
    local batches = RG.plan(avail, math.min(want, RG.cellsThatFit(generator)))
    if #batches == 0 then return end
    if not luautils.walkAdj(playerObj, generator:getSquare()) then return end
    local inv = playerObj:getInventory()
    for _, bt in ipairs(batches) do
        local items = RG.freeCells(inv, bt.type, true)
        for i = 1, math.min(bt.n, #items) do
            ISInventoryPaneContextMenu.transferIfNeeded(playerObj, items[i])
        end
    end
    for _, bt in ipairs(batches) do
        ISTimedActionQueue.add(RGEN_InsertCellsAction:new(playerObj, generator, bt.type, bt.n))
    end
end

local function tooltip(text)
    local t = ISWorldObjectContextMenu.addToolTip()
    t.description = text
    return t
end

-- Ajoute « Insérer des cellules » au sous-menu « Générateur ». Rend l'option (pour le banc d'essai).
function C.addCellsMenu(playerNum, context, worldobjects, generator)
    local genOpt = context:getOptionFromName(getText("ContextMenu_Generator"))
    if not (genOpt and genOpt.subOption) then return nil end
    local sub = context:getSubMenu(genOpt.subOption)
    if not sub then return nil end
    local playerObj = getSpecificPlayer(playerNum)
    -- titre des infobulles faites par le jeu (« Groupe électrogène »)
    for _, o in ipairs(sub.options) do
        if o.toolTip and o.toolTip.setName then o.toolTip:setName(getText("IGUI_RGEN_Type")) end
    end
    local fit = RG.cellsThatFit(generator)
    local avail, total, kept = C.available(playerObj)
    local opt = sub:addOption(getText("ContextMenu_RGEN_InsertCells"), worldobjects, nil)
    -- 0.2.11 : par son chemin ; le nom court rendait nil en jeu (42.23.0), et la ligne n'avait pas d'icône
    opt.iconTexture = getTexture("media/textures/Item_RGEN_RayCell.png")
    if fit < 1 then
        opt.notAvailable = true
        opt.toolTip = tooltip(getText("Tooltip_RGEN_Full"))
        return opt
    end
    if total < 1 then
        opt.notAvailable = true
        local key = (#RG.cellTypes() > 1) and "Tooltip_RGEN_NoCellsRRG" or "Tooltip_RGEN_NoCells"
        opt.toolTip = tooltip(getText(kept > 0 and "Tooltip_RGEN_FavoritesKept" or key))
        return opt
    end
    -- 0.2.10 : personne ne peut s'approcher (murs, meubles) : grisé, comme « Ajouter du carburant » du jeu
    if not luautils.walkAdjTest(playerObj, generator:getSquare()) then
        opt.notAvailable = true
        return opt
    end
    local menu = ISContextMenu:getNew(sub)
    sub:addSubMenu(opt, menu)
    local seen = {}
    for _, n in ipairs({ 1, 5, math.min(total, fit) }) do
        if n >= 1 and n <= math.min(total, fit) and not seen[n] then
            seen[n] = true
            local label
            if n == fit and n > 1 then           -- 0.2.8 : « Remplir » seulement si les cellules portées suffisent
                label = getText("ContextMenu_RGEN_InsertAll", n)
            elseif n == 1 then
                label = getText("ContextMenu_RGEN_InsertOne")
            else
                label = getText("ContextMenu_RGEN_InsertN", n)
            end
            local o = menu:addGetUpOption(label, worldobjects, C.insert, generator, playerNum, n)
            o.toolTip = tooltip(getText("Tooltip_RGEN_Gain", math.min(100, math.ceil(100 * n / RG.cellsPerTank()))))
        end
    end
    local lines = {}
    for _, t in ipairs(RG.cellTypes()) do
        if avail[t] > 0 then
            local item = getScriptManager():FindItem(t)
            table.insert(lines, (item and item:getDisplayName() or t) .. " (" .. avail[t] .. ")")
        end
    end
    if kept > 0 then table.insert(lines, getText("Tooltip_RGEN_FavoritesKept")) end
    opt.toolTip = tooltip(table.concat(lines, " <LINE> "))
    return opt
end

function C.onFillWorldObjectContextMenu(playerNum, context, worldobjects, test)
    if test then return end
    local fetch = ISWorldObjectContextMenu.fetchVars
    local gen = fetch and fetch.generator
    if not RG.isRayGenerator(gen) then return end
    C.addCellsMenu(playerNum, context, worldobjects, gen)
end

Events.OnFillWorldObjectContextMenu.Add(C.onFillWorldObjectContextMenu)
