-- Ray Generator : réglages et calculs communs (solo, serveur et joueurs).
--
-- Le générateur à rayons est un vrai générateur du jeu (IsoGenerator) : l'objet d'inventaire
-- RayGenerator.RayGenerator a l'étiquette base:generator et une tuile (WorldObjectSprite) ; le poser le
-- change en IsoGenerator (IsoGridSquare.AddWorldInventoryItem, jeu 42.22.2). Le jeu retrouve ensuite le type
-- d'objet par le nom de la tuile (IsoGenerator.getGeneratorItemType) : c'est notre bruit (SoundRadius 4),
-- notre usure (ConditionLowerChanceOneIn 120) et notre objet quand on le ramasse. Cette liste « tuile -> objet » n'est faite
-- qu'une fois par lancement du jeu : après une partie sans le mod, il faut relancer le jeu pour le bruit et l'usure. Le reste
-- (cellules, fumées, objet ramassé) ne s'y fie plus depuis la 0.2.8 : RG.isRayGenerator et S.wrapTakeGenerator.
--
-- Le réservoir du jeu fait toujours 10 (IsoGenerator.getMaxFuel, en dur). Ici, ce « carburant » est la
-- charge électrique : une cellule en vaut 10 / 20 = 0,5 (option CellsPerTank). La consommation est celle du
-- jeu (appareils branchés x option GeneratorFuelConsumption).
--
-- Cellules acceptées : la Cellule à rayons de ce mod (RayGenerator.RayCell) et, si Retro Ray Gun est actif, sa
-- Cellule d'énergie (RetroRayGun.EnergyCell), une cellule chacune. Pas la cellule du Ray Saber
-- (PlasmaSaber.SaberCell) : elle se recharge sur le chargeur de batterie du jeu, que ce générateur peut
-- alimenter ; l'accepter ferait un générateur sans fin.

RayGenerator = RayGenerator or {}
local RG = RayGenerator

RG.ITEM = "RayGenerator.RayGenerator"
RG.CELL = "RayGenerator.RayCell"
RG.RRG_CELL = "RetroRayGun.EnergyCell"
RG.SABER_CELL = "PlasmaSaber.SaberCell"
RG.KV_CORE_SPRITE = "knoxvisitor_core_01_0"   -- Knox Visitor : tuile du Cœur du Visiteur (lien doux, voir RG.isFumelessCore)
-- Tuile du générateur posé : le générateur rouge du jeu tourné vers le sud. Le jeu ne pose jamais un
-- générateur avec cette tuile (MOGenerator.lua remplace ceux de la carte par Base.Generator, tuile _0), donc
-- elle ne désigne que le nôtre. Son modèle 3D est lié à la tuile par le bloc spriteModel du même nom
-- (RGEN_Models.txt).
RG.SPRITE = "appliances_misc_01_1"
RG.DEFAULT_CELLS = 20
RG.EPS = 1e-4

local function debugLog(msg)
    if getDebug() then
        print("[RayGenerator] " .. msg .. " (isClient=" .. tostring(isClient()) .. " isServer=" .. tostring(isServer()) .. ")")
    end
end
RG.log = debugLog

-- Option de partie (page « Ray Generator »), avec une valeur par défaut.
function RG.sandbox(name, default)
    local vars = SandboxVars and SandboxVars.RayGenerator
    if vars and vars[name] ~= nil then return vars[name] end
    return default
end

function RG.cellsPerTank()
    local n = math.floor(tonumber(RG.sandbox("CellsPerTank", RG.DEFAULT_CELLS)) or RG.DEFAULT_CELLS)
    if n < 5 then n = 5 end
    if n > 100 then n = 100 end
    return n
end

function RG.noFumes()
    return RG.sandbox("NoFumes", true) == true
end

local function itemExists(fullType)
    local sm = getScriptManager and getScriptManager()
    return sm ~= nil and sm:FindItem(fullType) ~= nil
end

-- Types de cellules acceptés, dans l'ordre où on les met (les nôtres d'abord).
function RG.cellTypes()
    local t = { RG.CELL }
    if RG.sandbox("RayGunCells", true) == true and itemExists(RG.RRG_CELL) then
        table.insert(t, RG.RRG_CELL)
    end
    return t
end

function RG.isCellType(fullType)
    for _, t in ipairs(RG.cellTypes()) do
        if t == fullType then return true end
    end
    return false
end

-- Cellules d'un type que le générateur peut prendre dans cet inventaire : jamais celles que le joueur a mises en favori
-- (étoile), comme les recettes du jeu et « Tout transférer ». recurse : aussi dans les sacs portés. Le serveur connaît
-- les favoris (le jeu lui envoie l'étoile : InventoryItem.setFavorite(fav, true)). 0.2.7
function RG.freeCells(inv, fullType, recurse)
    local all = recurse and inv:getAllTypeRecurse(fullType) or inv:getAllType(fullType)
    local free = {}
    for i = 0, all:size() - 1 do
        local cell = all:get(i)
        if not cell:isFavorite() then table.insert(free, cell) end
    end
    return free, all:size() - #free
end

-- Nom de la tuile d'un objet du monde, ou nil.
function RG.tileOf(obj)
    local sprite = obj:getSprite()
    return sprite ~= nil and sprite:getName() or nil
end

-- Le Cœur du Visiteur (mod Knox Visitor) est-il un générateur sans fumées ? Oui tant que son option « énergie sans
-- fin » (KnoxVisitor.CoreEnabled, activée par défaut) est active : Knox Visitor efface alors lui-même ses fumées. Il
-- ne compte donc pas comme « un autre générateur » dans le bâtiment ; sinon chacun des deux mods garderait les
-- fumées à cause de l'autre (bug trouvé le 2026-12-04, corrigé en 0.2.2). Option coupée : le Cœur brûle de
-- l'essence et fume comme les autres, il compte. Reconnu par sa tuile, comme le nôtre (voir RG.isRayGenerator) ; sans
-- Knox Visitor, elle n'existe pas.
function RG.isFumelessCore(obj)
    if obj == nil or not instanceof(obj, "IsoGenerator") then return false end
    if RG.tileOf(obj) ~= RG.KV_CORE_SPRITE then return false end
    local vars = SandboxVars and SandboxVars.KnoxVisitor
    return not (vars ~= nil and vars.CoreEnabled == false)
end

-- Est-ce notre générateur ? Reconnu par sa tuile (0.2.8). Le type que donne le jeu (getGeneratorItemType) vient d'une liste
-- faite une seule fois par lancement : après une partie sans le mod, sans quitter le jeu, il répondait « générateur du jeu » :
-- plus de cellules dans le menu, et des fumées dans la maison.
function RG.isRayGenerator(obj)
    if obj == nil or not instanceof(obj, "IsoGenerator") then return false end
    return RG.tileOf(obj) == RG.SPRITE
end

-- Charge d'une cellule, en unités du réservoir du jeu.
function RG.cellFuel(gen)
    local maxFuel = gen and gen:getMaxFuel() or 10
    return maxFuel / RG.cellsPerTank()
end

-- Nombre de cellules qu'on peut encore mettre sans en perdre.
function RG.cellsThatFit(gen)
    local room = gen:getMaxFuel() - gen:getFuel()
    if room <= 0 then return 0 end
    return math.floor(room / RG.cellFuel(gen) + RG.EPS)
end

-- Charge restante comptée en cellules (avec une décimale).
function RG.cellsInside(gen)
    return math.floor(gen:getFuel() / RG.cellFuel(gen) * 10 + 0.5) / 10
end

-- Répartit `want` cellules entre les types disponibles (avail[type] = nombre), les nôtres d'abord.
-- Rend une liste { {type=…, n=…}, … } et le total.
function RG.plan(avail, want)
    local out, total = {}, 0
    for _, t in ipairs(RG.cellTypes()) do
        local have = math.floor(tonumber(avail[t]) or 0)
        local n = math.min(have, want - total)
        if n > 0 then
            table.insert(out, { type = t, n = n })
            total = total + n
        end
        if total >= want then break end
    end
    return out, total
end

-- Autonomie en heures de jeu à la consommation actuelle (nil si elle ne baisse pas). 0.2.9 : getTotalPowerUsing() rend déjà
-- les litres par heure, option de consommation comprise (la ligne « Total » du jeu) ; la multiplier encore annonçait dix fois
-- trop avec l'option d'origine (0,1).
function RG.hoursLeft(gen)
    local rate = tonumber(gen:getTotalPowerUsing()) or 0
    if rate <= 0 then return nil end
    return gen:getFuel() / rate
end

-- Dernière charge connue du serveur (ModData de l'objet, sauvée avec lui ; jamais lue par les joueurs).
function RG.rememberFuel(gen)
    gen:getModData().RGEN_fuel = gen:getFuel()
end

---------------------------------------------------------------------------------------------------
-- Fumées (0.2.5). Le jeu rend toxique le bâtiment d'un générateur allumé à l'intérieur, à l'allumage puis à chaque
-- heure pleine (IsoGenerator.update, serveur ou solo ; IsoBuilding.setToxic l'envoie aux joueurs, qui le posent chez
-- eux). Tant que le drapeau est posé, chaque mise à jour du personnage lui ôte de la santé à la tête et au haut du
-- torse (IsoGameCharacter, sauf masque). Ordre mesuré dans une image (jeu 42.23.0, 15/12/2026) : générateur
-- (drapeau posé), puis mise à jour du personnage (OnPlayerUpdate, PUIS la blessure), puis OnTick. Effacé à chaque
-- tick (0.2.4 et avant), le drapeau blessait donc quand même une image par heure ; sur un serveur, la copie du joueur
-- que tient le serveur perdait environ 12 points au haut du torse à chaque heure pleine (même défaut mesuré sur le
-- Cœur du Visiteur de Knox Visitor, docs/technique.md).
-- Le serveur (et le solo) empêche le jeu de poser le drapeau à l'heure pleine (masque horaire, RGEN_Server.lua) et
-- efface ce qui viendrait quand même. Ici, en plus, le personnage est protégé : le drapeau est effacé dans
-- OnPlayerUpdate (solo, et chaque joueur pour son personnage ; un serveur dédié ne lance pas OnPlayerUpdate). Jamais
-- si un générateur qui fume tourne aussi dans le bâtiment : ses fumées restent.

RG.RESCAN_MS = 1000     -- un bâtiment toxique sans générateur à rayons connu fait relire les objets au plus une fois par seconde

RG.seen = {}            -- générateurs à rayons chargés dans ce processus (relus au plus une fois par seconde)
RG.seenAt = nil         -- heure (getTimestampMs) de la dernière lecture
RG.fumesUntil = {}      -- [bâtiment] = heure jusqu'à laquelle un générateur qui fume y est réputé allumé

-- Les générateurs à rayons chargés (serveur : autour de tous les joueurs ; joueur et solo : autour du joueur).
function RG.loadedGenerators()
    local out = {}
    local list = getCell():getProcessIsoObjects()
    for i = 0, list:size() - 1 do
        local o = list:get(i)
        if RG.isRayGenerator(o) and o:getSquare() ~= nil then out[#out + 1] = o end
    end
    RG.seen = out
    RG.seenAt = getTimestampMs()
    return out
end

local function seenIn(building)
    for i = 1, #RG.seen do
        local g = RG.seen[i]
        local sq = g:getSquare()
        if sq ~= nil and g:getObjectIndex() ~= -1 and g:isActivated() and sq:getBuilding() == building then return true end
    end
    return false
end

-- Un générateur à rayons allumé dans ce bâtiment ? Un générateur pas encore vu (posé ou chargé depuis la dernière
-- lecture) est trouvé en relisant les objets, au plus une fois par seconde.
function RG.rayIn(building)
    if seenIn(building) then return true end
    local now = getTimestampMs()
    if RG.seenAt ~= nil and now - RG.seenAt < RG.RESCAN_MS then return false end
    RG.loadedGenerators()
    return seenIn(building)
end

-- Ce générateur est-il allumé, et fume-t-il (ni à rayons, ni Cœur du Visiteur sans fumées) ?
function RG.smokes(o)
    return instanceof(o, "IsoGenerator") and o:isActivated() and not RG.isRayGenerator(o) and not RG.isFumelessCore(o)
end

-- Un générateur qui fume allumé à l'intérieur de ce bâtiment ? Une
-- case « extérieur » ne rend pas le bâtiment toxique (IsoGenerator.update) : un générateur posé là ne compte pas.
function RG.otherFumes(building)
    local list = getCell():getProcessIsoObjects()
    for i = 0, list:size() - 1 do
        local o = list:get(i)
        if o and RG.smokes(o) then
            local sq = o:getSquare()
            if sq and sq:getBuilding() == building and not sq:getProperties():has(IsoFlagType.exterior) then
                return true
            end
        end
    end
    return false
end

-- Comme otherFumes, mais un « oui » est gardé une seconde : un personnage qui reste près d'un générateur à essence
-- ne fait pas relire les objets à chaque image. Un « non » n'est jamais gardé (il mène à effacer, une seule fois).
function RG.realFumes(building)
    local now = getTimestampMs()
    local untilMs = RG.fumesUntil[building]
    if untilMs ~= nil and now < untilMs then return true end
    if RG.otherFumes(building) then
        RG.fumesUntil[building] = now + RG.RESCAN_MS
        return true
    end
    RG.fumesUntil[building] = nil
    return false
end

-- Efface les fumées d'un bâtiment toxique qui ne viennent que d'un générateur à rayons. Vrai si elles sont effacées.
function RG.clearBuilding(building)
    if building == nil or not building:isToxic() then return false end
    if not RG.rayIn(building) or RG.realFumes(building) then return false end
    building:setToxic(false)
    return true
end

-- Juste avant la blessure de la fumée (voir plus haut). Chez un joueur, l'effacement ne vaut que chez lui (pas de
-- paquet) : le serveur efface aussi de son côté, et le renvoie.
function RG.guardPlayer(player)
    if not RG.noFumes() then return end
    RG.clearBuilding(player:getCurrentBuilding())
end

Events.OnPlayerUpdate.Add(RG.guardPlayer)
