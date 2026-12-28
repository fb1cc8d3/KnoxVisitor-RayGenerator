-- Ray Generator : la surveillance du serveur (et du solo). Jamais chez un joueur en multijoueur.
--
-- 1. Pas de fumées. Le jeu rend un bâtiment « toxique » quand un générateur y tourne : à l'allumage et à
--    chaque heure de jeu (IsoGenerator.setActivated et IsoGenerator.update, jeu 42.22.2 ; seul IsoGenerator
--    appelle IsoBuilding.setToxic). Dans un bâtiment toxique, un personnage sans masque se fatigue puis perd de
--    la vie (IsoGameCharacter.updateInternal). Depuis la 0.2.5 (voir aussi RGEN_Core.lua) :
--    a. le jeu ne pose plus le drapeau à l'heure pleine : la case de chaque générateur à rayons allumé dans un
--       bâtiment est marquée « extérieur » de EveryHours jusqu'à deux ticks plus tard (masque horaire, plus bas) ;
--    b. celui qui viendrait quand même (allumage, rattrapage au chargement) est effacé dès qu'un joueur allume le
--       générateur (ISActivateGenerator.complete) et à chaque tick, si AUCUN autre générateur qui fume n'y tourne
--       (à essence ; le Cœur du Visiteur de Knox Visitor ne compte pas tant qu'il est sans fumées :
--       RG.isFumelessCore) ; setToxic(false) prévient tous les joueurs ;
--    c. chaque personnage est protégé juste avant sa mise à jour (OnPlayerUpdate, RGEN_Core.lua).
--    Jusqu'à la 0.2.4, seul l'effacement à chaque tick existait : le drapeau restait une image par heure, assez
--    pour que le serveur blesse sa copie du joueur (il ne lance pas OnPlayerUpdate) d'environ 12 points au haut du
--    torse à chaque heure pleine (mesuré sur le Cœur du Visiteur, même code du jeu, 42.23.0, 15/12/2026). D'où le a.
-- 2. Rien d'autre que des cellules. Le serveur garde la dernière charge connue (ModData RGEN_fuel). La charge
--    ne doit que baisser (consommation calculée par le jeu, sur le serveur) ou monter par l'action « Insérer
--    des cellules » (qui met RGEN_fuel à jour). Toute autre hausse (essence versée par un joueur modifié,
--    valeur envoyée par un client : IsoGenerator.syncIsoObjectReceive l'accepte sans contrôle) est annulée.
-- 3. Trouver nos générateurs : ceux des cases qui se chargent (LoadGridsquare) et, chaque minute de jeu, la
--    liste des objets que la cellule met à jour (IsoCell.getProcessIsoObjects : un générateur s'y inscrit dans
--    IsoGenerator.addToWorld), pour ceux qu'on vient de poser.

if isClient() then return end

require "RayGenerator/RGEN_Core"

local RG = RayGenerator
RG.Server = RG.Server or {}
local S = RG.Server

S.known = {}          -- générateur à rayons chargé -> lui-même. 0.2.7 : plus par case. Deux peuvent s'y trouver (posé debout sur
                      -- l'autre, ou fabriqué là) ; l'éteint y remplaçait celui qui tourne, et les fumées revenaient
S.gasCache = {}       -- bâtiment -> { gas = bool, untilTick = n } : un autre générateur y tourne-t-il ?
S.tick = 0
S.CACHE_TICKS = 60

local function key(gen)
    local sq = gen:getSquare()
    if not sq then return nil end
    return sq:getX() .. "," .. sq:getY() .. "," .. sq:getZ()
end

function S.register(gen)
    if not RG.isRayGenerator(gen) then return false end
    local k = key(gen)
    if not k then return false end
    if S.known[gen] == nil then
        S.known[gen] = gen
        local md = gen:getModData()
        if md.RGEN_fuel == nil then RG.rememberFuel(gen) end
        RG.log("generator seen at " .. k .. ", fuel " .. string.format("%.2f", gen:getFuel()))
    end
    return true
end

-- Un autre générateur qui fume (ni à rayons, ni Cœur du Visiteur sans fumées) allumé dans ce bâtiment ?
function S.otherGeneratorRunning(building)
    return RG.otherFumes(building)
end

function S.clearFumes(gen)
    if not RG.noFumes() or not gen:isActivated() then return false end
    local sq = gen:getSquare()
    local b = sq and sq:getBuilding()
    if not b or not b:isToxic() then return false end
    local c = S.gasCache[b]
    if c and c.untilTick >= S.tick then
        if c.gas then return false end
    else
        local gas = S.otherGeneratorRunning(b)
        S.gasCache[b] = { gas = gas, untilTick = S.tick + S.CACHE_TICKS }
        if gas then return false end
    end
    b:setToxic(false)
    return true
end

function S.checkFuel(gen)
    local md = gen:getModData()
    local last = tonumber(md.RGEN_fuel)
    local fuel = gen:getFuel()
    if last == nil then
        RG.rememberFuel(gen)
        return false
    end
    if not (fuel <= last + RG.EPS) then           -- 0.2.10 : aussi une charge « nan », qui ne se viderait jamais
        gen:setFuel(last)
        RG.log("refused fuel change " .. string.format("%.3f -> %.3f", last, fuel))
        return true
    end
    if fuel < last - RG.EPS then md.RGEN_fuel = fuel end
    return false
end

-- Masque horaire (0.2.5). Le générateur du jeu ne rend son bâtiment toxique que si sa case n'est pas « extérieur »
-- (IsoGenerator.update lit IsoGridSquare.getProperties():has(IsoFlagType.exterior)). Ordre mesuré (solo et serveur,
-- 42.23.0) : EveryHours tourne dans l'image N, le générateur passe l'heure dans l'image N+1. La case de chaque
-- générateur à rayons allumé d'un bâtiment est marquée « extérieur » à EveryHours, puis rendue deux ticks plus tard :
-- le drapeau n'est plus posé du tout (ni paquet, ni icône, ni blessure, même sur la copie du joueur que tient le
-- serveur). Une case déjà « extérieur » n'est pas touchée. Un générateur à essence garde ses fumées : sa case n'est
-- pas marquée, même s'il la partage avec un générateur à rayons (0.2.7 : ses fumées disparaissaient).
S.MASK_TICKS = 2
S.masked = {}
S.maskLeft = 0

function S.unmaskSquares()
    local n = #S.masked
    for i = 1, n do S.masked[i]:getProperties():unset(IsoFlagType.exterior) end
    S.masked = {}
    S.maskLeft = 0
    return n
end

-- Un générateur qui fume tourne-t-il sur cette case ?
local function smokesOn(sq)
    local objs = sq:getSpecialObjects()
    for i = 0, objs:size() - 1 do
        if RG.smokes(objs:get(i)) then return true end
    end
    return false
end

-- Retourne le nombre de cases marquées.
function S.maskSquares()
    S.unmaskSquares()
    if not RG.noFumes() then return 0 end
    S.scan()                      -- un générateur posé dans la dernière minute compte aussi
    for _, gen in pairs(S.known) do
        local sq = gen:getSquare()
        if sq and gen:getObjectIndex() ~= -1 and gen:isActivated() and sq:getBuilding() ~= nil then
            local props = sq:getProperties()
            if not props:has(IsoFlagType.exterior) and not smokesOn(sq) then
                props:set(IsoFlagType.exterior)
                S.masked[#S.masked + 1] = sq
            end
        end
    end
    if #S.masked > 0 then S.maskLeft = S.MASK_TICKS end
    return #S.masked
end

-- Un joueur allume ou éteint un générateur (action du jeu ISActivateGenerator, exécutée par le serveur). Le
-- bâtiment est recompté (un générateur à essence allumé à l'instant garde ses fumées) ; un générateur à rayons
-- allumé rend le bâtiment toxique tout de suite (setActivated) : il est connu et ses fumées effacées dans la foulée.
function S.wrapActivateGenerator()
    if ISActivateGenerator == nil or S.wrappedActivate then return end
    local original = ISActivateGenerator.complete
    ISActivateGenerator.complete = function(self)
        local r = original(self)
        local gen = self.generator
        local sq = gen and gen:getSquare()
        local b = sq and sq:getBuilding()
        if b then
            S.gasCache[b] = nil
            RG.fumesUntil[b] = nil
            if RG.isRayGenerator(gen) and gen:isActivated() and S.register(gen) then S.clearFumes(gen) end
        end
        return r
    end
    S.wrappedActivate = true
end

-- 0.2.8 : le ramassage (action du jeu ISTakeGenerator, exécutée par le serveur) rend l'objet que donne la liste du jeu
-- « tuile -> objet », faite une seule fois par lancement. Après une partie sans le mod, sans quitter le jeu, elle ne connaît
-- pas le nôtre : il devenait un générateur rouge à essence. L'objet rendu est corrigé ici.
function S.wrapTakeGenerator()
    if ISTakeGenerator == nil or S.wrappedTake then return end
    local original = ISTakeGenerator.complete
    ISTakeGenerator.complete = function(self)
        if not RG.isRayGenerator(self.generator) then return original(self) end
        -- déjà pris par un autre joueur au même instant : le jeu ne le vérifie pas et donnait un générateur à chacun
        if self.generator:getObjectIndex() == -1 then return false end
        local wrong = self.generator:getGeneratorItemType()
        if wrong == RG.ITEM then return original(self) end
        RG.log("the game was not restarted since a save without the mod: given back as itself, not as " .. tostring(wrong))
        local real = instanceItem
        instanceItem = function(name, ...) return real(name == wrong and RG.ITEM or name, ...) end
        local ok, r = pcall(original, self)
        instanceItem = real
        if not ok then error(r) end
        return r
    end
    S.wrappedTake = true
end

function S.onTick()
    if S.maskLeft > 0 then
        S.maskLeft = S.maskLeft - 1
        if S.maskLeft == 0 then S.unmaskSquares() end
    end
    S.tick = S.tick + 1
    local gone = nil
    for k, gen in pairs(S.known) do
        if gen:getObjectIndex() == -1 or not gen:getSquare() then
            gone = gone or {}
            table.insert(gone, k)
        else
            S.checkFuel(gen)
            S.clearFumes(gen)
        end
    end
    if gone then
        for _, k in ipairs(gone) do S.known[k] = nil end   -- jamais pendant le parcours de pairs
    end
end

function S.scan()
    local list = getCell():getProcessIsoObjects()
    for i = 0, list:size() - 1 do
        local o = list:get(i)
        if o and instanceof(o, "IsoGenerator") then S.register(o) end
    end
    S.gasCache = {}
end

function S.onLoadGridsquare(sq)
    local objs = sq and sq:getSpecialObjects()
    if not objs then return end
    for i = 0, objs:size() - 1 do
        local o = objs:get(i)
        if o and instanceof(o, "IsoGenerator") then S.register(o) end
    end
end

S.wrapActivateGenerator()
S.wrapTakeGenerator()
Events.OnTick.Add(S.onTick)
Events.EveryOneMinute.Add(S.scan)
Events.EveryHours.Add(S.maskSquares)
Events.LoadGridsquare.Add(S.onLoadGridsquare)
